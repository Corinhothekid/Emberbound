# Emberbound — Codea asset handoff

This is the 2D tactical RPG asset root for the existing local Codea project. The separate browser/3D game in this repository is preserved.

## Start here
Give Codex this folder and `CODEX_Emberbound_Local_Project.txt`. In the active local project, use the asset directory containing the supplied manifests as the source of truth; don't create another project or replace existing Lua tabs. Match the actual local import paths.

## World
- `AssetManifest.json`: latest combined world asset manifest (435 runtime PNGs).
- `Runtime/`: original terrain, transitions, buildings, scenery and other world sprites.
- `Sprites/`: additional academy fortress and patrol-walkway art.
- `Materials/` and `Masks/`: source textures and transition masks.
- `avarenne_base.png`, `world_map.json`: canonical atlas reference and world geography.
- `Realm_Asset_Palettes.json`: realm palette data.
- `QA_Report.json` and `README_IMPORT.txt`: original packaging notes; not proof of an in-device run.

## Characters
- `CadetAnimationManifest.json`: 12 transparent atlas PNGs, 96 frames. Idle, walk and run in four facings for two initial appearances.
- `CadetMotionQueue.json`: remaining motion-production backlog, not a runtime image catalog.
- `cadets.json` and `Runtime/Cadets/*.png`: original 24 static appearance references.
- `Runtime/Cadets/Motion/`: character atlas PNG files.

Keep relative paths. Merge the relevant catalogs into the active local Codea asset resolver and check file existence before loading. No current-device Lua project is provided, and this folder is not a standalone Codea game. It does not implement movement or combat.
