"""Calibra el umbral de confianza usando exclusivamente validación."""

from __future__ import annotations

import argparse
import csv
import json
from pathlib import Path


DEFAULT_THRESHOLDS = (0.50, 0.60, 0.70, 0.75, 0.80, 0.85, 0.90, 0.95, 0.98, 0.99)


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser()
    parser.add_argument("--predictions", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--selected", type=float, default=0.95)
    return parser.parse_args()


def main() -> None:
    args = parse_args()
    project_root = Path(__file__).resolve().parents[2]
    if not args.predictions.is_file():
        raise SystemExit(f"No existe el archivo: {args.predictions}")
    if not 0 <= args.selected <= 1:
        raise SystemExit("--selected debe estar entre 0 y 1")

    with args.predictions.open(encoding="utf-8", newline="") as file:
        rows = list(csv.DictReader(file))
    if not rows:
        raise SystemExit("El archivo de predicciones está vacío")

    results: list[dict[str, int | float]] = []
    for threshold in DEFAULT_THRESHOLDS:
        accepted = [row for row in rows if float(row["confidence"]) >= threshold]
        correct = sum(row["correct"].lower() == "true" for row in accepted)
        results.append(
            {
                "threshold": threshold,
                "accepted": len(accepted),
                "inconclusive": len(rows) - len(accepted),
                "coverage": round(len(accepted) / len(rows), 8),
                "accepted_accuracy": round(correct / len(accepted), 8) if accepted else 0,
                "accepted_errors": len(accepted) - correct,
            }
        )

    try:
        source = args.predictions.resolve().relative_to(project_root).as_posix()
    except ValueError:
        source = args.predictions.resolve().as_posix()

    report = {
        "source": source,
        "selection_split": "validation",
        "selected_threshold": args.selected,
        "reason": (
            "Equilibra una precisión alta entre resultados aceptados con una cobertura "
            "útil. Las fotos bajo el umbral se muestran como no concluyentes."
        ),
        "results": results,
        "warning": (
            "La confianza no garantiza que la clase sea correcta. El diagnóstico es "
            "orientativo y debe validarse con fotografías reales de Guatemala."
        ),
    }

    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(
        json.dumps(report, ensure_ascii=False, indent=2) + "\n",
        encoding="utf-8",
    )
    print(json.dumps(report, ensure_ascii=False, indent=2))


if __name__ == "__main__":
    main()
