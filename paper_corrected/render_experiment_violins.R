# Rscript --vanilla render_experiment_violins.R <Code_New root> <output Plots directory>
args <- commandArgs(trailingOnly = TRUE)
if (length(args) != 2L) stop("Expected the Code_New root and the output Plots directory.")
root <- normalizePath(args[1], mustWork = TRUE)
if (.Platform$OS.type == "windows") {
  version <- paste(R.version$major, sub("\\..*$", "", R.version$minor), sep = ".")
  user_lib <- file.path(Sys.getenv("USERPROFILE"), "AppData", "Local", "R", "win-library", version)
  if (dir.exists(user_lib)) .libPaths(c(.libPaths(), user_lib))
}
suppressPackageStartupMessages(library(ggplot2))
source(file.path(root, "experiment", "data_definition.R"), local = TRUE)
participants <- read.csv(file.path(root, "experiment", "data", "participants.csv"))
concentration <- factor(participants$PM25, levels = c(60, 120, 160, 220, 320))
stopifnot(!anyNA(concentration), all(table(concentration) > 0L))
destination <- file.path(args[2], "Boxplot")
dir.create(destination, recursive = TRUE, showWarnings = FALSE)

axis_titles <- c(PWSO = "Positive Emotion Self-Oriented", PWOO = "Positive Emotion Other-Oriented",
                 NWSO = "Negative Emotion Self-Oriented", NWOO = "Negative Emotion Other-Oriented")
for (category in categories) {
  responses <- participants[items[[category]]]
  stopifnot(!anyNA(responses), all(as.matrix(responses) %in% 1:5))
  scores <- data.frame(concentration, rating = rowMeans(responses))
  plot <- ggplot(scores, aes(concentration, rating)) +
    geom_violin(fill = "grey", colour = "black", trim = FALSE) +
    geom_boxplot(width = 0.25, fill = "white") +
    labs(x = expression(paste("Simulated ", plain(PM)[2.5], " (", mu, "g/", plain(m)^3, ")")),
         y = axis_titles[[category]])
  ggsave(file.path(destination, paste0(category, "_violin.png")), plot,
         width = 8, height = 4.5, units = "in", dpi = 600, bg = "white")
}
