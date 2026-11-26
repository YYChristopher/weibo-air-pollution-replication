# Rscript render_corrected_observational.R <Code_New/output> <manuscript Plots directory>
args <- commandArgs(trailingOnly = TRUE)
if (length(args) != 2L) {
  stop("Supply the analysis output directory and the destination Plots directory.")
}
if (.Platform$OS.type == "windows") {
  minor <- sub("\\..*$", "", R.version$minor)
  .libPaths(c(.libPaths(), file.path(Sys.getenv("USERPROFILE"), "AppData", "Local",
                                    "R", "win-library", paste(R.version$major, minor, sep = "."))))
}
suppressPackageStartupMessages(library(ggplot2))
source_dir <- file.path(args[1], "figures")
bar_dir <- file.path(args[2], "New_bar")
scatter_dir <- file.path(args[2], "scatter")
dir.create(bar_dir, recursive = TRUE, showWarnings = FALSE)
dir.create(scatter_dir, recursive = TRUE, showWarnings = FALSE)

slopes <- read.csv(file.path(source_dir, "group_slopes.csv"), colClasses = c(model = "character"))
stopifnot(nrow(slopes) == 33L, all(slopes$model == "F"), all(slopes$n == 1444L),
          all(slopes$df == 3L), all(slopes$se > 0),
          !anyDuplicated(slopes[c("outcome", "grouping", "group_code")]))
critical_t <- qt(.975, slopes$df)
stopifnot(max(abs(slopes$lower95 - (slopes$estimate - critical_t * slopes$se))) < 1e-10,
          max(abs(slopes$upper95 - (slopes$estimate + critical_t * slopes$se))) < 1e-10,
          max(abs(slopes$p - 2 * pt(-abs(slopes$estimate / slopes$se), slopes$df))) < 1e-9)
slopes$stars <- as.character(cut(slopes$p, c(-Inf, .001, .01, .05, Inf),
                                 labels = c("***", "**", "*", ""), right = FALSE))

# Original physical canvas dimensions, at three times the pixel density.
save_png <- function(plot, path, width = 795, height = 442) {
  ggsave(path, plot = plot, device = grDevices::png, width = width / 96,
         height = height / 96, units = "in", dpi = 288, bg = "white")
}
week <- c("Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday")
calendar <- subset(slopes, grouping %in% c("day_of_week", "Holidays") &
                     outcome %in% c("TNW", "NWOO"))
calendar$day <- factor(calendar$group, levels = c(week, "Workday", "Day off"),
                       labels = c(week, "Workday", "Holiday"))
calendar$series <- factor(calendar$grouping, levels = c("day_of_week", "Holidays"),
                          labels = c("Week", "Holiday"))
stopifnot(!anyNA(calendar$day), all(table(calendar$outcome, calendar$day) == 1L))
limits <- range(0, calendar$lower95, calendar$upper95)
calendar_pad <- diff(limits) * .035
calendar_limits <- c(limits[1] - calendar_pad, limits[2] + 2.5 * calendar_pad)
for (outcome_name in c("TNW", "NWOO")) {
  d <- calendar[calendar$outcome == outcome_name, ]
  calendar_plot <- ggplot(d, aes(day, estimate, fill = series)) +
    geom_hline(yintercept = 0, colour = "grey50", linewidth = .3) +
    geom_col(width = .8) +
    geom_errorbar(aes(ymin = lower95, ymax = upper95), width = .2, linewidth = .4) +
    geom_text(aes(y = upper95 + calendar_pad, label = stars), size = 4.4) +
    geom_vline(xintercept = 7.5, linetype = "dashed", linewidth = .4) +
    scale_fill_manual(values = c(Week = "#F4A582", Holiday = "#92C5DE")) +
    scale_y_continuous(labels = function(x) sprintf("%.3f", x), breaks = seq(-.001,.005,.001)) +
    coord_cartesian(ylim = calendar_limits) +
    scale_x_discrete(expand = expansion(add = .6)) +
    labs(y = "Effect of AQI", x = NULL, fill = "Group") +
    theme_minimal(base_size = 14) +
    theme(axis.text.x = element_text(angle = 45, hjust = 1),
          axis.text = element_text(colour = "grey20"))
  save_png(calendar_plot, file.path(bar_dir, paste0(outcome_name, "_day.png")))
}

temps <- subset(slopes, grouping == "comfortable")
temps$word <- factor(temps$outcome, levels = c("TNW", "NWSO", "NWOO"),
                     labels = c("Total Negative Words", "Self-Oriented Negative Words",
                                "Other-Oriented Negative Words"))
temps$group <- factor(temps$group, levels = c("Undesirable", "Desirable"))
stopifnot(!anyNA(temps$word), !anyNA(temps$group), all(table(temps$word, temps$group) == 1L))
temp_pad <- diff(range(0, temps$lower95, temps$upper95)) * .035
dodge <- position_dodge(.7)
temperature_plot <- ggplot(temps, aes(word, estimate, fill = group)) +
  geom_hline(yintercept = 0, colour = "grey55", linewidth = .3) +
  geom_col(width = .7, position = dodge) +
  geom_errorbar(aes(ymin = lower95, ymax = upper95), position = dodge, width = .4,
                linewidth = .4) +
  geom_text(aes(label = stars, y = upper95 + temp_pad), position = dodge, size = 4.4) +
  scale_fill_manual(values = c(Undesirable = "#d73027", Desirable = "#088247")) +
  scale_y_continuous(labels = function(x) sprintf("%.3f", x),
                     breaks = seq(-.001,.005,.001),
                     expand = expansion(add = c(temp_pad, 2 * temp_pad))) +
  labs(y = "Effect of AQI", x = NULL, fill = "Weather") +
  theme_minimal(base_size = 14) +
  theme(axis.text.x = element_text(size = 9, face = "bold"), axis.text = element_text(colour = "grey20"),
        panel.grid = element_blank(), legend.position = "inside",
        legend.position.inside = c(.27, .89), legend.text = element_text(size = 8),
        legend.title = element_text(size = 9), legend.key.size = grid::unit(.4, "cm"),
        legend.background = element_rect(fill = "white", colour = "black", linewidth = .4))
save_png(temperature_plot, file.path(bar_dir, "tempbar2.png"))

points <- read.csv(file.path(source_dir, "figureS2_points.csv"))
points$city <- factor(points$city, levels = c("Shanghai", "Beijing", "Tianjin", "Chongqing"))
month <- format(as.Date(points$date), "%Y-%m")
city_month <- interaction(points$city, month, drop = TRUE)
residual_aqi <- points$AQI - ave(points$AQI, city_month, FUN = mean)
stopifnot(nrow(points) == 1444L, !anyNA(points), !anyDuplicated(points[c("city","date")]),
          nlevels(city_month) == 48L, max(abs(residual_aqi - points$residual_AQI)) < 1e-8,
          max(abs(tapply(residual_aqi, city_month, mean))) < 1e-10)
residual_plot <- ggplot(points, aes(day, residual_AQI, colour = city)) +
  geom_hline(yintercept = 0, colour = "grey65", linewidth = .3) +
  geom_point(alpha = .6, size = 1.5) +
  scale_colour_manual(values = c(Shanghai = "blue", Beijing = "red", Tianjin = "green",
                                 Chongqing = "purple")) +
  labs(x = "Day of Year", y = "AQI minus city-month mean", colour = "City") +
  theme_classic(base_size = 14) +
  theme(axis.text = element_text(colour = "grey20"))
save_png(residual_plot, file.path(scatter_dir, "residual.png"), 800, 438)
