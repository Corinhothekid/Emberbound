"""Project supplied Emberbound surface materials into 512×256 isometric tiles.

Run with Python 3 and Pillow, supplying the directory of attached source PNGs.

    python3 tools/bake_terrain.py /path/to/materials Emberbound.codea/OfficialTerrain
"""

import argparse
from pathlib import Path

from PIL import Image, ImageFilter


WIDTH, HEIGHT = 512, 256
MATERIALS = (
    "forest_moss",
    "academy_basalt_pavers",
    "training_sand",
    "stone_flagstones",
    "cracked_basalt",
)


def find_source(directory, name):
    filename = f"{name}.png"
    original = directory / filename
    if original.is_file():
        return original
    # Uploaded source files can have an attachment-order prefix such as 14-.
    matches = sorted(directory.glob(f"[0-9]*-{filename}"))
    if len(matches) != 1:
        raise ValueError(f"Expected exactly one source file for {filename} in {directory}")
    return matches[0]


def extend_edges(image, border):
    width, height = image.size
    padded = Image.new("RGB", (width + 2 * border, height + 2 * border))
    padded.paste(image, (border, border))
    left = image.crop((0, 0, 1, height)).resize((border, height))
    right = image.crop((width - 1, 0, width, height)).resize((border, height))
    padded.paste(left, (0, border))
    padded.paste(right, (width + border, border))
    top = padded.crop((0, border, padded.width, border + 1)).resize((padded.width, border))
    bottom = padded.crop((0, border + height - 1, padded.width, border + height))
    padded.paste(top, (0, 0))
    padded.paste(bottom.resize((padded.width, border)), (0, border + height))
    return padded


def diamond_alpha():
    # At each scanline the analytic diamond supplies two clipping bounds.
    # Keep fully covered pixels opaque and only soften the shared-edge pixels.
    samples = 4
    mask = bytearray()
    for y in range(HEIGHT):
        coverage = [0.0] * WIDTH
        for sample in range(samples):
            offset = (sample + 0.5) / samples
            half_width = (1 - abs((y + offset) * 2 / HEIGHT - 1)) * WIDTH / 2
            left = WIDTH / 2 - half_width
            right = WIDTH / 2 + half_width
            for x in range(int(left), min(WIDTH, int(right) + 1)):
                coverage[x] += min(right, x + 1) - max(left, x)
        mask.extend(round(area * 255 / samples) for area in coverage)
    # A one-texel overlap keeps filtered, adjacent sprites from showing a dark
    # gap where their translucent edge coverage would otherwise compound.
    return Image.frombytes("L", (WIDTH, HEIGHT), bytes(mask)).filter(ImageFilter.MaxFilter(3))


def project(image, alpha):
    if image.width != image.height:
        raise ValueError("Expected a square material texture")
    # The square source occupies the four corners of an isometric diamond.
    # Sample away from the source edge so fractional-alpha pixels keep their color.
    border = 16
    padded = extend_edges(image.convert("RGB"), border)
    source = image.width
    projected = padded.transform(
        (WIDTH, HEIGHT),
        Image.Transform.AFFINE,
        (source / WIDTH, source / HEIGHT, border - source / 2,
         -source / WIDTH, source / HEIGHT, border + source / 2),
        resample=Image.Resampling.BICUBIC,
    )
    projected.putalpha(alpha)
    return projected


def main():
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("materials", type=Path, help="Directory of the attached original material PNGs")
    parser.add_argument("output", type=Path, help="Directory for the derived isometric tile PNGs")
    args = parser.parse_args()
    sources = [(name, find_source(args.materials, name)) for name in MATERIALS]
    alpha = diamond_alpha()
    args.output.mkdir(parents=True, exist_ok=True)
    for name, source in sources:
        with Image.open(source) as image:
            projected = project(image, alpha)
        path = args.output / f"{name}.png"
        projected.save(path, optimize=True)
        print(f"{source.name} -> {path}")


if __name__ == "__main__":
    main()
