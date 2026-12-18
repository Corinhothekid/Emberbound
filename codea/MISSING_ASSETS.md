# Emberbound asset report

The v02 world archive, its `AssetManifest.json`, and the Codea Documents installation were unavailable in the development workspace. The on-device audit can check the reported 359 Runtime assets and 48 material textures once Codea reads the installed manifest. Individual environment files are **unverified**. Use **Diagnostics** on the title screen if the game cannot index the manifest. Missing artwork is omitted from the scene.

The latest upload contains 28 readable 1024×1024 RGB materials with matching pixels at opposite edges. The game includes five derived 512×256 tiles. **Supplied terrain → Enable** on the title screen makes these available to supplement the installed pack or run the chapter with ground artwork. The other 23 materials do not map to this chapter's existing ground roles. Their membership in the reported set of 48 material textures remains unverified. See [source material mapping](Emberbound.codea/OfficialTerrain/ATTRIBUTION.md).

The Codea project includes male and female cadet sprites rendered from the official Emberbound repository's models. The Runtime manifest takes priority where it supplies matching cadet art. The included sprites cover the generic cadet and unnamed sparring role, plus the two player body options. Full visual variants and individual layers remain unverified.

## Check the installed pack

Keep `AssetManifest.json` beside `Runtime` in the existing `EmberboundWorldAssets` folder in Codea Documents. The in-game **Assets** panel reports indexed image counts, missing indexed files and roles, and decode errors for textures requested during gameplay. The file audit opens the manifest's paths without decoding their images. Materials are counted and checked when listed in the manifest. The game draws its environment from Runtime only.

The academy expects the following Runtime roles. Names below describe game usage. The installed file names and manifest IDs determine the bindings.

- **Ground** includes `terrain.grass`, `terrain.stone_path`, `terrain.training_yard`, `terrain.interior_floor`, and `terrain.roost`. The supplied terrain option covers these five base roles. The Runtime ground art and terrain transitions remain unverified.
- **Buildings** use the `building.` prefix with `grand_hall`, `dormitories`, `classrooms`, `library`, `infirmary`, `armory`, `merchant`, `arena`, `mess_hall`, `wing_headquarters`, and `dragon_roosts`.
- **Props** use the `prop.` prefix with `banner`, `barrel`, `bed`, `bench`, `bookshelf`, `crate`, `desk`, `forge`, `market_stall`, `railing`, `rock`, `table`, `torch`, `training_dummy`, and `tree`.
- **Named characters** use `character.general_cademir`, `character.fynn`, `character.seraphina`, `character.rowan`, `character.kade`, `character.liora`, `character.mira`, `character.tamsin`, and `character.merchant`. This list has no bundled replacements.

## Bind differing manifest names

If a role reports no match or an ambiguous match, edit the included `AssetBindings` tab with role keys and values copied from the actual manifest. Run the project again after editing the table. Use the exact manifest ID or its Runtime-relative file path. For example, a manifest that identifies the meadow art as `academy_meadow_a` uses this override.

```lua
EB = EB or {}
EB.AssetBindings = {
    ["terrain.grass"] = "academy_meadow_a",
}
```

The adapter uses explicit manifest draw sizes when available. It uses 128×64 world units for ground and transition tiles and retains the 512×256 texture dimensions. Non-ground art with pixel dimensions alone uses a 4:1 pixel-to-world ratio. Explicit anchors take priority. The adapter treats unspecified numeric pixel-anchor origins as top-left and unspecified normalized-anchor origins as bottom-left. With no anchor metadata it uses the tile center for ground and the bottom center for other art. Suggested rectangular footprints and cell lists are read in grid units when present. The game uses authored map footprints for entries without supported collision metadata.

## Cadet appearance bindings

Complete Runtime appearance sprites use the form `character.cadet_<body>.variant.<skin>.<hairstyle>.<hair_color>.<eyes>.<facial_hair>.<clothing>`. Use lowercase values with spaces replaced by underscores. For example, `character.cadet_female.variant.olive.braided.copper.green.none.field_uniform`.

When a complete variant is unavailable, the renderer can layer optional Runtime assets over `character.cadet_<body>` if they share its canvas, world dimensions, and anchor. The role endings are

- `.layer.skin.<skin>`
- `.layer.eyes.<eyes>`
- `.layer.clothing.<clothing>`
- `.layer.hair.<hairstyle>.<hair_color>`
- `.layer.facial_hair.<facial_hair>`

The cadet's appearance selections are saved even when artwork for a given value is unavailable. Missing optional layers leave the corresponding part of the base sprite visible.
