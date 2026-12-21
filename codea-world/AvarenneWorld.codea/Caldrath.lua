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
    width = 128,
    height = 128,
    zoneKind = "campus",
    origin = {x = 1, y = 65},
    links = {{to = "caldrath_foothills", x = 128, y = 64, targetX = 1, targetY = 96}},
    default = {ground = "terrain.rock", z = 1},
    spawn = {x = 60, y = 93, zoom = 0.30},
    overviewZoom = 0.05,
    note = "Emberbound Academy surrounds the Grand Courtyard. The eastern supply road leads through Crestbridge to the foothills."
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
    local record = {id = id, name = name, x = x, y = y, kind = kind, text = description}
    layout.sites[#layout.sites + 1] = record
    if art then object(id, art, x, y, id) end
    return record
end

local function point(kind, siteId, x, y)
    layout.points[#layout.points + 1] = {kind = kind, siteId = siteId, x = x, y = y}
end

local function scatter(prefix, art, points)
    for index, point in ipairs(points) do object(prefix .. "_" .. index, art, point[1], point[2]) end
end

local grass, rock, scree = "terrain.grass", "terrain.rock", "gravel"
local snow, water = "terrain.snow", "terrain.water"
local basalt, flags = "academy_basalt_pavers", "stone_flagstones"
local court, roost = "terrain.training_yard", "terrain.roost"

-- The Academy sits on the wide middle shelf of a valley. The stream runs outside the eastern wall.
contours(63, 116, 57, 17, grass, 0)
contours(109, 96, 23, 65, grass, 0)
contours(12, 58, 13, 20, grass, 0)
contours(11, 24, 17, 19, scree, 2)
contours(11, 19, 15, 18, rock, 3)
contours(11, 13, 13, 15, rock, 4)
contours(10, 9, 10, 12, scree, 5)
contours(9, 6, 7, 8, snow, 6)
contours(12, 7, 4, 5, snow, 7)
contours(49, 7, 26, 12, scree, 3)
contours(48, 5, 18, 8, rock, 4)
contours(49, 3, 10, 6, snow, 5)
contours(109, 18, 20, 22, rock, 2)
contours(114, 13, 19, 18, scree, 3)
contours(116, 10, 15, 15, rock, 4)
contours(117, 8, 9, 10, snow, 5)
contours(120, 6, 4, 7, snow, 6)
contours(14, 108, 16, 10, scree, 1)
contours(13, 109, 10, 7, rock, 2)
contours(12, 111, 5, 4, rock, 3)
terrain(19, 24, 84, 82, grass, 2)
terrain(34, 12, 20, 12, grass, 3)
terrain(35, 14, 5, 6, flags, 3)
terrain(43, 14, 10, 6, court, 3)
contours(58, 15, 10, 8, scree, 3)
terrain(54, 10, 10, 8, roost, 4)
terrain(56, 17, 8, 3, roost, 4)
contours(31, 115, 10, 8, court, 0)
terrain(33, 90, 12, 9, court, 2)
terrain(76, 91, 10, 8, court, 2)

-- The courtyard's paving stays level and completely clear. Flagstone aisles divide the four open aprons.
local courtyard = {x = 36, y = 39, w = 48, h = 48}
local courtLevel = 2
layout.grandCourtyard = {
    siteId = "grand_courtyard", bounds = courtyard, z = courtLevel,
    uses = {"dragon_landing", "parade", "ceremony", "tactical"},
    landingAreas = {
        {id = "northwest", name = "Northwest landing", bounds = {x = 40, y = 43, w = 16, h = 16}},
        {id = "northeast", name = "Northeast landing", bounds = {x = 64, y = 43, w = 16, h = 16}},
        {id = "southwest", name = "Southwest landing", bounds = {x = 40, y = 67, w = 16, h = 16}},
        {id = "southeast", name = "Southeast landing", bounds = {x = 64, y = 67, w = 16, h = 16}}
    }
}
terrain(courtyard.x, courtyard.y, courtyard.w, courtyard.h, basalt, courtLevel)
terrain(36, 39, 48, 2, flags, courtLevel)
terrain(36, 85, 48, 2, flags, courtLevel)
terrain(36, 41, 2, 44, flags, courtLevel)
terrain(82, 41, 2, 44, flags, courtLevel)
terrain(57, 41, 6, 44, flags, courtLevel)
terrain(38, 60, 44, 6, flags, courtLevel)

-- Raised stone walks overlook the court. A higher north platform carries the command buildings.
terrain(31, 39, 5, 48, flags, 3)
terrain(84, 39, 5, 48, flags, 3)
terrain(36, 34, 48, 5, flags, 3)
terrain(50, 24, 20, 10, basalt, 4)
terrain(37, 26, 11, 8, flags, 3)
terrain(72, 26, 17, 8, flags, 3)
terrain(56, 87, 8, 18, flags, 2)

contours(74, 21, 5, 3, water, 4)
route(layout.rivers, "tarn_outflow", {{74, 21, 4}, {85, 19, 4}, {97, 20, 4}, {106, 26, 4},
    {109, 30, 2}, {113, 35, 2}, {113, 43, 2}, {112, 48, 0}, {114, 55, 0}, {112, 66, 0},
    {114, 79, 0}, {109, 92, 0}, {112, 105, 0}, {111, 117, 0}, {116, 128, 0}}, water, 1, true)

-- Site approaches are paved outside the plaza. The plaza centerlines are recorded without painting over the floor.
route(layout.roads, "southern_pass_road", {{60, 128, 0}, {60, 117, 0}, {60, 111, 1}, {60, 104, 2}}, scree, 1)
route(layout.roads, "western_supply_road", {{2, 58, 0}, {8, 59, 0}, {13, 63, 1}, {19, 63, 2}}, scree, 1)
route(layout.roads, "eastern_service_road", {{102, 65, 2}, {107, 65, 1}, {110, 66, 0}}, scree, 1)
route(layout.roads, "east_valley_road", {{114, 66, 0}, {120, 64, 0}, {125, 64, 1}, {128, 64, 1}}, scree, 1)
bridgeCrossing("crestbridge_crossing", 112, 66)
route(layout.roads, "upper_pass_road", {{64, 22, 3}, {68, 21, 3}, {74, 16, 3}, {80, 14, 4}, {93, 9, 4}}, scree, 1)
route(layout.roads, "outer_drill_road", {{60, 113, 1}, {50, 114, 0}, {39, 115, 0}, {31, 115, 0}}, scree, 1)
route(layout.roads, "lower_stream_path", {{60, 113, 1}, {76, 113, 0}, {94, 112, 0}, {107, 113, 0}}, scree, 0)
route(layout.roads, "plaza_processional_axis", {{60, 39}, {60, 63}, {60, 86}})
route(layout.roads, "plaza_cross_axis", {{36, 63}, {60, 63}, {83, 63}})
route(layout.roads, "lower_academy_avenue", {{60, 105, 2}, {60, 87, 2}}, basalt, 1)
route(layout.roads, "west_perimeter_lane", {{26, 30, 2}, {26, 93, 2}, {31, 93, 2}, {31, 101, 2}, {59, 101, 2}}, basalt, 0)
route(layout.roads, "east_perimeter_lane", {{95, 31, 2}, {95, 91, 2}, {91, 101, 2}, {61, 101, 2}}, basalt, 0)
route(layout.roads, "west_service_crossing", {{19, 63, 2}, {27, 63, 2}, {29, 63, 2}, {32, 63, 3}}, flags, 0)
route(layout.roads, "east_service_crossing", {{87, 63, 3}, {90, 63, 2}, {94, 65, 2}, {102, 65, 2}}, flags, 0)
route(layout.roads, "grand_hall_forecourt", {{26, 30, 2}, {36, 33, 3}, {47, 33, 3}, {49, 34, 3}}, flags, 0)
route(layout.roads, "administration_circuit", {{70, 34, 3}, {88, 34, 3}, {95, 31, 2}}, flags, 0)
route(layout.roads, "upper_gate_approach", {{26, 30, 2}, {32, 28, 2}, {32, 25, 2}, {36, 22, 3}}, basalt, 0)
route(layout.roads, "flight_terrace_walk", {{36, 22, 3}, {56, 22, 3}, {56, 19, 3}, {57, 19, 3}, {57, 17, 4}}, flags, 0)
route(layout.roads, "training_courtyard_walk", {{31, 93, 2}, {45, 93, 2}, {46, 89, 2}, {54, 89, 2}, {56, 89, 2}}, flags, 0)
route(layout.roads, "citadel_processional_stairs", {{60, 39}, {60, 37}, {60, 33}, {60, 31}})

site("emberbound_academy", "Emberbound Academy", 60, 93, "Campus",
    "The southern approach leads into the Grand Courtyard, with wing towers on both sides and the Command Citadel overlooking the far end.")
local grandCourtSite = site("grand_courtyard", "Grand Courtyard", 60, 63, "Courtyard",
    "A 48 by 48 tile basalt plaza with flagstone aisles. Its four open aprons are reserved for future dragon landings, parades, ceremonies, and tactical staging.")
grandCourtSite.zoom = 0.14
site("command_citadel", "Command Citadel", 60, 29, "Administration",
    "The elevated north keep and flanking watchtowers overlook the plaza along the processional axis.", "academy_grand_hall")
object("citadel_west_tower", "academy_watchtower", 53, 29, "command_citadel")
object("citadel_east_tower", "academy_watchtower", 67, 29, "command_citadel")
object("citadel_gatehouse", "town_gatehouse", 60, 34, "command_citadel")
site("north_observation_balcony", "North Observation Balcony", 53, 36, "Balcony",
    "The upper flagstone walkway overlooks the grand staircase from beneath the citadel.")
site("west_observation_balcony", "West Observation Balcony", 33, 55, "Balcony",
    "A raised stone promenade alongside the three western wing towers.")
site("east_observation_balcony", "East Observation Balcony", 86, 55, "Balcony",
    "Observers can overlook the open courtyard from the eastern flagstone promenade.")
site("grand_staircases", "Grand Staircases", 60, 38, "Staircase",
    "The central flight climbs toward the north observation balcony. Paired staircases on the east and west connect the wing terraces to the plaza.")
site("main_gate", "Main Entrance and Gates", 60, 105, "Defenses",
    "The straight southern approach enters the Academy between two guard towers.", "building.academy_gate")
site("upper_gate", "Upper Gate", 32, 24, "Defenses",
    "The northwest gate leads uphill to the Selection Day grounds and flight terrace.", "building.academy_gate")
site("western_gate", "Western Supply Gate", 19, 63, "Defenses",
    "The west approach joins the supply lane between the second wing tower and the west balcony.", "building.academy_gate")
site("eastern_gate", "Eastern Service Gate", 102, 65, "Defenses",
    "The eastern service road descends to Crestbridge and the foothills.", "building.academy_gate")
site("grand_hall", "Grand Hall", 43, 30, "Academy",
    "The Academy assembly hall stands on the terrace west of the Citadel.", "building.grand_hall")
site("academy_administration", "Academy Administration", 77, 30, "Administration",
    "The administrative building faces the circuit east of the Citadel.", "building.administration")
site("records_office", "Records Office", 87, 30, "Administration",
    "The archives and offices share the upper east flagstone terrace.", "building.administration")

local headquarters = {{28, 44}, {28, 61}, {28, 79}, {91, 44}, {91, 61}, {91, 79}}
for index, position in ipairs(headquarters) do
    local id, x, y = "wing_" .. index, position[1], position[2]
    local west = index <= 3
    local side = west and "western" or "eastern"
    site(id, "Wing " .. index .. " Headquarters and Tower", x, y, "Academy",
        "The tower and adjoining headquarters line the " .. side .. " court terrace.", "academy_watchtower")
    object(id .. "_hall", "building.wing_headquarters", x + (west and -5 or 5), y - 4, id)
    object(id .. "_banner", "prop.banner", x, y + 3, id)
end

site("cadet_dormitories", "Cadet Dormitories", 23, 52, "Academy",
    "Cadet quarters stand behind the western wing towers and beside the perimeter lane.", "building.dormitories")
object("dormitory_annex", "building.dormitories", 23, 70, "cadet_dormitories")
site("training_courtyard", "Training Courtyard", 39, 93, "Academy",
    "The smaller training court is south of the grand plaza. Practice equipment stays here, clear of the landing aprons.")
site("combat_arena", "Combat Arena", 81, 96, "Academy",
    "The southeast arena occupies its own court beside the Armory.", "building.arena")
site("library", "Library", 92, 35, "Academy",
    "The Library is at the north end of the eastern wing lane.", "building.library")
site("infirmary", "Infirmary", 88, 99, "Academy",
    "The Infirmary serves the arena and the southern approach.", "building.infirmary")
site("classrooms", "Classrooms", 97, 53, "Academy",
    "Classrooms open onto the east perimeter lane between the northern and middle wing towers.", "building.classrooms")
site("armory", "Armory", 91, 93, "Academy",
    "The Armory occupies the lane above the southeast arena.", "building.armory")
site("mess_hall", "Mess Hall", 23, 85, "Academy",
    "The Mess Hall sits between the western dormitory annex and the southern shops.", "building.mess_hall")
site("equipment_shops", "Equipment Shops", 29, 97, "Academy",
    "Shopfronts and stalls occupy the southwest market lane.", "building.merchant")
object("equipment_shop_annex", "building.merchant", 35, 100, "equipment_shops")
site("academy_gardens", "Gardens and Pathways", 49, 95, "Academy",
    "Planted beds and benches flank the causeway outside the Grand Courtyard.")
site("dragon_roosts", "Dragon Roosts", 58, 14, "Upper Grounds",
    "Roosts occupy a sheltered rocky shelf above the north terrace.", "building.dragon_roosts")
object("roost_terrace", "building.dragon_roosts", 62, 17, "dragon_roosts")
site("flight_grounds", "Flight Grounds", 48, 17, "Upper Grounds",
    "An open practice field lies between the Selection Day grounds and the roosts.")
site("selection_grounds", "Selection Day Grounds", 37, 17, "Upper Grounds",
    "A stone assembly ground occupies the western end of the upper terrace.")
site("defensive_walls", "Defensive Walls and Watchtowers", 102, 105, "Defenses",
    "Gatehouses and corner towers oversee the stepped defensive perimeter.", "building.watchtower")
site("southern_pass", "Southern Mountain Pass", 60, 118, "Caldrath Peaks",
    "The low road climbs from the valley into the Academy's southern entrance.")
site("western_pass", "Western Mountain Pass", 11, 61, "Caldrath Peaks",
    "The supply route winds between the western heights and lower ridges.")
site("upper_pass", "Upper Mountain Pass", 80, 14, "Caldrath Peaks",
    "The high path climbs around the tarn and reaches the northeast saddle.")
site("western_cliffs", "Western Cliffs", 16, 32, "Caldrath Peaks",
    "Rock faces rise above the wooded western approach.", "landscape.cliff")
site("headwater_tarn", "Headwater Tarn", 74, 21, "Caldrath Peaks",
    "Snowmelt gathers above the eastern ravine and feeds both falls.")
site("upper_waterfall", "Upper Waterfall", 108, 29, "Caldrath Peaks",
    "The stream crosses the first exposed cliff on its way down from the tarn.", "landscape.waterfall")
site("lower_waterfall", "Lower Waterfall", 112, 46, "Caldrath Peaks",
    "The second drop brings the stream to the valley floor below the Academy terrace.", "landscape.waterfall")
site("crestbridge", "Crestbridge", 112, 66, "Caldrath Peaks",
    "The foothill river crossing connects the eastern valley supply route with the service road up to Emberbound Academy.", "building.bridge")
site("outer_drill_field", "Outer Drill Field", 31, 115, "Academy",
    "The lower meadow provides room for formation drills and longer archery ranges.")
site("lower_stream_lookout", "Lower Stream Lookout", 107, 113, "Caldrath Peaks",
    "The valley footpath ends on the west bank of the stream below Crestbridge.", "wooden_bench")

for _, entrance in ipairs({
    {"main_gate", 60, 107}, {"upper_gate", 32, 26}, {"western_gate", 21, 63}, {"eastern_gate", 104, 65},
    {"grand_hall", 43, 32}, {"academy_administration", 77, 32}, {"records_office", 87, 32},
    {"command_citadel", 60, 36}, {"grand_courtyard", 60, 87},
    {"cadet_dormitories", 25, 52}, {"combat_arena", 81, 93}, {"library", 92, 37}, {"infirmary", 88, 101},
    {"classrooms", 95, 54}, {"armory", 91, 95}, {"mess_hall", 25, 85}, {"equipment_shops", 30, 98},
    {"dragon_roosts", 57, 17}, {"flight_grounds", 48, 20}, {"selection_grounds", 37, 20},
    {"crestbridge", 110, 66}, {"crestbridge", 114, 66}, {"outer_drill_field", 32, 115}
}) do
    point("entrance", entrance[1], entrance[2], entrance[3])
end
for index, position in ipairs(headquarters) do
    point("entrance", "wing_" .. index, position[1] + 1, position[2])
end
point("npc", "emberbound_academy", 60, 92)
point("npc", "equipment_shops", 31, 97)
point("npc", "combat_arena", 82, 94)
point("npc", "flight_grounds", 46, 20)
point("training", "training_courtyard", 41, 93)
point("training", "combat_arena", 77, 96)
point("training", "outer_drill_field", 32, 116)

-- Preserve the open gate and stair approaches between continuous runs of official wall modules.
for x = 20, 101 do
    if x < 30 or x > 34 then object("north_wall_" .. x, "building.defensive_wall_x", x, 24, "defensive_walls") end
    if (x < 57 or x > 63) and x ~= 54 and x ~= 66 then
        object("south_wall_" .. x, "building.defensive_wall_x", x, 105, "defensive_walls")
    end
end
for y = 25, 104 do
    if y < 61 or y > 65 then object("west_wall_" .. y, "building.defensive_wall_y", 19, y, "defensive_walls") end
    if y < 63 or y > 67 then object("east_wall_" .. y, "building.defensive_wall_y", 102, y, "defensive_walls") end
end
for y = 39, 86 do
    if (y < 59 or y > 66) and (y < 82 or y > 85) then
        object("west_balcony_parapet_" .. y, "stone_wall_ne_sw", 35, y, "west_observation_balcony")
        object("east_balcony_parapet_" .. y, "stone_wall_ne_sw", 84, y, "east_observation_balcony")
    end
end
for x = 36, 83 do
    if (x < 56 or x > 63) and (x < 41 or x > 45) and (x < 74 or x > 78) then
        object("north_balcony_parapet_" .. x, "stone_wall_nw_se", x, 38, "north_observation_balcony")
    end
end
for x = 56, 63 do object("north_grand_stair_" .. x, "stone_stairs_nw", x, 38, "grand_staircases") end
for y = 60, 65 do
    object("west_grand_stair_" .. y, "stone_stairs_ne", 35, y, "grand_staircases")
    object("east_grand_stair_" .. y, "stone_stairs_ne", 84, y, "grand_staircases")
end
scatter("watchtower", "building.watchtower", {{19, 24}, {102, 24}, {19, 105}, {54, 105}, {66, 105}})
scatter("ridge_cliff", "landscape.cliff", {{10, 30}, {13, 31}, {17, 30}, {49, 11}, {68, 13},
    {105, 29}, {111, 29}, {109, 46}, {115, 46}, {14, 104}, {17, 107}, {20, 109}})
scatter("western_pine", "prop.pine", {{6, 39}, {8, 41}, {9, 44}, {11, 43}, {15, 40}, {16, 43}, {17, 44},
    {5, 55}, {9, 56}, {13, 55}, {16, 58}, {15, 69}, {9, 73}, {17, 77}, {15, 86}})
scatter("upper_pine", "prop.pine", {{28, 17}, {29, 20}, {31, 18}, {33, 19}, {34, 22}, {39, 11}, {45, 12},
    {49, 11}, {63, 19}, {66, 24}, {68, 18}, {70, 17}, {88, 16}, {97, 17}})
scatter("valley_pine", "prop.pine", {{24, 110}, {26, 107}, {35, 110}, {37, 123}, {42, 119}, {47, 110}, {53, 120},
    {65, 122}, {71, 116}, {80, 110}, {88, 118}, {97, 123}, {104, 115}, {118, 79}, {116, 89}, {122, 86}})
scatter("scree_rock", "prop.rock", {{7, 24}, {13, 39}, {17, 54}, {26, 19}, {31, 14}, {34, 9}, {55, 11},
    {62, 21}, {63, 15}, {92, 21}, {105, 18}, {115, 33}, {119, 58}, {119, 60}, {114, 72}, {86, 115}})
scatter("court_dummy", "prop.training_dummy", {{35, 91}, {35, 96}, {43, 91}, {43, 96}})
scatter("school_banner", "prop.banner", {{56, 35}, {64, 35}, {57, 94}, {63, 94}, {35, 16}, {39, 16},
    {43, 15}, {52, 15}, {43, 19}, {52, 19}})
scatter("garden_bench", "prop.bench", {{48, 93}, {51, 96}, {69, 95}, {72, 92}})
scatter("garden_bed", "prop.flowerbed", {{47, 94}, {48, 97}, {51, 94}, {69, 93}, {72, 96}})
scatter("grounds_marker", "prop.stone_marker", {{35, 14}, {39, 14}, {35, 19}, {39, 19}, {79, 16}, {61, 119}, {13, 58}})
scatter("shop_stall", "prop.market_stall", {{27, 97}, {30, 95}, {38, 100}})
scatter("gate_torch", "prop.torch", {{57, 104}, {63, 104}, {29, 25}, {35, 25}, {20, 60}, {20, 66}, {101, 62}, {101, 68}})
scatter("citadel_statues", "dragon_statue", {{52, 36}, {67, 36}})
scatter("outer_archery_targets", "archery_target", {{25, 113}, {25, 115}, {25, 117}})
scatter("outer_drill_dummies", "training_dummy", {{34, 112}, {35, 113}, {36, 112}, {34, 117}, {35, 118}, {36, 117}})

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
    width = 192, height = 192, zoneKind = "outdoor", origin = {x = 129, y = 33},
    links = {
        {to = "caldrath_peaks", x = 1, y = 96, targetX = 128, targetY = 64},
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
    width = 256, height = 256, zoneKind = "wilderness", origin = {x = 321, y = 1},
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
