-- Exercises the release loop across the real models without Codea hardware or artwork.
dofile("Emberbound.codea/World.lua")
dofile("Emberbound.codea/Campaign.lua")
dofile("Emberbound.codea/Combat.lua")

local World, Campaign, Combat = EB.World, EB.Campaign, EB.Combat
local maps = World.build()
local profile = Campaign.defaultProfile()
profile.name, profile.realm = "Iris", "Sunfields"
local cadet = assert(Campaign.new(profile))
local snapshots = {}
local storage = {
    read=function(key) return snapshots[key] end,
    write=function(key, value) snapshots[key] = value end
}

local function find(items, id)
    for _, item in ipairs(items) do
        if item.id == id then return item end
    end
    error("Missing world entry " .. id)
end

local function occupy(path)
    local map = cadet.location.map
    for _, tile in ipairs(assert(path, "Quest destination has no reachable path")) do
        assert(cadet:setLocation(map, tile.x, tile.y))
    end
end

local function visit(exitId)
    local position = cadet.location
    local map = maps[position.map]
    local exit = find(map.exits, exitId)
    occupy(World.path(map, position.x, position.y, exit.x, exit.y, function(x, y)
        return World.blockedByNpc(map, x, y)
    end))
    assert(cadet:setLocation(exit.target, exit.spawn.x, exit.spawn.y))
end

local function approach(npcId)
    local position = cadet.location
    local map = maps[position.map]
    local npc = find(map.npcs, npcId)
    occupy(World.closestTarget(map, position.x, position.y, npc.x, npc.y, function(x, y)
        return World.blockedByNpc(map, x, y)
    end))
    assert(math.abs(npc.x - cadet.location.x) + math.abs(npc.y - cadet.location.y) == 1)
end

approach("cademir")
assert(cadet:acceptQuest())
visit("library")
approach("seraphina")
assert(cadet:toggleCompanion("seraphina"))
assert(cadet:bond("seraphina", 1, "greeting.seraphina"))
visit("academy")
visit("market")
approach("merchant")
assert(cadet:buy("padded_coat"))
assert(cadet:equip("padded_coat"))
visit("academy")
visit("arena")
approach("arena_marshal")
assert(cadet:save(storage))

cadet = assert(Campaign.load(storage))
assert(cadet.location.map == "arena" and cadet:battleReady())
local battle = Combat.training(maps[cadet.location.map], cadet)
assert(battle.byId.cadet.armor == 1 and #battle.units == 6)

local function runAI()
    local steps = 0
    while battle:active() and battle:active().team ~= "player" do
        assert(battle:stepAI())
        steps = steps + 1
        assert(steps < 90, "AI did not finish its turn")
    end
end

runAI()
assert(battle:move(9, 6))
assert(battle:endTurn())
runAI()
assert(battle:act("sunder", "ward"))
assert(battle:act("brace", "cadet"))
assert(battle:endTurn())
runAI()
assert(battle:act("pin", "flank"))
assert(battle:endTurn())
runAI()
assert(battle:act("shot", "bow"))
assert(battle:act("brace", "cadet"))
assert(battle:endTurn())
runAI()
assert(battle.outcome == "victory", table.concat(battle.log, "\n"))
assert(cadet:recordBattle(battle.outcome))
assert(cadet:save(storage))

cadet = assert(Campaign.load(storage))
assert(cadet.quest == "victorious" and cadet.cadet.xp == 45)
assert(not cadet:recordBattle("victory"))
visit("academy")
approach("cademir")
assert(cadet:claimQuest())
assert(cadet:equip("formation_badge"))
assert(cadet:save(storage))

cadet = assert(Campaign.load(storage))
assert(cadet.cadet.name == "Iris" and cadet.cadet.level == 2)
assert(cadet.quest == "complete" and not cadet:battleReady())
assert(not cadet:claimQuest())
assert(cadet.equipment.accessory == "formation_badge" and cadet.coins == 26)
assert(cadet.location.map == "academy" and cadet.relationships.seraphina == 1)
assert(cadet.reputation.Sunfields == 2)
print("first playable: cadet creation, academy routes, quest, shop, arena victory, rewards and continue passed")
