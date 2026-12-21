"""Check the correspondence between the model, public statements and guides."""

import json
import re
import subprocess
import sys
from pathlib import Path
from urllib.parse import unquote, urlsplit


def same(label, found, expected):
    if found != expected:
        raise SystemExit(f"{label} mismatch\nFound {found!r}\nExpected {expected!r}")


def definitions(source):
    block = source.split("namespace Cubic\n", 1)[1].split("end Delay", 1)[0]
    return [line for line in block.splitlines() if line.strip()]


def statements(source):
    body = source.split("namespace CubicClaim\n", 1)[1].split("end CubicClaim", 1)[0]
    return re.findall(
        r"^theorem (\w+)(.*?) :=(?: by sorry|\n)", body, re.MULTILINE | re.DOTALL
    )


def check_proofs():
    root = Path("Palomar")
    cfg = json.loads((root / "comparator.json").read_text())
    for role in ("Challenge", "Solution"):
        same(role, cfg[role.lower() + "_module"], f"Palomar.{role}")
    challenge = (root / "Challenge.lean").read_text()
    solution = (root / "Solution.lean").read_text()
    same(
        "Model",
        definitions(challenge),
        definitions(Path("Cubic/Model.lean").read_text()),
    )
    goals = statements(challenge)
    same("Signatures", statements(solution), goals)
    names = [f"CubicClaim.{name}" for name, _ in goals]
    same("Comparator", cfg["theorem_names"], names)
    same("Challenge placeholders", challenge.count("by sorry"), len(names))
    meta = (root / "formalization.yaml").read_text()
    same("Alignment", re.findall(r"^ +lean: (\S+)$", meta, re.MULTILINE), names)
    same(
        "Modules",
        re.findall(r"^ +module: (\S+)$", meta, re.MULTILINE),
        ["Palomar.Solution"] * len(names),
    )
    same(
        "Status",
        re.findall(r"^ +status: (\S+)$", meta.split("alignment:")[1], re.MULTILINE),
        ["proved"] * len(names),
    )
    audit = Path("scripts/Audit.lean").read_text()
    modules = {".".join(p.with_suffix("").parts) for p in Path("Cubic").rglob("*.lean")}
    same(
        "Audit imports",
        set(re.findall(r"^import all (\S+)$", audit, re.MULTILINE)),
        modules | {"Cubic", "Palomar.Solution"},
    )
    for name, _ in goals:
        if f"`{name}`" not in Path("README.md").read_text():
            raise SystemExit(f"Missing README result {name}")


def check_tables():
    """Compare the peak and delay tables with the integer scan and the manuscript."""
    results = Path("docs/results.md").read_text().splitlines()
    sections = Path("docs/paper/sections")
    peaks, delays = [], []
    for line in Path("scripts/expected-families.txt").read_text().splitlines():
        if line.startswith("delay "):
            r, d, lo, hi, count, last, end, first = map(int, line.split()[1:])
            delays.append([r, d, lo, hi, first, last, end])
        elif line.startswith("witness "):
            continue
        else:
            r, cap, lo, hi, count, t, gap, left, right = map(int, line.split())
            peaks.append([r, cap, lo, hi, count, t, left, right, gap])
        same(f"Range at {r} ms", hi - lo + 1, count)

    def numbers(row):
        return list(map(int, re.findall(r"\d+", row)))

    rows = [numbers(row) for row in results if re.match(r"^\| \d+ \|", row)]
    same("Peak and delay tables", rows, peaks + delays)
    for section, expected in (("peaks", peaks), ("delays", delays)):
        tex = (sections / f"{section}.tex").read_text()
        actual = [numbers(row) for row in tex.splitlines() if re.match(r"^\d+&", row)]
        same(section, actual, expected)

    feedback = (sections / "feedback.tex").read_text()
    output = Path("scripts/expected-replay.txt").read_text()
    bounds = {}
    for row in output.splitlines():
        if row.startswith("ACK search "):
            r, p, states, low, high = numbers(row)
            bounds[r, p] = (low, high, states)
    manuscript = {}
    for row in feedback.splitlines():
        if re.match(r"^\d+&", row):
            r, p, _, low, high, states = numbers(row)
            manuscript[r, p] = (low, high, states)
    same("Mixed ACK extrema", manuscript, bounds)


def check_docs():
    for file in [Path("README.md"), *Path("docs").rglob("*.md")]:
        for link in re.findall(r"\]\(([^)\s]+)\)", file.read_text()):
            url = urlsplit(link)
            if url.scheme:
                continue
            path = file.parent / unquote(url.path) if url.path else file
            if not path.exists():
                raise SystemExit(f"Broken link {link} in {file}")
            if url.fragment and path.suffix == ".md":
                headings = re.findall(r"^#+ (.+)$", path.read_text(), re.MULTILINE)
                anchors = {
                    re.sub(r"[^\w -]", "", h.lower()).replace(" ", "-")
                    for h in headings
                }
                if url.fragment not in anchors:
                    raise SystemExit(f"Missing heading {link} in {file}")
    figure = subprocess.check_output([sys.executable, "scripts/figure.py"])
    if figure != Path("docs/figures/windows.svg").read_bytes():
        raise SystemExit("Figure differs from scripts/figure.py")


if __name__ == "__main__":
    check_proofs()
    check_tables()
    check_docs()
    print("Model, statements, audit coverage and documentation agree.")
