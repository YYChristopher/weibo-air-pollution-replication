# Rscript --vanilla extract_workbook.R [directory containing the three study workbooks]
module_dir <- dirname(normalizePath(sub("^--file=", "", grep("^--file=", commandArgs(), value = TRUE))))
source(file.path(module_dir, "data_definition.R"), local = TRUE)
args <- commandArgs(trailingOnly = TRUE)
if (length(args) > 1L) stop("Supply the directory containing the three study workbooks.")
source_dir <- if (length(args)) args[1] else file.path(module_dir, "..", "..", "Mediation")
# Accept the former single-file entry point, and validate its two sibling workbooks as well.
if (basename(source_dir) == "exp-data.xlsx" && file.exists(source_dir)) source_dir <- dirname(source_dir)
files <- c(analysis = "exp-data.xlsx", source = "AQI-experiment.xlsx", derived = "process-data.xlsx")
paths <- setNames(file.path(source_dir, files), names(files))
if (any(!file.exists(paths))) stop("Missing source files: ", paste(files[!file.exists(paths)], collapse = ", "))

# Names of the six word-count fields in AQI-experiment.xlsx, in the order specified in data_definition.R.
source_words <- c("\u6b63\u9762\u60c5\u611f\u8bcd\u6570\u91cf", "\u8d1f\u9762\u60c5\u611f\u8bcd\u6570\u91cf",
                  "\u81ea\u6211\u6b63\u9762\u60c5\u611f\u8bcd\u6570\u91cf", "\u4ed6\u4eba\u6b63\u9762\u60c5\u611f\u8bcd\u6570\u91cf",
                  "\u81ea\u6211\u8d1f\u9762\u60c5\u611f\u8bcd\u6570\u91cf", "\u4ed6\u4eba\u8d1f\u9762\u60c5\u611f\u8bcd\u6570\u91cf")
stored_scores <- c(PWSO = "self_positive", PWOO = "other_positive", NWSO = "self_negative", NWOO = "other_negative")
record_keys <- c(response_key = "\u4f5c\u7b54ID", participant_key = "\u7528\u6237ID")
raw_fields <- c(analysis_columns, unname(stored_scores))
analysis_map <- c(setNames(raw_fields, raw_fields), record_keys)
source_map <- analysis_map
source_map[word_columns] <- source_words
context_columns <- c("PM25", "aqi_level", "gender", "age", word_columns)
derived_columns <- c(context_columns, paste0(categories, ".emo"))

read_fields <- function(path, mapping) {
  headers <- names(readxl::read_excel(path, n_max = 0, .name_repair = "minimal"))
  missing <- setdiff(mapping, headers)
  if (length(missing) || anyDuplicated(headers)) stop("Headers do not match the study schema: ", basename(path))
  types <- rep("skip", length(headers))
  types[match(mapping, headers)] <- ifelse(names(mapping) %in% names(record_keys), "text", "numeric")
  selected <- as.data.frame(readxl::read_excel(path, col_types = types, .name_repair = "minimal"))
  selected <- selected[unname(mapping)]
  names(selected) <- names(mapping)
  if (anyNA(selected)) stop("Missing values in the selected columns of ", basename(path))
  selected
}
analysis <- read_fields(paths["analysis"], analysis_map)
other <- read_fields(paths["source"], source_map)
derived <- read_fields(paths["derived"], setNames(derived_columns, derived_columns))
n <- nrow(analysis)
stopifnot(n == 815L, nrow(other) == n, nrow(derived) == n)
for (key in names(record_keys)) {
  stopifnot(all(nzchar(analysis[[key]])), all(nzchar(other[[key]])),
            !anyDuplicated(analysis[[key]]), !anyDuplicated(other[[key]]),
            setequal(analysis[[key]], other[[key]]))
}
# The two platform identifiers are used only in memory to check pairing and uniqueness.
other <- other[match(analysis$response_key, other$response_key), ]
stopifnot(identical(analysis$participant_key, other$participant_key))
values <- analysis[analysis_columns]
stopifnot(all(vapply(values, is.numeric, logical(1))), all(is.finite(as.matrix(values))),
          all(values$age > 0 & values$age < 120), all(values$gender %in% 0:1),
          all(values$aqi_level %in% 2:6),
          all(values$PM25 == c(60, 120, 160, 220, 320)[values$aqi_level - 1L]),
          all(as.matrix(values[unlist(items, use.names = FALSE)]) %in% 1:5),
          all(as.matrix(values[word_columns]) >= 0),
          all(as.matrix(values[word_columns]) == trunc(as.matrix(values[word_columns]))))

non_age <- setdiff(analysis_columns, "age")
source_diff <- sum(as.matrix(analysis[non_age]) != as.matrix(other[non_age]))
age_diff <- which(analysis$age != other$age)
if (source_diff || length(age_diff) != 1L || other$age[age_diff] != 355 || analysis$age[age_diff] != 35) {
  stop("Analysis fields differ from the documented workbook pair. Review the source versions.")
}
scores <- sapply(items, function(fields) rowMeans(analysis[fields]))
score_diff_a <- sum(abs(scores - as.matrix(analysis[unname(stored_scores)])) > 1e-12)
score_diff_b <- sum(abs(scores - as.matrix(other[unname(stored_scores)])) > 1e-12)
# process-data.xlsx has no identifiers. Its ten base fields and all four computed scales
# are compared with the complete 815 rows in their archived order, without appending rows.
derived_base_diff <- sum(as.matrix(derived[context_columns]) != as.matrix(values[context_columns]))
derived_score_diff <- sum(abs(scores - as.matrix(derived[paste0(categories, ".emo")])) > 1e-12)
stopifnot(score_diff_a == 0L, score_diff_b == 0L, derived_base_diff == 0L, derived_score_diff == 0L)
tot_pos_diff <- values$TPW != values$PWSO + values$PWOO
tot_neg_diff <- values$TNW != values$NWSO + values$NWOO

report <- function(file, metric, value) data.frame(workbook = unname(file), check = metric, value = as.character(unname(value)))
audit <- rbind(report(files, "file_md5", tools::md5sum(paths)),
               report(files, "rows", c(n, nrow(other), nrow(derived))),
               report(files[c("analysis", "source")], "unique_participants", c(length(unique(analysis$participant_key)),
                       length(unique(other$participant_key)))),
               report(files["analysis"], "complete_analysis_rows", sum(complete.cases(values))),
               report(files["analysis"], "five_item_mean_mismatches", score_diff_a),
               report(files["source"], "matched_participant_and_response_keys", n),
               report(files["source"], "non_age_analysis_cell_mismatches", source_diff),
               report(files["source"], "age_differences_355_in_source_35_in_analysis", length(age_diff)),
               report(files["source"], "five_item_mean_mismatches", score_diff_b),
               report(files["derived"], "archived_order_base_cell_mismatches", derived_base_diff),
               report(files["derived"], "archived_order_scale_cell_mismatches", derived_score_diff),
               report(files["analysis"], "positive_total_differs_from_category_sum", sum(tot_pos_diff)),
               report(files["analysis"], "negative_total_differs_from_category_sum", sum(tot_neg_diff)),
               report(files["analysis"], "either_total_differs_from_category_sum", sum(tot_pos_diff | tot_neg_diff)))
out <- file.path(dirname(module_dir), "output")
dir.create(out, showWarnings = FALSE)
dir.create(file.path(module_dir, "data"), showWarnings = FALSE)
write.csv(values, file.path(module_dir, "data", "participants.csv"), row.names = FALSE)
write.csv(audit, file.path(out, "experiment_source_check.csv"), row.names = FALSE)
message("Validated three workbooks; wrote ", n, " unique analysis rows and an aggregate source check.")
