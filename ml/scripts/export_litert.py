"""Exporta el clasificador entrenado al formato LiteRT/TFLite."""

from __future__ import annotations

import argparse
import os
import shutil
from pathlib import Path

CONFIG_DIR = Path(__file__).resolve().parents[1] / ".ultralytics"
CONFIG_DIR.mkdir(parents=True, exist_ok=True)
os.environ.setdefault("YOLO_CONFIG_DIR", str(CONFIG_DIR))

from ultralytics import YOLO


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser()
    parser.add_argument("--model", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--imgsz", type=int, default=224)
    return parser.parse_args()


def main() -> None:
    args = parse_args()
    model_path = args.model.expanduser().resolve()
    output_path = args.output.expanduser().resolve()
    if not model_path.is_file():
        raise SystemExit(f"No existe el modelo: {model_path}")
    if output_path.suffix.lower() != ".tflite":
        raise SystemExit("El archivo de salida debe terminar en .tflite")

    exported = Path(
        YOLO(str(model_path)).export(
            format="litert",
            imgsz=args.imgsz,
            device="cpu",
        )
    ).resolve()
    output_path.parent.mkdir(parents=True, exist_ok=True)
    if exported != output_path:
        shutil.copy2(exported, output_path)
    print(output_path)


if __name__ == "__main__":
    main()
