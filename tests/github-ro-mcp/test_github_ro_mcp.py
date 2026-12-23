"""Tests for agents/github-ro-mcp.

    python3 -I -m unittest discover -s tests/github-ro-mcp

The policy tests need nothing.  The HTTP tests start the bridge on a free
loopback port in front of a fake stdio MCP server (a Python script that
answers initialize, tools/list and tools/call, and reports which token
it got); no network, no GitHub.

The RealServer tests run the real github-mcp-server named by
$GITHUB_MCP_SERVER (bin/sysconfig-check.sh agentrun sets it) with a fake
token: listing tools needs no network.  Without the variable they are
skipped.
"""

import importlib.machinery
import importlib.util
import json
import os
import socket
import subprocess
import sys
import tempfile
import textwrap
import time
import unittest
import urllib.error
import urllib.request
from pathlib import Path

REPO = Path(__file__).resolve().parents[2]
SCRIPT = REPO / "agents" / "github-ro-mcp"

loader = importlib.machinery.SourceFileLoader("github_ro_mcp", str(SCRIPT))
spec = importlib.util.spec_from_loader("github_ro_mcp", loader)
grm = importlib.util.module_from_spec(spec)
sys.modules["github_ro_mcp"] = grm
loader.exec_module(grm)

OWNERS = {"semyonsinchenko", "apache", "querygraph"}
# Not a secret: what the bridge must hand to its child unchanged.
FAKE_VALUE = "fake-token-for-tests"

FAKE_SERVER = textwrap.dedent('''
    import json, os, sys
    RO = {"readOnlyHint": True}
    TOOLS = [
        {"name": "get_me", "inputSchema": {"properties": {}}, "annotations": RO},
        {"name": "issue_read", "inputSchema": {"properties": {"owner": {}, "repo": {}}},
         "annotations": RO},
        {"name": "search_code", "inputSchema": {"properties": {"query": {}}},
         "annotations": RO},
        {"name": "mystery", "inputSchema": {"properties": {"x": {}}}, "annotations": RO},
        {"name": "issue_write", "inputSchema": {"properties": {"owner": {}, "repo": {}}},
         "annotations": {"readOnlyHint": False}},
        {"name": "unannotated", "inputSchema": {"properties": {"owner": {}, "repo": {}}}},
    ]
    for line in sys.stdin:
        msg = json.loads(line)
        if "id" not in msg:
            continue
        m = msg.get("method")
        if m == "initialize":
            res = {"protocolVersion": "2025-06-18", "serverInfo": {"name": "fake"},
                   "capabilities": {"tools": {}, "prompts": {}, "completions": {},
                                    "resources": {}}}
        elif m == "tools/list":
            res = {"tools": TOOLS}
        elif m == "tools/call":
            # A server request first: the bridge must answer it itself.
            print(json.dumps({"jsonrpc": "2.0", "id": "srv-1",
                              "method": "roots/list"}), flush=True)
            print(json.dumps({"jsonrpc": "2.0", "method": "notifications/message",
                              "params": {}}), flush=True)
            res = {"content": [{"type": "text", "text": json.dumps({
                "tool": msg["params"]["name"],
                "token": os.environ.get("GITHUB_PERSONAL_ACCESS_TOKEN"),
                "leaked": os.environ.get("GITHUB_RO_MCP_TOKEN")})}]}
        else:
            res = {}
        print(json.dumps({"jsonrpc": "2.0", "id": msg["id"], "result": res}),
              flush=True)
''')


class Policy(unittest.TestCase):
    def allowed(self, name, args):
        try:
            grm.check_tool_call(name, args, OWNERS)
            return True
        except grm.Denied:
            return False

    def test_owner_argument(self):
        self.assertTrue(self.allowed("issue_read",
                                     {"owner": "apache", "repo": "spark"}))
        self.assertTrue(self.allowed("issue_read",
                                     {"owner": "Apache", "repo": "spark"}))
        self.assertFalse(self.allowed("issue_read",
                                      {"owner": "evil", "repo": "x"}))
        self.assertFalse(self.allowed("issue_read", {"repo": "x"}))
        self.assertFalse(self.allowed("issue_read", {"owner": ["apache"]}))

    def test_org_argument(self):
        self.assertTrue(self.allowed("get_team_members",
                                     {"org": "querygraph", "team_slug": "t"}))
        self.assertFalse(self.allowed("get_team_members",
                                      {"org": "evil", "team_slug": "t"}))

    def test_ownerless(self):
        self.assertTrue(self.allowed("get_me", {}))
        self.assertFalse(self.allowed("mystery", {"x": 1}))

    def test_search(self):
        ok = [
            "repo:apache/spark is:issue flaky",
            "org:querygraph language:go",
            'user:semyonsinchenko "graph frames"',
            "REPO:apache/spark",
            "repo:apache/spark OR repo:apache/arrow",
        ]
        bad = [
            "is:private token",
            "repo:apache/spark OR repo:evil/x",
            "org:evil",
            'repo:"evil/x" org:apache',
            "(repo:evil/x) org:apache",
            "foo repo:evil/x",
        ]
        for q in ok:
            self.assertTrue(self.allowed("search_code", {"query": q}), q)
        for q in bad:
            self.assertFalse(self.allowed("search_code", {"query": q}), q)
        self.assertTrue(self.allowed("search_issues", {
            "query": "flaky", "owner": "apache", "repo": "spark"}))
        self.assertFalse(self.allowed("search_issues", {
            "query": "flaky", "owner": "apache"}))
        self.assertFalse(self.allowed("search_issues", {
            "query": "repo:evil/x", "owner": "apache", "repo": "spark"}))
        self.assertFalse(self.allowed("search_code", {}))

    def test_resource(self):
        grm.check_resource("repo://apache/spark/contents/README.md", OWNERS)
        for uri in ("repo://evil/x/contents/a", "file:///etc/passwd", None):
            with self.assertRaises(grm.Denied):
                grm.check_resource(uri, OWNERS)

    def test_visible(self):
        ro = {"readOnlyHint": True}
        self.assertTrue(grm.tool_visible({"name": "get_me", "annotations": ro}))
        self.assertTrue(grm.tool_visible(
            {"name": "x", "inputSchema": {"properties": {"owner": {}}},
             "annotations": ro}))
        self.assertFalse(grm.tool_visible(
            {"name": "x", "inputSchema": {"properties": {"y": {}}},
             "annotations": ro}))
        # Not read-only: hidden whatever the arguments.
        for ann in (None, {}, {"readOnlyHint": False},
                    {"readOnlyHint": "true"}):
            tool = {"name": "get_me",
                    "inputSchema": {"properties": {"owner": {}}}}
            if ann is not None:
                tool["annotations"] = ann
            self.assertFalse(grm.tool_visible(tool), ann)

    def test_server_command(self):
        for cmd in (["srv", "stdio", "--read-only"],
                    ["srv", "stdio", "--read-only=true", "--toolsets=x"]):
            grm.check_server_command(cmd)
        for cmd in (["srv", "stdio"],
                    ["srv", "stdio", "--read-only=false"],
                    ["srv", "stdio", "--read-only", "--read-only=false"],
                    ["srv", "stdio", "--read-only=0"],
                    ["srv", "stdio", "--read-onlyx"]):
            with self.assertRaises(grm.Denied, msg=cmd):
                grm.check_server_command(cmd)


class Startup(unittest.TestCase):
    def test_refuses_without_read_only(self):
        with tempfile.TemporaryDirectory() as tmp:
            env = dict(os.environ)
            env[grm.TOKEN_VAR] = FAKE_VALUE
            r = subprocess.run(
                [sys.executable, "-I", str(SCRIPT),
                 "--listen", f"127.0.0.1:{free_port()}",
                 "--owners", "apache", "--runtime-dir", tmp,
                 "--", "github-mcp-server", "stdio"],
                env=env, capture_output=True, text=True, timeout=10)
            self.assertEqual(r.returncode, 1)
            self.assertIn("refusing to start", r.stderr)
            self.assertFalse((Path(tmp) / "bearer").exists())


def free_port() -> int:
    with socket.socket() as s:
        s.bind(("127.0.0.1", 0))
        return s.getsockname()[1]


class Http(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.tmp = tempfile.TemporaryDirectory()
        tmp = Path(cls.tmp.name)
        fake = tmp / "fake_server.py"
        fake.write_text(FAKE_SERVER)
        cls.port = free_port()
        cls.rundir = tmp / "run"
        env = dict(os.environ)
        env[grm.TOKEN_VAR] = FAKE_VALUE
        cls.proc = subprocess.Popen(
            [sys.executable, "-I", str(SCRIPT),
             "--listen", f"127.0.0.1:{cls.port}",
             "--owners", ",".join(sorted(OWNERS)),
             "--runtime-dir", str(cls.rundir),
             "--", sys.executable, "-I", str(fake), "--read-only"],
            env=env, stderr=subprocess.PIPE, text=True)
        deadline = time.monotonic() + 10
        while not (cls.rundir / "bearer").exists():
            if cls.proc.poll() is not None or time.monotonic() > deadline:
                raise RuntimeError("bridge did not start: " +
                                   (cls.proc.stderr.read() or ""))
            time.sleep(0.05)
        cls.bearer = (cls.rundir / "bearer").read_text().strip()
        cls.url = f"http://127.0.0.1:{cls.port}/mcp"

    @classmethod
    def tearDownClass(cls):
        cls.proc.terminate()
        cls.proc.wait(timeout=5)
        cls.proc.stderr.close()
        cls.tmp.cleanup()

    def post(self, msg, sid=None, bearer=None, headers=None):
        h = {"Content-Type": "application/json",
             "Accept": "application/json, text/event-stream",
             "Authorization": f"Bearer {bearer or self.bearer}"}
        if sid:
            h["Mcp-Session-Id"] = sid
        h.update(headers or {})
        req = urllib.request.Request(self.url, json.dumps(msg).encode(), h)
        try:
            with urllib.request.urlopen(req, timeout=10) as r:
                body = r.read()
                return r.status, (json.loads(body) if body else None), r.headers
        except urllib.error.HTTPError as e:
            body = e.read()
            return e.code, (json.loads(body) if body else None), e.headers

    def session(self):
        code, body, headers = self.post(
            {"jsonrpc": "2.0", "id": 1, "method": "initialize",
             "params": {"protocolVersion": "2025-06-18", "capabilities": {},
                        "clientInfo": {"name": "t", "version": "0"}}})
        self.assertEqual(code, 200)
        sid = headers["Mcp-Session-Id"]
        self.assertTrue(sid)
        caps = body["result"]["capabilities"]
        self.assertNotIn("prompts", caps)
        self.assertNotIn("completions", caps)
        code, _, _ = self.post({"jsonrpc": "2.0",
                                "method": "notifications/initialized"}, sid)
        self.assertEqual(code, 202)
        return sid

    def test_bearer_file_mode(self):
        self.assertEqual((self.rundir / "bearer").stat().st_mode & 0o777, 0o600)

    def test_auth_and_host(self):
        code, _, _ = self.post({"jsonrpc": "2.0", "id": 1, "method": "ping"},
                               bearer="wrong")
        self.assertEqual(code, 401)
        code, _, _ = self.post({"jsonrpc": "2.0", "id": 1, "method": "ping"},
                               headers={"Origin": "https://evil.example"})
        self.assertEqual(code, 403)
        code, _, _ = self.post({"jsonrpc": "2.0", "id": 1, "method": "ping"},
                               headers={"Host": f"evil.example:{self.port}"})
        self.assertEqual(code, 403)

    def test_unknown_session(self):
        code, _, _ = self.post({"jsonrpc": "2.0", "id": 2, "method": "ping"},
                               sid="nope")
        self.assertEqual(code, 404)

    def test_tools(self):
        sid = self.session()
        code, body, _ = self.post({"jsonrpc": "2.0", "id": 2,
                                   "method": "tools/list"}, sid)
        self.assertEqual(code, 200)
        names = [t["name"] for t in body["result"]["tools"]]
        self.assertEqual(names, ["get_me", "issue_read", "search_code"])

        code, body, _ = self.post(
            {"jsonrpc": "2.0", "id": 3, "method": "tools/call",
             "params": {"name": "issue_read",
                        "arguments": {"owner": "apache", "repo": "spark"}}},
            sid)
        self.assertEqual(code, 200)
        out = json.loads(body["result"]["content"][0]["text"])
        self.assertEqual(out, {"tool": "issue_read",
                               "token": FAKE_VALUE,
                               "leaked": None})

        code, body, _ = self.post(
            {"jsonrpc": "2.0", "id": 4, "method": "tools/call",
             "params": {"name": "issue_read",
                        "arguments": {"owner": "evil", "repo": "x"}}}, sid)
        self.assertEqual(code, 200)
        self.assertTrue(body["result"]["isError"])
        self.assertIn("not allowed", body["result"]["content"][0]["text"])

    def test_write_tools(self):
        # Called without a tools/list first: the bridge asks by itself.
        sid = self.session()
        for i, name in enumerate(("issue_write", "unannotated", "nonexistent")):
            code, body, _ = self.post(
                {"jsonrpc": "2.0", "id": 10 + i, "method": "tools/call",
                 "params": {"name": name,
                            "arguments": {"owner": "apache", "repo": "spark"}}},
                sid)
            self.assertEqual(code, 200)
            self.assertTrue(body["result"]["isError"], name)
            self.assertIn("is not read-only",
                          body["result"]["content"][0]["text"], name)

    def test_methods(self):
        sid = self.session()
        code, body, _ = self.post({"jsonrpc": "2.0", "id": 5,
                                   "method": "prompts/get",
                                   "params": {"name": "x"}}, sid)
        self.assertEqual(body["error"]["code"], -32601)
        code, body, _ = self.post({"jsonrpc": "2.0", "id": 6,
                                   "method": "resources/read",
                                   "params": {"uri": "repo://evil/x/contents/a"}},
                                  sid)
        self.assertEqual(body["error"]["code"], -32602)
        code, _, _ = self.post([{"jsonrpc": "2.0", "id": 7, "method": "ping"}],
                               sid)
        self.assertEqual(code, 400)


# Well-known write tools of github-mcp-server; none may ever be offered.
WRITE_TOOLS = {
    "create_issue", "issue_write", "add_issue_comment", "create_pull_request",
    "merge_pull_request", "update_pull_request", "create_or_update_file",
    "push_files", "delete_file", "create_branch", "create_repository",
    "fork_repository", "actions_run_trigger", "pull_request_review_write",
    "add_comment_to_pending_review", "add_reply_to_pull_request_comment",
}


@unittest.skipUnless(os.environ.get("GITHUB_MCP_SERVER"),
                     "$GITHUB_MCP_SERVER is not set")
class RealServer(unittest.TestCase):
    """The real github-mcp-server: read-only flag and annotations."""

    @staticmethod
    def list_tools(args, extra_env=None):
        env = {k: v for k, v in os.environ.items()
               if not k.startswith("GITHUB_")}
        env["GITHUB_PERSONAL_ACCESS_TOKEN"] = FAKE_VALUE
        env.update(extra_env or {})
        msgs = [
            {"jsonrpc": "2.0", "id": 1, "method": "initialize",
             "params": {"protocolVersion": "2025-06-18", "capabilities": {},
                        "clientInfo": {"name": "t", "version": "0"}}},
            {"jsonrpc": "2.0", "method": "notifications/initialized"},
            {"jsonrpc": "2.0", "id": 2, "method": "tools/list"},
        ]
        proc = subprocess.Popen(
            [os.environ["GITHUB_MCP_SERVER"], "stdio", *args],
            stdin=subprocess.PIPE, stdout=subprocess.PIPE,
            stderr=subprocess.DEVNULL, env=env, text=True)
        try:
            for m in msgs:
                proc.stdin.write(json.dumps(m) + "\n")
            proc.stdin.flush()
            deadline = time.monotonic() + 30
            for line in proc.stdout:
                msg = json.loads(line)
                if msg.get("id") == 2:
                    return msg["result"]["tools"]
                if time.monotonic() > deadline:
                    break
            raise AssertionError("no tools/list reply")
        finally:
            proc.kill()
            proc.wait()
            proc.stdin.close()
            proc.stdout.close()

    def test_read_only_flag(self):
        tools = self.list_tools(["--read-only", "--toolsets=all"])
        self.assertTrue(tools)
        names = {t["name"] for t in tools}
        self.assertFalse(names & WRITE_TOOLS, names & WRITE_TOOLS)
        not_ro = [t["name"] for t in tools if not grm.tool_read_only(t)]
        self.assertEqual(not_ro, [])

    def test_flag_beats_environment(self):
        tools = self.list_tools(["--read-only", "--toolsets=all"],
                                {"GITHUB_READ_ONLY": "false"})
        self.assertFalse({t["name"] for t in tools} & WRITE_TOOLS)

    def test_annotations_mark_writes(self):
        # Without the flag the server offers write tools; the bridge's
        # second guard (readOnlyHint) must recognize every one of them.
        tools = self.list_tools(["--toolsets=all"])
        by_name = {t["name"]: t for t in tools}
        present = WRITE_TOOLS & set(by_name)
        self.assertTrue(present, "no write tools without --read-only?")
        for name in present:
            self.assertFalse(grm.tool_read_only(by_name[name]), name)
            self.assertFalse(grm.tool_visible(by_name[name]), name)


if __name__ == "__main__":
    unittest.main()
