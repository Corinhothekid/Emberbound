dofile("Emberbound.codea/Assets.lua")

local manifest = {
    runtimeAssets = {
        {id = "meadow_v02", RelativePath = "Runtime/GroundTiles/Grass.png",
            TextureSize = {width = 512, height = 256}, worldSize = {512, 256},
            transitions = {stone_v02 = {east = "grass_to_stone"}}},
        {id = "stone_v02", file = "Runtime/GroundTiles/StonePath.png", width = 512, height = 256},
        {id = "grass_to_stone", path = "Runtime/Transitions/GrassToStone.png", size = {512, 256}},
        {id = "grand_hall_v02", path = "Runtime/Buildings/GrandHall.png",
            dimensions_px = {1536, 2048}, renderSize = "384x512",
            anchor = {x = 768, y = 1936, units = "pixel", origin = "top-left"},
            suggestedCollisionFootprint = {width = 3, height = 2, offset = {-1, -1},
                cells = {{x = 0, y = -1}, {1, 0}}, blocks = true, cover = "full"}},
        {id = "shop", name = "Merchant", path = "Runtime/Buildings/Merchant.png", width = 1024, height = 1024},
        {id = "late_width", path = "Runtime/Props/Lantern.png", anchorPx = {30, 90}},
        {id = "crate", path = "Runtime/Props/Crate.png", collisionFootprint = "2 × 3 tiles"},
        {id = "character.fynn", role = "character.fynn", path = "Runtime/Characters/Fynn.png",
            anchor = {0.4, 0.1}, width = 256, height = 384},
        {id = "character.cadet_female.layer.eyes.blue", path = "Runtime/Cadets/BlueEyes.png"},
        {id = "character.cadet_male", path = "Runtime/Cadets/OfficialMale.png", size = {384, 384}},
        {id = "escape", path = "Runtime/../unsafe.png"},
        {id = "bench1", path = "Runtime/Props/Bench1.png"},
        {id = "bench2", path = "Runtime/Props/Bench2.png"},
    },
    materials = {
        {id = "mortar", path = "Materials/Surface/Mortar.png", resolution = "1024x1024"},
    },
}

local reads, checks, projectReads = 0, 0, 0
local loads = {}
local assets = EB.Assets.new({
    root = "World", projectRoot = "Project",
    readManifest = function(root)
        assert(root == "World")
        return "manifest fixture"
    end,
    decode = function(raw)
        assert(raw == "manifest fixture")
        return manifest
    end,
    readTexture = function(root, path)
        assert(root == "World")
        reads = reads + 1
        loads[path] = (loads[path] or 0) + 1
        if path:find("StonePath", 1, true) then return nil end
        if path:find("Lantern", 1, true) then return {width = 100, height = 100} end
        if path:find("Fynn", 1, true) then return {width = 255, height = 384} end
        return {width = 512, height = 256}
    end,
    readProjectTexture = function(root, path)
        assert(root == "Project" and path == "OfficialCadets/CadetFemale.png")
        projectReads = projectReads + 1
        return {width = 384, height = 384}
    end,
    fileExists = function(root, path)
        checks = checks + 1
        assert(root == "World")
        return path ~= "Runtime/GroundTiles/StonePath.png"
    end,
    budget = 1024 * 1024,
    maxTextures = 1,
})

assert(assets:load())
assert(#assets.records == 12 and #assets.materials == 1)
assert(not assets:resolve("escape", true))
assert(not assets:resolve("mortar", true))
assert(not assets:resolve("character.merchant"))
assert(reads == 0 and checks == 0)

local grass = assert(assets:resolve("terrain.grass"))
assert(grass.width == 512 and grass.height == 256)
assert(grass.worldWidth == 128 and grass.worldHeight == 64)
assert(grass.anchorX == 0.5 and grass.anchorY == 0.5)
local transition = assert(assets:transition("terrain.grass", "terrain.stone_path", "e"))
assert(transition.id == "grass_to_stone" and transition.worldWidth == 128)
assert(assets:transition("terrain.grass", "terrain.stone_path", "east") == transition)
assert(not assets:transition("terrain.grass", "terrain.stone_path", "west"))

local hall = assert(assets:resolve("building.grand_hall"))
assert(hall.path == "Runtime/Buildings/GrandHall.png")
assert(hall.worldWidth == 384 and hall.worldHeight == 512)
assert(hall.anchorX == 0.5 and math.abs(hall.anchorY - 112 / 2048) < 1e-8)
assert(hall.footprint.width == 3 and hall.footprint.height == 2)
assert(hall.footprint.offsetX == -1 and hall.footprint.offsetY == -1)
assert(hall.footprint.cells[2].x == 1 and hall.footprint.cover == 2 and hall.footprint.blocks)
assert(assets:resolve("Buildings/GrandHall.png") == hall)
assert(assets:resolve("prop.crate").footprint.width == 2)
assert(not assets:resolve("prop.bench", true))
assert(not assets:resolve("prop.bench"))
assert(table.concat(assets:report(), " "):find("Multiple Runtime assets match prop.bench", 1, true))
assets:bind("prop.bench", "bench2")
assert(assets:resolve("prop.bench").id == "bench2")
assets:bind("prop.renamed", "does_not_exist")
assert(not assets:resolve("prop.renamed"))
assert(table.concat(assets:report(), " "):find("Binding for prop.renamed", 1, true))

local fynn = assert(assets:resolve("character.fynn"))
assert(fynn.anchorY == 0.1 and fynn.worldHeight == 96)
assert(assets:resolve("character.cadet_female.layer.eyes.blue").path == "Runtime/Cadets/BlueEyes.png")
assert(not assets:resolve("character.cadet_male").project)
local cadet = assert(assets:resolve("character.cadet_female"))
assert(cadet.project and cadet.anchorY == 0.13 and cadet.worldWidth == 112)
assert(projectReads == 0)

local audit = assets:audit({"terrain.grass", "character.merchant"})
assert(audit.runtime == 12 and audit.materials == 1 and audit.present == 12 and checks == 13 and reads == 0)
assert(audit.missing[1] == "Runtime/GroundTiles/StonePath.png" and audit.missingRoles[1] == "character.merchant")
assert(table.concat(assets:report(), " "):find("Missing file Runtime/GroundTiles/StonePath.png", 1, true))

assert(assets:texture("terrain.grass"))
assert(assets:texture(grass))
assert(reads == 1 and assets:cacheStats().bytes == 512 * 256 * 4)
assert(assets:texture("character.fynn"))
assert(assets:cacheStats().count == 1 and reads == 2)
assert(assets:texture("terrain.grass"))
assert(reads == 3 and loads["Runtime/GroundTiles/Grass.png"] == 2)
assert(not assets:texture("terrain.stone_path", true))
assert(not assets:texture("terrain.stone_path"))
assert(reads == 4)
assert(assets:texture("character.cadet_female"))
assert(projectReads == 1 and assets:cacheStats().bytes == 384 * 384 * 4)
local _, lantern = assets:texture("late_width")
assert(lantern.worldWidth == 25 and lantern.worldHeight == 25)
assert(lantern.anchorX == 0.3 and math.abs(lantern.anchorY - 0.1) < 1e-8)
local report = table.concat(assets:report(), " ")
assert(report:find("Cannot load Runtime/GroundTiles/StonePath.png", 1, true))
assert(report:find("Image dimensions for Runtime/Characters/Fynn.png", 1, true))
assert(assets:load() and assets:cacheStats().count == 0)

local unavailable = EB.Assets.new({readManifest = function() return nil end})
assert(not unavailable:load())
assert(table.concat(unavailable:report(), " "):find("Cannot read", 1, true))
local invalid = EB.Assets.new({readManifest = function() return "{}" end, decode = function() return {} end})
assert(not invalid:load())
assert(table.concat(invalid:report(), " "):find("no recognized Runtime image paths", 1, true))
print("assets tests passed")
