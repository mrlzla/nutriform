# NutriForm architecture

The [claim evaluation layer](CLAIMS.md) adds evidence requirements, cross-study comparisons and an offline explorer of the seven questions.

NutriForm separates formally checked implications from empirical estimates. Both run in Lean. Each needs a different kind of evidence.

| Layer | What a successful check establishes | Limits |
|---|---|---|
| Exact rules | The kernel checks theorems about executable definitions for the claim checker, Hall argument, glucose bounds and finite menu search. | The stated assumptions, study scope and transcribed measurements still require review. |
| Model algebra | [MediationProofs](../NutriForm/Validation/MediationProofs.lean) proves identities for rational linear models, including preservation of the total under slope reassignment. | These identities do not verify the [floating-point estimator](../NutriForm/Validation/SequentialMediation.lean), its input data or causal assumptions. |
| Mediation rounding | [evaluateFit_sound](../NutriForm/Validation/SensitivityProofs.lean) bounds both accepted components in integer millionths against the real equation for the decoded fit and exact rational correlation. | This covers the Lean evaluator. The regression, raw bit interpretation, text rendering and browser arithmetic are outside the bound. |
| Data separation | [ReplayProofs](../NutriForm/Validation/ReplayProofs.lean) checks the source split, glucose update timing, mediation training eligibility and the baseline-only forecast. | Study and participant identifiers and timestamps must be correct. Records from the same person under different study aliases cannot be detected by these proofs. |
| Linear systems | [Statistics](../NutriForm/Statistics.lean) proves postconditions for successful QR and Cholesky calls, including finite coefficients and dimensions. | These checks alone give no accuracy or conditioning guarantee. |
| Regression accuracy | [Executable certificate checks](REGRESSION.md) prove unique real optimality of a rational witness and per-coefficient bounds for accepted mediation and glucose population fits. | The guarantee starts with the binary64 inputs and ends before display rounding. Other solvers and estimates require separate analysis. |
| Nonlinear estimation | [Logistic certificates](NONLINEAR.md) enclose the true gradient and bound errors against every real minimizer. [Nonnegative least squares](../NutriForm/Validation/ChallengeProofs.lean) checks optimality on the feasible set. | The probability bound measures numerical deviation from a model output. Prognostic error must be evaluated using actual outcomes. |
| Finite model searches | [Tracer](../NutriForm/Validation/TracerProofs.lean), [disposal](../NutriForm/Validation/DisposalProofs.lean), [adipose](../NutriForm/Validation/AdiposeGridProofs.lean) and [body-mass](../NutriForm/Validation/PersonalMassProofs.lean) proofs relate selected parameters to their candidate grids. | The objectives differ in how much is exact. A finite search says nothing about optimality between grid points. |
| Multiplicity and p-values | [MediationScreenProofs](../NutriForm/Validation/MediationScreenProofs.lean) proves the exact Benjamini–Hochberg and Benjamini–Yekutieli step-up rule. [StudentTailProofs](../NutriForm/Validation/StudentTailProofs.lean) bounds each published p-value against the closed-form t tail. | The t statistics are floating-point. The closed form is taken from Abramowitz and Stegun, not derived from the t density. |
| Recursive updates | [GlucoseUpdateProofs](../NutriForm/Validation/GlucoseUpdateProofs.lean) proves the Sherman–Morrison step and, without decay, equality with the batch ridge fit. An audit checks every held-out update against the exact step. | Decay between meals and the population forecast are outside the proof. |
| Uncertainty and model selection | [Estimator checks](ESTIMATOR_CHECKS.md) verify selected ranks, disjoint splits, interval arithmetic, posterior calculations and conditional optima. | These are numerical guarantees for accepted inputs. Statistical coverage under population shift remains an empirical question. |
| Numerical analysis | Regression tests compare selected fits, forecasts, jackknife estimates and study exclusions with independent calculations. | Passing tests cover the cases exercised. Prediction on a held-out cohort cannot by itself identify a causal pathway. |

The axiom audit counts declarations in imported NutriForm modules and checks their dependencies. Its count includes definitions. It is not a measure of theorem coverage.

### Data and computation

[Main](../Main.lean) routes command families and handles diagnostics. The [insulin resistance dispatcher](../NutriForm/CLI/IR.lean) calls separate modules for the core examples, benchmarks, feeding, dynamics and lifestyle simulations.

The native executable uses packaged coefficients for local replay and sensitivity. Expensive validation fits are evaluated on demand. [Paths](../NutriForm/Paths.lean) resolves application data independently of user-specified input paths. Python prepares external data, performs numerical cross-checks and builds standalone reports. The [build instructions](../README.md#build-and-reproduce) distinguish clean-checkout tests from cohort replication.

For sequential mediation, the [study registry](../data/curated/studies/mediation-paths.tsv) defines the visit pairs and transformations. Lean checks the panel before fitting. [Statistics](../NutriForm/Statistics.lean) supplies the shared mean, standard error, jackknife variance component, Cholesky solver and scaled QR solver with two orthogonalization passes. Each fit must have independent design columns at the specified tolerance. A failed pathway stops publication of the table and identifies the affected group. The [packaged parameters](../data/curated/studies/mediation-fit.tsv) retain full binary64 precision for sensitivity calculations. The rounded CSV is a display artifact.

The [sensor registry](../data/curated/studies/sensor-studies.tsv) determines the reader labels and report columns. The glucose workflow compares each timeline with its predecessor as context fields are added. [AdaptiveBands.splitExcluding](../NutriForm/Validation/AdaptiveBands.lean) removes the held-out study before partitioning the remaining data into training and calibration by study and person. [PersonalGlucose.observe](../NutriForm/Validation/PersonalGlucose.lean) marks each updated state as available 120 minutes after its input meal. The next forecast checks that time before reading the updated coefficients.

The first complete argument asks whether a person must cut dietary carbohydrate to lose body fat. The checked version concerns reported mean fat loss under a controlled energy cut. [Hall 2015](https://pmc.ncbi.nlm.nih.gov/articles/PMC4603544/) supplies a counterexample at that scope. Translating a reported arm mean into an underlying biological quantity requires additional assumptions. [Hall analysis and proof guide](HALL.md)

## Reproduce the results

Use the repository root with the pinned Lean toolchain. On a fresh checkout, `lake exe cache get` fetches prebuilt Mathlib dependencies.

```sh
lake build
lake test
lake exe nutriform diet validate
lake exe nutriform diet validate folds
lake exe nutriform diet validate vascular
lake exe nutriform diet optimize
lake exe nutriform necessity
lake exe nutriform necessity 77 2
lake exe nutriform necessity 463/6 2
lake exe nutriform claims
lake exe nutriform claims 2
lake exe nutriform ir
lake exe nutriform ir --help
lake exe nutriform ir dynamic
lake exe nutriform ir validate
lake exe nutriform ir validate folds
lake exe nutriform ir validate juice
lake exe nutriform ir validate sugars
lake exe nutriform ir validate interactions
lake exe nutriform ir validate mechanisms
lake exe nutriform ir validate meals
lake exe nutriform ir validate regulation
lake exe nutriform ir validate longitudinal
lake exe nutriform ir fit
lake exe nutriform ir transfer 600
lake exe nutriform check cv-events ci 1
lake exe nutriform check cv-death ci 1
```

`lake build` checks the imported findings, the axiom audit and the test target, and builds the CLI. `lake test` repeats the test target. Running the CLI alone only builds its executable dependencies. No paper downloads, Python code or databases are required for these checks after Lean dependencies are available.

[The seven-question evidence guide](EVIDENCE.md) explains the 26 numerical comparisons, their sources and the questions left open. These are selected, manually transcribed inputs. The collection is neither a systematic literature search nor a clinical recommendation.

## How a claim is checked

```mermaid
flowchart TD
    Source["Studies and source snapshots"] --> Prepare["Optional Python inspection"]
    Prepare --> Review["Curator verifies transcription and study scope"]
    Source --> Review
    Review --> Records["Lean records and protocols"]
    User["Scoped question and explicit assumptions"] --> Select
    Records --> Select["Match population, arms, endpoint, time and units"]
    Select --> Gap["Report missing evidence or a design mismatch"]
    Select --> Necessity["Search for an applicable counterexample"]
    Select --> Numerical["Compute estimate, reported interval or sensitivity range"]
    Model["Physiology and causal assumptions"] --> Numerical
    Numerical --> Verdict["Classify the specified inequality"]
    Model --> Identify["Check what observations identify"]
    Scores["Constraints and explicit objectives"] --> Optimize["Compare feasible choices"]
    Necessity --> Findings["Conditional findings and witnesses"]
    Verdict --> Findings
    Identify --> Findings
    Optimize --> Findings
    Findings --> Audit["Kernel checks for stated theorems"]
    Source --> Panels["Prepared participant panels"]
    Panels --> Estimates["Floating-point estimates"]
    Estimates --> CrossChecks["Numerical checks and cohort exclusions"]
```

There are three distinct levels of conclusion.

1. **Report arithmetic.** Did the study report loss on a diet that preserved total carbohydrate grams? Does a published interval include one? These statements can be checked directly against transcribed values.
2. **Conditional inference.** Would the result survive specified errors in intake and outcome measurement? Can an intervention effect be identified given explicit assumptions about how treatment was assigned? The assumptions are part of the theorem.
3. **Health decisions.** A preferred diet, amount of sunlight or treatment requires a target population, realistic alternatives, clinical endpoints, time horizon and preferences over benefits and harms. The implemented optimization routines accept explicit scores. They supply no default clinical utility.

A new study can change an empirical conclusion. It cannot change a proven implication for fixed premises. Revising the transcription or premises triggers a fresh build.

## Implemented modules

| Concern | Lean modules | Checked result |
|---|---|---|
| Claim and study representation | [Evidence](../NutriForm/Evidence.lean), [Library](../NutriForm/Library.lean), [Questions](../NutriForm/Questions.lean) | Each record carries a source locator, design, population, ordered comparison, time, endpoint and scale. |
| Scope and inference | [EvidenceProofs](../NutriForm/EvidenceProofs.lean), [Findings](../NutriForm/Findings.lean) | Exact matches, cohort exclusion, query correctness, source-specific directions and missing-scope countermodels. |
| Necessary conditions | [Hall](../NutriForm/Hall.lean), [HallProofs](../NutriForm/HallProofs.lean), [Protocols](../NutriForm/Protocols.lean) | Counterexample search and sharp error cutoffs. The 2016 isocaloric switch and 2021 free-intake protocol are screened separately. |
| Physiology | [Model](../NutriForm/Model.lean), [Transit](../NutriForm/Transit.lean), [Bounds](../NutriForm/Bounds.lean), [Glucose](../NutriForm/Glucose.lean) | Mass conservation, admissible transfers, exact absorption bounds and identifiability. [Detailed example](GLUCOSE.md) |
| Insulin resistance | [Energy allocation](../NutriForm/Insulin/Storage.lean), [tissue response](../NutriForm/Insulin/Response.lean), [experiments](../NutriForm/Insulin/Experiments.lean) | Matched-surplus models, hepatic and peripheral clamp responses, adipose throughput, and conditions for identification. [Mechanism and study guide](INSULIN.md) |
| Matched feeding | [Partition](../NutriForm/Insulin/Feeding.lean), [calibration](../NutriForm/Insulin/Calibration.lean), [proofs](../NutriForm/Insulin/FeedingProofs.lean) | Two pathways fit the same observed liver-fat changes but disagree on a pure-glucose extrapolation. [Study and assumptions](FEEDING.md) |
| Dynamic metabolism | [Six-hour transition](../NutriForm/Insulin/Dynamics.lean), [trajectory proofs](../NutriForm/Insulin/DynamicsProofs.lean) | Time-dependent turnover, VLDL export and clearance, glycogen, pancreatic feedback and compensatory oxidation. [Guide and limitations](DYNAMICS.md) |
| Calibration and evaluation | [Training](../NutriForm/Validation/Training.lean), [holdouts](../NutriForm/Validation/Holdout.lean), [proofs](../NutriForm/Validation/Proofs.lean) | Dynamic parameter search, study-disjoint tests and comparison with original and no-change baselines. [Validation report](VALIDATION.md) |
| Movement and sleep | [Context](../NutriForm/Insulin/Context.lean), [proofs](../NutriForm/Insulin/ContextProofs.lean) | Daily activity demand, context-dependent insulin response, and separate cross-study checks of walking breaks and sleep. |
| Beverages | [Drinks](../NutriForm/Insulin/Drinks.lean), [dose fit](../NutriForm/Validation/Beverage.lean), [proofs](../NutriForm/Validation/BeverageProofs.lean) | Matched versus additional carbohydrate, direct fructose sensitivity scenario and a separate Matsuda transfer test. |
| Processing and first pass | [Product profiles](../NutriForm/Insulin/Products.lean), [matrix](../NutriForm/Insulin/Matrix.lean), [fructose](../NutriForm/Insulin/Fructose.lean) | Four half-hour bins, remaining gut stores and a conserved fructose partition. |
| Multi-day integration | [Adaptation](../NutriForm/Insulin/Adaptation.lean), [integration](../NutriForm/Insulin/Integration.lean), [proofs](../NutriForm/Insulin/IntegrationProofs.lean) | Sleep debt, training, surplus and recovery carried across days. Full energy accounting includes delayed carbon. |
| Sugar transfer | [Fitting](../NutriForm/Validation/SugarTraining.lean), [scoring](../NutriForm/Validation/SugarHoldout.lean), [results](TRANSFER.md) | Separate liver and Matsuda targets. HFCS is excluded from liver fitting and used to fit the Matsuda mapping. |
| Nutrient interactions | [Exact regression](../NutriForm/Validation/Interactions.lean), [identification proofs](../NutriForm/Validation/InteractionProofs.lean), [results](INTERACTIONS.md) | Fit study summaries separately for each endpoint. Compare products with additive and curved models on excluded cohorts. Check the recipe design before estimating ingredient effects. |
| Kinetics and uncertainty | [Dose response](DOSE_RESPONSE.md), [fiber](FIBER_KINETICS.md), [factorials](FACTORIAL.md), [calibration](../NutriForm/Validation/Calibration.lean), [validation](MECHANISMS.md) | Separate ingested, unavailable and delayed substrate. Refit the simulator for each mechanism combination. Quantify conditional variation in the acute and two-week readouts. |
| Meals | [Schedule](../NutriForm/Insulin/MealSchedule.lean), [acute fits](../NutriForm/Validation/Meals.lean), [daily transfer](../NutriForm/Validation/MealTransfer.lean), [results](MEALS.md) | Assign drink times and displaced background energy to the daily ledger. Keep meal order, combination effects and participant-level regression on their measured acute endpoints. |
| Vascular and food exposures | [ApoB](APOB.md), [plaque](PLAQUE.md), [dairy](DAIRY_MATRIX.md), [oil](OXIDATION.md), [results](VASCULAR.md) | Integrate measured histories, score IVUS contrasts and keep dietary and oil assays separate from event risk. |
| Combined diet | [Protein](PROTEIN.md), [adipose](ADIPOSE.md), [ketones](KETONES.md), [cholesterol](CHOLESTEROL.md), [ledger](../NutriForm/Insulin/WholeDiet.lean), [proof](../NutriForm/Validation/WholeDietProofs.lean) | Account for protein and ketone energy and adipose redistribution. ApoB particles have separate units. |
| Validation and optimization | [Study scorer](../NutriForm/Validation/Benchmark.lean), [rotating fits](../NutriForm/Validation/StudyFolds.lean), [menu frontier](../NutriForm/Food/Plans.lean), [report](DIET.md) | Compare paired forecasts within endpoint and study. Search energy-matched menus under explicit constraints. |
| Exposure and feedback | [Curve integration](../NutriForm/Insulin/Exposure.lean), [regulation](../NutriForm/Insulin/Regulation.lean), [proofs](../NutriForm/Validation/FeedbackProofs.lean), [results](REGULATION.md) | Compare peak rise and integrated exposure on matched participant data. Test endocrine readouts, dynamic meal sizes and meal phase separately. |
| Longitudinal outcomes | [Reduced panels](../NutriForm/Validation/FollowupData.lean), [nested regressions](../NutriForm/Validation/Longitudinal.lean), [proofs](../NutriForm/Validation/LongitudinalProofs.lean), [results](LONGITUDINAL.md) | Fit on one study and score the same predictors in another. Keep the one-hour diabetes and cardiovascular studies separate from direct peak-plus-AUC comparisons. |
| Food composition | [Catalog](../NutriForm/Food/Catalog.lean), [quantities](../NutriForm/Food/Composition.lean), [mechanisms](../NutriForm/Food/Mechanisms.lean), [proofs](../NutriForm/Food/Proofs.lean) | Serving scales, vitamins, fiber fractions, polyphenols, food processing and explicit interaction scenarios. [Guide](COMPOSITION.md) |
| Generic reasoning | [Checker](../NutriForm/Checker.lean), [Reasoning](../NutriForm/Reasoning.lean) | A predicate with a proof of `ExactBounds` can use the threshold classifier. Both endpoints must be attainable. |
| Study contrasts | [Contrast](../NutriForm/Contrast.lean), [Study](../NutriForm/Study.lean) | The older `hall ERROR` command tests the sign of a steady-rate difference. That is a different question from necessity. |
| Causation | [Causality](../NutriForm/Causality.lean) | Finite probability, observational equivalence, opposite intervention effects, and identification under exchangeability and overlap. |
| Environment | [UV](../NutriForm/UV.lean) | Time alone cannot identify UV exposure. A bound on UV Index yields a sharp dose bound. |
| Diet and objectives | [Macros](../NutriForm/Macros.lean), [MacroProofs](../NutriForm/MacroProofs.lean), [OutcomeTradeoff](../NutriForm/OutcomeTradeoff.lean) | Isocaloric substitutions, finite Pareto frontiers, ranking reversals and robustness to error in lipid contrasts. |

## Contracts and limitations

### A threshold is meaningful only at a particular scale

`Claim` pairs a `Scope` with a `Target` and a rational threshold. The four modes below all ask whether a scalar is at least the threshold. In the CLI, choosing an ID binds the query to that record's scope. Lean callers can construct an independent scope. Exact structural equality includes strings, so even synonymous labels require curation.

| Command after `lake exe nutriform` | What is quantified over |
|---|---|
| `check keto-tg point 0` | The displayed contrast, here a subtraction of rounded percentage changes. |
| `check cv-events ci 1` | Values within the published 95% confidence interval. This checks interval geometry only. |
| `check meat-total randomized 1` | The displayed comparison if drawn from a randomized study or review of trials. A cohort returns a design gap. |
| `check twins-ldl bound 0 13` | Hypothetical values within 13 mg/dL of the estimate. The error budget must be justified separately. |

Ratio measures have a null of one. Signed differences have a null of zero. Absolute-error ranges are clipped at zero for ratios. One percentage point of change is distinct from a relative change of one percent. The numerical core uses exact rational values including parsed finite decimals and fractions. Scale tags guard comparison identity. The types do not yet enforce general dimensional algebra.

`assess_correct` proves that any successful verdict meets `Verdict.Means` for the chosen `Compatible` predicate. Entailed means a nonempty set entirely at or above the threshold. Refuted means a nonempty set strictly below it. Undetermined requires witnesses on both sides. Inconsistent means the set is empty. A missing interval, mismatched scope, negative error, invalid record or inappropriate design gives a separate error. None is evidence for the opposite claim.

For claim queries, exit 0 includes refuted and undetermined claims. Exit 1 indicates an evidence gap or invalid assumptions, and exit 2 indicates a usage error. Research commands also use 1 for failed fitting or invalid model files and 2 for missing or malformed input. Check diagnostics for the specific reason.

### Necessity is a universal implication

For each eligible arm with positive mean loss, did total carbohydrate grams decrease from baseline? `Hall.refutes_iff` proves that the search returns true exactly when the reported implication fails on the eligible arms. A single witness also defeats every larger collection containing that witness. Finding no witness in a small set cannot establish universal biological necessity.

`necessity` reports the measured comparison. `necessity E C` checks whether the witness survives an assumed absolute error E in mean fat loss and C in the carbohydrate change, both in g/day. `robust_iff` proves the exact guarantee for the two independent bounds. The energy cut remains a protocol assumption. A distinct command, `reconcile B D`, intersects the fat-balance and DXA estimates under a shared-outcome assumption. Its discrepancy limits use total grams. A clinical interpretation requires scrutiny of intake, measurement, study design and applicability.

### Identification comes before prediction

The causal model assigns nonnegative rational probability to each combination of actual exposure and both potential binary outcomes. Consistency selects the observed response. Two models with all four observed cells equal to 1/4 have average treatment effects of +1/2 and −1/2. `ate_not_identifiable_with_overlap` proves that even complete observational frequencies plus overlap are insufficient in this model class. With assignment independent of the potential-outcome pair and positive probability of each assignment, `Model.ate_eq_observedRiskDifference` identifies the average effect. These are population-law results. They do not eliminate sampling uncertainty.

Separately, `missing_scope_not_identified` constructs two assignments agreeing on every stored scope but differing across a chosen threshold for an unreported scope, in the absence of bridging constraints. An exact-match failure concerns this library only. Additional studies or justified biological links can resolve it.

### Insulin resistance has two time scales

The [insulin model](INSULIN.md) updates energy stores across blocks of days. A separate fixed-glucose probe reads the resulting hepatic and peripheral half-response concentrations. The storage and clamp insulin inputs can differ. This one-way coupling keeps probe fluxes outside the energy ledger. Three hypotheses use zero, residual energy or all stored energy as the signal for a sensitivity shift.

[Storage invariants](../NutriForm/Insulin/StorageProofs.lean), [response bounds](../NutriForm/Insulin/ResponseProofs.lean) and [identification proofs](../NutriForm/Insulin/ExperimentsProofs.lean) cover conservation, throughput, saturation, observational ambiguity and the extra information supplied by a tracer. The Brøns example is a conditional model check using study means. It is separate from the 26-record comparison index.

The [feeding extension](FEEDING.md) uses an alternative three-pool ledger with daily pancreatic secretion, fatty acid release, retained DNL and spared oxidation. The imposed clamp probe is reused. Fit targets are limited to liver lipid changes and a glycerol contrast. Insulin sensitivity and muscle lipid gains are still hypothetical. A separate pure-glucose comparison exposes a maintenance mismatch.

The [dynamic model](DYNAMICS.md) is a third, independent ledger. It takes an explicit sequence of nonprotein inputs and energy demands. Each step reads the preceding glucose and lipid stores, adjusts insulin, partitions oxidation and books all transfers. The full diet replaces the previous incremental packet input. The intervention and recovery phases share state. `run_balance` proves that stored energy changes by cumulative net intake and oxidation sums to demand. The optional report script only visualizes daily CLI output.

### Calibration is separate from selecting evidence

The [retrospective validation](VALIDATION.md) uses a training module with the study designs, baseline values and training outcomes. Held-out liver-fat changes live downstream. The grid search cannot read them during the primary fit. Secondary folds build the training and test partitions afresh by study. There are no participant records, and early exposure to the literature prevents claims of prospective validation. The calibrated settings are opt-in. The original settings remain the default.

The movement and beverage commands reuse the energy ledger for hypothetical mechanisms. Statistical comparisons use their own endpoints and do not treat a six-hour insulin signal as a Matsuda index or iAUC. Lean proves logical and numerical properties of the encoded summaries. A clinical interpretation requires independent evidence on the measurement and transport assumptions.

### Composition and processing

The [source catalog](../data/foods/README.md) contains separate national and experimental records, including vitamins and their chemical forms. Lean reads the normalized tables on demand. A measured amount, assumed zero, trace, nondetect, censored measurement and unavailable value can be distinguished. The [food CLI](../NutriForm/CLI/Food.lean) scales portions, sums compatible meal amounts and applies USDA retention factors with a supplied processing yield. The offline viewer consumes the same Lean serving calculations.

`food probe`, `food isolate` and `food course` accept explicit component coefficients and pairwise interactions. Missing numerical inputs block a requested term. `course` uses quantified glucose, fructose and sucrose in the integrated model. Vitamin activity, apparent fiber disappearance, inulin fermentation and metabolite peak estimates remain separate measurements. The [worked juice comparison](COMPOSITION.md) shows why a fitted marker coefficient does not identify a causal ingredient. The older validation protocols do not silently inherit these assumptions.

### Combined pathways remain opt-in

`ir course` connects [processing profiles](MATRIX.md), [fructose routing](FRUCTOSE.md) and [adaptation](ADAPTATION.md) in one schedule. The first-pass annotations overlap the substrate ledger, so the engine sums only the disjoint branches. The fast fraction is computed from a one-gram serving at fixed processing settings. Any carbohydrate left after two hours enters the following six-hour step. The previous night enters the opening response once. Exercise expenditure enters the third block once. Carryover depends on the signed energy balance. `Integration.run_balance` proves that every accepted schedule closes its energy ledger.

The [new transfer analysis](TRANSFER.md) compares these additions in order and includes failures. The previous dynamics, meal, and dose-only commands remain available. No estimated processing multiplier is silently applied to an unknown product.

### Optimization requires an objective

Under the stipulated 4/9/4 kcal/g model, reducing fat at fixed energy requires a compensating change. `mem_frontier_iff` verifies that the optimizer returns exactly the feasible options that no other feasible option dominates. `macros` runs a synthetic menu with two objectives and two weight choices. It demonstrates a mathematical tradeoff. Its energy budget and gram floors are illustrative.

[Scenarios.lean](../NutriForm/Scenarios.lean) supplies the runtime expressions for `uv MINUTES INDEX` and `keto LDL_WEIGHT TG_WEIGHT [LDL_ERROR TG_ERROR]`. The separate Keto-Med example uses real displayed lipid changes. Its linear score and independent discrepancy bounds are assumptions. No proof assigns a clinical exchange rate between LDL, triglycerides, diabetes, cardiovascular events and mortality.

## Evidence review and reproducibility

- `lean-toolchain` and `lake-manifest.json` pin the Lean and Mathlib versions. [NutriForm.lean](../NutriForm.lean) imports the findings and checks axiom dependencies of exported declarations in those modules. Only `propext`, `Classical.choice` and `Quot.sound` are permitted. Add every finding to the import graph.
- [Tests.lean](../Tests.lean) checks exact boundaries, all topics, record validity, unique IDs, missing comparisons, invalid queries and earlier glucose behavior. Source parsing, the native CLI, labels and scientific relevance remain outside the proof kernel.
- The optional [source inspector](../scripts/inspect_sources.py) reads local files ending in `.pubmed.xml` or `.pmc.xml`. Use `python3 scripts/inspect_sources.py --source-dir /path/to/snapshots` with your own saved XML. Its default directory, `data/raw/pubmed/`, is ignored by Git and absent from a fresh checkout. The command reports IDs, hashes and status, and returns a nonzero exit code for missing or invalid input.
- The local Hall 2015 PubMed abstract has SHA-256 `17b187262d63929c3f1786c2159f10455ef2a8c9a4f972ec61fd49814b06ed11`. External source links and table locators document the other inputs. Rebuilding the proofs reuses the transcribed data. It does not retrieve or certify the papers.
- Before a result can be described as reviewed, a curator should verify the full paper, study registration where available, corrections, endpoint direction, enrollment, missing observations, uncertainty and risk of bias. Record the reviewer, date, snapshot hash and locator. The current package has no automated publication gate.

## Roadmap

| Stage | Present | Further work |
|---|---|---|
| 0.2 · Claims and experiments | Scoped comparisons, dietary exchanges, Hall protocol selection | Canonical food and exposure identifiers, unit-indexed values, review provenance and effect-modifier strata |
| 0.3 · Causality | Finite binary potential outcomes, identification and countermodels | Time-indexed causal graphs, adjustment, mediation, selection, transport across populations |
| 0.4 · Physiology | Glucose accounting, tissue-specific clamp response, energy partition, secretion, lipolysis competing liver-lipid fits, movement, sleep and retrospective study holdouts | Resolve the failed cross-study tests with individual intake, expenditure, VLDL kinetics and multi-step clamps. |
| 0.5 · Evidence synthesis | Reported estimates, confidence interval geometry, source-level sensitivity | Preregister searches, deduplicate cohorts, model crossover dependence and heterogeneity, quantify bias, and check statistical calculations. |
| 0.6 · Outcomes and optimization | UV exposure bounds, finite choices, lipid tradeoffs | Validated links from biomarkers to clinical events, nutrient adequacy and uncertainty-aware multi-outcome models |

Each future mechanism needs typed inputs and outputs, a time scale, a population, competing explanations and independent validation. Each transition from cells to organs or biomarkers to disease needs a named assumption or theorem. External tools may propose witnesses. The formal finding must remain reproducible in Lean without them.
