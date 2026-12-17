# Earlier exploratory data cleaning (November 2025 / February 2026).
# Functions are opt-in and are not used in the final April analysis.
legacy_owid_files <- c("milk-production.csv", "production-of-lamb-and-mutton-meat.csv",
  "production-of-lettuce.csv", "production-of-mushrooms.csv", "yearly-per-capita-supply-of-all-meat.csv",
  "yearly-per-capita-supply-of-butter-and-ghee.csv", "yearly-per-capita-supply-of-fish-and-seafood.csv",
  "yearly-per-capita-supply-of-wheat.csv", "beef-and-buffalo-meat-production.csv", "production-of-rapeseed-oil.csv",
  "production-of-sunflower-oil.csv", "production-of-raw-sugar.csv", "sugar-beet-production.csv")
clean_legacy_owid <- function(folder, output, countries = c("Austria", "Sweden", "United Kingdom")) {
  dir.create(output, recursive = TRUE, showWarnings = FALSE)
  result <- lapply(legacy_owid_files, function(file) {
    x <- read_input(file.path(folder, file))
    require_columns(x, c("Entity", "Year"))
    values <- setdiff(names(x), c("Entity", "Code", "Year"))
    if (length(values) != 1) stop("Select a single OWID value column in ", file)
    y <- tibble(product = sub("[.]csv$", "", file), Entity = country_name(x$Entity), Year = num(x$Year), value = num(x[[values]])) %>%
      filter(Entity %in% countries, Year %in% 1980:1995)
    write_csv(y, file.path(output, sub("[.]csv$", "_AUT_SWE_UK.csv", file)))
    y
  })
  combined <- bind_rows(result)
  write_csv(combined, file.path(output, "all_foods_AUT_SWE_UK_combined.csv"))
  # Some inputs are per-capita supply rather than production; do not use as tonnes.
  combined
}
legacy_preperiod <- function() {
  # Earlier 1980–83 extension retained non-missing matched observations and actual zeros.
  cls <- load_classification()
  im <- read_fao(file.path(RAW, "faostat_trade.csv"), "Import Quantity", "import_qty", cls, 1980:1983)
  pr <- read_fao(file.path(RAW, "faostat_production.csv"), "Production", "production_qty", cls, 1980:1983)
  p <- inner_join(im, pr, by = c("country", "year", "item")) %>%
    filter(!is.na(import_qty), !is.na(production_qty)) %>% left_join(cls, by = "item")
  write_csv(p, file.path(DERIVED, "production_import_matched_ONLY_your_63_items_1980_83.csv"))
  p
}
legacy_media_plot <- function(annual, path = file.path(OUT, "log_n_articles.png")) {
  annual <- mutate(annual, log_n_articles = log1p(n_articles))
  g <- ggplot(annual, aes(year, log_n_articles, colour = country)) + geom_line() + geom_point() + theme_minimal()
  ggsave(path, g, width = 8, height = 4.5, dpi = 300)
  invisible(g)
}
