# Rscript path/to/Code_New/experiment/run_experiment.R
module_dir <- dirname(normalizePath(sub("^--file=", "", grep("^--file=", commandArgs(), value = TRUE))))
out <- file.path(dirname(module_dir), "output", "experiment")
dir.create(file.path(out, "plots"), recursive = TRUE, showWarnings = FALSE)
source(file.path(module_dir, "data_definition.R"), local = TRUE)
raw <- read.csv(file.path(module_dir, "data", "participants.csv"))
stopifnot(identical(names(raw), analysis_columns), all(complete.cases(raw)),
          all(raw$gender %in% 0:1), all(as.matrix(raw[word_columns]) >= 0),
          all(as.matrix(raw[unlist(items)]) %in% 1:5),
          all(raw$PM25 == c(60, 120, 160, 220, 320)[raw$aqi_level - 1L]))
ratings <- sapply(items, function(vars) rowMeans(raw[vars]))
stopifnot(nrow(raw) == 815L, identical(as.integer(table(raw$PM25)), c(162L,166L,162L,163L,162L)),
          all(complete.cases(raw[c("PM25", "age", "gender", categories)], ratings)))
desc_values <- cbind(raw[c("TPW","TNW",categories)], as.data.frame(ratings))
names(desc_values) <- c("TPW","TNW",categories, paste0(categories,"_rating"))
descriptives <- t(sapply(desc_values, function(v) c(n = length(v), min = min(v), max = max(v),
                                                      mean = mean(v), sd = sd(v))))
write.csv(descriptives, file.path(out, "descriptives.csv"))
groups <- factor(raw$PM25)
age_fit <- aov(raw$age ~ groups)
gender_counts <- table(groups, raw$gender)
gender_fit <- chisq.test(gender_counts)
age_summary <- summary(age_fit)[[1]]
write.csv(data.frame(age_F = age_summary[1L,"F value"], age_p = age_summary[1L,"Pr(>F)"],
                     age_df = age_summary$Df[1L], age_residual_df = age_summary$Df[2L],
                     age_ss = age_summary[1L,"Sum Sq"], age_residual_ss = age_summary[2L,"Sum Sq"],
                     age_ms = age_summary[1L,"Mean Sq"], age_residual_ms = age_summary[2L,"Mean Sq"],
                     gender_df = unname(gender_fit$parameter),
                     gender_chisq = unname(gender_fit$statistic), gender_p = gender_fit$p.value),
          file.path(out,"balance_overall.csv"), row.names = FALSE)
write.csv(data.frame(PM25 = levels(groups), participants = as.integer(table(groups)),
                     males = as.integer(gender_counts[, "0"]), females = as.integer(gender_counts[, "1"]),
                     age_mean = unname(tapply(raw$age, groups, mean)),
                     age_sd = unname(tapply(raw$age, groups, sd))), file.path(out, "group_summary.csv"),
          row.names = FALSE)
write.csv(data.frame(participants = nrow(raw), males = sum(raw$gender == 0), females = sum(raw$gender == 1),
                     age_mean = mean(raw$age), age_sd = sd(raw$age)), file.path(out, "sample.csv"),
          row.names = FALSE)
comparisons <- combn(levels(groups), 2L)
keys <- apply(comparisons, 2L, function(pair) paste(rev(pair), collapse = "-"))
age_p <- TukeyHSD(age_fit)[[1]][keys, "p adj"]
gender_p <- apply(comparisons, 2L, function(pair) {
  t <- chisq.test(gender_counts[pair,], correct = FALSE)
  stopifnot(all(t$expected >= 5))
  t$p.value
})
balance_pairs <- data.frame(pair = keys, age_p, gender_p = p.adjust(gender_p, method = "BH"))
write.csv(balance_pairs, file.path(out, "balance_pairs.csv"), row.names = FALSE)
extract_fit <- function(fit, panel, category, adjustment) {
  tab <- coef(summary(fit))
  ci <- confint(fit)
  data.frame(panel, category, adjustment, term = rownames(tab), estimate = tab[,1],
             se = tab[,2], t = tab[,3], p = tab[,4], lower = ci[,1], upper = ci[,2],
             adj_r2 = summary(fit)$adj.r.squared, n = nobs(fit), row.names = NULL)
}
all_fits <- list()
med_effects <- list()
B <- 5000L
RNGkind("Mersenne-Twister", "Inversion", "Rejection")
set.seed(104729)
n <- nrow(raw)
draws <- replicate(B, sample.int(n, n, replace = TRUE))
for (category in categories) {
  dat <- data.frame(PM25 = raw$PM25, age = raw$age, gender = raw$gender,
                    words = log1p(raw[[category]]), emotion = log1p(ratings[,category]))
  for (adjustment in c("unadjusted", "adjusted")) {
    predictors <- if (adjustment == "adjusted") c("PM25", "age", "gender") else "PM25"
    total <- lm(reformulate(predictors, response = "words"), data = dat)
    mediator <- lm(reformulate(predictors, response = "emotion"), data = dat)
    outcome <- lm(reformulate(c(predictors, "emotion"), response = "words"), data = dat)
    fits <- list(words = total, emotion = mediator, conditional = outcome)
    for (panel in names(fits)) {
      all_fits[[length(all_fits) + 1L]] <- extract_fit(fits[[panel]], panel, category, adjustment)
    }

    # For a one-unit concentration contrast in linear additive path models,
    # indirect = a*b, direct = c-prime and total = c-prime + a*b.
    point <- c(indirect = unname(coef(mediator)["PM25"] * coef(outcome)["emotion"]),
               direct = unname(coef(outcome)["PM25"]), total = unname(coef(total)["PM25"]))
    stopifnot(abs(point[1] + point[2] - point[3]) < 1e-12)
    mm <- model.matrix(mediator)
    my <- model.matrix(outcome)
    boot <- apply(draws, 2L, function(idx) {
      a <- lm.fit(mm[idx,,drop=FALSE], dat$emotion[idx])$coefficients["PM25"]
      cb <- lm.fit(my[idx,,drop=FALSE], dat$words[idx])$coefficients
      indirect <- unname(a * cb["emotion"])
      direct <- unname(cb["PM25"])
      c(indirect = indirect, direct = direct, total = direct + indirect)
    })
    limits <- t(apply(boot, 1L, quantile, probs = c(.025,.975), names = FALSE))
    vals <- data.frame(category, adjustment, effect = names(point),
                       estimate = unname(point), lower = limits[,1], upper = limits[,2], row.names = NULL)
    med_effects[[length(med_effects) + 1L]] <- vals
  }
}
reg <- do.call(rbind, all_fits)
med <- do.call(rbind, med_effects)
write.csv(reg, file.path(out, "regressions.csv"), row.names = FALSE)
write.csv(med, file.path(out, "bootstrap.csv"), row.names = FALSE)
source(file.path(module_dir, "render_mediation_png.R"), local = TRUE)
render_mediation_pngs(med, file.path(dirname(out), "original_layout_results", "Mediation"))

# These descriptive panels use the original five-item scores on the 1--5 scale.
for (category in categories) {
  violin_data <- data.frame(concentration = factor(raw$PM25), rating = ratings[,category])
  vplot <- ggplot2::ggplot(violin_data, ggplot2::aes(x = concentration, y = rating)) +
    ggplot2::geom_violin(fill = "grey88", linewidth = 0.35, trim = TRUE) +
    ggplot2::geom_boxplot(width = .16, fill = "white", linewidth = .35,
                         outlier.shape = 16, outlier.size = .5) +
    ggplot2::scale_y_continuous(breaks = 1:5) +
    ggplot2::coord_cartesian(ylim = c(1,5)) +
    ggplot2::labs(x = expression(paste("Simulated ", PM[2.5], " (", mu, "g/", m^3, ")")),
                  y = "Mean experience rating") +
    ggplot2::theme_classic(base_size = 10.5)
  ggplot2::ggsave(file.path(out, "plots", paste0(category, "_violin.pdf")), vplot,
                  width = 4.3, height = 2.35, units = "in", useDingbats = FALSE)
}

# A common horizontal scale allows direct comparison across all eight panels.
xlim <- range(pretty(range(c(med$lower, med$upper, 0)), n = 5))
for (category in categories) {
  for (adjustment in c("unadjusted","adjusted")) {
    v <- med[med$category == category & med$adjustment == adjustment, ]
    stopifnot(nrow(v) == 3L)
    suffix <- if (adjustment == "adjusted") "_control" else ""
    path <- file.path(out, "plots", paste0(category, suffix, ".pdf"))
    pdf(path, width = 4.3, height = 2.35, family = "Helvetica", useDingbats = FALSE)
    par(mar = c(3.2, 5.0, 0.5, 0.5), mgp = c(1.85, 0.35, 0), tcl = -0.2)
    plot(0, type = "n", xlim = xlim, ylim = c(0.65,3.35), axes = FALSE,
         xlab = "Effect per unit of simulated PM2.5", ylab = "", cex.lab = 1)
    at <- pretty(xlim, n = 4)
    axis(1, at = at, labels = formatC(at, format = "f", digits = 4), cex.axis = 0.85)
    axis(2, at = 3:1, labels = c("Indirect", "Direct", "Total"), las = 1,
         tick = FALSE, line = 0, cex.axis = 0.98)
    abline(v = 0, lty = 2, col = "grey50")
    segments(v$lower, 3:1, v$upper, 3:1, lwd = 2.2, col = "#24527A")
    points(v$estimate, 3:1, pch = 19, cex = 1.05, col = "#173A59")
    dev.off()
  }
}

# Figure S8 presents the same randomized groups as Tables S11 and S12.
concentration_label <- expression(paste("Simulated ", PM[2.5], " (", mu, "g/", m^3, ")"))
age_plot <- ggplot2::ggplot(raw, ggplot2::aes(x = factor(PM25), y = age)) +
  ggplot2::geom_boxplot(width = .58, fill = "grey88", linewidth = .4, outlier.size = .8) +
  ggplot2::labs(x = concentration_label, y = "Age (years)") + ggplot2::theme_classic(base_size = 10.5)
sex_data <- data.frame(concentration = levels(groups), males = as.numeric(gender_counts[, "0"] / table(groups)))
sex_data$concentration <- factor(sex_data$concentration, levels = levels(groups))
sex_plot <- ggplot2::ggplot(sex_data, ggplot2::aes(x = concentration, y = males)) +
  ggplot2::geom_col(width = .64, fill = "grey85", colour = "black", linewidth = .4) +
  ggplot2::scale_y_continuous(limits = c(0, 1), breaks = seq(0, 1, .25),
                              labels = function(x) paste0(100 * x, "%")) +
  ggplot2::labs(x = concentration_label, y = "Proportion of males") +
  ggplot2::theme_classic(base_size = 10.5)
for (name in c("AgeBox", "maleprop")) {
  plot_object <- if (name == "AgeBox") age_plot else sex_plot
  ggplot2::ggsave(file.path(out, "plots", paste0(name, ".pdf")), plot_object,
                  width = 5.8, height = 2.7, units = "in", useDingbats = FALSE)
}

source(file.path(module_dir, "render_tables.R"), local = TRUE)
