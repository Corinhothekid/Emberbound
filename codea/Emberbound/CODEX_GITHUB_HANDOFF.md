# Codex handoff — 2D Emberbound Codea

The canonical game-asset root in this repository is `codea/Emberbound/`. Do not use the root browser/3D assets for the new 2D Codea project.

1. Inspect the existing local Emberbound Codea project and preserve its actual Lua tabs and map layouts.
2. Use these exact source files from the asset root:
   - `AssetManifest.json`: world objects, terrain, materials, masks, academy expansion and source art.
   - `world_map.json` and `avarenne_base.png`: geography and canonical map reference.
   - `Realm_Asset_Palettes.json`: realm palette bindings.
   - `CadetAnimationManifest.json`: actual motion atlas assets, frame rectangles, anchors, directions and speeds.
   - `cadets.json`: original appearance options.
   - `CadetMotionQueue.json`: production backlog; do not treat queued jobs as present files.
3. Copy or sync these exact relative asset paths into the active local project asset directory. If Codea's import layout differs, adapt the resolver to the actual local paths. Never flatten imports without an explicit mapping.
4. Run `python3 codea/Emberbound/validate_assets.py` from the repository root (or run the script by absolute path) to audit the asset pack before integration. A successful result verifies file existence and recorded sprite SHA-256 hashes, not an in-device game test.
5. Follow `CODEX_Emberbound_Local_Project.txt` for integrating playable movement. Retain the seven realms, existing courtyard, architecture and patrol walkways. The current device's Lua code is not included in this asset handoff; use its actual local source files and do not manufacture a replacement viewer from the art alone.
