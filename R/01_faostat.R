# Normalised FAOSTAT TCL and QCL exports (tonnes).
load_classification <- function(path = "config/product_classification.csv") {
  x <- read_csv(require_file(path), show_col_types = FALSE)
  unique_key(x, "item", "product classification")
  stopifnot(nrow(x) == N_PRODUCTS, all(x$treat_hm %in% c(0, 1)))
  x
}

read_fao <- function(path, element, output, classification, years = YEARS) {
  x <- normal_names(read_csv(require_file(path), col_types = cols(.default = col_character())))
  y <- tibble(country = country_name(get_col(x, c("area", "country"))),
              year = num(x$year), item = trimws(get_col(x, c("item", "product_name"))),
              element = trimws(x$element), unit = tolower(trimws(x$unit)), value = num(x$value)) %>%
    filter(country %in% COUNTRIES, year %in% years, tolower(.data$element) == tolower(.env$element),
           unit %in% c("t", "tonnes", "tonne"), item %in% classification$item) %>%
    select(country, year, item, value)
  stopifnot(nrow(y) > 0)
  nonnegative(y$value, output)
  unique_key(y, c("country", "year", "item"), path)
  names(y)[names(y) == "value"] <- output
  y
}

build_faostat <- function(years = YEARS) {
  cls <- load_classification()
  im <- read_fao(file.path(RAW, "faostat_trade.csv"), "Import Quantity", "import_qty", cls, years)
  pr <- read_fao(file.path(RAW, "faostat_production.csv"), "Production", "production_qty", cls, years)
  p <- crossing(country = COUNTRIES, year = years, item = cls$item) %>%
    left_join(im, by = c("country", "year", "item")) %>%
    left_join(pr, by = c("country", "year", "item")) %>% left_join(cls, by = "item")
  missing <- filter(p, is.na(import_qty) | is.na(production_qty))
  write_audit(missing, "faostat_missing_combinations.csv")
  if (nrow(missing)) {
    if (RAW_MISSING_POLICY == "zero") p <- mutate(p, across(c(import_qty, production_qty), ~replace_na(.x, 0)))
    else stop("Missing FAOSTAT combinations; review audit and original missing-value rules")
  }
  write_csv(p, file.path(DERIVED, "faostat_panel.csv"))
  p
}
