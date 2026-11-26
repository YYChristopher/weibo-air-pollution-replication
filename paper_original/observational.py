"""Update statistics in the original submission tables while retaining their TeX layout."""

import csv
from pathlib import Path
import re


RESULTS = Path(__file__).resolve().parents[1] / "output" / "panel" / "panel_estimates.csv"
TABLE = re.compile(r"(?ms)^[ \t]*\\begin\{table\}.*?^[ \t]*\\end\{table\}")
TOTAL = ("TPW", "TNW")
ORIENTATION = ("PWSO", "PWOO", "NWSO", "NWOO")
POSTS = ("PWPW", "PWNW")
# First tuple corresponds to the first header; the second to the next header.
PANELS = {
    "1": [("linear", TOTAL), ("linear", ORIENTATION)],
    "2": [("bands", TOTAL), ("bands", ORIENTATION)],
    "3": [("linear", POSTS), ("bands", POSTS)],
    "4": [("discussion", TOTAL), ("discussion", ORIENTATION)],
    "S2": [("linear", TOTAL)], "S3": [("linear", ORIENTATION)],
    "S4": [("bands", TOTAL)], "S5": [("bands", ORIENTATION)],
    "S6": [(("linear", "linear", "bands", "bands"), POSTS + POSTS)],
    "S7": [("pollutant", ("PWPW", "TPW", "PWNW", "TNW")), ("pollutant", ORIENTATION)],
    "S8": [("discussion", TOTAL)], "S9": [("discussion", ORIENTATION)],
}
WEATHER = dict(zip(
    "TempMax TempMin DayRain NightRain CloudDay CloudNight DayWindSpeed NightWindSpeed".split(),
    "temp_max temp_min day_rain night_rain cloud_day cloud_night day_wind_speed night_wind_speed".split(),
))
TERMS = {**WEATHER, **{key + "Sq": value + "_Sq" for key, value in WEATHER.items()},
         "AQI": "AQI", "Pollution discussions": "total_comment", "PM2.5": "PM2_5",
         "PM10": "PM10", "$NO_{2}$": "NO2", "$SO_{2}$": "SO2", "$O_{3}$": "O3", "CO": "CO"}
LOWER_BOUNDS = (0, 50, 100, 150, 200, 300)
NUMBER = re.compile(r"-?\$?-?\d+\.(?P<decimals>\d+)(?:\^\{\*+\})?\$?")
END = re.compile(r"\\\\[ \t]*(?:%[^\r\n]*)?(?:\r?\n)?$")


def term_from_heading(label):
    if label in TERMS:
        return TERMS[label]
    if label.startswith(("AQI (", "$AQI")):
        lower = int(re.search(r"\d+", label)[0])
        return "band::" + str(1 + LOWER_BOUNDS.index(lower))
    raise ValueError(f"Unknown observational table row: {label!r}")


def numeric_cell(cell, value, field, p_value=None):
    """Touch the signed number and its stars only; keep multi-column wrappers and spaces."""
    matches = list(NUMBER.finditer(cell))
    if len(matches) != 1:
        raise ValueError(f"Expected one decimal value in {cell!r}")
    match, = matches
    old = match[0]
    stars = ""
    if field == "estimate" and p_value is not None:
        stars = "***" if p_value < .001 else "**" if p_value < .01 else "*" if p_value < .05 else ""
    precision = len(match["decimals"])
    value_text = f"{float(value):.{precision}f}"
    if "$" in old or stars:
        # Both placements of the minus sign occur in the submitted TeX.
        outside = old.startswith("-$") and value_text.startswith("-")
        if outside:
            value_text = value_text[1:]
        exponent = "^{" + stars + "}" if stars else ""
        value_text = ("-" if outside else "") + "$" + value_text + exponent + "$"
    return cell[:match.start()] + value_text + cell[match.end():]


def fill_table(table, table_id, estimates, models):
    panels = PANELS[table_id]
    panel_number = -1
    previous_term = None
    output = []
    for line in table.splitlines(keepends=True):
        if line.lstrip().startswith("%") or "&" not in line:
            output.append(line)
            continue
        end = END.search(line)
        if not end:
            raise ValueError(f"Unexpected row ending in {table_id}: {line!r}")
        cells = line[:end.start()].split("&")
        label = cells[0].strip()
        if label.startswith(r"\multicolumn") and "Variable" in label:
            panel_number += 1
            spec, outcomes = panels[panel_number]
            specs = [spec] * len(outcomes) if isinstance(spec, str) else spec
            previous_term = None
            output.append(line)
            continue
        if label in (r"City$*$Month", r"Month $*$ City", "Cluster Level", "Day of Week", "City Month"):
            output.append(line)
            continue
        field = "n" if label == "Observations" else "adj_r2" if label.startswith("Adjusted") else "se" if not label else "estimate"
        if field == "estimate":
            previous_term = term_from_heading(label)
        if field == "se" and previous_term is None:
            raise ValueError(f"Unpaired standard error in {table_id}")
        # Main Table 3 has alternating data and blank spacing columns.
        positions = [i for i, cell in enumerate(cells) if i and cell.strip()]
        if len(positions) != len(outcomes):
            raise ValueError(f"{table_id}, row {label!r}: expected {len(outcomes)} model columns")
        for position, spec, outcome in zip(positions, specs, outcomes):
            cell = cells[position]
            if field == "n":
                # S7 shares the sample across its six independently fitted exposures.
                model = models["PM2_5" if spec == "pollutant" else spec, outcome]
                if cell.strip() != model["n"]:
                    raise ValueError(f"{table_id}: unexpected observation count {cell!r}")
                continue
            if field == "adj_r2":
                cells[position] = numeric_cell(cell, models[spec, outcome][field], field)
                continue
            term = previous_term
            if spec == "pollutant":
                spec = term
            if spec == "bands" and term == "band::1":
                # The base level has a normalized zero difference and no estimated SE.
                if field == "estimate":
                    cells[position] = numeric_cell(cell, 0, field)
                elif cell.strip() != r"\textendash":
                    if not re.search(r"\(\d+\.\d{3}\)", cell):
                        raise ValueError("Unexpected reference-band standard-error cell")
                    cells[position] = re.sub(r"\(\d+\.\d{3}\)", lambda _: r"\textendash", cell)
                continue
            if (spec, outcome, term) not in estimates:
                if table_id != "S6" or cell.strip() != r"\textendash":
                    raise ValueError(f"{table_id}: no result for {spec}, {outcome}, {term}")
                continue
            item = estimates[spec, outcome, term]
            cells[position] = numeric_cell(cell, item[field], field, float(item["p"]))
        output.append("&".join(cells) + end[0])
    if panel_number + 1 != len(panels):
        raise ValueError(f"Incomplete panels in {table_id}")
    return "".join(output)


def update_observational(text, appendix: bool):
    """Replace the displayed results of Tables 1–4 or S2–S9 in the submitted source."""
    with RESULTS.open(encoding="utf-8-sig", newline="") as file:
        records = list(csv.DictReader(file))
    estimates = {(r["spec"], r["outcome"], r["term"]): r for r in records}
    if len(estimates) != len(records):
        raise ValueError("Duplicate coefficient keys in panel_estimates.csv")
    models = {(r["spec"], r["outcome"]): r for r in records}
    # Source order is unambiguous even for the duplicate labels in the old appendix.
    tables = list(TABLE.finditer(text))
    ids = (list(range(2, 10)) if appendix else list(range(1, 5)))
    for n in reversed(ids):
        tab = tables[n - 1]
        table_id = ("S" if appendix else "") + str(n)
        text = text[:tab.start()] + fill_table(tab[0], table_id, estimates, models) + text[tab.end():]
    return text
