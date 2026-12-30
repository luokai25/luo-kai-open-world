#!/usr/bin/env python3
"""Build compact, channel-packed CC0 PBR textures for Spirit Valley."""
from __future__ import annotations

import io
import urllib.request
import zipfile
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
OUTPUT = ROOT / "assets/materials/cc0"
ASSETS = ("Grass002", "Ground106", "Rock038")


def read_map(archive: zipfile.ZipFile, asset: str, channel: str) -> Image.Image:
    name = f"{asset}_1K-JPG_{channel}.jpg"
    return Image.open(io.BytesIO(archive.read(name))).convert("RGB")


def build(asset: str) -> None:
    url = f"https://ambientcg.com/get?file={asset}_1K-JPG.zip"
    request = urllib.request.Request(url, headers={"User-Agent": "LuoOpenWorld-PBRBuilder/1.0"})
    with urllib.request.urlopen(request, timeout=90) as response:
        payload = response.read()
    with zipfile.ZipFile(io.BytesIO(payload)) as archive:
        color = read_map(archive, asset, "Color")
        displacement = read_map(archive, asset, "Displacement").convert("L")
        normal = read_map(archive, asset, "NormalGL")
        ao = read_map(archive, asset, "AmbientOcclusion").convert("L")
        roughness = read_map(archive, asset, "Roughness").convert("L")

    if color.size != (1024, 1024) or any(
        image.size != color.size for image in (displacement, normal, ao, roughness)
    ):
        raise RuntimeError(f"Unexpected source dimensions for {asset}")

    albedo_height = color.convert("RGBA")
    albedo_height.putalpha(displacement)
    albedo_height.save(OUTPUT / f"{asset}_albedo_height.png", optimize=True)

    normal_vector = np.asarray(normal, dtype=np.float32) / 255.0 * 2.0 - 1.0
    ao_strength = np.sqrt(np.asarray(ao, dtype=np.float32) / 255.0) * 0.5 + 0.5
    normal_vector *= ao_strength[:, :, None]
    normal_rgb = np.clip(normal_vector * 0.5 + 0.5, 0.0, 1.0)
    packed = np.dstack((np.round(normal_rgb * 255.0).astype(np.uint8), np.asarray(roughness)))
    Image.fromarray(packed, "RGBA").save(OUTPUT / f"{asset}_nrm_roughness.png", optimize=True)
    print(f"Prepared {asset}: 2 x 1024x1024 packed PBR maps")


def main() -> None:
    OUTPUT.mkdir(parents=True, exist_ok=True)
    for asset in ASSETS:
        build(asset)
    print("All CC0 terrain PBR texture sets are ready.")


if __name__ == "__main__":
    main()
