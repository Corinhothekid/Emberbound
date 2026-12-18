# Emberbound Codea changelog

## 0.1.1 — Supplied academy terrain

- Verified 28 user-supplied source material textures and baked five into 512×256 isometric ground tiles for the academy and arena.
- Added an opt-in title screen mode to use those tiles for unresolved terrain roles. The installed Runtime art takes priority. Arena labels identify cover and line-of-sight blockers in this mode.
- Added tests for selecting the supplied tiles, drawing the arena, and continuing an existing save.

## 0.1.0 — First Formation

- Added a modular Lua project for Codea with a first-year cadet creator, Basalt Court, academy interiors, named cadets, and the First Formation assessment.
- Added 128×64 isometric projection, pathfinding, elevations, collision, camera tracking, pinch zoom, depth sorting, building occlusion, and viewport culling.
- Added official asset loading from Codea Documents, manifest-based art metadata, a lazy bounded texture cache, and installation diagnostics.
- Added turn-based movement, initiative, action points, attacks and abilities, line of sight, elevation, cover, flanking, statuses, and autonomous opponents and allies.
- Added a quest reward loop, squad recruitment, character progression, equipment, buying and crafting, trust, reputation, and recoverable local save snapshots.
- Added headless verification and Codea installation instructions. Actual world pack fidelity and physical-device verification remain open.
