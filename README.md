# Air Pollution and Emotional Expression on Weibo

This repository reproduces the analyses of air pollution and emotional expression on Weibo using a city-day panel and participant records from an online experiment. The main script fits the models and writes estimates, tables, and figures to the local `output/` directory.

## Running the analysis

From the repository root, run the following command to run the analyses using the included data. In RStudio, `source("run_all.R")` runs the same analysis.

```sh
Rscript --vanilla run_all.R
```

If you have the authors' three original workbooks, pass their directory as the only argument. The following PowerShell command uses the paths on the authors' Windows machine. From another working directory, use the full path to `run_all.R`.

```powershell
& 'D:/R/R-4.5.1/bin/Rscript.exe' --vanilla run_all.R 'D:/Research/WeiboData/Mediation'
```

The directory must contain `exp-data.xlsx`, `AQI-experiment.xlsx`, and `process-data.xlsx`. They contain different versions of the same experiment with 815 participants. The script checks the shared fields across workbooks, rebuilds `experiment/data/participants.csv`, and then runs the analysis.

**Requirements.** Install R with `readxl`, `fixest`, and `ggplot2`. The analysis was verified with R 4.5.1, readxl 1.4.5, fixest 0.14.2, and ggplot2 3.5.2. Each run records the R environment in `output/sessionInfo.txt`.

### What the main script runs

| Step | Script | Inputs and outputs |
| --- | --- | --- |
| Optional | `experiment/extract_workbook.R` | Checks the three workbooks and reconstructs the 30 numeric participant fields used in the experiment. |
| 1 | `validation/describe_inputs.R` | Reads `data/panel.xlsx` and the reported manual review counts. Writes corpus totals and agreement summaries to `output/validation/`. |
| 2 | `panel/run_panel.R` | Joins the panel and `data/ap_sta_res.csv` (GB18030 encoding) by city and date. Writes 12 LaTeX tables, coefficient estimates, cross-equation tests, effect sizes, AQI band counts, and descriptive statistics to `output/panel/`. |
| 3 | `figures/figures.R` | Writes the three four-bar panels for Figure 1 to `output/figures/New_bar/`. The estimates, sample sizes, confidence intervals, and two-sided *p* values for Weekday, Weekend, Workday, and Holiday are in `output/figures/figure1_calendar_estimates.csv`. The module also produces the temperature and AQI deviation plots and the slope differences for the earlier Table S15. |
| 4 | `experiment/run_experiment.R` | Reads `experiment/data/participants.csv`. Writes the experiment tables, figures, regression estimates, balance tests, bootstrap estimates, and descriptive statistics to `output/experiment/`. |

To regenerate Figure 1, run `Rscript --vanilla figures/figures.R`. For each outcome, one model estimates the Monday–Friday and Saturday–Sunday AQI slopes, and another estimates the scheduled workday and day-off slopes. Both models use all 1,444 city-days, with shared weather coefficients and additive city and month fixed effects. Each star tests the corresponding slope against zero using city-clustered standard errors.

Each of the four numbered modules can also be run on its own from the repository root, for example with `Rscript --vanilla panel/run_panel.R`. The CSV files retain the estimates at full output precision. The tables display rounded values and use the original two-sided *p* values to assign significance stars.

## Data sources and replication limits

The city-day inputs are the archived `panel.xlsx` and `ap_sta_res.csv` files in `data/`. The panel accounts for 253,407 posts, 413,637 positive words, and 177,972 negative words. For the two manual reviews of the Weibo corpus, `validation/reported_validation_counts.csv` gives the numbers of words reviewed and disputed. The validation script uses those counts to recalculate agreement rates and normal-approximation confidence intervals.

The archived panel and aggregate counts do not contain the original posts, word-level labels, or individual reviewers' decisions. Repeating word segmentation and language-model classification would also require the original processing scripts and dictionary versions.

The experiment file contains 30 numeric fields for each of the 815 participants. These support the analyses of word counts and emotion ratings, the age and gender balance tests, and the mediation analysis. One age is recorded as 355 in one workbook and 35 in the other two. The analysis uses 35, the value in both the original analysis workbook and the derived workbook. The archived records do not include individual pretest ratings or item-level annotations for an independent reanalysis. The study's data-use terms require institutional review board approval and a data-use agreement to share participant-level records. [Experiment data fields, workbook versions, and terms of use](experiment/README.md)
