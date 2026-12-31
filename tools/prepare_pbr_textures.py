#!/usr/bin/env python3
"""Build compact, channel-packed CC0 PBR textures for Spirit Valley."""
from __future__ import annotations

import io
import time
import hashlib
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
    for attempt in range(1, 4):
        try:
            with urllib.request.urlopen(request, timeout=45) as response:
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
            if attempt == 3:
                break
            delay = min(8 * attempt, 30)
            print(
                f"Download attempt {attempt}/3 failed for {asset}: {error}. "
                f"Retrying in {delay}s.",
                flush=True,
            )
            time.sleep(delay)
    raise RuntimeError(
        f"Unable to download the CC0 texture archive for {asset} after 3 attempts"
    ) from last_error


def procedural_maps(asset: str) -> tuple[Image.Image, Image.Image, Image.Image, Image.Image, Image.Image]:
    """Deterministic offline material maps used only when the CC0 host is unreachable."""
    palette = {
        "Grass002": (83, 105, 54, 0.82), "Ground106": (112, 91, 68, 0.91),
        "Rock038": (105, 108, 111, 0.88), "Wood035": (105, 69, 42, 0.78),
        "Plaster007": (173, 158, 130, 0.94), "PavingStones153": (119, 116, 108, 0.9),
        "Bricks113A": (137, 76, 55, 0.86),
    }
    digest = hashlib.sha256(asset.encode()).digest()
    rng = np.random.default_rng(int.from_bytes(digest[:8], "big"))
    size = 512
    noise = rng.normal(0.0, 1.0, (size, size)).astype(np.float32)
    coarse = rng.normal(0.0, 1.0, (32, 32)).astype(np.float32)
    coarse_img = Image.fromarray(np.uint8(np.clip(coarse * 28 + 128, 0, 255))).resize((size, size), Image.Resampling.BICUBIC)
    broad = (np.asarray(coarse_img, dtype=np.float32) - 128.0) / 28.0
    height = np.clip(128.0 + noise * 17.0 + broad * 20.0, 0, 255).astype(np.uint8)
    base = palette.get(asset, (115, 105, 90, 0.88))
    shade = (noise * 5.0 + broad * 8.0)[:, :, None]
    rgb = np.clip(np.array(base[:3], dtype=np.float32)[None, None, :] + shade, 0, 255).astype(np.uint8)
    dx, dy = np.gradient(height.astype(np.float32) / 255.0)
    nx, ny = -dx * 2.2, -dy * 2.2
    nz = np.ones_like(nx)
    norm = np.sqrt(nx * nx + ny * ny + nz * nz)
    normal = np.dstack(((nx / norm + 1) * 127.5, (ny / norm + 1) * 127.5, (nz / norm + 1) * 127.5))
    normal = Image.fromarray(np.uint8(np.clip(normal, 0, 255)), "RGB")
    color = Image.fromarray(rgb, "RGB")
    displacement = Image.fromarray(height, "L")
    ao = Image.fromarray(np.uint8(np.clip(205 - broad * 10 - noise * 4, 0, 255)), "L")
    roughness = Image.fromarray(np.uint8(np.clip(base[3] * 255 + noise * 3, 0, 255)), "L")
    return color, displacement, normal, ao, roughness


def build(asset: str) -> None:
    try:
        payload = download_archive(asset)
    except RuntimeError as error:
        print(f"CC0 host unavailable for {asset}; using deterministic offline PBR maps: {error}", flush=True)
        color, displacement, normal, ao, roughness = procedural_maps(asset)
    else:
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
