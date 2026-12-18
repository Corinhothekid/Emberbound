EB = EB or {}
local Campaign = {}
Campaign.__index = Campaign
EB.Campaign = Campaign

Campaign.realms = {
    "Crownreach", "Caldrath Peaks", "Frostveil", "Thornwood",
    "Stormreach Coast", "Sunfields", "Ashen Marches"
}
Campaign.options = {
    {key="body", label="Body", values={"Female", "Male"}},
    {key="skinTone", label="Skin tone", values={"Fair", "Light", "Olive", "Tan", "Brown", "Deep"}},
    {key="hairstyle", label="Hairstyle", values={"Short", "Tied", "Braided", "Long", "Shaved"}},
    {key="hairColor", label="Hair color", values={"Black", "Brown", "Blond", "Copper", "Silver"}},
    {key="eyes", label="Eyes", values={"Brown", "Hazel", "Green", "Grey", "Blue"}},
    {key="facialHair", label="Facial hair", values={"None", "Stubble", "Beard", "Moustache"}},
    {key="clothing", label="Clothing", values={"Academy uniform", "Field uniform", "Travel clothes"}},
    {key="realm", label="Home realm", values=Campaign.realms}
}
Campaign.attributes = {
    {key="power", label="Power"}, {key="agility", label="Agility"}, {key="focus", label="Focus"}
}
Campaign.attributeMin = 1
Campaign.attributeMax = 4
Campaign.attributePoints = 6
Campaign.squadLimit = 2
Campaign.questName = "First Formation"
Campaign.questObjective = {
    offered="Speak with General Valestryn to begin your arena assessment.",
    accepted="Report to the Arena Marshal and win your squad assessment.",
    victorious="Return to General Valestryn for your assessment report.",
    complete="The academy has recorded your first assessment."
}
Campaign.companionOrder = {"fynn", "seraphina", "rowan", "kade", "liora", "mira", "tamsin"}
Campaign.companions = {
    fynn={id="fynn", name="Fynn Atlas", role="vanguard"},
    seraphina={id="seraphina", name="Seraphina Vale", role="marksman"},
    rowan={id="rowan", name="Rowan Blackwell", role="vanguard"},
    kade={id="kade", name="Kade Mercer", role="skirmisher"},
    liora={id="liora", name="Liora Ashwin", role="marksman"},
    mira={id="mira", name="Mira Calder", role="support"},
    tamsin={id="tamsin", name="Tamsin Hale", role="support"}
}
Campaign.itemOrder = {
    "training_blade", "academy_jacket", "weighted_blade", "padded_coat",
    "reinforced_guard", "formation_badge", "linen", "scrap_metal"
}
Campaign.items = {
    training_blade={id="training_blade", name="Training Blade", description="Standard practice steel.", slot="weapon"},
    academy_jacket={id="academy_jacket", name="Academy Jacket", description="Standard cadet armor.", slot="armor"},
    weighted_blade={id="weighted_blade", name="Weighted Blade", description="+1 power.", slot="weapon", price=18, power=1},
    padded_coat={id="padded_coat", name="Padded Coat", description="+1 armor.", slot="armor", price=16, armor=1},
    reinforced_guard={id="reinforced_guard", name="Reinforced Guard", description="+2 armor.", slot="armor", armor=2},
    formation_badge={id="formation_badge", name="Formation Badge", description="+1 focus.", slot="accessory", focus=1},
    linen={id="linen", name="Linen", description="Material for the Reinforced Guard.", price=3},
    scrap_metal={id="scrap_metal", name="Scrap Metal", description="Material for the Reinforced Guard.", price=5}
}
Campaign.merchant = {"weighted_blade", "padded_coat", "linen", "scrap_metal"}
Campaign.recipes = {"reinforced_guard"}
Campaign.recipeMaterials = {reinforced_guard={linen=1, scrap_metal=2}}
Campaign.slots = {"weapon", "armor", "accessory"}
Campaign.battleRewards = {xp=45, coins=12}
Campaign.questRewards = {xp=65, coins=10}

local MAX_COUNT = 99
local MAX_COINS = 99999
local MAX_XP = 1000000
local MAX_EVENTS = 128
local MAX_DOCUMENT = 65536
local REPUTATIONS = {"Academy", table.unpack(Campaign.realms)}
local SAVE_KEYS = {"emberbound.campaign.0", "emberbound.campaign.1"}
local SAVE_VERSION = "EB1"

local function integer(value, minimum, maximum)
    return type(value) == "number" and value == math.floor(value)
        and value >= minimum and value <= maximum
end

local function levelAt(xp)
    local level, spent = 1, 0
    while xp >= spent + level * 100 do
        spent = spent + level * 100
        level = level + 1
    end
    return level, spent
end

function Campaign.defaultProfile()
    local result = {name="Cadet", attributes={power=2, agility=2, focus=2}}
    for _, option in ipairs(Campaign.options) do
        result[option.key] = option.values[1]
    end
    return result
end

local function validChoice(values, value)
    for _, candidate in ipairs(values) do
        if candidate == value then return true end
    end
    return false
end

local function validateProfile(profile)
    if type(profile) ~= "table" or type(profile.name) ~= "string" then
        return nil, "Enter a cadet name."
    end
    local name = profile.name:match("^%s*(.-)%s*$")
    local characters = #name
    if utf8 then characters = utf8.len(name) end
    if name == "" or #name > 96 or not characters or characters > 24 or name:find("[%c]") then
        return nil, "Use a cadet name between 1 and 24 characters."
    end
    local result = {name=name, attributes={}}
    for _, option in ipairs(Campaign.options) do
        local value = profile[option.key]
        if not validChoice(option.values, value) then return nil, "Choose " .. option.label:lower() .. "." end
        result[option.key] = value
    end
    local total = 0
    for _, attribute in ipairs(Campaign.attributes) do
        local value = type(profile.attributes) == "table" and profile.attributes[attribute.key]
        if not integer(value, Campaign.attributeMin, Campaign.attributeMax) then
            return nil, "Set each attribute between 1 and 4."
        end
        result.attributes[attribute.key] = value
        total = total + value
    end
    if total ~= Campaign.attributePoints then return nil, "Allocate all six attribute points." end
    return result
end

function Campaign.new(profile)
    local cadet, problem = validateProfile(profile)
    if not cadet then return nil, problem end
    cadet.level, cadet.xp = 1, 0
    local reputation, relationships = {}, {}
    for _, key in ipairs(REPUTATIONS) do reputation[key] = 0 end
    for _, id in ipairs(Campaign.companionOrder) do relationships[id] = 0 end
    return setmetatable({
        cadet=cadet,
        academicYear=1,
        location={map="academy", x=13, y=24},
        quest="offered",
        coins=20,
        inventory={training_blade=1, academy_jacket=1},
        equipment={weapon="training_blade", armor="academy_jacket"},
        squad={},
        reputation=reputation,
        relationships=relationships,
        events={}
    }, Campaign)
end

local function validMap(map)
    return type(map) == "string" and #map <= 40 and map:match("^[a-z][a-z0-9_]*$")
end

function Campaign:setLocation(map, x, y)
    if not validMap(map) or not integer(x, 1, 1024) or not integer(y, 1, 1024) then
        return false, "Invalid map location."
    end
    self.location = {map=map, x=x, y=y}
    return true
end

function Campaign:acceptQuest()
    if self.quest ~= "offered" then return false, "Your assessment is already in the journal." end
    self.quest = "accepted"
    if #self.squad == 0 then self.squad[1] = "fynn" end
    return true, "First Formation added to your journal."
end

function Campaign:battleReady()
    return self.quest == "accepted"
end

function Campaign:addExperience(amount)
    if not integer(amount, 0, MAX_XP) then return false, "Invalid experience award." end
    self.cadet.xp = math.min(MAX_XP, self.cadet.xp + amount)
    self.cadet.level = levelAt(self.cadet.xp)
    return true
end

function Campaign:levelProgress()
    local level, spent = levelAt(self.cadet.xp)
    return self.cadet.xp - spent, level * 100
end

local function addReward(self, reward)
    self:addExperience(reward.xp)
    self.coins = math.min(MAX_COINS, self.coins + reward.coins)
end

function Campaign:recordBattle(outcome)
    if not self:battleReady() then return false, "This assessment is already recorded or has yet to begin." end
    if outcome == "defeat" then return true, "Your squad can retry the assessment." end
    if outcome ~= "victory" then return false, "Invalid assessment result." end
    self.quest = "victorious"
    addReward(self, Campaign.battleRewards)
    return true, "Assessment won. Gained 45 XP and 12 marks."
end

function Campaign:claimQuest()
    if self.quest ~= "victorious" then return false, "Complete your arena assessment before reporting." end
    self.quest = "complete"
    addReward(self, Campaign.questRewards)
    self.inventory.formation_badge = 1
    self.inventory.linen = math.min(MAX_COUNT, (self.inventory.linen or 0) + 1)
    self.inventory.scrap_metal = math.min(MAX_COUNT, (self.inventory.scrap_metal or 0) + 2)
    self.reputation.Academy = math.min(100, self.reputation.Academy + 4)
    self.reputation[self.cadet.realm] = math.min(100, self.reputation[self.cadet.realm] + 2)
    return true, "Assessment recorded. Gained 65 XP, 10 marks, a Formation Badge, and crafting materials."
end

function Campaign:equip(id)
    local item = Campaign.items[id]
    if not item or not item.slot or not self.inventory[id] then
        return false, "Choose a piece of equipment you own."
    end
    self.equipment[item.slot] = id
    return true, item.name .. " equipped."
end

function Campaign:combatBonuses()
    local attributes = self.cadet.attributes
    local result = {power=attributes.power, agility=attributes.agility, focus=attributes.focus, armor=0}
    for _, id in pairs(self.equipment) do
        local item = Campaign.items[id]
        for key, value in pairs(result) do
            result[key] = value + (item[key] or 0)
        end
    end
    return result
end

function Campaign:buy(id)
    local item = Campaign.items[id]
    if not item or not item.price then return false, "The quartermaster does not stock that item." end
    if self.coins < item.price then return false, "You need more marks." end
    if (self.inventory[id] or 0) >= MAX_COUNT then return false, "Your stack is full." end
    self.coins = self.coins - item.price
    self.inventory[id] = (self.inventory[id] or 0) + 1
    return true, item.name .. " purchased."
end

function Campaign:craft(id)
    local materials = Campaign.recipeMaterials[id]
    if not materials then return false, "Choose a known recipe." end
    if (self.inventory[id] or 0) >= MAX_COUNT then return false, "Your stack is full." end
    for reagent, cost in pairs(materials) do
        if (self.inventory[reagent] or 0) < cost then return false, "You need more crafting materials." end
    end
    for reagent, cost in pairs(materials) do
        local remaining = self.inventory[reagent] - cost
        self.inventory[reagent] = remaining > 0 and remaining or nil
    end
    self.inventory[id] = (self.inventory[id] or 0) + 1
    return true, Campaign.items[id].name .. " crafted."
end

function Campaign:toggleCompanion(id)
    local companion = Campaign.companions[id]
    if not companion then return false, "Choose a cadet from the roster." end
    for index, current in ipairs(self.squad) do
        if id == current then
            table.remove(self.squad, index)
            return true, companion.name .. " left your squad."
        end
    end
    if #self.squad >= Campaign.squadLimit then return false, "Your squad already has two companions." end
    self.squad[#self.squad + 1] = id
    return true, companion.name .. " joined your squad."
end

local function validEvent(id)
    return type(id) == "string" and #id <= 64 and id:match("^[a-z][a-z0-9_.%-]*$")
end

function Campaign:bond(id, delta, eventId)
    if not Campaign.companions[id] or not integer(delta, -100, 100) or not validEvent(eventId) then
        return false, "Invalid relationship event."
    end
    if self.events[eventId] then return false, "This conversation is already recorded." end
    local count = 0
    for _ in pairs(self.events) do count = count + 1 end
    if count >= MAX_EVENTS then return false, "Your relationship journal is full." end
    self.events[eventId] = true
    self.relationships[id] = math.max(-100, math.min(100, self.relationships[id] + delta))
    return true
end

-- Length-prefixed UTF-8 strings and decimal scalars provide a deterministic save
-- without executing data or depending on an optional Codea serializer.
local function checksum(data)
    local hash = 17
    for i=1,#data do hash = (hash * 131 + data:byte(i)) % 2147483647 end
    return string.format("%08x", hash)
end

local function encode(campaign, revision)
    local cells = {}
    local function put(...)
        for i=1,select("#", ...) do
            local value = tostring(select(i, ...))
            cells[#cells + 1] = #value .. ":" .. value
        end
    end
    local cadet, location = campaign.cadet, campaign.location
    put(SAVE_VERSION, revision, cadet.name)
    for _, option in ipairs(Campaign.options) do put(cadet[option.key]) end
    for _, attribute in ipairs(Campaign.attributes) do put(cadet.attributes[attribute.key]) end
    put(cadet.xp, campaign.quest, campaign.coins, location.map, location.x, location.y)
    for _, id in ipairs(Campaign.itemOrder) do put(campaign.inventory[id] or 0) end
    for _, slot in ipairs(Campaign.slots) do put(campaign.equipment[slot] or "") end
    put(#campaign.squad)
    for _, id in ipairs(campaign.squad) do put(id) end
    for _, key in ipairs(REPUTATIONS) do put(campaign.reputation[key]) end
    for _, id in ipairs(Campaign.companionOrder) do put(campaign.relationships[id]) end
    local events = {}
    for id in pairs(campaign.events) do events[#events + 1] = id end
    table.sort(events)
    put(#events)
    for _, id in ipairs(events) do put(id) end
    local payload = table.concat(cells)
    return checksum(payload) .. payload
end

local function decode(document)
    if type(document) ~= "string" or #document < 9 or #document > MAX_DOCUMENT then return nil end
    local payload = document:sub(9)
    if document:sub(1, 8) ~= checksum(payload) then return nil end
    local cursor = 1
    local function take()
        local first, last, length = payload:find("^(%d+):", cursor)
        length = tonumber(length)
        if first ~= cursor or not integer(length, 0, MAX_DOCUMENT) or last + length > #payload then
            error("Invalid save record")
        end
        cursor = last + length + 1
        return payload:sub(last + 1, cursor - 1)
    end
    local function number(minimum, maximum)
        local raw = take()
        local value = raw:match("^-?%d+$") and tonumber(raw)
        if not integer(value, minimum, maximum) then error("Invalid save number") end
        return value
    end

    if take() ~= SAVE_VERSION then return nil end
    local revision, profile = number(1, 2147483647), {name=take(), attributes={}}
    for _, option in ipairs(Campaign.options) do profile[option.key] = take() end
    for _, attribute in ipairs(Campaign.attributes) do
        profile.attributes[attribute.key] = number(Campaign.attributeMin, Campaign.attributeMax)
    end
    local campaign = Campaign.new(profile)
    if not campaign then return nil end
    campaign:addExperience(number(0, MAX_XP))
    campaign.quest, campaign.coins = take(), number(0, MAX_COINS)
    if not Campaign.questObjective[campaign.quest] then return nil end
    if not campaign:setLocation(take(), number(1, 1024), number(1, 1024)) then return nil end
    for _, id in ipairs(Campaign.itemOrder) do
        local quantity = number(0, MAX_COUNT)
        campaign.inventory[id] = quantity > 0 and quantity or nil
    end
    for _, slot in ipairs(Campaign.slots) do
        local id = take()
        if id ~= "" and (not campaign.inventory[id] or Campaign.items[id].slot ~= slot) then return nil end
        campaign.equipment[slot] = id ~= "" and id or nil
    end
    local joined = {}
    for i=1,number(0, Campaign.squadLimit) do
        local id = take()
        if not Campaign.companions[id] or joined[id] then return nil end
        joined[id] = true
        campaign.squad[i] = id
    end
    for _, key in ipairs(REPUTATIONS) do campaign.reputation[key] = number(-100, 100) end
    for _, id in ipairs(Campaign.companionOrder) do campaign.relationships[id] = number(-100, 100) end
    for _=1,number(0, MAX_EVENTS) do
        local id = take()
        if not validEvent(id) or campaign.events[id] then return nil end
        campaign.events[id] = true
    end
    if cursor ~= #payload + 1 then return nil end
    campaign.revision = revision
    return campaign
end

local function newest(storage)
    local latest, hasData, failed, invalid
    for slot, key in ipairs(SAVE_KEYS) do
        local read, raw = pcall(storage.read, key)
        if not read then
            failed = true
        elseif raw ~= nil then
            hasData = true
            local valid, candidate = pcall(decode, raw)
            if valid and candidate and (not latest or candidate.revision > latest.revision) then
                latest = candidate
                latest.saveSlot = slot
            elseif not valid or not candidate then
                invalid = true
            end
        end
    end
    return latest, hasData, failed, invalid
end

local function codeaStorage()
    return {
        read=function(key) return readLocalData(key) end,
        write=function(key, value) return saveLocalData(key, value) end
    }
end

function Campaign.load(storage)
    local campaign, hasData, failed, invalid = newest(storage or codeaStorage())
    if campaign then
        if failed or invalid then return campaign, "Recovered progress from a valid campaign snapshot." end
        return campaign
    end
    if failed then return nil, "Campaign storage could not be read." end
    if hasData then return nil, "No valid campaign snapshot was found." end
    return nil
end

function Campaign:save(storage)
    storage = storage or codeaStorage()
    local latest, _, failed = newest(storage)
    if failed then return false, "Campaign storage could not be read." end
    if self.revision and latest and latest.revision > self.revision then
        return false, "A newer campaign is already saved."
    end
    local revision = (latest and latest.revision or 0) + 1
    local slot = latest and (3 - latest.saveSlot) or 1
    local encoded, document = pcall(encode, self, revision)
    if not encoded then return false, "Invalid campaign state. The previous save is available." end
    local valid, snapshot = pcall(decode, document)
    if not valid or not snapshot then return false, "Invalid campaign state. The previous save is available." end
    local written, outcome = pcall(storage.write, SAVE_KEYS[slot], document)
    if not written or outcome == false then return false, "Campaign progress could not be written." end
    local verified, raw = pcall(storage.read, SAVE_KEYS[slot])
    if not verified or raw ~= document then return false, "Campaign save could not be verified." end
    self.revision = revision
    return true, "Progress saved."
end
