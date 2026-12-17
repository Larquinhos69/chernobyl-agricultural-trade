# Generate a local inventory of PDFs; fill in expected counts and original search details before use.
source("config/settings.R")
paths <- list.files(file.path(RAW, "lexis"), pattern = "[.]pdf$", recursive = TRUE, ignore.case = TRUE)
if (!length(paths)) stop("No PDFs found in data/raw/lexis")
if (file.exists("config/lexis_manifest.csv") && nrow(readr::read_csv("config/lexis_manifest.csv", show_col_types = FALSE))) {
  stop("Existing manifest has rows; edit it rather than overwriting it")
}
country <- rep(NA_character_, length(paths))
for (i in seq_along(paths)) {
  f <- tolower(paths[i])
  if (grepl("austria", f)) country[i] <- "Austria"
  if (grepl("sweden", f)) country[i] <- "Sweden"
  if (grepl("germany", f)) country[i] <- "Germany"
  if (grepl("france", f)) country[i] <- "France"
  if (grepl("(^|[^a-z])uk([^a-z]|$)|united.kingdom", f)) country[i] <- "United Kingdom"
}
readr::write_csv(data.frame(country, file = paths, expected_documents = NA_integer_, search_query = NA_character_,
  source_filter = NA_character_, export_date = NA_character_, date_range = NA_character_, language = NA_character_),
  "config/lexis_manifest.csv")
message("Review countries, dates, expected document counts and saved searches before running extraction.")
