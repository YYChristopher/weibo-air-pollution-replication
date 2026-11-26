# Common design in both equations: separate OLS fits give the SUR estimates.
# The conventional SUR covariance uses the contemporaneous residual covariance.
X <- model.matrix(reformulate(c("AQI", terms_weather, "interaction(city, month, drop = TRUE)")), panel)
common_fit <- lm.fit(X, as.matrix(panel[c("TPW", "TNW", "NWSO", "NWOO")]))
stopifnot(common_fit$rank == ncol(X))
sigma <- crossprod(common_fit$residuals) / common_fit$df.residual
aqi_column <- match("AQI", colnames(X))
aqi_var_factor <- chol2inv(chol(crossprod(X)))[aqi_column, aqi_column]
two_equations <- function(reference, comparison) {
  difference <- common_fit$coefficients["AQI", comparison] - common_fit$coefficients["AQI", reference]
  difference_var <- sigma[reference, reference] + sigma[comparison, comparison] -
    2 * sigma[reference, comparison]
  se_sur <- sqrt(aqi_var_factor * difference_var)
  wald <- (difference / se_sur)^2

  # Outcome-specific AQI, weather slopes and city-by-month effects. The reference
  # slopes and the differences are estimated jointly, clustering across both equations by city.
  stacked <- rbind(transform(panel, y = panel[[reference]], g = 0L),
                   transform(panel, y = panel[[comparison]], g = 1L))
  regressors <- c("AQI", terms_weather)
  formula <- as.formula(paste("y ~", paste(c(regressors, paste0(regressors, ":g")), collapse = " + "),
                              "| g^city^month"))
  fit <- feols(formula, data = stacked, vcov = ~city, ssc = city_ssc, nthreads = 1L)
  term <- coeftable(fit)["AQI:g", ]
  ci <- as.numeric(as.matrix(confint(fit, parm = "AQI:g")))
  stopifnot(abs(term[1] - difference) < 1e-10)
  data.frame(reference, comparison, beta_reference = common_fit$coefficients["AQI", reference],
             beta_comparison = common_fit$coefficients["AQI", comparison], difference,
             residual_correlation = cov2cor(sigma)[reference, comparison], se_sur, wald,
             p_chisq = pchisq(wald, 1, lower.tail = FALSE), se_clustered = unname(term[2]),
             t_clustered = unname(term[3]), df_clustered = degrees_freedom(fit, "t"),
             p_clustered = unname(term[4]), lower95 = ci[1], upper95 = ci[2])
}
contrasts <- rbind(two_equations("TPW", "TNW"), two_equations("NWSO", "NWOO"))
write.csv(contrasts, file.path(out, "cross_equation.csv"), row.names = FALSE)
