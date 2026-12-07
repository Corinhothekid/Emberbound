import json
import sys

import numpy as np
from PIL import Image
from scipy.ndimage import binary_closing, binary_fill_holes, distance_transform_edt, label

source, image_path, profile_path, gender = sys.argv[1:]
image = np.array(Image.open(source).convert("RGB"))
height, width = image.shape[:2]
low = image.min(axis=2)
high = image.max(axis=2)
foreground = (low < 127) | (high.astype(int) - low > 17)
foreground = binary_closing(foreground, iterations=2)
components, count = label(foreground)
sizes = np.bincount(components.ravel())
sizes[0] = 0
foreground = binary_fill_holes(components == sizes.argmax())
rows, columns = np.nonzero(foreground)
top, bottom = int(rows.min()), int(rows.max())
mid = int(round(np.median(columns[(rows > bottom - 110) & (rows < bottom - 15)])))
if gender == "male":
    mid = 410
else:
    mid = 402
left = np.full(height, mid, dtype=int)
right = np.full(height, mid, dtype=int)
for row in range(top, bottom+1):
    active = np.flatnonzero(foreground[row])
    if active.size > 1:
        left[row], right[row] = active[0], active[-1]
indices = distance_transform_edt(~foreground, return_distances=False, return_indices=True)
filled = image[indices[0], indices[1]]
rear = filled.copy().astype(float)
# Keep garment values on the reverse, and remove face detail there.
rear *= np.array([.95, .96, 1.0])
for row in range(top, min(height, top + int((bottom-top)*.143))):
    blend = min(1., max(0., (top+(bottom-top)*.146-row)/8.))
    central = (np.arange(width)-mid) / max(mid-left[row], right[row]-mid, 1)
    hair_end = top + (bottom-top) * (.087 + .022*(1-np.square(central)))
    skin = np.array([127., 91., 76.]) if gender == "male" else np.array([154., 112., 94.])
    random = np.random.default_rng(row).uniform(-2.3, 2.3, width)
    hair = np.array([39., 35., 35.])
    hair_noise = (np.cos(np.arange(width)*1.1+row*.06)*1.9+random)
    blend_hair = np.clip((hair_end-row+3)/6, 0, 1)
    color = blend_hair[:,None]*hair + (1-blend_hair[:,None])*skin
    color += (random + hair_noise*(blend_hair*.6))[:,None]
    rear[row] = rear[row]*(1-blend) + color*blend
atlas = np.concatenate([filled, np.clip(rear,0,255).astype(np.uint8)], axis=1)
Image.fromarray(atlas).save(image_path, quality=93, subsampling=0)
with open(profile_path, "w") as f:
    json.dump({"top": top, "bottom": bottom, "mid": mid, "left": left.tolist(), "right": right.tolist(), "width": width, "height": height}, f)
