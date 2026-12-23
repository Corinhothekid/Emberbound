# Codea asset integration — current Avarenne viewer

Use the existing `codea/avarenne-world` branch and the complete project in `codea-world/AvarenneWorld.codea`. The supplied files are embedded in `codea-world/AvarenneWorld.codea/EmberboundWorldAssets/`, which the existing `AW.Assets` loader already recognizes as a project-local pack. The main branch also retains the source asset catalog under `codea/Emberbound/`.

Do not use the root 3D web prototype or the older First Formation project as the source for the Avarenne viewer. Keep the current Lua tabs and Info.plist.

- Load the embedded `AssetManifest.json` (435 world runtime records), `world_map.json`, and `Realm_Asset_Palettes.json`.
- Read `CadetAnimationManifest.json` for actual motion atlases and `cadets.json` for the 24 static previews.
- `CadetMotionQueue.json` is production metadata only.
- The original 76 fortress images retain their authoritative `Sprites/` paths. Identical `Runtime/Sprites/` aliases are also supplied in this project because the legacy `Assets.lua` prepends `Runtime/` to unfamiliar prefixes and currently reads only Runtime textures. This preserves the manifest's original paths while supporting the existing loader.
- The existing loader searches Codea Documents before project assets. To prevent an old external pack from winning, Codex should explicitly select the project's `asset.EmberboundWorldAssets` pack (the loader exposes a requestedRoot option; inspect its constructor and current setup), log the actual selected source, and test that the updated 435 runtime records and fortress sprites resolve. Do not silently fall back to the stale external pack.
- Keep the original world layouts and use the updated manifest for role binding where appropriate. Inspect the missing-art report against actual new IDs, not old assumptions.
- Follow the embedded `CODEX_Emberbound_Local_Project.txt` for player locomotion. No new movement implementation is part of this asset upload.
- Run the embedded `validate_assets.py` on the pack from the workspace; then run the existing viewer tests and verify the project in Codea on device. The file audit verifies paths and motion hashes, not in-device rendering.
