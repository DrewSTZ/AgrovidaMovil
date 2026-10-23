"""Calibra y evalua el filtro local de contenido para hojas de banano."""

from __future__ import annotations

import argparse
import csv
import json
import os
from collections import Counter
from pathlib import Path

import numpy as np
import torch

CONFIG_DIR = Path(__file__).resolve().parents[1] / ".ultralytics"
CONFIG_DIR.mkdir(parents=True, exist_ok=True)
os.environ.setdefault("YOLO_CONFIG_DIR", str(CONFIG_DIR))

from ultralytics import YOLO


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser()
    parser.add_argument("--model", type=Path, required=True)
    parser.add_argument("--dataset", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--batch", type=int, default=32)
    parser.add_argument("--imgsz", type=int, default=224)
    parser.add_argument("--device", default="auto")
    parser.add_argument("--minimum-threshold", type=float, default=0.90)
    parser.add_argument("--minimum-precision", type=float, default=0.99)
    parser.add_argument("--maximum-false-accept-rate", type=float, default=0.01)
    return parser.parse_args()


def read_manifest(dataset: Path) -> dict[str, dict[str, str]]:
    with (dataset / "manifest.csv").open(encoding="utf-8-sig", newline="") as file:
        return {row["output"]: row for row in csv.DictReader(file)}


def predict_split(
    model: YOLO,
    dataset: Path,
    split: str,
    banana_index: int,
    manifest: dict[str, dict[str, str]],
    imgsz: int,
    batch: int,
    device: int | str,
) -> list[dict[str, object]]:
    paths = sorted(
        path
        for path in (dataset / split).rglob("*")
        if path.is_file() and path.suffix.lower() in {".jpg", ".jpeg", ".png"}
    )
    results = model.predict(
        source=[str(path) for path in paths],
        imgsz=imgsz,
        batch=batch,
        device=device,
        verbose=False,
    )
    rows: list[dict[str, object]] = []
    for path, result in zip(paths, results, strict=True):
        relative = path.relative_to(dataset).as_posix()
        metadata = manifest[relative]
        rows.append(
            {
                "path": relative,
                "actual": metadata["class"],
                "source_kind": metadata["source_kind"],
                "banana_probability": float(result.probs.data[banana_index].item()),
            }
        )
    return rows


def metrics(rows: list[dict[str, object]], threshold: float) -> dict[str, object]:
    true_positive = false_positive = true_negative = false_negative = 0
    source_totals: Counter[str] = Counter()
    source_false_accepts: Counter[str] = Counter()
    for row in rows:
        actual_banana = row["actual"] == "hoja_banano"
        accepted = float(row["banana_probability"]) >= threshold
        source_kind = str(row["source_kind"])
        if not actual_banana:
            source_totals[source_kind] += 1
            if accepted:
                source_false_accepts[source_kind] += 1
        if actual_banana and accepted:
            true_positive += 1
        elif actual_banana:
            false_negative += 1
        elif accepted:
            false_positive += 1
        else:
            true_negative += 1

    precision = true_positive / max(true_positive + false_positive, 1)
    recall = true_positive / max(true_positive + false_negative, 1)
    invalid_total = false_positive + true_negative
    return {
        "threshold": threshold,
        "true_positive": true_positive,
        "false_positive": false_positive,
        "true_negative": true_negative,
        "false_negative": false_negative,
        "accuracy": (true_positive + true_negative) / max(len(rows), 1),
        "banana_precision": precision,
        "banana_recall": recall,
        "invalid_false_accept_rate": false_positive / max(invalid_total, 1),
        "false_accepts_by_source": {
            source: {
                "accepted": source_false_accepts[source],
                "total": source_totals[source],
                "rate": source_false_accepts[source] / max(source_totals[source], 1),
            }
            for source in sorted(source_totals)
        },
    }


def choose_threshold(
    rows: list[dict[str, object]],
    minimum: float,
    minimum_precision: float,
    maximum_false_accept_rate: float,
) -> tuple[float, list[dict[str, object]]]:
    candidates = sorted(
        {
            minimum,
            0.95,
            0.975,
            0.99,
            0.995,
            *(
                float(row["banana_probability"])
                for row in rows
                if float(row["banana_probability"]) >= minimum
            ),
        }
    )
    evaluated = [metrics(rows, threshold) for threshold in candidates]
    valid = [
        result
        for result in evaluated
        if float(result["banana_precision"]) >= minimum_precision
        and float(result["invalid_false_accept_rate"]) <= maximum_false_accept_rate
    ]
    if not valid:
        raise SystemExit("Ningun umbral cumple los limites de seguridad solicitados")
    best = max(
        valid,
        key=lambda result: (
            float(result["banana_recall"]),
            -float(result["threshold"]),
        ),
    )
    return float(best["threshold"]), evaluated


def main() -> None:
    args = parse_args()
    model_path = args.model.resolve()
    dataset = args.dataset.resolve()
    output = args.output.resolve()
    model = YOLO(str(model_path))
    banana_indexes = [index for index, name in model.names.items() if name == "hoja_banano"]
    if len(banana_indexes) != 1:
        raise SystemExit(f"Clases inesperadas: {model.names}")
    device: int | str = 0 if args.device == "auto" and torch.cuda.is_available() else args.device
    if args.device == "auto" and not torch.cuda.is_available():
        device = "cpu"

    manifest = read_manifest(dataset)
    validation = predict_split(
        model,
        dataset,
        "val",
        banana_indexes[0],
        manifest,
        args.imgsz,
        args.batch,
        device,
    )
    threshold, candidates = choose_threshold(
        validation,
        args.minimum_threshold,
        args.minimum_precision,
        args.maximum_false_accept_rate,
    )
    test = predict_split(
        model,
        dataset,
        "test",
        banana_indexes[0],
        manifest,
        args.imgsz,
        args.batch,
        device,
    )
    project_root = Path(__file__).resolve().parents[2]
    try:
        displayed_model = model_path.relative_to(project_root).as_posix()
    except ValueError:
        displayed_model = str(model_path)
    report = {
        "model": displayed_model,
        "classes": model.names,
        "banana_class_index": banana_indexes[0],
        "selected_threshold": threshold,
        "selection_rules": {
            "minimum_threshold": args.minimum_threshold,
            "minimum_banana_precision": args.minimum_precision,
            "maximum_invalid_false_accept_rate": args.maximum_false_accept_rate,
        },
        "validation": metrics(validation, threshold),
        "test": metrics(test, threshold),
        "validation_probability_ranges": {
            class_name: {
                "minimum": float(np.min(values)),
                "median": float(np.median(values)),
                "maximum": float(np.max(values)),
            }
            for class_name in ("hoja_banano", "imagen_no_valida")
            if (
                values := [
                    float(row["banana_probability"])
                    for row in validation
                    if row["actual"] == class_name
                ]
            )
        },
        "candidate_count": len(candidates),
        "warning": (
            "Filtro preventivo entrenado con fuentes abiertas limitadas; debe ampliarse "
            "con fotografias reales de uso de AgroVida."
        ),
    }
    output.parent.mkdir(parents=True, exist_ok=True)
    output.write_text(json.dumps(report, ensure_ascii=False, indent=2), encoding="utf-8")
    print(json.dumps(report, ensure_ascii=False, indent=2))


if __name__ == "__main__":
    main()
