# Sourced after fitting the experimental models in run_experiment.R.
row_tex <- function(cells) paste0(paste(cells, collapse = " & "), " ", r"(\\)")
table_start <- function(caption, label, columns) {
  c(r"(\begin{table}[!ht])", r"(\centering\footnotesize)", r"(\begin{threeparttable})",
    sprintf(r"(\caption{%s}\label{%s})", caption, label),
    r"(\setlength{\tabcolsep}{4pt}\renewcommand{\arraystretch}{1.16})",
    paste0(r"(\begin{tabular}{)", columns, r"(}\toprule)"))
}
save_table <- function(id, body, note = NULL) {
  ending <- r"(\bottomrule\end{tabular})"
  if (!is.null(note)) {
    ending <- c(ending, r"(\begin{tablenotes}[flushleft]\footnotesize)", paste0(r"(\item )", note),
                r"(\end{tablenotes})")
  }
  writeLines(c(body, ending, r"(\end{threeparttable})", r"(\end{table})"),
             file.path(out, paste0("table", id, ".tex")), useBytes = TRUE)
}
coef_cell <- function(estimate, se, p, digits) {
  stars <- if (p < .001) "***" else if (p < .01) "**" else if (p < .05) "*" else ""
  mark <- if (nzchar(stars)) paste0("^{", stars, "}") else ""
  paste0(r"(\shortstack{$)", formatC(estimate, format = "f", digits = digits),
         mark, r"($\\$()", formatC(se, format = "f", digits = digits), r"()$})")
}
reg_table <- function(id, label, caption, adjustment, conditional) {
  body <- c(table_start(caption, label, "@{}lcccc@{}"),
            row_tex(c("", r"(\shortstack{Self-oriented\\positive})",
                      r"(\shortstack{Other-oriented\\positive})", r"(\shortstack{Self-oriented\\negative})",
                      r"(\shortstack{Other-oriented\\negative})")), r"(\midrule)")
  panels <- if (conditional) "conditional" else c("words", "emotion")
  for (panel in panels) {
    if (panel == "emotion") body <- c(body, r"(\midrule)")
    if (!conditional) {
      panel_title <- if (panel == "words") "A. Words in the participant's post" else "B. Self-reported emotional experience"
      body <- c(body, row_tex(sprintf(r"(\multicolumn{5}{@{}l}{\textit{%s}})", panel_title)))
    }
    labels <- c(PM25 = r"(Simulated PM$_{2.5}$)", emotion = r"($\log(1+\mathrm{experience})$)",
                age = "Age (years)", gender = "Gender (female = 1)")
    terms <- c("PM25", if (conditional) "emotion", if (adjustment == "adjusted") c("age", "gender"))
    fits <- reg[reg$panel == panel & reg$adjustment == adjustment, ]
    for (term in terms) {
      estimates <- fits[fits$term == term, ]
      estimates <- estimates[match(categories, estimates$category), ]
      stopifnot(identical(estimates$category, categories))
      digits <- if (term == "PM25") 6L else 4L
      cells <- mapply(coef_cell, estimates$estimate, estimates$se, estimates$p, digits)
      body <- c(body, row_tex(c(labels[[term]], cells)))
    }
    body <- c(body, row_tex(c("Adjusted $R^2$", sprintf("%.4f", estimates$adj_r2))))
  }
  body <- c(body, r"(\midrule)", row_tex(c("Participants", estimates$n)))
  detail <- if (conditional) {
    r"(The outcome is $\log(1+\mathrm{word\ count})$. The experience predictor is the log of one plus the five-item mean.)"
  } else {
    r"(The outcomes are $\log(1+\mathrm{word\ count})$ in panel A and the log of one plus the five-item mean in panel B.)"
  }
  model_note <- if (conditional) "Each column reports a separate OLS regression." else "Each column reports a separate OLS regression within each panel."
  note <- paste(model_note, detail,
                r"(The concentration coefficient is per $1\,\mu\mathrm{g}/\mathrm{m}^3$ in the assigned image.)",
                r"(Parentheses give ordinary standard errors. Two-sided tests use $^{*}p<0.05$, $^{**}p<0.01$, $^{***}p<0.001$.)")
  save_table(id, body, note)
}

reg_table("5", "TAB:reg1", "Effects of simulated particulate pollution on emotional words and emotional experiences.", "unadjusted", FALSE)
reg_table("6", "TAB:reg3", "Effects of simulated particulate pollution and reported emotional experience on emotional words.", "unadjusted", TRUE)
reg_table("S13", "TAB:reg3-app", "Effects of simulated particulate pollution on emotional words and emotional experiences, adjusted for age and gender.", "adjusted", FALSE)
reg_table("S14", "TAB:reg3-app2", "Effects of simulated particulate pollution and reported emotional experience on emotional words, adjusted for age and gender.", "adjusted", TRUE)

desc_labels <- c("Total positive words", "Total negative words", "Self-oriented positive words",
                 "Other-oriented positive words", "Self-oriented negative words", "Other-oriented negative words",
                 "Self-oriented positive experience", "Other-oriented positive experience",
                 "Self-oriented negative experience", "Other-oriented negative experience")
body <- c(table_start("Experimental measures on their original scales.", "TAB:desc", "@{}lrrrrr@{}"),
          row_tex(c("Measure", "Participants", "Minimum", "Maximum", "Mean", "SD")), r"(\midrule)")
for (i in seq_along(desc_labels)) {
  v <- descriptives[i, ]
  body <- c(body, row_tex(c(desc_labels[i], as.integer(v["n"]), as.character(v[c("min", "max")]),
                           sprintf("%.3f", v[c("mean", "sd")]))))
}
save_table("S10", body, "Word totals and orientation-specific counts use separate workbook fields. The orientation-specific counts do not always sum to the workbook totals. The regressions use the orientation-specific counts. Each experience rating is the mean of five items.")

body <- c(table_start("Tests for age and gender balance across the five assigned groups.", "TAB:ageANOVA", "@{}lrrrrr@{}"),
          row_tex(c("Age (ANOVA)", "df", "Sum of squares", "Mean square", "$F$", "$p$")), r"(\midrule)",
          row_tex(c("Group", age_summary[1, "Df"], sprintf("%.0f", age_summary[1, "Sum Sq"]),
                    sprintf("%.1f", age_summary[1, "Mean Sq"]), sprintf("%.3f", age_summary[1, "F value"]),
                    sprintf("%.3f", age_summary[1, "Pr(>F)"]))),
          row_tex(c("Residual", age_summary[2, "Df"], sprintf("%.0f", age_summary[2, "Sum Sq"]),
                    sprintf("%.1f", age_summary[2, "Mean Sq"]), "", "")),
          r"(\midrule)", row_tex(c("Gender (Pearson test)", "df", "", "", r"($\chi^2$)", "$p$")),
          row_tex(c("Group", as.integer(gender_fit$parameter), "", "", sprintf("%.3f", gender_fit$statistic),
                    sprintf("%.3f", gender_fit$p.value))))
save_table("S11", body)

body <- c(table_start("Pairwise comparisons of age and gender balance across the five assigned groups.",
                      "TAB:ageTest", "@{}lcc@{}"),
          row_tex(c("Image concentrations", "Age (Tukey $p$)", "Gender (BH $p$)")), r"(\midrule)")
for (i in seq_len(nrow(balance_pairs))) {
  body <- c(body, row_tex(c(sub("-", " vs. ", balance_pairs$pair[i], fixed = TRUE),
                            sprintf("%.3f", balance_pairs$age_p[i]), sprintf("%.3f", balance_pairs$gender_p[i]))))
}
save_table("S12", body, "Age comparisons use Tukey-adjusted tests. The ten pairwise Pearson tests for gender use the Benjamini--Hochberg adjustment.")
