dofile("Emberbound.codea/World.lua")
local World = EB.World
local maps = World.build()
local courtyard = maps.academy

local function blockedByNpc(map)
    return function(x, y) return World.blockedByNpc(map, x, y) end
end

local function checkPath(map, from, to)
    local path = assert(World.path(map, from.x, from.y, to.x, to.y, blockedByNpc(map)))
    local previous = World.cell(map, from.x, from.y)
    for _, cell in ipairs(path) do
        assert(math.abs(cell.x - previous.x) + math.abs(cell.y - previous.y) == 1)
        assert(World.canStep(map, previous, cell))
        assert(not World.blockedByNpc(map, cell.x, cell.y))
        previous = cell
    end
    assert(previous.x == to.x and previous.y == to.y)
end

assert(World.tileWidth == 128 and World.tileHeight == 64)
assert(courtyard.name == "Basalt Court")
assert(courtyard.spawn.x == 13 and courtyard.spawn.y == 24)
assert(#courtyard.exits == 11)
local facilityIds = {}
for _, exit in ipairs(courtyard.exits) do
    assert(not facilityIds[exit.target])
    facilityIds[exit.target] = true
    local room = assert(maps[exit.target])
    checkPath(courtyard, courtyard.spawn, exit)
    assert(exit.spawn.x == room.spawn.x and exit.spawn.y == room.spawn.y)
    local returnExit = room.exits[1]
    assert(returnExit.target == courtyard.id)
    checkPath(room, room.spawn, returnExit)
    checkPath(courtyard, returnExit.spawn, courtyard.spawn)
end
assert(facilityIds.arena and facilityIds.dragon_roosts and facilityIds.market)

local npcIds = {}
for _, map in pairs(maps) do
    for _, npc in ipairs(map.npcs) do
        local path = assert(World.closestTarget(map, map.spawn.x, map.spawn.y, npc.x, npc.y,
            blockedByNpc(map)), "NPC unreachable: " .. npc.id)
        local last = path[#path] or map.spawn
        assert(math.abs(last.x - npc.x) + math.abs(last.y - npc.y) == 1)
        assert(not npcIds[npc.id])
        npcIds[npc.id] = true
    end
end
for _, npcId in ipairs({"cademir", "fynn", "seraphina", "rowan", "kade", "liora", "mira",
    "tamsin", "merchant", "healer", "arena_marshal"}) do
    assert(npcIds[npcId], npcId .. " missing")
end

assert(not World.walkable(courtyard, 14, 4))
assert(not World.walkable(courtyard, 0, 0))
assert(not World.path(courtyard, 13, 24, 14, 4))
assert(not World.path(courtyard, 13, 24, 14, 24, function(x, y)
    return x == 14 and y == 24
end))
assert(#World.path(courtyard, 13, 24, 13, 24) == 0)
local doorPath = assert(World.path(courtyard, 13, 24, 13, 22))
assert(#doorPath == 2)

local arena = maps.arena
assert(#arena.combatSpawns.players == 3 and #arena.combatSpawns.enemies == 3)
local positions = {}
for _, spawns in pairs(arena.combatSpawns) do
    for _, spawn in ipairs(spawns) do
        local tile = World.cell(arena, spawn.x, spawn.y)
        assert(not positions[tile])
        assert(not World.blockedByNpc(arena, spawn.x, spawn.y))
        positions[tile] = true
        checkPath(arena, arena.spawn, spawn)
    end
end
local raised = World.cell(arena, 12, 5)
assert(raised.z == 1)
assert(World.canStep(arena, World.cell(arena, 11, 5), raised))
assert(not World.canStep(arena, { z = 3 }, raised))
assert(World.cell(arena, 8, 5).cover == 1)
assert(World.cell(arena, 6, 8).sight)
for _, tile in ipairs({ World.cell(arena, 7, 7), raised, World.cell(courtyard, 13, 24) }) do
    local sx, sy = World.project(tile.x, tile.y, tile.z)
    local x, y = World.unproject(sx, sy, tile.z)
    assert(x == tile.x and y == tile.y)
end
local sx, sy = World.project(12, 5, raised.z)
assert(World.pick(arena, sx, sy) == raised)
assert(not World.pick(arena, -7000, -7000))

local fixture = {}
function fixture:resolve(role)
    if role == "building.grand_hall" then
        return { footprint = { cells = {{x = -1, y = 0}, {x = 0, y = 1}}, cover = 1 } }
    end
end
function fixture:transition(base, neighbor, direction)
    if base == "terrain.grass" and neighbor == "terrain.stone_path" and direction == "east" then
        return { id = "test_official_path_transition" }
    end
end
local customMaps = World.build(fixture)
local custom = customMaps.academy
assert(World.walkable(custom, 14, 4))
assert(not World.walkable(custom, 13, 4))
assert(World.cell(custom, 13, 4).cover == 1)
assert(not World.walkable(custom, 14, 5))
assert(World.cell(custom, 12, 10).transition == "test_official_path_transition")
local roles = {}
for _, role in ipairs(World.assetRoles(customMaps)) do roles[role] = true end
assert(roles["test_official_path_transition"] and roles["character.cadet"] and roles["building.arena"])
checkPath(custom, custom.spawn, custom.exits[1])

function fixture:resolve(role)
    if role == "building.grand_hall" then
        return { footprint = { width = 1000000, height = 1000000, offsetX = -500000, offsetY = -500000,
            blocks = false } }
    end
end
local broad = World.build(fixture).academy
assert(#broad.objects[1].footprint == broad.width * broad.height)
assert(World.walkable(broad, broad.spawn.x, broad.spawn.y))

function fixture:resolve()
    return { footprint = { width = 1000000, height = 1000000, offsetX = -500000, offsetY = -500000 } }
end
local ok, problem = pcall(World.build, fixture)
assert(not ok and problem:find("No free position in academy", 1, true))

print("world: 11 connected facilities, NPC routes, projection, elevation, arena and asset metadata passed")
