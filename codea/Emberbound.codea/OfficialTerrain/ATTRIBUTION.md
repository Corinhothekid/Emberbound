# Academy ground tiles

These five sprites come from the Emberbound materials supplied with the project request. The bake projects each 1024 × 1024 source into a transparent 512 × 256 isometric diamond. Codea draws it at 128 × 64 world units with a centered anchor. A one-texel edge overlap reduces seams during filtering.

| Supplied material | Academy role |
| --- | --- |
| `forest_moss.png` | Grass and moss |
| `academy_basalt_pavers.png` | Basalt Court paths |
| `training_sand.png` | Training yard and arena |
| `stone_flagstones.png` | Interior floors |
| `cracked_basalt.png` | Roost floor |

The original materials retain their filenames and contents. The derived sprites live in this project folder. Use `tools/bake_terrain.py` with the source materials and Pillow to regenerate them.
