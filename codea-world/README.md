# Avarenne World Viewer

This standalone Codea project opens at Emberbound Academy’s Grand Courtyard. It contains a scrollable Avarenne atlas and 21 detailed zones grouped into seven realms. The atlas follows the supplied realm and settlement locators and routes. Within each realm, connected zones share one continuous camera and streamed map.

## Run in Codea

1. Extract the ZIP in Files. Copy the complete `AvarenneWorld.codea` package to **On My iPad → Codea** or **On My iPhone → Codea**, then open the package. The viewer opens as a separate project. Keep its Lua tabs, `Info.plist`, and `OfficialData` together.
2. Leave the installed asset folders and filenames intact. The viewer checks these Runtime locations in order.

   | Location | Runtime folder |
   | --- | --- |
   | Codea Documents | `asset.documents.EmberboundWorldAssets.Runtime` |
   | Viewer project pack | `asset.EmberboundWorldAssets.Runtime` |
   | Viewer project root | `asset.Runtime` |

   If the files are embedded in a different Codea project, copy that project's unchanged `EmberboundWorldAssets` folder into Codea Documents or the viewer project. The viewer reads an installed manifest from the selected pack when available and includes the supplied v2 manifest for installations containing the Runtime folders alone.
3. Rotate the device to landscape and run the viewer. **Assets** lists the selected source, manifest counts, file audit, unbound scene roles, and texture decode errors encountered during scrolling. A role override in `AssetBindings.lua` can use an exact manifest ID or Runtime-relative path. For a realm-specific override, prefix the key with its realm ID and `/`, for example `caldrath_peaks/building.grand_hall`.

If the viewer reports missing tabs, reopen the full project package from Files. `Main.lua` depends on the viewer's `Assets`, renderer, atlas, and realm tabs. The installed world sprite folder can stay in Codea Documents.

Choose the Legacy runtime if Codea prompts for a runtime. The renderer uses that runtime's drawing APIs.

## Inspect the world

- Drag with one finger to pan across zone connections. Pinch to zoom around the gesture. **Reset** returns to the current zone's starting view.
- Open **Realms** and select **Avarenne overview** for the connected atlas, or choose a realm directly.
- Open **Zones** for size labels, direct jumps, and a realm-wide overview. At the widest zoom, the viewer shows navigation labels and boundaries. Zoom in to stream the detailed terrain.
- Use **Sites** or a visible site label for a settlement, district, or landmark. Selecting an atlas site opens the corresponding realm detail.
- **Academy** returns directly to the Grand Courtyard. The Caldrath site list includes the command citadel, wing towers, observation balconies, grounds, defenses, and passes.
- **Layers** toggles dragon landing footprints, zone names, region and site names, encounter boundaries, suggested encounter levels, the grid, and collision footprints.

## World construction

| Realm | Hub | Outdoor zone (192×192) | Wilderness (256×256) |
| --- | --- | --- | --- |
| Crownreach | Valecrown and country villages | Crownreach River Plains | Crownreach Outer Country |
| Caldrath Peaks | Emberbound Academy and Crestbridge | Caldrath Foothills | Caldrath Wilderness |
| Frostveil | Winterwatch and mountain settlements | Frostveil Highlands | Frostveil Northern Wilds |
| Thornwood | Silverhollow and Oathroot Ruins | Thornwood River Valleys | Thornwood Deep Forest |
| Stormreach Coast | Seabreak and Beaconwatch | Stormreach Coastal Road | Stormreach Outer Headlands |
| Sunfields | Brightford and Farmlands | Watermeadows | Giltgrass Downs |
| Ashen Marches | Blackreach Bastion and the Pass | Cinderway | Basalt Hollow |

The Academy campus and six other hubs are 128×128 logical tiles. The main approaches continue across 14 reciprocal zone connections.

The academy’s centerpiece is a level 48×48 open-air Grand Courtyard paved in dark basalt and stone flagstone. Six wing towers, raised observation balconies, broad stairs, and the command citadel frame the court. Four clear 16×16 footprints are reserved for future dragon landings, with open space around them for takeoff, parades, ceremonies, and future battles. **Layers → Dragon landing footprints** shows the reservation outlines without occupying any tiles.

The campus also retains four approaches and gate positions, the Grand Hall, dormitories, classrooms, library, infirmary, armory, mess hall, shops, training yard, arena, roosts, flight and Selection Day terraces, gardens, and defenses. The asset report records the official pieces reused in the courtyard architecture.

Caldrath's outer zones add pine forests, grass clearings, ridge trails, rivers, bridge crossings, waterfall locations, abandoned camps, ruins, cave entrances, a remote village, an outpost, and low-level encounter meadows beyond the Academy. The campus itself has no monster encounter areas. Each realm has data for low-level, high-level, rare, elite, group, wandering, dungeon, and boss areas. The 70 areas include a boundary, suggested spawn locations, level range, and difficulty. They are inspection metadata for later development.

## Sources and rendering

`OfficialData` retains the three supplied JSON files unchanged. The atlas uses the source's seven realm locators, ten location markers, and ten route polylines. Its render grid assigns a practical scale to unscaled image coordinates. The terrain between those locators, local relief, and the coast edge are authored interpretations. The map data marks precise borders as undecided and some settlement names as proposed. There are no invented political border lines. The atlas is assembled from Runtime terrain and objects, with no dependency on an illustrated background image.

The realm Lua files store zone origins, portal endpoints, terrain, placed art, routes, waterways, future entrance points, and encounter metadata. The existing renderer uses manifest dimensions, anchors, terrain transitions, collision footprints, raised tiles, and wall faces. Ground sprites are 512×256 and drawn at 128×64 world units. The model compiles 16×16 chunks on demand and caches up to 64. A 72 MiB budget caps cached decoded image estimates.

## Verification

Run `sh tests/run.sh` from this directory. The Lua suites cover the asset loader, chunking, palette resolution, projection, rendering with Codea stubs, and viewer controls. The integration suite uses all three supplied JSON files. Runtime PNG presence, native image decoding and physical-device rendering require the Codea installation that contains the sprites.

See the [missing artwork report](MISSING_ARTWORK.md) and [changelog](CHANGELOG.md).
