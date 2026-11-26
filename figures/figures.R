# Rebuild Figures 1, 2 and S2 and Appendix Table S15 from the city-day panel.
# Run: Rscript figures/figures.R (or Rscript path/to/Code_New/figures/figures.R).
script_arg <- grep("^--file=", commandArgs(), value = TRUE)
script_path <- sub("^--file=", "", script_arg)
if (!length(script_path)) stop("Run this script with Rscript.")
code_dir <- dirname(dirname(normalizePath(script_path, mustWork = TRUE)))
output <- file.path(code_dir, "output", "figures")
dir.create(output, recursive = TRUE, showWarnings = FALSE)
if (.Platform$OS.type == "windows") {
  r_ver <- paste(R.version$major, sub("\\..*$", "", R.version$minor), sep = ".")
  .libPaths(c(.libPaths(), file.path(Sys.getenv("USERPROFILE"), "AppData", "Local",
                                     "R", "win-library", r_ver)))
}
suppressPackageStartupMessages({
  library(fixest)
  library(ggplot2)
})

panel <- as.data.frame(readxl::read_excel(file.path(code_dir, "data", "panel.xlsx")))
outcome_columns <- c(TNW = "total_negative_words", NWSO = "negative_words_self_oriented",
                     NWOO = "negative_words_other_oriented")
outcomes <- names(outcome_columns)
weather <- c("temp_max", "temp_min", "day_rain", "night_rain", "cloud_day",
             "cloud_night", "day_wind_speed", "night_wind_speed")
required <- c("date", "city", "AQI", "month", "day_of_week", "Holidays", "total_posts",
              unname(outcome_columns), weather)
stopifnot(all(required %in% names(panel)), all(complete.cases(panel[required])),
          !anyDuplicated(panel[c("city", "date")]), all(panel$total_posts > 0),
          all(panel$day_of_week %in% 1:7), all(panel$Holidays %in% 0:1))
for (outcome in outcomes) {
  panel[[outcome]] <- log1p(100 * panel[[outcome_columns[[outcome]]]] / panel$total_posts)
}

dates <- as.Date(panel$date, tz = "UTC")
stopifnot(all(as.integer(format(dates, "%u")) == panel$day_of_week),
          all(as.integer(format(dates, "%m")) == panel$month))
panel$weekend <- as.integer(panel$day_of_week >= 6)
max_quartiles <- quantile(panel$temp_max, c(.25, .75))
min_quartiles <- quantile(panel$temp_min, c(.25, .75))
panel$comfortable <- with(panel, as.integer(
  temp_max >= max_quartiles[1] & temp_max <= max_quartiles[2] &
    temp_min >= min_quartiles[1] & temp_min <= min_quartiles[2]))
panel$cloud_total <- panel$cloud_day + panel$cloud_night

# F reproduces the archived plots' actual weather terms: total cloud squared
# replaced nighttime wind squared in the original data-frame column naming.
# E follows manuscript Equation (1), including each of the eight weather squares.
squared_inputs <- list(F = c(weather[1:7], "cloud_total"), E = weather)
effects <- c(F = "city + month", E = "city^month")
fit_model <- function(outcome, exposure, model, data) {
  terms <- c(exposure, weather, paste0("I(", squared_inputs[[model]], "^2)"))
  fml <- as.formula(paste(outcome, "~", paste(terms, collapse = " + "), "|", effects[[model]]))
  fit <- feols(fml, data = data, vcov = ~city, nthreads = 1)
  stopifnot(nobs(fit) == nrow(data),
            degrees_freedom(fit, type = "t") == length(unique(data$city)) - 1L)
  fit
}

# Both the point and its interval are extracted by name from the same model.
statistics <- function(fit, terms) {
  test <- coeftable(fit)[terms, , drop = FALSE]
  ci <- confint(fit, level = .95)[terms, , drop = FALSE]
  data.frame(estimate = test[, 1], se = test[, 2], t = test[, 3], p = test[, 4],
             lower95 = ci[, 1], upper95 = ci[, 2], n = nobs(fit),
             df = as.integer(degrees_freedom(fit, type = "t")), row.names = NULL)
}

week_labels <- c("Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday")
groups <- list(day_of_week = week_labels, Holidays = c("Workday", "Day off"),
               comfortable = c("Undesirable", "Desirable"))
slopes <- list()
for (group in names(groups)) {
  codes <- if (group == "day_of_week") 1:7 else 0:1
  panel$group <- factor(panel[[group]], levels = codes)
  for (outcome in outcomes) {
    fit <- fit_model(outcome, "i(group, AQI)", "F", panel)
    slopes[[length(slopes) + 1L]] <- data.frame(
      outcome, grouping = group, group_code = codes, group = groups[[group]],
      n_group = as.integer(table(panel$group)), model = "F",
      statistics(fit, paste0("group::", codes, ":AQI")))
  }
}
slopes <- do.call(rbind, slopes)
write.csv(slopes, file.path(output, "group_slopes.csv"), row.names = FALSE)

# H0: AQI slope(group 1) - AQI slope(group 0) = 0. Weekend is a new
# binary fit that pools Saturday/Sunday, distinct from the seven-day model.
condition_labels <- c(weekend = "Weekend", Holidays = "Holiday", comfortable = "Temperature")
contrasts <- list()
for (outcome in outcomes) {
  for (condition in names(condition_labels)) {
    panel$condition <- panel[[condition]]
    for (model in names(effects)) {
      exposure <- if (model == "F") "AQI + AQI:condition" else "AQI * condition"
      fit <- fit_model(outcome, exposure, model, panel)
      test <- statistics(fit, "AQI:condition")
      baseline <- unname(coef(fit)["AQI"])
      contrasts[[length(contrasts) + 1L]] <- data.frame(
        outcome, condition, model, n_group0 = sum(panel$condition == 0),
        n_group1 = sum(panel$condition == 1), slope_group0 = baseline,
        slope_group1 = baseline + test$estimate, test)
      if (model == "F" && condition %in% c("Holidays", "comfortable")) {
        group_fit <- slopes[slopes$outcome == outcome & slopes$grouping == condition, ]
        stopifnot(max(abs(group_fit$estimate - c(baseline, baseline + test$estimate))) < 1e-9)
      }
    }
  }
}
contrasts <- do.call(rbind, contrasts)
stopifnot(nrow(slopes) == 33, nrow(contrasts) == 18)
write.csv(contrasts, file.path(output, "slope_differences.csv"), row.names = FALSE)

tab <- c("\\begin{table}[!ht]", "\\centering\\footnotesize",
         "\\begin{threeparttable}",
         "\\caption{Differences in AQI slopes by calendar and temperature conditions.}\\label{TAB:slope-sensitivity}",
         "\\setlength{\\tabcolsep}{3pt}",
         "\\begin{tabular}{@{}llrrcrrc@{}}", "\\toprule",
         " & & \\multicolumn{3}{c}{Model F} & \\multicolumn{3}{c}{Model E} \\\\",
         "\\cmidrule(lr){3-5}\\cmidrule(l){6-8}",
         "Outcome & Condition & Difference & 95\\% CI & $p$ & Difference & 95\\% CI & $p$ \\\\",
         "\\midrule")
cells <- function(row) {
  sprintf("$%.6f$ & $[%.6f,\\,%.6f]$ & $%s$", row$estimate, row$lower95, row$upper95,
          sprintf("%#.3g", row$p))
}
for (outcome in outcomes) {
  for (condition in names(condition_labels)) {
    subset_rows <- contrasts[contrasts$outcome == outcome & contrasts$condition == condition, ]
    title <- if (condition == "weekend") outcome else ""
    tab <- c(tab, paste(title, condition_labels[condition],
                        cells(subset_rows[subset_rows$model == "F", ]),
                        cells(subset_rows[subset_rows$model == "E", ]), sep = " & "))
    tab[length(tab)] <- paste0(tab[length(tab)], " \\\\")
  }
  if (outcome != tail(outcomes, 1)) tab <- c(tab, "\\addlinespace")
}
tab <- c(tab, "\\bottomrule", "\\end{tabular}", "\\begin{tablenotes}[flushleft]\\footnotesize",
         "\\item Each estimate is the first group's AQI slope minus the second's: Saturday/Sunday minus Monday--Friday, scheduled day off minus workday, or desirable minus undesirable temperature. A desirable day has both maximum and minimum temperature within their respective pooled interquartile ranges. Each contrast uses its own binary-condition regression on 1,444 city-days. Intervals and two-sided tests use city-clustered standard errors (four cities, three degrees of freedom).",
         "\\item Model F uses separate city and month fixed effects, a common conditional intercept, and the original figure weather terms. Model E includes the condition main effect, city-by-month fixed effects, and the eight weather variables and their squares. In Model F, squared total cloud cover takes the place of squared nighttime wind speed.",
         "\\item TNW, total negative words; NWSO, self-oriented negative words; NWOO, other-oriented negative words. Each outcome is the natural logarithm of one plus the count per 100 posts.",
         "\\end{tablenotes}", "\\end{threeparttable}", "\\end{table}")
writeLines(tab, file.path(output, "tableS15.tex"))

# Main figures retain the group slopes and their individual two-sided tests.
# Shared axes and full signed intervals allow direct visual comparison.
stars <- function(p) as.character(cut(p, c(-Inf, .001, .01, .05, Inf),
                                      labels = c("***", "**", "*", ""), right = FALSE))
slopes$stars <- stars(slopes$p)

# Each pair in Figure 1 is a separate pooled Model F fit on all city-days.
# Use the two calendar-day slopes themselves, including their covariance-based
# standard errors, rather than the weekend interaction contrast in Table S15.
weekend_panel <- transform(panel, group = factor(weekend, levels = 0:1))
weekend_slopes <- lapply(outcomes, function(outcome) {
  fit <- fit_model(outcome, "i(group, AQI)", "F", weekend_panel)
  data.frame(outcome, grouping = "weekend", group_code = 0:1,
             group = c("Weekday", "Weekend"), n_group = as.integer(table(weekend_panel$group)),
             model = "F", statistics(fit, c("group::0:AQI", "group::1:AQI")))
})
schedule_slopes <- slopes[slopes$grouping == "Holidays", setdiff(names(slopes), "stars")]
schedule_slopes$group <- c("Workday", "Holiday")[schedule_slopes$group_code + 1L]
calendar_estimates <- rbind(do.call(rbind, weekend_slopes), schedule_slopes)
calendar_estimates <- calendar_estimates[order(match(calendar_estimates$outcome, outcomes),
                                              match(calendar_estimates$grouping, c("weekend", "Holidays")),
                                              calendar_estimates$group_code), ]
calendar_estimates$fit_type <- "pooled_group_slope"
calendar_estimates$stars <- stars(calendar_estimates$p)
stopifnot(all(calendar_estimates$n == nrow(panel)), all(calendar_estimates$df == 3L),
          all(calendar_estimates$se > 0), nrow(calendar_estimates) == 12L)
write.csv(calendar_estimates, file.path(output, "figure1_calendar_estimates.csv"), row.names = FALSE)
source(file.path(code_dir, "figures", "render_calendar_panels.R"), local = TRUE)
render_calendar_panels(calendar_estimates, output)
facet_names <- c(TNW = "(a) Total negative words", NWSO = "(b) Self-oriented negative words",
                 NWOO = "(c) Other-oriented negative words")
slopes$panel <- factor(slopes$outcome, levels = outcomes, labels = facet_names)
blue <- "#1B6379"
plot_theme <- theme_bw(base_size = 11) +
  theme(panel.border = element_blank(), panel.grid.major.y = element_blank(),
        panel.grid.minor = element_blank(), panel.grid.major.x = element_line(colour = "grey88"),
        strip.background = element_blank(), strip.text = element_text(face = "bold", size = 9.5),
        axis.ticks = element_blank(), axis.text = element_text(colour = "grey15"),
        axis.title = element_text(size = 10))
save_pdf <- function(plot, name, width, height) {
  ggsave(file.path(output, name), plot, width = width, height = height, units = "in",
         device = grDevices::pdf, useDingbats = FALSE, timestamp = FALSE, bg = "white")
}

calendar <- slopes[slopes$grouping != "comfortable", ]
calendar$position <- match(calendar$group, rev(c(week_labels, "Workday", "Day off")))
fig1 <- ggplot(calendar, aes(x = estimate, y = position)) +
  geom_hline(yintercept = 2.5, colour = "grey75", linewidth = .35) +
  geom_vline(xintercept = 0, linetype = "dashed", colour = "grey40", linewidth = .4) +
  geom_segment(aes(x = lower95, xend = upper95, yend = position), linewidth = .7, colour = blue) +
  geom_point(colour = blue, size = 2.0) +
  geom_text(aes(label = stars), nudge_y = .24, size = 3.1, fontface = "bold") +
  facet_wrap(~panel, nrow = 1) +
  scale_y_continuous(breaks = 1:9, labels = rev(c(week_labels, "Workday", "Day off")),
                     expand = expansion(add = c(.45, .6))) +
  scale_x_continuous(labels = function(x) sprintf("%.3f", x),
                     breaks = function(lim) seq(ceiling(lim[1] * 1000),
                                                floor(lim[2] * 1000)) / 1000) +
  labs(x = "AQI slope (log points per AQI point)", y = NULL) + plot_theme
# The earlier reformatted manuscript describes the nine original calendar slopes.
dir.create(file.path(output, "legacy"), showWarnings = FALSE)
save_pdf(fig1, file.path("legacy", "figure1.pdf"), 8.6, 3.7)

temperature <- slopes[slopes$grouping == "comfortable", ]
temperature$position <- match(temperature$outcome, rev(outcomes)) +
  ifelse(temperature$group_code == 1L, -.16, .16)
temperature$group <- factor(temperature$group, levels = c("Undesirable", "Desirable"))
fig2 <- ggplot(temperature, aes(x = estimate, y = position, colour = group, shape = group)) +
  geom_vline(xintercept = 0, linetype = "dashed", colour = "grey40", linewidth = .4) +
  geom_segment(aes(x = lower95, xend = upper95, yend = position), linewidth = .75) +
  geom_point(size = 2.4) +
  geom_text(aes(x = upper95, label = stars), hjust = -.25, size = 3.3,
            fontface = "bold", show.legend = FALSE) +
  scale_y_continuous(breaks = 1:3, labels = c("Other-oriented negative words",
    "Self-oriented negative words", "Total negative words"), expand = expansion(add = .5)) +
  scale_x_continuous(labels = function(x) sprintf("%.3f", x), expand = expansion(mult = c(.05,.12))) +
  scale_colour_manual(values = c(Undesirable = blue, Desirable = "#985124")) +
  scale_shape_manual(values = c(Undesirable = 16, Desirable = 17)) +
  labs(x = "AQI slope (log points per AQI point)", y = NULL,
       colour = "Temperature", shape = "Temperature") +
  plot_theme + theme(legend.position = "top")
save_pdf(fig2, "figure2.pdf", 7.1, 3.0)

# S2's outcome is AQI. Removing a city-by-month intercept amounts to
# subtracting that city-month's mean AQI from every observation in the cell.
city_names <- c("Shanghai", "Beijing", "Tianjin", "Chongqing")
names(city_names) <- c("\u4e0a\u6d77", "\u5317\u4eac", "\u5929\u6d25", "\u91cd\u5e86")
scatter <- data.frame(date = dates, city = unname(city_names[panel$city]),
                      day = as.integer(format(dates, "%j")), AQI = panel$AQI)
stopifnot(!anyNA(scatter$city))
months <- interaction(panel$city, format(dates, "%Y-%m"), drop = TRUE)
scatter$mean_city_month <- ave(scatter$AQI, months, FUN = mean)
scatter$residual_AQI <- scatter$AQI - scatter$mean_city_month
stopifnot(max(abs(tapply(scatter$residual_AQI, months, mean))) < 1e-10)
write.csv(scatter, file.path(output, "figureS2_points.csv"), row.names = FALSE)
scatter_long <- rbind(transform(scatter, panel = "(a) Daily AQI", value = AQI),
                      transform(scatter, panel = "(b) AQI minus the city-month mean", value = residual_AQI))
figS2 <- ggplot(scatter_long, aes(x = day, y = value, colour = city)) +
  geom_hline(data = data.frame(panel = "(b) AQI minus the city-month mean"),
             aes(yintercept = 0), colour = "grey55", linewidth = .3) +
  geom_point(alpha = .55, size = .9) +
  facet_wrap(~panel, ncol = 1, scales = "free_y") +
  scale_colour_manual(values = c(Beijing = "#993A2D", Shanghai = blue,
                                 Tianjin = "#BA7900", Chongqing = "#73548C")) +
  labs(x = "Day of 2023", y = "AQI points", colour = NULL) +
  plot_theme + theme(legend.position = "bottom", strip.text = element_text(hjust = 0))
save_pdf(figS2, "figureS2.pdf", 6.7, 4.65)
