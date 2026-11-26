# Format directly from the full-precision coefficient and model-statistics export.
outcome_labels <- c(PWPW = "\\shortstack{Posts with\\\\positive words}", TPW = "Daily positive words",
                    PWNW = "\\shortstack{Posts with\\\\negative words}", TNW = "Daily negative words",
                    PWSO = "\\shortstack{Self-oriented\\\\positive words}",
                    PWOO = "\\shortstack{Other-oriented\\\\positive words}",
                    NWSO = "\\shortstack{Self-oriented\\\\negative words}",
                    NWOO = "\\shortstack{Other-oriented\\\\negative words}")
band_terms <- paste0("band::", 2:6)
weather_labels <- c("TempMax", "TempMin", "DayRain", "NightRain", "CloudDay",
                    "CloudNight", "DayWindSpeed", "NightWindSpeed")
term_labels <- c(AQI = "AQI", total_comment = "Pollution discussions",
                 setNames(c("$(50,100]$", "$(100,150]$", "$(150,200]$", "$(200,300]$", "$>300$"), band_terms),
                 setNames(weather_labels, weather), setNames(paste0(weather_labels, "$^2$"), squares),
                 PM2_5 = "PM$_{2.5}$", PM10 = "PM$_{10}$", NO2 = "NO$_2$",
                 SO2 = "SO$_2$", O3 = "O$_3$", CO = "CO")
term_key <- function(spec, outcome, term) paste(spec, outcome, term, sep = "/")
rownames(estimates) <- term_key(estimates$spec, estimates$outcome, estimates$term)
r2_values <- with(estimates, setNames(adj_r2, paste(spec, outcome, sep="/")))
format_num <- function(x) {
  if (abs(x) > 0 && abs(x) < 0.00005) {
    parts <- strsplit(sprintf("%.1e", x), "e", fixed = TRUE)[[1]]
    return(paste0(parts[1], "\\times10^{", as.integer(parts[2]), "}"))
  }
  sprintf("%.4f", x)
}
tex_row <- function(label, entries, span = 1L) {
  if (span > 1L) entries <- sprintf("\\multicolumn{%d}{c}{%s}", span, entries)
  paste0(paste(c(label, entries), collapse = " & "), " \\\\")
}

estimate_rows <- function(model_specs, outcomes, term, span = 1L, heterogeneous = FALSE) {
  keys <- term_key(model_specs, outcomes, term)
  lines <- matrix("\\textemdash", nrow = length(outcomes), ncol = 2L)
  for (j in seq_along(keys)) {
    if (!keys[j] %in% rownames(estimates)) {
      if (heterogeneous) next
      stop("Unfitted cell: ", keys[j])
    }
    value <- estimates[keys[j], ]
    stars <- if (value$p < 0.001) "***" else if (value$p < 0.01) "**" else if (value$p < 0.05) "*" else ""
    mark <- if (nzchar(stars)) paste0("^{", stars, "}") else ""
    lines[j, 1] <- paste0("$", "{", format_num(value$estimate), "}", mark, "$")
    lines[j, 2] <- paste0("$(", format_num(value$se), ")$")
  }
  c(tex_row(term_labels[[term]], lines[, 1], span), tex_row("", lines[, 2], span))
}

r2_row <- function(model_specs, outcomes, span = 1L) {
  vals <- unname(r2_values[paste(model_specs, outcomes, sep="/")])
  stopifnot(!anyNA(vals))
  tex_row("Adjusted $R^2$", sprintf("%.4f", vals), span)
}

coefficient_panel <- function(model_spec, outcomes, terms, span = 1L, include_r2 = TRUE) {
  lines <- c(tex_row("Variable", outcome_labels[outcomes], span), "\\midrule")
  if ("band::2" %in% terms) {
    lines <- c(lines, tex_row("AQI $[0,50]$", rep("Reference", length(outcomes)), span))
  }
  for (term in terms) {
    # S7 has six different single-pollutant models in each outcome column.
    selected <- if (term %in% pollutants) term else model_spec
    lines <- c(lines, estimate_rows(selected, outcomes, term, span))
  }
  if (include_r2) lines <- c(lines, r2_row(model_spec, outcomes, span))
  lines
}

table_body <- function(caption, label, n_columns, rows, note, appendix = FALSE) {
  layout <- if (appendix) {
    c("\\renewcommand{\\baselinestretch}{1}\\fontsize{8.5}{10}\\selectfont",
      "\\renewcommand{\\arraystretch}{1.0}", "\\setlength{\\tabcolsep}{4pt}")
  } else c("\\footnotesize", "\\renewcommand{\\arraystretch}{1.0}")
  c(if (appendix) "\\begin{table}[H]" else "\\begin{table}[!ht]", "\\centering",
    if (!appendix) "\\begin{threeparttable}", layout, sprintf("\\caption{%s}\\label{%s}", caption, label),
    paste0("\\begin{tabular}{@{}l", paste(rep("c", n_columns), collapse = ""), "@{}}"), "\\toprule",
    rows, "\\bottomrule", "\\end{tabular}",
    if (appendix) c("\\par\\smallskip\\begin{minipage}{0.96\\linewidth}\\footnotesize", note, "\\end{minipage}")
    else c("\\begin{tablenotes}[flushleft]\\footnotesize", paste("\\item", note),
           "\\end{tablenotes}", "\\end{threeparttable}"),
    "\\end{table}")
}

common_inference <- paste("All models control for city-by-month fixed effects and eight weather variables",
  "and their squares. Parentheses give city-clustered standard errors (four cities).",
  "Two-sided tests use three degrees of freedom. $^{*}p<0.05$, $^{**}p<0.01$, $^{***}p<0.001$.")
word_note <- "The outcome is $\\log(1+\\mbox{words per 100 posts})$."
band_note <- "Each band coefficient is an adjusted difference from AQI $[0,50]$."
discussion_note <- paste("Pollution discussions is the city-day count of posts with pollution keywords.",
                         "These models also include day-of-week fixed effects.")
notes <- c(linear = paste(word_note, common_inference),
           bands = paste(word_note, band_note, common_inference),
           discussion = paste(word_note, discussion_note, common_inference))
alt_note <- paste("The outcome is $\\log(1+x)$, where $x$ is the number of posts containing at least",
                  "one positive or negative word per 100 posts.", band_note, common_inference)
write_table <- function(id, body) writeLines(body, file.path(out, paste0("table", id, ".tex")))
sample_row <- function(ncols) tex_row("City-days", rep(format(nrow(panel), big.mark = ","), ncols))
totals <- word_types[1:2]
oriented <- word_types[3:6]
schedule <- data.frame(spec = c("linear", "bands", "discussion"),
                       main = c(1, 2, 4), appendix_total = c(2, 4, 8), appendix_oriented = c(3, 5, 9),
                       main_label = c("TAB:anal1", "TAB:nonlinear", "TAB:robust3"),
                       total_label = c("TAB:anal1", "TAB:nonlinear1", "TAB:volume1"),
                       oriented_label = c("TAB:anal2", "nonlinear2", "TAB:volume2"),
                       title = c("Emotional word use and daily AQI",
                                 "Emotional word use across AQI bands",
                                 "Emotional word use and daily AQI after controlling for pollution discussions"))
for (j in seq_len(nrow(schedule))) {
  spec <- schedule$spec[j]
  main_terms <- switch(spec, linear = "AQI", bands = band_terms, discussion = c("AQI", "total_comment"))
  main_rows <- c(coefficient_panel(spec, totals, main_terms, span = 2), "\\midrule",
                 coefficient_panel(spec, oriented, main_terms), "\\midrule", sample_row(4))
  write_table(schedule$main[j], table_body(paste0(schedule$title[j], "."), schedule$main_label[j],
                                           4L, main_rows, notes[[spec]]))
  for (part in c("total", "oriented")) {
    group <- if (part == "total") totals else oriented
    id <- schedule[[paste0("appendix_", part)]][j]
    label <- schedule[[paste0(part, "_label")]][j]
    subtitle <- if (part == "total") "total positive and negative words" else "self- and other-oriented words"
    caption <- paste0(schedule$title[j], " (", subtitle, ").")
    rows <- c(coefficient_panel(spec, group, c(main_terms, terms_weather)), "\\midrule", sample_row(length(group)))
    write_table(paste0("S", id), table_body(caption, label, length(group), rows, notes[[spec]], TRUE))
  }
}

alt_rows <- c("\\multicolumn{3}{l}{\\textit{Continuous AQI}} \\\\",
              coefficient_panel("linear", alternative, "AQI"), "\\midrule",
              "\\multicolumn{3}{l}{\\textit{AQI bands}} \\\\",
              coefficient_panel("bands", alternative, band_terms), "\\midrule", sample_row(2))
write_table(3, table_body("Alternative outcomes based on posts containing emotional words.",
                          "TAB:robust1", 2, alt_rows, alt_note))
combined_specs <- rep(c("linear", "bands"), each = 2)
combined_outcomes <- rep(alternative, 2)
alt_full <- c("& \\multicolumn{2}{c}{Continuous AQI} & \\multicolumn{2}{c}{AQI bands} \\\\",
              "\\cmidrule(lr){2-3}\\cmidrule(lr){4-5}", tex_row("Variable", outcome_labels[combined_outcomes]),
              "\\midrule", estimate_rows(combined_specs, combined_outcomes, "AQI", heterogeneous = TRUE),
              tex_row("AQI $[0,50]$", c("\\textemdash","\\textemdash","Reference","Reference")))
for (term in c(band_terms, terms_weather)) {
  alt_full <- c(alt_full, estimate_rows(combined_specs, combined_outcomes, term, heterogeneous = TRUE))
}
alt_full <- c(alt_full, r2_row(combined_specs, combined_outcomes), "\\midrule", sample_row(4))
write_table("S6", table_body("Alternative post-based outcomes in continuous and categorical AQI models.",
                             "TAB:robust1", 4, alt_full, alt_note, TRUE))
pollutant_rows <- c(coefficient_panel("", c("PWPW","TPW","PWNW","TNW"), pollutants, include_r2 = FALSE),
                    "\\midrule", coefficient_panel("", oriented, pollutants, include_r2 = FALSE),
                    "\\midrule", sample_row(4))
pollutant_note <- paste("Each cell reports the slope from a separate single-pollutant regression.",
                        "Outcomes are $\\log(1+x)$, where $x$ counts words or posts containing",
                        "the indicated words per 100 posts. Each pollutant enters in its original panel units.",
                        common_inference)
write_table("S7", table_body("Emotional expressions and six alternative pollution measures.",
                             "TAB:robust2", 4, pollutant_rows, pollutant_note, TRUE))
