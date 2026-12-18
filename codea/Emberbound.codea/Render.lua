EB = EB or {}

local Render = {}
Render.__index = Render
EB.Render = Render

local HALF_WIDTH, HALF_HEIGHT = 64, 32
local MIN_ZOOM, MAX_ZOOM = 0.32, 1.85
local FLOOR, MARKER, OBJECT, ACTOR = 1, 2, 3, 4
local DAYLIGHT = {248, 244, 234}
local INTERIOR_LIGHT = {240, 225, 206}
local appearanceKeys = {"skinTone", "hairstyle", "hairColor", "eyes", "facialHair", "clothing"}

local function clamp(number, low, high)
    return math.max(low, math.min(high, number))
end

local function intersects(left, bottom, width, height)
    return left < WIDTH and bottom < HEIGHT and left + width > 0 and bottom + height > 0
end

local function lightChannel(light, index, name)
    return (type(light) == "table" and light[index]) or light[name] or 255
end

local function artwork(item)
    return item.art or item.visual or item.role or item.sprite or item.asset
end

local function rolePart(value)
    return tostring(value or ""):lower():gsub("[^%w]+", "_")
end

local function hasDimensions(meta)
    return (meta.worldWidth or meta.width) and (meta.worldHeight or meta.height)
end

local function depthOrder(a, b)
    if a.depth ~= b.depth then return a.depth < b.depth end
    if a.z ~= b.z then return a.z < b.z end
    if a.kind ~= b.kind then return a.kind < b.kind end
    return a.order < b.order
end

local function frontEdge(object)
    local depth = object.x + object.y
    for _, cell in ipairs(object.footprint or {}) do depth = math.max(depth, cell.x + cell.y) end
    return depth
end

function Render.new(assets)
    return setmetatable({
        assets = assets,
        cameraX = 0,
        cameraY = 0,
        zoom = 1,
        zoomHold = 0,
        elapsed = 0,
        queue = {},
        spare = {},
        actorHits = {},
        exitHits = {},
        appearances = setmetatable({}, {__mode = "k"}),
        elevations = setmetatable({}, {__mode = "k"}),
        opacity = setmetatable({}, {__mode = "k"})
    }, Render)
end

function Render:focus(x, y, z, immediate)
    self.targetX, self.targetY = EB.World.project(x, y, z or 0)
    if immediate then
        self.cameraX, self.cameraY = self.targetX, self.targetY
        self.zoomHold = 0
    end
end

function Render:update(dt)
    self.elapsed = clamp(dt or 0, 0, 0.1)
    self.zoomHold = math.max(0, self.zoomHold - self.elapsed)
    if self.targetX and self.zoomHold == 0 then
        local blend = 1 - math.exp(-9 * self.elapsed)
        self.cameraX = self.cameraX + (self.targetX - self.cameraX) * blend
        self.cameraY = self.cameraY + (self.targetY - self.cameraY) * blend
    end
end

function Render:projectedToScreen(x, y)
    return WIDTH / 2 + (x - self.cameraX) * self.zoom,
           HEIGHT / 2 + (y - self.cameraY) * self.zoom
end

function Render:screenToProjected(x, y)
    return (x - WIDTH / 2) / self.zoom + self.cameraX,
           (y - HEIGHT / 2) / self.zoom + self.cameraY
end

function Render:worldToScreen(x, y, z)
    return self:projectedToScreen(EB.World.project(x, y, z or 0))
end

function Render:pick(map, screenX, screenY)
    local px, py = self:screenToProjected(screenX, screenY)
    return EB.World.pick(map, px, py)
end

function Render:zoomAt(factor, screenX, screenY)
    if type(factor) ~= "number" or factor <= 0 then return end
    screenX, screenY = screenX or WIDTH / 2, screenY or HEIGHT / 2
    local fixedX, fixedY = self:screenToProjected(screenX, screenY)
    self.zoom = clamp(self.zoom * factor, MIN_ZOOM, MAX_ZOOM)
    self.cameraX = fixedX - (screenX - WIDTH / 2) / self.zoom
    self.cameraY = fixedY - (screenY - HEIGHT / 2) / self.zoom
    self.zoomHold = 0.22
end

function Render:pan(deltaX, deltaY)
    self.cameraX = self.cameraX - deltaX / self.zoom
    self.cameraY = self.cameraY - deltaY / self.zoom
    self.zoomHold = 0.22
end

function Render:fit(map, padding)
    padding = padding or 68
    local x1 = EB.World.project(1, map.height, 0)
    local x2 = EB.World.project(map.width, 1, 0)
    local _, top = EB.World.project(1, 1, 0)
    local _, bottom = EB.World.project(map.width, map.height, 0)
    self.cameraX, self.cameraY = (x1 + x2) / 2, (top + bottom) / 2
    self.targetX, self.targetY = self.cameraX, self.cameraY
    self.zoom = clamp(math.min((WIDTH - padding * 2) / (x2 - x1 + HALF_WIDTH * 2),
                               (HEIGHT - padding * 2) / (top - bottom + HALF_HEIGHT * 2)),
                      MIN_ZOOM, MAX_ZOOM)
    self.zoomHold = 0
end

function Render:elevationRange(map)
    local range = self.elevations[map]
    if range then return range[1], range[2] end
    local low, high = 0, 0
    for _, row in ipairs(map.tiles) do
        for _, cell in ipairs(row) do
            low = math.min(low, cell.z or 0)
            high = math.max(high, cell.z or 0)
        end
    end
    self.elevations[map] = {low, high}
    return low, high
end

function Render:visibleTiles(map)
    local x1, y1 = self:screenToProjected(0, 0)
    local x2, y2 = self:screenToProjected(WIDTH, HEIGHT)
    local minZ, maxZ = self:elevationRange(map)
    local minX, maxX, minY, maxY = math.huge, -math.huge, math.huge, -math.huge
    for _, px in ipairs({x1, x2}) do
        for _, py in ipairs({y1, y2}) do
            for _, z in ipairs({minZ, maxZ}) do
                local x, y = EB.World.unproject(px, py, z)
                minX, maxX = math.min(minX, x), math.max(maxX, x)
                minY, maxY = math.min(minY, y), math.max(maxY, y)
            end
        end
    end
    -- Include the diamond around tile centers and any small authored anchor offset.
    return math.max(1, math.floor(minX) - 1), math.min(map.width, math.ceil(maxX) + 1),
           math.max(1, math.floor(minY) - 1), math.min(map.height, math.ceil(maxY) + 1)
end

function Render:bounds(meta, sx, sy)
    local width = meta.worldWidth or (meta.width or 0) / 4
    local height = meta.worldHeight or (meta.height or 0) / 4
    width, height = width * self.zoom, height * self.zoom
    return sx - width * (meta.anchorX or 0.5), sy - height * (meta.anchorY or 0), width, height
end

function Render:artIntersects(meta, sx, sy)
    if hasDimensions(meta) then return intersects(self:bounds(meta, sx, sy)) end
    local margin = self.zoom * 256
    return intersects(sx - margin, sy - margin, margin * 2, margin * 2)
end

function Render:enqueue(kind, data, x, y, z, depth, role, sx, sy)
    local index = #self.queue + 1
    local item = table.remove(self.spare) or {}
    item.kind, item.data, item.z, item.depth = kind, data, z, depth or x + y
    item.role, item.sx, item.sy, item.order = role, sx, sy, index
    self.queue[index] = item
end

function Render:enqueueArt(kind, data, x, y, z, depth, role)
    if not role then return false end
    local meta = self.assets:resolve(role)
    if not meta then return false end
    local sx, sy = self:worldToScreen(x, y, z)
    if self:artIntersects(meta, sx, sy) then
        self:enqueue(kind, data, x, y, z, depth, role, sx, sy)
    end
    return true
end

function Render:diamond(sx, sy, rgba, bold)
    local w, h = (HALF_WIDTH - 3) * self.zoom, (HALF_HEIGHT - 2) * self.zoom
    if type(rgba) == "table" then
        stroke(rgba[1] or rgba.r, rgba[2] or rgba.g, rgba[3] or rgba.b, rgba[4] or rgba.a or 215)
    elseif rgba then
        stroke(rgba)
    else
        stroke(127, 227, 195, 200)
    end
    strokeWidth(bold and 2.8 or 1.65)
    line(sx - w, sy, sx, sy + h)
    line(sx, sy + h, sx + w, sy)
    line(sx + w, sy, sx, sy - h)
    line(sx, sy - h, sx - w, sy)
end

function Render:setTint(light, alpha, dye)
    local r, g, b = lightChannel(light, 1, "r"), lightChannel(light, 2, "g"), lightChannel(light, 3, "b")
    if dye then
        r = r * lightChannel(dye, 1, "r") / 255
        g = g * lightChannel(dye, 2, "g") / 255
        b = b * lightChannel(dye, 3, "b") / 255
        alpha = alpha * lightChannel(dye, 4, "a") / 255
    end
    tint(r, g, b, alpha)
end

function Render:drawObject(item, light, focus)
    local img, meta = self.assets:texture(item.role)
    if not img and item.kind == FLOOR and item.data.ground ~= item.role then
        img, meta = self.assets:texture(item.data.ground)
    end
    if not img then return end
    local left, bottom, width, height = self:bounds(meta, item.sx, item.sy)
    if not intersects(left, bottom, width, height) then return end
    local object = item.data
    local alpha = 255
    if item.kind == OBJECT and object.building then
        local overlaps = focus and item.depth >= focus.depth and focus.sx >= left
                         and focus.sx <= left + width and focus.sy + 22 * self.zoom >= bottom
                         and focus.sy <= bottom + height
        local target = overlaps and 90 or 255
        local previous = self.opacity[object] or 255
        alpha = previous + (target - previous) * (1 - math.exp(-16 * self.elapsed))
        self.opacity[object] = alpha
    end
    self:setTint(light, alpha)
    sprite(img, left, bottom, width, height)
end

function Render:appearanceArt(profile)
    local body = rolePart(profile.body)
    if body == "" then return end
    local style = {}
    for index, key in ipairs(appearanceKeys) do style[index] = rolePart(profile[key]) end
    local signature = body .. "." .. table.concat(style, ".")
    local cached = self.appearances[profile]
    if cached and cached.signature == signature then return cached.base, cached.layers end

    local prefix = "character.cadet_" .. body
    local variant = prefix .. ".variant." .. table.concat(style, ".")
    local base, layers = nil, {}
    if self.assets:resolve(variant, true) then
        base = variant
    elseif self.assets:resolve(prefix, true) then
        base = prefix
        local layerRoles = {
            "skin." .. style[1], "eyes." .. style[4], "clothing." .. style[6],
            "hair." .. style[2] .. "." .. style[3], "facial_hair." .. style[5]
        }
        for _, role in ipairs(layerRoles) do
            local layer = prefix .. ".layer." .. role
            if self.assets:resolve(layer, true) then layers[#layers + 1] = layer end
        end
    end
    self.appearances[profile] = {signature = signature, base = base, layers = layers}
    return base, layers
end

function Render:drawActor(item, light)
    local actor, sx, sy = item.data, item.sx, item.sy
    local minX, maxX, minY, maxY = sx, sx, sy, sy
    local drawn = false
    local function drawLayer(role, dye, optional)
        if not role then return end
        local meta = self.assets:resolve(role, optional)
        if not meta then return end
        if not self:artIntersects(meta, sx, sy) then return end
        local img, loadedMeta = self.assets:texture(role, optional)
        if not img then return end
        meta = loadedMeta or meta
        local left, bottom, width, height = self:bounds(meta, sx, sy)
        if not intersects(left, bottom, width, height) then return end
        if not drawn then
            local shadowWidth, shadowHeight = width * 0.9, height * 0.21
            tint(9, 12, 20, 90)
            sprite(img, sx - shadowWidth * 0.43, sy - shadowHeight * 0.42, shadowWidth, shadowHeight)
            drawn = true
        end
        self:setTint(light, 255, dye)
        sprite(img, left, bottom, width, height)
        minX, maxX = math.min(minX, left), math.max(maxX, left + width)
        minY, maxY = math.min(minY, bottom), math.max(maxY, bottom + height)
    end
    if actor.layers then
        for _, layer in ipairs(actor.layers) do
            if type(layer) == "table" then
                drawLayer(artwork(layer), layer.tint, layer.optional)
            else
                drawLayer(layer)
            end
        end
    elseif type(actor.appearance) == "table" then
        local base, layers = self:appearanceArt(actor.appearance)
        if base then
            drawLayer(base, actor.tint)
            if drawn then
                for _, layer in ipairs(layers) do drawLayer(layer, nil, true) end
            end
        end
    end
    if not drawn then drawLayer(item.role, actor.tint) end
    if drawn or intersects(sx - 18, sy - 12, 36, 38) then
        self.actorHits[#self.actorHits + 1] = {
            actor = actor, sx = sx, sy = sy,
            left = minX, right = maxX, bottom = minY, top = maxY
        }
    end
end

function Render:drawActorLabel(hit, options)
    local actor = hit.actor
    local active = options.activeId and actor.id == options.activeId
    local top = math.max(hit.sy + 16, hit.top) + 5
    noTint()
    noStroke()
    if options.healthBars and actor.hp and actor.maxHp and actor.maxHp > 0 then
        local barWidth = clamp(39 * self.zoom, 25, 55)
        fill(16, 21, 26, 225)
        rect(hit.sx - barWidth / 2 - 1, top - 1, barWidth + 2, 6)
        if actor.team == "enemy" then fill(226, 115, 94, 245) else fill(134, 225, 185, 245) end
        rect(hit.sx - barWidth / 2, top, barWidth * clamp(actor.hp / actor.maxHp, 0, 1), 4)
        top = top + 7
    end
    if options.labels and actor.name then
        fontSize(active and 13 or 11)
        fill(15, 18, 23, 225)
        text(actor.name, hit.sx + 1, top + 7)
        if active then fill(255, 218, 150) else fill(245, 240, 222) end
        text(actor.name, hit.sx, top + 8)
    end
end

function Render:drawExits(map)
    noTint()
    noStroke()
    fontSize(11)
    for _, exit in ipairs(map.exits or {}) do
        local cell = EB.World.cell(map, exit.x, exit.y)
        local sx, sy = self:worldToScreen(exit.x, exit.y, cell and cell.z or 0)
        if sx > 0 and sx < WIDTH and sy > 0 and sy < HEIGHT then
            local label = exit.label or exit.id
            local labelWidth = textSize(label)
            local left, bottom = sx - labelWidth / 2 - 5, sy + 5
            fill(24, 23, 26, 225)
            rect(left, bottom, labelWidth + 10, 16)
            fill(244, 212, 155)
            text(label, sx, bottom + 8)
            self.exitHits[#self.exitHits + 1] = {exit = exit, left = left, bottom = bottom, width = labelWidth + 10}
        end
    end
end

function Render:drawTerrainLabels(map, fromX, toX, fromY, toY)
    noTint()
    noStroke()
    fontSize(10)
    for y = fromY, toY do
        for x = fromX, toX do
            local tile = EB.World.cell(map,x,y)
            if tile then
                local label
                if tile.sight then label = "Blocks sight"
                elseif tile.cover > 0 then label = "Cover"
                elseif tile.blocked then label = "Blocked" end
                if label then
                    local sx,sy = self:worldToScreen(x,y,tile.z)
                    local width = textSize(label)
                    if intersects(sx-width/2,sy-8,width,16) then
                        fill(20,22,29,225)
                        rect(sx-width/2-3,sy-7,width+6,14)
                        fill(239,226,199)
                        text(label,sx,sy)
                    end
                end
            end
        end
    end
end

function Render:pickExit(screenX, screenY)
    for index = #self.exitHits, 1, -1 do
        local hit = self.exitHits[index]
        if screenX >= hit.left and screenX <= hit.left + hit.width
            and screenY >= hit.bottom and screenY <= hit.bottom + 16 then
            return hit.exit
        end
    end
end

function Render:pickActor(actors, screenX, screenY)
    for index = #self.actorHits, 1, -1 do
        local hit = self.actorHits[index]
        local inBounds = screenX >= hit.left and screenX <= hit.right
                         and screenY >= hit.bottom and screenY <= hit.top
        local nearFeet = math.abs(screenX - hit.sx) <= 18 and math.abs(screenY - hit.sy) <= 18
        if inBounds or nearFeet then
            if not actors then return hit.actor end
            for _, actor in ipairs(actors) do
                if actor == hit.actor or (actor.id and actor.id == hit.actor.id) then return actor end
            end
        end
    end
end

function Render:draw(map, actors, options)
    options = options or {}
    for index = #self.queue, 1, -1 do
        local item = self.queue[index]
        item.data, item.role = nil, nil
        self.spare[#self.spare + 1] = item
        self.queue[index] = nil
    end
    for index = #self.actorHits, 1, -1 do self.actorHits[index] = nil end
    for index = #self.exitHits, 1, -1 do self.exitHits[index] = nil end

    local fromX, toX, fromY, toY = self:visibleTiles(map)
    for y = fromY, toY do
        for x = fromX, toX do
            local cell = EB.World.cell(map, x, y)
            if cell and not self:enqueueArt(FLOOR, cell, x, y, cell.z or 0, nil, cell.transition) then
                self:enqueueArt(FLOOR, cell, x, y, cell.z or 0, nil, cell.ground)
            end
        end
    end
    for _, mark in ipairs(options.highlights or {}) do
        local cell = EB.World.cell(map, mark.x, mark.y)
        if cell then
            local z = mark.z or cell.z or 0
            local sx, sy = self:worldToScreen(mark.x, mark.y, z)
            if intersects(sx - HALF_WIDTH * self.zoom, sy - HALF_HEIGHT * self.zoom,
                          HALF_WIDTH * self.zoom * 2, HALF_HEIGHT * self.zoom * 2) then
                self:enqueue(MARKER, mark, mark.x, mark.y, z, nil, nil, sx, sy)
            end
        end
    end
    for _, object in ipairs(map.objects or {}) do
        self:enqueueArt(OBJECT, object, object.x, object.y, object.z or 0, frontEdge(object), artwork(object))
    end

    local focus
    for _, actor in ipairs(actors or {}) do
        if actor.hp == nil or actor.hp > 0 then
            local x, y = actor.renderX or actor.x, actor.renderY or actor.y
            local cell = EB.World.cell(map, actor.x, actor.y)
            local z = actor.renderZ or actor.z or (cell and cell.z) or 0
            local sx, sy = self:worldToScreen(x, y, z)
            self:enqueue(ACTOR, actor, x, y, z, nil, artwork(actor), sx, sy)
            if actor == options.focus or (actor.id and actor.id == options.focus) then
                focus = {depth = x + y, sx = sx, sy = sy}
            end
        end
    end
    table.sort(self.queue, depthOrder)

    local light = options.light or map.light or (map.interior and INTERIOR_LIGHT or DAYLIGHT)
    pushStyle()
    spriteMode(CORNER)
    rectMode(CORNER)
    textMode(CENTER)
    font("AvenirNext-DemiBold")
    for _, item in ipairs(self.queue) do
        if item.kind == MARKER then
            self:diamond(item.sx, item.sy, item.data.color, item.data.bold)
        elseif item.kind == ACTOR then
            if options.activeId and item.data.id == options.activeId then
                self:diamond(item.sx, item.sy, {255, 211, 129, 255}, true)
            end
            self:drawActor(item, light)
        else
            self:drawObject(item, light, focus)
        end
    end
    if options.terrainLabels then self:drawTerrainLabels(map,fromX,toX,fromY,toY) end
    if options.exits then self:drawExits(map) end
    for _, hit in ipairs(self.actorHits) do self:drawActorLabel(hit, options) end
    noTint()
    popStyle()
end
