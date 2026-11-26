"""Check the published TeX, figures and numerical results after running run_all.R."""

import argparse
import csv
import hashlib
import math
import re
import shutil
import subprocess
import sys
from collections import Counter, defaultdict
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
OUTPUT = ROOT / "output"
CATEGORIES = ("PWSO", "PWOO", "NWSO", "NWOO")
BANDS = ("$(50,100]$", "$(100,150]$", "$(150,200]$", "$(200,300]$", "$>300$")


def require(condition, message):
    if not condition:
        raise ValueError(message)


def close(actual, expected, name, tolerance=1e-9):
    require(math.isclose(float(actual), expected, abs_tol=tolerance, rel_tol=1e-8),
            f"{name}: expected {expected}, got {actual}")


def rows(path):
    with (OUTPUT / path).open(encoding="utf-8-sig", newline="") as infile:
        return list(csv.DictReader(infile))


def index(items, *fields):
    indexed = {tuple(row[key] for key in fields): row for row in items}
    require(len(indexed) == len(items), f"Duplicate key in {fields}")
    return indexed


def read(path):
    return path.read_text(encoding="utf-8-sig")


def check_inputs():
    corpus = {r["measure"]: float(r["value"]) for r in rows("validation/corpus.csv")}
    for key, value in {"cities": 4, "city_days": 1444, "unique_dates": 361,
                       "total_posts": 253407, "total_affective_words": 591609}.items():
        close(corpus[key], value, key)
    audits = rows("validation/reported_agreement.csv")
    require({r["method"] for r in audits} == {"valence", "orientation"}, "Annotation audits")
    for r in audits:
        p = 1 - int(r["ambiguous"]) / int(r["words_reviewed"])
        margin = 1.95996398454 * math.sqrt(p * (1 - p) / int(r["words_reviewed"]))
        for field, value in (("agreement", p), ("lower95", p - margin), ("upper95", p + margin)):
            close(r[field], value, f"Aggregate audit {r['method']} {field}")


def check_document(paper, name, fragments):
    tex = read(paper / f"{name}.tex")
    is_main = name == "manuscript"
    table_ids = ([str(i) for i in range(1, 7)] if is_main
                 else [f"S{i}" for i in range(1, 16)])
    figure_ids = ([str(i) for i in range(1, 5)] if is_main
                  else [f"S{i}" for i in range(1, 10)])
    tables = re.findall(r"\\begin\{table\}.*?\\end\{table\}", tex, re.S)
    require(len(tables) == len(table_ids) and "@@" not in tex, f"{name}: table count or placeholder")
    for table_id, table in zip(table_ids, tables):
        require(len(re.findall(r"\\label\{[^}]+\}", table)) == 1, f"Table {table_id}: label")
        if table_id == "S1":
            require(r"\label{TAB:exam}" in table, "Table S1: examples")
        else:
            require(fragments[table_id].strip() == table, f"Table {table_id}: generated/final TeX mismatch")
    require(tex.count(r"\begin{figure}") == len(figure_ids), f"{name}: figure count")
    labels = re.findall(r"\\label\{([^}]+)\}", tex)
    require(len(set(labels)) == len(labels), f"{name}: duplicate labels")
    for reference in re.findall(r"\\(?:ref|eqref)\{([^}]+)\}", tex):
        require(reference in labels, f"{name}: undefined reference {reference}")
    pdf = paper / f"{name}.pdf"
    with pdf.open("rb") as infile:
        require(infile.read(5) == b"%PDF-", f"{name}: invalid PDF")
    extractor = shutil.which("pdftotext")
    if extractor:
        rendered = subprocess.check_output([extractor, "-layout", "-enc", "UTF-8", str(pdf), "-"])
        rendered = rendered.decode("utf-8")
        punctuation = r"\." if is_main else ":"
        for kind, expected in (("Table", table_ids), ("Figure", figure_ids)):
            found = re.findall(rf"^\s*{kind}\s+(S?\d+){punctuation}\s+", rendered, re.M)
            require(set(found) == set(expected), f"{name} PDF: {kind} captions {found}")
        require("??" not in rendered, f"{name}: unresolved cross-reference in PDF")
    else:
        print(f"pdftotext unavailable; skipped rendered caption check for {name}.")
    return tex


def check_assets(paper, tex):
    expected = {Path("Plots/observational") / p.name: p for p in
                (OUTPUT / "figures").glob("figure*.pdf")}
    # The reformatted submission uses the historical seven-day calendar panel.
    legacy_calendar = OUTPUT / "figures/legacy/figure1.pdf"
    if legacy_calendar.is_file():
        expected[Path("Plots/observational/figure1.pdf")] = legacy_calendar
    expected.update({Path("Plots/ExperimentRevision") / p.name: p for p in
                     (OUTPUT / "experiment/plots").glob("*.pdf")})
    static = ROOT / "paper/static"
    expected.update({p.relative_to(static): p for p in (static / "Plots").rglob("*.png")})
    cited = set()
    for ref in re.findall(r"\\includegraphics(?:\[[^\]]*\])?\{([^}]+)\}", tex):
        path = Path(ref)
        if not path.suffix:
            path = path.with_suffix(".png")
        cited.add(path)
    require(len(cited) == 23 and cited == set(expected),
            f"Figures or stimuli missing/extra: {sorted(cited ^ set(expected))}")
    for asset, source in expected.items():
        require(hashlib.sha256((paper / asset).read_bytes()).digest() ==
                hashlib.sha256(source.read_bytes()).digest(), f"Staged asset differs: {asset}")


def check_coefficients(table, row_label, records, decimals=4, block=0):
    lines = [line for line in table.splitlines() if line.startswith(row_label + " &")]
    require(block < len(lines), f"Missing table row {row_label} (block {block})")
    cells = [cell for cell in lines[block].split(" & ")[1:] if r"\textemdash" not in cell]
    require(len(cells) == len(records), f"{row_label}: unexpected number of coefficients")
    for cell, r in zip(cells, records):
        expected = f"{float(r['estimate']):.{decimals}f}"
        p = float(r["p"])
        stars = sum(p < threshold for threshold in (0.05, 0.01, 0.001))
        signed = re.search(r"\$\{?(-?\d+\.\d+)\}?(?:\^\{(\*+)\})?\$", cell)
        require(signed and signed[1] == expected and len(signed[2] or "") == stars,
                f"{row_label}: {r.get('outcome', r.get('category'))} expected {expected}, {stars} star(s): {cell}")


def check_panel(tables, main, appendix):
    terms = index(rows("panel/panel_estimates.csv"), "spec", "outcome", "term")
    for group, spec in [("1", "linear"), ("4", "discussion")]:
        for block, outcomes in enumerate([("TPW", "TNW"), CATEGORIES]):
            check_coefficients(tables[group], "AQI", [terms[spec, x, "AQI"] for x in outcomes], block=block)
    close(terms["linear", "NWOO", "AQI"]["estimate"], 0.00249365851, "Baseline NWOO")
    for i, label in enumerate(BANDS, 2):
        stratified = [terms["bands", x, f"band::{i}"] for x in CATEGORIES]
        totals = [terms["bands", x, f"band::{i}"] for x in ("TPW", "TNW")]
        robustness = [terms["bands", x, f"band::{i}"] for x in ("PWPW", "PWNW")]
        close(stratified[-1]["estimate"], (0.142637, 0.231088, 0.383947, 0.511996, 0.566119)[i-2],
              f"NWOO band {i}", 0.00000051)
        for table_id, records, block in [("2", totals, 0), ("2", stratified, 1), ("S4", totals, 0),
                                         ("S5", stratified, 0), ("3", robustness, 0), ("S6", robustness, 0)]:
            check_coefficients(tables[table_id], label, records, block=block)
    for block, outcomes in enumerate([("PWPW", "TPW", "PWNW", "TNW"), CATEGORIES]):
        check_coefficients(tables["S7"], "NO$_2$", [terms["NO2", x, "NO2"] for x in outcomes], block=block)
    counts = Counter()
    for r in rows("panel/band_counts_by_city.csv"):
        counts[r["band"]] += int(r["city_days"])
    require(sorted(counts.values()) == [5, 20, 41, 135, 567, 676], "Band sample sizes")
    paired = index(rows("panel/cross_equation.csv"), "reference", "comparison")["NWSO", "NWOO"]
    close(paired["p_clustered"], 0.00549966704, "NWOO minus NWSO paired p")
    require(all(f"{float(paired['p_clustered']):.4f}" in tex for tex in (main, appendix)),
            "Missing clustered cross-equation p in text")


def check_experiment(tables, main):
    sample, = rows("experiment/sample.csv")
    require([int(sample[k]) for k in ("participants", "males", "females")] == [815, 474, 341],
            "Participant counts")
    regs = index(rows("experiment/regressions.csv"), "panel", "category", "adjustment", "term")
    for key, conditional, adjustment in [("5", False, "unadjusted"), ("6", True, "unadjusted"),
                                         ("S13", False, "adjusted"), ("S14", True, "adjusted")]:
        for block, panel in enumerate(["conditional"] if conditional else ["words", "emotion"]):
            records = [regs[panel, x, adjustment, "PM25"] for x in CATEGORIES]
            check_coefficients(tables[key], "Simulated PM$_{2.5}$", records, 6, block)
    word = regs["words", "NWOO", "unadjusted", "PM25"]
    close(word["estimate"], 0.0004875236259, "Table 5 NWOO words")
    close(word["p"], 0.01978237803, "Table 5 NWOO p")
    boots = index(rows("experiment/bootstrap.csv"), "category", "adjustment", "effect")
    for category in CATEGORIES:
        for adj in ("unadjusted", "adjusted"):
            indirect, direct, total = [boots[category, adj, effect] for effect in ("indirect", "direct", "total")]
            close(total["estimate"], float(indirect["estimate"]) + float(direct["estimate"]), "Effect sum")
            close(total["estimate"], float(regs["words", category, adj, "PM25"]["estimate"]), "Total regression")
    for effect in ("indirect", "direct", "total"):
        r = boots["NWOO", "unadjusted", effect]
        interval = f"[{float(r['lower']):.6f},{float(r['upper']):.6f}]"
        require(interval in main, f"NWOO {effect} bootstrap interval missing from main text")
    bal, = rows("experiment/balance_overall.csv")
    close(bal["age_p"], 0.1367529517, "Table S11 age balance")
    close(bal["gender_p"], 0.06030719116, "Table S11 gender balance")


def check_figures(table):
    groups = rows("figures/group_slopes.csv")
    differences = index(rows("figures/slope_differences.csv"), "outcome", "condition", "model")
    expected_groups = {(outcome, kind, str(code)) for outcome in ("TNW", "NWSO", "NWOO")
                       for kind, codes in (("day_of_week", range(1, 8)), ("Holidays", (0, 1)),
                                           ("comfortable", (0, 1))) for code in codes}
    require(set(index(groups, "outcome", "grouping", "group_code")) == expected_groups
            and len(differences) == 18, "Figure slope/contrast coverage")
    for r in groups + list(differences.values()):
        b, se = float(r["estimate"]), float(r["se"])
        require((int(r["df"]), int(r["n"])) == (3, 1444), "Figure sample or df")
        close(r["lower95"], b - 3.18244630528 * se, "t(3) lower CI")
        close(r["upper95"], b + 3.18244630528 * se, "t(3) upper CI")
        # For three df the two-tailed t probability has a closed form.
        x = abs(b / se) / math.sqrt(3)
        close(r["p"], 1 - 2 / math.pi * (math.atan(x) + x / (1 + x*x)), "Two-sided t(3) p")
    seen = []
    for row in table.splitlines():
        if not any(f" & {condition} &" in row for condition in ("Weekend", "Holiday", "Temperature")):
            continue
        cells = row.removesuffix(r" \\").strip().split("&")
        if cells[0].strip():
            outcome = cells[0].strip()
        condition = {"Weekend": "weekend", "Holiday": "Holidays", "Temperature": "comfortable"}[cells[1].strip()]
        for model, offset in (("F", 2), ("E", 5)):
            r = differences[outcome, condition, model]
            seen.append((outcome, condition, model))
            close(r["estimate"], float(r["slope_group1"]) - float(r["slope_group0"]), "Signed contrast")
            close(cells[offset].strip(" $"), float(r["estimate"]), "Table S15 estimate", 0.000000501)
            ci = f"[{float(r['lower95']):.6f},\\,{float(r['upper95']):.6f}]"
            require(ci in cells[offset+1], f"S15 {outcome}/{condition}/{model} CI")
            printed_p = cells[offset+2].strip(" $")
            require(float(printed_p) == float(f"{float(r['p']):.3g}"), f"S15 {outcome}/{condition}/{model} p")
    require(len(seen) == 18 and set(seen) == set(differences), "Missing/repeated contrasts in Table S15")
    significant = Counter(model for (_, _, model), r in differences.items() if float(r["p"]) < 0.05)
    require(significant == {"F": 7}, "Exploratory F/E contrast result")
    points = rows("figures/figureS2_points.csv")
    cells = defaultdict(list)
    for r in points:
        cells[r["city"], r["date"][:7]].append(float(r["residual_AQI"]))
    require(len(points) == 1444 and len(cells) == 48, "Figure S2 sample")
    for group in cells.values():
        close(sum(group) / len(group), 0, "Figure S2 residual cell mean")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("paper_dir", type=Path, nargs="?", default=OUTPUT / "paper")
    paper = parser.parse_args().paper_dir.resolve()
    fragments = {p.stem[5:]: read(p) for module in ("panel", "experiment", "figures")
                 for p in (OUTPUT / module).glob("table*.tex")}
    manuscript = check_document(paper, "manuscript", fragments)
    appendix = check_document(paper, "appendix", fragments)
    check_assets(paper, manuscript + appendix)
    check_panel(fragments, manuscript, appendix)
    check_experiment(fragments, manuscript)
    check_figures(fragments["S15"])
    check_inputs()
    print(f"Release verified: {paper}")
    print("21 tables, 13 figures, 23 cited assets, panel and experiment checkpoints, "
          "33 subgroup slopes, 18 contrasts and corpus/audit summaries.")


if __name__ == "__main__":
    try:
        main()
    except (OSError, KeyError, ValueError, subprocess.CalledProcessError) as exc:
        sys.exit(f"Release check failed: {exc}")
