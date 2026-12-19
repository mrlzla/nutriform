# NutriForm food table provenance

The [composition guide](../../docs/COMPOSITION.md) explains the CLI, units, serving bases and experimental limits. These tables are data inputs. The official names and identifiers belong to the cited releases. The tables here are normalized extracts with NutriForm-specific keys. The sources do not endorse the model.

## National collections

| File | Records | Populated fields | Source and transformation |
|---|---:|---:|---|
| `us.tsv` | 8,286 | 651,435 | 7,793 [USDA FoodData Central SR Legacy, April 2018](https://fdc.nal.usda.gov/download-datasets/) foods, plus 493 additional USDA phytochemical-only records. Main ID is `us` plus FDC ID. |
| `uk.tsv` | 2,887 | 181,346 | [UK Composition of Foods Integrated Dataset 2021](https://www.gov.uk/government/publications/composition-of-foods-integrated-dataset-cofid), Crown copyright, contains public sector information licensed under the [Open Government Licence v3.0](https://www.nationalarchives.gov.uk/doc/open-government-licence/version/3/). Uses per-food columns from sheets 1.3–1.6, 1.8, 1.10 and 1.12–1.14. |
| `jp.tsv` | 2,478 | 122,349 | Adapted from Japan's Ministry of Education, Culture, Sports, Science and Technology (MEXT), [Standard Tables of Food Composition in Japan 2020, eighth edition](https://www.mext.go.jp/a_menu/syokuhinseibun/mext_01110.html). Main and supplementary sugar, fiber and organic acid tables joined on food number. Original food names retained, selected component names translated. |
| `au.tsv` | 1,588 | 147,631 | Adapted from Food Standards Australia New Zealand (FSANZ), [Australian Food Composition Database, Release 3](https://www.foodstandards.gov.au/science-data/food-nutrient-databases/afcd/data-files). Per-100 g sheet including both solids and liquids, excluding columns per total fatty acids or nitrogen. [Required notice and limitations](AU-NOTICE.md) and [FSANZ user licence](https://www.foodstandards.gov.au/science-data/monitoringnutrients/afcd/datauserlicenceagreement) apply to this subset. Australian data may not suit other countries. |

The collections report amounts per 100 g on the source's food basis. A row described as weighed with peel or as a whole fruit keeps that definition. Counts include qualified values and reported zeroes. A food can appear in more than one release. There is no implicit cross-country imputation.

### USDA extensions

- [Flavonoid release 3.3](https://catalog.data.gov/dataset/usda-database-for-the-flavonoid-content-of-selected-foods-release-3-3-march-2018), `FLAV_DAT` means. 284 records linked by NDB number. Unlinked foods use `fl` and the original NDB number.
- [Isoflavone release 2.1](https://catalog.data.gov/dataset/usda-database-for-the-isoflavone-content-of-selected-foods-release-2-1-november-2015), `ISFL_DAT` means. 367 records linked by NDB number. Additional records use `is`.
- [Proanthocyanidin release 2](https://catalog.data.gov/dataset/usda-database-for-the-proanthocyanidin-content-of-selected-foods-release-2-2015), `PA_DAT` means. 211 records linked by NDB number. Additional records use `pa`.

Joins reflect USDA food identity. The samples, analytical methods and dates may differ from the main table. Group means and reported analytes are retained, without pooling or reweighting individual observations. No total polyphenol amount is inferred from incomplete panels. The flavonoid table uses predominantly aglycone-equivalent values. A glycoside dose needs a separate assay or a justified conversion.

`retention.tsv` comes from [USDA Nutrient Retention Factors, Release 6](https://catalog.data.gov/dataset/usda-table-of-nutrient-retention-factors-release-6-2007), with the original code, group, description and nutrient-specific percentages. There are 270 categories and 6,725 usable factors. Non-numeric cells and nutrient codes without a matching SR column are omitted. For example, the older RE retention column does not become an RAE factor. Factors describe retention of the original nutrient amount, with yield specified separately. [USDA documentation](https://www.ars.usda.gov/ARSUserFiles/80400525/Data/retn/retn06.pdf)

### Study profiles

The two small CSV files are manual transcriptions. Columns after the label are foods. Dashes in the source are left unquantified, a reported nondetect is `ND`, and upper limits use `<`. They are read as plain, unquoted comma-separated fields.

- `trial.csv` contains 100%, 50%, sugar-control and glucose-control profiles per **300 mL** from [García-Conesa et al., Tables 1–2](https://pubs.rsc.org/en/content/articlehtml/2026/fo/d5fo04536c). The product IDs are `lab100`, `lab50`, `lab0` and `labglu`. The C row converts grams to milligrams. Rounded means and a less-than result are retained. Individual sugar values may not sum to the separately reported total. The simple profile does not encode sampling variability. Check the paper before using small differences.
- `fiber.csv` includes [Pfaltzgraff, Table 7](https://etheses.whiterose.ac.uk/id/eprint/7605/1/TO%20PRINT%20Thesis%20PhD%20L.%20Pfaltzgraff%205.pdf#page=87), a secondary compilation reporting g per 100 g fresh orange tissue. These values apply to isolated peel, membrane, juice sac or seed as tabulated. They should not be substituted into a whole-fruit or beverage record. `oatBran` and `oatHusk` come from [micronized oat by-products, Table 1](https://pmc.ncbi.nlm.nih.gov/articles/PMC9099853/) per 100 g dry weight.

## Machine-readable layout

National files begin with TSV dictionary lines. Each has `@`, column key, section, unit, label and native source identifier. Data rows contain profile ID, title, source group, detail, and a positional comma-separated vector with one field per dictionary line. The key map is in [Catalog.lean](../../NutriForm/Food/Catalog.lean). Ambiguous or source-specific keys remain separate. The national tables use 531 keys after harmonization, including sparsely populated columns.

- Empty means unavailable. Blank UK entries and `N` and Japan's dash do not imply zero.
- `T` is trace. Parenthesized numeric estimates use a leading tilde. Japanese dagger annotations are stripped in this numerical extract. Use the original release for footnotes.
- USDA amounts may include a trailing exclamation mark followed by a derivation code. [Code descriptions](us-derivations.tsv) preserve the release meanings. An assumed zero (`Z`) is displayed with an estimate marker. Other numbers remain published point entries, not necessarily direct assays.
- The UK workbook reuses code 13-669. The importer keeps `uk13-669-aubergine` and `uk13-669-watercress` separate. Other UK codes use the `uk` prefix without a suffix.
- Japanese component keys include the source file number and zero-based column index. Australian keys include the zero-based column index. USDA component keys are FDC nutrient IDs with `n`, or phytochemical nutrient numbers with `f`.
- The same key can be summed only in the same unit. Multiple forms and alternative assays can overlap. Do not sum a nutrient family without establishing a valid conversion.

## Rebuild and verify

The normalized files are sufficient for the Lean CLI. No network or Python dependencies are required to read them. To regenerate the four national tables, use Python with openpyxl and a Node Access decoder in the ignored data cache.

```sh
mkdir -p data/build/foods
npm install --prefix data/build/foods --ignore-scripts --no-save mdb-reader@3.2.2
uv run --with openpyxl==3.1.5 scripts/food_sources.py --fetch
lake build
lake exe nutriform food audit
python3 -B -m unittest discover -s scripts -v
python3 scripts/food_explorer.py
```

[The importer](../../scripts/food_sources.py) pins every bulk URL and SHA-256. It refuses a changed file. When the verified downloads already exist, omit `--fetch`. A regenerated table must be reviewed before replacing a version used for a published result. The source archive can contain richer uncertainty, preparatory detail and cultivar-specific information than the numerical extract.
