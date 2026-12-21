# Avarenne World Viewer changelog

## 0.3.0 — Grand Courtyard

- Expanded Emberbound Academy to 128×128 logical tiles around a level, unobstructed 48×48 basalt and flagstone Grand Courtyard.
- Framed the court with six wing towers, the command citadel, elevated observation balconies, and grand staircases assembled from official academy artwork.
- Added four inactive 16×16 landing footprints with an optional layer for inspection. **Academy** now opens at the courtyard.
- Preserved the continuous Crestbridge connection to the foothills and wilderness.

## 0.2.0 — Connected realm expansion

- Expanded into 21 zones with a 96×96 Academy, six 128×128 realm hubs, seven 192×192 outdoor zones, and seven 256×256 wilderness zones.
- Joined detailed maps with 14 reciprocal connections rendered on continuous realm surfaces. The supplied atlas and settlement jumps remain available.
- Added 70 inactive encounter areas with typed encounters, bounds, levels, difficulty, and suggested spawn points.
- Added the **Zones** menu, encounter overlays, and a wide-zoom overview. Normal views continue to stream terrain with the existing renderer and cache limits.

## 0.1.1

- Removed obsolete Codea orientation and display-mode calls.
- Added startup checks and a recovery path for missing tabs whose source files are still in the viewer project.
- Packaged the download as a single Codea project and verified its tab list.

## 0.1.0 — Phase One

- Added a standalone landscape Codea viewer alongside First Formation.
- Built a connected isometric atlas from the supplied locators and route traces, with seven detailed realm maps and a complete academy site layout.
- Added official Runtime manifest loading, seven regional palettes, real tile dimensions, terrain transitions, elevation artwork, and a suggested collision overlay.
- Added bounded chunk and texture caches, off-screen culling, depth sorting, realm lighting, and cast shadows.
- Added drag, pinch, realm and site jumps, academy shortcut, reset, map layers, and on-device asset diagnostics.
- Added automated Lua checks with the three supplied JSON files and mocked Codea draw calls.
