"""Cache-integrity checks that do not access the network."""
from hashlib import sha256
from io import BytesIO
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest
from unittest.mock import patch

import prepare_vascular_cohorts as vascular


class VascularSources(unittest.TestCase):
    def test_manifest_covers_all_cycles(self):
        names = set()
        for i, letter in enumerate("EFGH"):
            year = 2007 + 2*i
            labs = "DEMO APOB BPX SMQ BMX GHB MCQ".split()
            if year < 2011:
                labs += ["CRP", "GLU", "DIQ"]
            names.update(Path(vascular.LAB.format(year, name, letter)).name for name in labs)
            names.add(Path(vascular.LMF.format(year, year+1)).name)
        self.assertEqual(set(vascular.HASHES), names)

    def test_download_and_cache(self):
        for name in ("DEMO_E.xpt", "NHANES_2013_2014_MORT_2019_PUBLIC.dat"):
            data = b"HEADER RECORD" + b"x"*10001
            bad = data[:-1] + b"y"
            with self.subTest(name=name), TemporaryDirectory() as work, \
                    patch.dict(vascular.HASHES, {name: sha256(data).hexdigest()}), \
                    patch.object(vascular, "urlopen") as get:
                root = Path(work)
                get.return_value = BytesIO(bad)
                with self.assertRaisesRegex(ValueError, "SHA-256 mismatch"):
                    vascular.fetch(root, "https://example.invalid/" + name)
                self.assertEqual(list(root.iterdir()), [])
                get.return_value = BytesIO(data)
                path = vascular.fetch(root, "https://example.invalid/" + name)
                self.assertEqual(path.read_bytes(), data)
                get.reset_mock()
                self.assertEqual(vascular.fetch(root, "https://example.invalid/" + name), path)
                path.write_bytes(bad)
                with self.assertRaisesRegex(ValueError, "SHA-256 mismatch"):
                    vascular.fetch(root, "https://example.invalid/" + name)
                with self.assertRaisesRegex(ValueError, "No pinned digest"):
                    vascular.fetch(root, "https://example.invalid/unregistered.xpt")
                get.assert_not_called()
                self.assertEqual(path.read_bytes(), bad)
