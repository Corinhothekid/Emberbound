EB = EB or {}

local Combat = {}
Combat.__index = Combat
EB.Combat = Combat

local abilities = {
    strike = {id = "strike", name = "Strike", cost = 2, range = 1, power = 3, stat = "power"},
    shot = {id = "shot", name = "Shot", cost = 2, range = 5, power = 2, stat = "focus"},
    sunder = {id = "sunder", name = "Sunder", cost = 2, range = 1, power = 4,
        stat = "power", status = "Exposed", cooldown = 2},
    pin = {id = "pin", name = "Pinning Shot", cost = 2, range = 5, power = 2,
        stat = "focus", status = "Slowed", cooldown = 2},
    brace = {id = "brace", name = "Brace", cost = 1, range = 0,
        status = "Guarded", self = true, cooldown = 2}
}

local directions = {{1, 0}, {0, 1}, {-1, 0}, {0, -1}}
local defaultActions = {"strike", "shot", "brace"}

local function copy(source)
    local result = {}
    for key, value in pairs(source or {}) do result[key] = value end
    return result
end

local function cell(map, x, y)
    return map.tiles[y] and map.tiles[y][x]
end

local function height(map, x, y)
    local tile = cell(map, x, y)
    return tile and tile.z or 0
end

local function distance(ax, ay, bx, by)
    return math.abs(ax - bx) + math.abs(ay - by)
end

local function hostile(a, b)
    return (a.team == "enemy") ~= (b.team == "enemy")
end

function Combat:occupant(x, y)
    for _, unit in ipairs(self.units) do
        if unit.hp > 0 and unit.x == x and unit.y == y then return unit end
    end
end

function Combat:active()
    if not self.outcome then return self.units[self.turn] end
end

function Combat:record(text)
    self.log[#self.log + 1] = text
    if #self.log > 32 then table.remove(self.log, 1) end
end

function Combat:resolveOutcome()
    local allies, enemies = false, false
    for _, unit in ipairs(self.units) do
        if unit.hp > 0 then
            if unit.team == "enemy" then enemies = true else allies = true end
        end
    end
    if not allies then
        self.outcome = "defeat"
        self:record("The sparring squad yielded.")
    elseif not enemies then
        self.outcome = "victory"
        self:record("The sparring squad won the bout.")
    end
    return self.outcome
end

local function tickTimers(timers)
    for key, remaining in pairs(timers) do
        if remaining > 1 then timers[key] = remaining - 1 else timers[key] = nil end
    end
end

function Combat:beginTurn()
    local unit = self:active()
    if not unit then return end
    unit.ap = unit.maxAp
    tickTimers(unit.cooldowns)
    tickTimers(unit.status)
    self.reachCache = nil
end

function Combat.new(map, roster)
    assert(map and map.width and map.height and map.tiles, "Combat requires a tile map")
    local battle = setmetatable({map = map, units = {}, byId = {}, turn = 1, round = 1, log = {}}, Combat)
    for index, entry in ipairs(roster) do
        local unit = copy(entry)
        local tile = cell(map, unit.x, unit.y)
        assert(unit.id and not battle.byId[unit.id], "Combat unit IDs must be unique")
        assert(tile and not tile.blocked and not battle:occupant(unit.x, unit.y),
            "Invalid combat spawn for " .. unit.id)
        assert(unit.team == "player" or unit.team == "ally" or unit.team == "enemy", "Invalid combat team")
        unit.name = unit.name or unit.id
        unit.power, unit.agility, unit.focus = unit.power or 1, unit.agility or 1, unit.focus or 1
        unit.armor = unit.armor or 0
        unit.maxHp = unit.maxHp or unit.hp or 16
        unit.hp = unit.hp or unit.maxHp
        unit.maxAp, unit.ap = unit.maxAp or 3, 0
        unit.stride = unit.stride or 2
        unit.cooldowns, unit.status = copy(unit.cooldowns), copy(unit.status)
        unit.actionIds = copy(unit.actionIds or defaultActions)
        unit.art = unit.art or unit.visual
        unit.initiative = unit.initiative or unit.agility
        unit.rosterIndex = index
        battle.units[#battle.units + 1] = unit
        battle.byId[unit.id] = unit
    end
    table.sort(battle.units, function(a, b)
        if a.initiative == b.initiative then return a.rosterIndex < b.rosterIndex end
        return a.initiative > b.initiative
    end)
    battle:record("The bout begins.")
    if not battle:resolveOutcome() then
        while battle.units[battle.turn].hp <= 0 do battle.turn = battle.turn + 1 end
        battle:beginTurn()
    end
    return battle
end

function Combat:endTurn()
    local unit = self:active()
    if not unit then return false, "The bout has ended." end
    unit.ap = 0
    repeat
        self.turn = self.turn + 1
        if self.turn > #self.units then
            self.turn = 1
            self.round = self.round + 1
        end
    until self.units[self.turn].hp > 0
    self:beginTurn()
    return true
end

local function moveCost(unit, steps)
    local stride = math.max(1, unit.stride - (unit.status.Slowed and 1 or 0))
    return math.ceil(steps / stride)
end

local function tilesInReach(battle, unit)
    local start = {x = unit.x, y = unit.y, steps = 0}
    local queue, seen = {start}, {[unit.y * battle.map.width + unit.x] = true}
    local reachable = {}
    local index = 1
    while queue[index] do
        local from = queue[index]
        index = index + 1
        local cost = moveCost(unit, from.steps + 1)
        if cost <= unit.ap then
            local fromHeight = height(battle.map, from.x, from.y)
            for _, offset in ipairs(directions) do
                local x, y = from.x + offset[1], from.y + offset[2]
                local tile = cell(battle.map, x, y)
                local key = y * battle.map.width + x
                if tile and not seen[key] and not tile.blocked and not battle:occupant(x, y)
                    and math.abs((tile.z or 0) - fromHeight) <= 1 then
                    local point = {x = x, y = y, steps = from.steps + 1, cost = cost, from = from}
                    seen[key] = true
                    queue[#queue + 1] = point
                    reachable[#reachable + 1] = point
                end
            end
        end
    end
    return reachable
end

function Combat:reachable()
    local unit = self:active()
    if not unit then return {} end
    self.reachCache = self.reachCache or tilesInReach(self, unit)
    return self.reachCache
end

function Combat:move(x, y)
    local unit = self:active()
    if not unit then return false, "The bout has ended." end
    for _, point in ipairs(self:reachable()) do
        if point.x == x and point.y == y then
            local reverse, path = {}, {}
            local step = point
            while step.from do
                reverse[#reverse + 1] = {x = step.x, y = step.y}
                step = step.from
            end
            for index = #reverse, 1, -1 do path[#path + 1] = reverse[index] end
            unit.x, unit.y, unit.ap = x, y, unit.ap - point.cost
            self.reachCache = nil
            return true, {path = path, cost = point.cost, unit = unit}
        end
    end
    return false, "That tile is outside movement range."
end

function Combat:actions()
    local unit = self:active()
    local actions = {}
    if unit then
        for _, id in ipairs(unit.actionIds) do
            local action = copy(assert(abilities[id], "Unknown combat ability " .. tostring(id)))
            action.cooldown = unit.cooldowns[id] or 0
            action.available = action.cooldown == 0 and unit.ap >= action.cost
            actions[#actions + 1] = action
        end
    end
    return actions
end

local function opaque(map, x, y, eye)
    local tile = cell(map, x, y)
    return not tile or tile.sight == true or (tile.z or 0) >= eye
end

local function visible(map, ax, ay, bx, by)
    local deltaX, deltaY = bx - ax, by - ay
    local spanX, spanY = math.abs(deltaX), math.abs(deltaY)
    local stepX = deltaX < 0 and -1 or 1
    local stepY = deltaY < 0 and -1 or 1
    local originEye, targetEye = height(map, ax, ay) + 1, height(map, bx, by) + 1
    local x, y, crossedX, crossedY = ax, ay, 0, 0
    while x ~= bx or y ~= by do
        local nextX = spanX == 0 and math.huge or (crossedX + 0.5) / spanX
        local nextY = spanY == 0 and math.huge or (crossedY + 0.5) / spanY
        if math.abs(nextX - nextY) < 0.000001 then
            local eye = originEye + (targetEye - originEye) * nextX
            if opaque(map, x + stepX, y, eye) and opaque(map, x, y + stepY, eye) then return false end
            x, y = x + stepX, y + stepY
            crossedX, crossedY = crossedX + 1, crossedY + 1
        elseif nextX < nextY then
            x, crossedX = x + stepX, crossedX + 1
        else
            y, crossedY = y + stepY, crossedY + 1
        end
        if x ~= bx or y ~= by then
            local fraction = ((x - ax) * deltaX + (y - ay) * deltaY) / (deltaX ^ 2 + deltaY ^ 2)
            local eye = originEye + (targetEye - originEye) * fraction
            if opaque(map, x, y, eye) then return false end
        end
    end
    return true
end

local function isFlanked(battle, attacker, target, x, y)
    local dx, dy = x - target.x, y - target.y
    for _, ally in ipairs(battle.units) do
        if ally ~= attacker and ally.hp > 0 and not hostile(attacker, ally)
            and distance(ally.x, ally.y, target.x, target.y) == 1
            and dx * (ally.x - target.x) + dy * (ally.y - target.y) < 0 then
            return true
        end
    end
    return false
end

local function coverAgainst(map, target, x, y)
    local cover = cell(map, target.x, target.y).cover or 0
    local dx, dy = x - target.x, y - target.y
    for _, offset in ipairs(directions) do
        if dx * offset[1] + dy * offset[2] > 0 then
            local between = cell(map, target.x + offset[1], target.y + offset[2])
            if between and between.blocked then cover = math.max(cover, between.cover or 0) end
        end
    end
    return cover
end

local function actionPreview(battle, attacker, ability, target, x, y, availableAp)
    if (attacker.cooldowns[ability.id] or 0) > 0 then return nil, "That ability is cooling down." end
    if availableAp < ability.cost then return nil, "You need more action points." end
    if ability.self then
        if target and target ~= attacker then return nil, "Brace protects the active cadet." end
        return {action = ability, attacker = attacker, target = attacker, status = ability.status}
    end
    if not target or target.hp <= 0 or not hostile(attacker, target) then return nil, "Choose a standing opponent." end
    local range = distance(x, y, target.x, target.y)
    if range == 0 or range > ability.range then return nil, "That opponent is out of range." end
    local sourceHeight = height(battle.map, x, y)
    local targetHeight = height(battle.map, target.x, target.y)
    if ability.range == 1 and math.abs(sourceHeight - targetHeight) > 1 then
        return nil, "That opponent is beyond melee reach."
    end
    if not visible(battle.map, x, y, target.x, target.y) then return nil, "Terrain blocks line of sight." end
    local elevation = sourceHeight > targetHeight and 2 or 0
    local flanked = isFlanked(battle, attacker, target, x, y)
    local cover = 0
    if ability.range > 1 then
        cover = coverAgainst(battle.map, target, x, y)
        if flanked or elevation > 0 then cover = math.max(0, cover - 1) end
    end
    local guard = target.status.Guarded and 2 or 0
    local exposed = target.status.Exposed and 1 or 0
    local damage = ability.power + attacker[ability.stat] + elevation + (flanked and 1 or 0) + exposed
        - cover - guard - target.armor
    return {action = ability, attacker = attacker, target = target, status = ability.status,
        damage = math.max(1, damage), elevation = elevation, cover = cover, flanked = flanked, guard = guard}
end

function Combat:preview(actionId, targetId)
    local attacker = self:active()
    if not attacker then return nil, "The bout has ended." end
    for _, id in ipairs(attacker.actionIds) do
        if id == actionId then
            return actionPreview(self, attacker, abilities[id], self.byId[targetId],
                attacker.x, attacker.y, attacker.ap)
        end
    end
    return nil, "The active cadet does not know that ability."
end

function Combat:act(actionId, targetId)
    local effect, reason = self:preview(actionId, targetId)
    if not effect then return false, reason end
    local attacker, target, action = effect.attacker, effect.target, effect.action
    attacker.ap = attacker.ap - action.cost
    if action.cooldown then attacker.cooldowns[action.id] = action.cooldown end
    if effect.damage then
        target.hp = math.max(0, target.hp - effect.damage)
        self:record(attacker.name .. " dealt " .. effect.damage .. " damage to " .. target.name .. ".")
        if target.hp == 0 then self:record(target.name .. " yielded.") end
    end
    if effect.status and target.hp > 0 then
        -- Guard ends when the caster next acts. Debuffs last through the target's next turn.
        target.status[effect.status] = effect.action.self and 1 or 2
        self:record(target.name .. " is " .. string.lower(effect.status) .. ".")
    end
    self.reachCache = nil
    self:resolveOutcome()
    return true, effect
end

local function bestAttack(battle, unit, x, y, ap)
    local best, bestScore
    for _, id in ipairs(unit.actionIds) do
        local ability = abilities[id]
        if not ability.self then
            for _, opponent in ipairs(battle.units) do
                local effect = actionPreview(battle, unit, ability, opponent, x, y, ap)
                if effect then
                    local score = math.min(effect.damage, opponent.hp) + (effect.status and 0.5 or 0)
                    if effect.damage >= opponent.hp then score = score + 8 end
                    if not bestScore or score > bestScore then best, bestScore = effect, score end
                end
            end
        end
    end
    return best, bestScore or 0
end

local function distanceToFront(battle, unit)
    local map = battle.map
    local queue, distances = {}, {}
    for _, opponent in ipairs(battle.units) do
        if opponent.hp > 0 and hostile(unit, opponent) then
            queue[#queue + 1] = {x = opponent.x, y = opponent.y, steps = 0}
            distances[opponent.y * map.width + opponent.x] = 0
        end
    end
    local index = 1
    while queue[index] do
        local from = queue[index]
        index = index + 1
        for _, offset in ipairs(directions) do
            local x, y = from.x + offset[1], from.y + offset[2]
            local tile, key = cell(map, x, y), y * map.width + x
            local occupant = battle:occupant(x, y)
            if tile and not tile.blocked and not distances[key] and (not occupant or occupant == unit)
                and math.abs((tile.z or 0) - height(map, from.x, from.y)) <= 1 then
                distances[key] = from.steps + 1
                queue[#queue + 1] = {x = x, y = y, steps = from.steps + 1}
            end
        end
    end
    return distances
end

function Combat:stepAI()
    local unit = self:active()
    if not unit or unit.team == "player" then return false, "The active turn is not controlled by AI." end
    if unit.ap == 0 then return self:endTurn() end
    local attack = bestAttack(self, unit, unit.x, unit.y, unit.ap)
    if attack then return self:act(attack.action.id, attack.target.id) end

    local hasPosition = bestAttack(self, unit, unit.x, unit.y, unit.maxAp)
    if hasPosition then
        if self:preview("brace", unit.id) then return self:act("brace", unit.id) end
        return self:endTurn()
    end

    local candidate, candidateScore
    local distances = distanceToFront(self, unit)
    local fromDistance = distances[unit.y * self.map.width + unit.x] or math.huge
    for _, point in ipairs(self:reachable()) do
        local potential, value = bestAttack(self, unit, point.x, point.y, unit.ap - point.cost)
        local steps = distances[point.y * self.map.width + point.x] or math.huge
        if potential or steps < fromDistance then
            local terrain = cell(self.map, point.x, point.y)
            local score = (potential and 1000 + value * 10 or 0) - math.min(steps, self.map.width * self.map.height)
                + (terrain.cover or 0) * 0.1 - point.cost * 0.01
            if not candidateScore or score > candidateScore then candidate, candidateScore = point, score end
        end
    end
    if candidate then return self:move(candidate.x, candidate.y) end

    if not unit.status.Guarded and self:preview("brace", unit.id) then return self:act("brace", unit.id) end
    return self:endTurn()
end

local melee = {"strike", "sunder", "brace"}
local ranged = {"shot", "pin", "brace"}
local mixed = {"strike", "shot", "pin", "brace"}
local sharpshooters = {seraphina = true, liora = true, mira = true}

function Combat.training(map, campaign)
    local spawns = assert(map.combatSpawns, "Training map has no combat spawns")
    local cadet = campaign.cadet
    local stats = campaign:combatBonuses()
    local start = assert(spawns.players[1], "Training map has no cadet spawn")
    local roster = {{id = "cadet", name = cadet.name, team = "player", x = start.x, y = start.y,
        maxHp = 24 + 2 * (cadet.level or 1), power = stats.power, agility = stats.agility,
        focus = stats.focus, armor = stats.armor, initiative = 4 + stats.agility,
        stride = stats.agility >= 3 and 3 or 2,
        actionIds = {"strike", "shot", "sunder", "pin", "brace"}, visual = "character.cadet",
        appearance = cadet}}
    for index, id in ipairs(campaign.squad) do
        local companion = EB.Campaign.companions[id]
        local point = assert(spawns.players[index + 1], "Training map is missing a companion spawn")
        local actions = sharpshooters[id] and ranged or melee
        roster[#roster + 1] = {id = id, name = companion.name, team = "ally", x = point.x, y = point.y,
            maxHp = 17, power = 2, agility = 3, focus = 2, initiative = 5, armor = 1,
            actionIds = actions, visual = "character." .. id}
    end
    local solo = #roster == 1
    local opponents = {
        {id = "ward", name = "Amber Guard", maxHp = solo and 9 or 13, power = solo and 1 or 2,
            actionIds = solo and {"strike", "brace"} or melee},
        {id = "bow", name = "Amber Archer", maxHp = solo and 8 or 11, focus = solo and 1 or 2,
            actionIds = solo and {"shot", "brace"} or ranged},
        {id = "flank", name = "Amber Scout", maxHp = 12, actionIds = mixed}
    }
    local opponentCount = #roster + 1
    for index, unit in ipairs(opponents) do
        if index > opponentCount then break end
        local point = assert(spawns.enemies[index], "Training map is missing an opponent spawn")
        unit.team, unit.x, unit.y = "enemy", point.x, point.y
        unit.initiative, unit.maxAp = 5 - index, 3
        unit.visual = "character.training_opponent"
        roster[#roster + 1] = unit
    end
    return Combat.new(map, roster)
end
