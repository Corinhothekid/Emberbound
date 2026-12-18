# Cadet sprites

`CadetMale.png` and `CadetFemale.png` render grounded idle poses from Emberbound's existing textured, rigged cadet models. The sprites preserve the mesh geometry, poses, and texture artwork. The Codea adaptation adds an orthographic 30° camera, lighting, and a transparent background.

The underlying models were generated with Meshy using original Emberbound reference art and are licensed under CC BY 4.0. The existing project credits Emberbound's modifications to the textures, mesh, scale, and rigs. [Original attribution](https://github.com/Corinhothekid/Emberbound/blob/880dc4dd270b4d4ce42443c16bb493fff8d0e704/assets/ATTRIBUTION.md) · [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)

| Sprite | Original GLB | Meshy task |
| --- | --- | --- |
| CadetMale.png | `cadet-male-8c2a6e253512.glb` | `01a24e46-13ff-7295-bb26-578701cbbafd` |
| CadetFemale.png | `cadet-female-5f876211e3ad.glb` | `01a24e48-1854-700e-8f5f-ad8ef75a4113` |

Both files are 384 × 384 RGBA. The ground origin is at normalized `(0.5, 0.13)` measured from the bottom left. The intended draw size is 112 × 112 world units. The repository's `codea/tools/bake_cadets.py` regenerates both sprites using Blender.
