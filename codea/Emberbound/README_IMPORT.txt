EMBERBOUND COMPLETE WORLD ASSETS — ACADEMY EXPANSION

Extract the whole ZIP to one directory; do not flatten or rename folders.
AssetManifest.json is the updated merged manifest:
- Runtime/: 359 original runtime PNGs.
- Sprites/: 76 new academy fortress PNGs.
- Materials/ and Masks/: 64 original source textures and transition masks.
- avarenne_base.png and world_map.json: paired canonical world map reference.
- Realm_Asset_Palettes.json: existing palette data.
- QA_Report.json: original base pack report, not an in-engine expansion test.

This is an asset handoff, not a standalone Codea game.
Keep the current project Lua tabs and existing gameplay code. Give Codex the
extracted folder (or this ZIP to extract into its project workspace). Resolve
every manifest path relative to the directory containing AssetManifest.json.
If the actual Codea asset folder uses different names or locations, adapt the
asset resolver or copy the files at the expected paths. Do not overwrite
existing world layouts or source code. No in-device testing performed.
