# Earlier exploratory specifications and explicitly labelled new diagnostics.
# Not part of the recovered final Table 1 / Table 2 sequence.
run_robustness <- function(p) {
  b <- "treat_hm:Post87 + treat_hm:Post87:media_z + treat_hm:Post87:ln_rad + ln_prod_lag1"
  models <- list(exclude_1986 = fit_ppml(filter(p, year != 1986), b),
                 two_way_cluster = fit_ppml(p, b, cluster = ~cp + year),
                 # Add treatment × pre/post exposure lower-order interactions for a hierarchy check.
                 hierarchy_diagnostic = fit_ppml(p, paste(b, "+ treat_hm:media_z + treat_hm:ln_rad")))
  p <- p %>% mutate(Post85 = as.integer(year >= 1985), year_c = year - 1984)
  models$placebo_post85 <- fit_ppml(filter(p, year <= 1985), "treat_hm:Post85")
  macro_path <- file.path(RAW, "macro_country_year.csv")
  if (file.exists(macro_path)) {
    macro <- normal_names(read_input(macro_path))
    require_columns(macro, c("country", "year", "pop", "infl", "ln_ag_imp_total"))
    macro <- macro %>% transmute(country = country_name(country), year = num(year), pop = num(pop), infl = num(infl), ln_ag_imp_total = num(ln_ag_imp_total))
    unique_key(macro, c("country", "year"), "macro")
    p <- p %>% select(-any_of(c("pop", "infl", "ln_ag_imp_total"))) %>% left_join(macro, by = c("country", "year"))
  }
  if (all(c("pop", "infl") %in% names(p)) && any(complete.cases(p[, c("pop", "infl")]))) {
    if (any(p$pop <= 0 | p$infl <= -1, na.rm = TRUE)) stop("Invalid population/inflation for log transformation")
    p <- p %>% mutate(ln_pop = log(pop), ln_1pinfl = log1p(infl))
    rhs <- paste(b, "+ ln_pop + ln_1pinfl")
    models$m_rad_reducedFE_cp <- fit_ppml(p, rhs, fe = "item + year + country[year_c]")
    if ("ln_ag_imp_total" %in% names(p) && any(is.finite(p$ln_ag_imp_total))) {
      models$m_rad_reducedFE_off_cp <- fit_ppml(p, rhs, fe = "item + year + country[year_c]", offset = ~ln_ag_imp_total)
    }
    # France-only diagnostic from February, using item FE and a quadratic time trend.
    france <- filter(p, country == "France")
    models$france_diagnostic <- fit_ppml(france, paste(rhs, "+ year_c + I(year_c^2)"), fe = "item", cluster = ~item)
  } else warning("Macro controls unavailable; skipped reduced-FE and France-only diagnostics")
  write_audit(model_coefficients(models), "robustness_coefficients.csv")
  saveRDS(models, file.path(OUT, "robustness_models.rds"))
}
