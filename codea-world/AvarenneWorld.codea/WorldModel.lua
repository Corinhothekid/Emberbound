AW = AW or {}

local WorldModel = {}
WorldModel.__index = WorldModel
AW.WorldModel = WorldModel

local CHUNK_SIZE, HALF_WIDTH, HALF_HEIGHT, LEVEL_HEIGHT = 16, 64, 32, 16
local MAX_WORLD_DIMENSION, MAX_LOCAL_DIMENSION = 4096, 512
local CANONICAL_ID = "avarenne"
local REALM_ORDER = {
    "crownreach", "caldrath_peaks", "frostveil", "thornwood",
    "stormreach_coast", "sunfields", "ashen_marches"
}
local DIRECTIONS = {
    {x=0, y=-1, name="north", bits={1,2}},
    {x=-1, y=0, name="west", bits={1,8}},
    {x=1, y=0, name="east", bits={2,4}},
    {x=0, y=1, name="south", bits={4,8}}
}
local DIAGONALS = {
    {x=-1,y=-1,bits={1}}, {x=1,y=-1,bits={2}},
    {x=1,y=1,bits={4}}, {x=-1,y=1,bits={8}}
}
local SURFACE_FIELDS = {"ground", "z", "blocked", "cover", "sight", "transition", "collisionOverride", "regionId"}

local function integer(value, low, high)
    return type(value) == "number" and value == math.floor(value) and value >= low and value <= high
end

local function nonempty(value)
    return type(value) == "string" and #value > 0
end

local function clone(source)
    local result = {}
    for key, value in pairs(source) do result[key] = value end
    return result
end

local function chunkIndex(coordinate)
    return math.floor((coordinate - 1) / CHUNK_SIZE)
end

local function chunkKey(cx, cy)
    return cy * (MAX_WORLD_DIMENSION / CHUNK_SIZE) + cx
end

local function bucket(index, cx, cy)
    local key = chunkKey(cx, cy)
    local existing = index[key]
    if existing then return existing end
    index[key] = {}
    return index[key]
end

local function appendInBounds(index, value, left, top, right, bottom)
    for cy=chunkIndex(top),chunkIndex(bottom) do
        for cx=chunkIndex(left),chunkIndex(right) do
            local items = bucket(index, cx, cy)
            items[#items + 1] = value
        end
    end
end

local function inside(map, x, y)
    return integer(x, 1, map.width) and integer(y, 1, map.height)
end

local function validatePoint(map, point, label)
    assert(type(point) == "table" and inside(map, point.x, point.y), label .. " is outside the map")
end

local function includeElevation(record, level)
    if level == nil then return end
    assert(integer(level, -32, 32), "Elevation must be an integer between -32 and 32")
    record.minElevation = math.min(record.minElevation, level)
    record.maxElevation = math.max(record.maxElevation, level)
end

local function validateGround(value, required)
    assert((not required and value == nil) or nonempty(value), "A terrain asset role is required")
end

local function surfaceIndex(record, layers, tiles)
    local layerIndex, tileIndex = {}, {}
    for _, raw in ipairs(layers or {}) do
        validatePoint(record, raw, "Terrain layer")
        assert(integer(raw.w, 1, record.width - raw.x + 1)
            and integer(raw.h, 1, record.height - raw.y + 1), "Terrain layer extends outside the map")
        validateGround(raw.ground)
        includeElevation(record, raw.z)
        appendInBounds(layerIndex, raw, raw.x, raw.y, raw.x + raw.w - 1, raw.y + raw.h - 1)
    end
    for _, raw in ipairs(tiles or {}) do
        validatePoint(record, raw, "Terrain tile")
        validateGround(raw.ground)
        includeElevation(record, raw.z)
        local cells = bucket(tileIndex, chunkIndex(raw.x), chunkIndex(raw.y))
        local key = raw.y * record.width + raw.x
        local previous = cells[key]
        if previous then
            for _, field in ipairs(SURFACE_FIELDS) do
                if raw[field] ~= nil then previous[field] = raw[field] end
            end
        else
            cells[key] = clone(raw)
        end
    end
    return layerIndex, tileIndex
end

local function objectFootprint(record, object, assets)
    local meta = assets and assets.resolve and assets:resolve(object.art, true)
    local specification = object.footprint or (meta and meta.footprint)
    if type(specification) ~= "table" then return end
    local cells = {}
    local function register(x, y)
        if inside(record,x,y) then cells[#cells+1] = {x=x,y=y} end
    end
    if specification.cells and #specification.cells > 0 then
        for _, relative in ipairs(specification.cells) do
            register(object.x + relative.x, object.y + relative.y)
        end
    elseif #specification > 0 then
        for _, absolute in ipairs(specification) do
            register(absolute.x,absolute.y)
        end
    elseif specification.width and specification.height then
        local left = object.x + (specification.offsetX or 0)
        local top = object.y + (specification.offsetY or 0)
        local right, bottom = left + specification.width - 1, top + specification.height - 1
        for y=math.max(1,top),math.min(record.height,bottom) do
            for x=math.max(1,left),math.min(record.width,right) do register(x,y) end
        end
    end
    local flags
    if object.collision ~= false then
        local blocked, sight = object.blocked, object.sight
        if blocked == nil then blocked = specification.blocks ~= false end
        if sight == nil then sight = specification.sight end
        flags = {blocked=blocked, cover=object.cover or specification.cover or 0, sight=sight}
    end
    return cells, flags
end

local function addObject(index, object)
    local objects = bucket(index.objects,chunkIndex(object.x),chunkIndex(object.y))
    objects[#objects+1] = object
    local flags = object.collisionFlags
    if not flags then return end
    for _, cell in ipairs(object.footprint) do
        local tiles = bucket(index.collisions,chunkIndex(cell.x),chunkIndex(cell.y))
        local key = cell.y * index.record.width + cell.x
        local existing = tiles[key]
        if existing then
            existing.blocked = existing.blocked or flags.blocked
            existing.cover = math.max(existing.cover,flags.cover)
            existing.sight = existing.sight or flags.sight
        else
            tiles[key] = clone(flags)
        end
    end
end

local function compileObjects(index, objects, assets)
    local record, ids = index.record, {}
    for _, object in ipairs(objects or {}) do
        validatePoint(record, object, "Object")
        assert(nonempty(object.id) and not ids[object.id] and nonempty(object.art),
            "Objects require unique ids and artwork roles in " .. record.id)
        ids[object.id] = true
        includeElevation(record, object.z)
        local instance = clone(object)
        instance.regionId = object.regionId or record.realmId or record.id
        instance.zoneId = record.realmId and record.id or nil
        instance.footprint, instance.collisionFlags = objectFootprint(record, object, assets)
        addObject(index, instance)
    end
end

local function compileSites(record, sites)
    local ids = {}
    for _, site in ipairs(sites or {}) do
        validatePoint(record, site, "Site")
        assert(nonempty(site.id) and not ids[site.id] and nonempty(site.name),
            "Sites require unique ids and names in " .. record.id)
        ids[site.id] = true
        local point = clone(site)
        point.regionId = point.regionId or record.realmId or record.id
        if record.realmId then point.zoneId,point.zoneSite = record.id,point.id end
        record.sites[#record.sites + 1] = point
    end
end

local function validateBounds(record, bounds, label)
    validatePoint(record,bounds,label)
    assert(integer(bounds.w,1,record.width-bounds.x+1) and integer(bounds.h,1,record.height-bounds.y+1),
        label .. " exceeds " .. record.id)
end

local function compileGrandCourtyard(record, raw)
    if not raw then return end
    local court = clone(raw)
    validateBounds(record,court.bounds,"Grand Courtyard")
    assert(integer(court.z,-32,32),"Grand Courtyard needs a level")
    local courtyardSite
    for _,site in ipairs(record.sites) do
        if site.id==court.siteId then courtyardSite=site; break end
    end
    assert(courtyardSite,"Grand Courtyard needs a map site")
    local bounds=court.bounds
    assert(courtyardSite.x>=bounds.x and courtyardSite.y>=bounds.y
        and courtyardSite.x<bounds.x+bounds.w and courtyardSite.y<bounds.y+bounds.h,
        "Grand Courtyard site lies outside its floor")
    court.bounds,court.landingAreas=clone(bounds),{}
    local ids={}
    for _,landing in ipairs(raw.landingAreas or {}) do
        assert(nonempty(landing.id) and nonempty(landing.name) and not ids[landing.id],
            "Landing footprints require unique ids and names")
        local area=landing.bounds
        validateBounds(record,area,"Landing footprint "..landing.id)
        assert(area.x>=bounds.x and area.y>=bounds.y
            and area.x+area.w<=bounds.x+bounds.w and area.y+area.h<=bounds.y+bounds.h,
            "Landing footprint lies outside the Grand Courtyard")
        for _,other in ipairs(court.landingAreas) do
            local previous=other.bounds
            assert(area.x+area.w<=previous.x or previous.x+previous.w<=area.x
                or area.y+area.h<=previous.y or previous.y+previous.h<=area.y,
                "Grand Courtyard landing footprints overlap")
        end
        local value=clone(landing)
        value.bounds=clone(area)
        court.landingAreas[#court.landingAreas+1]=value
        ids[landing.id]=true
    end
    court.zoneId=record.id
    record.grandCourtyard=court
end

local function compileEncounters(record, encounters)
    local ids = {}
    for _, raw in ipairs(encounters or {}) do
        assert(type(raw) == "table" and nonempty(raw.id) and nonempty(raw.name)
            and not ids[raw.id], "Encounters require unique ids and names in " .. record.id)
        local bounds = raw.bounds
        local label = "Encounter " .. raw.id
        validateBounds(record,bounds,label)
        assert(integer(raw.minLevel,1,1000) and integer(raw.maxLevel,raw.minLevel,1000),
            label .. " needs an ordered level range")

        local encounter = clone(raw)
        encounter.regionId, encounter.zoneId = record.realmId, record.id
        encounter.zoneEncounter = encounter.id
        encounter.bounds, encounter.suggestedSpawns = clone(bounds), {}
        for _, point in ipairs(raw.suggestedSpawns or {}) do
            validatePoint(record,point,label .. " spawn")
            assert(point.x >= bounds.x and point.x < bounds.x+bounds.w
                and point.y >= bounds.y and point.y < bounds.y+bounds.h,
                label .. " spawn lies outside the encounter")
            encounter.suggestedSpawns[#encounter.suggestedSpawns+1] = clone(point)
        end
        ids[raw.id] = true
        record.encounters[#record.encounters+1] = encounter
    end
end

local function compileLayout(raw, assets)
    assert(type(raw) == "table" and nonempty(raw.id) and nonempty(raw.name), "Each survey requires an id and name")
    assert(integer(raw.width, 1, MAX_LOCAL_DIMENSION) and integer(raw.height, 1, MAX_LOCAL_DIMENSION),
        "Invalid dimensions for " .. raw.id)
    assert(type(raw.default) == "table", "Default terrain is required for " .. raw.id)
    validateGround(raw.default.ground, true)
    validatePoint(raw, raw.spawn, "Survey spawn")

    local record = clone(raw)
    record.realmId = raw.realmId or raw.id
    assert(nonempty(record.realmId), "Invalid realm id for " .. raw.id)
    record.minElevation, record.maxElevation = 0, 0
    record.layers, record.tiles, record.objects, record.default = nil, nil, nil, nil
    record.sites, record.encounters, record.spawn = {}, {}, clone(raw.spawn)
    local index = {record=record, default=clone(raw.default), objects={}, collisions={}}
    includeElevation(record, raw.default.z)
    index.layers, index.tiles = surfaceIndex(record, raw.layers, raw.tiles)
    compileObjects(index, raw.objects, assets)
    compileSites(record, raw.sites)
    compileGrandCourtyard(record, raw.grandCourtyard)
    compileEncounters(record, raw.encounters)
    return index
end

local function layerCovers(layer, x, y)
    return x >= layer.x and y >= layer.y and x < layer.x + layer.w and y < layer.y + layer.h
end

local function mergeSurface(target, source)
    if source then
        for _, field in ipairs(SURFACE_FIELDS) do
            local value = source[field]
            if value ~= nil then target[field] = value end
        end
    end
end

local function sourceSurface(index, x, y, requestedField)
    local key = chunkKey(chunkIndex(x), chunkIndex(y))
    local record = index.record
    local layers, cells = index.layers[key], index.tiles[key]
    local tile = cells and cells[y * record.width + x]
    if requestedField then
        if tile and tile[requestedField] ~= nil then return tile[requestedField] end
        if layers then
            for i=#layers,1,-1 do
                local layer = layers[i]
                if layer[requestedField] ~= nil and layerCovers(layer,x,y) then return layer[requestedField] end
            end
        end
        return index.default and index.default[requestedField]
    end
    local result = {x=x, y=y, z=0, regionId=record.realmId or record.id}
    if record.realmId then result.zoneId = record.id end
    mergeSurface(result, index.default)
    if layers then
        for _, layer in ipairs(layers) do
            if layerCovers(layer, x, y) then mergeSurface(result, layer) end
        end
    end
    mergeSurface(result, tile)
    return result.ground and result or nil
end

-- Placement masks use polygons in local tile coordinates; points on an edge are included.
local function inMask(points, x, y)
    if not points then return true end
    local contained, previous = false, points[#points]
    for _, current in ipairs(points) do
        local ax, ay, bx, by = previous.x, previous.y, current.x, current.y
        if (bx-ax)*(y-ay) == (by-ay)*(x-ax)
            and x>=math.min(ax,bx) and x<=math.max(ax,bx)
            and y>=math.min(ay,by) and y<=math.max(ay,by) then
            return true
        end
        if (ay > y) ~= (by > y) and x < (bx-ax)*(y-ay)/(by-ay)+ax then
            contained = not contained
        end
        previous = current
    end
    return contained
end

local function overlaps(a, b)
    local left, top = math.max(a.x,b.x), math.max(a.y,b.y)
    local right, bottom = math.min(a.right,b.right), math.min(a.bottom,b.bottom)
    if right < left or bottom < top then return false end
    if not a.mask and not b.mask then return true end
    for y=top,bottom do
        for x=left,right do
            if inMask(a.mask,x-a.x+1,y-a.y+1) and inMask(b.mask,x-b.x+1,y-b.y+1) then return true end
        end
    end
    return false
end

local function placementFits(mask, map)
    assert(type(mask) == "table" and #mask >= 3 and #mask <= 256, "A placement mask needs 3 to 256 points")
    for _, point in ipairs(mask) do
        validatePoint(map, point, "Placement mask point")
    end
    local area, last = 0, mask[#mask]
    for _, point in ipairs(mask) do
        area = area + (last.x * point.y - point.x * last.y)
        last = point
    end
    assert(area ~= 0, "Placement mask has no area")
end

local function shift(point, entry)
    local value = clone(point)
    value.x, value.y = point.x+entry.x-1, point.y+entry.y-1
    return value
end

local function compileGeography(data, indexes, assets, realm)
    assert(type(data) == "table" and data.version == 1, "Geography schema version 1 is required")
    assert(integer(data.width, 1, MAX_WORLD_DIMENSION) and integer(data.height, 1, MAX_WORLD_DIMENSION),
        "Invalid Avarenne map dimensions")
    local placements = data.placements or {}
    assert(type(placements) == "table", "Invalid canonical placements")
    assert(#placements > 0 or data.default or #(data.layers or {}) > 0 or #(data.tiles or {}) > 0,
        "Geography needs supplied terrain or canonical placements")

    local record = {
        id=realm and ("realm:" .. realm.id) or CANONICAL_ID,
        name=realm and realm.name or "Avarenne", width=data.width, height=data.height,
        minElevation=0, maxElevation=0, sites={}, labels={}, boundaries={},
        source=data.source, overviewZoom=data.overviewZoom,
        roads=data.roads, rivers=data.rivers, note=data.note, points=data.points,
        realmId=realm and realm.id, light=realm and realm.light, encounters={}, zoneLabels={}
    }
    local index = {record=record, placements={}, placementById={}, objects={}, collisions={}}
    if data.default then
        assert(type(data.default) == "table", "Invalid canonical default terrain")
        validateGround(data.default.ground, true)
        includeElevation(record, data.default.z)
        index.default = clone(data.default)
    end
    index.layers, index.tiles = surfaceIndex(record, data.layers, data.tiles)
    compileObjects(index, data.objects, assets)
    compileSites(record, data.sites)
    for _, label in ipairs(data.labels or {}) do
        validatePoint(record, label, "Canonical label")
        assert(nonempty(label.name or label.label or label.text), "A canonical label needs a name")
        local value = clone(label)
        value.label = label.label or label.name or label.text
        record.labels[#record.labels + 1] = value
    end

    local placed, used = {}, {}
    for _, raw in ipairs(placements) do
        validatePoint(record, raw, "Canonical placement")
        local localIndex = indexes[raw.region]
        assert(localIndex and not localIndex.placements and not used[raw.region],
            "Placement must name an existing local survey once")
        used[raw.region] = true
        local group = localIndex.record
        local entry = {index=localIndex, x=raw.x, y=raw.y,
            right=raw.x + group.width - 1, bottom=raw.y + group.height - 1, mask=raw.mask}
        assert(inside(record, entry.right, entry.bottom), "Placement exceeds " .. record.name .. " bounds for " .. group.id)
        if raw.mask then placementFits(raw.mask, group) end
        for _, other in ipairs(placed) do
            assert(not overlaps(entry, other), "Survey tiles must not overlap in " .. record.name)
        end
        placed[#placed + 1] = entry
        index.placementById[group.id] = entry
        includeElevation(record, group.minElevation)
        includeElevation(record, group.maxElevation)
        appendInBounds(index.placements, entry, entry.x, entry.y, entry.right, entry.bottom)

        local function translate(source)
            local value = shift(source,entry)
            value.sourceId = source.id
            value.id = group.id .. ":" .. source.id
            if source.siteId then value.siteId = group.id .. ":" .. source.siteId end
            return value
        end
        for _, site in ipairs(group.sites) do
            if inMask(entry.mask, site.x, site.y) then
                local value = translate(site)
                if realm then value.zoneId,value.zoneSite = group.id,site.id end
                record.sites[#record.sites + 1] = value
            end
        end
        if realm then
            for _, encounter in ipairs(group.encounters) do
                local value = clone(encounter)
                value.id = group.id .. ":" .. encounter.id
                value.bounds = shift(encounter.bounds,entry)
                value.suggestedSpawns = {}
                for _, spawn in ipairs(encounter.suggestedSpawns) do
                    value.suggestedSpawns[#value.suggestedSpawns+1] = shift(spawn,entry)
                end
                record.encounters[#record.encounters+1] = value
            end
            if group.grandCourtyard then
                local court = clone(group.grandCourtyard)
                court.siteId = group.id .. ":" .. court.siteId
                court.bounds = shift(court.bounds,entry)
                court.landingAreas = {}
                for _, landing in ipairs(group.grandCourtyard.landingAreas) do
                    local area = clone(landing)
                    area.bounds = shift(landing.bounds,entry)
                    court.landingAreas[#court.landingAreas+1] = area
                end
                record.grandCourtyard = court
            end
            local name = group.zoneName or group.name
            record.zoneLabels[#record.zoneLabels+1] = {
                id=group.id, zoneId=group.id, realmId=realm.id, name=name, zoneName=name, kind=group.zoneKind,
                x=entry.x+math.floor((group.width-1)/2), y=entry.y+math.floor((group.height-1)/2)
            }
        end
        for _, objects in pairs(localIndex.objects) do
            for _, object in ipairs(objects) do
                if inMask(entry.mask, object.x, object.y) then
                    local value = translate(object)
                    if object.footprint then
                        value.footprint = {}
                        for _, cell in ipairs(object.footprint) do
                            if inMask(entry.mask,cell.x,cell.y) then
                                value.footprint[#value.footprint+1] = {x=cell.x+entry.x-1,y=cell.y+entry.y-1}
                            end
                        end
                    end
                    addObject(index,value)
                end
            end
        end
        if raw.label then
            validatePoint(record, raw.label, "Canonical region label")
            record.labels[#record.labels + 1] = {
                id=group.id, x=raw.label.x, y=raw.label.y, name=group.name, label=group.name, text=group.name
            }
        end
    end
    for _, line in ipairs(data.boundaries or {}) do
        assert(type(line) == "table" and type(line.points) == "table" and #line.points >= 2,
            "A supplied boundary needs at least two points")
        for _, point in ipairs(line.points) do validatePoint(record, point, "Boundary point") end
        record.boundaries[#record.boundaries + 1] = line
    end
    if data.spawn then
        validatePoint(record, data.spawn, "World spawn")
        record.spawn = clone(data.spawn)
    elseif placed[1] then
        local first = placed[1]
        local localSpawn = first.index.record.spawn
        if not inMask(first.mask,localSpawn.x,localSpawn.y) then localSpawn = first.mask[1] end
        record.spawn = {x=first.x+localSpawn.x-1, y=first.y+localSpawn.y-1, zoom=localSpawn.zoom}
    else
        local point = (data.tiles or {})[1] or (data.layers or {})[1]
        record.spawn = point and {x=point.x,y=point.y}
            or {x=math.ceil(record.width/2),y=math.ceil(record.height/2)}
    end
    record.placedCount = #placed
    return index
end

local function applyCollision(index, tile)
    if not tile or tile.collisionOverride then return tile end
    local cells = index.collisions[chunkKey(chunkIndex(tile.x),chunkIndex(tile.y))]
    local flags = cells and cells[tile.y * index.record.width + tile.x]
    if flags then
        tile.blocked = tile.blocked or flags.blocked
        tile.cover = math.max(tile.cover or 0,flags.cover)
        tile.sight = tile.sight or flags.sight
    end
    return tile
end

local function placementAt(index, x, y)
    if not index.placements then return end
    local entries = index.placements[chunkKey(chunkIndex(x),chunkIndex(y))]
    if not entries then return end
    for _, entry in ipairs(entries) do
        local localX, localY = x-entry.x+1, y-entry.y+1
        if inside(entry.index.record,localX,localY) and inMask(entry.mask,localX,localY) then
            return entry,localX,localY
        end
    end
end

local function getSurface(index, x, y, requestedField)
    local entry, localX, localY = placementAt(index,x,y)
    local value
    if entry then value = sourceSurface(entry.index,localX,localY,requestedField)
    else value = sourceSurface(index,x,y,requestedField) end
    if requestedField then return value end
    if value then value.x,value.y = x,y end
    return applyCollision(index,value)
end

local function validateRealmLinks(realm, zones, origins)
    local byId = {}
    for _, zone in ipairs(zones) do byId[zone.id] = zone end
    for _, zone in ipairs(zones) do
        local used = {}
        for _, link in ipairs(zone.links or {}) do
            local label = "Zone link from " .. zone.id
            validatePoint(zone,link,label)
            local target = byId[link.to]
            assert(target and target ~= zone,label .. " must name another zone in " .. realm.name)
            assert(inside(target,link.targetX,link.targetY),label .. " lands outside " .. target.id)
            local sourceOrigin,targetOrigin = origins[zone.id],origins[target.id]
            local dx = sourceOrigin.x+link.x-targetOrigin.x-link.targetX
            local dy = sourceOrigin.y+link.y-targetOrigin.y-link.targetY
            assert(math.abs(dx)+math.abs(dy)==1, label .. " must align with an adjacent tile of " .. target.id)
            local edgeOK = (dx==-1 and link.x==zone.width and link.targetX==1)
                or (dx==1 and link.x==1 and link.targetX==target.width)
                or (dy==-1 and link.y==zone.height and link.targetY==1)
                or (dy==1 and link.y==1 and link.targetY==target.height)
            assert(edgeOK,label .. " must connect two facing edges")
            local key = link.x .. "," .. link.y .. "," .. target.id
            assert(not used[key],label .. " is duplicated")
            used[key] = true

            local reciprocal
            for _, back in ipairs(target.links or {}) do
                if back.to==zone.id and back.x==link.targetX and back.y==link.targetY
                    and back.targetX==link.x and back.targetY==link.y then reciprocal=true; break end
            end
            assert(reciprocal,label .. " has no reciprocal link from " .. target.id)
        end
    end

    local connected, queue = {[realm.id]=true}, {realm}
    local cursor = 1
    while queue[cursor] do
        for _, link in ipairs(queue[cursor].links or {}) do
            if not connected[link.to] then
                connected[link.to]=true
                queue[#queue+1]=byId[link.to]
            end
        end
        cursor=cursor+1
    end
    for _, zone in ipairs(zones) do
        assert(connected[zone.id],zone.id .. " is disconnected from " .. realm.id)
    end
end

local function compileRealm(realm, zones, indexes, assets)
    local origins, maxX, maxY = {}, 0, 0
    for _, zone in ipairs(zones) do
        local origin = zone.origin
        assert(type(origin)=="table" and integer(origin.x,1,MAX_WORLD_DIMENSION-zone.width+1)
            and integer(origin.y,1,MAX_WORLD_DIMENSION-zone.height+1),
            "Missing or invalid world origin for " .. zone.id)
        origins[zone.id]=origin
        maxX=math.max(maxX,origin.x+zone.width-1)
        maxY=math.max(maxY,origin.y+zone.height-1)
    end
    table.sort(zones,function(a,b)
        if a==realm then return b~=realm end
        if b==realm then return false end
        local originA,originB = origins[a.id],origins[b.id]
        if originA.x~=originB.x then return originA.x<originB.x end
        if originA.y~=originB.y then return originA.y<originB.y end
        return a.id<b.id
    end)
    validateRealmLinks(realm,zones,origins)
    local placements = {}
    for _, zone in ipairs(zones) do
        local origin = origins[zone.id]
        placements[#placements+1]={region=zone.id,x=origin.x,y=origin.y}
    end
    return compileGeography({
        version=1,width=maxX,height=maxY,placements=placements,
        note=realm.note,overviewZoom=realm.overviewZoom
    },indexes,assets,realm)
end

local function limit(value, default, ceiling)
    if value == nil then return default end
    assert(integer(value, 1, ceiling), "Invalid chunk capacity")
    return value
end

function WorldModel.new(layouts, options)
    options = options or {}
    local self = setmetatable({
        chunkSize=CHUNK_SIZE,
        levelHeight=LEVEL_HEIGHT,
        maxChunks=limit(options.maxChunks, 64, 128),
        maxVisibleChunks=limit(options.maxVisibleChunks, 64, 128),
        cacheCount=0, cacheClock=0, cache={}, indexes={}, ordered={}, zoneGroups={}, realmMaps={},
        assets=options.assets, transitionCache={}, groundBlocked={}
    }, WorldModel)

    for _, layout in pairs(layouts) do
        local index = compileLayout(layout, self.assets)
        local id = index.record.id
        assert(id ~= CANONICAL_ID and not self.indexes[id], "Survey ids must be unique")
        self.indexes[id] = index
        local realmId = index.record.realmId
        local zones = self.zoneGroups[realmId]
        if not zones then zones={}; self.zoneGroups[realmId]=zones end
        zones[#zones+1] = index.record
    end
    local known = {}
    for _, id in ipairs(REALM_ORDER) do
        known[id] = true
        local index = self.indexes[id]
        if index and index.record.realmId==id then self.ordered[#self.ordered+1]=index.record end
    end
    local extra = {}
    for id, index in pairs(self.indexes) do
        if not known[id] and index.record.realmId==id then extra[#extra+1]=id end
    end
    table.sort(extra)
    for _, id in ipairs(extra) do self.ordered[#self.ordered + 1] = self.indexes[id].record end
    for realmId,zones in pairs(self.zoneGroups) do
        local index = self.indexes[realmId]
        assert(index and index.record.realmId==realmId,"Missing root layout for " .. realmId)
        if #zones>1 then
            local composed = compileRealm(index.record,zones,self.indexes,self.assets)
            assert(not self.indexes[composed.record.id],"Duplicate composite map id")
            self.indexes[composed.record.id]=composed
            self.realmMaps[realmId]=composed.record
        else
            self.realmMaps[realmId]=index.record
        end
    end

    if options.geography ~= nil then
        local ok, geography = pcall(compileGeography, options.geography, self.indexes, self.assets)
        if ok then
            self.indexes[CANONICAL_ID] = geography
        else
            self.geographyError = (tostring(geography):gsub("^.-:%d+: ", ""))
        end
    end
    return self
end

function WorldModel:regions()
    return self.ordered
end

function WorldModel:region(id)
    local index = self.indexes[id]
    return index and index.record
end

function WorldModel:zones(realmId)
    return self.zoneGroups[realmId] or {}
end

function WorldModel:realmMap(realmId)
    return self.realmMaps[realmId]
end

function WorldModel:zoneAt(mapId, x, y)
    local index = self.indexes[mapId]
    if not index or type(x)~="number" or type(y)~="number" then return end
    local tileX,tileY = math.floor(x+0.5),math.floor(y+0.5)
    local record = index.record
    if not inside(record,tileX,tileY) then return end
    if index.placements then
        local entry,localX,localY = placementAt(index,tileX,tileY)
        if entry then return entry.index.record,localX,localY end
    elseif record.realmId then
        return record,tileX,tileY
    end
end

function WorldModel:zonePosition(mapId, zoneId, x, y)
    local index = self.indexes[mapId]
    if not index then return end
    if mapId==zoneId and inside(index.record,x,y) then return x,y end
    local entry = index.placementById and index.placementById[zoneId]
    if entry and inside(entry.index.record,x,y) and inMask(entry.mask,x,y) then
        return entry.x+x-1,entry.y+y-1
    end
end

function WorldModel:sites(id)
    local record = self:region(id)
    return record and record.sites or {}
end

function WorldModel:encounters(id)
    local record = self:region(id)
    return record and record.encounters or {}
end

function WorldModel:encounterAt(id, x, y)
    local map = self:region(id)
    if not map or not inside(map,x,y) then return end
    for _, encounter in ipairs(map.encounters or {}) do
        if layerCovers(encounter.bounds,x,y) then return encounter end
    end
end

function WorldModel:linkAt(id, x, y, targetId)
    local record = self:region(id)
    for _, link in ipairs(record and record.links or {}) do
        if link.x==x and link.y==y and (not targetId or link.to==targetId) then return link end
    end
end

function WorldModel:canonicalMap()
    return self:region(CANONICAL_ID)
end

function WorldModel:geographyIssue()
    return self.geographyError
end

function WorldModel:project(x, y, z)
    return (x-y)*HALF_WIDTH, -(x+y)*HALF_HEIGHT + (z or 0)*LEVEL_HEIGHT
end

function WorldModel:unproject(px, py, z)
    local difference = px / HALF_WIDTH
    local sum = ((z or 0)*LEVEL_HEIGHT-py) / HALF_HEIGHT
    return (sum+difference)/2, (sum-difference)/2
end

local function adjacentField(index, tile, offset, key)
    local x, y = tile.x+offset.x, tile.y+offset.y
    if inside(index.record,x,y) then return getSurface(index,x,y,key) end
end

local function addCornerCandidate(choices, ordered, adjacent, base, bits, weight)
    if not adjacent or adjacent == base then return end
    local candidate = choices[adjacent]
    if not candidate then
        candidate = {role=adjacent,bits=0,weight=0,priority=#ordered+1}
        choices[adjacent] = candidate
        ordered[#ordered+1] = candidate
    end
    candidate.weight = candidate.weight + weight
    for _, bit in ipairs(bits) do
        if math.floor(candidate.bits/bit)%2 == 0 then candidate.bits = candidate.bits + bit end
    end
end

function WorldModel:transition(index, tile)
    local assets = self.assets
    if tile.transition or not assets or not (assets.transition or assets.cornerTransition) then return end
    local cardinal = {}
    for i, direction in ipairs(DIRECTIONS) do
        cardinal[i] = adjacentField(index,tile,direction,"ground")
    end
    if assets.cornerTransition then
        local choices, ordered = {}, {}
        for i, direction in ipairs(DIRECTIONS) do
            addCornerCandidate(choices,ordered,cardinal[i],tile.ground,direction.bits,2)
        end
        for _, direction in ipairs(DIAGONALS) do
            local adjacent = adjacentField(index,tile,direction,"ground")
            addCornerCandidate(choices,ordered,adjacent,tile.ground,direction.bits,1)
        end
        table.sort(ordered,function(a,b)
            if a.weight == b.weight then return a.priority < b.priority end
            return a.weight > b.weight
        end)
        for _, overlay in ipairs(ordered) do
            -- A fully enclosed authored tile keeps its base art.
            if overlay.bits < 15 then
                local key = tile.ground .. "|" .. overlay.role .. "|" .. overlay.bits
                local id = self.transitionCache[key]
                if id == nil then
                    local meta = assets:cornerTransition(tile.ground,overlay.role,overlay.bits)
                    id = meta and meta.id or false
                    self.transitionCache[key] = id
                end
                if id then tile.transition = id; return end
            end
        end
    end
    if not assets.transition then return end
    for i, direction in ipairs(DIRECTIONS) do
        local adjacent = cardinal[i]
        if adjacent and adjacent ~= tile.ground then
            local key = tile.ground .. "|" .. adjacent .. "|" .. direction.name
            local id = self.transitionCache[key]
            if id == nil then
                local meta = assets:transition(tile.ground,adjacent,direction.name)
                id = meta and meta.id or false
                self.transitionCache[key] = id
            end
            if id then tile.transition = id; return end
        end
    end
end

function WorldModel:surfaceEdges(index, tile)
    local east = adjacentField(index,tile,DIRECTIONS[3],"z") or 0
    local south = adjacentField(index,tile,DIRECTIONS[4],"z") or 0
    tile.eastRise = math.max(0,(tile.z-east)*LEVEL_HEIGHT)
    tile.southRise = math.max(0,(tile.z-south)*LEVEL_HEIGHT)
    if tile.blocked ~= nil or not self.assets or not self.assets.resolve then return end
    local blocked = self.groundBlocked[tile.ground]
    if blocked == nil then
        local metadata = self.assets:resolve(tile.ground,true)
        blocked = metadata and metadata.walkable == false or false
        self.groundBlocked[tile.ground] = blocked
    end
    if blocked then tile.blocked = true end
end

function WorldModel:evict()
    local earliest, earliestKey
    for key, entry in pairs(self.cache) do
        if not earliest or entry.used < earliest.used then
            earliest, earliestKey = entry, key
        end
    end
    self.cache[earliestKey] = nil
    self.cacheCount = self.cacheCount - 1
end

function WorldModel:chunk(id, cx, cy)
    local index = self.indexes[id]
    if not index or not integer(cx, 0, chunkIndex(index.record.width))
        or not integer(cy, 0, chunkIndex(index.record.height)) then return nil end
    self.cacheClock = self.cacheClock + 1
    local key = id .. ":" .. chunkKey(cx, cy)
    local found = self.cache[key]
    if found then
        found.used = self.cacheClock
        return found.chunk
    end

    local x0, y0 = cx*CHUNK_SIZE+1, cy*CHUNK_SIZE+1
    local width = math.min(CHUNK_SIZE, index.record.width-x0+1)
    local height = math.min(CHUNK_SIZE, index.record.height-y0+1)
    local chunk = {regionId=id, x=x0, y=y0, cx=cx, cy=cy, width=width, height=height, tiles={}, objects={}}
    for row=1,height do
        local cells = {}
        chunk.tiles[row] = cells
        for column=1,width do
            local tile = getSurface(index, x0+column-1, y0+row-1)
            if tile then
                self:transition(index, tile)
                self:surfaceEdges(index, tile)
                cells[column] = tile
            end
        end
    end
    for _, source in ipairs(index.objects[chunkKey(cx, cy)] or {}) do
        local object = clone(source)
        local floor = chunk.tiles[object.y-y0+1][object.x-x0+1]
        object.surfaceZ = (floor and floor.z) or 0
        object.z = object.z or object.surfaceZ
        object.collisionFlags = nil
        chunk.objects[#chunk.objects + 1] = object
    end
    if self.cacheCount >= self.maxChunks then self:evict() end
    self.cache[key] = {chunk=chunk, used=self.cacheClock}
    self.cacheCount = self.cacheCount + 1
    return chunk
end

function WorldModel:tile(id, x, y)
    local record = self:region(id)
    if not record or not inside(record, x, y) then return nil end
    local chunk = self:chunk(id, chunkIndex(x), chunkIndex(y))
    return chunk.tiles[y-chunk.y+1][x-chunk.x+1]
end

function WorldModel:visible(id, minX, minY, maxX, maxY)
    local map = self:region(id)
    if not map then return {} end
    local left, right = math.max(1, math.floor(minX)), math.min(map.width, math.ceil(maxX))
    local top, bottom = math.max(1, math.floor(minY)), math.min(map.height, math.ceil(maxY))
    if right < left or bottom < top then return {} end

    left, top, right, bottom = chunkIndex(left), chunkIndex(top), chunkIndex(right), chunkIndex(bottom)
    local centerX, centerY = (left+right)/2, (top+bottom)/2
    while (right-left+1)*(bottom-top+1) > self.maxVisibleChunks do
        if right-left >= bottom-top and right > left then
            if right-centerX >= centerX-left then right=right-1 else left=left+1 end
        else
            if bottom-centerY >= centerY-top then bottom=bottom-1 else top=top+1 end
        end
    end

    local chunks = {}
    for cy=top,bottom do
        for cx=left,right do
            chunks[#chunks + 1] = self:chunk(id,cx,cy)
        end
    end
    return chunks
end

function WorldModel:release()
    self.cache, self.transitionCache, self.groundBlocked = {}, {}, {}
    self.cacheCount, self.cacheClock = 0, 0
end
