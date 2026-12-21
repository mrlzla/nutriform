# Physiological consistency in the Hall feeding trials

The Hall ward releases support three comparisons. Food composition fields satisfy the reported mass bounds. Room calorimetry provides a separate measurement of energy expenditure on days with a matched food log. The 14-day UPF energy balance estimates differ from estimated change in body energy stores, especially during the unprocessed diet. The published DLW calculation partly depends on DXA, so this is a discrepancy between estimates with shared inputs. [Hall et al. 2019, Table 2 and Methods](https://www.sciencedirect.com/science/article/pii/S1550413119302487) · [Hall et al. 2021, Methods](https://www.nature.com/articles/s41591-020-01209-1)

## Food mass and energy

Across 560 UPF and 447 LCLF food days, estimated total water stayed within total consumed mass and the water excluded for energy density stayed within total water. In LCLF, the sum of reported protein, carbohydrate and fat grams stayed within estimated dry mass on all 447 days. Total food energy agreed with the sum of the three released macronutrient energy values within 1 kcal on all 1,007 days. These checks exercise the mass relationships and internal accounting of the weighed-food records and nutrient database estimates. The food composition values share inputs and have no independent chemical assay in these panels. [Hall et al. 2019, Diets](https://www.sciencedirect.com/science/article/pii/S1550413119302487) · [Hall et al. 2021, Diets](https://www.nature.com/articles/s41591-020-01209-1)

The 9 kcal/g dry-mass screen flagged no days. This is a coarse screen under the general food energy factors, which assign 9 kcal/g to fat, the highest of the three factors. Dividing the released protein, carbohydrate and fat kcal by 4, 4 and 9 gives a more restrictive screen. Those implied grams exceeded estimated dry mass on 37 of 280 processed-diet days. LCLF provides a direct check of the conversion assumption. Applying 4, 4 and 9 to reported grams disagreed with the released kcal by more than 1 kcal on 445 of 447 days, with mean released-minus-reconstructed differences of −56 kcal/day on LC and −71 kcal/day on LF. Food-specific energy factors, fiber treatment and database estimates affect these comparisons. The 37 days show a mismatch under the general-factor conversion and do not establish physical infeasibility or source errors. [USDA Standard Reference 25, food energy and carbohydrates](https://www.ars.usda.gov/ARSUserFiles/80400525/Data/SR25/sr25_doc.pdf) · [FAO/INFOODS energy conversion factors](https://www.fao.org/4/i3089e/i3089e.pdf)

All rows that compare chamber intake with the dated daily food log agree within 0.000001 kcal/day. These columns store the same intake estimate. The checks that reconstruct the UPF storage rate and closure gap from their component fields agree within 0.000001 kcal/day in all complete periods. Those reconstructions share their inputs with the released values.

## Separate measurement channels on chamber days

The food logs estimate energy intake from food weights and composition. The respiratory chamber estimates expenditure from gas exchange with protocol-specific corrections. Their difference estimates the energy available to change body stores or leave through losses outside the respective metabolizable-intake and expenditure conventions. There are no matching chamber-day changes in body energy stores in this audit, so either sign is physiologically possible. Chamber sessions sample specific days and menus. UPF, for example, used dedicated chamber-day meals, and its chamber intake contrast differs from its full-period ad libitum intake contrast. [Hall et al. 2019, Energy Expenditure and Respiratory Quotient](https://www.sciencedirect.com/science/article/pii/S1550413119302487) · [Hall et al. 2021, Indirect Calorimetry](https://www.nature.com/articles/s41591-020-01209-1)

| Diet | Participants | Matched days | Intake | Expenditure | Intake − expenditure |
| --- | ---: | ---: | ---: | ---: | ---: |
| UPF processed | 20 | 40 | 2,651 | 2,336 | +315 ± 113 |
| UPF unprocessed | 20 | 40 | 2,627 | 2,284 | +343 ± 92 |
| LCLF low carbohydrate | 16 | 32 | 2,800 | 2,281 | +518 ± 203 |
| LCLF low fat | 16 | 30 | 2,083 | 2,113 | −30 ± 131 |

Energy values are in kcal/day. Diet means give equal weight to each participant’s mean across their available matched days. The paired diet differences in chamber balance were −28 ± 77 kcal/day for processed minus unprocessed and +548 ± 119 kcal/day for LC minus LF. SEs use participant means, or paired participant contrasts for the differences. The LCLF release used by this repository contains 16 of the 20 participants in the paper. Its 63 chamber records include one low-fat chamber record with measured expenditure and missing intake. The balance uses the 62 records with both quantities and retains the available visit of each participant. [Hall et al. 2021](https://www.nature.com/articles/s41591-020-01209-1) · [LCLF OSF release](https://osf.io/2c3sz/)

## Fourteen-day UPF energy closure

With a consistent system boundary, true metabolizable intake minus true expenditure equals true change in stored energy over the same period. Here food energy comes from weighed intake and database estimates. The expenditure estimate converts DLW-derived CO₂ using a respiratory quotient adjusted with DXA-derived energy imbalance. The authors also describe using DXA fat-free mass to adjust isotope-derived body water in some cases. The storage estimate applies 9,300 kcal/kg fat mass and 1,100 kcal/kg fat-free mass to changes inferred from DXA. The released storage rate divides those inferred energy changes by the nominal 14-day period. The script verified the rate against the unadjusted changes in the source table. Scan timing varied, and the separate Figure 3D table scales its displayed composition changes to 14 days. Scale weight alone cannot supply an energy-store change because it includes water and other mass whose energy content varies. [Hall et al. 2019, Body Composition and Energy Expenditure via Doubly Labeled Water](https://www.sciencedirect.com/science/article/pii/S1550413119302487) · [UPF OSF release and SAS notes](https://osf.io/fsqb7/)

| Diet | Complete periods | Intake − DLW expenditure | Estimated storage rate | Closure gap |
| --- | ---: | ---: | ---: | ---: |
| UPF processed | 19 | +417 | +307 | +111 ± 111 |
| UPF unprocessed | 18 | +162 | −220 | +382 ± 92 |

The closure gap subtracts the estimated storage rate from the estimated intake-minus-expenditure balance for the same person and diet. The unprocessed arm’s intake-minus-expenditure estimate is +116 kcal/day across all 19 DLW records and +162 kcal/day among the 18 also having DXA. The matched gap reproduces the paper's +382 kcal/day estimate, well above the numeric replay tolerance. The published uncertainty reflects between-participant variation. It does not quantify systematic error in nutrient estimates, DLW or DXA. Differences in digestibility or losses, uncertainty in estimating expenditure, and imprecision in short-period body-composition changes all affect closure. The measured inputs cannot identify which contributed to the gap. This audit fits no model and uses the storage and expenditure estimates as released. [Hall et al. 2019, Energy Expenditure and Respiratory Quotient](https://www.sciencedirect.com/science/article/pii/S1550413119302487)

## Reproduction

Run from the repository root with its Python dependencies installed.

```sh
python -B scripts/physiology_audit.py --prepare > /tmp/physiology-audit.csv
cmp /tmp/physiology-audit.csv docs/physiology-audit.csv
python -B -m unittest discover -s scripts -p 'test_physiology_audit.py' -v
```

`--prepare` reuses the repository’s pinned OSF archives and extracts the ignored `data/build/feeding/physiology-audit.tsv`. It joins chamber and intake records by participant and date, checks diet agreement, and joins UPF DLW and DXA by participant and diet. Normal replay reads only the TSV. The participant replay runs with the prepared TSV and skips in public CI when it is absent. The [aggregate CSV](physiology-audit.csv) reports coverage as `available` and `used` for each comparison. Flags count observations below the negative tolerance for `below`, or outside the symmetric tolerance for `absolute`. The 0.01 g and 1 kcal screens are numerical reporting thresholds, and 0.000001 kcal allows serialization and arithmetic error in replayed identities. These are not limits for measurement uncertainty. Energy balance rows omit flags because the measurements do not support a physical-feasibility cutoff.
