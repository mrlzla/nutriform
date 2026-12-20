# Evidence inventory for the seven claim topics

The [evidence inventory](evidence-inventory.csv) links 53 claim records to 37 curated cohort or review identifiers and 38 source URLs. Each row gives the comparison scope, endpoint, design, publication locator, point estimate and any interval entered in the catalog. Companion IDs identify records that share a cohort or review, including records from different endpoints, contrasts, time windows or publications. [Claim catalog](claims.json) · [Study comparison design](CLAIMS.md)

| Fixed record role | Records | Entered 95% CI | Point only |
|---|---:|---:|---:|
| Training | 13 | 6 | 7 |
| Held out | 14 | 5 | 9 |
| Outside this transfer | 26 | 14 | 12 |
| Total | 53 | 25 | 28 |

All 25 entered intervals have ordered bounds that contain the estimate. The check uses the displayed numbers and also requires positive estimates and bounds on ratio scales. A point-only entry gives the availability of the matching contrast interval in this catalog. Other estimates or tests in the same paper can use different endpoints or estimands.

## Cohorts, endpoints and calibration

The fixed comparison assigns 27 cohorts across 11 families. The inventory reads each exact used evidence ID from its rotation row and validates the rotation against the fixed assignment. For example, Aeberli calibrates fasting insulin while its clamp result is a companion record. Sydney contributes crude coronary death risk while its published hazard ratio is a companion. The Florida cumulative result and the twins' weight result likewise share their cohorts with different held-out records. The family and training-cohort count describe cohort membership. The record role and sole-calibration flag identify the specific input. [Fixed and rotating splits](claim-holdouts.csv)

Nine families depend on a single calibration cohort each. Seven of those inputs are point-only. Each supplies its family's training mean, so any source extraction or comparator-order error directly changes that mean. The cautious forecast gives one additional unit of weight to the scale's null. Intact source intervals provide useful context even though all forecasts fit the point estimates.

| Family | Sole calibration record | 95% interval in catalog |
|---|---|---|
| Sugar | Aeberli fasting insulin | Point only |
| Fat type | KANWU insulin sensitivity | Point only |
| Lifestyle | Finnish DPS diabetes incidence | Point only |
| Walking | Dunstan glucose incremental area | Point only |
| Sleep | Donga clamp glucose production | Point only |
| Coronary death | Oslo crude coronary death risk | Point only |
| Sunscreen | Vail paired sunburn rating | Point only |
| Meat replacements | SWAP-MEAT LDL cholesterol | Entered |
| Ketogenic diets | Brinkworth LDL cholesterol | Entered |

The design gate accepts individual randomized and randomized crossover trials, including the clinic-randomized Da Qing comparison. Six review records and three observational association records stay outside these fits. The primary-trial design gate is one condition for entry. The curated family still specifies the intervention, endpoint and scale being transferred. Trial packages, populations, follow-up, and assay methods can differ within a family.

## What earlier audits cover

The original-paper numerical replay and internal consistency investigations cover other cohort-and-endpoint combinations. The corresponding `paper_check` field is therefore `unknown` for all 53 records. A check of an insulin measure in one cohort cannot verify an insulin measure elsewhere. [Prepared-panel replay](PAPER_CHECKS.md) · [Internal consistency audit](PAPER_CONSISTENCY.md)

The earlier stress-test ledger reuses the 14 exact fixed exclusions. Its record-level link requires the same cohort, family, training set, unit, null, observed value and forecast. Three linked rows have observed and forecast contrasts on opposite sides of the null. They are Kuzma fasting insulin, Rao clamp glucose production and Sydney crude coronary death risk. The direction comparison diagnoses this forecast. The reversal scenarios use hypothetical input error rates. [Stress-test methods](PAPER_STRESS.md) · [Fixed transfer stress ledger](paper-transfer.csv)

## Reproduction and limits

From the repository root, render to a candidate file, check the archive and run the focused tests.

```sh
python3 -B scripts/evidence_inventory.py > /tmp/nutriform-evidence-inventory.csv
python3 -B scripts/evidence_inventory.py --check
python3 -B -m unittest discover -s scripts -p 'test_evidence_inventory.py'
```

The [generator](../scripts/evidence_inventory.py) uses the committed public exports and Python's standard library. It checks unique evidence IDs, source URL shape, nonempty locators, the design gate, observed values and units, fixed cohort disjointness and complete family rotations. It allows the two documented LDL-C conversions. One source assigned to multiple cohort IDs or an ambiguous cohort spelling requires review. Different URLs can identify the same publication, and cohort overlap between differently labelled studies still needs manual verification. Membership of the reviews and overlap with individual trials or other reviews remain unresolved.

The source links and locators are copied from the registry. Confirming participant overlap, source extraction, interval methods and risks of bias requires review of the original papers or released data. The inventory provides dataset-level checks and traceable provenance. It assigns no numerical reliability or probability of reporting error.
