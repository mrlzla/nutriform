# Evidence intake and reconciliation

[Expanded benchmark](EXPANDED.md) · [Approved source ledger](source-reconciliation.csv) · [Extraction adapters](../scripts/reconcile_sources.py) · [Cohort builder](../scripts/prepare_expanded.py)

## How a result enters the fit

1. A reviewer selects the trial, identifies overlapping participants and records comparator, endpoint, unit, visit, locator, uncertainty and derivation. The three curated inputs cover [prevention](../data/curated/studies/reliability-prevention.tsv), [diets](../data/curated/studies/reliability-diets.tsv) and [lipids](../data/curated/studies/reliability-lipids.tsv).
2. For supported articles, `make reconcile-sources` obtains eight JATS XML documents and one DOCX supplement with pinned SHA-256 digests. It parses reviewed table layouts and text fields, reconstructs numeric contrasts, checks printed limits and compares with the ledger. `python3 -B scripts/reconcile_sources.py --offline` uses the cached originals. A source change or an unreviewed output stops the command. An unchanged output may still contain previously reviewed discrepancies.
3. `python3 -B scripts/prepare_expanded.py` reconciles the approved records with the original inventory, verifies split and identity rules, and writes a candidate under `data/build/`. The script rejects duplicate cohort keys, reused new source URLs, invalid values, bad interval bounds or disagreement with known checked fields. Human review of aliases is still needed. It reports an error if the candidate differs from the checked-in [model input](../data/curated/studies/expanded.tsv).
4. Review the diff, extraction sources, role assignment and caveats before admitting a revised ledger. Lean builds against the committed input. A downloaded file cannot directly update forecasts. New formats require a source adapter or documented manual extraction. The scheduled no-network tests check the prepared releases and archived outputs. Live downloads are opt-in.

## What was checked

The [39 field comparisons](source-reconciliation.csv) give 35 matches and four review flags. They are selected fields, not independent samples. Of the 27 non-Wang fields, 25 check eleven newly added cohorts. Two compare older coronary records against the review. The adapters cover [five secondary-prevention rows plus Oslo and Sydney](https://pmc.ncbi.nlm.nih.gov/articles/PMC4985840/), [Noakes](https://pmc.ncbi.nlm.nih.gov/articles/PMC1368980/), [GEICO](https://pmc.ncbi.nlm.nih.gov/articles/PMC3701293/), [Eco-Atkins](https://pmc.ncbi.nlm.nih.gov/articles/PMC3918974/), [BROAD](https://pmc.ncbi.nlm.nih.gov/articles/PMC5380896/), [Foster](https://pmc.ncbi.nlm.nih.gov/articles/PMC2949959/) and [Newcastle](https://pmc.ncbi.nlm.nih.gov/articles/PMC2760530/). The five coronary trial extractions share one review. An extraction match only confirms agreement with the pinned table.

* The review's Sydney counts give a crude coronary death ratio of 1.501, versus 1.614 from the rounded percentages in the [recovered-data report](https://www.bmj.com/content/346/bmj.e8707). Retain the registered test outcome and flag the alternative. Both are above one.
* The [Wang publication](https://doi.org/10.1371/journal.pone.0345338) and [supplement](https://doi.org/10.1371/journal.pone.0345338.s003) supply 12 additional arm-to-pooled comparisons with printing tolerance. The [previously identified](CAUSAL_LIPIDS.md) discrepancies in fasting insulin at both visits and follow-up HOMA-IR remain outside the calibration ledger.

## Working uncertainty

There are estimates of precision for **37 of 56** observations. The ledger records the method, with 15 contrast widths, 15 SEs derived in the new trial extracts and seven extra reconstructions for earlier cohorts. Nineteen observations retain the common spread fallback.

* Work with native differences or log ratios. Approximate a standard error from the 95% interval width on that scale divided by 3.92. This assumes a normal approximation, including for asymmetric or rounded limits. DIETFITS uses the more precise [reported −0.21 to 1.60 kg limits](https://pubmed.ncbi.nlm.nih.gov/29466592/). LDL-C uses 0.0259 mmol/L per mg/dL for conversion.
* Finnish DPS and DPP use approximate Poisson log rate-ratio SEs √(1/a + 1/b) for 27 vs 59 and 155 vs 313 cases respectively. [Counts in the evidence review](https://www.uspreventiveservicestaskforce.org/Home/GetFile/1/1093/cvdhighriskes113/pdf#page=189). The registered estimates still use rates. Clinic-randomized Da Qing does not receive a naive participant SE.
* Oslo uses 79/206 and 94/206 and the binomial log SE in the [lipid notes](RELIABILITY_LIPIDS.md). For Sydney the SE assumes counts of 36/221 and 24/237 consistent with the reported rounded percentages. We do not substitute the published hazard-ratio interval.
* [RISCK Table 2](https://pmc.ncbi.nlm.nih.gov/articles/PMC3594881/) reports arm intervals of −12.7 to 5.3 and −5.8 to 10.7 percentage points. Combine their width-derived SEs by quadrature assuming no covariance. Model adjustment and back-transformation make this approximate.
* [Vail](https://pubmed.ncbi.nlm.nih.gov/29291958/) and [Florida](https://pubmed.ncbi.nlm.nih.gov/31542406/) use paired scores +1, 0 and −1 for worse sunburn on the lower-SPF side, tie or worse on the higher-SPF side. For discordant counts a and b among n people, multiply the sample SE of the mean score by 100. The counts (a,b,n) are (110,10,199) and (9,0,54).

The [diet](RELIABILITY_DIETS.md), [lipid](RELIABILITY_LIPIDS.md) and [prevention](RELIABILITY_PREVENTION.md) notes give new study derivations. The checks do not prove that an estimate is unbiased or that independent cohort identifiers ensure independent reporting errors.
