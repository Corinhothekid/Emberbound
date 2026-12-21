AW = AW or {}
AW.Layouts = AW.Layouts or {}

local layout = {
    id = "caldrath_peaks",
    name = "Caldrath Peaks",
    width = 88,
    height = 72,
    default = {ground = "terrain.rock", z = 1},
    spawn = {x = 44, y = 52, zoom = 0.58},
    overviewZoom = 0.075,
    note = "Emberbound Academy occupies a defended mountain terrace. The northern gate leads to the upper flight and roost grounds.",
    layers = {},
    tiles = {},
    objects = {},
    sites = {},
    roads = {},
    rivers = {},
    points = {}
}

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
    {75, 39, 0}, {76, 44, 0}, {75, 49, 0}, {77, 55, 0}, {74, 61, 0}, {76, 67, 0}, {79, 72, 0}}, water, 1, true)

-- Mountain roads climb toward their respective gates. The eastern road meets the river at a bridge.
route(layout.roads, "southern_pass_road", {{48, 72, 0}, {48, 66, 0}, {44, 64, 1}, {44, 58, 1}, {44, 55, 2}}, scree, 1)
route(layout.roads, "western_supply_road", {{2, 52, 0}, {10, 51, 0}, {13, 47, 1}, {18, 47, 1},
    {21, 43, 2}, {25, 43, 2}}, scree, 1)
route(layout.roads, "eastern_service_road", {{63, 43, 2}, {68, 43, 1}, {69, 47, 0}, {73, 49, 0}}, scree, 1)
route(layout.roads, "crestbridge_crossing", {{73, 49}, {75, 49}, {77, 49}})
route(layout.roads, "east_valley_road", {{77, 49, 0}, {81, 49, 0}, {87, 47, 0}}, scree, 1)
route(layout.roads, "upper_pass_road", {{54, 21, 3}, {62, 23, 3}, {66, 22, 3}, {68, 16, 3},
    {72, 13, 4}, {79, 11, 4}}, scree, 1)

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

-- These survey points reserve locations for future systems without placing inhabitants or encounters.
for _, entrance in ipairs({
    {"main_gate", 44, 57}, {"upper_gate", 44, 26}, {"western_gate", 26, 43}, {"eastern_gate", 64, 43},
    {"grand_hall", 44, 32}, {"academy_administration", 36, 30}, {"records_office", 52, 30},
    {"cadet_dormitories", 38, 36}, {"combat_arena", 53, 49}, {"library", 52, 36}, {"infirmary", 35, 49},
    {"classrooms", 51, 40}, {"armory", 52, 46}, {"mess_hall", 36, 44}, {"equipment_shops", 30, 53},
    {"dragon_roosts", 57, 17}, {"flight_grounds", 48, 20}, {"selection_grounds", 37, 20},
    {"crestbridge", 73, 49}, {"crestbridge", 77, 49}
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
point("encounter", "western_pass", 17, 47)
point("encounter", "southern_pass", 48, 66)
point("encounter", "upper_pass", 68, 19)
point("encounter", "training_courtyard", 44, 45)
point("encounter", "combat_arena", 50, 52)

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

AW.Layouts.caldrath_peaks = layout
