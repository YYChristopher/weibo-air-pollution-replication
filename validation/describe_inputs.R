# Corpus summaries start at the city-day panel. The two annotation denominators
# come from the authors' aggregate review record, not individual judgements.
args <- commandArgs(trailingOnly = FALSE)
root <- dirname(dirname(normalizePath(sub("^--file=", "", grep("^--file=", args, value = TRUE)))))
out <- file.path(root, "output", "validation")
dir.create(out, recursive = TRUE, showWarnings = FALSE)
panel <- as.data.frame(readxl::read_excel(file.path(root, "data", "panel.xlsx"),
                                         range = readxl::cell_cols("A:AH")))
stopifnot(!anyDuplicated(panel[c("city", "date")]), !anyNA(panel$AQI))
fields <- c("total_posts", "total_positive_words", "total_negative_words",
            "positive_words_self_oriented", "positive_words_other_oriented",
            "negative_words_self_oriented", "negative_words_other_oriented")
totals <- colSums(panel[fields])
totals <- c(totals, total_affective_words = sum(totals[c("total_positive_words", "total_negative_words")]),
            positive_difference = unname(totals[2] - totals[4] - totals[5]),
            negative_difference = unname(totals[3] - totals[6] - totals[7]),
            cities = length(unique(panel$city)), city_days = nrow(panel),
            unique_dates = length(unique(panel$date)), aqi_sd = sd(panel$AQI))
write.csv(data.frame(measure = names(totals), value = unname(totals)),
          file.path(out, "corpus.csv"), row.names = FALSE)
checks <- read.csv(file.path(root, "validation", "reported_validation_counts.csv"))
checks$agreement <- 1 - checks$ambiguous / checks$words_reviewed
margin <- qnorm(.975) * sqrt(checks$agreement * (1-checks$agreement) / checks$words_reviewed)
checks$lower95 <- checks$agreement - margin
checks$upper95 <- checks$agreement + margin
write.csv(checks, file.path(out, "reported_agreement.csv"), row.names = FALSE)
