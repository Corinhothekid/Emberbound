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
local labels = {}
local rgba, firstLine
function tint(r, g, b, a) rgba = {r, g, b, a} end
function sprite(name, x, y, w, h) draws[#draws + 1] = {name=name, x=x, y=y, w=w, h=h, tint=rgba} end
function line(...)
    lines = lines + 1
    if lines == 1 then firstLine = {...} end
end
function text(label) labels[#labels + 1] = label end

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

view:setViewport()
view:setZoom(1)
view:focus(3, 3, 0, true)
map.zoneLabels = {{zoneId="frostgate_plateau",name="Frostgate Plateau",x=4,y=6}}
map.encounters = {
    {id="near_pass",name="Frostgate Pass",minLevel=2,maxLevel=5,bounds={x=2,y=2,w=3,h=3}},
    {id="far_pass",name="Far Pass",minLevel=6,maxLevel=6,bounds={x=75,y=66,w=4,h=4}}
}
lines, labels = 0, {}
view:draw(map, {encounters=true,levels=true,zoneNames=true})
assert(lines == 4, "Only visible encounter outline edges draw")
assert(labels[1] == "Frostgate Plateau" and labels[2] == "Frostgate Pass  ·  Lv 2–5" and #labels == 2,
       "Independent zone names and encounter level labels")
local zoneX, zoneY = view:worldToScreen(4, 6, 0)
assert(view:pickLabel(zoneX, zoneY + 15).zoneId == "frostgate_plateau", "Zone label can select its map")
lines, labels = 0, {}
view:draw(map, {levels=true})
assert(lines == 0 and #labels == 1, "Level overlay can display independently of boundaries and zone names")

lines, labels = 0, {}
view:focus(4, 4, 2, true)
view:draw(map, {landingFootprints=true})
assert(lines == 0 and #labels == 0, "Landing overlay skips maps without a courtyard")
map.grandCourtyard = {z=2,bounds={x=2,y=2,w=6,h=6},
    landingAreas={{id="east",name="East landing",bounds={x=3,y=3,w=2,h=2}}}}
view:draw(map)
assert(lines == 0 and #labels == 0, "Landing footprints are opt-in")
local tilesWithoutFootprints = view.stats.tiles
view:draw(map, {landingFootprints=true})
assert(lines == 8 and labels[1] == "East landing", "The courtyard and landing area each draw four outlined edges")
assert(view.stats.tiles == tilesWithoutFootprints, "The landing overlay only draws navigation geometry")
local cornerX, cornerY = view:worldToScreen(1.5, 1.5, 2)
close(firstLine[1], cornerX)
close(firstLine[2], cornerY)
view:focus(75, 65, 2, true)
lines, labels = 0, {}
view:draw(map, {landingFootprints=true})
assert(lines == 0 and #labels == 0, "Offscreen landing footprints and their labels are culled")

local realm = {id="large",width=576,height=256,minElevation=0,maxElevation=12,
    zoneLabels={{zoneId="center",name="Central Survey",x=288,y=128}},
    sites={{id="pine_wharf",name="Pine Wharf",kind="port",x=434,y=105}}}
local calls = 0
local oldVisible, oldTile = model.visible, model.tile
function model:visible(...) calls = calls + 1; return oldVisible(self, ...) end
function model:tile(...) calls = calls + 1; return oldTile(self, ...) end
view:fit(realm, 52)
labels = {}
view:draw(realm, {zoneNames=true,regions=true})
assert(view.stats.overview and view.stats.chunks == 0 and calls == 0 and labels[1] == "Central Survey",
       "Far overview preserves navigation without loading or clipping terrain chunks")
local portX, portY = view:worldToScreen(434, 105, 0)
assert(view:pickLabel(portX, portY + 14).site.id == "pine_wharf", "Major overview sites remain selectable")
view:setZoom(1)
view:draw(realm)
assert(not view.stats.overview and calls == 1, "Terrain streaming returns after zooming in")

for _, tab in ipairs({"Crownreach", "Caldrath", "Frostveil", "Thornwood", "Stormreach", "Sunfields", "Ashen",
                      "NorthernRealms", "SouthernRealms"}) do
    dofile(base .. tab .. ".lua")
end
local world = AW.WorldModel.new(AW.Layouts)
local scenery = {}
function scenery:resolve(role)
    return role:match("^building%.") and assets.metadata["building.tower"] or assets.metadata["terrain.grass"]
end
function scenery:texture(role) return role, self:resolve(role) end
local composite = AW.Render.new(scenery, world)
composite:setZoom(0.7)
local directedPasses = 0
for _, rootZone in ipairs(world:regions()) do
    local map = world:realmMap(rootZone.id)
    for _, zone in ipairs(world:zones(rootZone.id)) do
        for _, pass in ipairs(zone.links) do
            local tx, ty = world:zonePosition(map.id, pass.to, pass.targetX, pass.targetY)
            local destination = world:tile(map.id, tx, ty)
            composite:focus(tx, ty, destination.z, true)
            composite:draw(map)
            local visible = {}
            for _, item in ipairs(composite.queue) do
                if item.data.zoneId then visible[item.data.zoneId] = true end
            end
            assert(visible[zone.id] and visible[pass.to], "Both zones render across " .. zone.id .. " → " .. pass.to)
            local picked = composite:pick(map, WIDTH / 2, HEIGHT / 2)
            assert(picked and world:zoneAt(map.id, picked.x, picked.y).id == pass.to,
                   "The visible destination determines the active zone")
            directedPasses = directedPasses + 1
        end
    end
end
assert(directedPasses == 28, "Render both directions of every local pass in the seven realms")
print("World renderer tests passed (chunks, scale, elevation, overlays, lighting, depth, shadows, camera, overview and seams)")
