"""Tests for agents/sem-agent-run.

    python3 -m unittest discover -s tests/agent-run

Unit tests need nothing.  The Secret Service test runs when
dbus-run-session, gnome-keyring-daemon, ssh-agent and python
secretstorage are present (Debian/Ubuntu: dbus-daemon gnome-keyring
python3-secretstorage openssh-client); it stores fake entries in a
throwaway keyring and launches a fake `run-claude'.
"""

import importlib.machinery
import importlib.util
import io
import os
import shutil
import subprocess
import sys
import tempfile
import textwrap
import unittest
from contextlib import redirect_stdout
from pathlib import Path

REPO = Path(__file__).resolve().parents[2]
SCRIPT = REPO / "agents" / "sem-agent-run"

loader = importlib.machinery.SourceFileLoader("sem_agent_run", str(SCRIPT))
spec = importlib.util.spec_from_loader("sem_agent_run", loader)
sar = importlib.util.module_from_spec(spec)
sys.modules["sem_agent_run"] = sar
loader.exec_module(sar)


def fake_home(tmp: Path) -> Path:
    home = tmp / "home"
    (home / ".config/sem-dev-container").mkdir(parents=True)
    (home / ".config/sem-dev-container/accounts.tsv").write_text(
        "# account\ttool\tstate directory\tvariable\n"
        "claude@work\tclaude\t$HOME/.local/state/agents/claude@work\tCLAUDE_CONFIG_DIR\n"
        "pi@work\tpi\t$HOME/.local/state/agents/pi@work\t-\n")
    return home


def fake_bin(tmp: Path, name: str, body: str) -> Path:
    d = tmp / "bin"
    d.mkdir(exist_ok=True)
    f = d / name
    f.write_text("#!/bin/sh\n" + body)
    f.chmod(0o755)
    return d


class Args(unittest.TestCase):
    def test_parse(self):
        with tempfile.TemporaryDirectory() as t:
            l = sar.parse_args(["--account", "claude@work", "--isolation", "podman",
                                "--root", t, "--secret", "ZAI_API_KEY=AI/zai",
                                "--ssh", "Infra/agent-key", "--mount", "/data:rw",
                                "--mount", "/ref", "--", "--verbose"])
        self.assertEqual((l.tool, l.profile, l.isolation), ("claude", "work", "podman"))
        self.assertEqual(l.secrets, [("ZAI_API_KEY", "AI/zai")])
        self.assertEqual(l.ssh, ["Infra/agent-key"])
        self.assertEqual(l.mounts, [(Path("/data"), "rw"), (Path("/ref"), "ro")])
        self.assertEqual(l.agent_args, ["--verbose"])

    def bad(self, *argv):
        with self.assertRaises(SystemExit), redirect_stderr_null():
            sar.parse_args(list(argv))

    def test_refusals(self):
        self.bad("--account", "claude", "--isolation", "podman")
        self.bad("--account", "vim@work", "--isolation", "podman")
        self.bad("--account", "claude@work", "--isolation", "lxc")
        self.bad("--account", "claude@work", "--isolation", "podman",
                 "--secret", "1BAD=AI/x")
        self.bad("--account", "claude@work", "--isolation", "podman",
                 "--secret", "A=/abs")
        self.bad("--account", "claude@work", "--isolation", "podman",
                 "--secret", "A=AI/x", "--secret", "A=AI/y")
        self.bad("--account", "claude@work", "--isolation", "podman",
                 "--ssh", "K", "--ssh", "K")
        self.bad("--account", "claude@work", "--isolation", "none",
                 "--mount", "/data")
        sar.parse_args(["--account", "claude@work", "--isolation", "guix",
                        "--mount", "/data"])


class redirect_stderr_null:
    def __enter__(self):
        self.old = sys.stderr
        sys.stderr = io.StringIO()

    def __exit__(self, *exc):
        sys.stderr = self.old


class Env(unittest.TestCase):
    def test_allowlist_and_path(self):
        home = Path("/home/u")
        env = sar.base_env({
            "HOME": "/home/u", "LC_ALL": "C.UTF-8", "ANTHROPIC_API_KEY": "x",
            "DBUS_SESSION_BUS_ADDRESS": "unix:path=/x", "SSH_AUTH_SOCK": "/s",
            "PATH": "/home/u/.local/lib/sem-secrets/bin:/usr/bin:/home/u/.local/lib/sem-secrets/bin/",
        }, home)
        self.assertEqual(env["PATH"], "/usr/bin")
        self.assertEqual(env["LC_ALL"], "C.UTF-8")
        for k in ("ANTHROPIC_API_KEY", "DBUS_SESSION_BUS_ADDRESS", "SSH_AUTH_SOCK"):
            self.assertNotIn(k, env)


class DryRun(unittest.TestCase):
    def run_dry(self, argv, path_bins):
        with tempfile.TemporaryDirectory() as t:
            tmp = Path(t)
            home = fake_home(tmp)
            bindir = None
            for name in path_bins:
                bindir = fake_bin(tmp, name, "exit 0\n")
            out = io.StringIO()
            with redirect_stdout(out):
                code = sar.run(sar.parse_args(argv + ["--root", t, "--dry-run"]),
                               {"PATH": str(bindir), "HOME": str(home)}, home)
            return code, out.getvalue().replace(t, "T")

    def test_podman(self):
        code, out = self.run_dry(
            ["--account", "claude@work", "--isolation", "podman",
             "--secret", "ZAI_API_KEY=AI/zai", "--ssh", "Infra/k",
             "--mount", "/data:rw"], ["run-claude"])
        self.assertEqual(code, 0)
        self.assertIn("T/bin/run-claude --acp --account work --env ZAI_API_KEY "
                      "--volume /data:rw --ssh-agent "
                      "'$XDG_RUNTIME_DIR/sem-agent-XXXX/agent.sock'", out)
        self.assertIn("env ZAI_API_KEY <- AI/zai", out)
        self.assertIn("ssh-agent <- Infra/k", out)

    def test_forward_port(self):
        code, out = self.run_dry(
            ["--account", "claude@work", "--isolation", "podman",
             "--forward-port", "7332", "--forward-port", "7332"],
            ["run-claude"])
        self.assertEqual(code, 0)
        self.assertIn("run-claude --acp --account work --forward-port 7332\n",
                      out)
        code, out = self.run_dry(
            ["--account", "claude@work", "--isolation", "none",
             "--forward-port", "7332"], ["claude-agent-acp"])
        self.assertEqual(code, 0)
        self.assertNotIn("7332", out)
        for bad in ("0", "65536", "http"):
            with self.assertRaises(SystemExit), redirect_stderr_null():
                sar.parse_args(["--account", "claude@work", "--isolation",
                                "podman", "--forward-port", bad])

    def test_podman_known_hosts(self):
        with tempfile.TemporaryDirectory() as t:
            tmp = Path(t)
            home = fake_home(tmp)
            (home / ".ssh").mkdir()
            (home / ".ssh/known_hosts").write_text("github.com ssh-ed25519 AAAA\n")
            bindir = fake_bin(tmp, "run-claude", "exit 0\n")
            out = io.StringIO()
            with redirect_stdout(out):
                sar.run(sar.parse_args(["--account", "claude@work",
                                        "--isolation", "podman", "--ssh", "K",
                                        "--root", t, "--dry-run"]),
                        {"PATH": str(bindir), "HOME": str(home)}, home)
            self.assertIn("--known-hosts "
                          "'$XDG_RUNTIME_DIR/sem-agent-XXXX/known_hosts'",
                          out.getvalue())

    def test_none(self):
        code, out = self.run_dry(
            ["--account", "claude@work", "--isolation", "none"],
            ["claude-agent-acp"])
        self.assertEqual(code, 0)
        self.assertIn("T/bin/claude-agent-acp\n", out)
        self.assertIn("env CLAUDE_CONFIG_DIR=T/home/.local/state/agents/claude@work", out)
        self.assertIn("env SEM_AGENT_ACCOUNT=claude@work", out)

    def test_missing_launcher(self):
        with self.assertRaises(SystemExit), redirect_stderr_null():
            self.run_dry(["--account", "claude@work", "--isolation", "podman"], [])

    def test_guix_needs_a_profile(self):
        with self.assertRaises(SystemExit), redirect_stderr_null():
            self.run_dry(["--account", "claude@work", "--isolation", "guix"],
                         ["guix"])

    def test_guix(self):
        with tempfile.TemporaryDirectory() as t:
            tmp = Path(t)
            home = fake_home(tmp)
            (home / ".ssh").mkdir()
            (home / ".ssh/known_hosts").write_text("x ssh-ed25519 AAAA\n")
            (tmp / ".git").mkdir()
            bindir = fake_bin(tmp, "guix", "exit 0\n")
            out = io.StringIO()
            with redirect_stdout(out):
                code = sar.run(sar.parse_args(
                    ["--account", "claude@work", "--isolation", "guix",
                     "--secret", "ZAI_API_KEY=AI/zai", "--ssh", "K",
                     "--mount", "/data:rw", "--mount", "/ref", "--root", t,
                     "--dry-run"]),
                    {"PATH": str(bindir), "HOME": str(home),
                     "SEM_AGENT_GUIX_PROFILES": "claude=/gnu/store/p:dsh=/x"},
                    home)
            out = out.getvalue().replace(t, "T")
        self.assertEqual(code, 0)
        cmd = out.splitlines()[1].split(" ")
        self.assertEqual(cmd[:5], ["T/bin/guix", "shell", "--container",
                                   "--network", "--profile=/gnu/store/p"])
        for arg in ["--symlink=/usr/bin/env=bin/env",
                    "--share=T/home/.local/state/agents/claude@work",
                    "--expose=T/.git", "--share=/data", "--expose=/ref",
                    "'--share=$XDG_RUNTIME_DIR/sem-agent-XXXX'",
                    "'--expose=$XDG_RUNTIME_DIR/sem-agent-XXXX/known_hosts"
                    "=T/home/.ssh/known_hosts'",
                    "'--preserve=^ZAI_API_KEY$'",
                    "'--preserve=^CLAUDE_CONFIG_DIR$'",
                    "'--preserve=^SSH_AUTH_SOCK$'"]:
            self.assertIn(arg, cmd)
        self.assertEqual(cmd[-2:], ["--", "claude-agent-acp"])
        self.assertIn("env CLAUDE_CODE_EXECUTABLE=/gnu/store/p/bin/claude", out)
        self.assertIn("env ZAI_API_KEY <- AI/zai", out)
        self.assertNotIn("--preserve=^PATH", out)

    def test_with_guix(self):
        with tempfile.TemporaryDirectory() as t:
            tmp = Path(t)
            home = fake_home(tmp)
            bindir = fake_bin(tmp, "guix", "exit 0\n")
            out = io.StringIO()
            with redirect_stdout(out):
                with self.assertRaises(SystemExit), redirect_stderr_null():
                    # the fake guix is not in the store
                    sar.run(sar.parse_args(
                        ["--account", "claude@work", "--isolation", "guix",
                         "--with-guix", "--root", t, "--dry-run"]),
                        {"PATH": str(bindir), "HOME": str(home),
                         "SEM_AGENT_GUIX_PROFILES": "claude=/gnu/store/p"},
                        home)
        launch = sar.parse_args(["--account", "claude@work", "--isolation",
                                 "guix", "--with-guix", "--root", "/"])
        launch.guix_profiles = {"claude": "/gnu/store/p"}
        real_resolve = Path.resolve
        real_profiles = sar.GUIX_USER_PROFILES
        try:
            Path.resolve = lambda self, *a, **k: (
                Path("/gnu/store/g-guix/bin/guix") if self.name == "guix"
                else real_resolve(self, *a, **k))
            with tempfile.TemporaryDirectory() as t:
                home = fake_home(Path(t))
                bindir = fake_bin(Path(t), "guix", "exit 0\n")
                sar.GUIX_USER_PROFILES = f"{t}/per-user"
                (Path(t) / "per-user/u").mkdir(parents=True)
                argv, extra = sar.command(launch, {"PATH": str(bindir),
                                                   "USER": "u"}, home, None)
                self.assertEqual(extra["GUIX_BUILD_OPTIONS"], "--no-offload")
                self.assertIn("--preserve=^GUIX_BUILD_OPTIONS$", argv)
                self.assertTrue((home / ".cache/guix").is_dir())
                self.assertIn(f"--share={t}/per-user/u", argv)
        finally:
            Path.resolve = real_resolve
            sar.GUIX_USER_PROFILES = real_profiles
        self.assertIn("--expose=/gnu/store", argv)
        self.assertIn("--expose=/var/guix/daemon-socket/socket", argv)
        self.assertEqual(argv[argv.index("--") + 1:],
                         ["env", "PATH=/gnu/store/g-guix/bin:/gnu/store/p/bin",
                          "claude-agent-acp"])
        with self.assertRaises(SystemExit), redirect_stderr_null():
            sar.parse_args(["--account", "claude@work", "--isolation",
                            "podman", "--with-guix"])


def have_secret_service_tools():
    try:
        import secretstorage  # noqa: F401
    except ImportError:
        return False
    return all(shutil.which(x) for x in
               ("dbus-run-session", "gnome-keyring-daemon", "ssh-agent",
                "ssh-add", "ssh-keygen"))


INNER = textwrap.dedent("""\
    import os, subprocess, sys
    from pathlib import Path
    out = subprocess.run(["gnome-keyring-daemon", "--unlock", "--components=secrets"],
                         input=b"pw", capture_output=True, check=True).stdout
    for line in out.decode().splitlines():
        k, _, v = line.partition("=")
        os.environ[k] = v
    import secretstorage
    conn = secretstorage.dbus_init()
    coll = secretstorage.get_default_collection(conn)
    key = Path(sys.argv[1]).read_bytes()
    coll.create_item("zai", {"Path": "/AI/zai"}, b"zai-value")
    coll.create_item("k", {"Path": "/Infra/agent-key"}, key,
                     content_type="application/octet-stream")
    conn.close()
    env = dict(os.environ, PATH=sys.argv[3] + ":" + os.environ["PATH"],
               HOME=sys.argv[4])
    r = subprocess.run([sys.executable, sys.argv[2], "--account", "claude@work",
                        "--isolation", "podman", "--root", sys.argv[4],
                        "--secret", "ZAI_API_KEY=AI/zai",
                        "--ssh", "Infra/agent-key"] + sys.argv[5:], env=env)
    sys.exit(r.returncode)
    """)


@unittest.skipUnless(have_secret_service_tools(), "no Secret Service test tools")
class SecretService(unittest.TestCase):
    def test_launch(self):
        with tempfile.TemporaryDirectory() as t:
            tmp = Path(t)
            home = fake_home(tmp)
            (home / ".ssh").mkdir()
            (home / ".ssh/known_hosts").write_text("example.org ssh-ed25519 AAAA\n")
            subprocess.run(["ssh-keygen", "-q", "-t", "ed25519", "-N", "",
                            "-C", "agent-test-key", "-f", str(tmp / "key")],
                           check=True)
            report = tmp / "report"
            # The fake launcher records what it got: argv, the secret, the
            # keys of the socket, and whether a stray variable leaked in.
            bindir = fake_bin(tmp, "run-claude", textwrap.dedent(f"""\
                sock=""
                while [ $# -gt 0 ]; do
                  case "$1" in
                    --ssh-agent) sock=$2; shift;;
                    --known-hosts) kh=$2; shift;;
                  esac; shift
                done
                {{ echo "zai=$ZAI_API_KEY"
                   echo "leak=${{LEAK_ME:-none}}"
                   echo "dbus=${{DBUS_SESSION_BUS_ADDRESS:-none}}"
                   echo "sock=$sock"
                   echo "kh=$(cat "$kh")"
                   SSH_AUTH_SOCK=$sock ssh-add -l; }} > {report}
                """))
            (tmp / "inner.py").write_text(INNER)
            env = dict(os.environ, LEAK_ME="secret-of-caller")
            env.pop("DBUS_SESSION_BUS_ADDRESS", None)
            # A throwaway keyring: gnome-keyring keeps it under the data home.
            env.update(XDG_RUNTIME_DIR=str(tmp), HOME=str(tmp),
                       XDG_DATA_HOME=str(tmp / "data"))
            r = subprocess.run(["dbus-run-session", "--", sys.executable,
                                str(tmp / "inner.py"), str(tmp / "key"),
                                str(SCRIPT), str(bindir), str(home)],
                               env=env, capture_output=True, text=True,
                               timeout=60)
            self.assertEqual(r.returncode, 0, r.stderr)
            got = report.read_text()
            if os.environ.get("SAR_SHOW"):
                print(got, r.stderr)
            self.assertIn("zai=zai-value", got)
            self.assertIn("leak=none", got)
            self.assertIn("dbus=none", got)
            self.assertIn("agent-test-key", got)
            self.assertIn("kh=example.org ssh-ed25519 AAAA", got)
            sock = got.split("sock=")[1].splitlines()[0]
            self.assertFalse(Path(sock).exists(), "socket left behind")
            self.assertFalse(Path(sock).parent.exists(), "run dir left behind")


if __name__ == "__main__":
    unittest.main()
