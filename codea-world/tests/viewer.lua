local official = assert(loadfile(assert(arg[1],"Pass the official JSON fixture.")))()
local base = "AvarenneWorld.codea/"
for _,tab in ipairs({"Main","AssetBindings","Assets","WorldModel","WorldRender","Atlas",
    "PaletteBindings","RealmPalettes","Crownreach","Caldrath","Frostveil","Thornwood",
    "Stormreach","Sunfields","Ashen"}) do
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
assert(viewer.map.id=="caldrath_peaks")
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

draw()
assert(next(loaded),"Viewer never rendered a Runtime sprite")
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
click("Isometric grid")
assert(viewer.layers.grid)
click("Collision footprints")
assert(viewer.layers.collision)
click("Close")
click("Realms")
click("Avarenne overview")
assert(viewer.map.id=="avarenne")
click("Sites")
click("Seabreak")
assert(viewer.map.id=="stormreach_coast")
click("Academy")
assert(viewer.map.id=="caldrath_peaks")
click("Realms")
click("Sunfields")
assert(viewer.map.id=="sunfields")
click("Reset")
local tx,ty=viewer.render:worldToScreen(viewer.map.spawn.x,viewer.map.spawn.y,
    viewer.model:tile(viewer.map.id,viewer.map.spawn.x,viewer.map.spawn.y).z)
assert(tx==WIDTH/2 and ty==HEIGHT/2)
assert(viewer.model.cacheCount<=64)
assert(not setupGame and not EB)
print("Viewer passes with the supplied map, palettes and manifest plus mocked Codea drawing.")
