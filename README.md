# Air Pollution and Emotional Expression on Weibo

This repository reproduces the analyses of air pollution and emotional expression on Weibo using a city-day panel and participant records from an online experiment. The main script fits the models, generates the tables and figures, and compiles the manuscript and appendix.

The current manuscript is written to `output/paper_corrected/`. This directory contains `manuscript.pdf`, `appendix.pdf`, their LaTeX sources, and the files needed to compile them. Figures 1 and 2 show group-specific slopes with 95% confidence intervals clustered by city. Figure 3 shows the nine differences in slopes estimated by Model E. Figure 4 uses participant-level emotion ratings. In Figure S2(b), each daily Air Quality Index (AQI) value is centered on the mean for that city and month. [Manuscript templates and plotting scripts](paper_corrected/)

## Running the analysis

From the repository root, run the following command to reproduce the paper using the included analysis data. In RStudio, `source("run_all.R")` runs the same analysis.

```sh
Rscript --vanilla run_all.R
```

If you have the authors' three original workbooks, pass their directory as the only argument. The following PowerShell command uses the paths on the authors' Windows machine. From another working directory, use the full path to `run_all.R`.

```powershell
& 'D:/R/R-4.5.1/bin/Rscript.exe' --vanilla run_all.R 'D:/Research/WeiboData/Mediation'
```

The directory must contain `exp-data.xlsx`, `AQI-experiment.xlsx`, and `process-data.xlsx`. They contain different versions of the same experiment with 815 participants. The script checks the shared fields across workbooks, rebuilds `experiment/data/participants.csv`, and then runs the analysis.

**Requirements.** Install R with `readxl`, `fixest`, and `ggplot2`. Python 3 and `xelatex` must be on the command path. The included journal class and templates use LaTeX packages including `ctex`, `booktabs`, and `threeparttable`. The analysis was verified with R 4.5.1, readxl 1.4.5, fixest 0.14.2, ggplot2 3.5.2, Python 3.12.7, and TeX Live 2025. Each run records the R environment in `output/sessionInfo.txt`.

### What the main script runs

| Step | Script | Inputs and outputs |
| --- | --- | --- |
| Optional | `experiment/extract_workbook.R` | Checks the three workbooks and reconstructs the 30 numeric participant fields used in the experiment. |
| 1 | `validation/describe_inputs.R` | Reads `data/panel.xlsx` and the reported manual review counts. Writes corpus totals and agreement summaries to `output/validation/`. |
| 2 | `panel/run_panel.R` | Joins the panel and `data/ap_sta_res.csv` (GB18030 encoding) by city and date. Writes 12 LaTeX tables, coefficient estimates, cross-equation tests, effect sizes, AQI band counts, and descriptive statistics to `output/panel/`. |
| 3 | `figures/figures.R` | Uses the panel to estimate group-specific slopes and slope differences and to calculate daily AQI deviations. Writes the figures, their underlying data, and Table S15 for the earlier layout to `output/figures/`. |
| 4 | `experiment/run_experiment.R` | Reads `experiment/data/participants.csv`. Writes the experiment tables, figures, regression estimates, balance tests, bootstrap estimates, and descriptive statistics to `output/experiment/`. |

Each of the four numbered modules can also be run on its own from the repository root, for example with `Rscript --vanilla panel/run_panel.R`. The CSV files retain the estimates at full output precision. The tables display rounded values and use the original two-sided *p* values to assign significance stars.

After the analyses finish, `run_all.R` compiles three versions of the paper in sequence.

| Version | Output directory | Build and verification |
| --- | --- | --- |
| Earlier reformatted version | `output/paper/` | `paper/build_paper.py` compiles the documents. `validation/check_release.py` checks 21 tables, 13 figures, numerical results, and references. |
| Original submission layout | `output/paper_original/` | `paper_original/plot_model_e.R` generates the Model E plot and `paper_original/build_original.py` builds both documents. [Submission-layout notes](paper_original/README.md) |
| Current corrected manuscript | `output/paper_corrected/` | The plotting scripts in `paper_corrected/` redraw the observational figures and experiment violin plots. `build_corrected.py` checks the numbering of the main equations, six main tables, 14 supplementary tables, five main figures, and nine supplementary figures. |

When `pdftotext` is available, the build also checks captions and numbering in the compiled PDFs.

## Data sources and replication limits

The city-day inputs are the archived `panel.xlsx` and `ap_sta_res.csv` files in `data/`. The panel accounts for 253,407 posts, 413,637 positive words, and 177,972 negative words. For the two manual reviews of the Weibo corpus, `validation/reported_validation_counts.csv` gives the numbers of words reviewed and disputed. The validation script uses those counts to recalculate agreement rates and normal-approximation confidence intervals.

The archived panel and aggregate counts do not contain the original posts, word-level labels, or individual reviewers' decisions. Repeating word segmentation and language-model classification would also require the original processing scripts and dictionary versions. Table S1 uses the authors' selected examples. Figure S1 and the experimental stimulus images are included as archived figures.

The experiment file contains 30 numeric fields for each of the 815 participants. These support the analyses of word counts and emotion ratings, the age and gender balance tests, and the mediation analysis. One age is recorded as 355 in one workbook and 35 in the other two. The analysis uses 35, the value in both the original analysis workbook and the derived workbook. The archived records do not include individual pretest ratings or item-level annotations for an independent reanalysis. The study's data-use terms require institutional review board approval and a data-use agreement to share participant-level records. [Experiment data fields, workbook versions, and terms of use](experiment/README.md)
