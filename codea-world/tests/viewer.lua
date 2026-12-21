local official = assert(loadfile(assert(arg[1],"Pass the official JSON fixture.")))()
local base = "AvarenneWorld.codea/"
for _,tab in ipairs(official.__tabs) do
    dofile(base..tab..".lua")
end

WIDTH,HEIGHT,DeltaTime=844,390,1/60
BEGAN,MOVING,ENDED,CANCELLED=1,2,3,4
CORNER,CENTER=6,7
local drawCalls,loaded={},{}
local fontHeight=14
function fontSize(value) fontHeight=value end
function textSize(label) return #label*fontHeight*0.5,fontHeight end
function text(label,x,y) drawCalls[label]={x=x,y=y} end
function sprite(image) if image.path then loaded[image.path]=true end end
for _,key in ipairs({"background","fill","line","font","smooth","textMode","rectMode",
    "textWrapWidth","noStroke","rect","stroke","strokeWidth","noTint","tint","noFill",
    "spriteMode","pushStyle","popStyle"}) do
    _G[key]=function() end
end

local new=AW.Assets.new
AW.Assets.new=function(options)
    options.roots={{key="Pack",label="Codea Documents fixture"}}
    options.projectRoot="Viewer"
    options.readFile=function(_,path)
        if official[path] then return path end
        return path:match("^OfficialData/(.+)")
    end
    options.decode=function(path) return assert(official[path],path) end
    options.fileExists=function() return true end
    options.readTexture=function(root,path)
        assert(root=="Pack")
        return {path=path}
    end
    return new(options)
end

local function touch(id,x,y,state) touched({id=id,x=x,y=y,state=state}) end
local function click(label)
    for _=1,25 do
        drawCalls={}
        draw()
        local place=drawCalls[label]
        if place then
            touch(1,place.x+2,place.y+3,BEGAN)
            touch(1,place.x+2,place.y+3,ENDED)
            return
        end
        local nextButton=assert(drawCalls.Next,"Cannot find "..label)
        touch(1,nextButton.x+2,nextButton.y+3,BEGAN)
        touch(1,nextButton.x+2,nextButton.y+3,ENDED)
    end
    error("Cannot find "..label)
end

setup()
local viewer=AW.Viewer
assert(viewer.startupIssue == nil)
assert(viewer.zone.id=="caldrath_peaks" and viewer.map.id=="realm:caldrath_peaks")
assert(viewer.artReady and viewer.assets.verified.runtime==359 and viewer.assets.verified.materials==48)
assert(viewer.model:canonicalMap(),viewer.geographyIssue)
assert(#viewer.model:regions()==7)
local source=official["world_map.json"]
local atlas=viewer.model:canonicalMap()
assert(#atlas.sites==#source.locations and #atlas.roads==#source.routes)
assert(#atlas.labels==7 and #atlas.boundaries==0)
for _,road in ipairs(atlas.roads) do
    local path=road.centerline
    for i=2,#path do
        assert(math.abs(path[i][1]-path[i-1][1])+math.abs(path[i][2]-path[i-1][2])==1,
            "Non-contiguous route at "..road.id)
    end
end
for _,site in ipairs(atlas.sites) do
    local exact
    for _,localSite in ipairs(viewer.model:sites(site.localRegion)) do
        if localSite.id==site.localSite then exact=localSite; break end
    end
    assert(exact and exact.name==site.name,"No exact detailed site for "..site.id)
end
for _,realm in ipairs(viewer.model:regions()) do
    local occupied={}
    for _,chunk in ipairs(viewer.model:visible(realm.id,1,1,realm.width,realm.height)) do
        for _,object in ipairs(chunk.objects) do
            local meta=viewer.assets:resolve(object.art,true)
            if meta and meta.category=="building" then
                for _,cell in ipairs(object.footprint or {}) do
                    local key=cell.y*realm.width+cell.x
                    assert(not occupied[key],realm.id.." overlaps "..object.id.." with "..tostring(occupied[key]))
                    occupied[key]=object.id
                end
            end
        end
    end
    for _,point in ipairs(realm.points or {}) do
        local tile=viewer.model:tile(realm.id,point.x,point.y)
        assert(tile and not tile.blocked,realm.id.." has a blocked reserved point at "..point.siteId)
    end
end

local totalZones,totalEncounters=0,0
local model=viewer.model
for _,realm in ipairs(model:regions()) do
    local map=model:realmMap(realm.id)
    local zones=model:zones(realm.id)
    local kinds={}
    assert(#zones>=3 and #map.zoneLabels==#zones)
    for _,zone in ipairs(zones) do
        local size=({campus=128,city=128,outdoor=192,wilderness=256})[zone.zoneKind]
        assert(size and zone.width>=size and zone.height>=size,zone.id.." violates its minimum size")
        assert(model:tile(zone.id,zone.spawn.x,zone.spawn.y).blocked~=true,zone.id.." spawn is blocked")
        if zone.zoneKind=="campus" then assert(#model:encounters(zone.id)==0,"The Academy must stay free of encounter areas") end
        totalZones=totalZones+1
        for _,link in ipairs(zone.links) do
            local x,y=model:zonePosition(map.id,zone.id,link.x,link.y)
            local bx,by=model:zonePosition(map.id,link.to,link.targetX,link.targetY)
            local first,second=model:tile(map.id,x,y),model:tile(map.id,bx,by)
            assert(math.abs(x-bx)+math.abs(y-by)==1 and first.z==second.z
                and not first.blocked and not second.blocked,zone.id.." has an obstructed seam")
        end
        for _,area in ipairs(model:encounters(zone.id)) do
            totalEncounters=totalEncounters+1
            kinds[area.kind]=true
            assert(area.bounds.w>=12 and area.bounds.h>=12 and #area.suggestedSpawns>0,
                zone.id.." "..area.id.." needs more encounter space or spawn points")
            for _,spawn in ipairs(area.suggestedSpawns) do
                local tile=model:tile(zone.id,spawn.x,spawn.y)
                assert(tile and not tile.blocked,zone.id.." "..area.id.." spawn blocked at "..spawn.x..","..spawn.y)
            end
        end
    end
    for _,kind in ipairs({"low","high","rare","elite","group","wandering","dungeon","boss"}) do
        assert(kinds[kind],realm.id.." missing encounter type "..kind)
    end
end

dofile("tests/caldrath.lua")(model,viewer.assets)

draw()
assert(next(loaded),"Viewer never rendered a Runtime sprite")
assert(not viewer.render.stats.overview,"The courtyard should open at terrain inspection zoom")
local function checkCourtyardFocus()
    local map=viewer.map
    local courtyard=assert(map.grandCourtyard)
    for _,site in ipairs(map.sites) do
        if site.id==courtyard.siteId then
            local x,y=viewer.render:worldToScreen(site.x,site.y,courtyard.z)
            assert(x==WIDTH/2 and y==HEIGHT/2,"Academy did not focus on the Grand Courtyard")
            return
        end
    end
    error("Composite map lost the Grand Courtyard jump")
end
checkCourtyardFocus()
WIDTH,HEIGHT=1366,1024
click("Academy")
draw()
checkCourtyardFocus()
assert(not viewer.render.stats.overview,"The courtyard should open at terrain inspection zoom on iPad")
WIDTH,HEIGHT=844,390
click("Academy")
local zoom=viewer.render.zoom
touch(1,350,235,BEGAN)
touch(2,470,235,BEGAN)
touch(2,500,235,MOVING)
touch(2,500,235,ENDED)
touch(1,350,235,ENDED)
assert(viewer.render.zoom>zoom)
local x=viewer.render.cameraX
touch(1,350,235,BEGAN)
touch(1,400,235,MOVING)
touch(1,400,235,ENDED)
assert(viewer.render.cameraX<x)
click("Layers")
click("Encounter boundaries")
click("Suggested encounter levels")
assert(viewer.layers.encounters and viewer.layers.levels)
click("Isometric grid")
assert(viewer.layers.grid)
click("Collision footprints")
assert(viewer.layers.collision)
click("Dragon landing footprints")
assert(viewer.layers.landingFootprints)
click("Close")
click("Realms")
click("Avarenne overview")
assert(viewer.map.id=="avarenne")
click("Sites")
click("Seabreak")
assert(viewer.zone.id=="stormreach_coast")
click("Academy")
assert(viewer.zone.id=="caldrath_peaks")
checkCourtyardFocus()
click("Sites")
click("Grand Courtyard")
checkCourtyardFocus()
local academyMap=viewer.map
local gate=viewer.zone.links[1]
local gx,gy=model:zonePosition(academyMap.id,viewer.zone.id,gate.x,gate.y)
viewer.render:setZoom(0.6)
viewer.render:focus(gx,gy,model:tile(academyMap.id,gx,gy).z,true)
draw()
touch(1,360,224,BEGAN)
touch(1,314,247,MOVING)
touch(1,314,247,ENDED)
draw()
assert(viewer.map==academyMap and viewer.zone.id==gate.to,"Pan across the academy seam changed scenes or missed the zone")
click("Zones")
click("Realm overview")
draw()
assert(viewer.render.stats.overview and viewer.render.stats.chunks==0)
click("Realms")
click("Sunfields")
assert(viewer.zone.id=="sunfields")
click("Zones")
click("Watermeadows  192×192")
assert(viewer.zone.id=="sunfields_watermeadows")
click("Reset")
local zx,zy=model:zonePosition(viewer.map.id,viewer.zone.id,viewer.zone.spawn.x,viewer.zone.spawn.y)
local tx,ty=viewer.render:worldToScreen(zx,zy,model:tile(viewer.map.id,zx,zy).z)
assert(tx==WIDTH/2 and ty==HEIGHT/2)
assert(viewer.model.cacheCount<=64)
assert(not setupGame and not EB)
print(("Viewer passes with %d zones, %d encounter areas, official artwork metadata and mocked Codea drawing.")
    :format(totalZones,totalEncounters))
