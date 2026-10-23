"""Genera gráficas en español para el diagnóstico BananaLSD v2."""

from __future__ import annotations

import argparse
import json
from pathlib import Path

import matplotlib.pyplot as plt
import numpy as np


DISPLAY_NAMES = {
    "cordana": "Cordana",
    "pestalotiopsis": "Pestalotiopsis",
    "saludable": "Saludable",
    "sigatoka": "Sigatoka",
}
COLORS = ["#B45309", "#7C3AED", "#166534", "#B91C1C"]


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser()
    parser.add_argument("--dataset-summary", type=Path, required=True)
    parser.add_argument("--test-report", type=Path, required=True)
    parser.add_argument("--threshold-report", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    return parser.parse_args()


def load(path: Path) -> dict[str, object]:
    return json.loads(path.read_text(encoding="utf-8"))


def finish(path: Path) -> None:
    plt.tight_layout()
    plt.savefig(path, dpi=180, bbox_inches="tight", facecolor="white")
    plt.close()


def dataset_distribution(summary: dict[str, object], output: Path) -> None:
    classes = list(DISPLAY_NAMES)
    splits = ["train", "val", "test"]
    split_names = ["Entrenamiento", "Validación", "Prueba"]
    counts = summary["counts"]
    x = np.arange(len(classes))
    width = 0.23
    palette = ["#0F5132", "#5E8C76", "#A8C7B7"]
    plt.figure(figsize=(10, 5.6))
    for index, (split, label, color) in enumerate(
        zip(splits, split_names, palette, strict=True)
    ):
        values = [counts[split][class_name] for class_name in classes]
        bars = plt.bar(x + (index - 1) * width, values, width, label=label, color=color)
        plt.bar_label(bars, padding=3, fontsize=9)
    plt.xticks(x, [DISPLAY_NAMES[name] for name in classes])
    plt.ylabel("Cantidad de imágenes")
    plt.title("Distribución del dataset original sin duplicados")
    plt.legend(frameon=False)
    plt.grid(axis="y", alpha=0.18)
    finish(output / "01_distribucion_dataset.png")


def confusion_matrix(report: dict[str, object], output: Path) -> None:
    classes = report["classes"]
    matrix = np.array(
        [
            [report["confusion_matrix"][actual][predicted] for predicted in classes]
            for actual in classes
        ],
        dtype=int,
    )
    plt.figure(figsize=(7.3, 6.4))
    image = plt.imshow(matrix, cmap="Greens")
    plt.colorbar(image, fraction=0.046, pad=0.04, label="Imágenes")
    ticks = np.arange(len(classes))
    names = [DISPLAY_NAMES[name] for name in classes]
    plt.xticks(ticks, names, rotation=25, ha="right")
    plt.yticks(ticks, names)
    plt.xlabel("Predicción del modelo")
    plt.ylabel("Etiqueta real")
    plt.title("Matriz de confusión — conjunto de prueba")
    midpoint = matrix.max() / 2
    for row in range(matrix.shape[0]):
        for column in range(matrix.shape[1]):
            value = matrix[row, column]
            plt.text(
                column,
                row,
                str(value),
                ha="center",
                va="center",
                color="white" if value > midpoint else "#17211B",
                fontweight="bold",
            )
    finish(output / "02_matriz_confusion.png")


def per_class_metrics(report: dict[str, object], output: Path) -> None:
    classes = report["classes"]
    metrics = ["precision", "accuracy_recall", "f1"]
    metric_names = ["Precisión", "Sensibilidad", "F1"]
    x = np.arange(len(classes))
    width = 0.23
    plt.figure(figsize=(10, 5.8))
    for index, (metric, label) in enumerate(zip(metrics, metric_names, strict=True)):
        values = [report["per_class"][name][metric] * 100 for name in classes]
        bars = plt.bar(
            x + (index - 1) * width,
            values,
            width,
            label=label,
            color=["#0F5132", "#D19A3E", "#6F42C1"][index],
        )
        plt.bar_label(bars, fmt="%.1f%%", padding=3, fontsize=8)
    plt.xticks(x, [DISPLAY_NAMES[name] for name in classes])
    plt.ylim(0, 108)
    plt.ylabel("Porcentaje")
    plt.title("Métricas por clase — conjunto de prueba")
    plt.legend(frameon=False, ncols=3, loc="lower center")
    plt.grid(axis="y", alpha=0.18)
    finish(output / "03_metricas_por_clase.png")


def threshold_curve(calibration: dict[str, object], output: Path) -> None:
    results = calibration["results"]
    thresholds = [row["threshold"] * 100 for row in results]
    coverage = [row["coverage"] * 100 for row in results]
    accuracy = [row["accepted_accuracy"] * 100 for row in results]
    selected = calibration["selected_threshold"] * 100
    plt.figure(figsize=(9, 5.5))
    plt.plot(thresholds, coverage, marker="o", color="#0F5132", label="Cobertura")
    plt.plot(
        thresholds,
        accuracy,
        marker="s",
        color="#B45309",
        label="Exactitud de aceptados",
    )
    plt.axvline(selected, color="#7C3AED", linestyle="--", label=f"Elegido: {selected:.0f}%")
    plt.xlabel("Umbral mínimo de confianza")
    plt.ylabel("Porcentaje")
    plt.ylim(85, 101)
    plt.title("Calibración del umbral — conjunto de validación")
    plt.legend(frameon=False)
    plt.grid(alpha=0.18)
    finish(output / "04_calibracion_umbral.png")


def main() -> None:
    args = parse_args()
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=True)
    dataset_distribution(load(args.dataset_summary), output)
    test_report = load(args.test_report)
    confusion_matrix(test_report, output)
    per_class_metrics(test_report, output)
    threshold_curve(load(args.threshold_report), output)
    print(output)


if __name__ == "__main__":
    main()
