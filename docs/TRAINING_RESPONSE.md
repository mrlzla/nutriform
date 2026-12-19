# Longitudinal aerobic training response

Three published supplements supply paired oxygen uptake observations for 250 adults. The response is the follow-up minus the baseline value in mL/kg/min. The public data support study-held-out forecasts based on baseline fitness and a within-study check of age, recorded sex, and baseline activity.

## Studies and extraction

| Study | Paired participants | Protocol | Measurements and eligibility |
| --- | ---: | --- | --- |
| Bonafiglia et al. 2016 | 21 | Each person completed three weeks of sprint interval cycling (SIT) and three weeks of continuous endurance cycling, four sessions per week, with a three-month washout | The S1 workbook reports the relative VO₂peak averages of three tests at each visit. Both periods were matched using the source study ID before removing it. Three dropouts are absent from this workbook. The cohort was recreationally active, with no cycling training or current training program. |
| Renwick et al. 2025 | 37 | Six weeks of low-volume sprint interval cycling (LVSIT) three sessions per week, or no prescribed exercise | The S5 workbook supplies two relative VO₂peak tests per visit in 36 people and one baseline test in one person. Each visit uses its available-test mean. There are 17 training and 20 control participants. Participants were healthy, aged 18–35, and reported less than 150 minutes per week of aerobic physical activity. |
| de Lannoy et al. 2017, Ross et al. trial | 192 | Twenty-four weeks of supervised walking, primarily on a treadmill, five sessions per week. Exercise was prescribed at approximately 50% or 75% of peak oxygen uptake, with two exercise amounts at 50%. | S1 contains 216 records. Analysis uses the 192 with both fitness and mass pairs, spanning 42 controls, 53 low-amount low-intensity, 56 high-amount low-intensity, and 41 high-amount high-intensity participants. The study recruited sedentary adults with abdominal obesity and excluded people already doing two or more planned exercise sessions per week. |

Bonafiglia et al. report nine men and twelve women. Renwick et al. report thirteen men and twenty-four women, with an overall mean age of 22.2 years (SD 2.5). These are cohort summaries. Their paired outcome workbooks omit participant-linked age, sex, and training history. [Bonafiglia study](https://doi.org/10.1371/journal.pone.0167790), [Bonafiglia S1 workbook](https://doi.org/10.1371/journal.pone.0167790.s001), [Renwick study and supporting file S5](https://pmc.ncbi.nlm.nih.gov/articles/PMC12395895/).

The de Lannoy workbook columns `VO2mxV00` and `VO2mxV24` supply absolute oxygen uptake in L/min. The reduction multiplies by 1,000 and divides by the corresponding measured body mass in kg, then rounds the relative values to hundredths. The relative outcome can move through changes in body mass as well as absolute oxygen uptake. The extracted fitness sample reflects paired availability in the workbook. The article applied further eligibility rules for its glucose and insulin analysis, and its reported sample therefore differs. [de Lannoy study](https://doi.org/10.1371/journal.pone.0177095), [de Lannoy S1 workbook](https://doi.org/10.1371/journal.pone.0177095.s001), [Ross cardiorespiratory trial report](https://pubmed.ncbi.nlm.nih.gov/26455890/).

## Out-of-study performance

The model predicts raw within-person change in each trained arm. The decision to compare the two sprint protocols first reflects their similar cycling modality and low-volume interval design. The 24-week high-amount high-intensity treadmill arm provides a separate stress test with a different intervention and population. Each forecast freezes all parameters before reading the receiving study's outcomes. The three models are zero change, the fitted study's mean change, and an ordinary least-squares line with baseline fitness as the single predictor. The line's baseline coefficient can reflect regression to the mean and mathematical coupling because the baseline enters both the predictor and the outcome.

| Fit → held-out study | Held-out n | Zero-change MAE | Mean-change MAE | Baseline-adjusted MAE | Baseline-adjusted bias | Residual band hits |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Bonafiglia SIT → Renwick LVSIT | 17 | 5.562 | 4.376 | 2.997 | −2.164 | 10/17 |
| Renwick LVSIT → Bonafiglia SIT | 21 | 2.730 | 4.601 | 4.244 | +3.913 | 9/21 |
| Bonafiglia SIT → de Lannoy high-amount high-intensity | 41 | 8.083 | 6.986 | 4.364 | −3.095 | 20/41 |
| Renwick LVSIT → de Lannoy high-amount high-intensity | 41 | 8.083 | 3.910 | 3.771 | −2.166 | 25/41 |

Bias is mean prediction minus observation. The residual band adds and subtracts the nearest-rank 80th percentile of the absolute errors obtained by leaving out one training participant at a time. This gives an empirical measure of performance and width. Its external coverage depends on the transfer setting. The CSV also records the number of people outside the fitted baseline fitness range, which is 25 of 41 for Bonafiglia → de Lannoy. The reverse cycling fold has lower MAE under zero change than either fitted model.

In the de Lannoy exercise arms, 137 of the 150 fitness pairs have baseline accelerometry. The same 137 people contribute to both models in five fixed folds, allocated by index modulo five after sorting within arm by baseline fitness. Each fold fits on the other four. Adding age, recorded sex, and baseline daily activity epochs to the randomized arm and baseline fitness gives MAE 3.001 and RMSE 3.806, versus MAE 2.982 and RMSE 3.824 for arm and baseline alone. Baseline activity represents a week of monitoring, a limited proxy for training background. The mixed error results and absence of matching covariates in the other studies leave external demographic improvement unverified.

## Participant variability

Bonafiglia's same-person sprint and endurance changes have Pearson correlation −0.109. The study uses different protocols across the two periods, so the correlation describes agreement across different interventions. Each person contributes once to a sprint transport fold.

Renwick's sprint participants have a raw mean change of 5.562 (SD 2.396), and controls have a raw mean change of 0.592 (SD 1.789). The raw difference is 4.971. The study's adjusted Bayesian analysis is a different estimand and gives a relative difference of 5.6 (95% credible interval 2.2–8.1). The difference of sample change variances in the released panel is 2.543 (mL/kg/min)². Interpreting this as excess response variability would require comparable background variation across arms. The RMS duplicate difference divided by √2 estimates a single-test noise SD of 1.372 under independent equal-variance errors. The test-retest metric also includes session differences. The residual bands, observed SDs, and these noise diagnostics therefore quantify different aspects of observed variation. [Renwick results](https://pmc.ncbi.nlm.nih.gov/articles/PMC12395895/).

## Exclusions and access

- HERITAGE has 20-week training phenotypes spanning age and baseline fitness. The primary report makes observations available by author request. [HERITAGE data availability](https://pmc.ncbi.nlm.nih.gov/articles/PMC8380259/).
- PREDICT-HIIT makes participant data available to qualified researchers on request. Its Queen's cohorts list Bonafiglia 2016 and other short Tabata protocols, so the pooled file would require a participant overlap audit before it could serve as a holdout. [PREDICT-HIIT methods and data availability](https://www.frontiersin.org/journals/physiology/articles/10.3389/fphys.2019.00019/full).
- Astorino and Schubert publish participant response classifications in spreadsheet tables and plot individual changes in figures. The class tables lack paired numeric baselines and endpoints. [Astorino and Schubert tables and figures](https://doi.org/10.1371/journal.pone.0097638).
- Renwick's S2 sample-size inputs are from other experiments and include matched power-analysis profiles. Only the observed main-trial workbook S5 enters the panel. Ross's 2015 publication and de Lannoy's 2017 publication analyze the same treadmill trial. [Renwick supporting files](https://pmc.ncbi.nlm.nih.gov/articles/PMC12395895/), [de Lannoy methods](https://doi.org/10.1371/journal.pone.0177095).

## Reproduction

```sh
curl -fL 'https://api.figshare.com/v2/file/download/7021790' -o bonafiglia-s1.xlsx
curl -fL 'https://pmc-oa-opendata.s3.amazonaws.com/PMC12395895.1/SMS-35-e70130-s001.zip' -o renwick-supplements.zip
curl -fL 'https://pmc-oa-opendata.s3.amazonaws.com/PMC5426643.1/pone.0177095.s001.xlsx' -o de-lannoy-s1.xlsx
python3 scripts/prepare_training_response.py bonafiglia-s1.xlsx renwick-supplements.zip de-lannoy-s1.xlsx > /tmp/TrainingResponseData.lean
diff -u NutriForm/Validation/TrainingResponseData.lean /tmp/TrainingResponseData.lean
lake build NutriForm.Validation.TrainingResponse
```

The data reduction copies the numeric observations needed for the analysis and removes source participant identifiers, original row order, and any dates. The Lean module computes fits, errors, and observation summaries from those data. `summaryLines` gives the text report and `reportCsv` exposes study and model aggregates.
