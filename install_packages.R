packages <- c("dplyr", "tidyr", "readr", "readxl", "stringr", "pdftools", "fixest", "ggplot2", "broom")
missing <- setdiff(packages, rownames(installed.packages()))
if (length(missing)) install.packages(missing, repos = "https://cloud.r-project.org")
