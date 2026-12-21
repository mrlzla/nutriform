"""Every library module must be imported by NutriForm.lean, directly or not,
because the build audits axioms only in modules it can reach."""
from pathlib import Path
import re
import unittest

ROOT = Path(__file__).resolve().parents[1]
IMPORT = re.compile(r"^(?:public )?(?:meta )?import (?:all )?(NutriForm(?:\.\w+)*)\s*$",re.M)


class AuditCoverage(unittest.TestCase):
    def test_all_modules_reachable(self):
        files = {".".join(p.relative_to(ROOT).with_suffix("").parts):p
                 for p in (ROOT/"NutriForm").rglob("*.lean")}
        files["NutriForm"] = ROOT/"NutriForm.lean"
        seen,queue = set(),["NutriForm"]
        while queue:
            name = queue.pop()
            if name not in seen:
                seen.add(name)
                queue.extend(IMPORT.findall(files[name].read_text()))
        self.assertEqual(sorted(set(files)-seen),[])


if __name__=="__main__":
    unittest.main()
