# Item order follows the questionnaire in Appendix S6.3.
items <- list(
  PWSO = c("pride", "peaceful", "attentive", "active", "proud"),
  PWOO = c("warmth", "intimacy", "gratitude", "considerate", "contented"),
  NWSO = c("depression", "helplessness", "sadness", "disappointed", "upset"),
  NWOO = c("anger", "annoyance", "resentment", "irritable", "hostile")
)
categories <- names(items)
word_columns <- c("TPW", "TNW", categories)
analysis_columns <- c("PM25", "aqi_level", "gender", "age", word_columns, unlist(items, use.names = FALSE))
