# Gastric retention, appetite hormones, hunger, and subsequent intake

`NutriForm.Validation.IntegratedAppetite` links observations from the same controlled oral-preload visit. Participants consumed a flavored-water control or a caloric drink, had serial ultrasound, blood, and visual analogue scale measurements, and ate an ad libitum buffet at 180–210 minutes. The benchmark uses the 60- and 180-minute pre-buffet observations, then scores hunger at both times and energy consumed at the buffet.

## Trial data

| Study | Arms and participants | Values used |
| --- | --- | --- |
| Calibration, ACTRN12611000706976 | Eight younger men and eight younger women, each studied under control, 30 g whey, and 70 g whey | Table 1 percentage emptied at each time, Table 2C subgroup GLP-1 at 60 minutes, and exact reported control meal energy. Approximate subgroup values from Figures 1, 2 and 4 supply caloric-arm meal energy, hunger, ghrelin and CCK at both times, and GLP-1 at 180 minutes. One younger man's GLP-1 data were unavailable. [Giezenaar et al., *Nutrition & Diabetes* (2018)](https://doi.org/10.1038/s41387-018-0048-7) |
| Holdout, ACTRN12614000846628 | Thirteen younger men and thirteen older men, each studied under control, 70 g whey (P280), an isoenergetic mixed drink (M280), and a higher-energy mixed drink (M504) | Buffet energy comes from Table 2 in the combined report. Young: retention from Table 2, 180-minute hormones from Table 3, 60-minute hormones from Figure 2 and hunger from Figure 3A. Older: retention from Table 1, 180-minute hormones from Supplementary Table S1, 60-minute hormones from Figure 3 and hunger from Supplementary Figure S1. [Combined trial report (2020)](https://doi.org/10.3390/nu12041008), [younger group (2018)](https://doi.org/10.3390/nu10101451), [older group (2018)](https://doi.org/10.3390/nu10020113), [older group supplement](https://mdpi-res.com/d_attachment/nutrients/nutrients-10-00113/article_deploy/nutrients-10-00113-s001.pdf) |

Digitized values were read from the plotted mean markers against the axes. Their nominal rounding is 1 mm for hunger, 50 pg/mL for ghrelin, 0.1 pmol/L for CCK, 1 pmol/L for GLP-1, and 5 kcal for buffet energy. Marker overlap and plot resolution can affect the reading beyond rounding. Retention is 100 minus the reported percentage emptied. The holdout publication removed scans for two younger and four older men because of image quality. The early and late means in each contrast belong to the same trial condition and subgroup. They cannot recover the participant-level covariance. The two 2018 age-specific reports repeat the groups in the 2020 report and count as one study.

The 2020 supplement contains a CONSORT diagram, and the 2018 older-group supplement contains summary results. The participant files for the sourdough [SPAR](https://zenodo.org/records/12567690) and [SUPPRESS](https://zenodo.org/records/13732215) studies are restricted. SPAR measured C-peptide and its paper reports that ghrelin, GLP-1, and PYY were omitted. The public Hall diet records provide a complementary appetite panel, with no gastric emptying series to link into this fit. [Chatonidi et al. (2024)](https://doi.org/10.1016/j.crfs.2024.100956), [Hall diet study data](https://osf.io/fjykq/)

## Calibration and transfer

Each prediction uses a treatment–control comparison at the same time within the same subgroup. Higher treatment retention increases the gastric contrast. The hormone index averages the fractional reduction in ghrelin and fractional increases in CCK and GLP-1 against the concurrent control. The joint fit regresses control-minus-treatment hunger on these two features through the origin. A separate through-origin gain uses the calibration trial's measured 180-minute hunger contrasts to estimate the control-minus-treatment buffet energy contrasts. Held-out buffet predictions use inferred hunger built from the measured gastric and hormone inputs. A positive contrast denotes suppression for both outcomes.

`fit .joint calibration` estimates the coefficients. `Fit.hunger` and `Fit.intake` take a `SignalsContrast` and the relevant control values. `suites` exposes both train and test rows for `Benchmark.assess`. `ablation` fits retention alone or the hormone index alone. `intakeComparators` scores two additional predictors, measured pre-buffet hunger and preload calories. Both comparator gains come from calibration.

| Held-out predictor | Hunger MAE, VAS mm | Buffet MAE, kcal |
| --- | ---: | ---: |
| Zero contrast | 6.33 | 52.83 |
| Gastric retention | 6.13 | 52.34 |
| Three-hormone index | 5.96 | 111.13 |
| Gastric retention and hormone index | 6.04 | 163.33 |
| Measured 180-minute hunger | — | 107.16 |
| Preload calories | — | 180.27 |

The joint hunger fit gave coefficients of roughly −16.0 mm per unit of retention fraction and +25.1 mm per unit of the hormone index, with a calibration intake gain of 14.0 kcal/mm. The negative conditional retention coefficient is an association in this small, correlated design. In the holdout, all six joint predictions suppressed intake. Two older-group arms increased mean buffet intake by 48 and 54 kcal. The leave-one-calibration-contrast sensitivity gives joint MAE bounds of 4.96–7.12 mm for hunger and 108.16–219.65 kcal for buffet energy. These are row-wise scenario error bounds with shared fitted coefficients, so the endpoints can combine different omitted arms. They have no sampling-probability interpretation and do not account for figure extraction error.

This evaluates a conditional response to measured gastric and hormonal signals over a three-hour liquid-preload challenge. It leaves individual response variation, causal mediation, prospective prediction from ingredients, and sustained free-living energy intake untested. The small differences among held-out hunger models are sensitive to figure readings. The deterioration of the joint model on buffet intake is much larger and persists across its calibration scenarios.
