"""Fill the submitted tables in place, remove original panel 1(b), and add the Model E figure."""

import re
import shutil
import sys
import tempfile
from pathlib import Path

from experiment_tables import update_experiment
from observational import update_observational
from prose_numbers import update_prose

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent
OUTPUT = ROOT / "output"
sys.path.insert(0, str(ROOT / "paper"))
from build_paper import compile_document

FILENAMES = {"manuscript": "HSSC-manuscript(marked)-260909",
             "appendix": "HSSC-Appendix-20260815"}

MODEL_E_FIGURE = r"""
For each of the three negative word outcomes in Figure~\ref{fig:modelE}, we estimate the difference in AQI slopes for each condition using Model~E,
\begin{equation}
\log(SENTIMENT_{ct}+1)=\beta AQI_{ct}+\theta H_{ct}+\delta(AQI_{ct}H_{ct})+X_{ct}\gamma+D_{ct}+\varepsilon_{ct},
\tag{E}\label{eq:modelE}
\end{equation}
where $H_{ct}$ equals one on weekends (zero on weekdays), on scheduled days off (zero on workdays), or on days with desirable temperatures (zero otherwise), depending on the comparison. A day has desirable temperatures when its maximum and minimum both fall within their respective interquartile ranges across all city-days. As in Equation~\eqref{regress1}, $X_{ct}$ includes eight weather variables and their squares, and $D_{ct}$ denotes city-by-month fixed effects. The AQI slope is $\beta$ when $H_{ct}=0$ and $\beta+\delta$ when $H_{ct}=1$. We test $H_0:\delta=0$ against $H_1:\delta\ne0$ using a two-sided $t$ test with standard errors clustered by city (1,444 city-days, four cities, three degrees of freedom). All nine 95\% confidence intervals for the slope differences include zero.

\begin{figure}[!ht]
    \centering
    \includegraphics[width=0.97\linewidth]{Plots/model_E.pdf}
    \caption{Differences in AQI slopes for negative word use under Model~E. Triangles show the estimated slope differences ($\hat{\delta}$), and horizontal lines show their 95\% confidence intervals.}
    \label{fig:modelE}
\end{figure}
"""


def edit_figures(text):
    first_panel = "\\begin{subfigure}[b]{0.55\\textwidth}\n\t\t\\includegraphics[width=\\textwidth]{Plots/New_bar/TNW_day}"
    if text.count(first_panel) != 1:
        raise ValueError("Figure 1 first panel differs from the submitted layout")
    text = text.replace(first_panel, first_panel.replace("0.55", "0.49"))
    panel_b = re.compile(r"(?m)^\t\\par\\smallskip\n\t\\begin\{subfigure\}\[b\]\{0.49\\textwidth\}\n"
                         r"\t\t\\includegraphics\[width=\\textwidth\]\{Plots/New_bar/NWSO_day\}\n"
                         r"\t\t\\caption\{Self-oriented negative words\}\n"
                         r"\t\t\\label\{fig:bar13\}\n\t\\end\{subfigure\}")
    text, n = panel_b.subn(lambda _: "\t" + r"\hfill%", text)
    if n != 1 or text.count("shown in the three charts") != 1:
        raise ValueError("Figure 1 differs from the submitted layout")
    text = text.replace("shown in the three charts", "shown in the two charts")
    anchor = "\\label{fig:bar2}\n\\end{figure}"
    if text.count(anchor) != 1:
        raise ValueError("Figure 2 insertion point changed")
    text = text.replace(anchor, anchor + "\n" + MODEL_E_FIGURE)
    # Queue the mediation float before its callout so it stays below Table 6 on page 15.
    callout = text.index("In addition to the regression analyses, we conduct mediation")
    label = text.index(r"\label{fig:med}", callout)
    start = text.rindex(r"\begin{figure}[!ht]", callout, label)
    end = text.index(r"\end{figure}", label) + len(r"\end{figure}")
    figure = text[start:end].replace("[!ht]", "[!b]", 1)
    return text[:callout] + figure + "\n\n" + text[callout:start] + text[end:]


def render_source(stage, name):
    original = (HERE / "source" / (FILENAMES[name] + ".tex")).read_text(encoding="utf-8-sig")
    appendix = name == "appendix"
    revised = update_prose(original, appendix)
    revised = update_observational(revised, appendix)
    revised = update_experiment(revised, appendix)
    if not appendix:
        revised = edit_figures(revised)
    if revised.count(r"\begin{table}") != original.count(r"\begin{table}"):
        raise ValueError(f"Unexpected table count: {name}")
    (stage / (name + ".tex")).write_text(revised, encoding="utf-8")


def main():
    target = OUTPUT / "paper_original"
    with tempfile.TemporaryDirectory(prefix=".original-", dir=OUTPUT) as tmp:
        stage = Path(tmp)
        shutil.copytree(ROOT / "paper" / "static", stage, dirs_exist_ok=True)
        shutil.copytree(HERE / "source" / "Plots", stage / "Plots", dirs_exist_ok=True,
                        ignore=shutil.ignore_patterns("Mediation"))
        # Figures 5 and S9 use the log-outcome estimates in the original panel frames.
        mediation = stage / "Plots" / "Mediation"
        mediation.mkdir(exist_ok=True)
        for category in ("PWSO", "PWOO", "NWSO", "NWOO"):
            for suffix in ("", "_control"):
                panel = f"{category}{suffix}.png"
                shutil.copy2(OUTPUT / "original_layout_results" / "Mediation" / panel, mediation / panel)
        shutil.copy2(OUTPUT / "original_layout_results" / "model_E.pdf", stage / "Plots")
        for name in FILENAMES:
            render_source(stage, name)
            compile_document(stage, name)
        target.mkdir(exist_ok=True)
        for path in stage.iterdir():
            if path.suffix in (".cls", ".sty", ".ldf", ".tex", ".pdf"):
                shutil.copy2(path, target / path.name)
        shutil.copytree(stage / "Plots", target / "Plots", dirs_exist_ok=True)
    print(f"Submitted layout: {target}")


if __name__ == "__main__":
    main()
