# Reading Comprehension by Cultural Familiarity, QAR Type and Background Knowledge

## Statistical analysis case study – 2026

**Study type:** Within-participant (repeated-measures) reading comprehension study — analysis of supplied data

**Sample size:** N = 196 participants (2,352 participant–text–QAR observations)

**Data analyst:** Abdulrahman Sirelkhatim

> **Scope note:** The study background, setting, participant characteristics, and instrument details were not
supplied to the analyst. This case study documents the statistical analysis only.

---

## Background

This project documents the statistical analysis of a within-participant reading comprehension dataset. Each of
196 participants read four texts: two culturally familiar (CFT1, CFT2) and two culturally unfamiliar (CUFT1,
CUFT2), arranged as two matched pairs (Pair 1: CFT1 and CUFT1; Pair 2: CFT2 and CUFT2). For every text,
comprehension was scored on five items for each of three QAR types (Explicit, Implicit, Schematic), and
objective, text-specific background knowledge was scored from 0 to 15.

The analysis plan specified a binomial generalized linear mixed-effects model (GLMM) with a logit link and a
participant random intercept, rather than an ordinary linear model, because each score is a count of successes
in five trials. Cultural familiarity × QAR type was the principal confirmatory interaction, and cultural
familiarity × background knowledge was a secondary moderation test. The researcher later requested a test of
background knowledge × QAR type (hypothesis H6), and the model was also fitted separately to each text pair to
check whether the conclusions replicate.

## Objectives

- Test whether the effect of QAR type on comprehension accuracy depends on cultural familiarity (principal
confirmatory test)
- Test whether the association between background knowledge and comprehension differs by cultural familiarity
(secondary moderation test)
- Estimate the difference between culturally familiar and unfamiliar texts before and after accounting for
objective background knowledge
- Test whether the association between background knowledge and comprehension varies by QAR type (H6)
- Fit the model separately to each text pair and test whether the results replicate across pairs

## Study Design & Methods

| Component | Detail |
|-----------|--------|
| Design | Within-participant (repeated measures), 2 cultural conditions × 3 QAR types |
| Sample | 196 participants; 2,352 observations (196 participants × 4 texts × 3 QAR types) |
| Texts | Four texts in two matched pairs: Pair 1 (CFT1, CUFT1) and Pair 2 (CFT2, CUFT2) |
| Outcome | Correct answers out of 5 for each text and QAR type (binomial) |
| Predictors | Cultural familiarity, QAR type, objective background knowledge (centred at its mean of 8.23), text pair |
| Random effects | Participant random intercept |
| Setting, population, sampling | Not supplied to the analyst |

**Variables in the cleaned dataset:**

| Variable | Definition | Range |
|----------|------------|-------|
| `correct` | Correct answers for a text and QAR type | 0–5 |
| `incorrect` | 5 − correct | 0–5 |
| `bk` | Objective background knowledge for the text | 0–15 |
| `culture` | Culturally familiar (CFT) or unfamiliar (CUFT) text | 2 levels |
| `qar` | QAR type: Explicit, Implicit, Schematic | 3 levels |
| `pair` | Text pair: P1 (CFT1, CUFT1) or P2 (CFT2, CUFT2) | 2 levels |

**Model sequence:**

| Model | Terms | Purpose |
|-------|-------|---------|
| M0 | Culture × QAR + Pair | Cultural difference before accounting for background knowledge |
| M1 | M0 + BK | Adds objective background knowledge |
| M2 | M1 + Culture × BK | Full model |
| M3 | M2 + BK × QAR | Test of H6 |

**Technical suite:**

| Tool | Purpose |
|------|---------|
| Python (pandas) | Data cleaning, validation, and wide-to-long reshaping |
| R 4.3.3 (lme4, geepack, readxl) | Binomial mixed-effects models, contrasts, sensitivity analyses |
| Jupyter Notebook | Exploratory data analysis |

**Statistical methods:**

- **Descriptive:** Means, SDs, percentage of full-mark scores
- **Bivariate:** Paired t-tests with Cohen's dz (total comprehension score and background knowledge, CFT vs CUFT)
- **Correlation:** Pearson r (pooled); Spearman ρ (within each cultural condition)
- **Modelling:** Binomial GLMM, logit link, participant random intercept, adaptive Gauss–Hermite quadrature
(20 nodes), bobyqa optimizer
- **Inference:** Wald z tests, likelihood-ratio tests, Holm-adjusted pairwise contrasts, marginal and conditional R²
- **Diagnostics:** Pearson dispersion, normality of empirical Bayes intercepts, variance inflation factors,
observed vs model-predicted means
- **Sensitivity:** Within-condition centring of background knowledge, shared-range subset, participant × text
random intercept, population-averaged GEE
- **Replication:** Separate models for each text pair and likelihood-ratio tests of Pair interactions

## Dataset

| File | Description |
|------|-------------|
| `1_data/raw/raw_data.xlsx` | Raw workbook: 196 participant rows plus a column-totals row; 12 QAR score columns (4 texts × 3 QAR types), 4 per-text sum columns, 4 background-knowledge columns |
| `1_data/cleaned/cleaned_data.xlsx` | Long format: 2,352 rows (participant × text × QAR type) with `participant_id`, `pair`, `text`, `culture`, `qar`, `correct`, `incorrect`, `bk` |

> **Privacy note:** Raw data is excluded from version control. The data contain test scores only (no names,
contact details, or demographic variables), and participants are identified by sequential ID only.

## Repository Structure

```text
reading-comprehension-qar-culture-2026/
│
├── README.md
├── .gitignore
├── .ls-lint.yml
├── .markdownlint.yml
├── .markdownlintignore
│
├── 1_data/
│   ├── raw/                        ← excluded from version control
│   └── cleaned/
│       └── cleaned_data.xlsx
│
├── 2_cleaning/
│   └── cleaning.py
│
├── 3_notebooks/
│   └── exploratory_analysis.ipynb
│
├── 4_analysis/
│   └── full_analysis.R
│
├── 5_figures/
│   └── (10 figures, exported from the results chapter)
│
└── 6_docs/
    └── results_chapter.docx
```

## Key Results

### Descriptive Statistics

Participants scored higher on the culturally familiar texts than on the culturally unfamiliar texts: total
comprehension score (maximum 30) was 25.34 (SD 3.13) for CFT and 17.74 (SD 4.44) for CUFT, paired
t(195) = 34.48, p < .001, dz = 2.46. Background knowledge (0–15) was 12.02 (SD 1.58) for CFT and 4.44 (SD 2.93)
for CUFT, t(195) = 47.04, p < .001, dz = 3.36. Background knowledge correlated strongly with the text comprehension
score (pooled r = 0.848; Spearman ρ = 0.714 in CFT and 0.727 in CUFT, all p < .001) and with cultural condition
(r = −0.827), so the two predictors are strongly collinear.

| Culture | QAR type | Mean score (SD) | Scored 5/5 |
|---------|----------|-----------------|------------|
| CFT | Explicit | 4.49 (0.60) | 53.8% |
| CFT | Implicit | 3.92 (0.85) | 27.3% |
| CFT | Schematic | 4.26 (0.73) | 40.1% |
| CUFT | Explicit | 3.88 (0.92) | 27.8% |
| CUFT | Implicit | 2.80 (1.05) | 4.8% |
| CUFT | Schematic | 2.19 (1.07) | 3.8% |

### Model Building

| Model | AIC | Test against previous model |
|-------|-----|-----------------------------|
| M0: Culture × QAR + Pair | 2,019.62 | — |
| M1: + background knowledge | 1,769.91 | χ²(1) = 251.71, p < .001 |
| M2: + Culture × BK | 1,731.81 | χ²(1) = 40.09, p < .001 |
| M3: + BK × QAR (H6) | 1,733.79 | χ²(2) = 2.02, p = .364 |

Adding background knowledge removed most of the between-participant variance (random-intercept variance 0.450 in
M0 and 0.072 in M2). In M2, fixed effects explained 26.0% of the latent-scale variance (marginal R²) and fixed
plus random effects 27.6% (conditional R²).

### Principal Confirmatory Test: Cultural Familiarity × QAR Type

The interaction was highly significant in the full model (likelihood-ratio χ²(2) = 123.04, p < .001). It was
driven by the Schematic questions (interaction OR = 0.31, 95% CI [0.24, 0.39]); the Implicit interaction was not
significant (OR = 0.87, p = .267). The odds of a correct answer on unfamiliar relative to familiar texts were lower
for every QAR type before adjusting for background knowledge, and the gap was largest for Schematic questions.

| CUFT vs CFT odds ratio | Unadjusted (M0) | BK = 7 | BK = 10 | BK = 13 |
|------------------------|-----------------|--------|---------|---------|
| Explicit | 0.37 | 3.21 | 2.02 | 1.27 |
| Implicit | 0.32 | 2.80 | 1.77 | 1.11 |
| Schematic | 0.11 | 0.99 | 0.62 | 0.39 |

At equal background knowledge, readers of the unfamiliar texts had higher odds than readers of the familiar texts
for Explicit and Implicit questions, but not for Schematic questions. These contrasts rest on the BK range shared
by both conditions (7–13), which contains only 28.1% of the CUFT observations.

### Secondary Moderation Test: Cultural Familiarity × Background Knowledge

The interaction was significant (χ²(1) = 40.09, p < .001). Each additional point of background knowledge
increased the odds of a correct answer by 40% in CFT (OR = 1.40, 95% CI [1.34, 1.47]) and by 20% in CUFT
(OR = 1.20, [1.18, 1.23]).

### Replication Across Text Pairs

| Test | Pooled | Pair 1 | Pair 2 |
|------|--------|--------|--------|
| Culture × QAR, χ²(2) | 123.04 | 113.24 | 23.50 |
| Culture × BK, χ²(1) | 40.09 | 25.89 | 28.41 |

All tests were significant (p < .001) in both pairs. A combined model in which Pair interacted with every effect
showed that the pairs did not differ in the Culture × BK interaction (χ²(1) = 0.47, p = .495) but did differ in
the Culture × QAR interaction (χ²(2) = 16.60, p < .001): Schematic questions on CFT1 were as easy as Explicit
questions (OR = 0.92, p = .575), whereas on CFT2 they were harder (OR = 0.44, p < .001). The direction of the
principal findings therefore replicated, but the size of the Schematic-specific disadvantage depends on the text
pair.

### Hypothesis H6: Background Knowledge × QAR Type

H6 was not supported. Adding the BK × QAR terms did not improve fit (likelihood-ratio χ²(2) = 2.02, p = .364), and
the background knowledge slope was almost identical across QAR types:

| Odds ratio per BK point | Explicit | Implicit | Schematic |
|-------------------------|----------|----------|-----------|
| CFT | 1.40 | 1.39 | 1.43 |
| CUFT | 1.20 | 1.19 | 1.22 |

Pairwise slope differences were all non-significant after Holm adjustment (adjusted p ≥ .471). The result held in
each text pair (Pair 1 p = .650; Pair 2 p = .319), in the shared BK range (p = .389), with a quadratic BK term
(p = .410), and with a participant × text random intercept (p = .364). A population-averaged GEE model gave a
nominally significant joint Wald test (χ²(2) = 6.81, p = .033) with near-zero coefficients, which is reported but
not interpreted as support for H6.

## Selected Figures

**Observed Proportion Correct by Cultural Familiarity and QAR Type**
![Observed means by culture and QAR](5_figures/fig03_observed_means_by_culture_qar.png)

**Full-Model Odds Ratios**
![Full-model odds ratios](5_figures/fig04_full_model_odds_ratios.png)

**Observed Proportion Correct by Text Pair**
![Observed means by text pair](5_figures/fig08_observed_means_by_text_pair.png)

## Limitations

- **Four texts only:** Two texts per condition limit generalization to a wider population of texts, and a text
effect cannot be separated from the effect of the question set attached to it. The two pairs differed significantly
in the size of the Culture × QAR interaction.
- **Collinearity of culture and background knowledge:** The two are strongly related (r = −0.83), so adjusted
cultural differences rest on a narrow range of shared background knowledge and the two coefficients cannot be
interpreted independently.
- **Ceiling effects:** Scores on the familiar texts are concentrated at 4 and 5 (53.8% full marks on Explicit
questions), which compresses the background knowledge slope for CFT.
- **Five-item totals:** Responses were analysed as five-item totals under a binomial model, so item difficulty could
not be modelled; item-level responses were not available.
- **Background knowledge measure:** The reliability of the 15-item background knowledge test could not be assessed
because item-level responses were not supplied.
- **Missing study information:** Setting, participants, sampling, and instrument details were not supplied, and the
dataset contains no demographic variables.
- **Convergence:** One combined model used to compare the text pairs on H6 returned a gradient-tolerance warning;
refitting with a different optimizer gave the same log-likelihood and test result (p = .533).

## Files

| Script | Purpose |
|--------|---------|
| `2_cleaning/cleaning.py` | Matches raw columns by header text (asserting exactly one match each), removes the column-totals row, checks the per-text sum columns against the item scores, validates score ranges, and reshapes the wide workbook into long format |
| `3_notebooks/exploratory_analysis.ipynb` | EDA: data quality, design structure, score distributions, comprehension by QAR type and text, preliminary associations, correlations |
| `4_analysis/full_analysis.R` | Binomial GLMM analysis in R with selectable sections: descriptives, pooled models (M0–M2), sensitivity analyses, separate analyses by text pair, H6 test, H6 robustness and replication |
| `6_docs/results_chapter.docx` | Full results chapter with tables and figures |

---

**Data analyst:** *Abdulrahman Sirelkhatim | Analysis conducted November 2026*
