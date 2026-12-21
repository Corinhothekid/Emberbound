AW = AW or {}
AW.Layouts = AW.Layouts or {}

local layout = {
    id = "crownreach", name = "Crownreach",
    width = 47, height = 43,
    spawn = {x = 23, y = 20, zoom = 0.52},
    overviewZoom = 0.25,
    default = {ground = "terrain.grass", z = 0},
    layers = {}, objects = {}, sites = {},
    roads = {
        {id = "capital_avenue", centerline = {{23, 12}, {23, 35}}},
        {id = "capital_cross_street", centerline = {{3, 16}, {47, 16}}},
        {id = "west_field_lane", centerline = {{10, 12}, {10, 43}}},
        {id = "east_mill_lane", centerline = {{36, 12}, {36, 43}}},
        {id = "southern_farm_road", centerline = {{1, 33}, {47, 33}}}
    },
    rivers = {
        {id = "capital_river", centerline = {
            {1, 25}, {5, 25}, {6, 24}, {11, 24}, {12, 23}, {17, 23},
            {18, 24}, {24, 24}, {25, 26}, {30, 26}, {31, 27}, {36, 27},
            {37, 26}, {42, 26}, {43, 25}, {47, 25}
        }},
        {id = "east_tributary", centerline = {{44, 1}, {44, 7}, {45, 8}, {45, 24}}}
    },
    points = {
        {kind = "entrance", siteId = "castle_grounds", x = 23, y = 12},
        {kind = "entrance", siteId = "river_village", x = 22, y = 30},
        {kind = "npc", siteId = "market_districts", x = 30, y = 19},
        {kind = "encounter", siteId = "farmland", x = 10, y = 37}
    },
    note = "Royal precincts, city streets and the farmland beyond the river."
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

-- Castle terrace, formal grounds, and the city districts on the lower level.
ground("golden_meadow", 2, 2, 11, 12)
ground("golden_meadow", 35, 2, 12, 13)
ground(nil, 13, 2, 22, 11, 1)
ground("limestone_paving", 15, 3, 18, 8)
ground("palace_marble", 20, 3, 8, 8)
ground("limestone_paving", 13, 11, 22, 2)
ground("limestone_paving", 21, 13, 6, 8)
ground("clay_brick_paving", 4, 14, 15, 7)
ground("clay_brick_paving", 29, 14, 15, 6)
ground("limestone_paving", 3, 16, 42, 2)
ground("limestone_paving", 9, 12, 2, 10)
ground("limestone_paving", 35, 12, 2, 14)
ground("clay_brick_paving", 15, 18, 6, 4)
ground("clay_brick_paving", 27, 18, 7, 4)
ground("palace_marble", 21, 18, 6, 4)

-- Riverbank runs are ordered from west to east. Crossing heads sit on land.
local bends = {
    {1, 5, 24}, {6, 11, 23}, {12, 17, 22}, {18, 24, 23},
    {25, 30, 25}, {31, 36, 26}, {37, 42, 25}, {43, 47, 24}
}
for _, run in ipairs(bends) do
    local x, lastX, y = table.unpack(run)
    ground("golden_meadow", x, y - 1, lastX - x + 1, 5)
    ground("river_water", x, y, lastX - x + 1, 3)
end
-- The eastern tributary threads down from the wooded margin into the main river.
ground("river_water", 44, 1, 2, 7)
ground("river_water", 45, 7, 2, 8)
ground("river_water", 45, 14, 2, 10)
ground("river_water", 45, 23, 2, 2)
ground("limestone_paving", 9, 21, 2, 2)
ground("limestone_paving", 22, 21, 3, 2)
ground("limestone_paving", 35, 24, 2, 2)
ground("limestone_paving", 47, 16, 1, 2)
ground("compact_dirt", 9, 26, 2, 18)
ground("limestone_paving", 22, 26, 3, 9)
ground("limestone_paving", 35, 29, 2, 5)

-- Farm access lanes, field strips, and settlements on the southern bank.
ground("golden_meadow", 2, 28, 19, 15)
ground("golden_meadow", 25, 35, 10, 8)
ground("compact_dirt", 1, 33, 47, 2)
ground("compact_dirt", 9, 27, 2, 17)
ground("compact_dirt", 17, 30, 2, 14)
ground("compact_dirt", 35, 34, 2, 10)
ground("compact_dirt", 22, 35, 3, 9)
for _, field in ipairs({
    {3, 29, 5, 3}, {11, 29, 5, 3}, {3, 36, 5, 6}, {11, 36, 5, 6},
    {19, 36, 2, 6}, {27, 36, 7, 3}, {27, 40, 7, 3}
}) do
    ground("farmland", table.unpack(field))
end
ground("clay_brick_paving", 36, 31, 9, 5)
ground("clay_brick_paving", 20, 29, 8, 3)
ground("limestone_paving", 21, 29, 5, 3)

place("building.royal_castle", {{23, 5}})
place("building.castle_gate", {{23, 11}})
place("prop.stone_wall", {
    {14, 4}, {14, 7}, {14, 10}, {17, 3}, {19, 3}, {27, 3}, {30, 3},
    {33, 4}, {33, 7}, {33, 10}, {18, 11}, {20, 11}, {26, 11}, {29, 11}
})
place("prop.banner", {{21, 10}, {25, 10}, {21, 17}, {26, 17}})
place("prop.fountain", {{23, 19}})
place("building.royal_city_house", {
    {5, 13}, {7, 14}, {12, 13}, {15, 14}, {18, 14},
    {4, 19}, {7, 20}, {12, 20}, {13, 18},
    {29, 14}, {32, 14}, {38, 14}, {41, 14}, {43, 13},
    {38, 19}, {41, 19}, {44, 19}
})
place("building.market_stall", {
    {16, 18}, {17, 20}, {19, 19}, {20, 21},
    {28, 18}, {29, 20}, {31, 19}, {33, 20}
})
place("prop.lamppost", {{8, 16}, {14, 16}, {21, 14}, {26, 14}, {34, 16}, {37, 17}})
place("building.stone_bridge", {{10, 24}, {23, 24}, {36, 27}, {46, 16}})
place("building.water_mill", {{32, 29}})
place("building.village_house", {
    {20, 29}, {25, 28}, {26, 30}, {24, 33},
    {36, 31}, {39, 31}, {42, 31}, {44, 33}, {39, 37}, {42, 36}, {44, 38}
})
place("building.barn", {{7, 36}, {14, 29}, {31, 40}})
place("prop.well", {{21, 31}, {40, 34}})
place("prop.crate", {{18, 20}, {30, 20}, {31, 30}, {35, 29}, {42, 34}})
place("prop.fence", {
    {3, 28}, {5, 28}, {7, 28}, {12, 32}, {15, 32}, {2, 37}, {2, 40},
    {5, 42}, {7, 42}, {12, 42}, {15, 42}, {27, 36}, {30, 36}, {34, 37}
})
place("prop.tree", {
    {3, 3}, {6, 5}, {9, 3}, {11, 6}, {11, 10}, {16, 6}, {31, 6}, {36, 8},
    {37, 4}, {40, 7}, {42, 3}, {43, 5}, {44, 10}, {3, 10}, {5, 11},
    {1, 21}, {5, 22}, {15, 25}, {18, 26}, {27, 24}, {40, 23}, {44, 22},
    {3, 27}, {6, 27}, {17, 28}, {28, 31}, {45, 30}, {46, 34}, {46, 39}
})

site("castle_grounds", "Castle Grounds", 23, 8,
    "A formal terrace of marble and limestone leads up from the capital to the royal castle.", "landmark")
site("valecrown", "Valecrown", 23, 17,
    "The capital's main avenue links the castle gate, the public square and the central river crossing.", "district")
site("west_residential", "West Residential Streets", 10, 16,
    "Brick lanes and regular house plots sit just off the capital avenue.", "district")
site("east_residential", "East Residential Streets", 39, 16,
    "Stone paths branch into the quieter residential lanes beyond the market.", "district")
site("market_districts", "Market Districts", 29, 19,
    "Two market courts share the square by the fountain. Smaller stalls face the side streets.", "district")
site("central_crossing", "Capital River Crossing", 23, 24,
    "Three stone crossings connect Crownreach's banks. The center bridge meets the capital avenue.", "crossing")
site("west_crossing", "West Field Bridge", 10, 24,
    "This crossing joins the western streets to the field road.", "crossing")
site("east_crossing", "East Mill Bridge", 36, 27,
    "The river bends below the streets before reaching the mill lane and the eastern village.", "crossing")
site("east_tributary", "East Tributary", 46, 16,
    "A short bridge spans the smaller river before it joins the main watercourse below the city.", "crossing")
site("river_village", "Riverside Village", 22, 30,
    "A well and a short paved lane serve the cluster of houses on the southern bank.", "settlement")
site("farm_village", "Farm Village", 40, 34,
    "Houses, yards and a well mark the meeting of the farm road and the east crossing.", "settlement")
site("farmland", "Farmland", 12, 38,
    "Long field strips, low fences and cart lanes spread over the level ground south of the river.", "landmark")

AW.Layouts.crownreach = layout
