"""Insert the recomputed experimental statistics into the submitted table layouts."""

import csv
import re
from collections import defaultdict
from pathlib import Path


EXPERIMENT = Path(__file__).resolve().parents[1] / "output" / "experiment"
CATEGORIES = ("PWSO", "PWOO", "NWSO", "NWOO")
TABLE = re.compile(r"^[ \t]*\\begin\{table\}.*?^[ \t]*\\end\{table\}", re.M | re.S)
NUMBER = r"[+-]?\d+(?:\.\d+)?"
CELL = re.compile(
    r"(\\thead\{)(\$?)(" + NUMBER + r")(?:\^\{\*{1,3}\})?(\$?)(\\\\\()("
    + NUMBER + r")(\)\})"
)
PLAIN = re.compile(r"(?P<before>^\s*)(" + NUMBER + r")(?P<after>\s*(?:\\\\)?\s*)$")


def records(filename):
    with (EXPERIMENT / filename).open(newline="", encoding="utf-8-sig") as source:
        return list(csv.DictReader(source))


def write_cells(line, values, *, models=False, precision=3):
    """Keep every column separator, heading, TeX command and original row ending."""
    first, *cells = line.split("&")
    if len(cells) < len(values):
        raise ValueError(f"Too few cells in {first}")
    for index, value in enumerate(values):
        cell = cells[index]
        if models:
            match = CELL.search(cell)
            if not match or match[2] != match[4] or len(CELL.findall(cell)) != 1:
                raise ValueError(f"Unexpected estimate cell: {cell}")
            p = float(value["p"])
            stars = "***" if p < .001 else "**" if p < .01 else "*" if p < .05 else ""
            math = match[2] or ("$" if stars else "")
            mark = "^{" + stars + "}" if stars else ""
            new = (match[1] + math + f"{float(value['estimate']):.{precision}f}" + mark
                   + math + match[5] + f"{float(value['se']):.{precision}f}" + match[7])
            cells[index] = cell[:match.start()] + new + cell[match.end():]
        else:
            match = PLAIN.fullmatch(cell)
            if not match:
                raise ValueError(f"Unexpected numerical cell: {cell}")
            cells[index] = match["before"] + value + match["after"]
    return "&".join([first, *cells])


def row_title(line):
    first = line.split("&", 1)[0].strip()
    head = re.fullmatch(r"\\multicolumn\{\d+\}\{c\}\{(.*)\}", first)
    return head[1].strip() if head else ""


def regression_table(block, fitted, adjustment, conditional):
    panels = ("conditional",) if conditional else ("words", "emotion")
    titles = {
        r"\thead{AQI level\\in image}": "PM25",
        r"\thead{Image $\mathrm{PM}_{2.5}$\\($\mu\mathrm{g}/\mathrm{m}^3$)}": "PM25",
        r"\thead{Corresponding \\emotional experiences}": "emotion",
        r"\thead{Corresponding rating\\$\log(1+\mathrm{rating})$}": "emotion",
        "Age": "age", "Gender": "gender", "Adjusted $R^{2}$": "adj_r2",
        "Observations": "n",
    }
    seen = defaultdict(int)
    lines = block.splitlines(keepends=True)
    for n, line in enumerate(lines):
        title = row_title(line)
        if title not in titles:
            continue
        term = titles[title]
        panel = panels[seen[term]]
        seen[term] += 1
        key = "PM25" if term in ("n", "adj_r2") else term
        rows = [fitted[panel, category, adjustment, key] for category in CATEGORIES]
        if term == "n":
            lines[n] = write_cells(line, [str(int(r["n"])) for r in rows])
        elif term == "adj_r2":
            lines[n] = write_cells(line, [f"{float(r['adj_r2']):.3f}" for r in rows])
        else:
            # The log-scale concentration slopes are about 0.0001; three places
            # would print valid estimates and standard errors as zero.
            lines[n] = write_cells(line, rows, models=True, precision=6 if term == "PM25" else 3)
    expected = {"PM25": len(panels), "adj_r2": len(panels), "n": 1}
    if conditional:
        expected["emotion"] = 1
    if adjustment == "adjusted":
        expected.update(age=len(panels), gender=len(panels))
    if seen != expected:
        raise ValueError(f"Original table row mapping changed: {dict(seen)} vs {expected}")
    return "".join(lines)


def descriptive_cells():
    variables = {"Number of positive words in the posts": "TPW",
                 "Number of negative words in the posts": "TNW"}
    for category, orientation in zip(CATEGORIES, ("self-oriented positive", "other-oriented positive",
                                                 "self-oriented negative", "other-oriented negative")):
        variables[f"Number of {orientation} words in the posts"] = category
        variables[f"Reported {orientation} emotional experience"] = f"{category}_rating"
    rows = {r[""]: r for r in records("descriptives.csv")}
    return {title: [r["n"], r["min"], r["max"], f"{float(r['mean']):.3f}", f"{float(r['sd']):.3f}"]
            for title, var in variables.items() for r in (rows[var],)}


def omnibus_cells():
    row, = records("balance_overall.csv")
    def fmt(field, places):
        return f"{float(row[field]):.{places}f}"
    return {
        "Age": [row["age_df"], fmt("age_ss", 0), fmt("age_ms", 1), fmt("age_F", 3), fmt("age_p", 3)],
        "Residuals": [row["age_residual_df"], fmt("age_residual_ss", 0), fmt("age_residual_ms", 1)],
        "Gender": [row["gender_df"], fmt("gender_chisq", 3), fmt("gender_p", 3)],
    }


def pairwise_cells():
    return {r["pair"].replace("-", " v.s. "): [f"{float(r['age_p']):.3f}", f"{float(r['gender_p']):.3f}"]
            for r in records("balance_pairs.csv")}


def summary_table(block, cells):
    seen = set()
    lines = block.splitlines(keepends=True)
    for i, line in enumerate(lines):
        title = row_title(line)
        if title in cells:
            if title in seen:
                raise ValueError(f"Duplicated row {title}")
            seen.add(title)
            lines[i] = write_cells(line, cells[title])
    if seen != cells.keys():
        raise ValueError(f"Missing table rows: {cells.keys() - seen}")
    return "".join(lines)


def update_experiment(text, appendix: bool) -> str:
    rows = records("regressions.csv")
    fitted = {(r["panel"], r["category"], r["adjustment"], r["term"]): r for r in rows}
    if len(fitted) != len(rows):
        raise ValueError("Duplicate experiment regression keys")
    summaries = {}
    if appendix:
        regressions = {"TAB:reg3-app": False, "TAB:reg3-app2": True}
        summaries = {"TAB:desc": descriptive_cells(), "TAB:ageANOVA": omnibus_cells(),
                     "TAB:ageTest": pairwise_cells()}
    else:
        regressions = {"TAB:reg1": False, "TAB:reg3": True}
    labels = set(regressions) | set(summaries)
    seen = set()
    def update(match):
        block = match[0]
        target = [label for label in labels if r"\label{" + label + "}" in block]
        if not target:
            return block
        if len(target) != 1 or target[0] in seen:
            raise ValueError(f"Ambiguous experiment table labels: {target}")
        label, = target
        seen.add(label)
        if label in summaries:
            return summary_table(block, summaries[label])
        return regression_table(block, fitted, "adjusted" if appendix else "unadjusted", regressions[label])
    updated = TABLE.sub(update, text)
    if seen != labels:
        raise ValueError(f"Missing experiment tables: {labels - seen}")
    return updated
