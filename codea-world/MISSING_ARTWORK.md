# Avarenne environment asset audit

The supplied v2 manifest indexes **359 Runtime PNG paths** and **48 material paths**. The three official JSON files were checked and are bundled unchanged. The workspace upload contains those files and the earlier 28 flat material PNGs. The device's Runtime PNGs and referenced `avarenne_base.png` were unavailable to this workspace. **Assets** performs the file audit against the selected Codea asset root. No environments in this viewer use generated substitute artwork.

The following layout roles have no confirmed match in the supplied Runtime manifest. These are requests for suitable additions or explicit bindings to artwork already installed locally.

| Realm | Unresolved scene roles |
| --- | --- |
| Crownreach | Royal castle keep, masonry bridge, watermill, royal banner |
| Caldrath Peaks | Waterfall sprite, stone marker |
| Frostveil | Northern fort, fort gate, snow wall, winter torch |
| Thornwood | All authored scene roles match manifest IDs |
| Stormreach Coast | All authored scene roles match manifest IDs |
| Sunfields | Windmill, crop rows |
| Ashen Marches | Ruined house, volcanic crossing bridge, ruined wall, volcanic vent |

The royal and civic grounds use their available paving and street artwork. Academy gates reuse the official town gatehouse. Academy administration uses the civic hall. The arena uses the training pavilion beside its training terrace. The mess hall and six wing headquarters reuse the dormitory and classroom artwork. Dedicated academy gate, administration, arena, mess and wing frontage sprites would distinguish those facilities. The waterfall positions are in the layout. Their watercourse and exposed cliff faces use available artwork. The Ashen channel is built as a dry basalt ravine. A future active channel would need official lava art.

The expanded Caldrath Foothills and Wilderness share the existing waterfall art gap. Cave and dungeon entrances use existing cliff faces, ruin arches, or building exteriors as landmarks. Their locations and approaches are inspectable, with interiors reserved for future work.

The Grand Courtyard uses the official basalt pavers, stone flagstones, watchtowers, stair pieces, and parapets. The command citadel uses the Grand Hall artwork as part of its composition. The observation balconies are built from raised paving and stone parapets. Dedicated citadel and balcony sprites and individual wing tower variants are absent from the manifest.

The official world map marks boundaries as undecided and routes as approximate. The atlas preserves the route traces and locator positions. Final coastline matching would require the referenced base map or more detailed geography.
