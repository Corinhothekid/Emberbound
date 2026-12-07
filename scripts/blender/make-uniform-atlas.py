import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy.ndimage import distance_transform_edt

source, output = sys.argv[1:3]
# The input is a straight-on apparel reference. Remove studio grey by extending
# the nearest dark garment texel so topology differences cannot expose it.
image = Image.open(source).convert('RGB').crop((241, 19, 1294, 997))
image = image.resize((1008, 1008), Image.Resampling.LANCZOS)
pixels = np.asarray(image).astype(np.float32)
mask = np.max(pixels, axis=2) < 164
distances, nearest = distance_transform_edt(~mask, return_indices=True)
edge = pixels[tuple(nearest)]
rng = np.random.default_rng(26319)
grain = rng.normal(0, 2.6, (1008, 1008, 1))
base = np.array([48, 45, 41], np.float32) + grain
coverage = np.clip(1 - (distances - 24) / 42, 0, 1)[..., None]
front = np.uint8(np.clip((edge * coverage + base * (1 - coverage)) * 1.17 + 2, 0, 255))
front = Image.fromarray(front, 'RGB')

# The back follows the reference leather palette. Small color variations and
# stitched seams avoid mirroring the front fasteners onto the shoulder blades.
broad = Image.fromarray(np.uint8(rng.integers(24, 150, (44, 44)))).resize(
    (1008, 1008), Image.Resampling.BICUBIC
).filter(ImageFilter.GaussianBlur(5))
tone = (np.asarray(broad, dtype=np.float32)[..., None] - 85) * 0.078
rear = np.uint8(np.clip(base + tone, 0, 255))
back = Image.fromarray(rear, 'RGB')
seam = ImageDraw.Draw(back)
seam.line([(504, 24), (504, 321)], fill=(64, 57, 48), width=3)
seam.line([(506, 24), (506, 321)], fill=(42, 39, 35), width=2)
seam.line([(388, 83), (445, 103), (504, 112), (562, 103), (620, 83)],
          fill=(63, 55, 47), width=3)
seam.line([(412, 322), (504, 332), (596, 322)], fill=(63, 55, 47), width=3)
for side in (-1, 1):
    seam.line([(504 + side * 55, 357), (504 + side * 68, 516),
               (504 + side * 78, 677)], fill=(62, 54, 45), width=3)
    seam.line([(504 + side * 78, 698), (504 + side * 78, 951)],
              fill=(61, 53, 45), width=3)
atlas = Image.new('RGB', (2048, 1024), (49, 46, 41))
atlas.paste(front, (8, 8))
atlas.paste(back, (1032, 8))
atlas.save(output, quality=92, optimize=True)
