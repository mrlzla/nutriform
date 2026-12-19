# Mitochondrial adaptation to exercise training

Exercise training can change muscle oxygen flux, respiratory coupling and ATP production by different amounts. It can also change the whole-body switch from fasting to insulin-stimulated fuel use. These benchmarks transfer each measured response between longitudinal human cohorts. The new response curve improved on no change for lipid-supported respiration, ATP production and clamp fuel switching. Linear duration scaling gave the lowest error for respiration, a fixed response gave the lowest error for ATP production, and stable coupling performed slightly better than the transferred coupling response. [Lean model and benchmarks](../NutriForm/Validation/MitoAdaptation.lean)

## Model and calibration

- **Training duration.** The fraction of the asymptotic response reached in `d` days is `d / (d + h)`. For a given assay, the prediction multiplies the observed calibration change by the ratio of target to calibration fractions. The central value of `h` is 28 days, with scenarios at 14 and 56 days. The gain is calibrated to the observed training contrast. The half-response duration is a modeling choice, since a single pre/post estimate leaves the time course unidentified. Program days capture the length of the intervention. They omit differences in session frequency, workload and muscle recruitment.
- **Respiratory capacity and coupling.** Tissue-mass-normalized ADP-stimulated oxygen flux can change through mitochondrial abundance, the capacity of the mitochondria per unit of tissue, or both. Coupling control uses `1 − LEAK/OXPHOS` under specified lipid substrates. LEAK is measured in a separate respiratory state, so this control index differs from measured ATP per oxygen atom. [Hoffmann et al. 2020, Fig. 2](https://doi.org/10.1210/clinem/dgaa571), [Pesta et al. 2011, Table 2 and Fig. 2](https://doi.org/10.1152/ajpregu.00285.2011)
- **ATP production.** Under the same assay conditions, `ATP flux = 2 × O₂ flux × P/O` when P/O is ATP per oxygen atom. The ATP benchmark calibrates directly on substrate-matched bioluminescence data because these cohorts supply measured ATP production and the coupling benchmark supplies a respiratory control index. The equation requires a separately measured or assumed P/O for the same preparation and respiratory state. [Tonkonogi et al. 2000, methods](https://pmc.ncbi.nlm.nih.gov/articles/PMC2270128/), [Wibom et al. 1992, Table 2](https://gih.diva-portal.org/smash/get/diva2%3A540/FULLTEXT01.pdf#page=3)
- **Detraining.** The acquired gain decays by `0.914^d` with time away from training. The daily multiplier is the rounded value of `2^(-1/7.7)`, from a forearm near-infrared spectroscopy recovery curve. The scenarios use daily multipliers 0.90 and 0.94. The test asks whether the fraction retained transfers to leg-muscle ATP production, conditional on the target study's measured end-of-training gain. [Ryan et al. 2013, Fig. 3](https://pmc.ncbi.nlm.nih.gov/articles/PMC3818487/)
- **Metabolic flexibility.** The clamp response is `ΔRER = RER during insulin stimulation − fasting RER`. Its training response is the relative change in ΔRER. Because it integrates whole-body fuel use, the model calibrates this readout directly and has no coefficient that maps muscle oxygen flux or ATP capacity to ΔRER. [Meex et al. 2010, Fig. 3](https://doi.org/10.2337/db09-1322), [Mancilla Fuentes 2022, chapter 6, Fig. 5](https://cris.maastrichtuniversity.nl/ws/files/77709476/c7363.pdf#page=127)

| Benchmark | Calibration data |
| --- | --- |
| Respiratory capacity | Hoffmann, 8 weeks, 25 sedentary adults with obesity and without diabetes. Octanoylcarnitine/malate plus ADP oxygen flux rose 45%. [Fig. 2](https://doi.org/10.1210/clinem/dgaa571) |
| Coupling | Hunter, 8–16 weeks of cycling, with midpoint 12 weeks used as the model input. In the 15 paired biopsies, palmitoylcarnitine/malate mean respiratory control ratio shifted from 2.7 to 2.6. `1 − 1 / mean RCR` is a group-level approximation to the coupling index and gives −1.42 percentage points. [Table 1](https://doi.org/10.1152/japplphysiol.00223.2019) |
| ATP production | Wibom, 6 weeks, 9 healthy men. Assay means of 7.50 → 12.40 for PPKM and 2.43 → 4.27 for PCM, in mmol ATP/min/kg muscle. PPKM supplies pyruvate, palmitoylcarnitine, α-ketoglutarate and malate. PCM supplies palmitoylcarnitine and malate. The model uses ratios of reported cohort means. [Table 2](https://gih.diva-portal.org/smash/get/diva2%3A540/FULLTEXT01.pdf#page=3) |
| Detraining | Ryan, 9 participants, 4 weeks of wrist-flexor training followed by approximately 5 weeks without training. The fitted 7.7-day half-time is scored at the nearest full day against 50% retention. [Fig. 3](https://pmc.ncbi.nlm.nih.gov/articles/PMC3818487/) |
| Metabolic flexibility | Meex, 12 weeks of endurance and resistance training. The normoglycemic cohort showed a reported 7% increase in clamp ΔRER. The separate type 2 diabetes cohort had a 63% increase, used only in the pooled comparator. [Abstract and Fig. 3](https://doi.org/10.2337/db09-1322) |

## Held-out predictions

Respiration, ATP production and ΔRER are reported as percent changes from pre-training. Coupling is the percentage-point change in `1 − LEAK/OXPHOS`. Detraining is the percent of the acquired gain remaining above baseline, `(detrained − pre) / (trained − pre) × 100`.

| Endpoint and cohort | Observed | Model |
| --- | ---: | ---: |
| Respiration, Marchant, six weeks of single-leg intervals | +29.50 | +40.50 |
| Respiration, Pesta, ten weeks of normoxic endurance training, 14.9 → 33.0 pmol O₂/s/mg wet muscle | +121.48 | +48.21 |
| Coupling, Pesta, normoxic endurance, octanoylcarnitine/malate LEAK/OXPHOS 0.52 → 0.37 | +15.00 | −1.36 |
| Coupling, van Schaardenburgh, eight weeks of calf raises or walking in peripheral artery disease, pooled gastrocnemius coupling index about 0.48 → 0.40 | −8.00 | −1.27 |
| ATP, Starritt, PPKM after 5 days and 10 days, 3.26 → 5.03 → 7.70 mmol ATP/min/kg wet muscle | +54.29, +136.20 | +16.50, +28.65 |
| ATP, Starritt, PCM after 5 days and 10 days, 1.62 → 2.50 → 4.24 mmol ATP/min/kg wet muscle | +54.32, +161.73 | +19.12, +33.21 |
| Detraining, Wibom, PPKM, PCM, and pyruvate/malate after 21 days | 55.10, 71.20, 16.67 | 15.13 each |
| Metabolic flexibility, Mancilla Fuentes, 12 weeks of HIIT, water arm and carbohydrate-protein arm | +24.00, +15.00 | +7.00 each |

The capacity data come from vastus lateralis biopsies with matched substrates. Pesta's normoxic endurance arm had eight participants and is used without the hypoxia or resistance arms. The claudication estimate is read approximately from the pooled bars of Fig. 3a and is a transfer to a different clinical population and muscle. Hunter used palmitoylcarnitine, while both coupling tests use octanoylcarnitine. [Marchant et al. 2022, Fig. 7 and §2.5](https://pmc.ncbi.nlm.nih.gov/articles/PMC9369322/), [Pesta et al. 2011, Table 2](https://doi.org/10.1152/ajpregu.00285.2011), [van Schaardenburgh et al. 2017, Fig. 3a](https://pmc.ncbi.nlm.nih.gov/articles/PMC5463401/), [Hunter et al. 2019, methods](https://doi.org/10.1152/japplphysiol.00223.2019)

Starritt trained seven previously untrained adults over ten days and measured ATP production after each five-day block. Wibom's detrained ATP rates were 10.20, 3.74 and 2.40 mmol ATP/min/kg for PPKM, PCM and pyruvate/malate, respectively. Their matching pre-training and trained means for pyruvate/malate were 2.24 and 3.20. The detraining score uses Wibom as a held-out study relative to Ryan. Wibom also calibrates the separate training ATP benchmark. The Mancilla Fuentes data are from a doctoral thesis intervention with 23 overweight or obese adults, with the same exercise prescription in both arms. [Starritt et al. 1999, Fig. 1](https://doi.org/10.1152/jappl.1999.86.2.450), [Wibom et al. 1992, Table 2](https://gih.diva-portal.org/smash/get/diva2%3A540/FULLTEXT01.pdf#page=3), [Mancilla Fuentes 2022, chapter 6, methods and Fig. 5](https://cris.maastrichtuniversity.nl/ws/files/77709476/c7363.pdf#page=117)

### Comparison with simpler predictors

Absolute error is averaged across rows within each study, then across studies. The sensitivity column gives conservative bounds with the stated response-time or retention scenarios. These are engineering scenarios, with no sampling intervals or participant-level validation.

| Endpoint | Held-out studies | Model error | Scenario error bounds | Simpler predictors and errors |
| --- | ---: | ---: | ---: | --- |
| Respiration | 2 | 42.13 | 40.27–43.64 | No change 75.49, fixed +45% 45.99, proportional to days 34.74 |
| Coupling | 2 | 11.55 | 11.49–11.60 | Stable coupling 11.50, fixed Hunter change 11.50 |
| ATP production | 1 | 77.26 | 69.67–82.42 | No change 101.64, fixed substrate response 47.33, proportional to days 89.04 |
| Detraining | 1 | 32.52 | 23.92–38.34 | Full retention 52.35, immediate reset 47.65 |
| Metabolic flexibility | 1 | 12.50 | 12.50–12.50 | No change 19.50, pooled Meex response of +35% 15.50 |

Pesta's larger capacity gain drives the preference for linear transfer across the two respiratory studies. The original Hoffmann-to-Marchant linear prediction of +33.75% also came closer than +40.50% for the six-week trial. The coupling transfer missed Pesta's direction. Starritt's ten-day ATP changes exceeded both the duration model and the fixed six-week Wibom response. The forearm recovery rate underpredicted retention in two of Wibom's assay conditions. The clamp study pair has the same 12-week exposure, so the flexibility test checks transfer of magnitude and provides no test of duration dependence. [Original respiration comparison](PROCESSING_MITO.md), [Lean benchmarks](../NutriForm/Validation/MitoAdaptation.lean)

## Evidence outside the scored transfers

| Study | Relevance and reason for exclusion |
| --- | --- |
| Tonkonogi 2000 | Pyruvate/malate state 3 respiration rose by 40% after six weeks, with no detectable change in P/O. The ATP benchmark uses a different muscle preparation and substrates. The P/O finding establishes why the respiratory coupling proxy should not be substituted for an ATP yield measurement. [Article](https://pmc.ncbi.nlm.nih.gov/articles/PMC2270128/) |
| Phielix 2010 | Ex vivo study on a subgroup of the Meex intervention. Its palmitoylcarnitine assay also added glutamate and, in one state, succinate. Entering it in the same-substrate capacity test would change the assay definition. Meex and Phielix share an intervention. [Article](https://doi.org/10.1007/s00125-010-1764-2) |
| Granata 2016 | Biopsies after normal, high and reduced training volumes show reversibility of respiration. The reduced-volume phase still included five sessions, so it differs from cessation in the retention model. [Article](https://doi.org/10.1096/fj.201500100R) |
| Hansen 2026 | The study found no significant training effect on clamp ΔRER using an isoglycemic protocol. Its high-insulin and fasting table means also summarize different sets of participants. The scores use euglycemic clamp studies with directly reported ΔRER changes. [Results and Fig. 3](https://pmc.ncbi.nlm.nih.gov/articles/PMC13695046/) |
| Seyssel 2014 and Toledo 2018 | Longitudinal overfeeding studies directly measured muscle function, with different energy and macronutrient exposures and assays. They provide distinct evidence on nutrient overload. These exercise calibrations supply no coefficient for overfeeding or processing. [Seyssel et al.](https://doi.org/10.1210/jc.2013-4379), [Toledo et al.](https://pmc.ncbi.nlm.nih.gov/articles/PMC5770194/) |

The UPF feeding comparisons in this repository did not measure longitudinal muscle respiration, coupling or ATP production. The measured exercise response therefore supplies no estimate of the direct effect of assigning a UPF diet. The blood-cell comparison is cross-sectional by childhood obesity status, with a different tissue and exposure. [Processing and mitochondrial evidence](PROCESSING_MITO.md)

## Reproduction

Build `lake build NutriForm.Validation.MitoAdaptation` from the NutriForm directory. The model and study rows use exact rational arithmetic. The table rounds the model outputs and study-level errors to two decimal places. Study values retain the precision of the published sources or the specified figure estimates.

```lean
import NutriForm.Validation.MitoAdaptation

open NutriForm.Validation Benchmark MitoAdaptation

#eval suites.bind (·.mapM assess)
#eval competitorScores.map (·.map (fun (name, s) => (name, s.baseline)))
#eval trainingChange 45 56 42 28
#eval retainedChange 100 0.914 21
#eval atpFlux 10 2.5
```
