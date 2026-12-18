EB = EB or {}
local World = {}
EB.World = World

World.tileWidth = 128
World.tileHeight = 64
World.levelHeight = 24

local NORTH = { x = 0, y = -1, side = "north" }
local WEST = { x = -1, y = 0, side = "west" }
local EAST = { x = 1, y = 0, side = "east" }
local SOUTH = { x = 0, y = 1, side = "south" }
local neighbors = { NORTH, WEST, EAST, SOUTH }

function World.cell(map, x, y)
    local row = map.tiles[y]
    return row and row[x]
end

function World.walkable(map, x, y)
    local tile = World.cell(map, x, y)
    return tile ~= nil and not tile.blocked
end

function World.blockedByNpc(map, x, y)
    for _, npc in ipairs(map.npcs) do
        if npc.x == x and npc.y == y then return true end
    end
    return false
end

function World.canStep(map, from, to)
    return to ~= nil and not to.blocked and math.abs(to.z - from.z) <= 1
end

function World.project(x, y, z)
    return (x - y) * World.tileWidth / 2,
        -(x + y) * World.tileHeight / 2 + (z or 0) * World.levelHeight
end

function World.unproject(sx, sy, z)
    local difference = sx * 2 / World.tileWidth
    local sum = ((z or 0) * World.levelHeight - sy) * 2 / World.tileHeight
    return (sum + difference) * 0.5, (sum - difference) * 0.5
end

function World.pick(map, sx, sy)
    local front
    for z = 0, map.maxLevel or 0 do
        local x, y = World.unproject(sx, sy, z)
        local tile = World.cell(map, math.floor(x + 0.5), math.floor(y + 0.5))
        if tile and tile.z == z then
            local depth = tile.x + tile.y
            if not front or depth > front.x + front.y
                or (depth == front.x + front.y and tile.z > front.z) then
                front = tile
            end
        end
    end
    return front
end

local function findPath(map, startX, startY, goal, blocked)
    local start = World.cell(map, startX, startY)
    if not start then return nil end
    local queue, previous = { start }, { [start] = start }
    local first = 1
    while first <= #queue do
        local tile = queue[first]
        first = first + 1
        if goal(tile) then
            local route = {}
            while tile ~= start do
                route[#route + 1] = tile
                tile = previous[tile]
            end
            local path = {}
            for i = #route, 1, -1 do path[#path + 1] = route[i] end
            return path
        end
        for _, offset in ipairs(neighbors) do
            local nextTile = World.cell(map, tile.x + offset.x, tile.y + offset.y)
            if World.canStep(map, tile, nextTile) and not previous[nextTile]
                and (not blocked or not blocked(nextTile.x, nextTile.y)) then
                previous[nextTile] = tile
                queue[#queue + 1] = nextTile
            end
        end
    end
end

function World.path(map, startX, startY, goalX, goalY, blocked)
    if not World.walkable(map, goalX, goalY) then return nil end
    return findPath(map, startX, startY, function(tile)
        return tile.x == goalX and tile.y == goalY
    end, blocked)
end

function World.closestTarget(map, startX, startY, targetX, targetY, blocked)
    local target = World.cell(map, targetX, targetY)
    if not target then return nil end
    return findPath(map, startX, startY, function(tile)
        return math.abs(tile.x - targetX) + math.abs(tile.y - targetY) == 1
            and math.abs(tile.z - target.z) <= 1
    end, function(x, y)
        return (x == targetX and y == targetY) or (blocked and blocked(x, y))
    end)
end

local function newMap(id, name, width, height, groundAt)
    local map = {
        id = id, name = name, width = width, height = height, maxLevel = 0,
        tiles = {}, objects = {}, npcs = {}, exits = {}
    }
    for y = 1, height do
        local row = {}
        map.tiles[y] = row
        for x = 1, width do
            local ground, z = groundAt(x, y)
            row[x] = {
                x = x, y = y, z = z or 0, ground = ground,
                blocked = false, sight = false, cover = 0
            }
            map.maxLevel = math.max(map.maxLevel, row[x].z)
        end
    end
    return map
end

local function placeObject(map, assets, art, x, y, options)
    local tile = assert(World.cell(map, x, y), "Object anchor outside " .. map.id)
    local entry = assets and assets:resolve(art)
    local footprint = entry and entry.footprint
    local info = {
        x = x, y = y, z = tile.z, art = art,
        building = options.building == true, footprint = {}
    }
    local blocks = options.blocks ~= false
    if footprint and type(footprint.blocks) == "boolean" then blocks = footprint.blocks end
    local cover = (footprint and tonumber(footprint.cover)) or options.cover or 0
    local sight = options.sight == true and blocks

    local function occupy(dx, dy)
        local occupied = World.cell(map, x + dx, y + dy)
        if not occupied then return end
        info.footprint[#info.footprint + 1] = { x = occupied.x, y = occupied.y }
        occupied.blocked = occupied.blocked or blocks
        occupied.cover = math.max(occupied.cover, cover)
        occupied.sight = occupied.sight or sight
    end

    if footprint and footprint.cells and #footprint.cells > 0 then
        for _, relative in ipairs(footprint.cells) do
            occupy(relative.x or relative[1], relative.y or relative[2])
        end
    else
        local width = (footprint and footprint.width) or options.width or 1
        local height = (footprint and footprint.height) or options.height or 1
        local offsetX = math.floor(((footprint and footprint.offsetX) or options.offsetX or 0) + 0.5)
        local offsetY = math.floor(((footprint and footprint.offsetY) or options.offsetY or 0) + 0.5)
        local firstX, lastX = math.max(offsetX, 1 - x), math.min(offsetX + width - 1, map.width - x)
        local firstY, lastY = math.max(offsetY, 1 - y), math.min(offsetY + height - 1, map.height - y)
        for dy = firstY, lastY do
            for dx = firstX, lastX do occupy(dx, dy) end
        end
    end
    map.objects[#map.objects + 1] = info
end

local lightCover = { cover = 1 }
local solidCover = { cover = 2, sight = true }
local decoration = { blocks = false }

local function addProps(map, assets, props)
    for _, prop in ipairs(props) do
        placeObject(map, assets, "prop." .. prop[1], prop[2], prop[3], prop[4] or lightCover)
    end
end

local function freePosition(map, x, y, origin, reserved)
    local function candidate(a, b)
        if World.walkable(map, a, b) and not World.blockedByNpc(map, a, b)
            and (not reserved or not reserved(a, b))
            and (not origin or World.path(map, origin.x, origin.y, a, b, function(u, v)
                return World.blockedByNpc(map, u, v)
            end)) then
            return { x = a, y = b }
        end
    end
    for radius = 0, map.width + map.height do
        for dy = -radius, radius do
            local dx = radius - math.abs(dy)
            local position = candidate(x - dx, y + dy)
            if not position and dx > 0 then position = candidate(x + dx, y + dy) end
            if position then return position end
        end
    end
    error("No free position in " .. map.id)
end

local function addNpc(map, id, name, x, y, art)
    local position = freePosition(map, x, y, map.spawn, function(a, b)
        return a == map.spawn.x and b == map.spawn.y
    end)
    local npc = {
        id = id, name = name, x = position.x, y = position.y,
        art = "character." .. (art or id)
    }
    map.npcs[#map.npcs + 1] = npc
    return npc
end

local facilities = {
    {
        id = "grand_hall", title = "Grand Hall", x = 14, y = 4, door = {14, 5},
        size = {12, 11}, props = {{"banner", 3, 2}, {"banner", 9, 2},
            {"table", 5, 5}, {"table", 8, 5}, {"torch", 2, 8}, {"torch", 11, 8}}
    },
    {
        id = "dormitories", title = "Dormitories", x = 6, y = 20, door = {6, 21},
        size = {11, 10}, props = {{"bed", 3, 3}, {"bed", 3, 5}, {"bed", 3, 7},
            {"bed", 8, 3}, {"bed", 8, 5}, {"bed", 8, 7}, {"crate", 2, 8}},
        npc = {"kade", "Kade Mercer", 7, 7}
    },
    {
        id = "classrooms", title = "Classrooms", x = 6, y = 13, door = {6, 14},
        size = {12, 10}, props = {{"desk", 3, 4}, {"desk", 6, 4}, {"desk", 9, 4},
            {"desk", 3, 6}, {"desk", 6, 6}, {"desk", 9, 6}, {"bookshelf", 11, 3}}
    },
    {
        id = "library", title = "Library", x = 7, y = 7, door = {7, 8},
        size = {13, 10}, props = {{"bookshelf", 3, 2, solidCover}, {"bookshelf", 3, 5, solidCover},
            {"bookshelf", 10, 2, solidCover}, {"bookshelf", 10, 5, solidCover}, {"desk", 6, 4}},
        npc = {"seraphina", "Seraphina Vale", 7, 6}
    },
    {
        id = "infirmary", title = "Infirmary", x = 21, y = 20, door = {21, 21},
        size = {10, 9}, props = {{"bed", 3, 3}, {"bed", 3, 6}, {"bed", 8, 3},
            {"table", 7, 5}, {"crate", 8, 7}},
        npc = {"healer", "Academy Healer", 6, 5, "cadet"}
    },
    {
        id = "armory", title = "Armory", x = 23, y = 13, door = {23, 14},
        size = {11, 9}, props = {{"forge", 3, 3, solidCover}, {"crate", 3, 6},
            {"crate", 8, 2}, {"table", 8, 5}, {"torch", 9, 6}},
        npc = {"rowan", "Rowan Blackwell", 7, 6}
    },
    {
        id = "market", art = "merchant", title = "Quartermaster", x = 9, y = 25, door = {9, 26},
        size = {11, 8}, props = {{"market_stall", 4, 2}, {"market_stall", 8, 3},
            {"crate", 3, 6}, {"crate", 7, 5}},
        npc = {"merchant", "Quartermaster", 6, 4}
    },
    {
        id = "arena", title = "Combat Arena", x = 22, y = 25, door = {22, 26}
    },
    {
        id = "mess_hall", title = "Mess Hall", x = 22, y = 7, door = {22, 8},
        size = {12, 10}, props = {{"table", 3, 3}, {"table", 8, 3}, {"table", 3, 6},
            {"table", 8, 6}, {"torch", 2, 8}, {"torch", 10, 8}},
        npc = {"mira", "Mira Calder", 7, 5}
    },
    {
        id = "wing_headquarters", title = "Wing Headquarters", x = 3, y = 25, door = {3, 26},
        size = {11, 9}, props = {{"banner", 3, 2}, {"banner", 8, 2}, {"desk", 5, 4},
            {"bench", 4, 6}, {"bench", 8, 6}},
        npc = {"tamsin", "Tamsin Hale", 6, 4}
    },
    {
        id = "dragon_roosts", title = "Dragon Roosts", x = 25, y = 4, door = {25, 5},
        size = {13, 11}, props = {{"rock", 3, 2, solidCover}, {"rock", 8, 3, solidCover},
            {"railing", 8, 5}, {"railing", 10, 5}, {"torch", 7, 8}},
        npc = {"liora", "Liora Ashwin", 6, 6}
    }
}

local function academy(assets)
    local map = newMap("academy", "Basalt Court", 27, 27, function(x, y)
        local z = (x >= 24 and y <= 5) and 1 or 0
        if x >= 11 and x <= 17 and y >= 17 and y <= 22 then
            return "terrain.training_yard", z
        end
        if (x >= 13 and x <= 15) or y == 8 or y == 14 or y == 21 or y >= 26
            or (y == 5 and x >= 14 and x <= 25) then
            return "terrain.stone_path", z
        end
        return "terrain.grass", z
    end)
    for _, facility in ipairs(facilities) do
        placeObject(map, assets, "building." .. (facility.art or facility.id), facility.x, facility.y,
            { building = true, width = 3, height = 2, offsetX = -1, offsetY = -1, sight = true, cover = 2 })
    end
    addProps(map, assets, {
        {"tree", 2, 3, solidCover}, {"tree", 3, 8, solidCover}, {"tree", 4, 16, solidCover},
        {"tree", 3, 21, solidCover}, {"tree", 10, 5, solidCover}, {"tree", 18, 4, solidCover},
        {"tree", 25, 10, solidCover}, {"tree", 25, 16, solidCover}, {"tree", 24, 23, solidCover},
        {"bench", 11, 11}, {"bench", 17, 11}, {"bench", 10, 18},
        {"banner", 12, 24}, {"banner", 16, 24}, {"banner", 12, 8}, {"banner", 16, 8},
        {"training_dummy", 11, 19}, {"training_dummy", 16, 18}, {"training_dummy", 17, 20},
        {"crate", 20, 12}, {"market_stall", 8, 23}, {"rock", 26, 6, solidCover}
    })
    map.spawn = freePosition(map, 13, 24)
    addNpc(map, "cademir", "General Cademir Valestryn", 14, 21, "general_cademir")
    addNpc(map, "fynn", "Fynn Atlas", 14, 23)
    return map
end

local function arena(assets)
    local map = newMap("arena", "Combat Arena", 14, 12, function(x, y)
        if y <= 3 or (x >= 12 and y <= 8) then return "terrain.stone_path", 1 end
        return "terrain.training_yard", 0
    end)
    addProps(map, assets, {
        {"banner", 2, 2}, {"banner", 13, 2}, {"crate", 5, 4}, {"crate", 8, 8},
        {"training_dummy", 9, 3, solidCover}, {"training_dummy", 6, 8, solidCover},
        {"barrel", 8, 5}, {"crate", 10, 8}, {"railing", 13, 6},
        {"torch", 4, 10, decoration}, {"torch", 10, 10, decoration}
    })
    map.spawn = freePosition(map, 7, 10)
    addNpc(map, "arena_marshal", "Arena Marshal", 7, 8, "cadet")
    map.combatSpawns = { players = {}, enemies = {} }
    for _, side in ipairs({
        {map.combatSpawns.players, {{3, 6}, {3, 5}, {3, 7}}},
        {map.combatSpawns.enemies, {{10, 5}, {11, 6}, {10, 7}}}
    }) do
        for _, location in ipairs(side[2]) do
            local spawn = freePosition(map, location[1], location[2], map.spawn)
            -- Keep subsequent deployment positions distinct when a footprint
            -- moves a spawn onto a nearby authored position.
            local tile = World.cell(map, spawn.x, spawn.y)
            tile.blocked = true
            side[1][#side[1] + 1] = spawn
        end
    end
    for _, spawns in pairs(map.combatSpawns) do
        for _, spawn in ipairs(spawns) do World.cell(map, spawn.x, spawn.y).blocked = false end
    end
    return map
end

local function interior(assets, facility)
    local roost = facility.id == "dragon_roosts"
    local map = newMap(facility.id, facility.title, facility.size[1], facility.size[2], function(_, y)
        if roost then return "terrain.roost", y <= 4 and 1 or 0 end
        return "terrain.interior_floor", 0
    end)
    map.interior = not roost
    addProps(map, assets, facility.props)
    map.spawn = freePosition(map, math.floor((map.width + 1) / 2), map.height - 2)
    if facility.npc then addNpc(map, table.unpack(facility.npc)) end
    return map
end

local function addExit(map, id, label, position, target, spawn)
    map.exits[#map.exits + 1] = {
        id = id, label = label, x = position.x, y = position.y,
        target = target, spawn = { x = spawn.x, y = spawn.y }
    }
end

local function applyTransitions(assets, maps)
    if not assets or not assets.transition then return end
    local cache = {}
    for _, map in pairs(maps) do
        for _, row in ipairs(map.tiles) do
            for _, tile in ipairs(row) do
                for _, offset in ipairs(neighbors) do
                    local other = World.cell(map, tile.x + offset.x, tile.y + offset.y)
                    if other and other.ground ~= tile.ground then
                        local key = table.concat({tile.ground, other.ground, offset.side}, "|")
                        if cache[key] == nil then
                            local transition = assets:transition(tile.ground, other.ground, offset.side)
                            cache[key] = (transition and (transition.path or transition.id)) or false
                        end
                        if cache[key] then
                            tile.transition = cache[key]
                            break
                        end
                    end
                end
            end
        end
    end
end

function World.build(assets)
    local maps = { academy = academy(assets), arena = arena(assets) }
    local courtyard = maps.academy
    for _, facility in ipairs(facilities) do
        local room = maps[facility.id] or interior(assets, facility)
        maps[room.id] = room
        local door = freePosition(courtyard, facility.door[1], facility.door[2], courtyard.spawn, function(x, y)
            for _, exit in ipairs(courtyard.exits) do
                if x == exit.x and y == exit.y then return true end
            end
        end)
        local outside = freePosition(courtyard, door.x, math.min(door.y + 1, courtyard.height), door)
        local inside = freePosition(room, room.spawn.x, room.height, room.spawn)
        addExit(courtyard, facility.id, facility.title, door, facility.id, room.spawn)
        addExit(room, "academy", "Courtyard", inside, "academy", outside)
    end
    applyTransitions(assets, maps)
    return maps
end

function World.assetRoles(maps)
    local unique = { ["character.cadet"] = true, ["character.training_opponent"] = true }
    for _, map in pairs(maps) do
        for _, row in ipairs(map.tiles) do
            for _, tile in ipairs(row) do
                unique[tile.ground] = true
                if tile.transition then unique[tile.transition] = true end
            end
        end
        for _, object in ipairs(map.objects) do unique[object.art] = true end
        for _, npc in ipairs(map.npcs) do unique[npc.art] = true end
    end
    local roles = {}
    for role in pairs(unique) do roles[#roles + 1] = role end
    table.sort(roles)
    return roles
end
