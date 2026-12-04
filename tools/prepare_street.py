"""Fetch verified CC0 street art and assemble the residential block in Blender."""
import hashlib
import json
import subprocess
import tempfile
from pathlib import Path

TARGET = Path(__file__).resolve().parents[1] / "core" / "street_art"
AGENT = "Underpass-Art/1.1 (offline indie game; single asset preparation)"


def download(url, path, digest=None):
    if path.is_file() and digest and hashlib.md5(path.read_bytes()).hexdigest() == digest:
        return
    path.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile(dir=path.parent, delete=False) as f:
        temporary = Path(f.name)
    try:
        subprocess.run(["curl", "-qfsSL", "--retry", "3", "-A", AGENT, url, "-o", str(temporary)], check=True)
        if digest and hashlib.md5(temporary.read_bytes()).hexdigest() != digest:
            raise ValueError(f"Provider checksum mismatch in {path.name}")
        temporary.replace(path)
    finally:
        temporary.unlink(missing_ok=True)


def prepare(asset, field, size, ext, target=TARGET):
    with tempfile.TemporaryDirectory() as cache:
        meta = Path(cache) / "files.json"
        download(f"https://api.polyhaven.com/files/{asset}", meta)
        entry = json.loads(meta.read_text())[field][size][ext]
    base = target / asset
    for relative, item in entry.get("include", {}).items():
        path = base / relative
        if not path.resolve().is_relative_to(base.resolve()):
            raise ValueError(relative)
        download(item["url"], path, item["md5"])
    download(entry["url"], base / f"{asset}.{ext}", entry["md5"])


if __name__ == "__main__":
    import os
    blender = os.environ.get("BLENDER", "/Applications/Blender.app/Contents/MacOS/Blender")
    with tempfile.TemporaryDirectory() as cache:
        asset = "modular_urban_apartments_facade"
        prepare(asset, "gltf", "1k", "gltf", Path(cache))
        source = Path(cache) / asset / (asset + ".gltf")
        subprocess.run([blender, "--background", "--python-exit-code", "1", "--python",
                        str(Path(__file__).with_name("build_apartments.py")), "--", str(source)], check=True)
    prepare("concrete_road_barrier", "gltf", "1k", "gltf")
    prepare("portable_searchlight", "gltf", "1k", "gltf")
    prepare("industrial_sunset_02_puresky", "hdri", "2k", "hdr")
