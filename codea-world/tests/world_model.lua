local base = "AvarenneWorld.codea/"
dofile(base .. "WorldModel.lua")
for _, file in ipairs({"Crownreach", "Caldrath", "Frostveil", "Thornwood", "Stormreach", "Sunfields", "Ashen"}) do
    dofile(base .. file .. ".lua")
end

local Model = AW.WorldModel
local realmRoots = {}
for id, layout in pairs(AW.Layouts) do
    if not layout.realmId or layout.realmId==layout.id then realmRoots[id]=layout end
end
local world = Model.new(realmRoots)
local expected = {"crownreach","caldrath_peaks","frostveil","thornwood","stormreach_coast","sunfields","ashen_marches"}
assert(#world:regions() == 7 and world.chunkSize == 16 and world.levelHeight == 16)
assert(not world:canonicalMap() and not world:geographyIssue())
assert(world.cacheCount == 0)
for order, region in ipairs(world:regions()) do
    assert(region.id == expected[order])
    assert(world:realmMap(region.id)==region and #world:zones(region.id)==1)
    local spawn = assert(world:tile(region.id, region.spawn.x, region.spawn.y))
    assert(spawn.regionId == region.id and spawn.ground and #world:sites(region.id) > 0)
    assert(region.maxElevation >= spawn.z and region.minElevation <= spawn.z)
    local px, py = world:project(spawn.x, spawn.y, spawn.z)
    local x, y = world:unproject(px, py, spawn.z)
    assert(x == spawn.x and y == spawn.y)
end
world:release()
assert(world.cacheCount == 0)

local fixture = {
    crownreach = {
        id="crownreach", name="Crownreach", width=36, height=35, spawn={x=4,y=8,zoom=0.5},
        default={ground="terrain.grass",z=0}, roads={{id="south_road"}}, note="Fixture",
        layers={
            {x=16,y=5,w=6,h=3,ground="terrain.stone",z=2},
            {x=17,y=5,w=4,h=3,cover=2,z=3}
        },
        tiles={
            {x=17,y=6,blocked=true,cover=3},
            {x=17,y=6,blocked=false,transition="hand_set",collisionOverride=true},
            {x=36,y=35,ground="terrain.water",z=-1}
        },
        objects={{id="same",x=17,y=6,art="prop.arch",siteId="lookout",label="Lookout"}},
        sites={{id="lookout",name="Lookout",x=17,y=6}}
    },
    frostveil = {
        id="frostveil", name="Frostveil", width=20,height=19, spawn={x=2,y=3},
        default={ground="terrain.snow",z=1},
        objects={{id="same",x=4,y=5,z=0,art="prop.lantern",collision=false}},
        sites={{id="ridge",name="Ridge",x=4,y=5},{id="hidden",name="Hidden",x=17,y=19}}
    }
}
local calls = 0
local assets = {}
function assets:resolve(role)
    if role == "prop.arch" then
        return {footprint={cells={{x=-1,y=0},{x=0,y=0}},blocks=true,cover=2,sight=true}}
    end
    if role == "prop.lantern" then
        return {footprint={width=1,height=1,blocks=true}}
    end
end
function assets:transition(ground, neighbor, direction)
    calls = calls + 1
    if ground == "terrain.grass" and neighbor == "terrain.stone" and direction == "east" then
        return {id="official_grass_stone_east"}
    end
end
local model = Model.new(fixture, {assets=assets,maxChunks=2,maxVisibleChunks=3})
assert(model:region("crownreach").roads[1].id == "south_road")
assert(model:region("crownreach").note == "Fixture")
assert(model:region("crownreach").minElevation == -1 and model:region("crownreach").maxElevation == 3)
assert(model.cacheCount == 0)
local c1 = assert(model:chunk("crownreach",0,0))
assert(c1.x == 1 and c1.y == 1 and c1.width == 16 and c1.height == 16)
local c2 = assert(model:chunk("crownreach",1,0))
assert(c2.x == 17 and c2.y == 1 and c2.width == 16)
assert(model:tile("crownreach",15,6).transition == "official_grass_stone_east")
local cTile = model:tile("crownreach",17,6)
assert(cTile.ground == "terrain.stone" and cTile.z == 3 and cTile.cover == 3)
assert(cTile.blocked == false and cTile.transition == "hand_set")
assert(c2.objects[1].z == 3 and c2.objects[1].siteId == "lookout")
assert(c2.objects[1].footprint[1].x == 16 and c2.objects[1].surfaceZ == 3)
local collision = model:tile("crownreach",16,6)
assert(collision.blocked and collision.sight and collision.cover == 2)
assert(#c1.objects == 0 and calls > 0)
assert(model:chunk("crownreach",0,0) == c1)
local memoized = calls
local c3 = assert(model:chunk("crownreach",2,0))
assert(c3.width == 4 and model.cacheCount == 2)
assert(model:chunk("crownreach",0,0) == c1)
assert(model:chunk("crownreach",1,0) ~= c2 and calls == memoized)
assert(model:tile("crownreach",0,1) == nil and model:tile("frostveil",21,1) == nil)
assert(#model:visible("crownreach",-80,-35,-20,4) == 0)
assert(#model:visible("crownreach",1,1,36,35) <= 3 and model.cacheCount == 2)
model:release()
assert(model.cacheCount == 0)
assert(model:chunk("crownreach",0,0) ~= c1)

local geography = {
    version=1, width=120, height=70, source="test geometry",
    placements={
        {region="crownreach",x=3,y=4,label={x=9,y=8}},
        {region="frostveil",x=63,y=31,mask={{x=1,y=1},{x=15,y=1},{x=1,y=15}}}
    },
    spawn={x=7,y=9,zoom=0.3},
    boundaries={{id="survey_line",points={{x=17,y=6},{x=23,y=6}}}},
    layers={{x=40,y=20,w=2,h=2,ground="terrain.water"}}
}
local canonical = Model.new(fixture,{geography=geography,assets=assets})
local map = assert(canonical:canonicalMap())
assert(not canonical:geographyIssue() and map.id == "avarenne" and map.placedCount == 2)
assert(map.source == "test geometry" and map.spawn.zoom == 0.3)
assert(map.labels[1].x == 9 and #map.labels == 1 and #map.boundaries == 1)
assert(canonical:tile("avarenne",19,9).regionId == "crownreach")
assert(canonical:tile("avarenne",19,9).z == 3)
assert(canonical:tile("avarenne",18,9).blocked and not canonical:tile("avarenne",19,9).blocked)
assert(canonical:tile("avarenne",1,1) == nil)
assert(canonical:tile("avarenne",40,20).ground == "terrain.water")
assert(canonical:tile("avarenne",66,35).regionId == "frostveil")
assert(canonical:tile("avarenne",74,42) == nil)
assert(canonical:tile("frostveil",17,19).ground == "terrain.snow")
assert(#canonical:sites("avarenne") == 2)
assert(canonical:sites("avarenne")[1].id == "crownreach:lookout")
local chunk = assert(canonical:chunk("avarenne",1,0))
assert(chunk.objects[1].id == "crownreach:same" and chunk.objects[1].siteId == "crownreach:lookout")
assert(chunk.objects[1].x == 19 and chunk.objects[1].y == 9)
assert(chunk.objects[1].footprint[1].x == 18)
local frost = assert(canonical:chunk("avarenne",4,2))
assert(frost.objects[1].id == "frostveil:same" and frost.objects[1].z == 0)
assert(frost.objects[1].surfaceZ == 1 and not canonical:tile("avarenne",66,35).blocked)

-- The survey extents may intersect when their explicitly occupied polygons do not.
local masked = Model.new(fixture,{geography={
    version=1,width=80,height=70,
    placements={
        {region="crownreach",x=2,y=2,mask={{x=1,y=1},{x=2,y=1},{x=2,y=2}}},
        {region="frostveil",x=2,y=2,mask={{x=6,y=6},{x=9,y=6},{x=6,y=9}}}
    }
}})
assert(masked:canonicalMap().spawn.x == 2 and masked:canonicalMap().spawn.y == 2)
assert(masked:tile("avarenne",2,2).regionId == "crownreach")
assert(masked:tile("avarenne",7,7).regionId == "frostveil")
local invalid = Model.new(fixture,{geography={
    version=1,width=80,height=70,
    placements={{region="crownreach",x=4,y=4},{region="frostveil",x=4,y=4}}
}})
assert(not invalid:canonicalMap() and invalid:geographyIssue():find("overlap"))
assert(invalid:tile("crownreach",4,4).ground == "terrain.grass")

local cornerAssets = {}
function cornerAssets:cornerTransition(ground, overlay, bits)
    if ground == "terrain.grass" and overlay == "terrain.water" then return {id="grass_water_" .. bits} end
end
function cornerAssets:resolve(ground)
    if ground == "terrain.water" then return {walkable=false} end
end
local macro = Model.new(fixture,{assets=cornerAssets,geography={
    version=1,width=32,height=32,source="macro fixture",placements={},
    default={ground="terrain.grass",z=0},
    layers={{x=16,y=2,w=4,h=5,z=2,regionId="crownreach"}},
    tiles={{x=17,y=4,ground="terrain.water"},{x=18,y=5,ground="terrain.water",blocked=false}},
    sites={{id="capital",name="Capital",x=15,y=3,localRegion="crownreach",localSite="lookout",kind="capital"}},
    labels={{label="Crownreach",x=16,y=2,regionId="crownreach"}},
    objects={{id="gate",art="prop.arch",x=16,y=2}}, roads={{id="old_road"}}
}})
local atlas=assert(macro:canonicalMap())
assert(atlas.placedCount == 0 and atlas.labels[1].label == "Crownreach" and atlas.roads[1].id=="old_road")
assert(macro:sites(atlas.id)[1].localSite == "lookout")
local macroTile=macro:tile(atlas.id,16,3)
assert(macroTile.z == 2 and macroTile.regionId == "crownreach")
assert(macroTile.transition == "grass_water_4")
local edge=macro:tile(atlas.id,19,6)
assert(edge.eastRise == 32 and edge.southRise == 32)
local water=macro:tile(atlas.id,17,4)
assert(water.blocked and water.regionId == "crownreach")
assert(macro:tile(atlas.id,18,5).blocked == false)
local macroChunk=macro:chunk(atlas.id,0,0)
assert(macroChunk.objects[1].id == "gate" and macroChunk.objects[1].surfaceZ == 2)
local connected = {
    crownreach={
        id="crownreach",name="Capital",width=16,height=12,origin={x=1,y=4},zoneKind="city",
        default={ground="terrain.grass",z=2},spawn={x=8,y=5,zoom=0.6},light={252,246,233},
        sites={{id="market",name="Market",x=7,y=6}},
        links={{to="crownreach_outdoors",x=16,y=5,targetX=1,targetY=8}}
    },
    crownreach_outdoors={
        id="crownreach_outdoors",name="The Outlands",realmId="crownreach",width=32,height=18,
        origin={x=17,y=1},zoneKind="outdoor",default={ground="terrain.water",z=1},spawn={x=2,y=8},
        links={
            {to="crownreach",x=1,y=8,targetX=16,targetY=5},
            {to="crownreach_wilds",x=32,y=9,targetX=1,targetY=9}
        },
        sites={{id="ford",name="The Ford",x=4,y=8}},
        encounters={{
            id="road_patrol",name="Road patrol",kind="patrol",difficulty="moderate",minLevel=2,maxLevel=4,
            bounds={x=7,y=2,w=4,h=5}, suggestedSpawns={{x=8,y=3},{x=10,y=2}}
        }}
    },
    crownreach_wilds={
        id="crownreach_wilds",name="The Wilds",realmId="crownreach",width=48,height=18,
        origin={x=49,y=1},zoneKind="wilderness",default={ground="terrain.stone",z=1},spawn={x=2,y=9},
        links={{to="crownreach_outdoors",x=1,y=9,targetX=32,targetY=9}}
    }
}
local stream = Model.new(connected,{assets=cornerAssets,maxChunks=2,maxVisibleChunks=3})
local root, strip = stream:region("crownreach"), stream:realmMap("crownreach")
assert(#stream:regions()==1 and stream:regions()[1]==root and root.width==16)
assert(strip==stream:region("realm:crownreach") and strip.width==96 and strip.height==18)
assert(strip.realmId=="crownreach" and strip.spawn.x==8 and strip.spawn.y==8 and strip.light==root.light)
assert(stream.cacheCount==0)
local zones=stream:zones("crownreach")
assert(#zones==3 and zones[1]==root and zones[2].id=="crownreach_outdoors" and zones[3].id=="crownreach_wilds")
assert(#strip.zoneLabels==3 and strip.zoneLabels[2].name=="The Outlands")
assert(stream:linkAt(root.id,16,5).targetY==8)
assert(stream:linkAt(zones[2].id,1,8,root.id).targetX==16)
assert(stream:linkAt(zones[2].id,1,8,zones[3].id)==nil)

local sourceZone,sourceX,sourceY=stream:zoneAt(strip.id,16,8)
assert(sourceZone==root and sourceX==16 and sourceY==5)
local eastZone,eastX,eastY=stream:zoneAt(strip.id,16.51,8)
assert(eastZone==zones[2] and eastX==1 and eastY==8)
assert(stream:zoneAt(strip.id,16,1)==nil and stream:zoneAt("missing",16,8)==nil)
assert(stream:tile(strip.id,16,1)==nil)
local worldX,worldY=stream:zonePosition(strip.id,zones[2].id,4,8)
assert(worldX==20 and worldY==8)
assert(stream:zonePosition(strip.id,zones[2].id,35,8)==nil)
assert(stream:zonePosition(root.id,root.id,7,6)==7)
assert(#strip.sites==2 and strip.sites[2].id=="crownreach_outdoors:ford")
assert(strip.sites[2].zoneSite=="ford" and strip.sites[2].zoneId==zones[2].id)
assert(stream:sites(zones[2].id)[1].zoneSite=="ford")
assert(strip.sites[2].x==20 and strip.sites[2].y==8)

local view=stream:visible(strip.id,14,8,19,10)
assert(#view==2 and stream.cacheCount==2)
local westTile,eastTile=stream:tile(strip.id,16,8),stream:tile(strip.id,17,8)
assert(westTile.zoneId==root.id and eastTile.zoneId==zones[2].id)
assert(eastTile.regionId==root.id and eastTile.z==1)
assert(westTile.eastRise==16 and westTile.transition=="grass_water_6")
assert(stream:tile(strip.id,50,8).zoneId==zones[3].id and stream.cacheCount==2)
assert(#stream:visible(strip.id,1,1,strip.width,strip.height)<=3)
assert(stream.cacheCount<=2)

local localEncounter=stream:encounters(zones[2].id)[1]
local area=stream:encounterAt(strip.id,24,3)
assert(localEncounter.bounds.x==7 and area.bounds.x==23 and area.suggestedSpawns[1].x==24)
assert(area.zoneId==zones[2].id and area.zoneEncounter=="road_patrol" and area.maxLevel==4)
assert(stream:encounterAt(strip.id,30,3)==nil and stream:encounterAt(root.id,8,3)==nil)

connected.crownreach_wilds.links={}
local valid,issue=pcall(Model.new,connected)
assert(not valid and issue:find("reciprocal"),tostring(issue))
connected.crownreach_wilds.links={{to="crownreach_outdoors",x=1,y=9,targetX=32,targetY=9}}
connected.crownreach_outdoors.links[2].targetY=10
valid,issue=pcall(Model.new,connected)
assert(not valid and issue:find("align"),tostring(issue))
print("World model passed (surveys, atlas, streaming, reciprocal realm zones, encounters, transitions and elevation)")
