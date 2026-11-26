"""Update statistical values in the submitted TeX prose using regenerated estimates."""

import csv
from pathlib import Path


OUTPUT = Path(__file__).resolve().parents[1] / "output"


def records(filename):
    with (OUTPUT / filename).open(encoding="utf-8-sig", newline="") as handle:
        return list(csv.DictReader(handle))


def row_matching(rows, **conditions):
    matches = [row for row in rows if all(row[key] == val for key, val in conditions.items())]
    if len(matches) != 1:
        raise ValueError(f"Expected one result for {conditions}, found {len(matches)}")
    return matches[0]


def update_prose(text, appendix: bool) -> str:
    # Paragraph prefixes exclude archived/commented drafts, formulas and captions.
    lines = text.splitlines(keepends=True)

    def change(prefix, old, new, occurrences=1):
        candidates = [i for i, line in enumerate(lines) if line.startswith(prefix)]
        if len(candidates) != 1 or lines[candidates[0]].count(old) != occurrences:
            raise ValueError(f"Original prose not identified for {old!r} in {prefix!r}")
        i = candidates[0]
        lines[i] = lines[i].replace(old, new)

    if appendix:
        age_min = min(float(r["age_p"]) for r in records("experiment/balance_pairs.csv"))
        if not 0.05 < age_min <= 0.5:
            raise ValueError("Recheck the reported lower bound for the Tukey-adjusted p values.")
        change("The boxplots of participant ages", "all  adjusted $p$s $>0.5$",
               "all  adjusted $p$s $>0.05$")
        return "".join(lines)

    sizes = records("panel/effect_sizes.csv")
    def percent(outcome, one_sd=False):
        rows = [r for r in sizes if (float(r["delta_aqi"]) != 1) == one_sd]
        val = row_matching(rows, outcome=outcome)["percent_change_in_one_plus_rate"]
        return f"{float(val):.2f}"

    for prefix in ("The monitoring of public response", "By combining a large-scale Weibo"):
        change(prefix, r"0.2\%", percent("NWOO") + r"\%")
    for prefix in ("The main results for the estimation Equation",
                   "{We note that the estimated effect size", "Our analyses yield"):
        change(prefix, r"0.2\%", percent("TNW") + r"\%")
    change("In our sample, the standard deviation", r"8.33\%", percent("TNW", one_sd=True) + r"\%",
           occurrences=2)
    for old, outcome in (("0.1", "NWSO"), ("0.2", "NWOO")):
        change("More specific results in the lower panel", old + r"\%", percent(outcome) + r"\%")

    audit = row_matching(records("validation/reported_agreement.csv"), method="orientation")
    change("{To validate the classification results", r"92.36\%", f"{100 * float(audit['upper95']):.2f}" + r"\%")

    panel = records("panel/panel_estimates.csv")
    # The old "above 200" pooled two bands which now have distinct estimates,
    # and (200,300] is not significant. The highest individual band is >300.
    mid, upper, high = [row_matching(panel, spec="bands", outcome="TNW", term=f"band::{j}")
                        for j in (3, 5, 6)]
    if not float(mid["p"]) < .05 < float(upper["p"]) or float(high["p"]) >= .05:
        raise ValueError("The two contrasts cited in the original sentence need rechecking.")
    change("The main results for this nonlinear analysis", "between 100 and 150 ($0.002$), and when it exceeds 200 ($0.003$)",
           "between 100 and 150 ($%.3f$), and when it exceeds 300 ($%.3f$)" %
           (float(mid["estimate"]), float(high["estimate"])))

    regressions = records("experiment/regressions.csv")
    def coefficient(panel, category="NWOO", term="PM25"):
        return row_matching(regressions, panel=panel, category=category, adjustment="unadjusted", term=term)

    word = coefficient("words")
    change(r"The estimation results of Model (\ref{regress3})",
           "0.002, SE = 0.001, t = 2.686, p=0.007",
           f"{float(word['estimate']):.6f}, SE = {float(word['se']):.6f}, "
           f"t = {float(word['t']):.3f}, p={float(word['p']):.4f}")
    other_p = [float(coefficient("words", cat)["p"]) for cat in ("PWSO", "PWOO", "NWSO")]
    if not .05 < min(other_p) < .1:
        raise ValueError("Recheck the shared significance bound for the other three word outcomes.")
    change(r"The estimation results of Model (\ref{regress3})", "$p>0.1$", "$p>0.05$")

    direct, emotion = coefficient("conditional"), coefficient("conditional", term="emotion")
    for index, old, result, places in ((1, "0.001, p<0.05", direct, 6),
                                       (2, "0.148, p<0.01", emotion, 4)):
        change(r"The estimation results of Model (\ref{regress4})", rf"\beta_{index} = " + old,
               rf"\beta_{index} = " + f"{float(result['estimate']):.{places}f}, p={float(result['p']):.4f}")
    return "".join(lines)
