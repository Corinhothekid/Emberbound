AW = AW or {}
AW.Layouts = AW.Layouts or {}

local layout = {
    id = "frostveil", name = "Frostveil",
    width = 45, height = 42,
    spawn = {x = 20, y = 32, zoom = 0.49},
    overviewZoom = 0.25,
    default = {ground = "terrain.snow", z = 0},
    layers = {}, objects = {}, sites = {},
    roads = {
        {id = "mountain_road", centerline = {
            {12, 12}, {12, 14}, {14, 14}, {14, 15}, {16, 15}, {16, 23}, {18, 23}, {18, 32}
        }},
        {id = "woodland_lane", centerline = {{7, 31}, {7, 27}, {18, 27}}},
        {id = "shore_road", centerline = {
            {21, 32}, {25, 32}, {25, 34}, {33, 34}, {33, 32}, {40, 32}, {40, 26},
            {42, 26}, {42, 23}, {44, 23}, {44, 17}, {43, 17}, {43, 12}, {34, 12}, {34, 8}
        }},
        {id = "south_pine_lane", centerline = {{4, 37}, {24, 37}}}
    },
    rivers = {},
    points = {
        {kind = "entrance", siteId = "winterwatch", x = 34, y = 10},
        {kind = "entrance", siteId = "mountain_village", x = 10, y = 13},
        {kind = "npc", siteId = "lakeside_settlement", x = 21, y = 33},
        {kind = "encounter", siteId = "south_forest", x = 19, y = 37}
    },
    note = "Lakeside homes, pine country, mountain roads and the northern ramparts."
}

local function ground(material, x, y, w, h, z)
    layout.layers[#layout.layers + 1] = {
        ground = material and ("terrain." .. material), x = x, y = y, w = w, h = h, z = z
    }
end

local function place(art, positions)
    for _, position in ipairs(positions) do
        layout.objects[#layout.objects + 1] = {
            id = art .. "_" .. (#layout.objects + 1),
            art = art, x = position[1], y = position[2]
        }
    end
end

local function site(id, name, x, y, text, kind)
    layout.sites[#layout.sites + 1] = {id = id, name = name, x = x, y = y, text = text, kind = kind}
end

-- Terraces in the northwest let the village occupy a distinct mountain shelf.
ground(nil, 1, 1, 18, 18, 1)
ground(nil, 1, 1, 15, 14, 2)
ground(nil, 1, 1, 12, 10, 3)
ground("mountain_bedrock", 1, 1, 10, 5, 4)
ground("mountain_bedrock", 1, 6, 4, 7, 3)
ground("mountain_bedrock", 11, 2, 5, 4)
ground("mountain_bedrock", 8, 8, 6, 2)
ground("frozen_lake", 6, 4, 3, 2, 4)
ground("frozen_lake", 7, 6, 2, 1, 4)
ground("snow", 3, 19, 11, 4, 1)
ground("compact_snow", 5, 11, 9, 3)
ground("compact_snow", 8, 13, 7, 3)
ground("compact_snow", 5, 16, 7, 3)
ground("compact_snow", 10, 18, 4, 3)
ground("compact_snow", 13, 15, 4, 6)
ground("compact_snow", 15, 20, 3, 5)
ground("compact_snow", 17, 23, 3, 9)

-- The lake follows an irregular basin with several inlets and a raised islet.
local shore = {
    {26, 13, 9, 1}, {24, 14, 13, 1}, {23, 15, 17, 2},
    {21, 17, 21, 2}, {20, 19, 24, 2}, {21, 21, 23, 2},
    {21, 23, 21, 2}, {22, 25, 18, 2}, {24, 27, 13, 1},
    {25, 28, 9, 1}, {27, 29, 5, 1}
}
for _, span in ipairs(shore) do ground("frozen_lake", table.unpack(span)) end
ground("snow", 32, 19, 2, 3, 1)
ground("snow", 33, 18, 1, 1, 1)

-- The ramparts stand above the north shore and a separate high watchpost
-- overlooks the eastern approach.
ground(nil, 23, 1, 21, 11, 1)
ground(nil, 27, 1, 14, 7, 2)
ground("mountain_bedrock", 26, 1, 17, 2)
ground("compact_snow", 29, 4, 11, 4)
ground("compact_snow", 32, 8, 4, 5)
ground("compact_snow", 35, 11, 8, 2)
ground("compact_snow", 42, 12, 2, 6)
ground(nil, 43, 13, 3, 4, 1)
ground("mountain_bedrock", 44, 13, 2, 2)

-- Packed routes connect settlement yards around the southwest shore.
ground("compact_snow", 9, 26, 10, 2)
ground("compact_snow", 5, 26, 6, 7)
ground("compact_snow", 12, 31, 18, 3)
ground("compact_snow", 19, 33, 6, 5)
ground("compact_snow", 24, 34, 10, 2)
ground("compact_snow", 31, 31, 9, 5)
ground("compact_snow", 39, 26, 4, 7)
ground("compact_snow", 41, 23, 3, 3)
ground("compact_snow", 44, 17, 2, 7)
ground("compact_snow", 4, 37, 21, 2)

-- Lodge anchors sit at the front corners of 3×3 lots. Keep both village
-- centers and the upper road between the plots.
place("building.mountain_chalet", {
    {7, 10}, {11, 10}, {15, 11}, {7, 14},
    {5, 18}, {13, 18}, {7, 22}, {11, 22}
})
place("building.snow_cottage", {
    {5, 25}, {7, 28}, {9, 29}, {8, 31}, {4, 30},
    {13, 30}, {16, 33}, {19, 35}, {23, 36}, {25, 32}, {27, 35},
    {32, 32}, {35, 32}, {36, 34}, {39, 34}
})
place("building.northern_fort", {{34, 5}})
place("building.fort_gate", {{34, 9}})
place("building.watchtower", {{28, 4}, {40, 4}, {44, 15}})
place("prop.snowy_wall", {
    {28, 6}, {28, 8}, {30, 9}, {32, 9}, {36, 9}, {38, 9}, {40, 8}, {40, 6},
    {30, 3}, {32, 3}, {36, 3}, {38, 3}, {43, 14}, {44, 13}
})
place("prop.torch", {{33, 10}, {35, 10}, {29, 7}, {39, 7}, {43, 16}, {12, 14}, {22, 34}})
place("prop.crate", {{7, 27}, {13, 13}, {20, 33}, {26, 35}, {32, 8}, {35, 8}})
place("prop.ice_boulder", {
    {3, 4}, {5, 4}, {11, 6}, {3, 8}, {4, 14}, {14, 8},
    {17, 13}, {20, 17}, {23, 24}, {28, 14}, {32, 20}, {36, 27}, {42, 25},
    {2, 38}, {13, 41}, {28, 40}, {43, 39}
})
place("prop.snow_pine", {
    {1, 11}, {2, 13}, {2, 15}, {2, 16}, {2, 18}, {5, 19}, {3, 21}, {4, 23},
    {7, 19}, {8, 19}, {8, 23}, {10, 23}, {12, 22}, {1, 23}, {2, 25}, {2, 29},
    {16, 3}, {18, 3}, {19, 5}, {21, 4}, {20, 8}, {22, 9}, {17, 10},
    {21, 11}, {23, 12}, {19, 14}, {18, 16}, {19, 19}, {22, 15},
    {24, 4}, {24, 7}, {26, 10}, {27, 11}, {40, 11}, {43, 8}, {45, 10},
    {2, 33}, {4, 34}, {6, 35}, {8, 34}, {10, 36}, {13, 36}, {16, 36},
    {2, 40}, {5, 40}, {7, 41}, {9, 39}, {12, 40}, {15, 41}, {17, 39},
    {21, 40}, {23, 40}, {25, 39}, {27, 38}, {30, 39}, {32, 40}, {34, 38},
    {37, 37}, {38, 41}, {40, 39}, {41, 36}, {43, 33}, {44, 36}, {45, 41}
})

site("mountain_village", "Upper Mountain Village", 10, 12,
    "Chalets occupy a shelf below the exposed bedrock. The packed road descends in short stages.", "settlement")
site("lower_mountain_village", "Lower Mountain Village", 8, 17,
    "A second cluster of chalets sits one terrace below the mountain road, above the pines.", "settlement")
site("woodland_settlement", "Woodland Settlement", 7, 27,
    "Snow-covered cottages gather in a clearing at the end of the forest lane.", "settlement")
site("lakeside_settlement", "Lakeside Settlement", 23, 32,
    "Cottages line a packed road that follows the south shore of the frozen lake.", "settlement")
site("frozen_lake", "Frozen Lake", 29, 23,
    "The long basin narrows at its southern end. A small, snow-covered island rises above the ice.", "landmark")
site("frozen_tarn", "Frozen Mountain Tarn", 7, 5,
    "A smaller lake is held high in a hollow among the exposed mountain stones.", "landmark")
site("north_forest", "Northern Pine Forest", 20, 8,
    "The trees thin where the woodland meets the high road and the fort terrace.", "landmark")
site("south_forest", "Southern Pine Forest", 12, 39,
    "Dense ranks of pines shelter the lower settlements and continue across the south valley.", "landmark")
site("winterwatch", "Winterwatch", 34, 7,
    "A gate, stone ramparts and two watchtowers enclose the fort above the northern bank.", "landmark")
site("east_watchpost", "East Watchpost", 44, 16,
    "A tower and short wall overlook the shoreline road beyond the fort.", "landmark")

AW.Layouts.frostveil = layout
