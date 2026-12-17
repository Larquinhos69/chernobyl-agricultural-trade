# Chernobyl and Agricultural Trade in Europe

Radiation exposure, media salience and import adjustment, 1984–1995.

Hugo Larkin | BSc Economics dissertation, University of Stirling (2026).

The analysis uses a balanced panel of 63 agricultural products in Austria, France, Germany, Sweden and the United Kingdom (3,780 observations). A PPML difference-in-differences specification compares higher- and lower-uptake products after 1987, with country-product and country-year fixed effects. Radiation, nuclear media salience, fear and uncertainty enter through interactions with the post-treatment indicator. Lagged domestic production is included in the preferred models.

## Replication

From the repository root:

```sh
Rscript install_packages.R
Rscript dissertation_analysis.R
```

The supplied analysis dataset is included as `data/analysis_dataset.csv` (converted from the original March workbook). The script produces summary statistics, Tables 6.1 and 6.2, the event study and coefficient plots in `outputs/`. Reported estimates and standard errors are in `reference/reported_results.csv`.

An independent Poisson fit using the supplied panel reproduces all 28 coefficients across the ten main specifications within 0.0001 of the reported coefficients (maximum absolute difference 0.000052); clustered standard errors match within 0.00005. See `reference/independent_check.csv`. R/fixest itself was not executable in the reconstruction environment.

## Data

- [FAOSTAT trade (TCL)](https://www.fao.org/faostat/en/#data/TCL) and [production (QCL)](https://www.fao.org/faostat/en/#data/QCL): annual quantities in tonnes.
- [REMdb](https://data.jrc.ec.europa.eu/collection/id-0117): Cs-137 air concentration.
- [LexisNexis Nexis](https://advance.lexis.com/): nuclear-related newspaper coverage, fear and uncertainty.
- [World Bank WDI](https://data.worldbank.org/): GDP, inflation and population (exploratory controls).

`data/source_extracts/` contains the trade panel and the 60 country-year media, radiation and macro series recovered from the analysis dataset. These are processed extracts, not the original vendor exports. The product classification and media dictionaries are taken from the submitted dissertation's Appendices A and C.

`R/01_faostat.R`, `R/02_lexis.R` and `R/03_radiation.R` implement the documented upstream methodology. Original database exports and newspaper PDFs are not included; extraction settings and parser behaviour must be verified before claiming raw-data replication. See `docs/data_acquisition.md`.

## Findings

Higher-uptake imports increased relative to lower-uptake imports after 1987. More intense, fearful or uncertain nuclear reporting was associated with a smaller relative increase. Measured radiation was a less stable moderator. These are conditional associations, not separately identified causal media effects.

The final estimation scripts were reconstructed from the submitted dissertation and its data rather than recovered as the original R source. Earlier exploratory code is kept separate. Before public release, check redistribution rights for the LexisNexis-derived measures and other data; raw articles are excluded.
