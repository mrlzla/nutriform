# Food processing and muscle mitochondrial function

See the [six adaptation models and their excluded-study results](ADAPTIVE_PROCESSING.md) for the next set of tests.

The human ultra-processed food (UPF) trials reviewed here measured energy intake, body weight or other metabolic outcomes. The effect of assigning these menus on muscle mitochondrial function remains unmeasured in those trials. The quantitative test below uses muscle samples from exercise studies to check whether a directly measured change transfers between cohorts. [Hall 2019](https://pmc.ncbi.nlm.nih.gov/articles/PMC7946062/), [Hamano 2024](https://pubmed.ncbi.nlm.nih.gov/39267249/), [Dicken 2025](https://www.nature.com/articles/s41591-025-03842-0)

## Direct measurement and study transfer

Both exercise studies used high-resolution respirometry in permeabilized fibers from the vastus lateralis. The assay measures oxygen flux with malate, octanoylcarnitine and ADP supplied, estimating oxidative phosphorylation supported by a fatty-acid substrate under those conditions. The outcome is the study-reported percentage change from its own baseline. This tissue-level measurement can reflect both the amount of mitochondria in the sample and their individual respiratory capacity. [Hoffmann 2020, Fig. 2](https://doi.org/10.1210/clinem/dgaa571), [Marchant 2022, section 2.5 and Fig. 7](https://pmc.ncbi.nlm.nih.gov/articles/PMC9369322/)

| Role | Cohort and intervention | Observed change | Prediction |
| --- | --- | ---: | ---: |
| Calibration | Hoffmann 2020, 25 sedentary adults with obesity and without diabetes. Eight weeks of supervised endurance training. | +45.0% | +45.0% by calibration |
| Held-out study | Marchant 2022, six weeks of supervised single-leg intervals. Exercise arm of a randomized comparison with heat and sham. Figure 7 reports 9–10 samples per group. | +29.5% | +33.75% |

The rule transfers the Hoffmann change after multiplying by `target weeks / 8`. At six weeks it gives `45 × 6/8 = 33.75%`. The scenario range extends to 45.0%, the result of directly reusing the eight-week response. Against the 29.5% observation, absolute error is 4.25 percentage points for the duration-scaled rule, 15.5 for the fixed change and 29.5 for predicting zero change. The numerical range captures sensitivity to the choice of transfer rule. [Lean benchmark](../NutriForm/Validation/ProcessingMito.lean)

Both programs scheduled three sessions per week, with different duration, intensity, muscle recruitment and participant characteristics. One calibration study sets the scale for the proportional rule. Estimating a time course or population modifiers would require further data. The score compares predicted and observed group-average changes within the exercise arm. [Hoffmann 2020](https://doi.org/10.1210/clinem/dgaa571), [Marchant 2022, §§5.1–5.3](https://pmc.ncbi.nlm.nih.gov/articles/PMC9369322/)

## What human feeding studies measured

| Intervention | Mitochondrial function measured | Result and applicability |
| --- | --- | --- |
| Seyssel 2014, 56 days of roughly 30% excess energy via lipid-enriched food. Thirty-nine healthy men enrolled and 16 contributed fiber respirometry. | ADP-stimulated respiration under glutamate, malate and succinate, normalized to permeabilized fiber dry mass. | State 3 and state 4 oxygen flux rose while their ratio fell. This combination illustrates how higher oxygen consumption and tighter coupling can diverge. [Seyssel 2014, Fig. 3](https://doi.org/10.1210/jc.2013-4379) |
| Toledo 2018, eight weeks at 40% above baseline energy requirements with a diet providing 44% of energy from fat. Twenty-six healthy adults. | Respiration in isolated mitochondria from muscle biopsies, with a separate in vivo phosphorus magnetic resonance spectroscopy estimate of maximal ATP synthesis from phosphocreatine recovery. | No statistically detectable change in respiration or estimated maximal ATP synthesis. Twenty-one participants contributed respirometry and 24 contributed the in vivo measurement. Post-intervention assessments followed a return to energy balance. [Toledo 2018, Fig. 5](https://pmc.ncbi.nlm.nih.gov/articles/PMC5770194/) |
| Leckey 2018, five-day high-fat versus isocaloric high-protein feeding with carbohydrates restricted in both periods. Eight trained cyclists also exercised daily. | Muscle fiber respirometry under multiple substrate conditions. | Changes depended on substrate and timing. The high-fat period reduced ADP-stimulated flux supported by octanoylcarnitine and pyruvate relative to the high-protein period. This contrast pertains to the tested macronutrient substitutions in training cyclists. [Leckey 2018, Table 2 and Fig. 5](https://researchonline.ljmu.ac.uk/id/eprint/7985/) |

The overfeeding studies used pre/post comparisons with different energy surpluses, assays, substrates and denominators. They provide evidence about deliberate nutrient overload. Hall randomized participants to menus eaten ad libitum and measured 508 kcal/day greater intake on the UPF menu. The Hall contrast has a different exposure, duration and endpoint, so it leaves the muscle response to the observed excess intake unidentified. [Seyssel 2014](https://doi.org/10.1210/jc.2013-4379), [Toledo 2018](https://pmc.ncbi.nlm.nih.gov/articles/PMC5770194/), [Hall 2019](https://pmc.ncbi.nlm.nih.gov/articles/PMC7946062/)

## Interpretation of the readouts

- Biopsy respirometry measures oxygen consumption under specified substrates and conditions. Maximal ATP synthesis estimated from post-exercise phosphocreatine recovery measures a related aspect of function in living muscle. Respiration, coupling, ATP synthesis and tissue mitochondrial content answer different questions. [Seyssel 2014](https://doi.org/10.1210/jc.2013-4379), [Toledo 2018](https://pmc.ncbi.nlm.nih.gov/articles/PMC5770194/)
- Body weight, energy intake, respiratory quotient, insulin sensitivity, citrate synthase, mitochondrial DNA and transcript abundance provide information about energy balance, whole-body fuel use, metabolism or mitochondrial content. Toledo observed higher fasting insulin and higher expression of several mitochondrial genes alongside no statistically detectable change in the functional assays. Such measures alone leave mitochondrial respiration undetermined. [Hall 2019](https://pmc.ncbi.nlm.nih.gov/articles/PMC7946062/), [Toledo 2018](https://pmc.ncbi.nlm.nih.gov/articles/PMC5770194/)
- A randomized UPF/minimally processed menu comparison with baseline and follow-up respirometry or phosphocreatine recovery could estimate the total menu effect on that muscle outcome. An energy-matched comparison would help test whether a difference persists when intake is held constant. Testing specific processing steps or ingredients would require manipulating them within otherwise matched menus.

## Direct blood-cell measurements in a study of food processing

The [UFO study, Figures 4 and 5](https://www.nature.com/articles/s41598-023-39566-9) compared 53 children with obesity and 100 controls. The group with obesity reported more UPF and also more total energy, fat, saturated fat and protein. The researchers measured respiration in peripheral blood mononuclear cells from a subset of ten children per group, matched for age and sex. Basal oxygen consumption was 46% lower, maximal consumption 64% lower and ATP production 50% lower in the obesity group. These are **cross-sectional differences by obesity status**. They cannot establish the change caused by UPF.

In a separate laboratory comparison, exposing cells from controls to advanced glycation end products reduced several respiratory measures. The exposure took place outside the body. There is no validated conversion here from eating a portion of heated food to the concentration reaching circulating cells or muscle. Neither experiment supplies a longitudinal UPF coefficient for the muscle model.
