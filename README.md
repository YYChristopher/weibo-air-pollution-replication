# 微博空气污染研究的统计复现

当前修正稿由总入口生成在 [output/paper_corrected](output/paper_corrected/)，内含正文、附录的 PDF、TeX 及排版素材。最新正文和附录模板及制图脚本在 [paper_corrected](paper_corrected/) 中。图 1、2 从各分组斜率的城市聚类 95% 区间重绘，图 3 报告九个 Model E 斜率差，图 4 从参与者记录重绘，附图 S2(b) 使用城市月内中心化的 AQI。生成器检查实际交付稿的 6 张正文表、14 张附表、5 幅正文图、9 幅附图及正文方程编号。历史原版式稿在 `output/paper_original/`，此前重排的对照稿在 `output/paper/`。[历史原版式稿核对说明](paper_original/README.md)

本包从整理好的城市日面板和实验参与者数值记录出发，重估论文正文及附录的统计结果，生成图表、LaTeX 源稿和 PDF。修订原因、原稿数值与本稿的差异见[核查与修订](核查与修订.md)。实验字段定义、工作簿版本及数据使用条件见[实验说明](experiment/README.md)。

## 在本机运行

在 PowerShell 进入本文件所在目录。以下命令从作者保存的三本 Excel 工作簿重建实验输入，并运行整篇论文。

```powershell
& 'D:/R/R-4.5.1/bin/Rscript.exe' --vanilla run_all.R 'D:/Research/WeiboData/Mediation'
```

把包含 `exp-data.xlsx`、`AQI-experiment.xlsx` 和 `process-data.xlsx` 的目录作为一个参数传入。程序核对三本工作簿中的共同分析字段，据此生成参与者分析数据，再重算表格和图。三本工作簿记录同一项正式实验的不同数据版本，样本为 815 人。

如果使用包内已经提取的 30 列纯数值数据复现，省略目录参数即可。RStudio 中的 `source("run_all.R")` 也使用这个默认入口。从其他工作目录启动时，可将命令中的 `run_all.R` 替换为该脚本的完整路径。

```powershell
& 'D:/R/R-4.5.1/bin/Rscript.exe' --vanilla run_all.R
```

需要 R 及 `readxl`、`fixest`、`ggplot2`，并让命令行可找到 Python 3 和 `xelatex`。本机核对环境为 R 4.5.1、readxl 1.4.5、fixest 0.14.2、ggplot2 3.5.2、Python 3.12.7 和 TeX Live 2025。排版使用随包的期刊类文件和模板所列 LaTeX 宏包（包括 ctex、booktabs、threeparttable）。每次整包运行的 R 环境写入 `output/sessionInfo.txt`。

`run_all.R` 依次调用下列脚本。四个分析模块也可从包目录运行 `Rscript --vanilla 子目录/脚本名.R`。整包复现无需先运行旧目录的脚本，也无需载入旧 R 工作空间。

| 顺序 | 入口 | 输入 | 输出 |
| --- | --- | --- | --- |
| 工作簿模式 | `experiment/extract_workbook.R`，由总入口调用 | 指定目录中的三本实验工作簿 | 核对来源并重建实验模块所用的参与者数值数据 |
| 1 | `validation/describe_inputs.R` | `data/panel.xlsx`、`validation/reported_validation_counts.csv` | `output/validation/corpus.csv` 的语料计数与 `reported_agreement.csv` 的人工复核汇总 |
| 2 | `panel/run_panel.R` | `data/panel.xlsx`、GB18030 编码的 `data/ap_sta_res.csv`，按城市和日期连接 | `output/panel/` 的 12 张 LaTeX 表、`panel_estimates.csv`、`cross_equation.csv`、`effect_sizes.csv`、`band_counts_by_city.csv` 和 `panel_descriptives.csv` |
| 3 | `figures/figures.R` | `data/panel.xlsx` | `output/figures/` 的图 1、2、S2，表 S15，及逐组斜率、斜率差、散点数据三个 CSV |
| 4 | `experiment/run_experiment.R` | `experiment/data/participants.csv`，815 行；字段见 `experiment/data_definition.R` | `output/experiment/` 的表 5、6、S10–S14、图及数值，含完整回归、平衡检验、bootstrap 和样本描述 |
| 5 | `paper/build_paper.py` | `paper/*.template.tex`、`paper/static/` 和前四步的输出 | `output/paper/` 中的正文、附录及排版资源 |
| 6 | `validation/check_release.py` | 已编译的两份稿件、模型结果和图件 | 自动核对 21 张表、13 幅图，检查数值、图件和引用；如有 `pdftotext` 同时检查 PDF 中的标题与编号 |

如需直接重算某项结果，可先找下表，再打开对应模块的 CSV。CSV 给出未按版面位数取整的估计值。期刊表格直接由模型结果排出，星号依据双侧检验的原始 p 值。模板用于修改文稿文字，生成的表格片段用于核对版面。

## 正文和附录索引

下表的 `panel/`、`figures/`、`experiment/` 均指 `output/` 下的同名结果目录；`paper/static/`、`paper/*.template.tex` 指包内的源材料。

| 论文位置 | 对应结果 | 如何核对 |
| --- | --- | --- |
| 正文表 1，附表 S2、S3 | `panel/table1.tex`、`tableS2.tex`、`tableS3.tex` | 连续 AQI；S2 为总正、负词，S3 为四种方向类别；CSV 中 `spec = linear` |
| 正文表 2，附表 S4、S5 | `panel/table2.tex`、`tableS4.tex`、`tableS5.tex` | AQI 分档；以 [0,50] 为参照，五行系数为各档与参照档的调整后对数均值差；`spec = bands` |
| 正文表 3，附表 S6 | `panel/table3.tex`、`tableS6.tex` | 用每百帖中至少含一个正词或负词的帖子数代替词频；`outcome = PWPW/PWNW`，分别拟合连续和分档 AQI |
| 附表 S7 | `panel/tableS7.tex` | 每个结局分别以 PM₂.₅、PM₁₀、NO₂、SO₂、O₃、CO 的面板原单位单独回归；共 48 个模型 |
| 正文表 4，附表 S8、S9 | `panel/table4.tex`、`tableS8.tex`、`tableS9.tex` | 连续 AQI，同时控制污染话题数量 `total_comment` 和星期固定效应；`spec = discussion` |
| 正文 H1、H2 的跨结局检验及相应附录说明 | `panel/cross_equation.csv`、`panel/effect_sizes.csv` | 同一城市日的成对斜率差、传统 SUR 对照，以及连续模型的百分比换算 |
| 正文图 1、2，附表 S15 | `figures/figure1.pdf`、`figure2.pdf`、`tableS15.tex` | 图 1 是星期、工作日和休息日组内斜率，图 2 是温度组内斜率；`group_slopes.csv` 记录每个点。表 S15 列两模型下的组间斜率差，见 `slope_differences.csv` |
| 正文表 5、附表 S13 | `experiment/table5.tex`、`tableS13.tex`、`regressions.csv` | 每一类词数及同类别情绪体验分别取 `log1p` 后，对随机分配图像的 PM₂.₅ 浓度回归；S13 加年龄、性别 |
| 正文表 6、附表 S14 | `experiment/table6.tex`、`tableS14.tex`、`regressions.csv` | 对数词数模型加入同类别对数体验；S14 加年龄、性别 |
| 原版式正文图 4，重排稿图 3 | `paper_original/Plots/Boxplot/*_violin.png`、`experiment/plots/*_violin.pdf` | 四个面板分别给出五个浓度组的情绪体验五题均分，保留 1–5 的原始分值 |
| 原版式正文图 5，重排稿图 4，两稿附图 S9 | 原版式稿使用 `original_layout_results/Mediation/*.png`（图 S9 文件名带 `_control`）；重排稿使用 `experiment/plots/` 中的 PDF | `experiment/bootstrap.csv` 给出未调整及调整年龄、性别后的间接、直接和总估计及 95% 区间 |
| 附表 S1、附图 S1 | `paper/appendix.template.tex` 中的示例表及 `paper/static/Plots/AQI.png` | 前者为作者选取的四类表达示例，后者为存档的 EPA AQI 分类图 |
| 附图 S2 | `figures/figureS2.pdf`、`figureS2_points.csv` | 上半图是每日实际 AQI，下半图是从每日 AQI 减去所在城市月份均值所得的残差 |
| 附图 S3–S7 | `paper/static/Plots/Photos/{60,120,160,220,320}.png` | 五张原实验刺激图，按图像指定的 PM₂.₅ 浓度依次排入附录 |
| 附表 S10 | `experiment/tableS10.tex`、`descriptives.csv` | 实验词数和体验的原量表描述统计；总正、负词数各取原工作簿总数字段 |
| 附表 S11、S12，附图 S8 | `experiment/tableS11.tex`、`tableS12.tex`、`balance_overall.csv`、`balance_pairs.csv`、`plots/AgeBox.pdf`、`plots/maleprop.pdf` | 五组总体及十个配对的年龄、性别平衡检验，以及各组年龄分布、男性比例 |

## 估计与检验约定

- 观察性面板含 4 个城市、361 个不同日期、1,444 个城市日。正负词总数为 TPW、TNW；自我/他人导向的正词为 PWSO、PWOO，负词为 NWSO、NWOO。各项面板结局先换算每百帖的词数或帖子数，再取自然对数 `log1p(x)`。同一城市日的各结局相互配对。源文件中的总词数和分方向词数分开读取。
- 正文式（1）使用城市×月份固定效应、8 个天气量及各自平方，未另加星期。表 2 使用相同控制，六个 AQI 档的城市日数为 567、676、135、41、20 和 5。表 4 的规格另含星期固定效应和污染话题数量。上述表的标准误按四个城市聚类，区间与双侧检验均按 3 个自由度计算；四个聚类限制推断精度。
- H1 检验 TNW 减 TPW 的连续 AQI 斜率，H2 检验 NWOO 减 NWSO。两项零假设均为差值等于零。堆叠模型为两个结局各估一套 AQI、天气系数与城市×月份固定效应，在城市层面对两个结局联合聚类。H1 的差为 0.000846（p=0.0359），H2 为 0.001520（p=0.00550）。`p_clustered` 对应主推断；`p_chisq` 来自同一设计矩阵、使用同期残差协方差的传统 SUR Wald 检验。
- 图 1、2 检验各组斜率是否为零。误差线为同一拟合、同一具名系数的 95% 区间。表 S15 对每一个条件单独拟合二元交互，检验两组斜率是否相等。周末比较合并周六、周日；休息日取面板的调休安排；适温日要求最高温与最低温均落入各自全样本四分位区间。原图模型 F 使用分别相加的城市、月份固定效应及共同条件截距；保留旧脚本实际进入回归的云量之和平方，原脚本在这个位置误标为夜间风速平方。模型 E 使用式（1）的城市×月份固定效应、全部八个对应平方项和条件主效应。
- 实验以参与者为单位。浓度为 60、120、160、220、320 µg/m³，斜率按每 1 µg/m³ 报告。体验为相应五道题的个人平均分。中介分析按参与者有放回重抽 5,000 次，固定种子 104729，使用百分位区间。原始量表用于描述和小提琴图；回归使用论文规定的对数尺度。

## 原脚本逐项对照

以下列出 `Code` 内 17 个和 `Mediation` 内 2 个 R/Python 源文件。左栏均相对原项目根目录。旧代码包含多套备选规格，正文中每个估计采用的实现见右栏。

| 原文件 | 用途及在本包中的去向 |
| --- | --- |
| `Code/main_fixest.R` | 原连续、分档和单污染物回归；`panel/run_panel.R` 统一结局、固定效应、聚类及分档参照。旧 `i(levels,AQI)` 为每档斜率，修订表 2、S4、S5 改为类别指示变量 |
| `Code/main_fixest2.R` | 原污染话题控制分析；`panel/run_panel.R` 的 `discussion` 项显式合并话题文件，供表 4、S8、S9 |
| `Code/Table2_Equation2.R` | 专门核对正文方程（2）的分档回归；`panel/run_panel.R` 的 `bands` 对六个词类和两个替代结局统一计算 |
| `Code/SUR_cross_equation_tests.R` | 旧跨结局检验；`panel/cross_equation.R` 保留传统 SUR 结果，并给出与主表聚类口径相符的成对检验 |
| `Code/AQI_effect_size_tasks_7_4.R` | 旧审稿任务中的 AQI 分布与效应量；本稿使用的样本量、AQI 标准差及换算由 `panel/run_panel.R` 生成 |
| `Code/weibo_plot.R` | 较早的分组和残差图；`figures/figures.R` 从面板重绘正文图 1、2 及附图 S2 |
| `Code/weibo_plot_new.R` | 原投稿版的星期、休息日和温度绘图；`figures/figures.R` 以具名系数提取估计和区间，修正误差线取自其他模型的问题 |
| `Code/NWOO_slope_differences.R` | 审稿核查中使用的三类负面词、两种规格及分图；`figures/figures.R` 输出论文引用的全部 18 个直接斜率差检验和表 S15 |
| `Code/main.R` | 较早的面板建模与固定效应组合尝试；投稿所用的观察性估计集中于 `panel/run_panel.R` |
| `Code/main_nolog.R` | 用未经对数转换的每百帖结局尝试其他规格；投稿主分析按式（1）及（2）取对数 |
| `Code/Example.R` | 模拟数据、示例面板上的交互固定效应示例，未使用论文样本 |
| `Code/Example2.R` | 手工构造公司、城市、季度的小面板示例，未使用论文样本 |
| `Code/FE_example.R` | 用 Fatalities、Produc 等教学数据演示固定效应与检验 |
| `Code/pollutant_highest_raw_panel.R` | 按六个原始污染物列的数值大小做描述，与 S7 的逐污染物回归各自回答不同的问题；浓度列的计量单位并不全相同 |
| `Code/2023_Major_Pollutant_Analysis/download_quotsoft_2023.py` | 下载 2023 年四市外部空气质量存档，供原项目单独的首要污染物核查 |
| `Code/2023_Major_Pollutant_Analysis/analyze_2023_major_pollutant.R` | 用另行整理的日监测序列比较首要污染物算法与浓度列排序；不提供本稿回归所用因变量或系数 |
| `Code/2023_Major_Pollutant_Analysis/analyze_HJ633_2012_only.R` | 按 HJ 633-2012 分指数核算首要污染物；本稿 S7 使用面板记录值进行回归 |
| `Mediation/Analysis2.R` | 原未调整回归、中介估计和分布图；`experiment/run_experiment.R`、`render_tables.R` 对应正文表 5、6，以及原版式图 4、5（重排稿图 3、4） |
| `Mediation/Analysis_Control.R` | 原协变量调整回归、中介分析和年龄、性别平衡检验；`experiment/` 按相同分析人群与字段重建附表 S10–S14、附图 S8、S9 |

## 数据来源与可核对的边界

城市日输入来自原 `Code/panel.xlsx` 和 `Code/ap_sta_res.csv`。面板可重算 253,407 篇帖子、413,637 个正词、177,972 个负词以及统计模型。关于全文分词、词典版本、LLM 分类和逐词复核，包中只有最终字段与原报告汇总；`validation/reported_validation_counts.csv` 明列原报告中的两组复核分母及争议个数，脚本据此重算一致率与正态近似区间。逐帖抓取、逐词标签及评审者逐条判断仍需相应上游材料才能重做。附表 S1 的示例、附图 S1 和实验刺激图随排版重用，调用方式见上表。

作者确认，三本工作簿包含已采集并保存的实验数据。其中可按参与者重算正式实验的词数与体验分析、年龄和性别平衡检验及中介分析。默认输入 `experiment/data/participants.csv` 含 815 名参与者的 30 个数值字段。工作簿间一处年龄记录为 355 与 35，分析采用原分析工作簿和衍生表共同记录的 35。实验材料中没有另存的预试逐人评分或逐条标注，故这两项没有可重跑的独立样本或标注检验。上文的两组人工复核汇总属于微博观察性语料。个体数据依论文约定受访问条件限制，数据字段及来源见[实验说明](experiment/README.md)。
