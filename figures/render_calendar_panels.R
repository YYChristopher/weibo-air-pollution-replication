# Draw the four Figure 1 bars from the estimates, intervals and p values of their fitted models.
# The manuscript inserts black subcaptions below these PNGs; the combined PDF includes its own.
render_calendar_panels <- function(calendar, output) {
  outcomes <- c("TNW", "NWSO", "NWOO")
  labels <- c(TNW = "(a) Daily negative words", NWSO = "(b) Self-oriented negative words",
              NWOO = "(c) Other-oriented negative words")
  calendar$day <- factor(calendar$group, levels = c("Weekday", "Weekend", "Workday", "Holiday"))
  calendar$series <- factor(calendar$grouping, levels = c("weekend", "Holidays"),
                            labels = c("Calendar", "Work schedule"))
  stopifnot(nrow(calendar) == 12L, !anyNA(calendar$day), !anyNA(calendar$series),
            setequal(calendar$outcome, outcomes), all(table(calendar$outcome, calendar$day) == 1L))
  limits <- range(0, calendar$lower95, calendar$upper95)
  pad <- diff(limits) * .035
  ylim <- c(limits[1] - pad, limits[2] + 2.5 * pad)
  destination <- file.path(output, "New_bar")
  dir.create(destination, recursive = TRUE, showWarnings = FALSE)

  plots <- list()
  for (outcome_name in outcomes) {
    data <- calendar[calendar$outcome == outcome_name, ]
    plot <- ggplot(data, aes(day, estimate, fill = series)) +
      geom_hline(yintercept = 0, colour = "grey50", linewidth = .3) +
      geom_col(width = .7) +
      geom_errorbar(aes(ymin = lower95, ymax = upper95), width = .18, linewidth = .4) +
      geom_text(aes(y = upper95 + pad, label = stars), size = 4.4) +
      geom_vline(xintercept = 2.5, linetype = "dashed", linewidth = .4) +
      scale_fill_manual(values = c(Calendar = "#F4A582", "Work schedule" = "#92C5DE")) +
      scale_y_continuous(labels = function(x) sprintf("%.3f", x),
                         breaks = seq(floor(ylim[1] * 1000), ceiling(ylim[2] * 1000)) / 1000) +
      coord_cartesian(ylim = ylim) +
      scale_x_discrete(expand = expansion(add = .6)) +
      labs(y = "Effect of AQI", x = NULL, fill = "Group") +
      theme_minimal(base_size = 14) +
      theme(axis.text = element_text(colour = "grey20"))
    ggsave(file.path(destination, paste0(outcome_name, "_day.png")), plot = plot,
           device = grDevices::png, width = 795 / 96, height = 442 / 96,
           units = "in", dpi = 288, bg = "white")
    plots[[outcome_name]] <- plot + labs(caption = labels[[outcome_name]]) +
      theme(plot.caption.position = "plot",
            plot.caption = element_text(hjust = .5, colour = "black", size = 13))
  }

  grDevices::pdf(file.path(output, "figure1.pdf"), width = 14, height = 8.5,
                 useDingbats = FALSE, timestamp = FALSE, bg = "white")
  on.exit(grDevices::dev.off(), add = TRUE)
  grid::grid.newpage()
  grid::pushViewport(grid::viewport(layout = grid::grid.layout(2, 4)))
  positions <- list(TNW = c(2, 3), NWSO = c(1, 2), NWOO = c(3, 4))
  for (outcome_name in outcomes) {
    row <- if (outcome_name == "TNW") 1 else 2
    print(plots[[outcome_name]], vp = grid::viewport(layout.pos.row = row,
                                                      layout.pos.col = positions[[outcome_name]]))
  }
}
