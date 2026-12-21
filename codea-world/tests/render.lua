local base = "codea-world/AvarenneWorld.codea/"
local file = io.open(base .. "WorldModel.lua", "rb")
if file then file:close() else base = "AvarenneWorld.codea/" end
dofile(base .. "WorldModel.lua")
dofile(base .. "WorldRender.lua")

WIDTH, HEIGHT, CORNER, CENTER = 800, 480, 1, 2
local function noop() end
pushStyle, popStyle, spriteMode, rectMode, textMode, font, fontSize = noop, noop, noop, noop, noop, noop, noop
stroke, strokeWidth, noStroke, noTint, fill, rect, text, smooth = noop, noop, noop, noop, noop, noop, noop, noop
function textSize(label) return #label * 6, 12 end
local draws, reads, lines = {}, {}, 0
local rgba
function tint(r, g, b, a) rgba = {r, g, b, a} end
function sprite(name, x, y, w, h) draws[#draws + 1] = {name=name, x=x, y=y, w=w, h=h, tint=rgba} end
function line() lines = lines + 1 end

local function close(actual, expected)
    assert(math.abs(actual - expected) < 0.001, tostring(actual) .. " != " .. tostring(expected))
end
local assets = {metadata = {
    ["terrain.grass"] = {width=512, height=256, worldWidth=300, worldHeight=170, anchorX=0.5, anchorY=0.5},
    ["terrain.foam"] = {width=512, height=256, anchorX=0.5, anchorY=0.5, overlay=true},
    ["terrain.bad_transition"] = {width=512, height=256, anchorX=0.5, anchorY=0.5},
    ["building.tower"] = {width=1080, height=1400, worldWidth=125, worldHeight=100, anchorX=0.4, anchorY=0.2,
                          offsetX=10, offsetY=-6, elevation=1, footprint={width=3,height=1}},
    ["landscape.cliff"] = {worldWidth=173, worldHeight=54, anchorX=0.5, anchorY=0.5, face=true},
    ["prop.tree"] = {worldWidth=55, worldHeight=83, anchorX=0.5, anchorY=0},
    ["building.far"] = {worldWidth=92, worldHeight=146, anchorX=0.5, anchorY=0}
}}
assets.records = {}
for _, metadata in pairs(assets.metadata) do assets.records[#assets.records + 1] = metadata end
function assets:resolve(role) return self.metadata[role] end
function assets:texture(role)
    reads[role] = (reads[role] or 0) + 1
    if role == "terrain.bad_transition" then return nil end
    return role, self.metadata[role]
end

local model = AW.WorldModel.new({{
    id="frostveil", name="Frostveil", width=80, height=72, default={ground="terrain.grass"}, spawn={x=3,y=3},
    tiles={
        {x=3,y=3,z=1,blocked=true,transition="terrain.foam"},
        {x=3,y=2,transition="terrain.bad_transition"},
        {x=2,y=3,transition="landscape.cliff"},
        {x=5,y=4,z=1}, {x=5,y=5,z=1},
        {x=7,y=3,z=2}, {x=7,y=4,z=2}
    },
    objects={
        {id="tower",art="building.tower",x=3,y=3,z=2,surfaceZ=1},
        {id="tree",art="prop.tree",x=4,y=3,shadow=false},
        {id="far",art="building.far",x=76,y=72}
    },
    sites={{id="frostgate",name="Frostgate",kind="town",x=3,y=3}}
}})
local map = model:region("frostveil")
local view = AW.Render.new(assets, model)
view:focus(3, 3, 1, true)
local x, y = view:worldToScreen(3, 3, 1)
close(x, 400)
close(y, 240)
assert(view:pick(map, x, y).z == 1, "Elevated diamond picking")
view:draw(map, {grid=true, regions=true, collision=true})
assert(view.stats.chunks > 0 and view.stats.chunks < 6, "Request only nearby model chunks")
assert(view.stats.tiles > 0 and view.stats.tiles < 220, "Only draw visible tile art")
assert(reads["building.far"] == nil, "Culled objects stay out of texture cache")
assert(view.stats.objects == 2 and view.stats.shadows == 1, "Elevated sprite casts a single silhouette shadow")
assert(lines > 0, "Tactical overlays opt in")
assert(view:pickLabel(x, y + 13).site.id == "frostgate", "Visible settlement label is selectable")

local grass, foam, cliff, tree, tower, shadow
for index, draw in ipairs(draws) do
    if draw.name == "terrain.grass" and draw.x == x - 64 and draw.y == y - 32 then
        grass = index
        close(draw.w, 128)
        close(draw.h, 64)
        assert(draw.tint[3] > draw.tint[1], "Frostveil uses a cooler lighting palette")
    elseif draw.name == "terrain.foam" then
        foam = index
    elseif draw.name == "landscape.cliff" then
        cliff = index
        close(draw.w, 173)
        close(draw.h, 54)
    elseif draw.name == "building.tower" and draw.tint[4] < 255 then
        shadow = index
        assert(draw.y < y + 10, "Elevated artwork shadow stays near ground level")
    elseif draw.name == "building.tower" then
        tower = index
        close(draw.x, x + 10 - 125 * 0.4)
        close(draw.y, y + model.levelHeight * 2 - 6 - 100 * 0.2)
    elseif draw.name == "prop.tree" then
        tree = index
    end
end
assert(grass and foam and cliff and grass < foam and foam < tower, "Terrain overlay and face art composition")
assert(tree and shadow and tower and tree < shadow and shadow < tower, "Stable front-footprint painter order")
assert(reads["terrain.bad_transition"] == 1, "Missing transition reports and falls back to official base")

assets.metadata.elevated_ground = {id="elevated_ground", rise=16, worldWidth=128, worldHeight=80,
                                    anchorX=0.5, anchorY=0.6}
assets.metadata.left_wall = {id="left_wall", rise=32, worldWidth=64, worldHeight=64, topLeftEdgeWorld={0,0}}
assets.metadata.right_wall = {id="right_wall", rise=32, worldWidth=64, worldHeight=64, topLeftEdgeWorld={0,32}}
function assets:elevated(_, height) return height == 16 and self.metadata.elevated_ground or nil end
function assets:wallFace(_, axis, height)
    if height == 32 then return axis == "NW_SE" and self.metadata.left_wall or self.metadata.right_wall end
end
local drawnMeshes = {}
function vec2(px, py) return {x=px, y=py} end
function color(...) return {...} end
function mesh()
    return {
        setColors=noop,
        draw=function(self)
            drawnMeshes[#drawnMeshes + 1] = {texture=self.texture, vertices=self.vertices, texCoords=self.texCoords}
        end
    }
end
draws = {}
view:draw(map)
local raised, foamOverlay
for index, draw in ipairs(draws) do
    if draw.name == "elevated_ground" and draw.x == x - 64 and draw.y == y - 48 then raised = index end
    if draw.name == "terrain.foam" then foamOverlay = index end
end
assert(raised and foamOverlay and raised < foamOverlay, "Official elevation art draws below an overlay transition")
local cropped = drawnMeshes[1]
assert(cropped and cropped.texture == "right_wall", "One-sided rise uses its aligned official wall face")
close(cropped.vertices[3].y - cropped.vertices[1].y, 32)
close(cropped.vertices[1].y - cropped.vertices[2].y, 16)
close(cropped.texCoords[1].y - cropped.texCoords[2].y, 16 / 64)
assert(reads.right_wall >= 2, "Larger drops also use the native full face")

local px, py = view:screenToProjected(655, 123)
view:zoomAt(1.4, 655, 123)
local sameX, sameY = view:screenToProjected(655, 123)
close(sameX, px)
close(sameY, py)
local beforePanX, beforePanY = view:worldToScreen(3, 3, 1)
view:pan(30, -12)
local panX, panY = view:worldToScreen(3, 3, 1)
close(panX, beforePanX + 30)
close(panY, beforePanY - 12)
view:focus(10, 10, 0)
local before = view.cameraY
view:update(0.04)
assert(view.cameraY < before and view.cameraY > view.targetY, "Focus smoothly approaches the target")
view:fit(map, 50)
assert(view.zoom < 0.2, "Map fit zoom respects rectangular dimensions")
view:setZoom(0.035)
view:focus(3, 3, 1, true)
local previousTreeReads, previousTowerReads = reads["prop.tree"], reads["building.tower"]
view:draw(map)
assert(reads["prop.tree"] == previousTreeReads and reads["building.tower"] == previousTowerReads + 1,
       "Far atlas skips tiny non-landmark props before loading their textures")
view:setViewport(320, 240, 12, 30)
view:focus(3, 3, 1, true)
local viewportX, viewportY = view:worldToScreen(3, 3, 1)
close(viewportX, 172)
close(viewportY, 150)
print("World renderer tests passed (chunks, scale, anchors, elevation art, wall faces, overlays, lighting, depth, shadows and camera)")
