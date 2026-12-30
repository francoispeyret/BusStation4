"""Tableau Markdown des temps de génération par tronçon."""
import json
import statistics
import sys
from pathlib import Path


def fr(value, digits=2):
    return f"{value:.{digits}f}".replace(".", ",")


def summary(rows, report):
    means = []
    for mode in ("terrain", "section"):
        for variant in ("gd", "cpp"):
            series = [row[mode][variant] for row in rows]
            if any(len(s) != report["passes"] or min(s) <= 0 for s in series):
                raise ValueError("Mesures manquantes ou invalides")
            totals = [sum(batch) for batch in zip(*series)]
            means.append(statistics.median(totals) / (1000 * report["sections"] * len(rows)))
    a, b, c, d = means
    return f"{fr(a)} | {fr(b)} | ×{fr(a / b)} | {fr(c)} | {fr(d)} | {fr(100 * (1 - d / c), 1)} %"


def table(report):
    rows = list(report["biomes"].values())
    if len(rows) != 16 or report["validation"]["sections"] != len(rows) * report["sections"]:
        raise ValueError("Comparaison incomplète")
    print("| Paysage | Relief GDScript | Relief C++ | Facteur | Tronçon GDScript | Tronçon hybride | Temps gagné |")
    print("| --- | ---: | ---: | ---: | ---: | ---: | ---: |")
    for row in sorted(rows, key=lambda x: x["name"]):
        print(f'| {row["name"]} | {summary([row], report)} |')
    print(f"| **Ensemble** | {summary(rows, report)} |")


if __name__ == "__main__":
    table(json.loads(Path(sys.argv[1]).read_text(encoding="utf-8")))
