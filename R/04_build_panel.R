load_workbook <- function(path = WORKBOOK) {
  x <- normal_names(read_input(path))
  p <- tibble(country = country_name(x$country), year = num(x$year),
              item = as.character(get_col(x, c("product_name", "item", "product"))),
              treat_hm = num(get_col(x, c("uptake_dummy", "treat_hm"))),
              import_qty = num(x$import_qty), production_qty = num(x$production_qty),
              ln_rad_z = num(x$ln_rad_z), nuclear_share_words = num(x$nuclear_share_words),
              fear_index_A_per_10k = num(get_col(x, c("fear_index_a_per10k", "fear_index_a_per_10k"))),
              uncertainty_index_A_per_10k = num(get_col(x, c("uncertainty_a_per10k", "uncertainty_index_a_per_10k"))),
              pop = num(get_col(x, c("population_total", "pop"), optional = TRUE)),
              infl = num(get_col(x, c("inflation_consumer_prices_annual_percent", "infl"), optional = TRUE)),
              ln_ag_imp_total = num(get_col(x, "ln_ag_imp_total", optional = TRUE)))
  filter(p, country %in% COUNTRIES, year %in% YEARS)
}

build_raw_panel <- function() {
  trade <- build_faostat()
  media <- build_media()
  radiation <- build_radiation()
  unique_key(media, c("country", "year"), "media")
  unique_key(radiation, c("country", "year"), "radiation")
  trade %>% left_join(media, by = c("country", "year")) %>%
    left_join(radiation, by = c("country", "year"))
}

prepare_analysis <- function(p) {
  unique_key(p, c("country", "item", "year"), "analysis panel")
  stopifnot(setequal(unique(p$country), COUNTRIES), setequal(unique(p$year), YEARS),
            n_distinct(p$item) == N_PRODUCTS, all(p$treat_hm %in% c(0, 1)))
  unique_key(distinct(p, item, treat_hm), "item", "classification")
  if (nrow(p) != 3780) warning("Panel is not the submitted 3780-row sample")
  for (v in c("import_qty", "production_qty", "nuclear_share_words")) nonnegative(p[[v]], v)
  stopifnot(all(complete.cases(p[, c("import_qty", "ln_rad_z", "nuclear_share_words",
                         "fear_index_A_per_10k", "uncertainty_index_A_per_10k")])))
  # The submitted estimates use the expanded panel, not the 60-row country-year table.
  p %>% group_by(country) %>%
    mutate(media_z = zscore(log1p(nuclear_share_words)),
           fear_z = zscore(fear_index_A_per_10k),
           unc_z = zscore(uncertainty_index_A_per_10k)) %>% ungroup() %>%
    mutate(M = import_qty, Post87 = as.integer(year >= POST_YEAR), ln_rad = ln_rad_z,
           cp = interaction(country, item, drop = TRUE),
           ct = interaction(country, year, drop = TRUE), ln_prod = log1p(production_qty)) %>%
    group_by(country, item) %>% arrange(year, .by_group = TRUE) %>%
    mutate(ln_prod_lag1 = if_else(year - lag(year) == 1, lag(ln_prod), NA_real_)) %>% ungroup()
}
