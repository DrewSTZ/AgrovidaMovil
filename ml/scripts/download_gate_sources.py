"""Descarga fuentes abiertas para el validador de hojas de banano."""

from __future__ import annotations

import argparse
import csv
import hashlib
import math
import random
import shutil
import time
import urllib.request
import zipfile
from collections import defaultdict
from concurrent.futures import ThreadPoolExecutor, as_completed
from pathlib import Path


MULTICROP_URL = (
    "https://data.mendeley.com/public-files/datasets/z6jp232g5j/files/"
    "1a203abd-332b-412a-b211-d1f60762eb59/file_downloaded"
)
MULTICROP_SHA256 = "4ff1020d0d78686368907591809b183660e0005886dd33942af9d50fa4971e01"
OPEN_IMAGES_CLASSES_URL = (
    "https://storage.googleapis.com/openimages/v7/"
    "oidv7-class-descriptions-boxable.csv"
)
OPEN_IMAGES_LABELS_URL = (
    "https://storage.googleapis.com/openimages/v5/"
    "validation-annotations-human-imagelabels-boxable.csv"
)
OPEN_IMAGES_IMAGE_URL = (
    "https://open-images-dataset.s3.amazonaws.com/validation/{image_id}.jpg"
)
GENERAL_CLASSES = (
    "Aircraft",
    "Animal",
    "Bicycle",
    "Bird",
    "Boat",
    "Book",
    "Building",
    "Car",
    "Cat",
    "Chair",
    "Clothing",
    "Computer monitor",
    "Dog",
    "Food",
    "Furniture",
    "House",
    "Kitchen appliance",
    "Mobile phone",
    "Person",
    "Sports equipment",
    "Tool",
    "Toy",
    "Train",
)


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser()
    parser.add_argument("--downloads", type=Path, default=Path("ml/data/downloads"))
    parser.add_argument("--sources", type=Path, default=Path("ml/data/gate_sources"))
    parser.add_argument("--open-images", type=int, default=1000)
    parser.add_argument("--workers", type=int, default=8)
    parser.add_argument("--seed", type=int, default=42)
    return parser.parse_args()


def file_sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as file:
        for block in iter(lambda: file.read(1024 * 1024), b""):
            digest.update(block)
    return digest.hexdigest()


def download(url: str, destination: Path, attempts: int = 3) -> None:
    if destination.is_file() and destination.stat().st_size > 0:
        return
    destination.parent.mkdir(parents=True, exist_ok=True)
    temporary = destination.with_suffix(destination.suffix + ".part")
    for attempt in range(1, attempts + 1):
        try:
            request = urllib.request.Request(url, headers={"User-Agent": "AgroVida/1.0"})
            with urllib.request.urlopen(request, timeout=90) as response, temporary.open("wb") as file:
                shutil.copyfileobj(response, file)
            temporary.replace(destination)
            return
        except Exception:
            temporary.unlink(missing_ok=True)
            if attempt == attempts:
                raise
            time.sleep(attempt * 2)


def prepare_multicrop(downloads: Path, sources: Path) -> None:
    archive = downloads / "multi_crop_leaves.zip"
    download(MULTICROP_URL, archive)
    digest = file_sha256(archive)
    if digest != MULTICROP_SHA256:
        raise SystemExit(
            f"Hash inválido para {archive}: esperado={MULTICROP_SHA256}, obtenido={digest}"
        )
    destination = sources / "multi_crop"
    if not destination.exists() or not any(destination.rglob("*.jpg")):
        destination.mkdir(parents=True, exist_ok=True)
        with zipfile.ZipFile(archive) as compressed:
            compressed.extractall(destination)


def read_class_ids(path: Path) -> dict[str, str]:
    with path.open(encoding="utf-8", newline="") as file:
        return {name: label_id for label_id, name in csv.reader(file)}


def select_open_images(
    labels_path: Path,
    class_ids: dict[str, str],
    maximum: int,
    seed: int,
) -> list[tuple[str, str]]:
    missing = sorted(set(GENERAL_CLASSES) - set(class_ids))
    if missing:
        raise SystemExit(f"Clases ausentes en Open Images: {missing}")
    names_by_id = {class_ids[name]: name for name in GENERAL_CLASSES}
    ids_by_class: dict[str, set[str]] = defaultdict(set)
    with labels_path.open(encoding="utf-8", newline="") as file:
        for row in csv.DictReader(file):
            class_name = names_by_id.get(row["LabelName"])
            if class_name is not None and row["Confidence"] == "1":
                ids_by_class[class_name].add(row["ImageID"])

    randomizer = random.Random(seed)
    per_class = math.ceil(maximum / len(GENERAL_CLASSES))
    selected: dict[str, str] = {}
    for class_name in GENERAL_CLASSES:
        candidates = sorted(ids_by_class[class_name])
        randomizer.shuffle(candidates)
        for image_id in candidates:
            if image_id not in selected:
                selected[image_id] = class_name
            if sum(value == class_name for value in selected.values()) >= per_class:
                break

    if len(selected) < maximum:
        remaining = sorted(
            (image_id, class_name)
            for class_name, ids in ids_by_class.items()
            for image_id in ids
            if image_id not in selected
        )
        randomizer.shuffle(remaining)
        for image_id, class_name in remaining:
            selected[image_id] = class_name
            if len(selected) >= maximum:
                break
    return sorted(selected.items())[:maximum]


def prepare_open_images(
    downloads: Path,
    sources: Path,
    maximum: int,
    workers: int,
    seed: int,
) -> None:
    classes_path = downloads / "openimages-class-descriptions.csv"
    labels_path = downloads / "openimages-validation-labels.csv"
    download(OPEN_IMAGES_CLASSES_URL, classes_path)
    download(OPEN_IMAGES_LABELS_URL, labels_path)
    selected = select_open_images(
        labels_path,
        read_class_ids(classes_path),
        maximum,
        seed,
    )

    destination = sources / "open_images"
    destination.mkdir(parents=True, exist_ok=True)
    manifest = destination / "manifest.csv"
    with manifest.open("w", encoding="utf-8", newline="") as file:
        writer = csv.DictWriter(
            file,
            fieldnames=("image_id", "source_class", "source_url", "license"),
        )
        writer.writeheader()
        for image_id, class_name in selected:
            writer.writerow(
                {
                    "image_id": image_id,
                    "source_class": class_name,
                    "source_url": OPEN_IMAGES_IMAGE_URL.format(image_id=image_id),
                    "license": "Listed by Open Images as CC BY 2.0; verify individual metadata",
                }
            )

    pending = [
        (image_id, destination / f"{image_id}.jpg")
        for image_id, _ in selected
        if not (destination / f"{image_id}.jpg").is_file()
    ]
    with ThreadPoolExecutor(max_workers=workers) as executor:
        futures = {
            executor.submit(
                download,
                OPEN_IMAGES_IMAGE_URL.format(image_id=image_id),
                path,
            ): image_id
            for image_id, path in pending
        }
        completed = 0
        for future in as_completed(futures):
            future.result()
            completed += 1
            if completed % 50 == 0 or completed == len(futures):
                print(f"Open Images: {completed}/{len(futures)} descargadas")


def main() -> None:
    args = parse_args()
    downloads = args.downloads.resolve()
    sources = args.sources.resolve()
    downloads.mkdir(parents=True, exist_ok=True)
    sources.mkdir(parents=True, exist_ok=True)
    prepare_multicrop(downloads, sources)
    prepare_open_images(
        downloads,
        sources,
        args.open_images,
        args.workers,
        args.seed,
    )
    print(f"Fuentes preparadas en {sources}")


if __name__ == "__main__":
    main()
