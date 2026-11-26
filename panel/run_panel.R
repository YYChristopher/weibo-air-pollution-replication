# Observational regressions for Tables 1--4 and S2--S9. Run with Rscript or source().
source_paths <- unlist(lapply(sys.frames(), function(x) x$ofile), use.names = FALSE)
cli_paths <- sub("^--file=", "", grep("^--file=", commandArgs(), value = TRUE))
entry <- c(rev(source_paths), cli_paths)
entry <- entry[basename(entry) == "run_panel.R" & file.exists(entry)]
if (!length(entry)) stop("Run the entire panel/run_panel.R script.")
module <- dirname(normalizePath(entry[1], winslash = "/"))
code_new <- dirname(module)
inputs <- file.path(code_new, "data")
if (!all(file.exists(file.path(inputs, c("panel.xlsx", "ap_sta_res.csv"))))) {
  stop("Missing panel.xlsx or ap_sta_res.csv in Code_New/data.")
}
out <- file.path(code_new, "output", "panel")
dir.create(out, recursive = TRUE, showWarnings = FALSE)
if (.Platform$OS.type == "windows") {
  # Some Windows launchers start R under the C locale. The input join keys
  # contain Chinese city names, so use a UTF-8 character locale in that case.
  if (!l10n_info()[["UTF-8"]]) invisible(Sys.setlocale("LC_CTYPE", ".UTF-8"))
  r_minor <- paste(R.version$major, sub("\\..*", "", R.version$minor), sep = ".")
  user_lib <- file.path(Sys.getenv("USERPROFILE"), "AppData", "Local", "R", "win-library", r_minor)
  if (dir.exists(user_lib)) .libPaths(c(.libPaths(), user_lib))
}
suppressPackageStartupMessages(library(fixest))
panel <- as.data.frame(readxl::read_excel(file.path(inputs, "panel.xlsx")))
discussion_file <- file.path(inputs, "ap_sta_res.csv")
discussion <- read.csv(text = iconv(readLines(discussion_file, warn = FALSE),
                                    from = "GB18030", to = "UTF-8"), encoding = "UTF-8")

# Join by city and calendar day; never rely on the ordering of either file.
key <- function(city, date) paste(city, as.character(date), sep = "/")
panel_key <- key(panel$city, as.Date(panel$date))
discussion_key <- key(discussion$city, as.Date(discussion$date, "%Y/%m/%d"))
stopifnot(!anyDuplicated(panel_key), !anyDuplicated(discussion_key),
          setequal(panel_key, discussion_key))
panel$total_comment <- discussion$total_comment[match(panel_key, discussion_key)]

outcome_fields <- c(PWPW = "posts_with_positive_words", TPW = "total_positive_words",
                    PWNW = "posts_with_negative_words", TNW = "total_negative_words",
                    PWSO = "positive_words_self_oriented", PWOO = "positive_words_other_oriented",
                    NWSO = "negative_words_self_oriented", NWOO = "negative_words_other_oriented")
weather <- c("temp_max", "temp_min", "day_rain", "night_rain", "cloud_day",
             "cloud_night", "day_wind_speed", "night_wind_speed")
squares <- paste0(weather, "_Sq")
pollutants <- c("PM2_5", "PM10", "NO2", "SO2", "O3", "CO")
required <- c("total_posts", "AQI", "city", "month", "day_of_week", "total_comment",
              unname(outcome_fields), weather, pollutants)
stopifnot(all(required %in% names(panel)), all(complete.cases(panel[required])),
          all(panel$total_posts > 0), all(panel$AQI >= 0), length(unique(panel$city)) == 4L)
for (y in names(outcome_fields)) {
  panel[[y]] <- log1p(100 * panel[[outcome_fields[[y]]]] / panel$total_posts)
}
panel[squares] <- panel[weather]^2
boundaries <- c(0, 50, 100, 150, 200, 300, Inf)
band_labels <- c("[0,50]", "(50,100]", "(100,150]", "(150,200]", "(200,300]", ">300")
panel$band <- cut(panel$AQI, breaks = boundaries, include.lowest = TRUE, right = TRUE,
                  labels = FALSE)
band_city <- as.data.frame(table(city = panel$city,
                                 band = factor(panel$band, levels = 1:6, labels = band_labels)))
names(band_city)[3] <- "city_days"
city_names <- setNames(c("Beijing", "Shanghai", "Tianjin", "Chongqing"),
                       c("\u5317\u4eac", "\u4e0a\u6d77", "\u5929\u6d25", "\u91cd\u5e86"))
band_city$city <- unname(city_names[as.character(band_city$city)])
stopifnot(!anyNA(band_city$city))
write.csv(band_city, file.path(out, "band_counts_by_city.csv"), row.names = FALSE)

terms_weather <- c(weather, squares)
word_types <- c("TPW", "TNW", "PWSO", "PWOO", "NWSO", "NWOO")
alternative <- c("PWPW", "PWNW")
# Use finite-sample city clustering throughout, independent of session options.
city_ssc <- ssc(K.adj = TRUE, K.fixef = "nonnested", K.exact = FALSE,
                G.adj = TRUE, G.df = "min", t.df = "min")
make_fit <- function(outcome, exposures, fixed_effects) {
  rhs <- paste(c(exposures, terms_weather), collapse = " + ")
  formula <- as.formula(paste(outcome, "~", rhs, "|", fixed_effects))
  feols(formula, data = panel, vcov = ~city, ssc = city_ssc, nthreads = 1L)
}
pack <- function(fit, spec, y) {
  ct <- coeftable(fit)
  ci <- confint(fit)
  df <- degrees_freedom(fit, "t")
  stopifnot(nobs(fit) == nrow(panel), !length(fit$collin.var), df == 3,
            identical(rownames(ct), rownames(ci)))
  data.frame(spec, outcome = y, term = rownames(ct), estimate = ct[, 1], se = ct[, 2],
             t = ct[, 3], p = ct[, 4], lower95 = ci[, 1], upper95 = ci[, 2],
             n = nobs(fit), df = df, adj_r2 = as.numeric(r2(fit, "ar2")), row.names = NULL)
}
results <- list()
for (y in names(outcome_fields)) {
  results[[paste("linear", y)]] <- pack(make_fit(y, "AQI", "city^month"), "linear", y)
  results[[paste("bands", y)]] <- pack(make_fit(y, "i(band, ref = 1)", "city^month"), "bands", y)
  for (pollutant in pollutants) {
    results[[paste(pollutant, y)]] <- pack(make_fit(y, pollutant, "city^month"), pollutant, y)
  }
}
for (y in word_types) {
  results[[paste("discussion", y)]] <- pack(
    make_fit(y, c("AQI", "total_comment"), "city^month + day_of_week"), "discussion", y)
}
estimates <- do.call(rbind, results)
write.csv(estimates, file.path(out, "panel_estimates.csv"), row.names = FALSE)

# Log-point slopes and the exact multiplicative change in the fitted geometric
# mean of (1 + words per 100 posts), for the continuous-AQI specification.
linear <- subset(estimates, spec == "linear" & term == "AQI" & outcome %in% word_types)
aqi_sd <- sd(panel$AQI)
changes <- do.call(rbind, lapply(c(one_unit = 1, one_sd = aqi_sd), function(delta) {
  data.frame(outcome = linear$outcome, beta = linear$estimate, delta_aqi = delta,
             percent_change_in_one_plus_rate = 100 * expm1(delta * linear$estimate))
}))
write.csv(changes, file.path(out, "effect_sizes.csv"), row.names = FALSE)
counts <- data.frame(
  measure = c("city_days", "cities", "dates", "city_months", "total_posts", "AQI_mean",
              "AQI_median", "AQI_sd", "AQI_min", "AQI_max", names(outcome_fields)),
  value = c(nrow(panel), length(unique(panel$city)), length(unique(as.Date(panel$date))),
            length(unique(interaction(panel$city, panel$month))), sum(panel$total_posts),
            mean(panel$AQI), median(panel$AQI), aqi_sd, min(panel$AQI), max(panel$AQI),
            colSums(panel[unname(outcome_fields)]))
)
write.csv(counts, file.path(out, "panel_descriptives.csv"), row.names = FALSE)
source(file.path(module, "cross_equation.R"), local = TRUE)
source(file.path(module, "tables.R"), local = TRUE)
message("Observational models, contrasts and 12 tables written to ", out)
