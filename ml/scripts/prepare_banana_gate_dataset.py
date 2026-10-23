"""Prepara un dataset binario: hoja de banano vs. imagen no valida."""

from __future__ import annotations

import argparse
import csv
import hashlib
import json
import random
import shutil
from collections import Counter, defaultdict
from dataclasses import dataclass
from pathlib import Path

from PIL import Image, ImageOps, UnidentifiedImageError


IMAGE_EXTENSIONS = {".jpg", ".jpeg", ".png", ".webp", ".bmp", ".tif", ".tiff"}
SPLITS = ("train", "val", "test")
NEGATIVE_TARGETS = {
    "train": {"other_leaf": 648, "general": 648},
    "val": {"other_leaf": 120, "general": 119},
    "test": {"other_leaf": 119, "general": 119},
}


@dataclass(frozen=True)
class Candidate:
    path: Path
    relative_path: str
    source_kind: str
    source_class: str
    sha256: str
    dhash: int


class UnionFind:
    def __init__(self, size: int) -> None:
        self.parent = list(range(size))

    def find(self, item: int) -> int:
        while self.parent[item] != item:
            self.parent[item] = self.parent[self.parent[item]]
            item = self.parent[item]
        return item

    def union(self, first: int, second: int) -> None:
        first_root = self.find(first)
        second_root = self.find(second)
        if first_root != second_root:
            self.parent[second_root] = first_root


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser()
    parser.add_argument("--banana", type=Path, default=Path("ml/data/dataset_v1"))
    parser.add_argument(
        "--multicrop",
        type=Path,
        default=Path("ml/data/gate_sources/multi_crop"),
    )
    parser.add_argument(
        "--open-images",
        type=Path,
        default=Path("ml/data/gate_sources/open_images"),
    )
    parser.add_argument("--output", type=Path, default=Path("ml/data/banana_gate_v1"))
    parser.add_argument("--seed", type=int, default=42)
    parser.add_argument("--max-side", type=int, default=1024)
    parser.add_argument("--near-duplicate-distance", type=int, default=4)
    return parser.parse_args()


def file_sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as source:
        for block in iter(lambda: source.read(1024 * 1024), b""):
            digest.update(block)
    return digest.hexdigest()


def difference_hash(image: Image.Image, hash_size: int = 8) -> int:
    grayscale = ImageOps.grayscale(image).resize(
        (hash_size + 1, hash_size), Image.Resampling.LANCZOS
    )
    pixels = list(grayscale.get_flattened_data())
    result = 0
    for row in range(hash_size):
        offset = row * (hash_size + 1)
        for column in range(hash_size):
            result <<= 1
            result |= pixels[offset + column] > pixels[offset + column + 1]
    return result


def scan_candidates(root: Path, source_kind: str) -> tuple[list[Candidate], list[dict[str, str]]]:
    records: list[Candidate] = []
    rejected: list[dict[str, str]] = []
    first_by_digest: dict[str, str] = {}
    for path in sorted(root.rglob("*")):
        if not path.is_file() or path.suffix.lower() not in IMAGE_EXTENSIONS:
            continue
        relative = path.relative_to(root).as_posix()
        try:
            with Image.open(path) as opened:
                opened.load()
                image = ImageOps.exif_transpose(opened).convert("RGB")
                image_hash = difference_hash(image)
        except (OSError, ValueError, UnidentifiedImageError) as error:
            rejected.append({"source": relative, "reason": f"imagen_invalida: {error}"})
            continue
        digest = file_sha256(path)
        duplicate_of = first_by_digest.get(digest)
        if duplicate_of is not None:
            rejected.append({"source": relative, "reason": f"duplicado_exacto: {duplicate_of}"})
            continue
        first_by_digest[digest] = relative
        source_class = path.parent.name if source_kind == "other_leaf" else "general"
        records.append(
            Candidate(
                path=path,
                relative_path=relative,
                source_kind=source_kind,
                source_class=source_class,
                sha256=digest,
                dhash=image_hash,
            )
        )
    return records, rejected


def near_duplicate_groups(records: list[Candidate], max_distance: int) -> list[list[int]]:
    union_find = UnionFind(len(records))
    buckets: dict[int, list[int]] = defaultdict(list)
    for index, record in enumerate(records):
        buckets[record.dhash >> 48].append(index)

    # Compara dentro del mismo prefijo y prefijos a una distancia pequena. La
    # segunda pasada por hash exacto evita separar copias recodificadas.
    for indexes in buckets.values():
        for position, first_index in enumerate(indexes):
            first_hash = records[first_index].dhash
            for second_index in indexes[position + 1 :]:
                if (first_hash ^ records[second_index].dhash).bit_count() <= max_distance:
                    union_find.union(first_index, second_index)

    by_hash: dict[int, list[int]] = defaultdict(list)
    for index, record in enumerate(records):
        by_hash[record.dhash].append(index)
    for indexes in by_hash.values():
        for second_index in indexes[1:]:
            union_find.union(indexes[0], second_index)

    grouped: dict[int, list[int]] = defaultdict(list)
    for index in range(len(records)):
        grouped[union_find.find(index)].append(index)
    return list(grouped.values())


def select_grouped(
    records: list[Candidate],
    groups: list[list[int]],
    targets: dict[str, int],
    randomizer: random.Random,
) -> dict[str, list[Candidate]]:
    randomizer.shuffle(groups)
    groups.sort(key=len, reverse=True)
    assigned: dict[str, list[int]] = {split: [] for split in SPLITS}
    for group in groups:
        possible = [split for split in SPLITS if len(assigned[split]) < targets[split]]
        if not possible:
            break
        split = max(
            possible,
            key=lambda name: (targets[name] - len(assigned[name])) / targets[name],
        )
        assigned[split].extend(group)

    selected: dict[str, list[Candidate]] = {}
    for split in SPLITS:
        indexes = assigned[split]
        randomizer.shuffle(indexes)
        if len(indexes) < targets[split]:
            raise SystemExit(
                f"No hay suficientes ejemplos {records[0].source_kind} para {split}: "
                f"{len(indexes)} < {targets[split]}"
            )
        selected[split] = [records[index] for index in indexes[: targets[split]]]
    return selected


def select_general(
    records: list[Candidate], targets: dict[str, int], randomizer: random.Random
) -> dict[str, list[Candidate]]:
    randomizer.shuffle(records)
    required = sum(targets.values())
    if len(records) < required:
        raise SystemExit(f"Faltan imagenes generales: {len(records)} < {required}")
    result: dict[str, list[Candidate]] = {}
    offset = 0
    for split in SPLITS:
        result[split] = records[offset : offset + targets[split]]
        offset += targets[split]
    return result


def save_image(source: Path, destination: Path, max_side: int) -> None:
    destination.parent.mkdir(parents=True, exist_ok=True)
    with Image.open(source) as opened:
        image = ImageOps.exif_transpose(opened).convert("RGB")
        image.thumbnail((max_side, max_side), Image.Resampling.LANCZOS)
        image.save(destination, "JPEG", quality=92, optimize=True)


def main() -> None:
    args = parse_args()
    banana_root = args.banana.resolve()
    multicrop_root = args.multicrop.resolve()
    open_images_root = args.open_images.resolve()
    output_root = args.output.resolve()
    for required in (banana_root, multicrop_root, open_images_root):
        if not required.is_dir():
            raise SystemExit(f"No existe la fuente requerida: {required}")
    if output_root.exists():
        raise SystemExit(f"La salida ya existe; no se sobrescribira: {output_root}")

    randomizer = random.Random(args.seed)
    other_leaf, rejected_leaf = scan_candidates(multicrop_root, "other_leaf")
    general, rejected_general = scan_candidates(open_images_root, "general")
    leaf_groups = near_duplicate_groups(other_leaf, args.near_duplicate_distance)
    leaf_targets = {split: NEGATIVE_TARGETS[split]["other_leaf"] for split in SPLITS}
    general_targets = {split: NEGATIVE_TARGETS[split]["general"] for split in SPLITS}
    chosen_leaf = select_grouped(other_leaf, leaf_groups, leaf_targets, randomizer)
    chosen_general = select_general(general, general_targets, randomizer)

    manifest: list[dict[str, str]] = []
    for split in SPLITS:
        banana_files = sorted(
            path
            for path in (banana_root / split).rglob("*")
            if path.is_file() and path.suffix.lower() in IMAGE_EXTENSIONS
        )
        for sequence, source in enumerate(banana_files, start=1):
            destination = (
                output_root / split / "hoja_banano" / f"hoja_banano_{sequence:05d}.jpg"
            )
            save_image(source, destination, args.max_side)
            manifest.append(
                {
                    "output": destination.relative_to(output_root).as_posix(),
                    "class": "hoja_banano",
                    "split": split,
                    "source_kind": "banana_dataset",
                    "source_class": source.parent.name,
                    "source": source.relative_to(banana_root).as_posix(),
                    "sha256": file_sha256(source),
                }
            )

        negatives = chosen_leaf[split] + chosen_general[split]
        randomizer.shuffle(negatives)
        for sequence, record in enumerate(negatives, start=1):
            destination = (
                output_root
                / split
                / "imagen_no_valida"
                / f"imagen_no_valida_{sequence:05d}.jpg"
            )
            save_image(record.path, destination, args.max_side)
            manifest.append(
                {
                    "output": destination.relative_to(output_root).as_posix(),
                    "class": "imagen_no_valida",
                    "split": split,
                    "source_kind": record.source_kind,
                    "source_class": record.source_class,
                    "source": record.relative_path,
                    "sha256": record.sha256,
                }
            )

    output_root.mkdir(parents=True, exist_ok=True)
    with (output_root / "manifest.csv").open("w", encoding="utf-8-sig", newline="") as file:
        fieldnames = [
            "output",
            "class",
            "split",
            "source_kind",
            "source_class",
            "source",
            "sha256",
        ]
        writer = csv.DictWriter(file, fieldnames=fieldnames)
        writer.writeheader()
        writer.writerows(manifest)

    rejected = rejected_leaf + rejected_general
    with (output_root / "rejected.csv").open("w", encoding="utf-8-sig", newline="") as file:
        writer = csv.DictWriter(file, fieldnames=["source", "reason"])
        writer.writeheader()
        writer.writerows(rejected)

    counts = Counter((row["split"], row["class"]) for row in manifest)
    source_counts = Counter((row["split"], row["source_kind"]) for row in manifest)
    summary = {
        "dataset": "AgroVida banana leaf content gate v1",
        "seed": args.seed,
        "near_duplicate_hamming_distance": args.near_duplicate_distance,
        "sources": {
            "banana": {"doi": "10.17632/hzttvh774g.1", "license": "CC BY 4.0"},
            "other_leaves": {
                "doi": "10.17632/z6jp232g5j.1",
                "license": "CC BY 4.0",
            },
            "general": {
                "name": "Open Images validation subset",
                "license": "Images listed as CC BY 2.0; verify individual metadata",
            },
        },
        "available": {
            "other_leaf": len(other_leaf),
            "other_leaf_groups": len(leaf_groups),
            "general": len(general),
            "rejected_or_duplicate": len(rejected),
        },
        "counts": {
            split: {
                "hoja_banano": counts[(split, "hoja_banano")],
                "imagen_no_valida": counts[(split, "imagen_no_valida")],
                "other_leaf": source_counts[(split, "other_leaf")],
                "general": source_counts[(split, "general")],
            }
            for split in SPLITS
        },
        "purpose": (
            "Filtro local previo al clasificador de enfermedades; no implementa "
            "cola offline ni sincronizacion de datos."
        ),
    }
    (output_root / "dataset_summary.json").write_text(
        json.dumps(summary, ensure_ascii=False, indent=2), encoding="utf-8"
    )
    print(json.dumps(summary, ensure_ascii=False, indent=2))


if __name__ == "__main__":
    main()
