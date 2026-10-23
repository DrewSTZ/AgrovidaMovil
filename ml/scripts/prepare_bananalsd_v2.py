"""Prepara BananaLSD OriginalSet para el diagnóstico multiclase v2."""

from __future__ import annotations

import argparse
import json
import shutil
from collections import Counter
from pathlib import Path

import prepare_dataset as common


CLASS_ALIASES = {
    "cordana": {"cordana"},
    "pestalotiopsis": {"pestalotiopsis"},
    "saludable": {"healthy", "saludable"},
    "sigatoka": {"sigatoka"},
}


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser()
    parser.add_argument("--source", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--archive", type=Path)
    parser.add_argument("--seed", type=int, default=42)
    parser.add_argument("--train-ratio", type=float, default=0.70)
    parser.add_argument("--val-ratio", type=float, default=0.15)
    parser.add_argument("--near-duplicate-distance", type=int, default=2)
    parser.add_argument("--max-side", type=int, default=1024)
    return parser.parse_args()


def relative_or_absolute(path: Path, root: Path) -> str:
    try:
        return path.resolve().relative_to(root).as_posix()
    except ValueError:
        return path.resolve().as_posix()


def main() -> None:
    args = parse_args()
    project_root = Path(__file__).resolve().parents[2]
    source_root = args.source.resolve()
    output_root = args.output.resolve()
    if not source_root.is_dir():
        raise SystemExit(f"No existe la carpeta de origen: {source_root}")
    if not 0 < args.train_ratio < 1 or not 0 < args.val_ratio < 1:
        raise SystemExit("Las proporciones deben estar entre 0 y 1")
    if args.train_ratio + args.val_ratio >= 1:
        raise SystemExit("train-ratio + val-ratio debe ser menor que 1")

    # Las funciones comunes consultan este mapa global para detectar y separar clases.
    common.CLASS_ALIASES = CLASS_ALIASES

    if output_root.exists():
        shutil.rmtree(output_root)
    output_root.mkdir(parents=True)

    records, rejected = common.scan_images(source_root)
    unique_records, duplicates = common.remove_exact_duplicates(records)
    class_counts = Counter(record.class_name for record in unique_records)
    missing_classes = set(CLASS_ALIASES) - set(class_counts)
    if missing_classes:
        raise SystemExit(f"Faltan clases: {sorted(missing_classes)}")

    groups = common.similar_groups(unique_records, args.near_duplicate_distance)
    assignment = common.assign_splits(
        unique_records,
        groups,
        args.seed,
        args.train_ratio,
        args.val_ratio,
    )
    group_by_index = {
        index: group_id for group_id, indexes in groups.items() for index in indexes
    }

    manifest: list[dict[str, object]] = []
    sequence_by_class: Counter[str] = Counter()
    for index, record in enumerate(unique_records):
        group_id = group_by_index[index]
        split = assignment[group_id]
        sequence_by_class[record.class_name] += 1
        filename = f"{record.class_name}_{sequence_by_class[record.class_name]:05d}.jpg"
        relative_output = Path(split) / record.class_name / filename
        common.save_image(record, output_root / relative_output, args.max_side)
        manifest.append(
            {
                "output": relative_output.as_posix(),
                "source": record.relative_source,
                "class": record.class_name,
                "split": split,
                "source_group": f"grupo_{group_id:05d}",
                "sha256": record.sha256,
                "dhash": f"{record.perceptual_hash:016x}",
                "original_width": record.width,
                "original_height": record.height,
            }
        )

    common.write_csv(
        output_root / "manifest.csv",
        manifest,
        [
            "output",
            "source",
            "class",
            "split",
            "source_group",
            "sha256",
            "dhash",
            "original_width",
            "original_height",
        ],
    )
    common.write_csv(
        output_root / "duplicates.csv",
        duplicates,
        ["source", "duplicate_of", "sha256"],
    )
    common.write_csv(output_root / "rejected.csv", rejected, ["source", "reason"])

    split_counts = Counter((row["split"], row["class"]) for row in manifest)
    archive_sha256 = None
    archive = args.archive.resolve() if args.archive else None
    if archive is not None:
        if not archive.is_file():
            raise SystemExit(f"No existe el archivo fuente: {archive}")
        archive_sha256 = common.file_sha256(archive)

    summary = {
        "dataset": "AgroVida BananaLSD classification v2",
        "source_name": "Banana Leaf Spot Diseases (BananaLSD)",
        "source_doi": "10.17632/9tb7k297ff.1",
        "source_url": "https://data.mendeley.com/datasets/9tb7k297ff/1",
        "license": "CC BY 4.0",
        "source_subset": "OriginalSet",
        "source_path": relative_or_absolute(source_root, project_root),
        "archive_path": relative_or_absolute(archive, project_root) if archive else None,
        "archive_sha256": archive_sha256,
        "seed": args.seed,
        "near_duplicate_hamming_distance": args.near_duplicate_distance,
        "source_images_found": len(records),
        "unique_images": len(unique_records),
        "exact_duplicates_removed": len(duplicates),
        "rejected_images": len(rejected),
        "similarity_groups": len(groups),
        "counts": {
            split: {
                class_name: split_counts[(split, class_name)]
                for class_name in CLASS_ALIASES
            }
            for split in ("train", "val", "test")
        },
        "method": (
            "Etiquetas supervisadas por carpeta, imágenes originales únicamente, "
            "duplicados exactos eliminados y grupos visualmente similares confinados "
            "a un solo subconjunto."
        ),
        "limitation": (
            "El origen no publica identificadores de planta o finca. El modelo debe "
            "validarse posteriormente con fotografías locales de Guatemala."
        ),
    }
    (output_root / "dataset_summary.json").write_text(
        json.dumps(summary, ensure_ascii=False, indent=2) + "\n",
        encoding="utf-8",
    )
    print(json.dumps(summary, ensure_ascii=False, indent=2))


if __name__ == "__main__":
    main()
