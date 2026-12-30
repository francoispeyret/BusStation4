"""Reconstitue les médianes de quatre passages dans le jeu exporté."""
import json
import sys
from pathlib import Path
from statistics import median

from report import fr


SCENARIOS = {
    "solo": "Solo avec terre-plein", "giant": "Le Bélier", "toll": "Péage",
    "hills": "Collines", "flowers": "Prairies fleuries", "village": "Village",
    "forest": "Forêt", "mesa": "Mésa", "desert": "Désert", "beach": "Plage",
    "bridge": "Pont", "city": "Grande ville", "snow": "Neige", "canyon": "Canyon",
    "caldera": "Caldeira", "geode": "Géode", "salines": "Salines roses",
    "savanna": "Savane des baobabs", "harbor": "Port des grues",
}
VARIANTS = ("gd", "cpp")


def validate(report):
    passes = report["passes"]
    pairs = report["pairs"]
    if len(passes) != 4 or len(pairs) != 4 * len(SCENARIOS):
        raise ValueError("Mesures incomplètes")
    signatures = {}
    for cycle, totals in enumerate(passes, 1):
        rows = [r for r in pairs if r["cycle"] == cycle]
        if [r["scenario"] for r in rows] != list(SCENARIOS):
            raise ValueError(f"Scénarios incomplets au passage {cycle}")
        for row in rows:
            name = row["scenario"]
            for key in VARIANTS:
                data = row[key]
                replay = tuple(data[k] for k in ("signature", "frames", "distance", "objects", "sections"))
                expected = {"solo": 840, "giant": 480, "toll": 720}.get(name, 156)
                if replay != signatures.setdefault(name, replay) or data["frames"] != expected or not data["sections"]:
                    raise ValueError(f"Rejeu différent ou incomplet pour {name}")
        for key in VARIANTS:
            for stage in ("frame", "update"):
                if totals[key][stage]["total"] != sum(r[key][stage]["total"] for r in rows):
                    raise ValueError(f"Durées incohérentes au passage {cycle}")
            if totals[key]["frames"] != sum(r[key]["frames"] for r in rows):
                raise ValueError(f"Durée de course incohérente au passage {cycle}")


def comparison(rows, stage, metric="total"):
    def measure(data):
        duration = data[stage][metric]
        return duration / (data["frames"] if metric == "total" else 1) / 1000

    gd, cpp = (median(measure(row[key]) for row in rows) for key in VARIANTS)
    return f"{fr(gd, 3)} | {fr(cpp, 3)} | {fr(100 * (1 - cpp / gd), 1)} %"


def table(report):
    validate(report)
    passes, pairs = report["passes"], report["pairs"]
    for key in VARIANTS:
        print(key, sum(p[key]["frames"] for p in passes), "images,",
              sum(p[key]["frame"]["over16"] for p in passes), "au-dessus de 16,67 ms,",
              sum(r[key]["sections"] for r in pairs), "tronçons,",
              sum(r[key]["late"] for r in pairs), "retards")
    print("\n| Temps par image (ms) | GDScript | C++ | Temps gagné |")
    print("| --- | ---: | ---: | ---: |")
    for stage, label in (("frame", "Image"), ("update", "Mise à jour")):
        for metric, stat in (("total", "moyenne"), ("p95", "P95"), ("p99", "P99")):
            print(f"| {label}, {stat} | {comparison(passes, stage, metric)} |")

    print("\n| Scénario | Image GD | Image C++ | Gain | Mise à jour GD | Mise à jour C++ | Gain |")
    print("| --- | ---: | ---: | ---: | ---: | ---: | ---: |")
    for scenario, label in SCENARIOS.items():
        if scenario not in ("solo", "giant", "toll"):
            biomes = list(SCENARIOS)[3:]
            label += " → " + SCENARIOS[biomes[(biomes.index(scenario) + 1) % len(biomes)]]
        rows = [r for r in pairs if r["scenario"] == scenario]
        print(f"| {label} | {comparison(rows, 'frame')} | {comparison(rows, 'update')} |")


if __name__ == "__main__":
    table(json.loads(Path(sys.argv[1]).read_text(encoding="utf-8")))
