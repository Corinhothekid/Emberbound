AW = AW or {}
AW.Assets = {}
local Assets = AW.Assets
Assets.__index = Assets

local TILE_WIDTH, TILE_HEIGHT = 128, 64
local PIXELS_PER_UNIT = 4
local MANIFEST = "AssetManifest.json"
local REFERENCE_MANIFEST = "OfficialData/AssetManifest.json"
local GEOGRAPHY_FILES = {"world_map.json", "OfficialData/world_map.json", "AvarenneGeography.json"}
local PALETTE_FILES = {"Realm_Asset_Palettes.json", "OfficialData/Realm_Asset_Palettes.json",
    "RegionalAssetPalettes.json", "AssetPalettes.json"}

local function normalize(value)
    return type(value) == "string" and value:lower():gsub("[^%w]", "") or ""
end

local function field(record, ...)
    if type(record) ~= "table" then return nil end
    for index = 1, select("#", ...) do
        local name = select(index, ...)
        if record[name] ~= nil then return record[name] end
        local normalized = normalize(name)
        for key, value in pairs(record) do
            if normalize(key) == normalized then return value end
        end
    end
    return nil
end

local function pair(value, x, y)
    if type(value) == "string" then
        local canonical = value:gsub("×", "x"):gsub("%s+[Tt]iles?$", "")
        local first, second = canonical:match("^%s*([%-%.%d]+)%s*[xX,]%s*([%-%.%d]+)%s*$")
        return tonumber(first), tonumber(second)
    end
    if type(value) ~= "table" then return nil, nil end
    return tonumber(field(value, x, "x", "w") or value[1]),
        tonumber(field(value, y, "y", "h") or value[2])
end

local function get(object, key)
    if not object then return nil end
    local ok, result = pcall(function() return object[key] end)
    if ok then return result end
    return nil
end

local function assetKey(root, relative)
    if not root then return nil end
    local key = root
    for segment in relative:gmatch("[^/]+") do
        key = get(key, segment) or get(key, segment:gsub("%.[^%.]+$", ""))
        if not key then return nil end
    end
    return key
end

local function diskPath(root, relative)
    local rootPath = get(root, "path")
    if type(rootPath) == "string" then return rootPath:gsub("/+$", "") .. "/" .. relative end
    return get(assetKey(root, relative), "path")
end

local function codeaRoots()
    return {
        { key = get(get(asset, "documents"), "EmberboundWorldAssets"), label = "Codea Documents/EmberboundWorldAssets" },
        { key = get(asset, "EmberboundWorldAssets"), label = "AvarenneWorld/EmberboundWorldAssets" },
        { key = asset, label = "AvarenneWorld project" },
    }
end

local function readFile(root, name)
    local path = diskPath(root, name)
    local handle = path and io and io.open(path, "rb")
    if handle then
        local raw = handle:read("*a")
        handle:close()
        return raw
    end
    local key = assetKey(root, name)
    if key and readText then
        local ok, raw = pcall(readText, key)
        if ok and raw and raw ~= "" then return raw end
    end
end

local function decode(raw)
    if not json or not json.decode then error("Codea JSON decoder is unavailable") end
    return json.decode(raw)
end

local function readTexture(root, relative)
    if not readImage then return nil end
    -- Resolve Runtime as a directory before resolving its existing nested folders.
    local runtime = get(root, "Runtime")
    local inside = relative:match("^[Rr][Uu][Nn][Tt][Ii][Mm][Ee]/(.+)$")
    if not inside then return nil end
    local key = assetKey(runtime, inside:gsub("%.[^./]+$", "")) or assetKey(runtime, inside)
    if key then
        local ok, image = pcall(readImage, key)
        if ok and image then return image end
    end
    local path = diskPath(root, relative)
    if path then return readImage(path) end
end

local function fileExists(root, relative)
    local path = diskPath(root, relative)
    if not path or not io then return nil end
    local handle = io.open(path, "rb")
    if not handle then return false end
    handle:close()
    return true
end

local extension = { png = true, jpg = true, jpeg = true, webp = true, heic = true,
    tif = true, tiff = true, bmp = true, gif = true, pvr = true }
local function imageFile(path)
    if type(path) ~= "string" then return false end
    local suffix = path:lower():match("%.([%a%d]+)$")
    return extension[suffix] == true
end

local function packPath(path, folder, group)
    if not imageFile(path) then return nil end
    path = path:gsub("\\", "/"):gsub("^%./", ""):gsub("/+", "/")
    if folder and not path:find("/", 1, true) then
        path = folder:gsub("\\", "/"):gsub("^%./", ""):gsub("/+$", "") .. "/" .. path
    end
    if path:find(":", 1, true) then return nil end
    for part in path:gmatch("[^/]+") do
        if part == ".." or part == "." then return nil end
    end
    local lower = path:lower()
    for _, prefix in ipairs({ "runtime/", "materials/", "materialtextures/", "material_textures/" }) do
        if lower:sub(1, #prefix) == prefix then return path end
        local _, boundary = lower:find("/" .. prefix, 1, true)
        if boundary then return path:sub(boundary - #prefix + 1) end
    end
    if path:sub(1, 1) == "/" then return nil end
    return (group == "materials" and "Materials/" or "Runtime/") .. path
end

local function dimensions(record)
    local width, height = pair(field(record, "dimensionsPx", "pixelDimensions", "textureDimensions",
        "texturePixels", "canvas", "textureSize", "imageSize", "dimensions", "size", "resolution"), "width", "height")
    width = tonumber(field(record, "pixelWidth", "widthPx", "textureWidth", "imageWidth", "width")) or width
    height = tonumber(field(record, "pixelHeight", "heightPx", "textureHeight", "imageHeight", "height")) or height
    local worldWidth, worldHeight = pair(field(record, "renderWorldSize", "worldSize", "worldDimensions", "drawSize",
        "renderSize", "spriteSize", "targetSize"), "width", "height")
    worldWidth = worldWidth or tonumber(field(record, "worldWidth", "drawWidth", "renderWidth", "targetWidth"))
    worldHeight = worldHeight or tonumber(field(record, "worldHeight", "drawHeight", "renderHeight", "targetHeight"))
    width = width and width >= 1 and math.floor(width) or nil
    height = height and height >= 1 and math.floor(height) or nil
    if worldWidth and worldWidth <= 0 then worldWidth = nil end
    if worldHeight and worldHeight <= 0 then worldHeight = nil end
    return width, height, worldWidth, worldHeight
end

local anchorNames = {
    center = {0.5, 0.5}, middle = {0.5, 0.5},
    bottomcenter = {0.5, 0}, bottommiddle = {0.5, 0}, bottomleft = {0, 0}, bottomright = {1, 0},
    topcenter = {0.5, 1}, topleft = {0, 1}, topright = {1, 1},
}
local function anchor(record, width, height, isGround)
    local bottomLeftX, bottomLeftY = pair(field(record, "anchorNormalizedBottomLeft"), "x", "y")
    if bottomLeftX and bottomLeftY then return bottomLeftX, bottomLeftY end
    local topLeft = field(record, "surfaceCenterTopLeft", "topLeftEdgePixel", "anchorTopLeft", "anchorCenter")
    local topLeftX, topLeftY = pair(topLeft, "x", "y")
    if topLeftX and topLeftY and width and height then return topLeftX / width, 1 - topLeftY / height end
    local placement = field(record, "positioning", "placement", "sprite")
    local specification = field(record, "anchor", "anchorPx", "anchorNormalized", "pivot", "origin")
        or field(placement, "anchor", "pivot", "origin")
    local preset = anchorNames[normalize(specification)]
    if preset then return preset[1], preset[2] end
    local x, y = pair(specification, "x", "y")
    x = tonumber(field(record, "anchorX", "pivotX")) or x
    y = tonumber(field(record, "anchorY", "pivotY")) or y
    if not x or not y then return 0.5, isGround and 0.5 or 0 end

    local units = normalize(field(specification, "units", "unit", "space") or field(record, "anchorUnits"))
    local origin = normalize(field(specification, "origin", "coordinateOrigin")
        or field(record, "anchorOrigin", "coordinateOrigin"))
    local pixels = field(record, "anchorPx") ~= nil or units == "px" or units == "pixel" or units == "pixels"
    if units == "" and field(record, "anchorNormalized") == nil then
        pixels = pixels or math.abs(x) > 1 or math.abs(y) > 1
    end
    if units == "percent" or units == "percentage" then
        x, y = x / 100, y / 100
    elseif pixels then
        if not width or not height then return 0.5, isGround and 0.5 or 0 end
        x, y = x / width, y / height
    end
    if origin:find("^top") or (origin == "" and pixels) then y = 1 - y end
    return x, y
end

local function footprint(record)
    local collision = field(record, "collision")
    local footprintCells = field(record, "footprintCells")
    local specification = field(record, "suggestedCollisionFootprint", "collisionFootprint", "footprint")
        or footprintCells or field(collision, "suggestedFootprint", "footprint", "size") or collision
    local width, height = pair(specification, "width", "height")
    if type(specification) == "table" then
        width = width or tonumber(field(specification, "tilesWide", "columns", "widthTiles"))
        height = height or tonumber(field(specification, "tilesDeep", "rows", "depth", "heightTiles"))
    end
    local offset = field(specification, "offset", "origin") or field(record, "footprintOffset", "collisionOffset")
    local offsetX, offsetY = pair(offset, "x", "y")
    offsetX = tonumber(field(specification, "offsetX") or field(record, "footprintOffsetX")) or offsetX
    offsetY = tonumber(field(specification, "offsetY") or field(record, "footprintOffsetY")) or offsetY
    local explicitCells = field(specification, "cells", "tiles")
    local cells
    if type(explicitCells) == "table" then
        cells = {}
        for _, entry in ipairs(explicitCells) do
            local x, y = pair(entry, "col", "row")
            if x and y and x % 1 == 0 and y % 1 == 0 then cells[#cells + 1] = {x = x, y = y} end
        end
    end
    if width and width < (footprintCells and 0 or 1) then width = nil end
    if height and height < (footprintCells and 0 or 1) then height = nil end
    if not (width and height) and not (cells and #cells > 0) then return nil end
    if specification == footprintCells and width and height and offsetX == nil and offsetY == nil
        and normalize(field(record, "anchorMeaning")):find("frontcorner", 1, true) then
        offsetX, offsetY = math.min(0, 1 - width), math.min(0, 1 - height)
    end
    local blocks = field(specification, "blocks", "blocking", "solid")
    local walkable = field(record, "walkableDefault")
    if blocks == nil then
        if type(walkable) == "boolean" then
            blocks = not walkable
        elseif normalize(collision):find("^traversalobject") then
            blocks = false
        end
    end
    if type(blocks) ~= "boolean" then blocks = nil end
    local sight = field(specification, "sight", "blocksSight", "blocksLineOfSight")
    if sight == nil then sight = field(collision, "sight", "blocksSight", "blocksLineOfSight") end
    if type(sight) ~= "boolean" then sight = nil end
    local cover = field(specification, "cover")
    local coverValues = { none = 0, half = 1, light = 1, full = 2, heavy = 2 }
    return {
        width = width and math.floor(width), height = height and math.floor(height),
        offsetX = math.floor(offsetX or 0), offsetY = math.floor(offsetY or 0),
        cells = cells, blocks = blocks, sight = sight, cover = tonumber(cover) or coverValues[normalize(cover)],
    }
end

local function isGround(category)
    return category:find("terrain", 1, true) or category:find("ground", 1, true) or category == "tile"
        or category == "floortiles" or category == "tiletransitions" or category == "transitions"
end

local function setGround(metadata)
    metadata.ground = true
    metadata.worldWidth, metadata.worldHeight = TILE_WIDTH, TILE_HEIGHT
    metadata.anchorX, metadata.anchorY = anchor(metadata.source, metadata.width, metadata.height, true)
end

local function placementMetadata(record, scale)
    local placement = field(record, "positioning", "placement", "sprite")
    local offset = field(record, "worldOffset", "drawOffset", "renderOffset")
        or field(placement, "worldOffset", "drawOffset", "renderOffset", "offset")
    local x, y = pair(offset, "x", "y")
    x = tonumber(field(record, "worldOffsetX", "drawOffsetX")) or x or 0
    y = tonumber(field(record, "worldOffsetY", "drawOffsetY")) or y or 0
    local units = normalize(field(offset, "units", "unit", "space"))
    if units == "px" or units == "pixel" or units == "pixels" then x, y = x * scale, y * scale end
    local origin = normalize(field(offset, "origin", "coordinateOrigin"))
    if origin:find("^top") then y = -y end
    local elevation = tonumber(field(record, "gridElevation", "elevationLevels", "elevation")
        or field(placement, "gridElevation", "elevationLevels", "elevation"))
    return x, y, elevation
end

local verticalCategories = {cliff = true, cliffface = true, cliffs = true, cliffwall = true,
    terrainface = true, elevationface = true, heightface = true}

local function verticalAsset(record, category, path)
    if verticalCategories[category] then return true end
    if verticalCategories[normalize(field(record, "usage", "layer", "orientation"))] then return true end
    local directory, stem = path:match("([^/]+)/([^/]+)%.[^%.]+$")
    return verticalCategories[normalize(directory)] == true or verticalCategories[normalize(stem)] == true
end

local function makeMetadata(record, path, key, group)
    local category = normalize(field(record, "category", "type", "kind", "assetType") or group)
    local width, height, worldWidth, worldHeight = dimensions(record)
    local wall, elevated = group == "wallFaces", group == "elevationTiles"
    local face = wall or verticalAsset(record, category, path)
    local ground = group ~= "materials" and not face and not elevated and (isGround(category)
        or path:lower():find("/ground", 1, true)
        or path:lower():find("/terrain", 1, true))
    local anchorX, anchorY = anchor(record, width, height, ground)
    local scale = tonumber(field(record, "worldScale", "renderScale", "drawScale"))
    local density = tonumber(field(record, "pixelDensityPerWorldUnit", "pixelsPerWorldUnit"))
    if density and density > 0 and not scale then scale = 1 / density end
    if not scale or scale <= 0 then scale = 1 / PIXELS_PER_UNIT end
    local offsetX, offsetY, elevation = placementMetadata(record, scale)
    local id = field(record, "id", "assetId", "key", "identifier", "name")
    local role = field(record, "role", "semanticId")
    local walkable = field(record, "walkableDefault", "walkableTopDefault")
    return {
        id = type(id) == "string" and id or type(key) == "string" and not imageFile(key) and key or path,
        name = field(record, "name", "displayName"), role = type(role) == "string" and role or nil,
        path = path, category = category, width = width, height = height, source = record,
        worldWidth = ground and TILE_WIDTH or worldWidth or (width and width * scale),
        worldHeight = ground and TILE_HEIGHT or worldHeight or (height and height * scale),
        scale = scale, ground = ground and true or false, anchorX = anchorX, anchorY = anchorY,
        offsetX = offsetX, offsetY = offsetY, elevation = elevation, face = face,
        walkable = walkable, terrainClass = field(record, "terrainClass"), traversal = field(record, "suggestedTraversal"),
        wall = wall, elevated = elevated, rise = (wall or elevated) and tonumber(field(record, "worldHeight")) or nil,
        axis = field(record, "axis"), material = field(record, "material"), topMaterial = field(record, "topMaterial"),
        sideMaterial = field(record, "sideMaterial"), topLeftEdgeWorld = field(record, "topLeftEdgeWorld"),
        bottomEdgeOffset = tonumber(field(record, "bottomEdgeOffsetWorld")),
        overlay = field(record, "overlay", "isOverlay") == true
            or normalize(field(record, "transitionMode", "mode")) == "overlay",
        footprint = footprint(record), transitions = field(record, "terrainTransitions", "transitions"),
    }
end

local collectionFolders = {
    terrain = "terrain", ground = "ground", groundtiles = "ground",
    buildings = "buildings", props = "props", characters = "characters",
    cadets = "cadets", vegetation = "vegetation", structures = "structures",
    transitions = "transitions", materials = "materials", materialtextures = "materials",
}
local imageCollections = { runtime = true, runtimeassets = true, images = true, assets = true, textures = true }

local function collect(record, key, folder, group, accept, depth, allowStrings)
    if type(record) == "string" then
        local path = allowStrings and packPath(record, folder, group)
        if path then accept({}, path, key, group) end
        return
    end
    if type(record) ~= "table" or depth > 10 then return end

    local collection = normalize(key)
    local nextGroup = collectionFolders[collection] or group
    local baseFolder = field(record, "folder", "directory", "baseDirectory") or folder
    if type(baseFolder) ~= "string" then baseFolder = folder end
    local file = field(record, "runtimePath", "relativePath", "filepath", "file", "path", "assetPath", "filename",
        "image", "texture", "uri", "src")
    if type(file) == "table" then file = field(file, "path", "file", "name") end
    local path = packPath(file, baseFolder, nextGroup)
        or packPath(key, baseFolder, nextGroup)
    if path then
        accept(record, path, key, nextGroup)
        return
    end
    local strings = nextGroup ~= nil or imageCollections[collection] or depth == 0 and #record > 0
    for child, value in pairs(record) do
        if type(value) == "table" or type(value) == "string" then
            if type(value) ~= "string" or type(child) == "number" or imageFile(child)
                or not field(record, "direction", "target", "neighbor", "edge") then
                collect(value, child, baseFolder, nextGroup, accept, depth + 1, strings)
            end
        end
    end
end

local function collectOfficial(manifest, accept)
    local sections = {
        {"materials", "materials"}, {"groundTiles", "ground"}, {"wallFaces", "wallFaces"},
        {"elevationTiles", "elevationTiles"}, {"objects", "objects"},
    }
    for _, section in ipairs(sections) do
        for _, record in ipairs(manifest[section[1]] or {}) do
            local path = packPath(record.path, nil, section[2])
            if path then accept(record, path, nil, section[2]) end
        end
    end
    for _, family in ipairs(manifest.transitionFamilies or {}) do
        for _, tile in ipairs(family.tiles or {}) do
            local path = packPath(tile.path, nil, "transitions")
            if path then accept(tile, path, nil, "transitions") end
        end
    end
end

local aliases = {
    ["terrain.grass"] = {"grass", "grassy ground", "academy grass"},
    ["terrain.golden_meadow"] = {"golden meadow", "golden grass", "sunlit meadow"},
    ["terrain.stone_path"] = {"stone path", "stone paving", "cobblestone", "flagstone path", "academy basalt pavers"},
    ["terrain.training_yard"] = {"training yard", "packed dirt", "training sand"},
    ["terrain.roost"] = {"roost floor", "roost ground", "cracked basalt"},
    ["terrain.rock"] = {"rock", "rocky ground", "rock ground"},
    ["terrain.scree"] = {"scree", "loose rock", "rocky scree"},
    ["terrain.snow"] = {"snow", "snow ground", "fresh snow"},
    ["terrain.water"] = {"water", "water surface"},
    ["terrain.river_water"] = {"river water", "river surface", "river"},
    ["terrain.coastal_water"] = {"coastal water", "sea water", "ocean water", "sea"},
    ["terrain.coastal_sand"] = {"coastal sand", "beach sand", "shore sand"},
    ["terrain.cliff_rock"] = {"cliff rock", "coastal rock ground"},
    ["terrain.frozen_lake"] = {"frozen lake", "lake ice", "frozen water"},
    ["terrain.compact_snow"] = {"compact snow", "packed snow", "snow path"},
    ["terrain.mountain_bedrock"] = {"mountain bedrock", "mountain ground", "alpine rock ground"},
    ["terrain.frost_cliff"] = {"frost cliff", "icy cliff ground", "snowy cliff top"},
    ["terrain.limestone_paving"] = {"limestone paving", "limestone pavers", "limestone path"},
    ["terrain.palace_marble"] = {"palace marble", "marble paving", "marble floor"},
    ["terrain.clay_brick_paving"] = {"clay brick paving", "brick paving", "clay brick path"},
    ["terrain.compact_dirt"] = {"compact dirt", "packed dirt", "dirt path"},
    ["terrain.farmland"] = {"farmland", "tilled soil", "plowed field"},
    ["terrain.forest_moss"] = {"forest moss", "mossy ground", "woodland moss"},
    ["terrain.woodland_path"] = {"woodland path", "forest path", "woodland trail"},
    ["terrain.wooden_planks"] = {"wooden planks", "dock planks", "wooden boards"},
    ["building.royal_castle"] = {"royal castle", "crownreach castle", "royal palace"},
    ["building.castle_gate"] = {"castle gate", "castle gatehouse"},
    ["building.royal_city_house"] = {"royal city house", "crownreach city house", "city townhouse"},
    ["building.village_house"] = {"village house", "village cottage"},
    ["building.water_mill"] = {"water mill", "watermill"},
    ["building.woodland_house"] = {"woodland house", "forest house", "woodland cottage"},
    ["building.ancient_ruins"] = {"ancient ruins", "woodland ruins", "forest ruins"},
    ["building.coastal_house"] = {"coastal house", "shore house", "harbor house"},
    ["building.warehouse"] = {"warehouse", "harbor warehouse", "port warehouse"},
    ["building.fishing_hut"] = {"fishing hut", "fisher hut", "fisherman hut"},
    ["building.snow_cottage"] = {"snow cottage", "snowy cottage", "winter cottage"},
    ["building.mountain_chalet"] = {"mountain chalet", "alpine chalet", "snow chalet"},
    ["building.northern_fort"] = {"northern fort", "snow fort", "winter fort"},
    ["building.fort_gate"] = {"fort gate", "fortress gate"},
    ["building.watchtower"] = {"watchtower", "watch tower"},
    ["building.administration"] = {"administration", "administration hall", "academy offices"},
    ["building.bridge"] = {"bridge", "footbridge"},
    ["building.stone_bridge"] = {"stone bridge", "masonry bridge"},
    ["building.market_stall"] = {"market stall", "merchant stall", "vendor stall"},
    ["building.defensive_wall_x"] = {"defensive wall x", "stone wall x", "academy wall x"},
    ["building.defensive_wall_y"] = {"defensive wall y", "stone wall y", "academy wall y"},
    ["building.academy_gate"] = {"academy gate", "academy gatehouse"},
    ["building.grand_hall"] = {"grand hall", "academy grand hall", "great hall", "assembly hall"},
    ["building.dormitories"] = {"dormitories", "dormitory", "academy dormitory", "cadet dormitory"},
    ["building.classrooms"] = {"classrooms", "classroom", "lecture hall", "academy classroom"},
    ["building.library"] = {"library", "academy library"},
    ["building.infirmary"] = {"infirmary", "academy infirmary", "healer hall"},
    ["building.armory"] = {"armory", "armoury", "academy armory"},
    ["building.merchant"] = {"merchant", "merchant shop", "market building", "trading post"},
    ["building.arena"] = {"arena", "combat arena", "training arena"},
    ["building.mess_hall"] = {"mess hall", "dining hall", "academy refectory"},
    ["building.wing_headquarters"] = {"wing headquarters", "wing hall", "wing headquarters building"},
    ["building.dragon_roosts"] = {"dragon roosts", "dragon roost", "academy roosts", "roost"},
    ["prop.tree"] = {"tree", "oak", "oak tree"},
    ["prop.pine"] = {"pine", "pine tree"},
    ["prop.snow_pine"] = {"snow pine", "snowy pine", "snowy pine tree"},
    ["prop.ancient_tree"] = {"ancient tree", "ancient oak", "old growth oak"},
    ["prop.woodland_bridge"] = {"woodland bridge", "forest bridge", "wooden footbridge"},
    ["prop.ice_boulder"] = {"ice boulder", "ice rock", "snowy boulder"},
    ["prop.snowy_wall"] = {"snowy wall", "snow wall", "winter stone wall"},
    ["prop.coastal_cliff"] = {"coastal cliff", "sea cliff", "coastal cliff face"},
    ["prop.fishing_boat"] = {"fishing boat", "fisher boat"},
    ["prop.stone_marker"] = {"stone marker", "marker stone", "stone waymarker"},
    ["prop.flowerbed"] = {"flowerbed", "flower bed", "flower planter"},
    ["prop.training_dummy"] = {"training dummy", "practice dummy", "sparring dummy"},
    ["prop.market_stall"] = {"market stall", "merchant stall", "vendor stall"},
    ["landscape.cliff"] = {"cliff", "cliff face", "mountain cliff", "mountain cliff face"},
    ["landscape.waterfall"] = {"waterfall", "mountain waterfall"},
}
local typeHints = {
    terrain = {"terrain", "ground", "tile", "floor"},
    building = {"building", "structure", "architecture"},
    prop = {"prop", "decor", "furniture", "vegetation"},
    landscape = {"landscape", "cliff", "waterfall", "elevation"},
}

local function hasType(metadata, hints)
    local key = metadata.category .. normalize(metadata.path)
    for _, hint in ipairs(hints) do
        if key:find(hint, 1, true) then return true end
    end
    return false
end

local groups = {
    terrain = "terrain", ground = "terrain", groundtiles = "terrain", tiles = "terrain",
    floors = "terrain", transitions = "terrain",
    building = "building", buildings = "building", structures = "building", architecture = "building",
    props = "prop", prop = "prop", furniture = "prop", vegetation = "prop", decoration = "prop",
    landscape = "landscape", cliffs = "landscape", elevation = "landscape",
    cliffface = "landscape", terrainface = "landscape", waterfall = "landscape",
}
local function knownType(metadata)
    if groups[metadata.category] then return groups[metadata.category] end
    if metadata.face then return "landscape" end
    local directory = metadata.path:match("^.-/([^/]+)/")
    return groups[normalize(directory)]
end

local compatibleKinds = {
    ["building.market_stall"] = "prop", ["building.stone_bridge"] = "prop", ["building.bridge"] = "prop",
    ["prop.woodland_bridge"] = "building", ["prop.coastal_cliff"] = "landscape",
}
local function matchScore(metadata, choices, category, alternateKind)
    local hints = typeHints[category]
    local known = knownType(metadata)
    if known and hints and known ~= category and known ~= alternateKind then return 0 end
    local filename = metadata.path:match("([^/]+)%.[^%.]+$")
    local identity = { metadata.id, filename, metadata.name or "", metadata.role or "" }
    local best = 0
    for _, value in ipairs(identity) do
        local key = normalize(value)
        for index, alias in ipairs(choices) do
            local name = normalize(alias)
            local numbered = key:gsub("%d+$", "")
            if key == name then
                best = math.max(best, 110 - index)
            elseif numbered == name then
                best = math.max(best, 80 - index)
            elseif category and (key == category .. name or numbered == category .. name) then
                best = math.max(best, 100 - index)
            end
            for _, hint in ipairs(hints or {}) do
                if numbered == hint .. name or numbered == name .. hint then
                    best = math.max(best, 85 - index)
                end
            end
        end
    end
    if best > 0 and hints and hasType(metadata, hints) then best = best + 20 end
    return best
end

function Assets.new(options)
    options = options or {}
    local bindings = {}
    for role, target in pairs(options.bindings or AW.AssetBindings or {}) do bindings[role] = target end
    local reader = options.readFile or readFile
    return setmetatable({
        requestedRoot = options.root, roots = options.roots, bindings = bindings,
        projectRoot = options.projectRoot or asset, readFile = reader,
        readManifest = options.readManifest or function(root) return reader(root, MANIFEST) end,
        decode = options.decode or decode,
        readTexture = options.readTexture or readTexture, fileExists = options.fileExists or fileExists,
        budget = options.budget or 32 * 1024 * 1024, maxTextures = options.maxTextures or 48,
        records = {}, materials = {}, identifiers = {}, paths = {}, resolved = {},
        diagnostics = {}, resolutionErrors = {}, transitionCache = {},
        cache = {}, failed = {}, count = 0, bytes = 0, clock = 0,
    }, Assets)
end

local function decodeJSON(decoder, content)
    if type(content) ~= "string" or content == "" then return nil end
    local decoded, value = pcall(decoder, content:gsub("^\239\187\191", ""))
    if decoded and type(value) == "table" then return value end
end

local function runtimeRoot(self, roots)
    local first, runtime
    for _, candidate in ipairs(roots) do
        if candidate.key then
            first = first or candidate
            local ok, exists = pcall(self.fileExists, candidate.key, "Runtime/Ground/meadow_grass.png")
            if ok and exists == true then return candidate end
            if not runtime and get(candidate.key, "Runtime") then runtime = candidate end
        end
    end
    return runtime or first
end

function Assets:load()
    self.records, self.materials, self.identifiers, self.paths, self.resolved = {}, {}, {}, {}, {}
    self.diagnostics, self.failed, self.cache = {}, {}, {}
    self.resolutionErrors, self.transitionCache = {}, {}
    self.count, self.bytes, self.clock = 0, 0, 0
    self.manifest, self.verified, self.root, self.source, self.manifestSource = nil, nil, nil, nil, nil
    self.cornerFamilies, self.elevationTiles, self.wallFaces, self.sideMaterials = {}, {}, {}, {}

    local roots = self.requestedRoot and {{key = self.requestedRoot, label = "Selected world pack"}}
        or self.roots or codeaRoots()
    local raw
    for _, candidate in ipairs(roots) do
        if candidate.key then
            local ok, content = pcall(self.readManifest, candidate.key)
            if ok and type(content) == "string" and content ~= "" then
                self.root, self.source, self.manifestSource, raw = candidate.key, candidate.label, candidate.label, content
                break
            end
        end
    end
    if not raw and self.projectRoot then
        local ok, content = pcall(self.readFile, self.projectRoot, REFERENCE_MANIFEST)
        if ok and type(content) == "string" and content ~= "" then
            local candidate = runtimeRoot(self, roots)
            self.root, self.source = candidate and candidate.key, candidate and candidate.label
            self.manifestSource, raw = REFERENCE_MANIFEST, content
        end
    end
    if not raw then
        self.diagnostics.manifest = "Cannot read AssetManifest.json. Install EmberboundWorldAssets in Codea Documents or the viewer project."
        return false, self.diagnostics.manifest
    end
    local manifest = decodeJSON(self.decode, raw)
    if not manifest then
        self.diagnostics.manifest = "AssetManifest.json could not be decoded as JSON."
        return false, self.diagnostics.manifest
    end
    self.manifest = manifest
    local seen = {}
    local function accept(record, path, key, group)
        if seen[path] then return end
        seen[path] = true
        local metadata = makeMetadata(record, path, key, group)
        if path:lower():find("^runtime/") then
            self.records[#self.records + 1] = metadata
            local inside = path:sub(9)
            self.paths[path:lower()] = metadata
            self.paths[inside:lower()] = metadata
            for _, identifier in ipairs({ metadata.id, metadata.role or "" }) do
                local name = identifier:lower()
                if name ~= "" then
                    local existing = self.identifiers[name]
                    self.identifiers[name] = (existing == nil or existing == metadata) and metadata or false
                end
            end
        else
            self.materials[#self.materials + 1] = metadata
        end
    end
    if type(manifest.groundTiles) == "table" and type(manifest.transitionFamilies) == "table" then
        collectOfficial(manifest, accept)
    else
        collect(manifest, nil, nil, nil, accept, 0)
    end
    for _, family in ipairs(manifest.transitionFamilies or {}) do
        if type(family.base) == "string" and type(family.overlay) == "string" then
            local byBits = {}
            for _, tile in ipairs(family.tiles or {}) do
                if type(tile.path) == "string" and type(tile.bits) == "number" then
                    byBits[tile.bits] = self:exact(tile.path)
                end
            end
            self.cornerFamilies[family.base .. ":" .. family.overlay] = byBits
        end
    end
    for _, metadata in ipairs(self.records) do
        if metadata.elevated and metadata.topMaterial and metadata.rise then
            local elevations = self.elevationTiles[metadata.topMaterial] or {}
            elevations[metadata.rise] = metadata
            self.elevationTiles[metadata.topMaterial] = elevations
            self.sideMaterials[metadata.topMaterial] = metadata.sideMaterial
        elseif metadata.wall and metadata.material and metadata.axis and metadata.rise then
            local key = metadata.material .. ":" .. metadata.axis
            local faces = self.wallFaces[key] or {}
            faces[metadata.rise] = metadata
            self.wallFaces[key] = faces
        end
    end
    table.sort(self.records, function(a, b) return a.path < b.path end)
    if #self.records == 0 then
        self.diagnostics.manifest = "AssetManifest.json has no recognized Runtime image paths."
        return false, self.diagnostics.manifest
    end
    return true
end

local function readOptionalJSON(self, names)
    local installed = self.root or self.requestedRoot or get(get(asset, "documents"), "EmberboundWorldAssets")
    local sources = {{key = installed, label = "installed world pack"}, {key = self.projectRoot, label = "viewer project"}}
    for _, source in ipairs(sources) do
        if source.key then
            for _, name in ipairs(names) do
                local ok, content = pcall(self.readFile, source.key, name)
                if ok and type(content) == "string" and content ~= "" then
                    local decoded = decodeJSON(self.decode, content)
                    if decoded then return decoded end
                    return nil, name .. " could not be decoded in the " .. source.label .. "."
                end
            end
        end
    end
    return nil
end

function Assets:readGeography()
    return readOptionalJSON(self, GEOGRAPHY_FILES)
end

function Assets:readPalettes()
    return readOptionalJSON(self, PALETTE_FILES)
end

function Assets:bind(role, target)
    self.bindings[role], self.resolved[role], self.diagnostics["role:" .. role] = target, nil, nil
    self.resolutionErrors[role], self.transitionCache = nil, {}
end

function Assets:exact(reference)
    if type(reference) ~= "string" then return nil end
    local key = reference:lower():gsub("\\", "/")
    return self.paths[key] or self.identifiers[key] or nil
end

function Assets:resolve(role, silent)
    if type(role) == "table" then
        local path = role.path
        if type(path) == "string" and self.paths[path:lower()] == role then return role end
        return nil
    end
    if type(role) ~= "string" then return nil end
    local cached = self.resolved[role]
    if cached then return cached end

    local binding = self.bindings[role]
    local metadata, missing = self:exact(binding or role), nil
    if not metadata and binding then
        missing = "Binding for " .. role .. " refers to an unindexed Runtime asset (" .. tostring(binding) .. ")."
    elseif not metadata and cached == nil then
        local category, name = role:match("^([%a_]+)%.(.+)$")
        if category and name then
            local choices = aliases[role] or {name}
            local best, tied = 0, false
            for _, candidate in ipairs(self.records) do
                local score = matchScore(candidate, choices, category, compatibleKinds[role])
                if score > best then
                    metadata, best, tied = candidate, score, false
                elseif score > 0 and score == best then
                    tied = true
                end
            end
            if tied then
                metadata = nil
                missing = "Multiple Runtime assets match " .. role .. ". Bind it to an exact manifest ID or path."
            end
        end
    end

    if metadata then
        if role:find("^terrain%.") and not metadata.face and not metadata.elevated then setGround(metadata) end
        self.resolved[role] = metadata
        self.diagnostics["role:" .. role] = nil
        return metadata
    end
    missing = missing or self.resolutionErrors[role] or (self.manifest
        and "No indexed Runtime asset for " .. role .. "."
        or "Cannot verify " .. role .. " without the Runtime manifest.")
    self.resolutionErrors[role] = missing
    self.resolved[role] = false
    if not silent then self.diagnostics["role:" .. role] = missing end
end

function Assets:cornerTransition(baseRole, overlayRole, bits)
    if type(bits) ~= "number" or bits % 1 ~= 0 or bits < 0 or bits > 15 then return nil end
    local base, overlay = self:resolve(baseRole, true), self:resolve(overlayRole, true)
    if not base or not overlay or base == overlay then return nil end
    local families = self.cornerFamilies
    local direct = families[base.id .. ":" .. overlay.id]
    if direct then return direct[bits] end
    local reversed = families[overlay.id .. ":" .. base.id]
    if reversed then return reversed[15 - bits] end
end

function Assets:elevated(groundRole, height)
    local ground = self:resolve(groundRole, true)
    local variants = ground and self.elevationTiles[ground.id]
    return variants and variants[height] or nil
end

function Assets:sideMaterial(groundRole)
    local ground = self:resolve(groundRole, true)
    return ground and self.sideMaterials[ground.id] or nil
end

function Assets:wallFace(material, axis, height)
    if type(material) ~= "string" or type(axis) ~= "string" then return nil end
    local variants = self.wallFaces[material .. ":" .. axis:upper()]
    return variants and variants[height] or nil
end

local sideAliases = {
    n = "north", e = "east", s = "south", w = "west",
    north = "north", east = "east", south = "south", west = "west",
    top = "north", right = "east", bottom = "south", left = "west",
}
local function directional(record, side)
    if type(record) ~= "table" then return record end
    local value = field(record, side)
    if value ~= nil then return value end
    for key, candidate in pairs(record) do
        if sideAliases[normalize(key)] == side then return candidate end
    end
    local direction = normalize(field(record, "side", "direction", "edge"))
    if direction == "" or (sideAliases[direction] or direction) == side then return record end
end

local function transitionReference(value)
    if type(value) == "string" then return value end
    return field(value, "id", "assetId", "asset", "tile", "path", "file", "transition")
end

local function names(role, metadata)
    return {role, metadata.id, normalize(role), metadata.path, role:match("[^.]+$")}
end

local function pointsAt(value, role, metadata)
    if not value then return true end
    for _, candidate in ipairs(names(role, metadata)) do
        if normalize(value) == normalize(candidate) then return true end
    end
    return false
end

local function findTransition(record, baseRole, base, neighborRole, neighbor, side)
    if type(record) ~= "table" then return nil end
    for _, neighborName in ipairs(names(neighborRole, neighbor)) do
        local value = directional(field(record, neighborName), side)
        local reference = transitionReference(value)
        if reference then return reference end
    end
    local edge = directional(record, side)
    local edgeTarget = field(edge, "to", "target", "neighbor", "neighborTerrain")
    if edge ~= record and pointsAt(edgeTarget, neighborRole, neighbor) then
        local reference = transitionReference(edge)
        if reference then return reference end
    end
    for _, entry in ipairs(record) do
        local from = field(entry, "from", "source", "base", "baseTerrain")
        local to = field(entry, "to", "target", "neighbor", "neighborTerrain")
        if pointsAt(from, baseRole, base) and pointsAt(to, neighborRole, neighbor) then
            local reference = transitionReference(directional(entry, side))
            if reference then return reference end
        end
    end
end

function Assets:transition(baseRole, neighborRole, direction)
    if baseRole == neighborRole then return nil end
    local side = sideAliases[normalize(direction)] or normalize(direction)
    local key = baseRole .. ":" .. neighborRole .. ":" .. side
    local cached = self.transitionCache[key]
    if cached ~= nil then return cached or nil end
    self.transitionCache[key] = false
    local base, neighbor = self:resolve(baseRole, true), self:resolve(neighborRole, true)
    if not base or not neighbor then return nil end
    local reference = findTransition(base.transitions, baseRole, base, neighborRole, neighbor, side)
    if not reference then
        local all = field(self.manifest, "terrainTransitions", "transitions")
        for _, baseName in ipairs(names(baseRole, base)) do
            reference = findTransition(field(all, baseName), baseRole, base, neighborRole, neighbor, side)
            if reference then break end
        end
        reference = reference or findTransition(all, baseRole, base, neighborRole, neighbor, side)
    end
    if reference then
        local slot = "transition:" .. tostring(reference)
        local metadata = self:resolve(reference, true)
        if metadata then
            setGround(metadata)
            self.transitionCache[key] = metadata
            return metadata
        end
        self.diagnostics[slot] = "Terrain transition refers to an unindexed Runtime asset (" .. tostring(reference) .. ")."
    end
end

function Assets:makeRoom(cost)
    if not cost or cost > self.budget or self.maxTextures <= 0 then return false end
    while self.count >= self.maxTextures or self.bytes + cost > self.budget do
        local evictPath, oldest
        for path, entry in pairs(self.cache) do
            if not oldest or entry.last < oldest.last then evictPath, oldest = path, entry end
        end
        self.cache[evictPath] = nil
        self.count, self.bytes = self.count - 1, self.bytes - oldest.cost
    end
    return true
end

local function textureFor(self, metadata, silent)
    local key = metadata.path
    if self.failed[key] then
        local diagnostic = "texture:" .. key
        if not silent and not self.diagnostics[diagnostic] then
            self.diagnostics[diagnostic] = "Cannot load " .. key .. "."
        end
        return nil, metadata
    end
    self.clock = self.clock + 1
    if self.cache[key] then
        self.cache[key].last = self.clock
        return self.cache[key].image, metadata
    end

    if metadata.width and metadata.height then self:makeRoom(metadata.width * metadata.height * 4) end
    local ok, image = pcall(self.readTexture, self.root, key)
    if not ok or not image then
        self.failed[key] = true
        if not silent then self.diagnostics["texture:" .. key] = "Cannot load " .. key .. "." end
        return nil, metadata
    end

    local width, height = tonumber(get(image, "width")), tonumber(get(image, "height"))
    width = width and width >= 1 and math.floor(width) or nil
    height = height and height >= 1 and math.floor(height) or nil
    if width and height and metadata.width and metadata.height
        and (width ~= metadata.width or height ~= metadata.height) then
        self.diagnostics["size:" .. key] = string.format(
            "Image dimensions for %s are %d×%d. Manifest gives %d×%d.",
            key, width, height, metadata.width, metadata.height)
    end
    width, height = width or metadata.width, height or metadata.height
    metadata.width, metadata.height = metadata.width or width, metadata.height or height
    if metadata.ground then
        setGround(metadata)
    else
        metadata.worldWidth = metadata.worldWidth or (width and width * metadata.scale)
        metadata.worldHeight = metadata.worldHeight or (height and height * metadata.scale)
        metadata.anchorX, metadata.anchorY = anchor(metadata.source, metadata.width, metadata.height, false)
    end

    local cost = width and height and math.ceil(width * height * 4)
    if self:makeRoom(cost) then
        self.cache[key] = { image = image, cost = cost, last = self.clock }
        self.count, self.bytes = self.count + 1, self.bytes + cost
    end
    return image, metadata
end

function Assets:texture(role, silent)
    local metadata = self:resolve(role, silent)
    if not metadata then return nil end
    return textureFor(self, metadata, silent)
end

function Assets:cacheStats()
    return { count = self.count, bytes = self.bytes, budget = self.budget, limit = self.maxTextures }
end

function Assets:audit(roles)
    local result = { runtime = #self.records, materials = #self.materials,
        present = 0, runtimePresent = 0, missing = {}, missingRoles = {}, unverified = 0 }
    local function verify(records)
        for _, metadata in ipairs(records) do
            local ok, exists = pcall(self.fileExists, self.root, metadata.path)
            if ok and exists == true then
                result.present = result.present + 1
            elseif ok and exists == false then
                result.missing[#result.missing + 1] = metadata.path
            else
                result.unverified = result.unverified + 1
            end
        end
    end
    verify(self.records)
    result.runtimePresent = result.present
    verify(self.materials)
    for _, role in ipairs(roles or {}) do
        local metadata = self:resolve(role)
        if not metadata then
            result.missingRoles[#result.missingRoles + 1] = role
        end
    end
    table.sort(result.missing)
    self.verified = result
    return result
end

function Assets:report()
    local messages = {}
    if self.source then messages[#messages + 1] = "Runtime location is " .. self.source .. "." end
    if self.manifestSource then messages[#messages + 1] = "Manifest source is " .. self.manifestSource .. "." end
    if self.manifest then
        messages[#messages + 1] = string.format("Manifest indexes %d Runtime images and %d material images.",
            #self.records, #self.materials)
        if #self.records ~= 359 or #self.materials ~= 48 then
            messages[#messages + 1] = "The v02 release was described as 359 Runtime images and 48 material images."
        end
    end
    if self.verified then
        local result = self.verified
        messages[#messages + 1] = string.format("File check found %d present, %d missing, and %d unverified.",
            result.present, #result.missing, result.unverified)
        for _, path in ipairs(result.missing) do messages[#messages + 1] = "Missing file " .. path .. "." end
    end
    local alerts = {}
    for _, message in pairs(self.diagnostics) do alerts[#alerts + 1] = message end
    table.sort(alerts)
    for _, message in ipairs(alerts) do messages[#messages + 1] = message end
    return messages
end
