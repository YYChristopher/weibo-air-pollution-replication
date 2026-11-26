"""Format full-precision model results where the two manuscript templates cite them."""

import csv
import re
from functools import lru_cache
from pathlib import Path


OUTPUT = Path(__file__).resolve().parents[1] / "output"
SOURCES = {
    "panel": ("panel/panel_estimates.csv", ("spec", "outcome", "term")),
    "effects": ("panel/effect_sizes.csv", ("outcome", "increment")),
    "cross": ("panel/cross_equation.csv", ("reference", "comparison")),
    "corpus": ("validation/corpus.csv", ("measure",)),
    "group": ("figures/group_slopes.csv", ("outcome", "grouping", "group_code")),
    "contrast": ("figures/slope_differences.csv", ("outcome", "condition", "model")),
    "experiment": ("experiment/regressions.csv", ("category", "adjustment", "panel", "term")),
    "bootstrap": ("experiment/bootstrap.csv", ("category", "adjustment", "effect")),
    "balance": ("experiment/balance_overall.csv", ()),
}


@lru_cache(maxsize=None)
def results(source):
    path, fields = SOURCES[source]
    with (OUTPUT / path).open(encoding="utf-8-sig", newline="") as handle:
        records = list(csv.DictReader(handle))
    if source == "effects":
        for row in records:
            row["increment"] = "one" if float(row["delta_aqi"]) == 1 else "sd"
    index = {tuple(row[k] for k in fields): row for row in records}
    if len(index) != len(records):
        raise ValueError(f"Duplicate key in {path}")
    return index


def expand_values(text):
    """Each token names a CSV, its row key, a numeric column and a Python format."""
    def formatted(match):
        source, *keys, column, precision = match[1].split("|")
        try:
            value = results(source)[tuple(keys)][column]
        except KeyError as error:
            raise ValueError(f"Unknown result {match[0]}") from error
        return format(float(value), precision)

    expanded = re.sub(r"@@([^@\n]+)@@", formatted, text)
    if "@@" in expanded:
        raise ValueError("Unclosed result token in manuscript template")
    return expanded
