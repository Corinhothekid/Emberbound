AW = AW or {}
AW.Layouts = AW.Layouts or {}

local function survey(data)
    data.layers, data.tiles, data.objects, data.sites = {}, {}, {}, {}
    data.roads, data.rivers, data.points, data.encounters = {}, {}, {}, {}
    AW.Layouts[data.id] = data
    return data
end

local layout = survey({
    id = "caldrath_peaks",
    name = "Caldrath Peaks",
    zoneName = "Emberbound Academy",
    width = 96,
    height = 96,
    zoneKind = "campus",
    origin = {x = 1, y = 81},
    links = {{to = "caldrath_foothills", x = 96, y = 48, targetX = 1, targetY = 96}},
    default = {ground = "terrain.rock", z = 1},
    spawn = {x = 44, y = 52, zoom = 0.58},
    overviewZoom = 0.065,
    note = "Emberbound Academy occupies a defended mountain terrace. Its eastern supply road follows Crestbridge down to the foothills."
})

local function terrain(x, y, width, height, ground, elevation)
    layout.layers[#layout.layers + 1] = {x = x, y = y, w = width, h = height, ground = ground, z = elevation}
end

local function contours(x, y, radiusX, radiusY, ground, elevation)
    for yy = math.max(1, y - radiusY), math.min(layout.height, y + radiusY) do
        local fraction = (yy - y) / radiusY
        local span = math.floor(radiusX * math.sqrt(1 - fraction * fraction))
        local left = math.max(1, x - span)
        local right = math.min(layout.width, x + span)
        terrain(left, yy, right - left + 1, 1, ground, elevation)
    end
end

local painted = {}
local function pave(x, y, ground, elevation, blocked)
    if x < 1 or x > layout.width or y < 1 or y > layout.height then return end
    local key = (y - 1) * layout.width + x
    local tile = painted[key]
    if not tile then
        tile = {x = x, y = y}
        painted[key] = tile
        layout.tiles[#layout.tiles + 1] = tile
    end
    tile.ground = ground
    if elevation ~= nil then tile.z = elevation end
    if blocked ~= nil then tile.blocked = blocked end
end

local function route(collection, id, points, ground, radius, blocked)
    local centerline = {}
    for index, point in ipairs(points) do centerline[index] = {point[1], point[2]} end
    collection[#collection + 1] = {id = id, centerline = centerline}
    if not ground then return end
    for index = 2, #points do
        local a, b = points[index - 1], points[index]
        local steps = math.max(math.abs(b[1] - a[1]), math.abs(b[2] - a[2]), 1)
        for step = 0, steps do
            local t = step / steps
            local x = math.floor(a[1] + (b[1] - a[1]) * t + 0.5)
            local y = math.floor(a[2] + (b[2] - a[2]) * t + 0.5)
            local elevation = a[3] and b[3] and math.floor(a[3] + (b[3] - a[3]) * t + 0.5)
            for dy = -radius, radius do
                for dx = -radius, radius do pave(x + dx, y + dy, ground, elevation, blocked) end
            end
        end
    end
end

local function bridgeCrossing(id, x, y)
    route(layout.roads, id, {{x - 2, y}, {x, y}, {x + 2, y}})
    for column = x - 2, x + 2 do
        local tile = painted[(y - 1) * layout.width + column]
        tile.blocked, tile.collisionOverride = false, true
    end
end

local function object(id, art, x, y, siteId)
    layout.objects[#layout.objects + 1] = {id = id, art = art, x = x, y = y, siteId = siteId}
end

local function site(id, name, x, y, kind, description, art)
    layout.sites[#layout.sites + 1] = {id = id, name = name, x = x, y = y, kind = kind, text = description}
    if art then object(id, art, x, y, id) end
end

local function point(kind, siteId, x, y)
    layout.points[#layout.points + 1] = {kind = kind, siteId = siteId, x = x, y = y}
end

local function scatter(prefix, art, points)
    for index, point in ipairs(points) do object(prefix .. "_" .. index, art, point[1], point[2]) end
end

local grass, rock, scree = "terrain.grass", "terrain.rock", "terrain.scree"
local snow, water = "terrain.snow", "terrain.water"
local stone, court, roost = "terrain.stone_path", "terrain.training_yard", "terrain.roost"

-- Ridge contours leave valleys between the mountains and the academy's terraces.
contours(41, 68, 34, 13, grass, 0)
contours(74, 53, 15, 23, grass, 0)
contours(12, 49, 13, 15, grass, 0)
contours(11, 24, 17, 19, scree, 2)
contours(11, 19, 15, 18, rock, 3)
contours(11, 13, 13, 15, rock, 4)
contours(10, 9, 10, 12, scree, 5)
contours(9, 6, 7, 8, snow, 6)
contours(12, 7, 4, 5, snow, 7)
contours(39, 8, 20, 11, scree, 3)
contours(40, 5, 14, 8, rock, 4)
contours(42, 3, 9, 6, snow, 5)
contours(81, 16, 17, 20, rock, 2)
contours(84, 14, 15, 17, scree, 3)
contours(85, 9, 13, 15, rock, 4)
contours(85, 6, 9, 10, snow, 5)
contours(86, 5, 4, 7, snow, 6)
contours(18, 67, 14, 10, scree, 1)
contours(16, 67, 9, 7, rock, 2)
contours(13, 68, 6, 4, rock, 3)
contours(54, 85, 30, 12, grass, 0)
contours(30, 84, 11, 8, court, 0)
contours(87, 78, 14, 18, grass, 0)
contours(95, 61, 8, 22, grass, 1)

-- The school occupies the middle terrace. Flight and roost grounds occupy the upper shelves.
contours(43, 40, 24, 24, grass, 1)
terrain(25, 24, 39, 34, grass, 2)
terrain(23, 29, 43, 24, grass, 2)
terrain(34, 12, 20, 12, grass, 3)
terrain(35, 14, 5, 6, stone, 3)
terrain(43, 14, 10, 6, court, 3)
contours(58, 15, 10, 8, scree, 3)
terrain(54, 10, 10, 8, roost, 4)
terrain(56, 17, 8, 3, roost, 4)
terrain(40, 42, 9, 5, court, 2)
terrain(50, 49, 7, 6, court, 2)
terrain(36, 50, 6, 6, grass, 2)

-- Streams leave the tarn in two drops, then follow the lower eastern valley.
contours(74, 21, 5, 4, water, 4)
route(layout.rivers, "tarn_outflow", {{74, 22, 4}, {74, 27, 4}, {73, 30, 4}, {73, 32, 2}, {75, 35, 2},
    {75, 39, 0}, {76, 44, 0}, {75, 49, 0}, {77, 55, 0}, {74, 61, 0}, {76, 67, 0}, {79, 72, 0},
    {78, 81, 0}, {81, 89, 0}, {83, 96, 0}}, water, 1, true)

-- Mountain roads climb toward their respective gates. The eastern road meets the river at a bridge.
route(layout.roads, "southern_pass_road", {{48, 72, 0}, {48, 66, 0}, {44, 64, 1}, {44, 58, 1}, {44, 55, 2}}, scree, 1)
route(layout.roads, "western_supply_road", {{2, 52, 0}, {10, 51, 0}, {13, 47, 1}, {18, 47, 1},
    {21, 43, 2}, {25, 43, 2}}, scree, 1)
route(layout.roads, "eastern_service_road", {{63, 43, 2}, {68, 43, 1}, {69, 47, 0}, {73, 49, 0}}, scree, 1)
route(layout.roads, "east_valley_road", {{77, 49, 0}, {81, 49, 0}, {87, 47, 0}, {91, 47, 1}, {96, 48, 1}}, scree, 1)
bridgeCrossing("crestbridge_crossing", 75, 49)
route(layout.roads, "upper_pass_road", {{54, 21, 3}, {62, 23, 3}, {66, 22, 3}, {68, 16, 3},
    {72, 13, 4}, {79, 11, 4}}, scree, 1)
route(layout.roads, "outer_drill_road", {{48, 72, 0}, {48, 78, 0}, {41, 83, 0}, {30, 83, 0}}, scree, 1)
route(layout.roads, "lower_stream_path", {{48, 78, 0}, {53, 82, 0}, {61, 82, 0}, {73, 84, 0}}, scree, 0)

-- In the enclosure the main avenue ends at the Grand Hall. Side lanes lead around it to the upper gate.
route(layout.roads, "lower_academy_avenue", {{44, 56, 2}, {44, 48, 2}}, stone, 1)
route(layout.roads, "grand_hall_avenue", {{44, 42, 2}, {44, 32, 2}}, stone, 1)
route(layout.roads, "west_perimeter_lane", {{33, 30, 2}, {33, 51, 2}, {39, 51, 2}, {39, 48, 2}, {44, 48, 2}}, stone, 0)
route(layout.roads, "east_perimeter_lane", {{56, 30, 2}, {56, 48, 2}, {44, 48, 2}}, stone, 0)
route(layout.roads, "service_crossing", {{25, 43, 2}, {33, 43, 2}, {33, 40, 2}, {56, 40, 2},
    {56, 43, 2}, {63, 43, 2}}, stone, 0)
route(layout.roads, "administration_circuit", {{33, 33, 2}, {40, 33, 2}, {40, 27, 2}, {48, 27, 2},
    {48, 33, 2}, {56, 33, 2}}, stone, 0)
route(layout.roads, "grand_hall_forecourt", {{40, 33, 2}, {48, 33, 2}}, stone, 0)
route(layout.roads, "upper_gate_approach", {{44, 27, 2}, {44, 24, 2}, {44, 22, 3}, {44, 21, 3}}, stone, 0)
route(layout.roads, "flight_terrace_walk", {{37, 20, 3}, {37, 21, 3}, {56, 21, 3}, {56, 19, 3},
    {57, 19, 3}, {57, 17, 4}}, stone, 0)
route(layout.roads, "training_courtyard_walk", {{44, 44, 2}, {44, 48, 2}}, court, 0)

site("emberbound_academy", "Emberbound Academy", 44, 50, "Campus",
    "The main avenue connects the lower gate to the Training Courtyard and Grand Hall. Wing headquarters flank the central precinct.")
site("main_gate", "Main Entrance and Gates", 44, 56, "Defenses",
    "The southern approach enters the academy through gates set between the forward watchtowers.", "building.academy_gate")
site("upper_gate", "Upper Gate", 44, 25, "Defenses",
    "The rear gate leads uphill to the Selection Day grounds and flight terrace.", "building.academy_gate")
site("western_gate", "Western Supply Gate", 25, 43, "Defenses",
    "The west approach meets the supply lane below the western wing headquarters.", "building.academy_gate")
site("eastern_gate", "Eastern Service Gate", 63, 43, "Defenses",
    "The eastern service road descends to the bridge over the lower stream.", "building.academy_gate")
site("grand_hall", "Grand Hall", 44, 30, "Academy",
    "The academy's assembly hall overlooks the main avenue and Training Courtyard.", "building.grand_hall")
site("academy_administration", "Academy Administration", 36, 28, "Administration",
    "Administrative offices occupy the north court west of the Grand Hall.", "building.administration")
site("records_office", "Records Office", 52, 28, "Administration",
    "The eastern offices flank the administrative court across from the main office.", "building.administration")

local headquarters = {{29, 31}, {29, 38}, {29, 46}, {59, 31}, {59, 38}, {59, 46}}
for index, point in ipairs(headquarters) do
    local side = index <= 3 and "western" or "eastern"
    site("wing_" .. index, "Wing " .. index .. " Headquarters", point[1], point[2], "Academy",
        "A wing headquarters on the " .. side .. " perimeter lane.", "building.wing_headquarters")
end

site("cadet_dormitories", "Cadet Dormitories", 36, 35, "Academy",
    "Cadet quarters stand off the western courtyard lane, within easy reach of the Mess Hall.", "building.dormitories")
object("dormitory_annex", "building.dormitories", 37, 38, "cadet_dormitories")
site("training_courtyard", "Training Courtyard", 44, 44, "Academy",
    "Basalt Court connects both sides of the campus. Drill stations line its perimeter.")
site("combat_arena", "Combat Arena", 53, 52, "Academy",
    "The southeast arena occupies a dedicated court beside the Armory and eastern lane.", "building.arena")
site("library", "Library", 52, 35, "Academy",
    "The Library stands just east of the Grand Hall, across the lane from the Classroom court.", "building.library")
site("infirmary", "Infirmary", 35, 48, "Academy",
    "The Infirmary stands near the southern approach and the training precinct.", "building.infirmary")
site("classrooms", "Classrooms", 51, 39, "Academy",
    "Lecture rooms face the lane that links the Library and eastern wing headquarters.", "building.classrooms")
site("armory", "Armory", 52, 45, "Academy",
    "The Armory stands between the Training Courtyard and Combat Arena.", "building.armory")
site("mess_hall", "Mess Hall", 36, 43, "Academy",
    "The Mess Hall is on the west side of the Training Courtyard, one lane from the dormitories.", "building.mess_hall")
site("equipment_shops", "Equipment Shops", 30, 52, "Academy",
    "Shops and supply stalls line the southwest corner inside the walls.", "building.merchant")
object("equipment_shop_annex", "building.merchant", 33, 54, "equipment_shops")
site("academy_gardens", "Gardens and Pathways", 39, 53, "Academy",
    "Short paths connect planted beds and benches between the main approach and the Infirmary.")
site("dragon_roosts", "Dragon Roosts", 58, 14, "Upper Grounds",
    "Roosts occupy a rocky, sheltered shelf above the north terrace.", "building.dragon_roosts")
object("roost_terrace", "building.dragon_roosts", 62, 17, "dragon_roosts")
site("flight_grounds", "Flight Grounds", 48, 17, "Upper Grounds",
    "A broad, clear landing terrace lies between the Selection Day grounds and the roosts.")
site("selection_grounds", "Selection Day Grounds", 37, 17, "Upper Grounds",
    "A stone assembly ground occupies the western end of the upper terrace, away from the landing strip.")
site("defensive_walls", "Defensive Walls and Watchtowers", 63, 56, "Defenses",
    "The perimeter follows the academy's terrace edge. Towers cover the corners and gate approaches.", "building.watchtower")
site("southern_pass", "Southern Mountain Pass", 47, 66, "Caldrath Peaks",
    "The lower road bends uphill toward the academy's main entrance.")
site("western_pass", "Western Mountain Pass", 13, 47, "Caldrath Peaks",
    "The supply route winds through a break between the western heights and lower ridges.")
site("upper_pass", "Upper Mountain Pass", 68, 17, "Caldrath Peaks",
    "The high path climbs around the tarn and reaches the northeast saddle.")
site("western_cliffs", "Western Cliffs", 17, 32, "Caldrath Peaks",
    "Rock faces rise above the wooded western approach.", "landscape.cliff")
site("headwater_tarn", "Headwater Tarn", 74, 21, "Caldrath Peaks",
    "Snowmelt gathers above the eastern ravine, feeding both falls.")
site("upper_waterfall", "Upper Waterfall", 73, 31, "Caldrath Peaks",
    "The stream crosses the first exposed cliff on its way down from the tarn.", "landscape.waterfall")
site("lower_waterfall", "Lower Waterfall", 75, 38, "Caldrath Peaks",
    "The second drop brings the stream to the valley floor below the academy terrace.", "landscape.waterfall")
site("crestbridge", "Crestbridge", 75, 49, "Caldrath Peaks",
    "The foothill river crossing connects the eastern valley supply route with the service road up to Emberbound Academy.", "building.bridge")
site("outer_drill_field", "Outer Drill Field", 30, 84, "Academy",
    "The lower meadow gives the Academy room for formation drills and longer archery ranges.")
site("lower_stream_lookout", "Lower Stream Lookout", 73, 84, "Caldrath Peaks",
    "The valley footpath ends on the west bank of the stream below Crestbridge.", "wooden_bench")

-- These survey points reserve locations for future systems without placing inhabitants or encounters.
for _, entrance in ipairs({
    {"main_gate", 44, 57}, {"upper_gate", 44, 26}, {"western_gate", 26, 43}, {"eastern_gate", 64, 43},
    {"grand_hall", 44, 32}, {"academy_administration", 36, 30}, {"records_office", 52, 30},
    {"cadet_dormitories", 38, 36}, {"combat_arena", 53, 49}, {"library", 52, 36}, {"infirmary", 35, 49},
    {"classrooms", 51, 40}, {"armory", 52, 46}, {"mess_hall", 36, 44}, {"equipment_shops", 30, 53},
    {"dragon_roosts", 57, 17}, {"flight_grounds", 48, 20}, {"selection_grounds", 37, 20},
    {"crestbridge", 73, 49}, {"crestbridge", 77, 49}, {"outer_drill_field", 31, 83}
}) do
    point("entrance", entrance[1], entrance[2], entrance[3])
end
for index, location in ipairs(headquarters) do
    local entranceX = location[1] + 1
    point("entrance", "wing_" .. index, entranceX, location[2])
end
point("npc", "emberbound_academy", 44, 51)
point("npc", "equipment_shops", 31, 53)
point("npc", "combat_arena", 54, 49)
point("npc", "flight_grounds", 46, 20)
point("training", "training_courtyard", 44, 45)
point("training", "combat_arena", 50, 52)
point("training", "outer_drill_field", 31, 84)

-- Gate and tower spans interrupt wall runs so architecture can be drawn at each authored anchor.
for x = 26, 62 do
    if x < 43 or x > 45 then
        object("north_wall_" .. x, "building.defensive_wall_x", x, 25, "defensive_walls")
        if x ~= 41 and x ~= 47 then
            object("south_wall_" .. x, "building.defensive_wall_x", x, 56, "defensive_walls")
        end
    end
end
for y = 26, 55 do
    if y < 42 or y > 44 then
        object("west_wall_" .. y, "building.defensive_wall_y", 25, y, "defensive_walls")
        object("east_wall_" .. y, "building.defensive_wall_y", 63, y, "defensive_walls")
    end
end
scatter("watchtower", "building.watchtower", {{25, 25}, {63, 25}, {25, 56}, {41, 56}, {47, 56}, {22, 43}})
scatter("ridge_cliff", "landscape.cliff", {{10, 30}, {13, 31}, {20, 31}, {53, 12}, {51, 13},
    {65, 16}, {70, 27}, {71, 31}, {75, 31}, {73, 38}, {77, 38}, {14, 62}, {18, 63}, {21, 64}})
scatter("western_pine", "prop.pine", {{6, 39}, {8, 41}, {9, 44}, {11, 43}, {15, 40}, {16, 43}, {17, 44},
    {5, 55}, {9, 56}, {11, 53}, {17, 53}, {19, 54}, {20, 50}, {22, 48}, {23, 45}})
scatter("upper_pine", "prop.pine", {{28, 17}, {29, 20}, {31, 18}, {32, 21}, {34, 22}, {39, 11}, {45, 12},
    {49, 11}, {63, 19}, {66, 25}, {68, 26}, {70, 28}})
scatter("valley_pine", "prop.pine", {{27, 59}, {29, 61}, {30, 57}, {32, 60}, {35, 62}, {38, 59}, {42, 64},
    {50, 59}, {52, 61}, {57, 61}, {60, 57}, {63, 60}, {65, 62}, {81, 53}, {82, 55}, {84, 52}})
scatter("scree_rock", "prop.rock", {{7, 24}, {13, 39}, {20, 40}, {26, 19}, {31, 14}, {34, 9}, {55, 11},
    {62, 21}, {63, 15}, {70, 20}, {80, 18}, {81, 33}, {70, 53}, {45, 63}, {50, 67}, {24, 64}})
scatter("court_dummy", "prop.training_dummy", {{41, 43}, {41, 45}, {47, 43}, {47, 45}})
scatter("school_banner", "prop.banner", {{42, 54}, {46, 54}, {42, 34}, {46, 34}, {35, 16}, {39, 16},
    {43, 15}, {52, 15}, {43, 19}, {52, 19}})
scatter("garden_bench", "prop.bench", {{37, 52}, {40, 52}, {38, 55}, {40, 55}})
scatter("garden_bed", "prop.flowerbed", {{37, 51}, {41, 52}, {37, 54}, {41, 54}})
scatter("grounds_marker", "prop.stone_marker", {{35, 14}, {39, 14}, {35, 19}, {39, 19}, {68, 18}, {48, 67}, {14, 48}})
scatter("shop_stall", "prop.market_stall", {{31, 50}, {32, 52}, {29, 54}})
scatter("gate_torch", "prop.torch", {{42, 55}, {46, 55}, {42, 26}, {46, 26}, {26, 41}, {26, 45}, {62, 41}, {62, 45}})
scatter("outer_archery_targets", "archery_target", {{25, 82}, {25, 84}, {25, 86}})
scatter("outer_drill_dummies", "training_dummy", {{34, 81}, {35, 82}, {36, 81}, {34, 86}, {35, 87}, {36, 86}})
scatter("lower_stream_pines", "pine_tree", {{58, 79}, {62, 77}, {68, 78}, {72, 80}, {68, 88},
    {72, 91}, {77, 92}, {86, 89}, {89, 86}, {90, 80}, {91, 74}, {92, 67}, {89, 60}})

local function encounter(id, name, kind, levels, difficulty, area, locations)
    local spawns = {}
    for index, location in ipairs(locations) do spawns[index] = {x = location[1], y = location[2]} end
    layout.encounters[#layout.encounters + 1] = {
        id = id, name = name, kind = kind, minLevel = levels[1], maxLevel = levels[2], difficulty = difficulty,
        bounds = {x = area[1], y = area[2], w = area[3], h = area[4]}, suggestedSpawns = spawns
    }
end

local function grove(prefix, art, x, y, radiusX, radiusY, spacing, exclude)
    for row = y - radiusY, y + radiusY, spacing do
        for column = x - radiusX, x + radiusX, spacing do
            local px = column + (column * 11 + row * 3) % 5 - 2
            local py = row + (column * 7 + row * 5) % 5 - 2
            local inGrove = ((px - x) / radiusX) ^ 2 + ((py - y) / radiusY) ^ 2 <= 1
            if inGrove and px >= 1 and px <= layout.width and py >= 1 and py <= layout.height
                and not painted[(py - 1) * layout.width + px] and not (exclude and exclude(px, py)) then
                object(prefix .. "_" .. px .. "_" .. py, art, px, py)
            end
        end
    end
end

local meadow, forest, moss = "meadow_grass", "forest_leaf_litter", "forest_moss"
local gravel, dirt, bedrock = "gravel", "compact_dirt", "mountain_bedrock"
local river, cobble, sand = "shallow_river", "village_cobble", "training_sand"
local cliffX, cliffY = "granite_cliff_nw_se_h64", "granite_cliff_ne_sw_h64"

layout = survey({
    id = "caldrath_foothills", realmId = "caldrath_peaks", name = "Caldrath Foothills",
    width = 192, height = 192, zoneKind = "outdoor", origin = {x = 97, y = 33},
    links = {
        {to = "caldrath_peaks", x = 1, y = 96, targetX = 96, targetY = 48},
        {to = "caldrath_wilderness", x = 192, y = 96, targetX = 1, targetY = 128}
    },
    default = {ground = meadow, z = 1}, spawn = {x = 15, y = 96, zoom = 0.55}, overviewZoom = 0.035,
    note = "The supply road crosses pinewoods and open foothill meadows before ascending into the high wilderness."
})
painted = {}

-- Broad foothill shelves ring the valley. Wooded slopes open into pasture and settlement clearings.
contours(30, 35, 43, 52, bedrock, 2)
contours(24, 22, 29, 35, bedrock, 3)
contours(24, 11, 18, 24, gravel, 4)
contours(43, 55, 40, 32, forest, 1)
contours(45, 52, 26, 27, moss, 1)
contours(32, 144, 43, 41, forest, 1)
contours(27, 152, 32, 22, moss, 1)
contours(37, 126, 8, 6, meadow, 1)
contours(72, 162, 29, 36, meadow, 0)
contours(98, 90, 36, 63, meadow, 0)
contours(154, 22, 48, 38, bedrock, 2)
contours(172, 17, 35, 30, bedrock, 3)
contours(185, 19, 20, 25, bedrock, 4)
contours(163, 42, 21, 14, gravel, 2)
contours(125, 57, 18, 11, meadow, 1)
contours(157, 139, 46, 42, forest, 1)
contours(151, 155, 34, 33, moss, 1)
contours(127, 149, 9, 7, dirt, 1)
contours(181, 163, 24, 32, bedrock, 2)
contours(188, 175, 14, 18, gravel, 3)
contours(19, 108, 10, 7, sand, 1)
contours(149, 103, 12, 8, cobble, 1)
contours(124, 59, 8, 7, cobble, 1)
terrain(110, 62, 6, 5, "tilled_earth", 1)
terrain(131, 53, 6, 8, "tilled_earth", 1)

route(layout.rivers, "foothill_river", {{104, 1, 2}, {110, 19, 2}, {109, 28, 2}, {109, 34, 0},
    {101, 48, 0}, {87, 62, 0}, {80, 75, 0}, {83, 88, 0}, {85, 96, 0}, {90, 107, 0},
    {86, 122, 0}, {75, 138, 0}, {62, 153, 0}, {64, 175, 0}, {71, 192, 0}}, river, 1, true)
route(layout.roads, "west_supply_approach", {{1, 96, 1}, {24, 96, 1}, {41, 86, 1}, {64, 86, 1},
    {78, 92, 0}, {83, 96, 0}}, gravel, 1)
route(layout.roads, "east_supply_approach", {{87, 96, 0}, {111, 96, 0}, {128, 100, 1}, {137, 103, 1},
    {171, 103, 1}, {184, 96, 1}, {192, 96, 1}}, gravel, 1)
bridgeCrossing("meadow_bridge_crossing", 85, 96)
route(layout.roads, "hamlet_road", {{112, 96, 0}, {112, 76, 0}, {119, 68, 1}, {123, 62, 1}, {123, 54, 1}}, dirt, 1)
route(layout.roads, "quarry_trail", {{123, 56, 1}, {132, 52, 1}, {139, 48, 2}, {151, 44, 2}}, gravel, 1)
route(layout.roads, "old_wall_trail", {{41, 86, 1}, {40, 76, 1}, {44, 68, 1}}, dirt, 1)
route(layout.roads, "lower_wood_trail", {{24, 96, 1}, {25, 105, 1}, {30, 115, 1}, {36, 124, 1}}, dirt, 1)
route(layout.roads, "abandoned_camp_path", {{138, 103, 1}, {139, 117, 1}, {134, 131, 1}, {128, 145, 1}}, dirt, 1)

site("academy_supply_approach", "Academy Supply Approach", 4, 96, "Road",
    "The open western road continues uphill to Crestbridge and Emberbound Academy.", "signpost")
site("foothill_training_ground", "Foothill Training Ground", 19, 108, "Training",
    "An outdoor drill clearing on the Academy road.")
site("western_pinewood", "Western Pinewood", 48, 54, "Forest",
    "Old pinewoods cover the western slopes above the main supply road.")
site("old_wall_ruins", "Old Wall Ruins", 44, 64, "Ruins",
    "The remains of a stone arch mark the path's end inside the pinewood.", "broken_arch")
site("lower_wood_clearing", "Lower Wood Clearing", 37, 126, "Clearing",
    "A secluded opening at the end of the lower wood trail.")
site("foothill_falls", "Foothill Falls", 109, 31, "Waterfall",
    "The river drops off a short bedrock shelf before bending into the foothills.", "landscape.waterfall")
site("meadow_bridge", "Meadow Bridge", 85, 96, "Bridge",
    "The supply road crosses the river at the open meadow.", "wooden_bridge")
site("river_meadow", "River Meadow", 99, 116, "Grassland",
    "A broad patch of open pasture between the water and the southern pinewoods.")
site("ridge_hamlet", "Ridge Hamlet", 123, 59, "Village",
    "Cottages and a roadside inn cluster around the village well and garden plots.", "stone_well")
site("foothill_quarry", "Quarry Cave Entrance", 154, 43, "Cave",
    "The quarry trail ends at a recess between exposed cliff faces.")
site("merchant_outpost", "Merchant Outpost", 150, 103, "Trade",
    "A roadside market and storehouses serve traffic on the wilderness road.", "market_hall")
site("south_pinewood", "Southern Pinewood", 162, 144, "Forest",
    "A deep stand of pines borders the southeastern escarpment.")
site("abandoned_wood_camp", "Abandoned Woodland Camp", 127, 149, "Camp",
    "Empty supply crates and a worn hearth remain off the old service trail.", "wooden_crates")
site("high_road_approach", "High Road Approach", 188, 96, "Road",
    "The gravel road continues east into the higher mountain pass.", "signpost")

scatter("ridge_hamlet_cottage", "cottage", {{117, 55}, {128, 54}, {130, 62}, {119, 64}, {127, 66}})
object("ridge_hamlet_inn", "inn", 118, 59, "ridge_hamlet")
object("ridge_hamlet_smith", "blacksmith", 128, 59, "ridge_hamlet")
scatter("hamlet_lanes", "lantern_post", {{120, 61}, {125, 56}, {126, 62}, {125, 68}})
scatter("outpost_shops", "merchant_shop", {{143, 99}, {157, 99}, {156, 107}})
scatter("outpost_supplies", "wooden_crates", {{144, 101}, {151, 100}, {154, 107}})
scatter("outpost_stall", "market_stall", {{145, 106}, {148, 106}, {152, 106}})
scatter("old_wall_pillars", "ruin_pillar", {{40, 62}, {48, 63}, {40, 66}, {47, 67}})
scatter("old_wall_rubble", "rubble_pile", {{47, 62}, {45, 67}, {42, 60}})
scatter("foothill_fall_faces", cliffX, {{106, 31}, {108, 31}, {111, 31}, {113, 31}})
scatter("quarry_cave_faces", cliffY, {{152, 41}, {154, 41}, {156, 41}, {158, 41}, {159, 43}})
scatter("quarry_rock", "gray_boulder", {{151, 45}, {157, 46}, {156, 44}, {161, 42}})
scatter("abandoned_camp_supplies", "wooden_crates", {{125, 148}, {130, 151}, {128, 153}})
scatter("abandoned_camp_benches", "wooden_bench", {{125, 151}, {130, 148}})
scatter("meadow_field_targets", "archery_target", {{13, 105}, {13, 108}, {13, 111}})
scatter("meadow_field_dummies", "training_dummy", {{20, 105}, {20, 108}, {20, 111}})
scatter("meadow_bank_reeds", "reeds", {{88, 105}, {91, 111}, {87, 118}, {84, 126}, {77, 137}, {71, 145}})
grove("west_pine", "pine_tree", 41, 52, 34, 29, 6, function(x, y) return x >= 38 and x <= 50 and y >= 59 and y <= 69 end)
grove("low_pine", "pine_tree", 31, 144, 33, 33, 6, function(x, y) return x >= 29 and x <= 45 and y >= 119 and y <= 132 end)
grove("south_pine", "pine_tree", 157, 148, 38, 33, 6, function(x, y) return x >= 119 and x <= 135 and y >= 142 and y <= 157 end)

point("entrance", "ridge_hamlet", 123, 67)
point("entrance", "foothill_quarry", 153, 44)
point("entrance", "merchant_outpost", 147, 103)
point("entrance", "abandoned_wood_camp", 128, 145)
point("entrance", "old_wall_ruins", 44, 68)
point("training", "foothill_training_ground", 19, 109)
encounter("west_meadow_low", "West Meadow", "low", {1, 4}, 1, {17, 112, 13, 12}, {{20, 115}, {26, 117}})
encounter("river_meadow_wandering", "River Meadow", "wandering", {3, 7}, 2, {95, 108, 15, 15}, {{100, 111}, {106, 118}})
encounter("pinewood_clearing_rare", "Lower Wood Clearing", "rare", {5, 9}, 3, {31, 121, 12, 12}, {{36, 127}, {40, 126}})
encounter("camp_group", "Abandoned Woodland Camp", "group", {7, 12}, 3, {122, 144, 12, 12}, {{126, 153}, {132, 149}})
encounter("quarry_high", "Quarry Heights", "high", {9, 14}, 3, {158, 44, 14, 12}, {{159, 49}, {163, 47}})
encounter("quarry_dungeon", "Quarry Cave Entrance", "dungeon", {10, 15}, 4, {146, 42, 12, 12}, {{153, 44}, {155, 43}})

layout = survey({
    id = "caldrath_wilderness", realmId = "caldrath_peaks", name = "Caldrath Wilderness",
    width = 256, height = 256, zoneKind = "wilderness", origin = {x = 289, y = 1},
    links = {{to = "caldrath_foothills", x = 1, y = 128, targetX = 192, targetY = 96}},
    default = {ground = bedrock, z = 2}, spawn = {x = 24, y = 128, zoom = 0.56}, overviewZoom = 0.025,
    note = "A narrow valley rises from the foothills into remote high passes, cliffs, snowfields, and glacial waters."
})
painted = {}

-- Low wooded terraces face the foothills. Snowfields and higher cliff shelves cover the northeast.
contours(32, 123, 56, 31, meadow, 1)
contours(44, 95, 43, 31, forest, 2)
contours(30, 72, 18, 24, moss, 2)
contours(51, 171, 40, 31, forest, 2)
contours(42, 191, 27, 21, moss, 2)
contours(47, 140, 16, 9, meadow, 2)
contours(49, 139, 9, 8, cobble, 2)
contours(108, 69, 64, 44, gravel, 4)
contours(132, 42, 62, 38, bedrock, 5)
contours(149, 29, 59, 34, "snow", 6)
contours(139, 20, 32, 22, "snow", 7)
contours(153, 15, 20, 17, "snow", 8)
contours(177, 91, 62, 41, bedrock, 5)
contours(183, 74, 46, 35, "snow", 6)
contours(213, 65, 33, 30, bedrock, 7)
contours(230, 54, 27, 24, "snow", 8)
contours(238, 47, 14, 17, "snow", 9)
contours(144, 156, 52, 38, gravel, 3)
contours(173, 144, 26, 21, bedrock, 5)
contours(204, 151, 34, 29, gravel, 4)
contours(217, 152, 13, 9, meadow, 4)
contours(231, 147, 27, 21, bedrock, 5)
contours(178, 205, 51, 43, bedrock, 4)
contours(184, 226, 33, 34, gravel, 5)
contours(195, 236, 21, 20, "snow", 6)
contours(95, 182, 41, 53, meadow, 1)
contours(110, 220, 27, 26, gravel, 2)
contours(126, 199, 19, 25, gravel, 2)
contours(132, 183, 13, 12, bedrock, 3)
contours(113, 151, 9, 6, dirt, 2)
contours(90, 46, 11, 13, "deep_water", 5)
contours(88, 43, 9, 8, "frozen_ice", 5)

route(layout.rivers, "glacial_river", {{93, 52, 5}, {98, 65, 5}, {97, 78, 4}, {95, 86, 2},
    {91, 100, 2}, {87, 111, 2}, {84, 125, 1}, {81, 142, 1}, {85, 153, 1}, {80, 168, 1},
    {72, 185, 1}, {73, 204, 1}, {67, 220, 1}, {64, 242, 1}, {58, 256, 1}}, river, 1, true)
route(layout.roads, "west_high_road", {{1, 128, 1}, {21, 128, 1}, {43, 128, 2}, {59, 118, 2},
    {72, 112, 2}, {85, 111, 2}}, gravel, 1)
route(layout.roads, "northeast_pass_trail", {{89, 111, 2}, {106, 109, 3}, {125, 103, 4}, {141, 93, 5},
    {164, 87, 5}, {182, 89, 6}, {203, 98, 6}, {216, 95, 6}, {223, 91, 7}}, gravel, 1)
bridgeCrossing("icewater_bridge_crossing", 87, 111)
route(layout.roads, "pinewatch_track", {{43, 128, 2}, {48, 133, 2}, {48, 139, 2}, {54, 140, 2}}, dirt, 1)
route(layout.roads, "camp_approach", {{106, 109, 3}, {110, 125, 2}, {113, 147, 2}, {113, 152, 2}}, dirt, 1)
route(layout.roads, "snowline_traverse", {{141, 93, 5}, {144, 79, 5}, {151, 68, 6}, {151, 62, 6}}, gravel, 1)
route(layout.roads, "shale_mouth_trail", {{113, 151, 2}, {120, 165, 2}, {125, 176, 3}, {132, 184, 3}}, gravel, 1)
route(layout.roads, "hollow_circuit", {{126, 175, 3}, {143, 165, 3}, {159, 149, 4}, {173, 146, 5},
    {189, 151, 4}, {205, 151, 4}, {213, 154, 4}}, gravel, 1)
route(layout.roads, "tarn_trail", {{141, 93, 5}, {126, 83, 4}, {118, 70, 4}, {108, 64, 4}, {102, 53, 5}}, gravel, 1)

site("foothill_pass", "Foothill Pass", 5, 128, "Pass",
    "The western road descends through the foothills toward the Academy's supply crossing.", "signpost")
site("pinewatch_village", "Pinewatch Village", 49, 139, "Village",
    "A sheltered mountain village occupies a clearing above the west valley trail.", "frostveil_lodge")
site("high_pinewoods", "High Pinewoods", 46, 169, "Forest",
    "Pines thicken on the buttresses southwest of the high road.")
site("glacial_tarn", "Glacial Tarn", 89, 46, "Water",
    "The tarn lies partly frozen below the north snowfields.")
site("hanging_falls", "Hanging Falls", 96, 82, "Waterfall",
    "Meltwater drops between cliff shelves before reaching the main valley.", "landscape.waterfall")
site("icewater_bridge", "Icewater Bridge", 87, 111, "Bridge",
    "A timber crossing joins the west road to the northeast pass trail.", "wooden_bridge")
site("snowline_bivouac", "Snowline Bivouac", 151, 62, "Camp",
    "Abandoned caches sit at the head of a short spur above the snowline.", "wooden_crates")
site("northeast_pass", "Northeast Pass", 164, 87, "Pass",
    "The high trail crosses the saddle toward the far escarpment.", "signpost")
site("lower_warden_camp", "Lower Warden Camp", 113, 151, "Camp",
    "The low trail reaches a sheltered camp with a repair bench and store chest.", "workbench")
site("shale_mouth", "Shale Mouth", 133, 183, "Cave",
    "A short climb reaches an opening between fractured walls of shale.")
site("riven_shelf", "Riven Shelf Ruins", 173, 140, "Ruins",
    "Foundations and a split arch overlook the basin from a raised shelf.", "broken_arch")
site("hollow_basin", "Hollow Basin", 217, 152, "Clearing",
    "A quiet high basin is screened by pines and ridges on either side.")
site("skyline_vault", "Skyline Vault Entrance", 226, 88, "Dungeon Entrance",
    "Fragments of a stone entrance remain embedded in the high escarpment.", "broken_arch")
site("southern_talus", "Southern Talus", 110, 219, "Landmark",
    "Loose scree spreads across the southern slopes where it meets the lower valley.")

scatter("pinewatch_cabins", "frostveil_cabin", {{44, 135}, {52, 134}, {56, 138}, {51, 144}, {43, 142}})
object("pinewatch_well", "stone_well", 48, 142, "pinewatch_village")
scatter("pinewatch_lamps", "lantern_post", {{46, 136}, {51, 137}, {50, 141}, {53, 140}})
scatter("bivouac_crates", "wooden_crates", {{148, 61}, {154, 63}, {151, 65}})
scatter("bivouac_snow_rock", "snow_rock", {{147, 65}, {154, 59}, {157, 60}, {147, 59}})
scatter("warden_supplies", "wooden_chest", {{110, 151}, {115, 150}})
scatter("warden_seats", "wooden_bench", {{111, 153}, {115, 152}})
scatter("skyline_cliffs", cliffY, {{220, 87}, {222, 87}, {224, 87}, {227, 87}, {229, 87}, {232, 87}})
scatter("skyline_ruin", "ruin_pillar", {{224, 90}, {228, 90}, {222, 92}, {230, 92}})
scatter("shale_faces", cliffX, {{129, 181}, {131, 181}, {134, 181}, {136, 182}, {138, 183}})
scatter("shale_fragments", "gray_boulder", {{130, 184}, {135, 185}, {137, 183}})
scatter("shelf_fragments", "ruin_pillar", {{169, 138}, {176, 138}, {168, 143}, {177, 142}})
scatter("shelf_cliffs", cliffX, {{164, 145}, {167, 146}, {170, 146}, {175, 146}, {178, 145}})
scatter("waterfall_faces", cliffY, {{92, 81}, {94, 82}, {97, 82}, {100, 83}})
scatter("tarn_rocks", "snow_rock", {{80, 39}, {84, 34}, {91, 34}, {95, 38}, {100, 44}, {103, 48}, {98, 53}})
scatter("talus_boulders", "gray_boulder", {{98, 211}, {110, 210}, {117, 218}, {105, 228}, {121, 227}, {129, 232}})
grove("north_wilderness_pine", "pine_tree", 43, 87, 32, 34, 7)
grove("south_wilderness_pine", "pine_tree", 48, 177, 32, 28, 7)
grove("snowline_pine", "snow_pine", 119, 74, 24, 19, 7)
grove("hollow_basin_pine", "pine_tree", 214, 154, 27, 19, 6,
    function(x, y) return x >= 205 and x <= 227 and y >= 145 and y <= 162 end)

point("entrance", "pinewatch_village", 48, 136)
point("entrance", "lower_warden_camp", 113, 147)
point("entrance", "riven_shelf", 173, 144)
point("entrance", "shale_mouth", 132, 184)
point("entrance", "skyline_vault", 225, 90)
encounter("high_pinewoods_group", "High Pinewoods", "group", {11, 16}, 3, {37, 160, 21, 19}, {{42, 168}, {54, 175}})
encounter("ridge_high", "Northeast Pass", "high", {13, 19}, 4, {153, 78, 21, 16}, {{158, 84}, {170, 86}})
encounter("snowline_rare", "Snowline Bivouac", "rare", {16, 21}, 4, {144, 56, 14, 12}, {{151, 58}, {154, 66}})
encounter("shale_mouth_dungeon", "Shale Mouth", "dungeon", {17, 23}, 4, {128, 182, 12, 12}, {{132, 184}, {137, 186}})
encounter("riven_shelf_elite", "Riven Shelf", "elite", {18, 24}, 4, {165, 134, 16, 12}, {{172, 138}, {175, 142}})
encounter("basin_wandering", "Hollow Basin", "wandering", {22, 28}, 4, {210, 146, 16, 12}, {{214, 149}, {220, 154}})
encounter("skyline_vault_boss", "Skyline Vault", "boss", {26, 32}, 5, {220, 88, 12, 12}, {{225, 90}, {229, 93}})
