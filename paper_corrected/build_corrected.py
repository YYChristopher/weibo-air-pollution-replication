"""Build and verify the audit-corrected manuscript and appendix using the current estimates."""

from collections import Counter
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent
OUTPUT = ROOT / "output"
PREVIOUS = OUTPUT / "paper_original"
PLOTS = OUTPUT / "original_layout_results" / "corrected_plots"
sys.path.insert(0, str(ROOT))
from paper.build_paper import compile_document
from paper_original.experiment_tables import update_experiment
from paper_original.observational import update_observational
from paper_corrected.reported_values import expand_values

COUNTS = {"manuscript": (6, 5), "appendix": (14, 9)}
REDRAWN = {Path("New_bar", name + ".png") for name in ("TNW_day", "NWOO_day", "tempbar2")}
REDRAWN.add(Path("scatter/residual.png"))
REDRAWN.update(Path("Boxplot", name + "_violin.png") for name in ("PWSO", "PWOO", "NWSO", "NWOO"))


def active_tex(text):
    return re.sub(r"(?<!\\)%[^\n]*", "", text)


def render_source(stage, name):
    text = (HERE / f"{name}.template.tex").read_text(encoding="utf-8-sig")
    appendix = name == "appendix"
    text = update_experiment(update_observational(text, appendix), appendix)
    text = expand_values(text)
    active = active_tex(text)
    labels = Counter(re.findall(r"\\label\{([^}]+)\}", active))
    duplicates = [key for key, count in labels.items() if count > 1]
    missing = set(re.findall(r"\\(?:eqref|ref)\{([^}]+)\}", active)).difference(labels)
    if duplicates or missing or "@@" in text:
        raise ValueError(f"{name}: repeated labels {duplicates}, undefined references {sorted(missing)}, or unfilled values")
    counts = tuple(active.count(r"\begin{" + kind + "}") for kind in ("table", "figure"))
    if counts != COUNTS[name]:
        raise ValueError(f"{name}: expected {COUNTS[name]} (tables, figures), found {counts}")
    (stage / f"{name}.tex").write_text(text, encoding="utf-8")
    return re.findall(r"\\includegraphics(?:\[[^\]]*\])?\{([^}]+)\}", active)


def copy_figures(stage, names):
    used = set()
    for name in set(names):
        relative = Path(name).relative_to("Plots")
        if not relative.suffix:
            relative = relative.with_suffix(".png")
        source = PLOTS / relative if relative in REDRAWN else PREVIOUS / "Plots" / relative
        destination = stage / "Plots" / relative
        destination.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(source, destination)
        used.add(relative)
    if not REDRAWN <= used:
        raise ValueError(f"Corrected graphics missing from the manuscripts: {REDRAWN - used}")


def verify_pdf(stage, name):
    if name == "manuscript":
        aux = (stage / f"{name}.aux").read_text(encoding="utf-8")
        numbers = dict(re.findall(r"^\\newlabel\{([^}]+)\}\{\{([^{}]+)\}", aux, re.M))
        for expected, label in enumerate(("regress1", "regress2", "eq:modelE", "regress3",
                                          "regress-emo", "regress4"), 1):
            if numbers.get(label) != str(expected):
                raise ValueError(f"Expected equation {expected} at {label}, found {numbers.get(label)}")
        for expected, label in enumerate(("fig:bar1", "fig:bar2", "fig:modelE", "fig:violin", "fig:med"), 1):
            if numbers.get(label) != str(expected):
                raise ValueError(f"Expected figure {expected} at {label}, found {numbers.get(label)}")
    extractor = shutil.which("pdftotext")
    if extractor:
        pdf = subprocess.check_output([extractor, "-enc", "UTF-8", "-layout",
                                       str(stage / f"{name}.pdf"), "-"]).decode("utf-8")
        if "??" in pdf:
            raise ValueError(f"{name}: unresolved citation or reference in PDF")
        prefix = "S" if name == "appendix" else ""
        for kind, count in zip(("Table", "Figure"), COUNTS[name]):
            captions = re.findall(rf"^\s*{kind}\s+({prefix}\d+)[.:]\s+", pdf, re.M)
            expected = [f"{prefix}{i}" for i in range(1, count + 1)]
            if Counter(captions) != Counter(expected):
                raise ValueError(f"{name}: rendered {kind} captions {captions}, expected {expected}")


def main():
    target = OUTPUT / "paper_corrected"
    with tempfile.TemporaryDirectory(prefix=".corrected-", dir=OUTPUT) as scratch:
        scratch = Path(scratch)
        stage = scratch / "work"
        stage.mkdir()
        for name in ("wlscirep.cls", "jabbrv.sty", "jabbrv-ltwa-all.ldf", "jabbrv-ltwa-en.ldf"):
            shutil.copy2(PREVIOUS / name, stage / name)
        figures = []
        for name in COUNTS:
            figures.extend(render_source(stage, name))
        copy_figures(stage, figures)
        for name in COUNTS:
            compile_document(stage, name)
            verify_pdf(stage, name)
        ready = scratch / "publish"
        ready.mkdir()
        for path in stage.iterdir():
            if path.suffix in {".tex", ".pdf", ".cls", ".sty", ".ldf"} or path.name == "Plots":
                path.replace(ready / path.name)
        previous = scratch / "previous"
        if target.exists():
            target.replace(previous)
        try:
            ready.replace(target)
        except OSError:
            if previous.exists():
                previous.replace(target)
            raise
    print(f"Verified corrected manuscript and appendix: {target}")


if __name__ == "__main__":
    main()
