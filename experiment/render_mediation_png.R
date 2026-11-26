# Figures 5 and S9 in the original-layout manuscript and appendix use the original plot.mediate layout for linear additive models.
# The fitted regressions provide the points; participant bootstrap percentiles give the intervals.
render_mediation_panel <- function(values, path, height) {
  effect_order <- c("indirect", "direct", "total")
  stopifnot(nrow(values) == length(effect_order), setequal(values$effect, effect_order))
  v <- values[match(effect_order, values$effect), ]
  stopifnot(all(is.finite(as.matrix(v[c("estimate", "lower", "upper")]))), all(v$lower <= v$upper))
  # Each archived panel uses its own axis based on the interval endpoints.
  xlim <- range(c(0, v$lower, v$upper, v$estimate)) * 1.2
  y <- 3:1
  grDevices::png(path, width = 767, height = height, units = "px",
                 res = 96, pointsize = 12, bg = "white")
  on.exit(grDevices::dev.off())
  graphics::par(mar = c(5.1, 4.1, 4.1, 2.1))
  graphics::plot(rep(0, 3), y, type = "n", xlim = xlim, ylim = c(.5, 3.5),
                 xlab = "", ylab = "", xaxt = "n", yaxt = "n")
  ticks <- graphics::axTicks(1)
  # NWSO uses scientific axis labels in the submitted figure, the others decimal.
  tick_labels <- format(ticks, trim = TRUE, scientific = v$category[1] == "NWSO")
  graphics::axis(1, at = ticks, labels = tick_labels)
  graphics::points(v$estimate, y, pch = 19, cex = .85)
  graphics::segments(v$lower, y, v$upper, y, lwd = 1.5)
  graphics::axis(2, at = y, labels = c("ACME", "ADE", "Total\nEffect"), las = 1)
  graphics::abline(v = 0, lty = 2)
}

render_mediation_pngs <- function(med, output_dir) {
  dir.create(output_dir, recursive = TRUE, showWarnings = FALSE)
  for (category in unique(med$category)) {
    for (adjusted in c(FALSE, TRUE)) {
      adjustment <- if (adjusted) "adjusted" else "unadjusted"
      suffix <- if (adjusted) "_control.png" else ".png"
      rows <- med$category == category & med$adjustment == adjustment
      render_mediation_panel(med[rows, ], file.path(output_dir, paste0(category, suffix)),
                             height = if (adjusted) 442 else 445)
    }
  }
}
