local path = "codea-world/AvarenneWorld.codea/Assets.lua"
local file = io.open(path, "rb")
if file then file:close() else path = "AvarenneWorld.codea/Assets.lua" end
dofile(path)

local manifest = {
    runtimeAssets = {
        {id = "meadow", path = "Runtime/Terrain/Grass.png", width = 512, height = 256,
            worldSize = {512, 256}, transitions = {river = {east = "river_edge"}}},
        {id = "river", path = "Runtime/Terrain/RiverWater.png", width = 512, height = 256},
        {id = "river_edge", path = "Runtime/Transitions/GrassToRiver.png", width = 512, height = 256,
            transitionMode = "overlay"},
        {id = "princes_gate", folder = "Runtime/Buildings", file = "CastleGate.png", dimensions = {1536, 1024},
            worldSize = {384, 256}, anchor = {x = 768, y = 960, units = "pixel", origin = "top-left"},
            placement = {offset = {x = 8, y = 4, units = "pixel", origin = "top-left"}, gridElevation = 2},
            suggestedCollisionFootprint = {width = 3, height = 2, offset = {-1, -2}, cover = "full"}},
        {id = "mountain_face", category = "CliffFace", path = "Runtime/Terrain/CliffFace.png",
            worldSize = {128, 98}, width = 512, height = 392, anchor = "bottom-center"},
        {id = "escape", folder = "Runtime/../Images", file = "Other.png"},
    },
    materials = {{id = "soft_snow", path = "Materials/Snow.png", width = 1024, height = 1024}},
}

local images, fileChecks = 0, 0
local project = {
    EmberboundWorldAssets = {
        ["AssetManifest"] = { raw = "manifest" },
        Runtime = { Terrain = { RiverWater = { width = 512, height = 256 } } }
    },
    AvarenneGeography = { raw = "geography" },
}
local documents = {
    ["AssetManifest.json"] = { raw = "\239\187\191manifest" },
    Runtime = { Terrain = { Grass = { width = 512, height = 256 } } }
}
asset = project
asset.documents = { EmberboundWorldAssets = documents }
readText = function(key) return key.raw end
readImage = function(key)
    assert(type(key) == "table", "expected an asset key for a nested Runtime file")
    images = images + 1
    return key
end
json = { decode = function(raw)
    if raw == "manifest" then return manifest end
    if raw == "geography" then return {regions = {}} end
    error("invalid JSON")
end }

local assets = AW.Assets.new({
    fileExists = function(root, filePath)
        assert(root == documents)
        fileChecks = fileChecks + 1
        return filePath ~= "Runtime/Terrain/RiverWater.png"
    end,
    maxTextures = 1,
})

assert(assets:load() and assets.root == documents)
assert(#assets.records == 5 and #assets.materials == 1 and images == 0)
assert(assets:readGeography().regions)
assert(assets:resolve("terrain.snow") == nil)
assert(assets:resolve("character.cadet") == nil)
assert(assets:resolve("soft_snow") == nil)
assert(assets:resolve("escape") == nil)
assert(assets:resolve({path = "Runtime/../some_other_file.png"}) == nil)

local gate = assert(assets:resolve("building.castle_gate"))
assert(gate.path == "Runtime/Buildings/CastleGate.png")
assert(gate.worldWidth == 384 and gate.worldHeight == 256)
assert(gate.anchorX == 0.5 and gate.anchorY == 0.0625)
assert(gate.offsetX == 2 and gate.offsetY == -1 and gate.elevation == 2)
assert(gate.footprint.width == 3 and gate.footprint.offsetY == -2 and gate.footprint.cover == 2)
local cliff = assert(assets:resolve("landscape.cliff"))
assert(cliff.worldHeight == 98 and cliff.face and not cliff.ground)
local grass = assert(assets:resolve("terrain.grass"))
assert(grass.width == 512 and grass.height == 256)
assert(grass.worldWidth == 128 and grass.worldHeight == 64)
local transition = assert(assets:transition("terrain.grass", "terrain.river_water", "e"))
assert(transition.id == "river_edge" and transition.overlay and transition.worldWidth == 128)
assert(assets:transition("terrain.grass", "terrain.river_water", "east") == transition)
assert(assets:transition("terrain.grass", "terrain.river_water", "west") == nil)

local audit = assets:audit({"terrain.grass", "terrain.snow"})
assert(audit.present == 5 and fileChecks == 6 and images == 0)
assert(audit.missing[1] == "Runtime/Terrain/RiverWater.png" and audit.missingRoles[1] == "terrain.snow")
assert(assets:texture("terrain.grass"))
assert(assets:texture(grass))
assert(assets:cacheStats().bytes == 512 * 256 * 4 and images == 1)
assert(not assets:texture("terrain.river_water"))
assert(images == 1, "a missing Documents image must not read from the project pack")
assert(table.concat(assets:report(), " "):find("Cannot load Runtime/Terrain/RiverWater.png", 1, true))
assets:bind("terrain.test", "Terrain/RiverWater.png")
assert(assets:resolve("terrain.test").id == "river")

project.AvarenneGeography.raw = "invalid geography"
local geography, problem = assets:readGeography()
assert(geography == nil and problem:find("could not be decoded", 1, true))
project.AvarenneGeography = nil
assert(assets:readGeography() == nil)
asset.documents = {}
assert(assets:load() and assets.root == project.EmberboundWorldAssets)
assert(assets:texture("terrain.river_water"))

asset.EmberboundWorldAssets = nil
assert(not assets:load())
assert(assets:texture("terrain.grass") == nil)
assert(table.concat(assets:report(), " "):find("Cannot read AssetManifest.json", 1, true))

local reference = {
    groundTiles = {
        {id = "meadow_grass", path = "Runtime/Ground/meadow_grass.png", canvas = {512, 256},
            worldSize = {128, 64}, anchorNormalized = {0.5, 0.5}, walkableDefault = true},
        {id = "compact_dirt", path = "Runtime/Ground/compact_dirt.png", canvas = {512, 256}, walkableDefault = true},
    },
    transitionMasks = {{bits = 3, path = "Masks/Corner_03.png", canvas = {512, 512}}},
    transitionFamilies = {{base = "meadow_grass", overlay = "compact_dirt", tiles = {
        {bits = 0, path = "Runtime/Ground/meadow_grass.png", texturePixels = {512, 256}},
        {bits = 3, path = "Runtime/Transitions/meadow_grass__compact_dirt/03.png", texturePixels = {512, 256}},
    }}},
    elevationTiles = {{id = "meadow_grass_h16", path = "Runtime/Elevation/meadow_grass_h16.png", topMaterial = "meadow_grass",
        sideMaterial = "earth_bank", worldSize = {128, 80}, worldHeight = 16, canvas = {512, 320},
        surfaceCenterTopLeft = {256, 128}}},
    wallFaces = {{id = "earth_bank_ne_sw_h32", path = "Runtime/WallFaces/earth_bank_ne_sw_h32.png",
        material = "earth_bank", axis = "NE_SW", canvas = {256, 256}, worldSize = {64, 64}, worldHeight = 32,
        topLeftEdgePixel = {0, 128}, topLeftEdgeWorld = {0, 32}, bottomEdgeOffsetWorld = 32}},
    objects = {
        {id = "market_stall", path = "Runtime/Props/market_stall.png", kind = "prop", canvas = {804, 620},
            renderWorldSize = {80.4, 62}, anchorNormalizedBottomLeft = {0.5, 0.0625}, footprintCells = {2, 3},
            anchorMeaning = "approximate bottom-center ground contact; building front corner estimate",
            walkableDefault = false, collision = {blocksLineOfSight = false}},
        {id = "wooden_bridge", path = "Runtime/Props/wooden_bridge.png", kind = "prop", footprintCells = {2, 2},
            anchorMeaning = "approximate front corner estimate", footprintOffset = {0, 1},
            collision = "traversal object: map-specific connector & collision"},
    },
}
project.OfficialData = {AssetManifest = {raw = "reference"}, Realm_Asset_Palettes = {raw = "bundled palette"},
    world_map = {raw = "bundled geography"}}
asset.documents = {EmberboundWorldAssets = {Runtime = {Ground = {}}}}
json.decode = function(raw)
    if raw == "reference" then return reference end
    if raw == "invalid palette" then error("invalid JSON") end
    return {raw = raw}
end
assert(assets:load() and assets.manifestSource == "OfficialData/AssetManifest.json")
assert(#assets.records == 7 and not assets:resolve("Masks/Corner_03.png", true))
assert(assets:readGeography().raw == "bundled geography" and assets:readPalettes().raw == "bundled palette")
asset.documents.EmberboundWorldAssets.Realm_Asset_Palettes = {raw = "installed palette"}
assert(assets:readPalettes().raw == "installed palette")
asset.documents.EmberboundWorldAssets.Realm_Asset_Palettes.raw = "invalid palette"
local palettes, issue = assets:readPalettes()
assert(not palettes and issue:find("Realm_Asset_Palettes.json", 1, true))

local composite = assert(assets:cornerTransition("meadow_grass", "compact_dirt", 3))
assert(composite.worldHeight == 64 and assets:cornerTransition("compact_dirt", "meadow_grass", 12) == composite)
local raised = assert(assets:elevated("meadow_grass", 16.0))
assert(raised.worldHeight == 80 and raised.anchorY == 0.6 and assets:sideMaterial("meadow_grass") == "earth_bank")
local face = assert(assets:wallFace("earth_bank", "NE_SW", 32))
assert(face.worldHeight == 64 and face.anchorY == 0.5 and face.bottomEdgeOffset == 32)
local stall = assert(assets:resolve("market_stall"))
assert(stall.worldWidth == 80.4 and stall.footprint.blocks and stall.footprint.sight == false)
assert(stall.anchorY == 0.0625 and stall.footprint.offsetX == -1 and stall.footprint.offsetY == -2)
local bridge = assert(assets:resolve("wooden_bridge"))
assert(bridge.footprint.blocks == false and bridge.footprint.offsetX == 0 and bridge.footprint.offsetY == 1)
print("world asset loader passed")
