"""Checks for exact endpoint joins, provenance guards and inventory reproduction."""
from collections import Counter
import json
import unittest

from evidence_inventory import DOC, csv_rows, inventory, parse_value, render


class EvidenceInventoryTests(unittest.TestCase):
    def setUp(self):
        self.topics = json.loads((DOC / "claims.json").read_text(encoding="utf-8"))
        self.holdouts = csv_rows(DOC / "claim-holdouts.csv")
        self.stress = csv_rows(DOC / "paper-transfer.csv")
        self.claims = {r["id"]: r for topic in self.topics for r in topic["records"]}

    def rows(self):
        return {r["evidence_id"]: r for r in inventory(self.topics, self.holdouts, self.stress)}

    def test_inventory_archive_and_totals(self):
        published = DOC / "evidence-inventory.csv"
        self.assertEqual(render(), published.read_text(encoding="utf-8"))
        rows = csv_rows(published)
        self.assertEqual(len(rows), 53)
        self.assertEqual(len({r["evidence_id"] for r in rows}), 53)
        self.assertEqual(len({r["cohort"] for r in rows}), 37)
        self.assertEqual(Counter(r["fixed_record_role"] for r in rows),
                         {"training": 13, "test": 14, "none": 26})
        self.assertEqual(Counter(r["interval_status"] for r in rows),
                         {"point only": 28, "entered 95% CI": 25})
        solo = [r for r in rows if r["sole_fixed_calibration_input"] == "yes"]
        self.assertEqual(Counter(r["interval_status"] for r in solo),
                         {"point only": 7, "entered 95% CI": 2})

    def test_endpoints_keep_cohort_link_without_inheriting_transfer(self):
        rows = self.rows()
        for companion, used, role in (
            ("glucose-fructose", "fasting-aeberli", "training"),
            ("sydney-hr", "sydney-chd", "test"),
            ("beach-cumulative", "beach-spf", "test"),
            ("twins-weight", "twins-ldl", "test"),
        ):
            with self.subTest(companion=companion):
                self.assertIn(used, rows[companion]["cohort_companion_ids"].split(" / "))
                self.assertEqual(rows[companion]["fixed_cohort_role"], role)
                self.assertEqual(rows[companion]["fixed_record_role"], "none")
                self.assertEqual(rows[companion]["sole_fixed_calibration_input"], "no")
                self.assertEqual(rows[companion]["fixed_transfer_stress_audit"], "no exact match")
                self.assertEqual(rows[used]["fixed_record_role"], role)

    def test_prior_paper_checks_and_transfer_diagnostics_stay_distinct(self):
        rows = self.rows().values()
        self.assertEqual({r["paper_check"] for r in rows}, {"unknown"})
        audited = [r for r in rows if r["fixed_transfer_stress_audit"] == "paper-transfer.csv"]
        self.assertEqual(len(audited), 14)
        self.assertTrue(all(r["fixed_record_role"] == "test" for r in audited))
        self.assertEqual({r["evidence_id"] for r in audited if r["opposite_forecast_direction"] == "yes"},
                         {"fasting-kuzma", "sleep-rao", "sydney-chd"})

    def test_invalid_interval_shapes_are_rejected(self):
        anchor = self.claims["scc-count"]
        cases = [
            ("0.61 rate ratio (95% CI [0.81, 0.46])", "reversed interval"),
            ("0.61 rate ratio (95% CI [0.7, 0.81])", "estimate outside interval"),
            ("0.61 rate ratio (95% CI [0, 0.81])", "nonpositive ratio"),
            ("0.61 rate ratio (95% CI [0.46, NaN])", "unrecognized estimate or interval"),
            ("0.61 rate ratio", "interval status disagreement"),
        ]
        for value, error in cases:
            with self.subTest(value=value), self.assertRaisesRegex(ValueError, error):
                parse_value(dict(anchor, value=value))

    def test_duplicate_evidence_id_is_rejected(self):
        self.topics[0]["records"].append(self.topics[0]["records"][0].copy())
        with self.assertRaisesRegex(ValueError, "duplicate evidence ID"):
            self.rows()

    def test_missing_locator_is_rejected(self):
        self.claims["scc-count"]["locator"] = ""
        with self.assertRaisesRegex(ValueError, "missing source locator"):
            self.rows()

    def test_same_source_in_two_cohorts_requires_review(self):
        self.claims["scc-first"]["cohort"] = "Mislinked"
        with self.assertRaisesRegex(ValueError, "source assigned to multiple cohorts"):
            self.rows()

    def test_cross_family_fixed_leakage_is_rejected(self):
        self.holdouts[0]["training_cohorts"] = "RISCK"
        with self.assertRaisesRegex(ValueError, "fixed-split leakage"):
            self.rows()

    def test_duplicate_training_cohort_is_rejected(self):
        self.holdouts[0]["training_cohorts"] = "Aeberli / Aeberli"
        with self.assertRaisesRegex(ValueError, "duplicate training"):
            self.rows()

    def test_incomplete_rotation_is_rejected(self):
        self.holdouts = [row for row in self.holdouts
                         if (row["split"], row["excluded_cohort"]) != ("rotate", "Aeberli")]
        with self.assertRaisesRegex(ValueError, "Rotation must cover"):
            self.rows()

    def test_nontrial_design_cannot_enter_either_role(self):
        for evidence_id, design in (
            ("fasting-aeberli", "review of randomized trials"),
            ("fasting-kuzma", "cohort association"),
        ):
            with self.subTest(evidence_id=evidence_id):
                record = self.claims[evidence_id]
                original = record["design"]
                try:
                    record["design"] = design
                    with self.assertRaisesRegex(ValueError, "ineligible transfer design"):
                        self.rows()
                finally:
                    record["design"] = original

    def test_fixed_and_rotating_exclusions_require_same_record(self):
        alternate = dict(self.claims["sydney-chd"], id="sydney-other-copy")
        self.topics[1]["records"].append(alternate)
        for row in self.holdouts:
            if row["split"] == "rotate" and row["excluded_cohort"] == "Sydney":
                row["evidence_id"] = alternate["id"]
        with self.assertRaisesRegex(ValueError, "fixed and rotating endpoints disagree"):
            self.rows()

    def test_transfer_value_must_match_after_allowed_conversion(self):
        for row in self.holdouts:
            if row["evidence_id"] == "toh":
                row["observed"] = "-0.08"
        with self.assertRaisesRegex(ValueError, "transfer value or unit disagrees"):
            self.rows()

    def test_stress_link_rejects_mismatched_comparison(self):
        self.stress[0]["forecast"] = "1.11"
        with self.assertRaisesRegex(ValueError, "unmatched.*transfer diagnostic"):
            self.rows()


if __name__ == "__main__":
    unittest.main()
