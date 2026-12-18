dofile("Emberbound.codea/Combat.lua")
local Combat = EB.Combat

local function map(width, height)
    local board = {width = width, height = height, tiles = {}}
    for y = 1, height do
        board.tiles[y] = {}
        for x = 1, width do board.tiles[y][x] = {x = x, y = y, z = 0, cover = 0} end
    end
    return board
end

local function unit(id, team, x, y, initiative, actions)
    return {id = id, team = team, x = x, y = y, initiative = initiative, actionIds = actions}
end

local function equal(actual, expected, message)
    assert(actual == expected, (message or "value") .. ": expected " .. tostring(expected)
        .. ", received " .. tostring(actual))
end

local function reachable(battle, x, y)
    for _, point in ipairs(battle:reachable()) do
        if point.x == x and point.y == y then return point end
    end
end

-- Initiative, AP, occupancy, movement budgets and walkable routes.
do
    local board = map(8, 4)
    board.tiles[2][2].blocked = true
    board.tiles[1][2].z = 2
    local battle = Combat.new(board, {unit("rival", "enemy", 3, 2, 1), unit("cadet", "player", 1, 2, 2)})
    equal(battle:active().id, "cadet", "initiative order")
    equal(battle:active().ap, 3, "turn start AP")
    assert(not reachable(battle, 2, 1), "cannot climb a two-level ledge")
    assert(not reachable(battle, 2, 2), "cannot enter a blocked tile")
    assert(not reachable(battle, 3, 2), "cannot enter an occupied tile")
    equal(reachable(battle, 3, 3).cost, 2, "routing around a blocker spends AP")
    local moved, effect = battle:move(3, 3)
    assert(moved)
    equal(#effect.path, 3, "three-step movement path")
    equal(effect.path[1].x, 1, "route avoids cover obstacle")
    equal(effect.path[1].y, 3, "route goes south")
    equal(battle:active().ap, 1, "movement spends AP")
    assert(not battle:move(8, 4), "cannot move outside the remaining range")
    assert(not battle:act("strike", "rival"), "cannot act without AP")
    assert(battle:endTurn())
    equal(battle:active().id, "rival", "second in initiative order")
    assert(battle:endTurn())
    equal(battle.round, 2, "round advances on wrap")
    equal(battle:active().ap, 3, "AP refreshes next turn")
end

-- Sight checks, cover from an actual adjacent obstacle, a high-ground shot, and a pincer.
do
    local board = map(6, 4)
    board.tiles[2][3].blocked, board.tiles[2][3].sight, board.tiles[2][3].cover = true, true, 2
    local battle = Combat.new(board, {
        unit("cadet", "player", 1, 2, 4), unit("rival", "enemy", 4, 2, 1)
    })
    local shot, reason = battle:preview("shot", "rival")
    assert(not shot and reason == "Terrain blocks line of sight.")
    board.tiles[2][3].sight = false
    shot = assert(battle:preview("shot", "rival"))
    equal(shot.cover, 2, "incoming cover")
    equal(shot.damage, 1, "cover damage reduction")
    board.tiles[2][1].z = 1
    shot = assert(battle:preview("shot", "rival"))
    equal(shot.elevation, 2, "high ground damage bonus")
    equal(shot.cover, 1, "high ground reduces target cover")
    equal(shot.damage, 4, "damage combines cover and high ground")
    assert(not battle:preview("strike", "rival"), "melee needs adjacency")

    local flanked = Combat.new(board, {unit("cadet", "player", 3, 3, 4),
        unit("partner", "ally", 5, 3, 3), unit("rival", "enemy", 4, 3, 1)})
    local strike = assert(flanked:preview("strike", "rival"))
    assert(strike.flanked, "a companion opposite the attacker enables a flank")
    equal(strike.damage, 5, "flank damage bonus")
    board.tiles[3][3].z = 2
    assert(not flanked:preview("strike", "rival"), "melee cannot reach across a high ledge")
end

-- Ability availability, cooldown durations, slowing, brace and effect expiry.
do
    local battle = Combat.new(map(7, 4), {
        unit("cadet", "player", 1, 2, 4, {"strike", "pin", "brace"}),
        unit("rival", "enemy", 2, 2, 1)
    })
    assert(battle:act("pin", "rival"))
    assert(battle:act("brace"))
    equal(battle.byId.rival.status.Slowed, 2, "pin applies a debuff")
    equal(battle.byId.cadet.status.Guarded, 1, "brace applies guard")
    equal(battle:actions()[2].cooldown, 2, "ability enters cooldown")
    assert(battle:endTurn())
    equal(battle.byId.rival.status.Slowed, 1, "debuff survives the target's turn start")
    assert(not reachable(battle, 6, 2), "slow cuts movement range")
    local strike = assert(battle:preview("strike", "cadet"))
    equal(strike.guard, 2, "guard reduces incoming damage")
    equal(strike.damage, 2, "guarded damage")
    assert(battle:endTurn())
    equal(battle.byId.cadet.status.Guarded, nil, "guard expires at caster's next turn")
    assert(not battle:preview("pin", "rival"), "pin still cooling next turn")
    assert(battle:endTurn())
    equal(battle.byId.rival.status.Slowed, nil, "slow expires by target's second turn")
    assert(battle:endTurn())
    assert(battle:preview("pin", "rival"), "pin becomes available again")
end

-- A complete victory and defeat with the same turn and outcome functions as Codea.
do
    local cadet = unit("cadet", "player", 2, 2, 4, {"strike"})
    local rival = unit("rival", "enemy", 3, 2, 3, {"strike"})
    rival.maxHp = 4
    local winner = Combat.new(map(4, 3), {cadet, rival})
    assert(winner:act("strike", "rival"))
    equal(winner.outcome, "victory", "defeating last enemy wins")
    equal(winner:active(), nil, "outcome stops the turn loop")
    assert(not winner:endTurn())

    cadet.maxHp, rival.maxHp = 4, 7
    local loser = Combat.new(map(4, 3), {cadet, rival})
    assert(loser:endTurn())
    assert(loser:stepAI())
    equal(loser.outcome, "defeat", "enemy AI can defeat the player")
end

-- Ally AI advances around an obstacle and finishes the fight after a player turn.
do
    local board = map(7, 4)
    board.tiles[2][3].blocked, board.tiles[2][3].sight = true, true
    local cadet = unit("cadet", "player", 1, 4, 4)
    local ally = unit("partner", "ally", 2, 2, 3, {"strike"})
    local rival = unit("rival", "enemy", 4, 2, 1, {"strike"})
    rival.maxHp = 4
    local battle = Combat.new(board, {cadet, ally, rival})
    assert(battle:endTurn())
    local moved, effect = battle:stepAI()
    assert(moved and effect.path and #effect.path >= 2, "ally goes around blocking cover")
    for _ = 1, 20 do
        if battle.outcome then break end
        if battle:active().team == "player" then assert(battle:endTurn())
        else assert(battle:stepAI()) end
    end
    equal(battle.outcome, "victory", "ally AI can win the bout")
end

-- The authored arena can run the campaign's default squad and a solo assessment to completion.
do
    dofile("Emberbound.codea/Campaign.lua")
    dofile("Emberbound.codea/World.lua")
    local arena = EB.World.build().arena
    for _, solo in ipairs({false, true}) do
        local campaign = assert(EB.Campaign.new(EB.Campaign.defaultProfile()))
        assert(campaign:acceptQuest())
        if solo then assert(campaign:toggleCompanion("fynn")) end
        local battle = Combat.training(arena, campaign)
        equal(battle:active().id, "cadet", "the cadet has the first action in training")
        equal(#battle.units, solo and 3 or 5, "training deploys the selected squad and scales opponents")
        for _ = 1, 150 do
            if battle.outcome then break end
            local actor = battle:active()
            local team = actor.team
            if team == "player" then actor.team = "ally" end
            assert(battle:stepAI())
            actor.team = team
        end
        equal(battle.outcome, "victory", "the authored assessment can be won")
        assert(campaign:recordBattle(battle.outcome))
        equal(campaign.quest, "victorious", "the campaign records the completed bout")
    end
end

print("Combat passed (movement, AP, initiative, covers, LOS, flanking, elevation, statuses, AI, victory and defeat)")
