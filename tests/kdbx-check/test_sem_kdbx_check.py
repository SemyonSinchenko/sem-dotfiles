"""Tests for bin/sem-kdbx-check against a throwaway KDBX with fake values.

Run: python3 -I tests/kdbx-check/test_sem_kdbx_check.py (needs pykeepass).
"""

import hashlib
import importlib.machinery
import importlib.util
import io
import os
import sys
import tempfile
import unittest
from pathlib import Path

from pykeepass import create_database

REPO = Path(__file__).resolve().parent.parent.parent
loader = importlib.machinery.SourceFileLoader("kdbx_check", str(REPO / "bin" / "sem-kdbx-check"))
spec = importlib.util.spec_from_loader("kdbx_check", loader)
kc = importlib.util.module_from_spec(spec)
loader.exec_module(kc)

REGISTRY = """
;; comment with a quote " and parens ( )
(secret GOOD :kind env :vault "AI/good" :consumers (x) :status live)
(secret GOOD_ALIAS :kind env :alias-of GOOD :consumers (y) :status alias)
(secret CHANGED :kind env :vault "AI/changed" :consumers (x) :status live)
(secret NOHASH :kind env :vault "Infra/Svc/NOHASH" :consumers (x) :status live)
(secret GONE :kind env :vault "AI/gone" :consumers (x) :status live)
(secret OLD :kind env :vault "AI/old" :consumers () :status revoke)
(secret key :kind ssh-auth :vault "Dev/key" :consumers (git:github) :status live)
(secret nokey :kind ssh-auth :vault "Dev/nokey" :consumers (git:github) :status live)
(secret later :kind ssh-auth :vault unknown :consumers () :status eval)
(secret paren :kind file :vault "OSS/paren" :note "a ( in a string" :consumers () :status live)
(secret OUTSIDE :kind env :vault "AI/OUTSIDE" :consumers (x) :status live)
(secret login :kind file :vault "Personal/login" :consumers (x) :status live)
"""


def fp(v):
    return f"{len(v)}\t{hashlib.sha256(v.encode()).hexdigest()[:12]}"


class KdbxCheck(unittest.TestCase):
    def setUp(self):
        self.dir = tempfile.TemporaryDirectory()
        d = Path(self.dir.name)
        (d / "registry.sexp").write_text(REGISTRY)
        (d / "hashes.tsv").write_text(
            "name\tset\tlength\tsha256_12\n"
            f"GOOD\tyes\t{fp('good-value')}\n"
            f"GOOD_ALIAS\tyes\t{fp('good-value')}\n"
            f"CHANGED\tyes\t{fp('old-value')}\n"
            f"GONE\tyes\t{fp('x')}\n")
        kp = create_database(str(d / "t.kdbx"), password="pw")
        groups = {}
        def group(path):
            g = kp.root_group
            for name in path:
                g = next((s for s in g.subgroups if s.name == name), None) or kp.add_group(g, name)
            return g
        ss = kc.SECRET_SERVICE_GROUP
        kp.add_entry(group([ss, "AI"]), "good", "", "good-value")
        kp.add_entry(group([ss, "AI"]), "changed", "", "new-value")
        kp.add_entry(group([ss, "Infra", "Svc"]), "NOHASH", "", "abc")
        # an env entry outside the exposed group: invisible to programs
        kp.add_entry(group(["AI"]), "OUTSIDE", "", "out-value")
        # a non-env entry may live in the exposed group too
        kp.add_entry(group([ss, "Personal"]), "login", "me", "pw-value")
        # an application's own token at the top of the exposed group
        kp.add_entry(group([ss]), "Chrome Safe Storage", "", "app-token")
        e = kp.add_entry(group(["Dev"]), "key", "", "")
        e.add_attachment(kp.add_binary(b"not a real key"), "id_ed25519")
        kp.add_entry(group(["Dev"]), "nokey", "", "")
        kp.add_entry(group(["OSS"]), "paren", "", "", notes="token here")
        kp.save()
        self.d = d

    def tearDown(self):
        self.dir.cleanup()

    def run_check(self):
        r, w = os.pipe()
        os.write(w, b"pw\n")
        os.close(w)
        os.environ["SEM_KDBX_PASSWORD_FD"] = str(r)
        out = io.StringIO()
        old = sys.stdout
        sys.stdout = out
        try:
            rc = kc.main(["--registry", str(self.d / "registry.sexp"),
                          "--hashes", str(self.d / "hashes.tsv"),
                          "check", str(self.d / "t.kdbx")])
        finally:
            sys.stdout = old
            del os.environ["SEM_KDBX_PASSWORD_FD"]
        return rc, out.getvalue()

    def test_report(self):
        rc, out = self.run_check()
        lines = out.splitlines()
        def line(prefix):
            return [l for l in lines if l.startswith(prefix)]
        self.assertEqual(rc, 1)
        self.assertTrue(line("OK      AI/good: GOOD: 10"))
        self.assertTrue(line("OK      AI/good: GOOD_ALIAS: 10"))
        self.assertIn("hash mismatch", line("ERROR   AI/changed")[0])
        self.assertIn("actual 3\t", line("WARN    Infra/Svc/NOHASH")[0])
        self.assertIn("missing", line("ERROR   AI/gone")[0])
        self.assertIn("missing", line("INFO    AI/old")[0])
        self.assertIn("id_ed25519", line("OK      Dev/key")[0])
        self.assertIn("no attachments", line("ERROR   Dev/nokey")[0])
        self.assertTrue(line("OK      OSS/paren"))
        self.assertTrue(line("INFO    later: no :vault"))
        self.assertIn("outside Secret-Service-Integration", line("ERROR   AI/OUTSIDE")[0])
        self.assertTrue(line("OK      Personal/login"))
        self.assertIn("4 problem(s)", out)

    def test_values_never_printed(self):
        _, out = self.run_check()
        for value in ("good-value", "new-value", "abc", "not a real key", "token here",
                      "out-value", "pw-value", "app-token"):
            self.assertNotIn(value, out)

    def test_reader_rejects_code(self):
        for text in ["(secret X :vault #.(launch))", "(define x 1)", "(secret X :a)", "(secret X"]:
            with self.assertRaises(ValueError):
                kc.read_registry_text(text)


class Fingerprint(unittest.TestCase):
    """Same vectors as the Emacs side (sem-secrets.el, tests/sem-secrets)."""

    def test_vectors(self):
        import json
        path = REPO / "tests" / "value-hashes" / "vectors.tsv"
        rows = [line.split("\t") for line in
                path.read_text(encoding="utf-8").splitlines()
                if line and not line.startswith("#")][1:]
        self.assertTrue(rows)
        for value, length, prefix in rows:
            value = json.loads('"' + value + '"')
            self.assertEqual(kc.fingerprint(value), (int(length), prefix), value)


if __name__ == "__main__":
    unittest.main()
