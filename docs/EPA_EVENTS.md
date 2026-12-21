# EPA biomarkers and coronary heart disease

The [curated data](../data/curated/studies/epa-events.tsv) contain multivariable-adjusted relative risk estimates and the reported 95% confidence limits for a one-standard-deviation increase in measured eicosapentaenoic acid (EPA). Del Gobbo and colleagues analyzed individual-level data with a harmonized protocol. EPA was measured as a weight percentage of total fatty acids. The standard deviation varies by study and assay. The rows span total plasma, plasma or erythrocyte phospholipids, adipose tissue, and cholesterol esters. The consortium used hazard ratios or matched odds ratios as approximations to relative risks. These observational estimates describe associations with EPA biomarkers. [Study methods and Table 1](https://doi.org/10.1001/jamainternmed.2016.2925)

## Source figures

| Endpoint | Definition | Estimates | Cohort families | Source |
| --- | --- | ---: | ---: | --- |
| `chd_total` | First fatal or nonfatal MI, CHD death, or sudden cardiac death | 15 | 13 | [eFigure 4, EPA panel, PDF page 53](https://pmc.ncbi.nlm.nih.gov/articles/instance/5183535/bin/NIHMS833377-supplement-Supptext.pdf#page=53) |
| `chd_fatal` | Fatal MI, CHD death, or sudden cardiac death | 12 | 11 | [Figure 1, EPA panel, journal page 1160](https://ora.ox.ac.uk/objects/uuid%3A7be8b9f5-f418-4ef3-9ff1-f7265215f121/files/m2176f4904e062264114b1ebe555f8804#page=6) |

Each row was checked against the printed numbers in the forest plot. The total CHD estimates come from the revised November 2016 supplement. The fatal CHD estimates come from the published figure in the Oxford repository. The figures pool study estimates using different weighting methods. Inverse-variance pooling in eFigure 4 gives a total CHD RR of 0.99 (0.95–1.02). The article's random-effects analysis gives total CHD RR 0.94 (0.87–1.02) and fatal CHD RR 0.91 (0.82–1.00). The TSV includes every EPA study row in the two panels, including confidence intervals that contain 1, and omits the pooled summaries. The supplemental nonfatal MI panel reports a separate outcome outside this extraction. [Publisher correction](https://jamanetwork.com/journals/jamainternalmedicine/fullarticle/2560369), [article Table 2](https://doi.org/10.1001/jamainternmed.2016.2925)

## Repeated samples and endpoints

ULSAM 50 and ULSAM 70 are measurements at two ages in the same Uppsala cohort, with different biomarker compartments. NSHDS I and NSHDS II are two nested case-control samples drawn from the same Northern Sweden study population. The supplement specifies distinct incident case sets. Control overlap is unspecified. The fatal CHD panel prints 2,613 total cases, while the 12 individual study-row counts sum to 2,618. The extraction uses the displayed risk estimates and intervals. A cohort-level split should keep both ULSAM rows together and both NSHDS rows together. Fatal CHD contributes to total CHD, so these endpoints also overlap within the same cohort. [Supplement, eMethods and eTable 1](https://pmc.ncbi.nlm.nih.gov/articles/instance/5183535/bin/NIHMS833377-supplement-Supptext.pdf)
