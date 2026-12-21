AW = AW or {}

local Render = {}
Render.__index = Render
AW.Render = Render

local HALF_WIDTH, HALF_HEIGHT = 64, 32
local MIN_ZOOM, MAX_ZOOM = 0.004, 2.5
local TILE, OBJECT = 1, 2
local DEFAULT_LIGHT = {250, 246, 237, dx = 0.75, dy = -0.42, shadow = 58}
local realmLights = {
    crownreach = {252, 246, 233, dx = 0.8, dy = -0.45, shadow = 61},
    caldrathpeaks = {243, 241, 248, dx = 0.72, dy = -0.47, shadow = 68},
    frostveil = {232, 241, 254, dx = 0.65, dy = -0.42, shadow = 54},
    thornwood = {237, 246, 231, dx = 0.60, dy = -0.38, shadow = 70},
    stormreachcoast = {232, 245, 249, dx = 0.82, dy = -0.38, shadow = 55},
    sunfields = {255, 248, 225, dx = 0.87, dy = -0.45, shadow = 57},
    ashenmarches = {250, 234, 219, dx = 0.67, dy = -0.44, shadow = 67}
}
local realmWalls = {
    caldrath_peaks = "granite_cliff", frostveil = "frost_cliff",
    stormreach_coast = "sandstone_wall", ashen_marches = "volcanic_cliff"
}
local GRID = {206, 219, 212, 102}
local BLOCKED = {241, 126, 116, 230}
local COVER = {238, 195, 119, 215}
local SIGHT = {186, 159, 233, 230}
local ENCOUNTER = {238, 155, 130, 221}
local OVERVIEW_SITES = {capital = true, city = true, port = true, settlement = true, village = true}

local function clamp(value, lower, upper)
    return math.min(upper, math.max(lower, value))
end

local function art(item)
    return item.art or item.role or item.asset
end

local function lightFor(region)
    if type(region) == "string" then return realmLights[region:lower():gsub("[^%a]", "")] or DEFAULT_LIGHT end
    return DEFAULT_LIGHT
end

local function depthOrder(a, b)
    if a.depth ~= b.depth then return a.depth < b.depth end
    if a.z ~= b.z then return a.z < b.z end
    if a.kind ~= b.kind then return a.kind < b.kind end
    if a.x ~= b.x then return a.x < b.x end
    if a.y ~= b.y then return a.y < b.y end
    if a.id ~= b.id then return a.id < b.id end
    return a.order < b.order
end

local function depthOf(object, meta)
    local depth = object.x + object.y
    local footprint = object.footprint
    if type(footprint) == "table" and #footprint > 0 then
        for _, cell in ipairs(footprint) do depth = math.max(depth, cell.x + cell.y) end
        return depth
    end
    footprint = footprint or (meta and meta.footprint)
    if type(footprint) ~= "table" then return depth end
    if footprint.cells then
        for _, cell in ipairs(footprint.cells) do
            depth = math.max(depth, object.x + object.y + (cell.x or cell[1] or 0) + (cell.y or cell[2] or 0))
        end
        return depth
    end
    local frontX = (footprint.offsetX or 0) + (footprint.width or 1) - 1
    local frontY = (footprint.offsetY or 0) + (footprint.height or 1) - 1
    return depth + math.max(0, frontX + frontY)
end

function Render.new(assets, model)
    return setmetatable({
        assets = assets,
        model = model,
        zoom = 1,
        cameraX = 0,
        cameraY = 0,
        queue = {},
        spare = {},
        labelHits = {},
        stats = {chunks = 0, tiles = 0, objects = 0, shadows = 0, overview = false},
        lightCache = {}
    }, Render)
end

function Render:viewport()
    return self.left or 0, self.bottom or 0, self.width or WIDTH, self.height or HEIGHT
end

function Render:setViewport(width, height, left, bottom)
    self.width, self.height, self.left, self.bottom = width, height, left, bottom
end

function Render:center()
    local left, bottom, width, height = self:viewport()
    return left + width / 2, bottom + height / 2
end

function Render:intersects(left, bottom, width, height)
    local viewX, viewY, viewWidth, viewHeight = self:viewport()
    return left < viewX + viewWidth and bottom < viewY + viewHeight
       and left + width > viewX and bottom + height > viewY
end

function Render:focus(x, y, z, immediate)
    self.targetX, self.targetY = self.model:project(x, y, z or 0)
    if immediate then self.cameraX, self.cameraY = self.targetX, self.targetY end
end

function Render:update(dt)
    if self.targetX == nil then return end
    local blend = 1 - math.exp(-10 * clamp(dt or 0, 0, 0.12))
    self.cameraX = self.cameraX + (self.targetX - self.cameraX) * blend
    self.cameraY = self.cameraY + (self.targetY - self.cameraY) * blend
end

function Render:projectedToScreen(x, y)
    local cx, cy = self:center()
    return cx + (x - self.cameraX) * self.zoom, cy + (y - self.cameraY) * self.zoom
end

function Render:screenToProjected(x, y)
    local cx, cy = self:center()
    return self.cameraX + (x - cx) / self.zoom, self.cameraY + (y - cy) / self.zoom
end

function Render:worldToScreen(x, y, z)
    return self:projectedToScreen(self.model:project(x, y, z or 0))
end

function Render:setZoom(zoom)
    if type(zoom) == "number" and zoom > 0 then self.zoom = clamp(zoom, MIN_ZOOM, MAX_ZOOM) end
end

function Render:zoomAt(factor, screenX, screenY)
    if type(factor) ~= "number" or factor <= 0 then return end
    local cx, cy = self:center()
    screenX, screenY = screenX or cx, screenY or cy
    local fixedX, fixedY = self:screenToProjected(screenX, screenY)
    self:setZoom(self.zoom * factor)
    self.cameraX = fixedX - (screenX - cx) / self.zoom
    self.cameraY = fixedY - (screenY - cy) / self.zoom
    self.targetX, self.targetY = nil, nil
end

function Render:pan(dx, dy)
    self.cameraX, self.cameraY = self.cameraX - dx / self.zoom, self.cameraY - dy / self.zoom
    self.targetX, self.targetY = nil, nil
end

function Render:fit(map, padding)
    local _, _, width, height = self:viewport()
    padding = clamp(padding or 52, 0, math.min(width, height) / 3)
    local maxZ, minZ = map.maxElevation or 0, map.minElevation or 0
    local x1 = self.model:project(1, map.height, 0)
    local x2 = self.model:project(map.width, 1, 0)
    local _, top = self.model:project(1, 1, maxZ)
    local _, bottom = self.model:project(map.width, map.height, minZ)
    self.cameraX, self.cameraY = (x1 + x2) / 2, (top + bottom) / 2
    local fit = math.min((width - padding * 2) / (x2 - x1 + 2 * HALF_WIDTH),
                         (height - padding * 2) / (top - bottom + 2 * HALF_HEIGHT))
    if map.overviewZoom then fit = math.min(fit, map.overviewZoom) end
    self:setZoom(fit)
    self.targetX, self.targetY = nil, nil
end

function Render:artMargin()
    if self.marginX then return self.marginX, self.marginY end
    local maxX, maxY = 244, 292
    for _, meta in ipairs(self.assets.records or {}) do
        local width, height = meta.worldWidth or (meta.width or 0) / 4, meta.worldHeight or (meta.height or 0) / 4
        local anchorX, anchorY = meta.anchorX or 0.5, meta.anchorY or 0
        local rise = math.abs(meta.elevation or 0) * (self.model.levelHeight or 16)
        maxX = math.max(maxX, width * math.max(math.abs(anchorX), math.abs(1 - anchorX)) + math.abs(meta.offsetX or 0))
        maxY = math.max(maxY, height * math.max(math.abs(anchorY), math.abs(1 - anchorY)) + math.abs(meta.offsetY or 0) + rise)
    end
    self.marginX, self.marginY = maxX, maxY
    return maxX, maxY
end

function Render:visibleBounds(map)
    local left, bottom, width, height = self:viewport()
    local x1, y1 = self:screenToProjected(left, bottom)
    local x2, y2 = self:screenToProjected(left + width, bottom + height)
    local marginX, marginY = self:artMargin()
    local minX, minY, maxX, maxY = math.huge, math.huge, -math.huge, -math.huge
    for _, sx in ipairs({x1 - marginX, x2 + marginX}) do
        for _, sy in ipairs({y1 - marginY, y2 + marginY}) do
            for _, z in ipairs({map.minElevation or 0, map.maxElevation or 0}) do
                local x, y = self.model:unproject(sx, sy, z)
                minX, maxX = math.min(minX, x), math.max(maxX, x)
                minY, maxY = math.min(minY, y), math.max(maxY, y)
            end
        end
    end
    return math.max(1, math.floor(minX)), math.max(1, math.floor(minY)),
           math.min(map.width, math.ceil(maxX)), math.min(map.height, math.ceil(maxY))
end

function Render:requiresOverview(minX, minY, maxX, maxY)
    local size, limit = self.model.chunkSize, self.model.maxVisibleChunks
    if not size or not limit or minX > maxX or minY > maxY then return false end
    local columns = math.floor((maxX - 1) / size) - math.floor((minX - 1) / size) + 1
    local rows = math.floor((maxY - 1) / size) - math.floor((minY - 1) / size) + 1
    return columns * rows > limit
end

function Render:pick(map, sx, sy)
    local px, py = self:screenToProjected(sx, sy)
    local picked, pickedDepth
    for z = map.minElevation or 0, map.maxElevation or 0 do
        local x, y = self.model:unproject(px, py, z)
        local tile = self.model:tile(map.id, math.floor(x + 0.5), math.floor(y + 0.5))
        if tile and (tile.z or 0) == z then
            local depth = tile.x + tile.y
            if not picked or depth > pickedDepth or (depth == pickedDepth and z > (picked.z or 0)) then
                picked, pickedDepth = tile, depth
            end
        end
    end
    return picked
end

function Render:bounds(meta, sx, sy, tile)
    local width = tile and HALF_WIDTH * 2 or meta.worldWidth or (meta.width or 0) / 4
    local height = tile and HALF_HEIGHT * 2 or meta.worldHeight or (meta.height or 0) / 4
    width, height = width * self.zoom, height * self.zoom
    local x = sx + (meta.offsetX or 0) * self.zoom
    local y = sy + (meta.offsetY or 0) * self.zoom
    return x - width * (meta.anchorX or 0.5), y - height * (meta.anchorY or (tile and 0.5 or 0)), width, height
end

function Render:enqueue(kind, data, reference, meta, z, depth, sx, sy)
    local index = #self.queue + 1
    local item = table.remove(self.spare) or {}
    item.kind, item.data, item.reference, item.meta = kind, data, reference, meta
    item.x, item.y, item.z, item.depth = data.x, data.y, z, depth
    item.sx, item.sy, item.id, item.order = sx, sy, tostring(data.id or reference or ""), index
    self.queue[index] = item
    return item
end

function Render:collectTile(tile, options)
    local sx, sy = self:worldToScreen(tile.x, tile.y, tile.z or 0)
    local w, h = HALF_WIDTH * self.zoom, HALF_HEIGHT * self.zoom
    local reference = tile.transition or tile.ground or art(tile)
    local meta = reference and self.assets:resolve(reference)
    local overlay, overlayMeta
    if tile.transition and meta and (meta.overlay or meta.face) then
        overlay, overlayMeta = reference, meta
        reference, meta = tile.ground, tile.ground and self.assets:resolve(tile.ground)
    elseif not meta and tile.ground and tile.ground ~= reference then
        reference, meta = tile.ground, self.assets:resolve(tile.ground)
    end
    if meta and not self:intersects(self:bounds(meta, sx, sy, not meta.face)) then meta = nil end
    if overlayMeta and not self:intersects(self:bounds(overlayMeta, sx, sy, not overlayMeta.face)) then overlayMeta = nil end
    local east, south = tile.eastRise or 0, tile.southRise or 0
    local raised, frontsVisible
    if east > 0 or south > 0 then
        local gap = math.max(east, south) * self.zoom
        frontsVisible = self:intersects(sx - w, sy - h - gap, w * 2, h + gap)
        if frontsVisible and east == south and self.assets.elevated then
            raised = self.assets:elevated(tile.ground, east)
        end
    end
    local showOverlay = self:intersects(sx - w, sy - h, w * 2, h * 2)
        and (options.grid or (options.collision and (tile.blocked or tile.sight or (tile.cover or 0) > 0)))
    if meta or overlayMeta or showOverlay or frontsVisible then
        local item = self:enqueue(TILE, tile, reference, meta, tile.z or 0, tile.x + tile.y, sx, sy)
        item.overlay, item.overlayMeta = overlay, overlayMeta
        item.raised, item.frontsVisible = raised, frontsVisible
    end
end

function Render:collectObject(object, options)
    local reference = art(object)
    local meta = reference and self.assets:resolve(reference)
    local z = (object.z or 0) + (meta and meta.elevation or 0)
    local sx, sy = self:worldToScreen(object.x, object.y, z)
    local visible = false
    if meta then
        if (meta.worldWidth or meta.width) and (meta.worldHeight or meta.height) then
            local left, bottom, width, height = self:bounds(meta, sx, sy)
            local minor = type(reference) == "string" and reference:match("^prop%.")
                and not object.siteId and not object.label
            visible = self:intersects(left, bottom, width, height)
                and (not minor or self.zoom >= 0.15 or width >= 5 or height >= 7)
        else
            local margin = 240 * self.zoom
            visible = self:intersects(sx - margin, sy - margin, margin * 2, margin * 2)
        end
    end
    local label = options.regions and object.label and self:intersects(sx - 60, sy - 16, 120, 32)
    if visible or label then
        self:enqueue(OBJECT, object, reference, visible and meta or nil, z, depthOf(object, meta), sx, sy)
    end
end

function Render:itemLight(item, map, override)
    if override then return override end
    local region = item.data.regionId or map.id
    if region == map.id and map.light then return map.light end
    local light = self.lightCache[region]
    if not light then
        local source = self.model:region(region)
        light = (source and source.light) or lightFor(region)
        self.lightCache[region] = light
    end
    return light
end

function Render:drawWallSegment(meta, axis, x, y, rise, light)
    local width, height = meta.worldWidth, meta.worldHeight
    local nativeRise = meta.rise
    if not width or not height or not nativeRise then return end
    local slope = axis == "NW_SE" and -HALF_HEIGHT or HALF_HEIGHT
    local zoom = self.zoom
    local bottom = y + math.min(slope, 0) * zoom - rise * zoom
    if not self:intersects(x, bottom, width * zoom, (rise + HALF_HEIGHT) * zoom) then return end
    local edge = meta.topLeftEdgeWorld
    local edgeX, edgeY = meta.edgeX or (edge and (edge.x or edge[1])) or 0,
                        meta.edgeY or (edge and (edge.y or edge[2])) or (slope > 0 and HALF_HEIGHT or 0)
    local full = nativeRise == rise
    if not full and (not mesh or not vec2 or not color) then return end
    local image = self.assets:texture(meta.path or meta.id)
    if not image then return end
    local r, g, b = light[1] or 255, light[2] or 255, light[3] or 255
    if full then
        tint(r, g, b, 255)
        sprite(image, x - edgeX * zoom, y - (height - edgeY) * zoom, width * zoom, height * zoom)
        return
    end
    local wall = self.wallMesh or mesh()
    self.wallMesh = wall
    local right, rightY = x + width * zoom, y + slope * zoom
    local drop = rise * zoom
    local u = edgeX / width
    local leftV, rightV = 1 - edgeY / height, 1 - (edgeY - slope) / height
    local dropV = rise / height
    wall.texture = image
    wall.vertices = {
        vec2(x, y), vec2(x, y - drop), vec2(right, rightY),
        vec2(right, rightY), vec2(x, y - drop), vec2(right, rightY - drop)
    }
    wall.texCoords = {
        vec2(u, leftV), vec2(u, leftV - dropV), vec2(1, rightV),
        vec2(1, rightV), vec2(u, leftV - dropV), vec2(1, rightV - dropV)
    }
    wall:setColors(color(r, g, b, 255))
    noTint()
    wall:draw()
    wall.texture = nil
end

function Render:drawWallFront(material, axis, x, y, gap, light)
    if gap <= 0 then return end
    local remaining = gap
    while remaining > 0 do
        local native = remaining >= 64 and 64 or 32
        local face = self.assets:wallFace(material, axis, native)
        if not face then break end
        local height = math.min(remaining, native)
        self:drawWallSegment(face, axis, x, y - (gap - remaining) * self.zoom, height, light)
        remaining = remaining - height
    end
end

function Render:drawFronts(item, light, map)
    if not item.frontsVisible then return false end
    local tile, raised = item.data, item.raised
    if raised then
        local image = self.assets:texture(raised.path or raised.id)
        if image then
            local left, bottom, width, height = self:bounds(raised, item.sx, item.sy)
            tint(light[1] or 255, light[2] or 255, light[3] or 255, 255)
            sprite(image, left, bottom, width, height)
            return true
        end
    end
    if self.assets.wallFace then
        local material = raised and raised.sideMaterial
        if not material and self.assets.sideMaterial then material = self.assets:sideMaterial(tile.ground) end
        material = material or realmWalls[tile.regionId or map.id] or "earth_bank"
        local sx, sy = item.sx, item.sy
        self:drawWallFront(material, "NW_SE", sx - HALF_WIDTH * self.zoom, sy, tile.southRise or 0, light)
        self:drawWallFront(material, "NE_SW", sx, sy - HALF_HEIGHT * self.zoom, tile.eastRise or 0, light)
    end
    return false
end

function Render:drawShadow(image, item, meta, width, height, light)
    if not item.data.shadow and (item.data.shadow == false or height < 10 or height < 30 * self.zoom) then return end
    local groundX, groundY = item.sx, item.sy
    local surfaceZ = item.data.surfaceZ or item.data.z or 0
    if surfaceZ ~= item.z then groundX, groundY = self:worldToScreen(item.x, item.y, surfaceZ) end
    local anchorX = groundX + (meta.offsetX or 0) * self.zoom
    local anchorY = groundY + (meta.offsetY or 0) * self.zoom
    local spread = math.min(height * 0.30, 85 * self.zoom)
    local w, h = width * 0.94, math.min(height * 0.34, 70 * self.zoom)
    local left = anchorX - w * (meta.anchorX or 0.5) + spread * (light.dx or DEFAULT_LIGHT.dx)
    local bottom = anchorY - h * 0.34 + spread * (light.dy or DEFAULT_LIGHT.dy)
    if not self:intersects(left, bottom, w, h) then return end
    tint(14, 23, 28, light.shadow or DEFAULT_LIGHT.shadow)
    sprite(image, left, bottom, w, h)
    self.stats.shadows = self.stats.shadows + 1
end

function Render:drawItem(item, map, options)
    if not item.meta and not item.overlayMeta and not item.frontsVisible then return end
    local reference, tile = item.reference, item.kind == TILE
    local light = self:itemLight(item, map, options.light)
    local drawn = tile and self:drawFronts(item, light, map)
    if item.meta and (not drawn or reference ~= item.data.ground) then
        local image, updated = self.assets:texture(reference)
        if not image and tile and item.data.ground and item.data.ground ~= reference then
            image, updated = self.assets:texture(item.data.ground)
        end
        if image then
            local meta = updated or item.meta
            local left, bottom, width, height = self:bounds(meta, item.sx, item.sy, tile and not meta.face)
            if self:intersects(left, bottom, width, height) then
                if not tile and not meta.face and options.shadows ~= false then
                    self:drawShadow(image, item, meta, width, height, light)
                end
                tint(light[1] or 255, light[2] or 255, light[3] or 255, 255)
                sprite(image, left, bottom, width, height)
                drawn = true
            end
        end
    end
    if item.overlayMeta then
        local image, updated = self.assets:texture(item.overlay)
        if image then
            local meta = updated or item.overlayMeta
            local left, bottom, width, height = self:bounds(meta, item.sx, item.sy, not meta.face)
            tint(light[1] or 255, light[2] or 255, light[3] or 255, 255)
            sprite(image, left, bottom, width, height)
            drawn = true
        end
    end
    if drawn then
        local stat = tile and "tiles" or "objects"
        self.stats[stat] = self.stats[stat] + 1
    end
end

function Render:drawTileOverlay(item, options)
    local tile = item.data
    local collision
    if options.collision then
        if tile.sight then collision = SIGHT
        elseif tile.blocked then collision = BLOCKED
        elseif (tile.cover or 0) > 0 then collision = COVER end
    end
    local color = collision or (options.grid and GRID)
    if not color then return end
    local sx, sy = item.sx, item.sy
    local w, h = self.zoom * (HALF_WIDTH - 2), self.zoom * (HALF_HEIGHT - 1)
    stroke(color[1], color[2], color[3], color[4])
    strokeWidth(collision and 1.4 or 0.65)
    line(sx - w, sy, sx, sy + h)
    line(sx, sy + h, sx + w, sy)
    line(sx + w, sy, sx, sy - h)
    line(sx, sy - h, sx - w, sy)
    if collision then
        line(sx - w * 0.24, sy - h * 0.25, sx + w * 0.24, sy + h * 0.25)
        line(sx - w * 0.24, sy + h * 0.25, sx + w * 0.24, sy - h * 0.25)
    end
end

function Render:overlayLine(x1, y1, x2, y2)
    if self:intersects(math.min(x1, x2) - 1, math.min(y1, y2) - 1,
                       math.abs(x1 - x2) + 2, math.abs(y1 - y2) + 2) then
        line(x1, y1, x2, y2)
    end
end

function Render:drawGridBounds(bounds, z)
    local left, top = bounds.x - 0.5, bounds.y - 0.5
    local right, bottom = left + bounds.w, top + bounds.h
    local x1, y1 = self:worldToScreen(left, top, z)
    local x2, y2 = self:worldToScreen(right, top, z)
    local x3, y3 = self:worldToScreen(right, bottom, z)
    local x4, y4 = self:worldToScreen(left, bottom, z)
    self:overlayLine(x1, y1, x2, y2)
    self:overlayLine(x2, y2, x3, y3)
    self:overlayLine(x3, y3, x4, y4)
    self:overlayLine(x4, y4, x1, y1)
end

function Render:drawBoundaries(map)
    stroke(246, 199, 117, 180)
    strokeWidth(1.4)
    for _, boundary in ipairs(map.boundaries or {}) do
        local points = boundary.points or boundary
        for index = 2, #points do
            local previous, point = points[index - 1], points[index]
            local x1, y1 = self:worldToScreen(previous.x, previous.y, previous.z or 0)
            local x2, y2 = self:worldToScreen(point.x, point.y, point.z or 0)
            self:overlayLine(x1, y1, x2, y2)
        end
    end
end

function Render:label(name, data, x, y, large)
    fontSize(large and 15 or 11)
    local width = textSize(name) + (large and 18 or 12)
    local height = large and 23 or 17
    local left, bottom = x - width / 2, y + 6
    if not self:intersects(left, bottom, width, height) then return end
    for _, previous in ipairs(self.labelHits) do
        if left < previous.left + previous.width + 4 and left + width + 4 > previous.left
            and bottom < previous.bottom + previous.height + 3 and bottom + height + 3 > previous.bottom then
            return
        end
    end
    fill(20, 24, 27, large and 232 or 207)
    rect(left, bottom, width, height)
    if large then fill(253, 212, 149) else fill(246, 239, 220) end
    text(name, x, bottom + height / 2)
    self.labelHits[#self.labelHits + 1] = {data = data, left = left, bottom = bottom, width = width, height = height}
end

function Render:labelPosition(map, point, marginY)
    local x, y = self:worldToScreen(point.x, point.y, point.z or 0)
    if not self:intersects(x - 120, y - 24 - marginY, 240, 48 + marginY * 2) then return end
    if point.z ~= nil or self.stats.overview then return x, y end
    local tile = self.model:tile(map.id, point.x, point.y)
    return self:worldToScreen(point.x, point.y, (tile and tile.z) or 0)
end

function Render:drawZoneNames(map)
    noTint()
    noStroke()
    local marginY = math.max(math.abs(map.minElevation or 0), math.abs(map.maxElevation or 0))
        * (self.model.levelHeight or 16) * self.zoom
    for _, zone in ipairs(map.zoneLabels or {}) do
        local x, y = self:labelPosition(map, zone, marginY)
        if x then self:label(zone.name, {zoneId = zone.zoneId or zone.id}, x, y, true) end
    end
end

function Render:drawEncounterBounds(map)
    stroke(ENCOUNTER[1], ENCOUNTER[2], ENCOUNTER[3], ENCOUNTER[4])
    strokeWidth(1.6)
    for _, encounter in ipairs(map.encounters or {}) do
        self:drawGridBounds(encounter.bounds, encounter.z or 0)
    end
end

function Render:drawLandingFootprints(courtyard)
    local z = courtyard.z or 0
    stroke(227, 201, 148, 157)
    strokeWidth(0.95)
    self:drawGridBounds(courtyard.bounds, z)

    local areas = courtyard.landingAreas or {}
    stroke(127, 214, 207, 214)
    strokeWidth(1.35)
    for _, area in ipairs(areas) do self:drawGridBounds(area.bounds, z) end

    if self.zoom < 0.28 then return end
    noTint()
    noStroke()
    for _, area in ipairs(areas) do
        local bounds = area.bounds
        if area.name then
            local x, y = self:worldToScreen(bounds.x + (bounds.w - 1) / 2, bounds.y + (bounds.h - 1) / 2, z)
            self:label(area.name, nil, x, y, false)
        end
    end
end

function Render:drawEncounterLevels(map)
    noTint()
    noStroke()
    for _, encounter in ipairs(map.encounters or {}) do
        local bounds = encounter.bounds
        local x, y = self:worldToScreen(bounds.x + (bounds.w - 1) / 2, bounds.y + (bounds.h - 1) / 2, encounter.z or 0)
        local level = tostring(encounter.minLevel)
        if encounter.minLevel ~= encounter.maxLevel then level = level .. "–" .. encounter.maxLevel end
        self:label(encounter.name .. "  ·  Lv " .. level, {encounter = encounter}, x, y, false)
    end
end

function Render:drawLabels(map)
    noTint()
    noStroke()
    local marginY = math.max(math.abs(map.minElevation or 0), math.abs(map.maxElevation or 0))
        * (self.model.levelHeight or 16) * self.zoom
    for _, region in ipairs(map.labels or {}) do
        local name = region.label or region.name
        if name then
            local x, y = self:labelPosition(map, region, marginY)
            if x then
                local id = region.regionId or region.id
                self:label(name, {id = id, regionId = id}, x, y, true)
            end
        end
    end
    for _, site in ipairs(map.sites or {}) do
        local kind = type(site.kind) == "string" and site.kind:lower() or nil
        local id = site.zoneSite or site.sourceId or site.id
        local landmark = OVERVIEW_SITES[kind] or id == "academy" or id == "emberbound_academy"
        if self.zoom >= 0.35 or kind == "capital" or (self.stats.overview and landmark) then
            local x, y = self:labelPosition(map, site, marginY)
            if x then
                self:label(site.name, {site = site, regionId = site.regionId or map.id}, x, y, false)
            end
        end
    end
    for _, item in ipairs(self.queue) do
        if item.kind == OBJECT and item.data.label then
            local top = item.sy
            if item.meta and item.meta.worldHeight then
                top = top + math.min(item.meta.worldHeight * 0.56 * self.zoom, 52)
            end
            self:label(item.data.label, item.data, item.sx, top, false)
        end
    end
end

function Render:pickLabel(x, y)
    for index = #self.labelHits, 1, -1 do
        local hit = self.labelHits[index]
        if x >= hit.left and x <= hit.left + hit.width and y >= hit.bottom and y <= hit.bottom + hit.height then
            return hit.data
        end
    end
end

function Render:draw(map, options)
    options = options or {}
    for index = #self.queue, 1, -1 do
        local item = self.queue[index]
        item.data, item.meta, item.overlay, item.overlayMeta, item.raised, item.frontsVisible = nil, nil, nil, nil, nil, nil
        self.spare[#self.spare + 1] = item
        self.queue[index] = nil
    end
    for index = #self.labelHits, 1, -1 do self.labelHits[index] = nil end
    self.stats.tiles, self.stats.objects, self.stats.shadows = 0, 0, 0
    local minX, minY, maxX, maxY = self:visibleBounds(map)
    self.stats.overview = self:requiresOverview(minX, minY, maxX, maxY)
    local chunks = {}
    if not self.stats.overview and minX <= maxX and minY <= maxY then
        chunks = self.model:visible(map.id, minX, minY, maxX, maxY) or {}
    end
    self.stats.chunks = #chunks
    for _, chunk in ipairs(chunks) do
        for rowIndex = 1, chunk.height do
            local row = chunk.tiles[rowIndex]
            if row then
                for tileIndex = 1, chunk.width do
                    local tile = row[tileIndex]
                    if tile then self:collectTile(tile, options) end
                end
            end
        end
        for _, object in ipairs(chunk.objects or {}) do self:collectObject(object, options) end
    end
    table.sort(self.queue, depthOrder)
    pushStyle()
    if smooth then smooth() end
    spriteMode(CORNER)
    rectMode(CORNER)
    textMode(CENTER)
    font("AvenirNext-DemiBold")
    for _, item in ipairs(self.queue) do
        self:drawItem(item, map, options)
        if item.kind == TILE then self:drawTileOverlay(item, options) end
    end
    if options.regions then self:drawBoundaries(map) end
    if options.encounters then self:drawEncounterBounds(map) end
    if options.landingFootprints and map.grandCourtyard then self:drawLandingFootprints(map.grandCourtyard) end
    if options.zoneNames then self:drawZoneNames(map) end
    if options.regions then self:drawLabels(map) end
    if options.levels then self:drawEncounterLevels(map) end
    noTint()
    popStyle()
end
