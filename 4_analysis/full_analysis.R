# Project : Reading Comprehension by Cultural Familiarity, QAR Type and
#           Background Knowledge
# Script  : Full statistical analysis (binomial GLMM)
# Author  : Abdulrahman Sirelkhatim
# Date    : November 2026
# Input   : 1_data/cleaned/cleaned_data.xlsx
# Output  : Console output only (no files are written)
#
# Run from the repository root:
#   Rscript 4_analysis/full_analysis.R
# Run selected sections only (comma-separated), for example:
#   SECTIONS=pooled,h6 Rscript 4_analysis/full_analysis.R
# Sections: descriptives, pooled, sensitivity, pairs, h6, h6_robustness, h6_pairs
# A full run fits about 60 mixed models and takes roughly 10 minutes; the sections
# can also be run one at a time.

suppressMessages({
  library(readxl)
  library(lme4)
  library(geepack)
})

sections <- strsplit(
  Sys.getenv("SECTIONS", "descriptives,pooled,sensitivity,pairs,h6,h6_robustness,h6_pairs"),
  ","
)[[1]]
run_profile_ci <- FALSE # TRUE adds profile-likelihood CIs for the random-intercept SD (slow)
options(width = 160)

# ---- data -------------------------------------------------------------------
d <- as.data.frame(read_excel("1_data/cleaned/cleaned_data.xlsx"))
d$culture <- relevel(factor(d$culture), "CFT")
d$qar <- relevel(factor(d$qar), "Explicit")
d$pair <- factor(d$pair)
d$participant_id <- factor(d$participant_id)
bk_mean <- mean(d$bk)
d$bkc <- d$bk - bk_mean
stopifnot(nrow(d) == 2352, nlevels(d$participant_id) == 196)

# ---- helpers ----------------------------------------------------------------
ctrl <- glmerControl(optimizer = "bobyqa", optCtrl = list(maxfun = 2e5))
fit <- function(formula, data = d, nagq = 20) {
  glmer(formula, data = data, family = binomial, nAGQ = nagq, control = ctrl)
}

warnings_seen <- character(0)
quiet <- function(expr) {
  withCallingHandlers(expr, warning = function(w) {
    warnings_seen <<- c(warnings_seen, conditionMessage(w))
    invokeRestart("muffleWarning")
  })
}

heading <- function(text) cat("\n", text, "\n", strrep("-", nchar(text)), "\n", sep = "")
print_table <- function(x, digits = 4) print(x, digits = digits, row.names = FALSE)

lrt <- function(smaller, larger) {
  chisq <- max(0, 2 * (as.numeric(logLik(larger)) - as.numeric(logLik(smaller))))
  k <- attr(logLik(larger), "df") - attr(logLik(smaller), "df")
  data.frame(chisq = chisq, df = k, p = pchisq(chisq, k, lower.tail = FALSE))
}

wald_test <- function(m, terms) {
  b <- fixef(m)[terms]
  v <- as.matrix(vcov(m))[terms, terms]
  chisq <- drop(t(b) %*% solve(v) %*% b)
  data.frame(chisq = chisq, df = length(terms), p = pchisq(chisq, length(terms), lower.tail = FALSE))
}

coef_table <- function(m) {
  s <- coef(summary(m))
  data.frame(
    term = rownames(s), b = s[, 1], se = s[, 2], z = s[, 3], p = s[, 4],
    OR = exp(s[, 1]), or_lo = exp(s[, 1] - 1.96 * s[, 2]), or_hi = exp(s[, 1] + 1.96 * s[, 2]),
    row.names = NULL
  )
}

model_summary <- function(m, label) {
  vu <- as.numeric(VarCorr(m)$participant_id[1])
  vf <- var(drop(model.matrix(m) %*% fixef(m)))
  data.frame(
    model = label, k = attr(logLik(m), "df"), loglik = as.numeric(logLik(m)), aic = AIC(m),
    bic = BIC(m), var_u = vu, icc = vu / (vu + pi^2 / 3),
    r2_marginal = vf / (vf + vu + pi^2 / 3), r2_conditional = (vf + vu) / (vf + vu + pi^2 / 3),
    pearson_dispersion = sum(residuals(m, "pearson")^2) / df.residual(m)
  )
}

estimate_contrast <- function(m, weights) {
  v <- setNames(numeric(length(fixef(m))), names(fixef(m)))
  stopifnot(all(names(weights) %in% names(v)))
  v[names(weights)] <- weights
  est <- sum(v * fixef(m))
  se <- sqrt(drop(t(v) %*% as.matrix(vcov(m)) %*% v))
  data.frame(
    b = est, se = se, OR = exp(est), or_lo = exp(est - 1.96 * se), or_hi = exp(est + 1.96 * se),
    p = 2 * pnorm(-abs(est / se))
  )
}

combine <- function(x, y) {
  out <- c(x, -y)
  nm <- unique(names(out))
  setNames(vapply(nm, function(n) sum(out[names(out) == n]), numeric(1)), nm)
}

qar_weights <- function(level, culture) {
  w <- setNames(numeric(0), character(0))
  if (level != "Explicit") {
    w[paste0("qar", level)] <- 1
    if (culture == "CUFT") w[paste0("cultureCUFT:qar", level)] <- 1
  }
  w
}

culture_weights <- function(level, bk = NULL) {
  w <- c(cultureCUFT = 1)
  if (level != "Explicit") w[paste0("cultureCUFT:qar", level)] <- 1
  if (!is.null(bk)) w["cultureCUFT:bkc"] <- bk - bk_mean
  w
}

qar_levels <- c("Explicit", "Implicit", "Schematic")
qar_pairs <- list(c("Implicit", "Explicit"), c("Schematic", "Explicit"), c("Schematic", "Implicit"))

qar_contrasts <- function(m) {
  rows <- list()
  for (cul in c("CFT", "CUFT")) {
    for (pr in qar_pairs) {
      w <- combine(qar_weights(pr[1], cul), qar_weights(pr[2], cul))
      rows[[length(rows) + 1]] <- data.frame(
        culture = cul, contrast = paste(pr, collapse = " vs "), estimate_contrast(m, w)
      )
    }
  }
  out <- do.call(rbind, rows)
  out$p_holm <- p.adjust(out$p, "holm")
  out
}

culture_contrasts <- function(m, bk = NULL) {
  out <- do.call(rbind, lapply(qar_levels, function(q) {
    data.frame(qar = q, estimate_contrast(m, culture_weights(q, bk)))
  }))
  if (is.null(bk)) out$p_holm <- p.adjust(out$p, "holm")
  out
}

bk_qar_terms <- function(m) grep("^qar.*:bkc$", names(fixef(m)), value = TRUE)

bk_slope_weights <- function(culture, level) {
  w <- c(bkc = 1)
  if (culture == "CUFT") w["cultureCUFT:bkc"] <- 1
  if (level != "Explicit") w[paste0("qar", level, ":bkc")] <- 1
  w
}

bk_slopes <- function(m) {
  do.call(rbind, lapply(c("CFT", "CUFT"), function(cul) {
    do.call(rbind, lapply(qar_levels, function(q) {
      data.frame(culture = cul, qar = q, estimate_contrast(m, bk_slope_weights(cul, q)))
    }))
  }))
}

f_m2 <- cbind(correct, incorrect) ~ culture * qar + bkc + culture:bkc + pair + (1 | participant_id)
f_m3 <- cbind(correct, incorrect) ~ culture * qar + bkc + culture:bkc + qar:bkc + pair +
  (1 | participant_id)
m2 <- quiet(fit(f_m2))

# ---- descriptives -----------------------------------------------------------
if ("descriptives" %in% sections) {
  heading("Comprehension scores (0-5) by culture and QAR type")
  cells <- aggregate(correct ~ culture + qar, data = d, FUN = function(x) {
    c(mean = mean(x), sd = sd(x), n = length(x))
  })
  print_table(do.call(data.frame, cells), 3)

  text_level <- aggregate(correct ~ participant_id + pair + text + culture + bk, data = d, FUN = sum)
  heading("Background knowledge (0-15) by text")
  bk_text <- aggregate(bk ~ text, data = text_level, FUN = function(x) {
    c(mean = mean(x), sd = sd(x), median = median(x), min = min(x), max = max(x))
  })
  print_table(do.call(data.frame, bk_text), 4)

  paired <- function(a, b) {
    tt <- t.test(a, b, paired = TRUE)
    data.frame(
      mean_cft = mean(a), sd_cft = sd(a), mean_cuft = mean(b), sd_cuft = sd(b),
      t = unname(tt$statistic), df = unname(tt$parameter), p = tt$p.value,
      dz = mean(a - b) / sd(a - b)
    )
  }
  totals <- aggregate(correct ~ participant_id + culture, data = d, FUN = sum)
  totals <- totals[order(totals$culture, totals$participant_id), ]
  heading("Paired t-test: total comprehension score (max 30), CFT vs CUFT")
  print_table(paired(totals$correct[totals$culture == "CFT"], totals$correct[totals$culture == "CUFT"]))
  bk_person <- aggregate(bk ~ participant_id + culture, data = text_level, FUN = mean)
  bk_person <- bk_person[order(bk_person$culture, bk_person$participant_id), ]
  heading("Paired t-test: mean background knowledge, CFT vs CUFT")
  print_table(paired(bk_person$bk[bk_person$culture == "CFT"], bk_person$bk[bk_person$culture == "CUFT"]))

  heading("Background knowledge and text comprehension score (participant-text level)")
  pooled_r <- cor.test(text_level$bk, text_level$correct)
  cat("Pearson r (pooled):", round(pooled_r$estimate, 3), " p =", signif(pooled_r$p.value, 3), "\n")
  for (cul in c("CFT", "CUFT")) {
    s <- text_level[text_level$culture == cul, ]
    rho <- cor.test(s$bk, s$correct, method = "spearman", exact = FALSE)
    cat("Spearman rho,", cul, ":", round(rho$estimate, 3), " p =", signif(rho$p.value, 3), "\n")
  }
  cat("Correlation of BK with culture (CUFT = 1), row level:", round(cor(d$bk, d$culture == "CUFT"), 3), "\n")
}

# ---- pooled models (M0, M1, M2) ---------------------------------------------
if ("pooled" %in% sections) {
  m0 <- quiet(fit(cbind(correct, incorrect) ~ culture * qar + pair + (1 | participant_id)))
  m1 <- quiet(fit(cbind(correct, incorrect) ~ culture * qar + bkc + pair + (1 | participant_id)))
  models <- list(M0 = m0, M1 = m1, M2 = m2)
  for (k in names(models)) {
    heading(paste("Fixed effects:", k))
    print_table(coef_table(models[[k]]))
  }
  heading("Model comparison")
  print_table(do.call(rbind, lapply(names(models), function(k) model_summary(models[[k]], k))), 6)
  print_table(rbind(
    data.frame(comparison = "M0 vs M1", lrt(m0, m1)),
    data.frame(comparison = "M1 vs M2", lrt(m1, m2))
  ))

  heading("Likelihood-ratio tests of terms dropped from M2")
  reduced <- list(
    "Culture x QAR" = cbind(correct, incorrect) ~ culture + qar + bkc + culture:bkc + pair +
      (1 | participant_id),
    "Culture x BK" = cbind(correct, incorrect) ~ culture * qar + bkc + pair + (1 | participant_id),
    "Pair" = cbind(correct, incorrect) ~ culture * qar + bkc + culture:bkc + (1 | participant_id),
    "All QAR terms" = cbind(correct, incorrect) ~ culture + bkc + culture:bkc + pair +
      (1 | participant_id),
    "All culture terms" = cbind(correct, incorrect) ~ qar + bkc + pair + (1 | participant_id)
  )
  print_table(do.call(rbind, lapply(names(reduced), function(k) {
    data.frame(term = k, lrt(quiet(fit(reduced[[k]])), m2))
  })))
  heading("Wald test of Culture x QAR in M2")
  print_table(wald_test(m2, c("cultureCUFT:qarImplicit", "cultureCUFT:qarSchematic")))

  heading("Pairwise QAR contrasts within culture, M0 (Holm-adjusted)")
  print_table(qar_contrasts(m0))
  heading("Pairwise QAR contrasts within culture, M2 (Holm-adjusted)")
  print_table(qar_contrasts(m2))
  heading("CUFT vs CFT odds ratios by QAR type, unadjusted (M0)")
  print_table(culture_contrasts(m0))
  for (bk in c(7, 10, 13)) {
    heading(paste("CUFT vs CFT odds ratios by QAR type at BK =", bk, "(M2)"))
    print_table(culture_contrasts(m2, bk))
  }
  b <- fixef(m2)
  zero <- sapply(qar_levels, function(q) {
    bk_mean - sum(culture_weights(q) * b[names(culture_weights(q))]) / b["cultureCUFT:bkc"]
  })
  heading("BK at which the CUFT-CFT log-odds difference is zero (M2)")
  print_table(data.frame(qar = qar_levels, bk_zero = unname(zero)), 2)
  heading("BK slopes in M2 (odds ratio per BK point)")
  print_table(rbind(
    data.frame(culture = "CFT", estimate_contrast(m2, c(bkc = 1))),
    data.frame(culture = "CUFT", estimate_contrast(m2, c(bkc = 1, "cultureCUFT:bkc" = 1)))
  ))

  heading("Variance inflation factors, M2 fixed-effects design matrix")
  design <- scale(model.matrix(m2)[, -1], scale = FALSE)
  print(round(diag(solve(cor(design))), 2))

  heading("Participant random intercept, M2")
  cat("SD =", round(sqrt(as.numeric(VarCorr(m2)$participant_id[1])), 3), "\n")
  if (run_profile_ci) print(confint(m2, parm = "theta_", method = "profile"))
  m2_laplace <- quiet(fit(f_m2, nagq = 1))
  eb <- ranef(m2_laplace)$participant_id[[1]]
  cat("Empirical Bayes intercepts: SD =", round(sd(eb), 3), " skewness =",
      round(mean((eb - mean(eb))^3) / sd(eb)^3, 3), " Shapiro-Wilk p =",
      round(shapiro.test(eb)$p.value, 3), "\n")

  heading("Observed vs model-predicted mean scores (M2, marginal over participants)")
  sd_u <- sqrt(as.numeric(VarCorr(m2)$participant_id[1]))
  u <- qnorm((seq_len(2000) - 0.5) / 2000) * sd_u
  eta <- predict(m2, re.form = NA, type = "link")
  d$predicted <- 5 * vapply(eta, function(e) mean(plogis(e + u)), numeric(1))
  calibration <- aggregate(cbind(correct, predicted) ~ text + culture + qar, data = d, FUN = mean)
  calibration$difference <- calibration$correct - calibration$predicted
  print_table(calibration[order(-abs(calibration$difference)), ][1:3, ], 3)
  cat("Largest absolute deviation:", round(max(abs(calibration$difference)), 3), "\n")
}

# ---- sensitivity analyses on M2 ----------------------------------------------
if ("sensitivity" %in% sections) {
  d$bkw <- d$bk - ave(d$bk, d$culture)
  m_within <- quiet(fit(
    cbind(correct, incorrect) ~ culture * qar + bkw + culture:bkw + pair + (1 | participant_id)
  ))
  heading("BK centred within culture condition")
  cat("Log-likelihood:", round(as.numeric(logLik(m_within)), 2), " (M2:", round(as.numeric(logLik(m2)), 2), ")\n")
  print_table(coef_table(m_within))

  overlap <- subset(d, bk >= 7 & bk <= 13)
  overlap$bkc <- overlap$bk - mean(overlap$bk)
  m_overlap <- quiet(fit(f_m2, overlap))
  heading("Observations in the BK range shared by both conditions (7-13)")
  cat("Rows:", nrow(overlap), " BK centred at", round(mean(overlap$bk), 2), "\n")
  print_table(coef_table(m_overlap))

  d$participant_text <- interaction(d$participant_id, d$text, drop = TRUE)
  m2_laplace <- quiet(fit(f_m2, nagq = 1))
  m2_pt <- quiet(fit(update(f_m2, . ~ . + (1 | participant_text)), nagq = 1))
  heading("Added participant x text random intercept (Laplace approximation)")
  print(VarCorr(m2_pt), comp = "Variance")
  print_table(lrt(m2_laplace, m2_pt))
  print_table(coef_table(m2_pt))

  d$prop <- d$correct / 5
  gee <- geeglm(prop ~ culture * qar + bkc + culture:bkc + pair, id = participant_id, data = d,
                weights = rep(5, nrow(d)), family = binomial, corstr = "exchangeable")
  gee_coef <- summary(gee)$coefficients
  heading("Population-averaged check: GEE with exchangeable working correlation")
  print_table(data.frame(term = rownames(gee_coef), b = gee_coef[, 1], se = gee_coef[, 2], p = gee_coef[, 4]))
}

# ---- separate analyses by text pair -------------------------------------------
if ("pairs" %in% sections) {
  pair_label <- c(P1 = "Pair 1 (CFT1, CUFT1)", P2 = "Pair 2 (CFT2, CUFT2)")
  for (pr in c("P1", "P2")) {
    s <- droplevels(subset(d, pair == pr))
    p0 <- quiet(fit(cbind(correct, incorrect) ~ culture * qar + (1 | participant_id), s))
    p1 <- quiet(fit(cbind(correct, incorrect) ~ culture * qar + bkc + (1 | participant_id), s))
    p2 <- quiet(fit(cbind(correct, incorrect) ~ culture * qar + bkc + culture:bkc + (1 | participant_id), s))
    p2_no_cq <- quiet(fit(cbind(correct, incorrect) ~ culture + qar + bkc + culture:bkc + (1 | participant_id), s))
    p2_no_cbk <- quiet(fit(cbind(correct, incorrect) ~ culture * qar + bkc + (1 | participant_id), s))
    p0_no_cq <- quiet(fit(cbind(correct, incorrect) ~ culture + qar + (1 | participant_id), s))
    heading(paste("Model comparison,", pair_label[pr]))
    print_table(do.call(rbind, list(model_summary(p0, "M0"), model_summary(p1, "M1"), model_summary(p2, "M2"))), 6)
    print_table(rbind(
      data.frame(comparison = "M0 vs M1", lrt(p0, p1)),
      data.frame(comparison = "M1 vs M2", lrt(p1, p2)),
      data.frame(comparison = "Culture x QAR in M2", lrt(p2_no_cq, p2)),
      data.frame(comparison = "Culture x QAR in M0", lrt(p0_no_cq, p0))
    ))
    heading(paste("Fixed effects of M2,", pair_label[pr]))
    print_table(coef_table(p2))
    heading(paste("QAR contrasts (M0, Holm-adjusted),", pair_label[pr]))
    print_table(qar_contrasts(p0))
    heading(paste("CUFT vs CFT odds ratios by QAR type,", pair_label[pr]))
    cat("Unadjusted (M0)\n")
    print_table(culture_contrasts(p0))
    for (bk in c(7, 10, 13)) {
      cat("At BK =", bk, "(M2)\n")
      print_table(culture_contrasts(p2, bk))
    }
    heading(paste("BK slopes in M2 (odds ratio per point),", pair_label[pr]))
    print_table(rbind(
      data.frame(culture = "CFT", estimate_contrast(p2, c(bkc = 1))),
      data.frame(culture = "CUFT", estimate_contrast(p2, c(bkc = 1, "cultureCUFT:bkc" = 1)))
    ))
  }

  full <- quiet(fit(cbind(correct, incorrect) ~ pair * culture * qar + pair * culture * bkc +
                      (1 | participant_id)))
  base <- m2
  no_three_way_qar <- quiet(fit(cbind(correct, incorrect) ~ pair * culture * bkc + culture * qar +
                                  pair:qar + (1 | participant_id)))
  no_three_way_bk <- quiet(fit(cbind(correct, incorrect) ~ pair * culture * qar + pair * bkc +
                                 culture:bkc + (1 | participant_id)))
  heading("Heterogeneity between pairs (likelihood-ratio tests)")
  print_table(rbind(
    data.frame(test = "All Pair interactions", lrt(base, full)),
    data.frame(test = "Pair x Culture x QAR", lrt(no_three_way_qar, full)),
    data.frame(test = "Pair x Culture x BK", lrt(no_three_way_bk, full))
  ))
  heading("Combined model with Pair interactions: fixed effects")
  print_table(coef_table(full))
}

# ---- H6: background knowledge x QAR type --------------------------------------
if ("h6" %in% sections) {
  m3 <- quiet(fit(f_m3))
  terms_h6 <- bk_qar_terms(m3)
  heading("H6: BK x QAR terms tested jointly")
  cat("Terms:", terms_h6, "\n")
  print_table(rbind(
    data.frame(test = "Likelihood-ratio, M3 vs M2", lrt(m2, m3)),
    data.frame(test = "Wald", wald_test(m3, terms_h6))
  ))
  heading("Model comparison, M2 and M3")
  print_table(rbind(model_summary(m2, "M2"), model_summary(m3, "M3")), 6)
  heading("Fixed effects of M3")
  print_table(coef_table(m3))
  cat("\nRandom-intercept SD =", round(sqrt(as.numeric(VarCorr(m3)$participant_id[1])), 3), "\n")
  if (run_profile_ci) print(confint(m3, parm = "theta_", method = "profile"))

  m3_no_cq <- quiet(fit(cbind(correct, incorrect) ~ culture + qar + bkc + culture:bkc + qar:bkc + pair +
                          (1 | participant_id)))
  heading("Retained terms in M3 (likelihood-ratio tests)")
  print_table(data.frame(term = "Culture x QAR", lrt(m3_no_cq, m3)))

  heading("BK slopes in M3 (odds ratio per BK point)")
  print_table(bk_slopes(m3))
  slope_differences <- do.call(rbind, lapply(qar_pairs, function(pr) {
    w <- setNames(c(1, -1), paste0("qar", pr, ":bkc"))
    w <- w[names(w) != "qarExplicit:bkc"]
    if (pr[2] == "Explicit") w <- setNames(1, paste0("qar", pr[1], ":bkc"))
    data.frame(contrast = paste(pr, collapse = " vs "), estimate_contrast(m3, w))
  }))
  slope_differences$p_holm <- p.adjust(slope_differences$p, "holm")
  heading("Differences in the BK slope between QAR types (ratio of odds ratios)")
  print_table(slope_differences)

  heading("Collinearity and diagnostics, M3")
  design <- scale(model.matrix(m3)[, -1], scale = FALSE)
  print(round(diag(solve(cor(design))), 2))
  m3_laplace <- quiet(fit(f_m3, nagq = 1))
  eb <- ranef(m3_laplace)$participant_id[[1]]
  cat("Empirical Bayes intercepts: SD =", round(sd(eb), 3), " Shapiro-Wilk p =",
      round(shapiro.test(eb)$p.value, 3), "\n")
  cell_variance <- aggregate(correct ~ text + qar, data = d, FUN = var)
  cell_mean <- aggregate(correct ~ text + qar, data = d, FUN = mean)
  ratio <- cell_variance$correct / (5 * (cell_mean$correct / 5) * (1 - cell_mean$correct / 5))
  cat("Observed / binomial variance by text x QAR cell: min =", round(min(ratio), 2),
      " max =", round(max(ratio), 2), "\n")
}

# ---- H6: robustness checks and replication by pair --------------------------------
if ("h6_robustness" %in% sections) {
  m3 <- quiet(fit(f_m3))
  overlap <- subset(d, bk >= 7 & bk <= 13)
  overlap$bkc <- overlap$bk - mean(overlap$bk)
  o2 <- quiet(fit(f_m2, overlap))
  o3 <- quiet(fit(f_m3, overlap))
  q2 <- quiet(fit(update(f_m2, . ~ . + I((bkc / 5)^2))))
  q3 <- quiet(fit(update(f_m3, . ~ . + I((bkc / 5)^2))))
  d$participant_text <- interaction(d$participant_id, d$text, drop = TRUE)
  l2 <- quiet(fit(update(f_m2, . ~ . + (1 | participant_text)), nagq = 1))
  l3 <- quiet(fit(update(f_m3, . ~ . + (1 | participant_text)), nagq = 1))
  d$prop <- d$correct / 5
  gee2 <- geeglm(prop ~ culture * qar + bkc + culture:bkc + pair, id = participant_id, data = d,
                 weights = rep(5, nrow(d)), family = binomial, corstr = "exchangeable")
  gee3 <- geeglm(prop ~ culture * qar + bkc + culture:bkc + qar:bkc + pair, id = participant_id, data = d,
                 weights = rep(5, nrow(d)), family = binomial, corstr = "exchangeable")
  gee_test <- anova(gee3, gee2)
  heading("Robustness of the joint test of the BK x QAR terms")
  print_table(rbind(
    data.frame(specification = "Primary test (M3 vs M2)", lrt(m2, m3)),
    data.frame(specification = "BK range 7-13", lrt(o2, o3)),
    data.frame(specification = "Quadratic BK term added", lrt(q2, q3)),
    data.frame(specification = "Participant x text random intercept", lrt(l2, l3)),
    data.frame(specification = "GEE Wald test", chisq = gee_test$X2[1], df = gee_test$Df[1],
               p = gee_test$`P(>|Chi|)`[1])
  ))
  heading("GEE coefficients for the BK x QAR terms")
  gee_coef <- summary(gee3)$coefficients
  keep <- grepl("^qar.*:bkc$", rownames(gee_coef))
  print_table(data.frame(term = rownames(gee_coef)[keep], b = gee_coef[keep, 1],
                         se = gee_coef[keep, 2], p = gee_coef[keep, 4]))
}

if ("h6_pairs" %in% sections) {
  for (pr in c("P1", "P2")) {
    s <- droplevels(subset(d, pair == pr))
    a <- quiet(fit(cbind(correct, incorrect) ~ culture * qar + bkc + culture:bkc + (1 | participant_id), s))
    b <- quiet(fit(cbind(correct, incorrect) ~ culture * qar + bkc + culture:bkc + qar:bkc +
                     (1 | participant_id), s))
    heading(paste("H6 test, pair", substr(pr, 2, 2)))
    print_table(lrt(a, b))
    print_table(bk_slopes(b))
  }
  full_h6 <- quiet(fit(cbind(correct, incorrect) ~ pair * (culture + qar + culture:qar + bkc +
                                                            culture:bkc + qar:bkc) + (1 | participant_id)))
  no_three_way <- quiet(fit(cbind(correct, incorrect) ~ pair * (culture + qar + culture:qar + bkc +
                                                                 culture:bkc) + qar:bkc + (1 | participant_id)))
  heading("Do the BK x QAR terms differ between pairs?")
  print_table(data.frame(test = "Pair x BK x QAR", lrt(no_three_way, full_h6)))
}

heading("Warnings raised while fitting")
cat(if (length(warnings_seen)) unique(warnings_seen) else "none", sep = "\n")
