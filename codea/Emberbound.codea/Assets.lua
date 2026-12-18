EB = EB or {}
EB.Assets = {}
local Assets = EB.Assets
Assets.__index = Assets

local TILE_WIDTH, TILE_HEIGHT = 128, 64
local PIXELS_PER_UNIT = 4
local MANIFEST = "AssetManifest.json"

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

local function codeaRoot()
    return get(get(asset, "documents"), "EmberboundWorldAssets")
end

local function readManifest(root)
    local path = diskPath(root, MANIFEST)
    local handle = path and io and io.open(path, "rb")
    if handle then
        local raw = handle:read("*a")
        handle:close()
        return raw
    end
    local key = assetKey(root, MANIFEST)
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

local function readProjectTexture(root, relative)
    if not readImage then return nil end
    local key = assetKey(root, relative:gsub("%.[^./]+$", "")) or assetKey(root, relative)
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
    if folder and not path:find("/", 1, true) then path = folder .. "/" .. path end
    return (group == "materials" and "Materials/" or "Runtime/") .. path
end

local function dimensions(record)
    local width, height = pair(field(record, "dimensionsPx", "pixelDimensions", "textureDimensions",
        "textureSize", "imageSize", "dimensions", "size", "resolution"), "width", "height")
    width = tonumber(field(record, "pixelWidth", "widthPx", "textureWidth", "imageWidth", "width")) or width
    height = tonumber(field(record, "pixelHeight", "heightPx", "textureHeight", "imageHeight", "height")) or height
    local worldWidth, worldHeight = pair(field(record, "worldSize", "worldDimensions", "drawSize",
        "renderSize", "spriteSize", "targetSize"), "width", "height")
    worldWidth = tonumber(field(record, "worldWidth", "drawWidth", "renderWidth", "targetWidth")) or worldWidth
    worldHeight = tonumber(field(record, "worldHeight", "drawHeight", "renderHeight", "targetHeight")) or worldHeight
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
    local specification = field(record, "suggestedCollisionFootprint", "collisionFootprint", "footprint")
        or field(collision, "suggestedFootprint", "footprint", "size") or collision
    local width, height = pair(specification, "width", "height")
    if type(specification) == "table" then
        width = width or tonumber(field(specification, "tilesWide", "columns", "widthTiles"))
        height = height or tonumber(field(specification, "tilesDeep", "rows", "depth", "heightTiles"))
    end
    local offsetX, offsetY = pair(field(type(specification) == "table" and specification, "offset", "origin"), "x", "y")
    local explicitCells = field(specification, "cells", "tiles")
    local cells
    if type(explicitCells) == "table" then
        cells = {}
        for _, entry in ipairs(explicitCells) do
            local x, y = pair(entry, "col", "row")
            if x and y and x % 1 == 0 and y % 1 == 0 then cells[#cells + 1] = {x = x, y = y} end
        end
    end
    if width and width < 1 then width = nil end
    if height and height < 1 then height = nil end
    if not (width and height) and not (cells and #cells > 0) then return nil end
    local blocks = field(specification, "blocks", "blocking", "solid")
    if type(blocks) ~= "boolean" then blocks = nil end
    local cover = field(specification, "cover")
    local coverValues = { none = 0, half = 1, light = 1, full = 2, heavy = 2 }
    return {
        width = width and math.floor(width), height = height and math.floor(height),
        offsetX = math.floor(tonumber(field(specification, "offsetX")) or offsetX or 0),
        offsetY = math.floor(tonumber(field(specification, "offsetY")) or offsetY or 0),
        cells = cells, blocks = blocks, cover = tonumber(cover) or coverValues[normalize(cover)],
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

local function makeMetadata(record, path, key, group)
    local category = normalize(field(record, "category", "type", "kind", "assetType") or group)
    local width, height, worldWidth, worldHeight = dimensions(record)
    local ground = isGround(category) or path:lower():find("/ground", 1, true)
        or path:lower():find("/terrain", 1, true)
    local anchorX, anchorY = anchor(record, width, height, ground)
    local scale = tonumber(field(record, "worldScale", "renderScale", "drawScale"))
    if not scale or scale <= 0 then scale = 1 / PIXELS_PER_UNIT end
    local id = field(record, "id", "assetId", "key", "identifier", "name")
    local role = field(record, "role", "semanticId")
    return {
        id = type(id) == "string" and id or type(key) == "string" and not imageFile(key) and key or path,
        name = field(record, "name", "displayName"), role = type(role) == "string" and role or nil,
        path = path, category = category, width = width, height = height, source = record,
        worldWidth = ground and TILE_WIDTH or worldWidth or (width and width * scale),
        worldHeight = ground and TILE_HEIGHT or worldHeight or (height and height * scale),
        scale = scale, ground = ground and true or false, anchorX = anchorX, anchorY = anchorY,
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

local aliases = {
    ["terrain.grass"] = {"grass", "grassy ground", "meadow", "academy grass", "forest moss"},
    ["terrain.stone_path"] = {"stone path", "stone paving", "paving stone", "cobblestone", "flagstone path",
        "academy basalt pavers"},
    ["terrain.training_yard"] = {"training yard", "packed dirt", "dirt", "sand", "training sand"},
    ["terrain.interior_floor"] = {"interior floor", "stone floor", "flagstone floor", "wood floor", "stone flagstones"},
    ["terrain.roost"] = {"roost floor", "rock ground", "cliff ground", "mountain ground", "cracked basalt"},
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
    ["prop.tree"] = {"tree", "oak", "oak tree", "academy tree"},
    ["prop.training_dummy"] = {"training dummy", "practice dummy", "sparring dummy"},
    ["prop.market_stall"] = {"market stall", "merchant stall", "vendor stall"},
    ["prop.railing"] = {"railing", "guardrail", "stone railing"},
    ["character.general_cademir"] = {"general cademir", "cademir valestryn", "cademir"},
    ["character.fynn"] = {"fynn atlas", "fynn"},
    ["character.seraphina"] = {"seraphina vale", "seraphina"},
    ["character.rowan"] = {"rowan blackwell", "rowan"},
    ["character.kade"] = {"kade mercer", "kade"},
    ["character.liora"] = {"liora ashwin", "liora"},
    ["character.mira"] = {"mira calder", "mira"},
    ["character.tamsin"] = {"tamsin hale", "tamsin"},
    ["character.merchant"] = {"merchant", "shopkeeper", "vendor"},
    ["character.cadet"] = {"player cadet", "first year cadet", "default cadet", "cadet"},
    ["character.cadet_male"] = {"cadet male", "male cadet", "player male"},
    ["character.cadet_female"] = {"cadet female", "female cadet", "player female"},
    ["character.training_opponent"] = {"training opponent", "sparring cadet", "sparring opponent"},
}
local typeHints = {
    terrain = {"terrain", "ground", "tile", "floor"},
    building = {"building", "structure", "architecture"},
    prop = {"prop", "decor", "furniture", "vegetation"},
    character = {"char", "npc", "character", "cadet", "actor", "sprite"},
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
    character = "character", characters = "character", cadets = "character", npc = "character",
    npcs = "character", actors = "character",
}
local function knownType(metadata)
    if groups[metadata.category] then return groups[metadata.category] end
    local directory = metadata.path:match("^.-/([^/]+)/")
    return groups[normalize(directory)]
end

local function matchScore(metadata, choices, category)
    local hints = typeHints[category]
    local known = knownType(metadata)
    if known and hints and known ~= category then return 0 end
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

local cadetPaths = {
    ["character.cadet"] = "OfficialCadets/CadetMale.png",
    ["character.cadet_male"] = "OfficialCadets/CadetMale.png",
    ["character.cadet_female"] = "OfficialCadets/CadetFemale.png",
    ["character.training_opponent"] = "OfficialCadets/CadetMale.png",
}
local function projectCadet(role)
    local path = cadetPaths[role]
    if not path then return nil end
    local metadata = makeMetadata({id = role, width = 384, height = 384, worldWidth = 112,
        worldHeight = 112, anchorX = 0.5, anchorY = 0.13}, path, nil, "character")
    metadata.project = true
    return metadata
end

local terrainPaths = {
    ["terrain.grass"] = "OfficialTerrain/forest_moss.png",
    ["terrain.stone_path"] = "OfficialTerrain/academy_basalt_pavers.png",
    ["terrain.training_yard"] = "OfficialTerrain/training_sand.png",
    ["terrain.interior_floor"] = "OfficialTerrain/stone_flagstones.png",
    ["terrain.roost"] = "OfficialTerrain/cracked_basalt.png",
}

local function projectTerrain(assets, role)
    local path = terrainPaths[role]
    if not path then return nil end
    local cached = assets.terrainAlternates[role]
    if cached then return cached end
    local metadata = makeMetadata({
        id = role, width = 512, height = 256, anchorX = 0.5, anchorY = 0.5,
    }, path, nil, "terrain")
    metadata.project, metadata.bundledTerrain = true, true
    assets.terrainAlternates[role] = metadata
    return metadata
end

function Assets.new(options)
    options = options or {}
    local bindings = {}
    for role, target in pairs(options.bindings or EB.AssetBindings or {}) do bindings[role] = target end
    return setmetatable({
        root = options.root or codeaRoot(), projectRoot = options.projectRoot or asset, bindings = bindings,
        readManifest = options.readManifest or readManifest, decode = options.decode or decode,
        readTexture = options.readTexture or readTexture, fileExists = options.fileExists or fileExists,
        readProjectTexture = options.readProjectTexture or readProjectTexture,
        bundledTerrain = options.bundledTerrain == true,
        budget = options.budget or 32 * 1024 * 1024, maxTextures = options.maxTextures or 48,
        records = {}, materials = {}, identifiers = {}, paths = {}, resolved = {},
        diagnostics = {}, resolutionErrors = {}, transitionCache = {},
        terrainAlternates = {},
        cache = {}, failed = {}, count = 0, bytes = 0, clock = 0,
    }, Assets)
end

function Assets:load()
    self.records, self.materials, self.identifiers, self.paths, self.resolved = {}, {}, {}, {}, {}
    self.diagnostics, self.failed, self.cache = {}, {}, {}
    self.resolutionErrors, self.transitionCache = {}, {}
    self.terrainAlternates = {}
    self.count, self.bytes, self.clock = 0, 0, 0
    self.manifest, self.verified = nil, nil

    local ok, raw = pcall(self.readManifest, self.root)
    if not ok or type(raw) ~= "string" or raw == "" then
        self.diagnostics.manifest = "Cannot read EmberboundWorldAssets/AssetManifest.json in Codea Documents."
        return false, self.diagnostics.manifest
    end
    local decoded, manifest = pcall(self.decode, raw:gsub("^\239\187\191", ""))
    if not decoded or type(manifest) ~= "table" then
        self.diagnostics.manifest = "AssetManifest.json could not be decoded as JSON."
        return false, self.diagnostics.manifest
    end
    self.manifest = manifest
    local seen = {}
    collect(manifest, nil, nil, nil, function(record, path, key, group)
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
    end, 0)
    table.sort(self.records, function(a, b) return a.path < b.path end)
    if #self.records == 0 then
        self.diagnostics.manifest = "AssetManifest.json has no recognized Runtime image paths."
        return false, self.diagnostics.manifest
    end
    return true
end

function Assets:bind(role, target)
    self.bindings[role], self.resolved[role], self.diagnostics["role:" .. role] = target, nil, nil
    self.diagnostics["fallback:" .. role] = nil
    self.resolutionErrors[role], self.transitionCache = nil, {}
end

function Assets:exact(reference)
    if type(reference) ~= "string" then return nil end
    local key = reference:lower():gsub("\\", "/")
    return self.paths[key] or self.identifiers[key] or nil
end

function Assets:resolve(role, silent)
    if type(role) == "table" then return role end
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
                local score = matchScore(candidate, choices, category)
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

    if not metadata and not missing and not binding then
        metadata = projectCadet(role)
        if not metadata and self.bundledTerrain then metadata = projectTerrain(self, role) end
    end

    if metadata then
        if role:find("^terrain%.") then setGround(metadata) end
        self.resolved[role] = metadata
        self.diagnostics["role:" .. role] = nil
        return metadata
    end
    missing = missing or self.resolutionErrors[role]
        or "No indexed Runtime asset for " .. role .. "."
    self.resolutionErrors[role] = missing
    self.resolved[role] = false
    if not silent then self.diagnostics["role:" .. role] = missing end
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
    local diagnostic = "texture:" .. key
    if self.failed[key] then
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
    local loader = metadata.project and self.readProjectTexture or self.readTexture
    local root = metadata.project and self.projectRoot or self.root
    local ok, image = pcall(loader, root, key)
    if not ok or not image then
        self.failed[key] = true
        if not silent then self.diagnostics[diagnostic] = "Cannot load " .. key .. "." end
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
    local image, loaded = textureFor(self, metadata, silent)
    if image or not self.bundledTerrain or not metadata.ground or metadata.project then
        return image, loaded
    end
    local alternate = projectTerrain(self, role)
    if not alternate then return nil, loaded end
    local alternateImage, alternateMetadata = textureFor(self, alternate, silent)
    if alternateImage then
        if not silent then
            local diagnostic = "fallback:" .. role
            if not self.diagnostics[diagnostic] then
                self.diagnostics[diagnostic] = "Bundled material tile supplies " .. role
                    .. " because " .. metadata.path .. " could not be loaded."
            end
        end
        return alternateImage, alternateMetadata
    end
    return nil, loaded
end

function Assets:cacheStats()
    return { count = self.count, bytes = self.bytes, budget = self.budget, limit = self.maxTextures }
end

function Assets:audit(roles)
    local result = { runtime = #self.records, materials = #self.materials,
        present = 0, missing = {}, missingRoles = {}, bundledTerrainRoles = {}, unverified = 0 }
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
    verify(self.materials)
    for _, role in ipairs(roles or {}) do
        local metadata = self:resolve(role)
        if not metadata then
            result.missingRoles[#result.missingRoles + 1] = role
        elseif metadata.bundledTerrain then
            result.bundledTerrainRoles[#result.bundledTerrainRoles + 1] = role
        end
    end
    table.sort(result.missing)
    self.verified = result
    return result
end

function Assets:report()
    local messages = {}
    if self.bundledTerrain then
        messages[#messages + 1] = "Attached terrain option enabled."
    end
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
        for _, role in ipairs(result.bundledTerrainRoles) do
            messages[#messages + 1] = "Bundled material tile supplies " .. role .. "."
        end
    end
    local alerts = {}
    for _, message in pairs(self.diagnostics) do alerts[#alerts + 1] = message end
    table.sort(alerts)
    for _, message in ipairs(alerts) do messages[#messages + 1] = message end
    return messages
end
