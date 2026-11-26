"""Build both articles with the regenerated tables and figures. Uses the Python standard library."""

import csv
import re
import shutil
import subprocess
import tempfile
from pathlib import Path


PAPER = Path(__file__).resolve().parent
OUTPUT = PAPER.parent / "output"
DOCUMENTS = ("manuscript", "appendix")


def table_sources():
    files = {}
    for module in ("panel", "experiment", "figures"):
        for path in (OUTPUT / module).glob("table*.tex"):
            if path.stem in files:
                raise ValueError(f"Duplicate table source: {path.stem}")
            files[path.stem] = path
    required = {f"table{i}" for i in range(1, 7)} | {f"tableS{i}" for i in range(2, 16)}
    if set(files) != required:
        raise ValueError(f"Missing or unexpected table sources: {sorted(required ^ set(files))}")
    return files


def expand_templates(stage):
    fragments = {key: path.read_text(encoding="utf-8-sig").strip()
                 for key, path in table_sources().items()}
    with (OUTPUT / "panel" / "cross_equation.csv").open(encoding="utf-8-sig", newline="") as handle:
        comparison = [row for row in csv.DictReader(handle)
                      if row["reference"] == "NWSO" and row["comparison"] == "NWOO"]
    if len(comparison) != 1:
        raise ValueError("Expected one clustered NWOO minus NWSO comparison")
    fragments["crossP"] = format(float(comparison[0]["p_clustered"]), ".4f")
    used = []
    for name in DOCUMENTS:
        template = (PAPER / f"{name}.template.tex").read_text(encoding="utf-8")
        used.extend(re.findall(r"@@(\w+)@@", template))
        tex = re.sub(r"@@(\w+)@@", lambda m: fragments[m[1]], template)
        if "@@" in tex:
            raise ValueError(f"Unexpanded marker in {name}")
        (stage / f"{name}.tex").write_text(tex, encoding="utf-8")
    for key in fragments:
        if used.count(key) != (2 if key == "crossP" else 1):
            raise ValueError(f"Incorrect number of uses for {key}: {used.count(key)}")


def compile_document(stage, name):
    cmd = ["xelatex", "-no-shell-escape", "-interaction=nonstopmode", "-halt-on-error",
           f"{name}.tex"]
    for run in range(1, 5):
        process = subprocess.run(cmd, cwd=stage, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        log = (stage / f"{name}.log").read_text(encoding="utf-8", errors="replace")
        if process.returncode:
            raise RuntimeError(f"XeLaTeX failed for {name}:\n" + log[-5000:])
        if run >= 2 and not re.search(r"Rerun to get|undefined references|undefined citations|"
                                      r"(?:Reference|Citation) .* undefined", log, re.I):
            break
    else:
        raise RuntimeError(f"Unresolved references in {name}.log")
    print(f"{name}.pdf compiled in {run} passes", flush=True)


def main():
    published = OUTPUT / "paper"
    OUTPUT.mkdir(exist_ok=True)
    with tempfile.TemporaryDirectory(dir=OUTPUT, prefix=".paper-") as directory:
        stage = Path(directory)
        shutil.copytree(PAPER / "static", stage, dirs_exist_ok=True)
        observational = stage / "Plots" / "observational"
        observational.mkdir()
        for name in ("figure1.pdf", "figure2.pdf", "figureS2.pdf"):
            shutil.copy2(OUTPUT / "figures" / name, observational / name)
        shutil.copytree(OUTPUT / "experiment" / "plots", stage / "Plots" / "ExperimentRevision")
        expand_templates(stage)
        for name in DOCUMENTS:
            compile_document(stage, name)
        published.mkdir(exist_ok=True)
        for path in stage.iterdir():
            if path.is_file() and path.suffix in {".tex", ".pdf", ".ldf", ".sty", ".cls"}:
                shutil.copy2(path, published / path.name)
        shutil.copytree(stage / "Plots", published / "Plots", dirs_exist_ok=True)


if __name__ == "__main__":
    main()
