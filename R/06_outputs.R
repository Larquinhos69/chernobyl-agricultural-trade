summary_table <- function(p, vars) {
  bind_rows(lapply(vars, function(v) {
    x <- p[[v]]; ok <- is.finite(x); y <- x[ok]
    tibble(variable = v, n = length(y), mean = if (length(y)) mean(y) else NA_real_,
           sd = if (length(y) > 1) sd(y) else NA_real_, min = if (length(y)) min(y) else NA_real_,
           median = if (length(y)) median(y) else NA_real_, max = if (length(y)) max(y) else NA_real_)
  }))
}
term_key <- function(x) {
  # fixest may reorder interaction labels; normalise without changing meaning.
  vapply(strsplit(x, ":", fixed = TRUE), function(z) paste(sort(z), collapse = ":"), character(1))
}
model_coefficients <- function(models) {
  bind_rows(lapply(names(models), function(nm) {
    broom::tidy(models[[nm]], conf.int = TRUE) %>% mutate(model = nm, nobs = stats::nobs(models[[nm]]), term_key = term_key(term), .before = 1)
  }))
}
replication_check <- function(coefs) {
  expected <- read_csv("reference/reported_results.csv", show_col_types = FALSE) %>% mutate(term_key = term_key(term))
  observed <- coefs %>% select(model, term_key, estimate, std.error, nobs)
  result <- expected %>% left_join(observed, by = c("model", "term_key")) %>%
    mutate(delta = estimate - reported_estimate,
           coefficient_match = !is.na(estimate) & abs(delta) <= tolerance,
           observations_match = !is.na(nobs) & nobs == reported_nobs,
           se_match = is.na(reported_se) | (!is.na(std.error) & abs(std.error - reported_se) <= 0.00015),
           pass = coefficient_match & observations_match & se_match)
  write_audit(result, "replication_check.csv")
  if (!all(result$pass)) warning("Recovered coefficient benchmarks not all matched. Review outputs/replication_check.csv; do not claim exact reproduction.")
  invisible(result)
}
export_results <- function(p, models) {
  vars <- c("M", "production_qty", "treat_hm", "Post87", "ln_rad", "media_z", "fear_z", "unc_z", "ln_prod_lag1")
  summary <- summary_table(p, vars)
  write_audit(summary, "summary_statistics.csv")
  summary$variable <- str_replace_all(summary$variable, fixed("_"), "\\\\_")
  lines <- apply(summary, 1, function(row) paste(row, collapse = " & "))
  writeLines(c("\\begin{tabular}{lrrrrrr}", "\\hline", paste0("Variable & N & Mean & SD & Min & Median & Max ", "\\\\"),
               "\\hline", paste0(lines, " ", "\\\\"), "\\hline", "\\end{tabular}"),
             file.path(OUT, "summary_stats.tex"))
  # Separate country-year summaries avoid weighting common covariates by product count.
  cy <- distinct(p, country, year, ln_rad, media_z, fear_z, unc_z)
  write_audit(summary_table(cy, c("ln_rad", "media_z", "fear_z", "unc_z")), "country_year_summary.csv")
  for (n in 1:2) {
    selected <- models[paste0("t", n, "_", 1:5)]
    fixest::etable(selected, tex = TRUE, file = file.path(OUT, paste0("table", n, "_dissertation.tex")), replace = TRUE, digits = 4)
    capture.output(fixest::etable(selected, digits = 4), file = file.path(OUT, paste0("table", n, ".txt")))
  }
  coefs <- model_coefficients(models)
  write_audit(coefs, "all_model_coefficients.csv")
  saveRDS(models, file.path(OUT, "models.rds"))
  replication_check(coefs)
  es <- coefs %>% filter(model == "event_study") %>%
    mutate(year = as.integer(str_extract(term, "(?:19)[0-9]{2}"))) %>% filter(!is.na(year)) %>%
    select(year, estimate, conf.low, conf.high) %>%
    bind_rows(tibble(year = EVENT_REFERENCE, estimate = 0, conf.low = 0, conf.high = 0)) %>% arrange(year)
  write_audit(es, "event_study.csv")
  g <- ggplot(es, aes(year, estimate)) + geom_hline(yintercept = 0, linetype = 2) +
    geom_vline(xintercept = 1986, linetype = 3) + geom_errorbar(aes(ymin = conf.low, ymax = conf.high), width = 0.15) +
    geom_point() + scale_x_continuous(breaks = YEARS) + labs(x = "Year", y = "PPML log coefficient (1985 reference)",
    title = "Differential imports by uptake classification") + theme_minimal()
  ggsave(file.path(OUT, "event_study.png"), g, width = 9, height = 5, dpi = 300)
  for (model in c("t1_4", "t2_4")) {
    z <- filter(coefs, .data$model == .env$model)
    g <- ggplot(z, aes(estimate, reorder(term, estimate))) + geom_vline(xintercept = 0, linetype = 2) +
      geom_segment(aes(x = conf.low, xend = conf.high, yend = reorder(term, estimate))) + geom_point() +
      labs(x = "PPML log coefficient (95% CI)", y = NULL, title = model) + theme_minimal()
    filename <- if (model == "t1_4") "fig6_2_coef_table1.png" else "fig6_3_coef_table2.png"
    ggsave(file.path(OUT, filename), g, width = 9, height = 4.5, dpi = 300)
  }
  trends <- pivot_longer(cy, c(ln_rad, media_z, fear_z, unc_z), names_to = "series", values_to = "value")
  g <- ggplot(trends, aes(year, value, colour = country)) + geom_line() + facet_wrap(~series, scales = "free_y") +
    labs(x = "Year", y = "Standardised measure", colour = NULL) + theme_minimal()
  ggsave(file.path(OUT, "country_year_trends.png"), g, width = 10, height = 7, dpi = 300)
}
