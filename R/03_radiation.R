# REMdb: Cs-137 air concentration, Bq/m3. Appendix B.
build_radiation <- function(years = YEARS) {
  x <- normal_names(read_input(file.path(RAW, "remdb_air.csv")))
  require_columns(x, c("country", "station_id", "year", "radionuclide", "medium", "unit", "value"))
  x <- x %>% mutate(country = country_name(country), year = num(year), value = num(value),
                    radionuclide = str_replace_all(tolower(radionuclide), "[^a-z0-9]", ""),
                    unit = str_replace_all(tolower(unit), "[[:space:]^]", ""),
                    unit = str_replace_all(unit, "³", "3")) %>%
    filter(country %in% COUNTRIES, year %in% years, radionuclide %in% c("cs137", "137cs"),
           tolower(trimws(medium)) == "air", unit %in% c("bq/m3", "bqm-3"), !is.na(value))
  nonnegative(x$value, "Cs-137")
  stopifnot(nrow(x) > 0, all(!is.na(x$station_id) & x$station_id != ""))
  station <- x %>% group_by(country, station_id, year) %>%
    summarise(station_value = mean(value), n_measurements = n(), .groups = "drop") %>%
    group_by(country, station_id) %>% filter(n_distinct(year) == length(years)) %>% ungroup()
  annual <- station %>% group_by(country, year) %>%
    summarise(rad_median = median(station_value), stations = n(), .groups = "drop") %>%
    group_by(country) %>% mutate(log_rad = log1p(rad_median),
      ln_rad_z = (log_rad - mean(log_rad)) / sqrt(mean((log_rad - mean(log_rad))^2))) %>% ungroup()
  stopifnot(nrow(annual) == length(COUNTRIES) * length(years))
  write_csv(station, file.path(DERIVED, "radiation_station_year.csv"))
  write_csv(annual, file.path(DERIVED, "radiation_country_year.csv"))
  annual
}
