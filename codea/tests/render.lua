dofile("Emberbound.codea/World.lua")
dofile("Emberbound.codea/Render.lua")

WIDTH, HEIGHT, CENTER, CORNER = 780, 460, 1, 2
local draws, textureCalls, strokes = {}, {}, 0
local currentTint

local function noop() end
pushStyle, popStyle, spriteMode, rectMode, textMode, font, fontSize = noop, noop, noop, noop, noop, noop, noop
stroke, strokeWidth, noStroke, noTint, fill, rect, text = noop, noop, noop, noop, noop, noop, noop
function textSize(label) return #label * 7, 11 end
function line() strokes = strokes + 1 end
function tint(r, g, b, a) currentTint = {r, g, b, a} end
function sprite(name, left, bottom, width, height)
    draws[#draws + 1] = {name = name, x = left, y = bottom, w = width, h = height, tint = currentTint}
end

local metadata = {
    ground = {width = 512, height = 256, worldWidth = 128, worldHeight = 64, anchorX = 0.5, anchorY = 0.5},
    transition = {width = 512, height = 256, worldWidth = 128, worldHeight = 64, anchorX = 0.5, anchorY = 0.5},
    building = {worldWidth = 130, worldHeight = 170, anchorX = 0.5, anchorY = 0},
    far = {worldWidth = 84, worldHeight = 120, anchorX = 0.5, anchorY = 0},
    cadet = {worldWidth = 40, worldHeight = 82, anchorX = 0.4, anchorY = 0.1}
}
local assets = {}
function assets:resolve(role) return metadata[role] end
function assets:texture(role)
    textureCalls[role] = (textureCalls[role] or 0) + 1
    return role, metadata[role]
end

local map = {width = 12, height = 12, maxLevel = 1, tiles = {}, objects = {}}
for y = 1, map.height do
    map.tiles[y] = {}
    for x = 1, map.width do map.tiles[y][x] = {x = x, y = y, z = 0, ground = "ground"} end
end
map.tiles[2][2].z = 1
map.tiles[2][2].transition = "transition"
map.objects = {
    {x = 3, y = 3, z = 0, art = "building", building = true, footprint = {{x = 3, y = 3}, {x = 4, y = 3}}},
    {x = 12, y = 12, z = 0, art = "far", footprint = {{x = 12, y = 12}}}
}
map.exits = {{id = "hall", label = "Grand hall", x = 2, y = 3}}
local cadet = {id = "player", name = "Cadet", x = 2, y = 2, art = "cadet", hp = 9, maxHp = 12}
local actors = {cadet, {id = "down", x = 2, y = 2, art = "cadet", hp = 0, maxHp = 10}}
local render = EB.Render.new(assets)
local function close(actual, wanted)
    assert(math.abs(actual - wanted) < 0.001, actual .. " did not equal " .. wanted)
end

render:focus(2, 2, 1, true)
render:update(0.1)
local x, y = render:worldToScreen(2, 2, 1)
close(x, WIDTH / 2)
close(y, HEIGHT / 2)
assert(render:pick(map, x, y) == map.tiles[2][2], "Elevated tile picking")
render:draw(map, actors, {focus = cadet, activeId = "player", labels = true, healthBars = true,
                         highlights = {{x = 1, y = 2}}, exits = true})
assert(textureCalls.far == nil, "Offscreen artwork decode")
assert(textureCalls.ground < map.width * map.height and textureCalls.transition == 1, "Terrain culling and transitions")
assert(textureCalls.cadet == 1, "Defeated actor should not render")
assert(strokes == 8, "Movement and active-cadet markers")
assert(render:pickActor(actors, x, y + 20) == cadet, "Actor sprite hit-testing")
local doorX, doorY = render:worldToScreen(2, 3, 0)
assert(render:pickExit(doorX, doorY + 10) == map.exits[1], "Entrance label hit-testing")

local transition, shadow, character, building
for index, draw in ipairs(draws) do
    if draw.name == "transition" then
        transition = index
        close(draw.w, 128)
        close(draw.h, 64)
    elseif draw.name == "cadet" and draw.tint[4] == 90 then
        shadow = index
    elseif draw.name == "cadet" then
        character = index
        close(draw.x, x - 16)
        close(draw.y, y - 8.2)
    elseif draw.name == "building" then
        building = index
        assert(draw.tint[4] < 255, "Building covering front of cadet should fade")
    end
end
assert(transition and shadow and character and building and transition < shadow and shadow < character and character < building,
       "Terrain, shadow, cadet and front building painter order")

metadata["character.cadet_female"] = metadata.cadet
cadet.appearance = {body = "Female", skinTone = "Fair", hairstyle = "Short", hairColor = "Copper",
                    eyes = "Green", facialHair = "None", clothing = "Academy uniform"}
render:draw(map, actors)
assert(textureCalls["character.cadet_female"] == 1, "Official female cadet selection")
local assembled = "character.cadet_female.variant.fair.short.silver.green.none.academy_uniform"
metadata[assembled] = metadata.cadet
cadet.appearance.hairColor = "Silver"
render:draw(map, actors)
assert(textureCalls[assembled] == 1, "New appearance profile uses its manifest variant")

local fixedX, fixedY = render:screenToProjected(220, 170)
render:zoomAt(1.35, 220, 170)
local afterX, afterY = render:screenToProjected(220, 170)
close(afterX, fixedX)
close(afterY, fixedY)
render:update(0.05)
local heldX, heldY = render:screenToProjected(220, 170)
close(heldX, fixedX)
close(heldY, fixedY)
render:fit(map)
assert(render.zoom < 1, "Larger map should zoom out to fit")
print("Renderer projection, zoom, artwork bounds, culling, depth, occlusion and picking passed")
