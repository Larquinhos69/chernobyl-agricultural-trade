# Data sources and construction

The included analysis dataset is the original `analysis_dataset_clean.xls` converted to CSV. The source extracts preserve the panel values, including the supplied radiation z-score. They do not contain the original downloaded records.

| Source | Export | Local input |
|---|---|---|
| [FAOSTAT TCL](https://www.fao.org/faostat/en/#data/TCL) | Import Quantity, tonnes | `data/raw/faostat_trade.csv` |
| [FAOSTAT QCL](https://www.fao.org/faostat/en/#data/QCL) | Production, tonnes | `data/raw/faostat_production.csv` |
| [JRC REMdb](https://data.jrc.ec.europa.eu/collection/id-0117) | Cs-137 air concentration, Bq/m³ | `data/raw/remdb_air.csv` |
| [Nexis](https://advance.lexis.com/) | Annual newspaper PDF bundles | `data/raw/lexis/` |
| [World Bank WDI](https://data.worldbank.org/) | [Population](https://data.worldbank.org/indicator/SP.POP.TOTL), [CPI inflation](https://data.worldbank.org/indicator/FP.CPI.TOTL.ZG), [GDP](https://data.worldbank.org/indicator/NY.GDP.MKTP.CD) | included aggregate extract |
| [Our World in Data](https://ourworldindata.org/agricultural-production) | earlier exploratory agricultural series | optional |

## FAOSTAT

Filter the five countries, 1984–1995, and the exact product names in `config/product_classification.csv` (13 high, 50 low). Retain area, year, item, element, unit and value. Current database revisions, historical country definitions, CPC mappings and duplicate/missing-record handling may differ from the original exports. The raw importer matches exact item names and rejects duplicate keys. Review missing combinations before setting any values to zero. The supplied panel has 3,780 rows and no missing quantities.

## REMdb

Map the downloaded fields to `country,station_id,year,radionuclide,medium,unit,value`. Retain stations observed in every sample year. Average readings within station-year, then take the median across stations. Apply `log1p` and standardise within country (Appendix B). The stored radiation z-score has population SD approximately one within each country; the reconstructed population-SD transformation of the supplied national medians is close but not identical (maximum absolute difference below 0.00006). For the published models, use the stored `ln_rad_z` unchanged. The raw station exports, original treatment of nondetects and precise original aggregation inputs remain unavailable.

## LexisNexis

Use the original institutional saved searches and annual PDF exports. Run `Rscript make_lexis_manifest.R` and review the resulting file list, country and expected document counts. Exact search strings, publication lists, language settings and batch inventories are not recovered. The final dictionaries are transcribed from Appendix C; article boundaries and tokenisation are reconstructed. A document is relevant if an anchor matches or a generic term occurs within eight words of a nuclear context term. The appendix lists `radioactive` in both anchor and generic categories; the raw reconstruction follows its literal anchor-or-proximity rule. Nuclear salience = words in relevant documents / words in all documents. Fear = 10,000 × (fear hits − reassurance hits) / relevant words. Uncertainty = 10,000 × uncertainty hits / relevant words. No article text is saved by the script. The broader tone indices in the original dataset are retained as supplied; their full earlier dictionaries are not verified.

## Estimation

Use `Rscript dissertation_analysis.R` for the included dataset. `Rscript run_all.R raw` requires original raw inputs and is not verified. In the final panel, standardise log(1 + nuclear word share), net fear and uncertainty within country over the expanded product-year rows using sample SD. The raw radiation variable is already standardised. Use `log1p(production_qty)` lagged by one year within each country-product. Do not include a treatment × production interaction in the submitted specifications. The omitted event-study year is 1985. The original draft descriptions of radiation standardisation are not entirely consistent with the summary-table label; the stored variable reproduces the reported models.

The original document contains a student ID and is not included in the public-facing repository. Confirm source redistribution terms before publishing the included data. Do not publish licensed article PDFs.
