import json
import subprocess
import unittest

from conclusion_records import ARCHIVE, PRIVATE, ROOT, digest, snapshot

BIN = ROOT/".lake/build/bin/nutriform"


class ConclusionChecks(unittest.TestCase):
    def test_public_replay(self):
        archive = json.loads(ARCHIVE.read_text())
        self.assertRegex(archive["analysis_commit"],r"^[a-f0-9]{40}$")
        private = {f:archive["sha256"]["mediation"][f] for f in PRIVATE}
        for checksum in private.values():
            self.assertRegex(checksum,r"^[a-f0-9]{64}$")
        actual = snapshot(archive["analysis_commit"],private)
        self.assertEqual(actual, archive)
        paths = actual["mediation"]["records"]
        self.assertEqual(sum(r["observable_forecast"] is None for r in paths),70)
        self.assertEqual(sum(r["passes_by_005"] for r in paths),0)
        self.assertEqual(len(actual["tissue"]["records"]),22)
        fixed = [t for q in actual["questions"]["records"] for t in q["transfer_tests"]]
        self.assertEqual(sum(len(t["excluded"]) for t in fixed),14)
        self.assertTrue(all(t["summary"]["split"]=="fixed" for t in fixed))

    @unittest.skipUnless(BIN.exists(), "build nutriform")
    def test_lean_archive(self):
        # `nutriform records` writes the archive. Python's json.dumps must agree byte for byte.
        archive = json.loads(ARCHIVE.read_text())
        out = subprocess.run([BIN, "records", "--commit", archive["analysis_commit"],
                              "--private-from-archive"], capture_output=True, text=True, check=True)
        self.assertEqual(out.stdout, ARCHIVE.read_text())
        private = {f:archive["sha256"]["mediation"][f] for f in PRIVATE}
        python = json.dumps(snapshot(archive["analysis_commit"], private), indent=2, ensure_ascii=False)
        self.assertEqual(out.stdout, python + "\n")

    @unittest.skipUnless((ROOT/PRIVATE[0]).exists(), "prepare mediation")
    def test_prepared_hashes(self):
        expected = json.loads(ARCHIVE.read_text())["sha256"]["mediation"]
        for file in PRIVATE:
            self.assertEqual(digest(file), expected[file], file)
