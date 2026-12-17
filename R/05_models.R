# Main reconstructed April 2026 model sequence. Compare coefficients against reference CSV.
fit_ppml <- function(data, rhs, fe = "cp + ct", cluster = ~cp, offset = NULL) {
  f <- as.formula(paste("M ~", rhs, "|", fe))
  fixest::fepois(f, data = data, vcov = cluster, offset = offset)
}
fit_main_models <- function(p) {
  b <- "treat_hm:Post87"
  r <- "treat_hm:Post87:ln_rad"
  m <- "treat_hm:Post87:media_z"
  f <- "treat_hm:Post87:fear_z"
  u <- "treat_hm:Post87:unc_z"
  prod <- "ln_prod_lag1"
  rhs <- function(...) paste(..., collapse = " + ")
  t1 <- list(t1_1 = b, t1_2 = rhs(b, r), t1_3 = rhs(b, m), t1_4 = rhs(b, r, m), t1_5 = rhs(b, r, m, prod))
  t2 <- list(t2_1 = rhs(b, f), t2_2 = rhs(b, u), t2_3 = rhs(b, f, u), t2_4 = rhs(b, f, u, r), t2_5 = rhs(b, f, u, r, prod))
  models <- lapply(c(t1, t2), function(x) fit_ppml(p, x))
  models$event_study <- fit_ppml(p, sprintf("i(year, treat_hm, ref = %d)", EVENT_REFERENCE))
  models
}
