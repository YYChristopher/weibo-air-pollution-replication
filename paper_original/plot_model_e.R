# Figure 3 (original-layout manuscript). figures/figures.R fits each AQI * condition model with | city^month.
args <- sub("^--file=", "", grep("^--file=", commandArgs(), value = TRUE))
root <- dirname(dirname(normalizePath(args, mustWork = TRUE)))
if (.Platform$OS.type == "windows") {
  r_ver <- paste(R.version$major, sub("\\..*$", "", R.version$minor), sep = ".")
  .libPaths(c(.libPaths(), file.path(Sys.getenv("USERPROFILE"), "AppData", "Local",
                                     "R", "win-library", r_ver)))
}
suppressPackageStartupMessages(library(ggplot2))
input <- file.path(root, "output", "figures", "slope_differences.csv")
if (!file.exists(input)) stop("Run figures/figures.R first.")
results <- subset(read.csv(input), model == "E")
conditions <- c("weekend", "Holidays", "comfortable")
outcomes <- c("TNW", "NWSO", "NWOO")
stopifnot(nrow(results) == 9, all(table(results$condition, results$outcome) == 1),
          setequal(results$outcome, outcomes), setequal(results$condition, conditions),
          all(results$n == 1444), all(results$df == 3),
          isTRUE(all.equal(results$p, 2 * pt(-abs(results$estimate / results$se), df = 3))),
          isTRUE(all.equal(results$lower95, results$estimate - qt(.975, 3) * results$se)),
          isTRUE(all.equal(results$upper95, results$estimate + qt(.975, 3) * results$se)))
out_dir <- file.path(root, "output", "original_layout_results")
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
write.csv(results, file.path(out_dir, "model_E.csv"), row.names = FALSE)
results$y <- 4 - match(results$condition, conditions)
results$word_type <- factor(results$outcome, levels = outcomes,
                            labels = c("Total negative words", "Self-oriented negative words",
                                       "Other-oriented negative words"))
results$p_label <- paste("p =", sprintf("%#.3g", results$p))
plot <- ggplot(results, aes(estimate, y)) +
  geom_vline(xintercept = 0, colour = "grey55", linewidth = 0.35, linetype = "dashed") +
  geom_segment(aes(x = lower95, xend = upper95, yend = y), colour = "#9B461B",
               linewidth = 0.8, lineend = "round") +
  geom_point(shape = 17, size = 2.7, colour = "#9B461B") +
  geom_text(aes(label = p_label), nudge_y = .24, size = 2.85) +
  facet_wrap(~ word_type, nrow = 1) +
  scale_y_continuous(breaks = 1:3, labels = c("Temperature", "Holiday", "Weekend"),
                     limits = c(.65, 3.45), expand = c(0, 0)) +
  scale_x_continuous(limits = c(-.00275, .00275), breaks = c(-.002, 0, .002),
                     labels = c("-0.002", "0", "0.002"), expand = c(0, 0)) +
  labs(x = "Difference in AQI slopes", y = NULL) +
  theme_minimal(base_size = 10) +
  theme(panel.grid.minor = element_blank(), panel.grid.major.y = element_blank(),
        panel.grid.major.x = element_line(colour = "grey92", linewidth = .3),
        panel.spacing = grid::unit(4, "mm"),
        strip.text = element_text(face = "bold", size = 9.1, margin = margin(b = 6)),
        axis.title.x = element_text(margin = margin(t = 6)),
        axis.text = element_text(colour = "grey20"), plot.margin = margin(4, 8, 2, 4))
ggsave(file.path(out_dir, "model_E.pdf"), plot, width = 7.15, height = 2.70,
       units = "in", device = grDevices::pdf, useDingbats = FALSE, timestamp = FALSE, bg = "white")
