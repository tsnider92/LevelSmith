"""Turns the pictures of render.js into the uncompressed 32-bit TGA files the game reads."""
import pathlib
import tempfile

from PIL import Image

OUT = pathlib.Path(__file__).resolve().parents[2] / "Arrows"
OUT.mkdir(exist_ok=True)
for p in sorted((pathlib.Path(tempfile.gettempdir()) / "levelsmith-arrows").glob("*.png")):
    im = Image.open(p).convert("RGBA")
    im.save(OUT / (p.stem + ".tga"), compression=None, orientation=-1)
    print(p.stem, im.size)
