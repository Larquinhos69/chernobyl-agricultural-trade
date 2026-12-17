require_file <- function(path) {
  if (!file.exists(path)) stop("Missing input: ", path, " (see docs/data_acquisition.md)", call. = FALSE)
  path
}
read_input <- function(path, sheet = 1) {
  require_file(path)
  if (grepl("\\.xlsx?$", path, ignore.case = TRUE)) return(readxl::read_excel(path, sheet = sheet))
  readr::read_csv(path, show_col_types = FALSE, guess_max = 100000)
}
require_columns <- function(x, cols, name = "data") {
  absent <- setdiff(cols, names(x))
  if (length(absent)) stop(name, " lacks columns: ", paste(absent, collapse = ", "), call. = FALSE)
  invisible(x)
}
normal_names <- function(x) {
  names(x) <- gsub("^_+|_+$", "", gsub("[^a-z0-9]+", "_", tolower(names(x))))
  if (anyDuplicated(names(x))) stop("Duplicate column names after normalisation")
  x
}
get_col <- function(x, aliases, optional = FALSE) {
  hits <- intersect(aliases, names(x))
  if (!length(hits)) {
    if (optional) return(rep(NA_real_, nrow(x)))
    stop("Missing column (accepted aliases): ", paste(aliases, collapse = ", "), call. = FALSE)
  }
  x[[hits[[1]]]]
}
num <- function(x) {
  y <- suppressWarnings(as.numeric(as.character(x)))
  bad <- !is.na(x) & !trimws(as.character(x)) %in% c("", "NA", "NaN") & !is.finite(y)
  if (any(bad)) stop("Non-numeric values found: ", paste(head(unique(x[bad])), collapse = ", "))
  y[!is.finite(y)] <- NA_real_
  y
}
country_name <- function(x) {
  x <- trimws(as.character(x))
  key <- tolower(x)
  aliases <- c(aut = "Austria", fra = "France", deu = "Germany", ger = "Germany", swe = "Sweden",
               gbr = "United Kingdom", uk = "United Kingdom", "united kingdom of great britain and northern ireland" = "United Kingdom",
               austria = "Austria", france = "France", germany = "Germany", sweden = "Sweden", "united kingdom" = "United Kingdom")
  hit <- key %in% names(aliases)
  x[hit] <- unname(aliases[key[hit]])
  x
}
unique_key <- function(x, keys, name = "data") {
  require_columns(x, keys, name)
  if (any(!complete.cases(x[, keys, drop = FALSE]))) stop(name, ": missing key")
  if (anyDuplicated(x[, keys, drop = FALSE])) stop(name, ": duplicate keys: ", paste(keys, collapse = "/"))
  invisible(x)
}
zscore <- function(x) {
  s <- sd(x, na.rm = TRUE)
  if (!is.finite(s) || s == 0) return(rep(NA_real_, length(x)))
  (x - mean(x, na.rm = TRUE)) / s
}
nonnegative <- function(x, name) {
  if (any(x < 0, na.rm = TRUE)) stop(name, " contains negative values")
  invisible(x)
}
write_audit <- function(x, name) write_csv(x, file.path(OUT, name))
country_year_z <- function(x, vars) {
  # Standardise once per country-year, not once per product observation.
  cy <- distinct(x, across(all_of(c("country", "year", vars))))
  unique_key(cy, c("country", "year"), "country-year covariates")
  cy %>% group_by(country) %>% mutate(across(all_of(vars), zscore, .names = "{.col}_z")) %>% ungroup()
}
