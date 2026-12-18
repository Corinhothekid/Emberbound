dofile("Emberbound.codea/Campaign.lua")
local Campaign = EB.Campaign
local profile = Campaign.defaultProfile()
profile.name = "  Éla  "
profile.body = "Male"
profile.skinTone = "Deep"
profile.hairstyle = "Braided"
profile.hairColor = "Copper"
profile.eyes = "Hazel"
profile.facialHair = "Stubble"
profile.clothing = "Field uniform"
profile.realm = "Thornwood"
profile.attributes.power = 3
profile.attributes.focus = 1

local campaign = assert(Campaign.new(profile))
assert(campaign.cadet.name == "Éla")
assert(campaign.academicYear == 1)
assert(campaign.cadet.attributes.power == 3)
assert(campaign.cadet.realm == "Thornwood")
assert(campaign.location.map == "academy" and campaign.location.x == 13)
profile.attributes.focus = 2
assert(not Campaign.new(profile))
profile.attributes.focus = 1
profile.name = "a\n\0"
assert(not Campaign.new(profile))
if utf8 then
    profile.name = string.char(255)
    assert(not Campaign.new(profile))
end

assert(not campaign:battleReady())
assert(not campaign:claimQuest())
assert(campaign:acceptQuest())
assert(not campaign:acceptQuest())
assert(campaign.squad[1] == "fynn")
assert(campaign:toggleCompanion("seraphina"))
assert(not campaign:toggleCompanion("kade"))
assert(campaign:toggleCompanion("seraphina"))
assert(campaign:toggleCompanion("kade"))
assert(campaign:bond("fynn", 1, "greeting.fynn"))
assert(not campaign:bond("fynn", 1, "greeting.fynn"))
assert(campaign.relationships.fynn == 1)
assert(not campaign:setLocation("..", 1, 4))
assert(not campaign:setLocation("arena", 0, 10))
assert(campaign:setLocation("arena", 7, 10))

assert(campaign:battleReady())
assert(campaign:recordBattle("defeat"))
assert(campaign:battleReady() and campaign.cadet.xp == 0)
assert(campaign:recordBattle("victory"))
assert(campaign.cadet.xp == 45)
assert(campaign.coins == 32)
assert(not campaign:recordBattle("victory"))
assert(campaign:claimQuest())
assert(not campaign:claimQuest())
assert(campaign.cadet.xp == 110 and campaign.cadet.level == 2)
local current, nextLevel = campaign:levelProgress()
assert(current == 10 and nextLevel == 200)
assert(campaign.reputation.Academy == 4 and campaign.reputation.Thornwood == 2)
assert(campaign:equip("formation_badge"))
assert(campaign:combatBonuses().focus == 2)
assert(campaign:craft("reinforced_guard"))
assert(not campaign:craft("reinforced_guard"))
assert(campaign.inventory.linen == nil and campaign.inventory.scrap_metal == nil)
assert(campaign:equip("reinforced_guard"))
assert(campaign:combatBonuses().armor == 2)
assert(campaign:buy("weighted_blade"))
assert(campaign:equip("weighted_blade"))
assert(campaign:combatBonuses().power == 4)
assert(campaign.coins == 24)
assert(not campaign:equip("linen"))

local memory = {}
local storage = {
    read=function(key) return memory[key] end,
    write=function(key, value) memory[key] = value end
}
assert(Campaign.load(storage) == nil)
assert(campaign:save(storage))
local restored = assert(Campaign.load(storage))
for _, option in ipairs(Campaign.options) do
    assert(restored.cadet[option.key] == campaign.cadet[option.key], option.key)
end
assert(restored.cadet.name == "Éla")
assert(restored.quest == "complete")
assert(not restored:claimQuest())
assert(restored.cadet.level == 2 and restored.equipment.armor == "reinforced_guard")
assert(restored.inventory.weighted_blade == 1 and restored.coins == 24)
assert(restored.squad[1] == "fynn" and restored.squad[2] == "kade")
assert(restored.relationships.fynn == 1)
assert(not restored:bond("fynn", 1, "greeting.fynn"))
assert(restored.location.map == "arena" and restored.location.y == 10)
assert(restored.reputation.Thornwood == 2)
assert(restored:setLocation("mess_hall", 2, 3))
assert(restored:save(storage))
assert(assert(Campaign.load(storage)).location.map == "mess_hall")
assert(not campaign:save(storage))
memory["emberbound.campaign.1"] = memory["emberbound.campaign.1"]:sub(1, -2)
local recovered, notice = Campaign.load(storage)
assert(recovered and notice and recovered.location.map == "arena")
assert(recovered:setLocation("academy", 13, 24))
assert(recovered:save(storage))
assert(assert(Campaign.load(storage)).location.map == "academy")

local before = memory["emberbound.campaign.1"]
local damagedWriter = {
    read=storage.read,
    write=function(key, value) memory[key] = value:sub(1,10) end
}
assert(not recovered:save(damagedWriter))
assert(memory["emberbound.campaign.1"] == before)
assert(assert(Campaign.load(storage)).location.map == "academy")
local readFailure = {
    read=function() error("unavailable") end,
    write=function() error("unexpected write") end
}
assert(not recovered:save(readFailure))
local unavailable, errorMessage = Campaign.load(readFailure)
assert(not unavailable and errorMessage)
local invalidSave = assert(Campaign.load(storage))
invalidSave.coins = -1
assert(not invalidSave:save(storage))
assert(assert(Campaign.load(storage)).coins == 24)

-- A new game can replace the current save while retaining the previous slot.
local newGame = assert(Campaign.new(Campaign.defaultProfile()))
assert(newGame:save(storage))
assert(assert(Campaign.load(storage)).quest == "offered")
assert(not recovered:save(storage))
print("Campaign tests passed")
