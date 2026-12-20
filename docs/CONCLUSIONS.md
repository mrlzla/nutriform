# Tracing a conclusion

The [machine-readable snapshot](conclusion-records.json) identifies the analysis commit and groups SHA-256 digests and shared assumptions by section. The commit identifies the analysis inputs before the snapshot itself was added. Every record inherits the revision and the hashes in its section. The checks listed on a record are the comparisons performed by the [generator](../scripts/conclusion_records.py). They are not independent validation of a medical conclusion.

| Section | Key | Registry and excluded result |
|---|---|---|
| `questions` | Seven original questions, numbered by title | Resolve the 53 evidence IDs in [claims.json](claims.json) to source links, populations, effects and locators. Each answer includes its limits and 1 or more of the 11 fixed forecast summaries. The 14 [excluded contrasts](claim-holdouts.csv) test those particular endpoints. Rotating splits reuse cohorts and are reported separately. |
| `mediation` | 94 [registry rows](../data/curated/studies/mediation-paths.tsv), including the transform | Exact study, contrast, mediator day, outcome day, marker and outcome link 24 target paths to [transport results](mediation-transport.csv). The other 70 have a null forecast. The predictions concern measured outcomes. The indirect component remains unobserved. Study-level [paper flags](PAPER_CHECKS.md) apply as context alongside path-specific support and timing warnings. |
| `tissue` | 22 target, split, study, arm and visit combinations | The [Lean observation definitions](../NutriForm/Validation/TissueKinetics.lean) and [two sets of rate ranges](uncertainty-tissue.csv) refer to the same observations. These are aggregate changes with measured exposure. There is no fitted event hazard. |

For example, find `Hall`, `lower_carb`, days 7 and 14, `cgm_mean`, `homa`. The arm ranges are disjoint. The adjusted p-value depends on the correction. The excluded-study prediction uses Bath for training and increases mean absolute error in Hall. The corresponding Framingham triglyceride to LP-IR test has no matched forecast.

## Updating the snapshot

1. Review the [published panel comparisons](PAPER_CHECKS.md), assumptions and source changes. Commit the revised analytical inputs first.
2. On the prepared host run `.lake/build/bin/nutriform records > data/build/conclusion-records.json`. The [Lean writer](../NutriForm/Records.lean) hashes inputs with an [adapted SHA-256](../NutriForm/Hash/SHA256.lean). `python3 -B scripts/conclusion_records.py` repeats it independently, and the tests require identical bytes. Compare `data/build/conclusion-records.json` with `docs/conclusion-records.json` and review changed hashes, eligibility and results before replacing the archive.
3. Run `make check-data`. Ordinary CI rebuilds the public records, links and digests. Prepared checks additionally recompute the seven TSV digests. A different byte serialization can change a digest even if estimates agree. Review the difference before refreshing.

The snapshot contains aggregate outputs and hashes only. It tracks selected analysis inputs, not every dependency or raw workbook, and it does not certify external paper contents. It does not cover every exploratory sentence, additional mechanism or auxiliary panel in the repository.
