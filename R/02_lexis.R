# Appendix C relevance and tone dictionaries; PDF splitting is reconstructed.
# Never writes article text to disk; only aggregate counts and diagnostics.
read_dictionary <- function(path = "config/media_dictionary.csv") {
  d <- read_csv(require_file(path), show_col_types = FALSE)
  require_columns(d, c("category", "term", "match"))
  stopifnot(all(str_detect(d$term, "^[a-z0-9 -]+$")))
  d
}

dictionary_pattern <- function(d, category) {
  terms <- d %>% filter(.data$category == .env$category) %>%
    arrange(desc(nchar(term))) %>% pull(term)
  regex(paste0("\\b(?:", paste(str_replace_all(terms, " ", "\\\\s+"), collapse = "|"), ")\\b"), ignore_case = TRUE)
}

is_relevant <- function(text, d) {
  if (str_detect(text, dictionary_pattern(d, "anchor"))) return(TRUE)
  words <- str_extract_all(str_to_lower(text), "[[:alnum:]]+(?:-[[:alnum:]]+)*")[[1]]
  generic <- which(words %in% d$term[d$category == "generic"])
  context <- which(words %in% d$term[d$category == "context"])
  length(generic) > 0 && length(context) > 0 && any(abs(outer(generic, context, "-")) <= 8)
}

split_articles <- function(text) {
  # January/February exports started each article with Page 1 of N.
  page_start <- "(?im)^[ \t]*Page[ \t]+1[ \t]+of[ \t]+\\d+[ \t]*$"
  if (str_detect(text, page_start)) {
    parts <- str_split(text, "(?im)(?=^[ \t]*Page[ \t]+1[ \t]+of[ \t]+\\d+[ \t]*$)")[[1]]
    return(parts[str_detect(parts, page_start)])
  }
  # The earlier Austrian export used End of Document.
  if (str_detect(text, regex("End of Document", ignore_case = TRUE))) {
    parts <- str_split(text, regex("End of Document", ignore_case = TRUE))[[1]]
    return(parts[str_detect(parts, regex("Length:|Body:", ignore_case = TRUE))])
  }
  parts <- str_split(text, "(?m)^\\s*(?=\\d+\\.\\s+[^\\n]+)")[[1]]
  parts[str_detect(parts, "(?m)^\\d+\\.\\s+") | str_detect(parts, "(?im)^\\s*Length:")]
}
parse_lexis_file <- function(path, country, dictionary, expected = NA_real_) {
  text <- paste(pdftools::pdf_text(require_file(path)), collapse = "\n")
  text <- str_replace_all(text, "\\r\\n?", "\n")
  parts <- split_articles(text)
  if (length(parts) <= 1 && str_count(text, regex("(?m)^\\s*Length:", ignore_case = TRUE)) > 1) {
    stop("Article boundaries ambiguous in ", path)
  }
  if (!length(parts)) stop("No article boundaries in ", path)
  # Date extraction restricted to header, to avoid using years mentioned in the article body.
  # Ambiguous dates are flagged rather than silently assigned.
  extract_year <- function(t) {
    header <- str_split(t, "(?i)\\b(?:Length:|Body:)", n = 2)[[1]][1]
    header <- substr(header, 1, 1500)
    ys <- unique(str_extract_all(header, "\\b(?:19[89][0-9]|2000)\\b")[[1]])
    if (length(ys) == 1) as.integer(ys) else NA_integer_
  }
  year <- vapply(parts, extract_year, integer(1))
  bodies <- vapply(parts, function(t) {
    p <- str_split(t, "(?im)^\\s*Body:\\s*", n = 2)[[1]]
    if (length(p) == 2) p[2] else t
  }, character(1))
  # If no Body: marker the whole block is counted; flagged in audit for review.
  n <- length(parts)
  relevant <- vapply(bodies, is_relevant, logical(1), d = dictionary)
  article <- tibble(country = country, file = basename(path), doc_id = seq_len(n), year = year,
                    total_words = str_count(bodies, "\\b[[:alnum:]]+(?:['’-][[:alnum:]]+)*\\b"),
                    relevant = relevant,
                    fear = if_else(relevant, str_count(bodies, dictionary_pattern(dictionary, "fear")), 0L),
                    reassure = if_else(relevant, str_count(bodies, dictionary_pattern(dictionary, "reassure")), 0L),
                    uncertainty = if_else(relevant, str_count(bodies, dictionary_pattern(dictionary, "uncertainty")), 0L))
  header_n <- str_match(text, regex("Documents\\s*\\(\\s*([0-9,]+)\\s*\\)", ignore_case = TRUE))[1, 2]
  if (is.na(expected) && !is.na(header_n)) expected <- as.numeric(gsub(",", "", header_n))
  diagnostic <- tibble(country = country, file = basename(path), expected_documents = expected,
                       parsed_documents = n, missing_year = sum(is.na(year)),
                       missing_body_marker = sum(!str_detect(parts, regex("(?m)^\\s*Body:", ignore_case = TRUE))),
                       zero_word_documents = sum(article$total_words == 0))
  list(article = article, diagnostic = diagnostic)
}
aggregate_media <- function(article, years = YEARS) {
  article %>% filter(year %in% years) %>% group_by(country, year) %>%
    summarise(total_docs = n(), relevant_docs = sum(relevant),
              total_words = sum(total_words), relevant_words = sum(total_words[relevant]),
              fear_mentions = sum(fear), reassure_mentions = sum(reassure),
              uncertainty_mentions = sum(uncertainty), .groups = "drop") %>%
    mutate(nuclear_share_words = if_else(total_words > 0, relevant_words / total_words, NA_real_),
           nuclear_share_docs = relevant_docs / total_docs,
           fear_index_A_per_10k = if_else(relevant_words > 0, 10000 * (fear_mentions - reassure_mentions) / relevant_words, NA_real_),
           uncertainty_index_A_per_10k = if_else(relevant_words > 0, 10000 * uncertainty_mentions / relevant_words, NA_real_))
}
build_media <- function(years = YEARS) {
  manifest <- read_csv(require_file("config/lexis_manifest.csv"), show_col_types = FALSE)
  require_columns(manifest, c("country", "file", "expected_documents"))
  if (!nrow(manifest)) stop("Populate config/lexis_manifest.csv from original exports")
  manifest$country <- country_name(manifest$country)
  unique_key(manifest, c("country", "file"), "Lexis manifest")
  if (!setequal(unique(manifest$country), COUNTRIES)) stop("Manifest must cover all five countries")
  paths <- file.path(RAW, "lexis", manifest$file)
  invisible(vapply(paths, require_file, character(1)))
  if (anyDuplicated(unname(tools::md5sum(paths)))) stop("Duplicate PDF files in manifest")
  d <- read_dictionary()
  parsed <- lapply(seq_len(nrow(manifest)), function(i) parse_lexis_file(
    file.path(RAW, "lexis", manifest$file[i]), manifest$country[i], d, num(manifest$expected_documents[i])))
  counts <- bind_rows(lapply(parsed, `[[`, "article"))
  diag <- bind_rows(lapply(parsed, `[[`, "diagnostic"))
  write_audit(diag, "lexis_file_diagnostics.csv")
  if (any(diag$missing_year > 0 | diag$zero_word_documents > 0 | (!is.na(diag$expected_documents) & diag$parsed_documents != diag$expected_documents))) {
    stop("Lexis article counts/date parsing need review; inspect diagnostics")
  }
  if (any(diag$missing_body_marker > 0)) warning("Some articles lacked Body:; metadata may be counted")
  annual <- aggregate_media(counts, years)
  write_csv(annual, file.path(DERIVED, "media_country_year.csv"))
  annual
}
