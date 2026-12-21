# Avarenne World Viewer

This standalone Codea project opens at Emberbound Academy. It contains a scrollable Avarenne terrain atlas and seven detailed realm maps. The atlas follows the supplied realm and settlement locators and route traces. Select a landmark there to open its detailed map. The project contains environment inspection controls and inactive location data for future systems.

## Run in Codea

1. Unzip the release and import or copy the complete `AvarenneWorld.codea` folder into Codea. Keep its Lua tabs, `Info.plist`, and `OfficialData` folder together. Use landscape orientation.
2. Leave the installed asset folders and filenames intact. The viewer checks these Runtime locations in order.

   | Location | Runtime folder |
   | --- | --- |
   | Codea Documents | `asset.documents.EmberboundWorldAssets.Runtime` |
   | Viewer project pack | `asset.EmberboundWorldAssets.Runtime` |
   | Viewer project root | `asset.Runtime` |

   If the files are embedded in a different Codea project, copy that project's unchanged `EmberboundWorldAssets` folder into Codea Documents or the viewer project. The viewer reads an installed manifest from the selected pack when available and includes the supplied v2 manifest for installations containing the Runtime folders alone.
3. Run the viewer. **Assets** lists the selected source, manifest counts, file audit, unbound scene roles, and texture decode errors encountered during scrolling. A role override in `AssetBindings.lua` can use an exact manifest ID or Runtime-relative path. For a realm-specific override, prefix the key with its realm ID and `/`, for example `caldrath_peaks/building.grand_hall`.

## Inspect the world

- Drag with one finger to pan. Pinch to zoom around the gesture. **Reset** returns to the selected map's starting view.
- Open **Realms** and select **Avarenne overview** for the connected atlas, or choose a realm directly.
- Use **Sites** or a visible site label for a settlement, district, or landmark. Selecting an atlas site opens the corresponding realm detail.
- **Academy** returns directly to Emberbound Academy. Its site list includes the wings, grounds, defenses, and Caldrath passes.
- **Layers** toggles the region and site names, isometric grid, and suggested collision footprints.

## World construction

| Realm | Constructed areas |
| --- | --- |
| Crownreach | Valecrown, royal and market precincts, residential streets, farming villages, fields, a river and tributary crossings |
| Caldrath Peaks | Emberbound Academy, Crestbridge, mountain passes, cliffs, tarn and waterfall locations |
| Frostveil | Winterwatch, lower and upper villages, snow forests, lakes and watchposts |
| Thornwood | Silverhollow, Oathroot Ruins, old-growth woodland, hidden paths, river crossings and clearings |
| Stormreach Coast | Seabreak, Beaconwatch, harbor, docks, warehouses, fishing landings and cliffs |
| Sunfields | Brightford trade settlement, golden meadows, farm plots, barns, orchard community, roads and brook |
| Ashen Marches | Blackreach Bastion, abandoned settlement, basalt flats, volcanic basin and mountain pass |

The academy has four approaches and gate positions, the Grand Hall, six numbered wing headquarters, dormitories, classrooms, library, infirmary, armory, mess hall, shops, training yard, arena, roosts, flight and Selection Day terraces, gardens, walls, and watchtower positions. The asset report records shared architecture and the sprites still needed for distinct landmarks.

## Sources and rendering

`OfficialData` retains the three supplied JSON files unchanged. The atlas uses the source's seven realm locators, ten location markers, and ten route polylines. Its render grid assigns a practical scale to unscaled image coordinates. The terrain between those locators, local relief, and the coast edge are authored interpretations. The map data marks precise borders as undecided and some settlement names as proposed. There are no invented political border lines. The atlas is assembled from Runtime terrain and objects, with no dependency on an illustrated background image.

The seven realm Lua files hold local terrain layers, elevation, placements, routes, waterways, and reference points for future entrances, NPCs, and encounters. The model compiles chunks of 16×16 cells as needed. The renderer uses actual manifest dimensions, anchors, transitions, collision footprints, raised tiles and wall faces. Ground sprites are 512×256 and drawn at 128×64 world units. The 72 MiB texture budget caps cached decoded image estimates. The model caps its chunk cache separately.

## Verification

Run `sh tests/run.sh` from this directory. The Lua suites cover the asset loader, chunking, palette resolution, projection, rendering with Codea stubs, and viewer controls. The integration suite uses all three supplied JSON files. Runtime PNG presence, native image decoding and physical-device rendering require the Codea installation that contains the sprites.

See the [missing artwork report](MISSING_ARTWORK.md) and [changelog](CHANGELOG.md).
