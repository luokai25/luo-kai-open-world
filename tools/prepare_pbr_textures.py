#!/usr/bin/env python3
"""Build compact, channel-packed CC0 PBR textures for Spirit Valley."""
from __future__ import annotations

import io
import time
import urllib.error
import urllib.request
import zipfile
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
OUTPUT = ROOT / "assets/materials/cc0"
ASSETS = ("Grass002", "Ground106", "Rock038", "Wood035", "Plaster007", "PavingStones153", "Bricks113A")


def read_map(archive: zipfile.ZipFile, asset: str, channel: str) -> Image.Image:
    name = f"{asset}_1K-JPG_{channel}.jpg"
    return Image.open(io.BytesIO(archive.read(name))).convert("RGB")


def download_archive(asset: str) -> bytes:
    url = f"https://ambientcg.com/get?file={asset}_1K-JPG.zip"
    request = urllib.request.Request(
        url,
        headers={
            "User-Agent": "LuoOpenWorld-PBRBuilder/1.1",
            "Accept": "application/zip,application/octet-stream,*/*",
        },
    )
    last_error: Exception | None = None
    for attempt in range(1, 6):
        try:
            with urllib.request.urlopen(request, timeout=180) as response:
                payload = response.read()
            with zipfile.ZipFile(io.BytesIO(payload)) as archive:
                if archive.testzip() is not None:
                    raise zipfile.BadZipFile("Downloaded archive failed CRC validation")
                required = f"{asset}_1K-JPG_Color.jpg"
                if required not in archive.namelist():
                    raise zipfile.BadZipFile(f"Archive is missing {required}")
            return payload
        except (OSError, TimeoutError, urllib.error.URLError, zipfile.BadZipFile) as error:
            last_error = error
            if attempt == 5:
                break
            delay = min(8 * attempt, 30)
            print(
                f"Download attempt {attempt}/5 failed for {asset}: {error}. "
                f"Retrying in {delay}s.",
                flush=True,
            )
            time.sleep(delay)
    raise RuntimeError(
        f"Unable to download the CC0 texture archive for {asset} after 5 attempts"
    ) from last_error


def build(asset: str) -> None:
    payload = download_archive(asset)
    with zipfile.ZipFile(io.BytesIO(payload)) as archive:
        color = read_map(archive, asset, "Color")
        displacement = read_map(archive, asset, "Displacement").convert("L")
        normal = read_map(archive, asset, "NormalGL")
        ao_name = f"{asset}_1K-JPG_AmbientOcclusion.jpg"
        ao = (
            Image.open(io.BytesIO(archive.read(ao_name))).convert("L")
            if ao_name in archive.namelist()
            else Image.new("L", color.size, 255)
        )
        roughness = read_map(archive, asset, "Roughness").convert("L")

    source_size = color.size
    if any(image.size != source_size for image in (displacement, normal, ao, roughness)):
        raise RuntimeError(f"Inconsistent source channel dimensions for {asset}")
    if source_size != (512, 512):
        resampling = Image.Resampling.LANCZOS
        color = color.resize((512, 512), resampling)
        displacement = displacement.resize((512, 512), resampling)
        normal = normal.resize((512, 512), resampling)
        ao = ao.resize((512, 512), resampling)
        roughness = roughness.resize((512, 512), resampling)

    albedo_height = color.convert("RGBA")
    albedo_height.putalpha(displacement)
    albedo_height.save(OUTPUT / f"{asset}_albedo_height.png", optimize=True)

    normal_vector = np.asarray(normal, dtype=np.float32) / 255.0 * 2.0 - 1.0
    ao_strength = np.sqrt(np.asarray(ao, dtype=np.float32) / 255.0) * 0.5 + 0.5
    normal_vector *= ao_strength[:, :, None]
    normal_rgb = np.clip(normal_vector * 0.5 + 0.5, 0.0, 1.0)
    packed = np.dstack((np.round(normal_rgb * 255.0).astype(np.uint8), np.asarray(roughness)))
    Image.fromarray(packed, "RGBA").save(OUTPUT / f"{asset}_nrm_roughness.png", optimize=True)
    roughness.save(OUTPUT / f"{asset}_roughness.png", optimize=True)
    print(f"Prepared {asset}: 3 x 512x512 mobile PBR maps")


def main() -> None:
    OUTPUT.mkdir(parents=True, exist_ok=True)
    for asset in ASSETS:
        build(asset)
    print("All CC0 terrain and architecture PBR texture sets are ready.")


if __name__ == "__main__":
    main()
