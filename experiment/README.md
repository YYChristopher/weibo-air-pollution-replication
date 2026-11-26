# 在线实验的本地复现

在 `Code_New` 下运行 `Rscript experiment/run_experiment.R`。脚本也可从其他目录用完整脚本路径运行。计算使用 R、ggplot2 和基础统计包，输出写入 `output/experiment`。分析输入是受控的个体级文件 `experiment/data/participants.csv`。

## 从三本本地工作簿重建输入

在 `Code_New` 中依次运行以下两个命令。也可以把第一条命令中的路径替换为这三个文件所在的目录。

```sh
Rscript --vanilla experiment/extract_workbook.R ../Mediation
Rscript --vanilla experiment/run_experiment.R
```

第一步用 readxl 读取 `exp-data.xlsx`、`AQI-experiment.xlsx`、`process-data.xlsx`。前两本各有 815 个唯一作答标识和 815 个唯一参与者标识，在内存中一一匹配。`AQI-experiment.xlsx` 的六个中文词数字段按名称映射到英文列。两本的 30 个分析字段仅一格不同：后一工作簿的一条年龄为 355，原分析脚本所用的 `exp-data.xlsx` 记录为 35。两本预存的四个合成得分均与 20 道评分题重算结果一致。`process-data.xlsx` 没有个体标识，按存档行顺序逐格核对处理条件、年龄、性别、六项词数和四个合成得分。这 14 项全部与分析工作簿一致，包括年龄 35。材料可核对版本差异，无法独立确认该参与者的实际年龄。

核对通过后，脚本从 `exp-data.xlsx` 提取 30 个数值字段。第二步对 815 名独立参与者估计模型。每本工作簿的文件指纹、行数、计数差异及匹配结果保存在 `output/experiment_source_check.csv`。该摘要不含个体记录或标识。

分析 CSV 只含实验条件、年龄、性别、六项计数和二十道评分题。原平台导出的文字、地理位置、IP 和作答标识均已排除。CSV 仍是个体数据，供获准的本地分析使用。依据论文承诺，对外提供个体文件须经 IRB 批准并签订数据使用协议。公开共享代码时请排除 `experiment/data/participants.csv` 及原工作簿。

## 论文与输出

| 论文位置 | 输出 | 方法 |
| --- | --- | --- |
| 表 5、S13 | `table5.tex`、`tableS13.tex`、`regressions.csv` | 每一类分别将词数和五题平均分做 `log1p`，对图中指定的 PM2.5 浓度做 OLS；S13 加入年龄和性别 |
| 表 6、S14 | `table6.tex`、`tableS14.tex`、`regressions.csv` | 在词数模型中加入同类别情绪体验；S14 的两条路径均调整年龄和性别 |
| 原版式图 4，重排稿图 3 | `output/paper_original/Plots/Boxplot/*_violin.png`、`output/experiment/plots/*_violin.pdf` | 五个浓度组的评分分布，使用原始 1–5 分 |
| 原版式图 5，重排稿图 4，两稿附图 S9 | 原版式的 8 张黑白 PNG 在 `output/original_layout_results/Mediation/`；重排稿的 PDF 在 `output/experiment/plots/` | 两套图使用同一份 `output/experiment/bootstrap.csv`。每增加 1 µg/m³ 绘制间接、直接和总估计。5,000 次参与者重抽样，取百分位数区间，随机种子 104729 |
| 表 S10 | `tableS10.tex`、`descriptives.csv` | 四种情绪各五题，逐人取均值；总词数独立使用 TPW 和 TNW 字段 |
| 表 S11、S12、图 S8 | `tableS11.tex`、`tableS12.tex`、`balance_*.csv`、`plots/AgeBox.pdf`、`plots/maleprop.pdf` | 年龄总体 ANOVA、十组 Tukey 配对比较；性别总体 Pearson 检验、十组两两 Pearson 检验，以 BH 方法校正。男性比例使用 gender = 0 |
| 样本描述 | `sample.csv`、`group_summary.csv` | 样本总数、按组人数、年龄及性别描述 |

## 可回溯范围

四个五题均分与工作簿预存的四个体验得分逐人一致。正向两类词数之和与源数据总正向词数在 111 份回答中有差异，负向两类与总负向词数在 82 份回答中有差异。表 S10 保留独立的总计字段；回归拟合四个方向分类字段。本地有原始回答和最终词数，但缺少将实验回答转换成这些计数所用的完整词典、处理程序和版本记录。

图 S3–S7 使用存档刺激图像。材料未包含从原始场景校准和模拟生成这些图像所需的程序及参数。815 人主实验的记录可用于核对分组和统计结果；102 人预试的独立逐人评分、随机分配序列、同意或发放报酬的原始凭据未包含在这些分析输入中。平台时间戳与 2025 年 5 月 6–8 日一致，设备字段只记录为计算机。
