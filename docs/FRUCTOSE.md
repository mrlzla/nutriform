# Acute fructose routing

`NutriForm.Insulin.Fructose.route` consumes grams of fructose arriving from one serving for absorption and first-pass handling. The input represents fructose carbon made available to this routing step after any upstream losses. A model serving is treated as fully absorbed. Negative inputs return `none`. Every modeled branch scales linearly with the arriving dose. The tracer data anchor fractions at particular test servings and give limited support for a nonlinear dose curve. Applying the same fractions to other doses, foods, or patterns of feeding is an extrapolation.

The route tracks fructose carbon in grams of carbohydrate equivalent. One gram equivalent carries the same carbon as one gram of the fructose input. For example, 30 g produces the following routing budget.

| Branch | Share of input | g carbohydrate equivalent |
|---|---:|---:|
| Systemic glucose appearance | 19.0% | 5.70 |
| Hepatic glycogen synthesis | 15.0% | 4.50 |
| Lactate production | 20.0% | 6.00 |
| De novo fatty-acid synthesis | 0.5% | 0.15 |
| Other | 45.5% | 13.65 |
| **Total** | **100.0%** | **30.00** |

First-pass splanchnic capture is 25.65 g equivalent in the example. It includes the four modeled branches and 9.30 g of unmodeled captured carbon. The 4.35 g equivalent of unconverted systemic fructose is the rest of **Other**. Splanchnic capture combines intestinal and hepatic handling. The data used here leave the organ split unidentified. The fatty-acid branch is a fructose-carbon allocation and can include both organs. Glycogen represents hepatic deposition. The allocations are per serving, so a downstream model can set storage capacity, timing, recycling, or oxidation separately.

Run `lake exe nutriform ir fructose` for study comparisons and `lake exe nutriform ir fructose 30` for the worked dose. The [combined model](TRANSFER.md) consumes the branch outputs and accounts for later oxidation and storage.

## Human calibration

- **First-pass extraction.** Francey et al. studied nine healthy adults for four hours after a drink with 30.4 g each of fructose and glucose, using oral and intravenous fructose tracers. Under the authors' complete-absorption assumption, 14.5% ± 0.8 percentage points escaped first-pass splanchnic extraction, or 4.4 ± 0.2 g (mean ± SEM). The route uses the reported percent and its complement, 85.5% capture. At 30.4 g it gives 4.408 g escape. See the abstract, Methods and Results. [Francey et al., 2019](https://pubmed.ncbi.nlm.nih.gov/30661675/)
- **Systemic glucose.** Theytaz et al. used oral uniformly labeled fructose and an intravenous glucose tracer in eight healthy adults. The Fr + G arm contained 0.5 g/kg fructose, 0.5 g/kg glucose, and fat and protein. At the arm's mean body weight of 63.6 kg, the nominal mean fructose dose was 31.80 g. The fitted coefficient is the reported six-hour systemic appearance of fructose-derived glucose, 19.0% ± 1.5 percentage points of ingested fructose. The code uses the study's reported fractional endpoint and calculates the nominal serving from weight and dose. See §2.2, Table 2, the abstract, and §4.1. [Theytaz et al., 2014](https://www.mdpi.com/2072-6643/6/7/2632)

The four-hour escape value and six-hour glucose value come from different experiments. Using both as branch coefficients assumes the oral cohorts and windows are close enough for a mixed-serving carbon budget. The tracer endpoint reflects cumulative systemic appearance. It does not specify the glucose delivery curve, net change in total glucose production, or an end-of-window glucose pool. Delarue et al. observed that fructose-derived glucose appearance was accompanied by suppression of other glucose production. See pp. 342–344, Results and Discussion. [Delarue et al., 1993](https://link.springer.com/content/pdf/10.1007/BF00400238.pdf#page=5)

## Allocations informed by tracer findings

- **Hepatic glycogen, 15% assumption.** Coss-Bu et al. tracked fructose label in urinary acetaminophen glucuronide after fructose with and without glucose. The co-ingestion arm supports conversion to hepatic glycogen precursors. Décombaz et al. measured net liver glycogen synthesis of 8.1 ± 0.6 g/h with maltodextrin plus fructose versus 3.7 ± 0.5 g/h with maltodextrin plus glucose during 6.5 hours of post-exercise recovery. These endpoints support a glycogen branch and leave the fraction of the resting serving's fructose carbon allocated to it uncertain. See Coss-Bu et al., Results and Discussion, and Décombaz et al., abstract Results. [Coss-Bu et al., 2009](https://pmc.ncbi.nlm.nih.gov/articles/PMC2730655/), [Décombaz et al., 2011](https://pubmed.ncbi.nlm.nih.gov/21407126/)
- **Lactate, 20% assumption.** Theytaz et al. attributed about 15% of circulating lactate to fructose but lacked lactate turnover measurements to determine a fraction of the fructose dose. Lecoultre et al., Table 3, estimated fructose-derived lactate appearance at 28% of the fructose ingestion rate during minutes 100–120 of steady cycling with glucose and fructose, with 25% of the ingestion rate appearing as oxidized fructose-derived lactate. The route uses 20% as a scenario allocation for lactate production in the mixed meal. See Theytaz et al., §4.1, and Lecoultre et al., p. 1078. [Theytaz et al., 2014](https://www.mdpi.com/2072-6643/6/7/2632), [Lecoultre et al., 2010](https://citeseerx.ist.psu.edu/document?doi=524e62d9121469928603ac972bb80f7bbc518a4a&repid=rep1&type=pdf#page=8)
- **De novo lipogenesis, 0.5% assumption.** Chong et al. recovered approximately 0.05% of labeled sugar in newly synthesized circulating lipoprotein fatty acids at 240 minutes and estimated less than 1% of the ingested sugar would appear in VLDL triglycerides over the experiment. The same study's 0.4% estimate concerns the composition of circulating VLDL triglycerides. Theytaz et al. found label in both VLDL and chylomicron palmitate, without a total fructose-to-fat flux estimate. The model's 0.5% represents a small acute allocation of fructose-derived carbon to fatty acids. The circulating tracer results leave tissue retention uncertain. See Chong et al., Results and Discussion, and Theytaz et al., §4.1. [Chong et al., 2007](https://www.sciencedirect.com/science/article/pii/S0002916523281058), [Theytaz et al., 2014](https://www.mdpi.com/2072-6643/6/7/2632)

The Lean partition assigns each input carbon equivalent to one modeled branch. A label counted in glucose or lactate appearance can later be oxidized to breath CO₂ or recycled. For example, Theytaz et al. reported 32.2% six-hour recovery as CO₂ with fructose and glucose and 36.6% with fructose in the corresponding meal without glucose. These percentages describe downstream tracer endpoints that overlap earlier appearance. The model leaves oxidation and later recycling to the consumer of the routing budget. See the abstract and §4.1. [Theytaz et al., 2014](https://www.mdpi.com/2072-6643/6/7/2632)

## Excluded glucose observations

The test predicts the six-hour cumulative systemic appearance of fructose-derived glucose as a percentage of ingested fructose dose. The baseline sends the entire fructose dose into systemic glucose, predicting 100% on the same endpoint. Its error measures the consequence of equating fructose arrival with glucose arrival.

| Arm excluded from calibration | Nominal fructose (g) | Observed (%) | Model (%) | Baseline (%) | Model absolute error (pp) | Baseline absolute error (pp) |
|---|---:|---:|---:|---:|---:|---:|
| Theytaz Fr, with fat and protein | 31.85 | 26.5 | 19.0 | 100.0 | 7.5 | 73.5 |
| Delarue 0.5 g/kg, fructose in water | 29.90 | 54.0 | 19.0 | 100.0 | 35.0 | 46.0 |
| Delarue 1 g/kg, fructose in water | 59.80 | 50.7 | 19.0 | 100.0 | 31.7 | 49.3 |
| **Unweighted mean absolute error** | | | | | **24.73** | **56.27** |

The Theytaz Fr test shares participants with the calibration arm and omits co-ingested glucose. The two Delarue tests use a separate six-person cohort and naturally enriched fructose in water. Delarue's nominal serving sizes use the mean weight of 59.8 kg and the two reported g/kg doses. The study reports the conversion fractions as 54.0% and 50.7%, with a nonsignificant difference between doses. All three checks underpredict, especially the pure-fructose tests. The checks quantify transfer of the mixed-serving glucose coefficient across meal contexts. They leave the other branch coefficients unvalidated. See Theytaz et al., abstract and Table 2, and Delarue et al., pp. 338–339 and p. 342, Glucose turnover and glucose production from fructose. [Theytaz et al., 2014](https://www.mdpi.com/2072-6643/6/7/2632), [Delarue et al., 1993](https://link.springer.com/content/pdf/10.1007/BF00400238.pdf#page=5)

`NutriForm.Insulin.Fructose.summary` calculates the fitted and excluded glucose predictions, baseline comparisons, and first-pass replay. `FructoseProofs.lean` proves exact conservation, nonnegativity, and agreement between the first-pass annotations and the overall budget using rational arithmetic.
