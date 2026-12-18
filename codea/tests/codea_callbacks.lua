-- Drives the same setup/draw/touch/keyboard callbacks Codea calls.
-- Synthetic manifest data here exercises integration only.
WIDTH,HEIGHT,DeltaTime,ElapsedTime = 844,390,1/60,0
CORNER,CENTER = 0,1
BEGAN,MOVING,ENDED,CANCELLED = 0,1,2,3
RETURN,BACKSPACE = "\n","\b"
local fontHeight = 14
function fontSize(size) fontHeight=size end
function textSize(value) return #value*fontHeight*0.53,fontHeight end
local inert = {
    "background","rectMode","textMode","textWrapWidth","font","fill","stroke",
    "strokeWidth","rect","noStroke","text","pushStyle","popStyle","spriteMode",
    "noTint","tint","sprite","line","ellipse","noFill","showKeyboard","hideKeyboard"
}
for _,name in ipairs(inert) do _G[name]=function() end end

local saves={}
function readLocalData(key) return saves[key] end
function saveLocalData(key,value) saves[key]=value end
for _,tab in ipairs({"Main","AssetBindings","Assets","World","Render","Campaign","Combat","Dialogue","Interface"}) do
    dofile("Emberbound.codea/"..tab..".lua")
end
local game=EB.Game
setup()
assert(not game.ready)
draw()

local manifest={runtime={}}
for _,role in ipairs(EB.World.assetRoles(EB.World.build())) do
    local ground=role:find("^terrain%.")~=nil
    manifest.runtime[#manifest.runtime+1]={
        id=role, role=role, path="Runtime/"..role..".png",
        category=ground and "terrain" or "object",
        width=ground and 512 or 256,height=256
    }
end
local original=EB.Assets.new
EB.Assets.new=function()
    return original{
        readManifest=function() return "{}" end,
        decode=function() return manifest end,
        fileExists=function() return true end,
        readTexture=function() return {width=256,height=256} end
    }
end

local controls={}
local baseButton=EB.UI.button
EB.UI.button=function(label,x,y,w,h,...)
    controls[label]={x=x+w/2,y=y+h/2}
    baseButton(label,x,y,w,h,...)
end

local function frame(dt)
    DeltaTime=dt or 1/60
    ElapsedTime=ElapsedTime+DeltaTime
    controls={}
    draw()
end

local function tap(x,y)
    touched{id=1,x=x,y=y,state=BEGAN}
    touched{id=1,x=x,y=y,state=ENDED}
end

local function button(label)
    for _=1,24 do
        frame()
        local control=controls[label]
        if control then tap(control.x,control.y); return end
        local nextPage=controls.Next
        assert(nextPage,"Missing button "..label)
        tap(nextPage.x,nextPage.y)
    end
    error("Missing button "..label)
end

local function waitFor(check)
    for _=1,700 do
        frame(0.1)
        if check() then return end
    end
    error("Wait condition timed out")
end

local function navigate(label, transition)
    button("Locations")
    -- Resolve the intended row by the actual label positions captured by UI.text.
    local originalText=EB.UI.text
    local labelY
    local originalButton=EB.UI.button
    EB.UI.text=function(value,x,y,...)
        if value==label then labelY=y end
        originalText(value,x,y,...)
    end
    local target
    EB.UI.button=function(value,x,y,w,h,...)
        if labelY and (value=="Go" or value=="Talk") and math.abs(y+h/2-labelY)<21 then
            target={x=x+w/2,y=y+h/2}
        end
        originalButton(value,x,y,w,h,...)
    end
    for _=1,16 do
        frame()
        if target then break end
        labelY=nil
        local nextPage=assert(controls.Next,"No route shown for "..label)
        tap(nextPage.x,nextPage.y)
    end
    EB.UI.text,EB.UI.button=originalText,originalButton
    assert(target,"Could not locate "..label)
    tap(target.x,target.y)
    waitFor(transition)
end

setup()
assert(game.ready,table.concat(game.assets:report(),"\n"))
button("New cadet")
button("Edit")
for _=1,5 do keyboard(BACKSPACE) end
keyboard("Iris")
keyboard(RETURN)
-- Page 1 contains option cycling. Go to the last page before enrolling.
for _=1,3 do
    frame()
    local nextPage=controls.Next
    if nextPage then tap(nextPage.x,nextPage.y) end
end
button("Enroll")
assert(game.campaign.cadet.name=="Iris" and game.map.id=="academy")
frame()
local zoom=game.render.zoom
touched{id=1,x=350,y=225,state=BEGAN}
touched{id=2,x=470,y=225,state=BEGAN}
touched{id=2,x=490,y=225,state=MOVING}
touched{id=2,x=490,y=225,state=ENDED}
touched{id=1,x=350,y=225,state=ENDED}
assert(game.render.zoom>zoom)

navigate("General Cademir Valestryn",function() return game.panel=="dialogue" end)
button("Accept")
assert(game.campaign.quest=="accepted")
navigate("Combat Arena",function() return game.map.id=="arena" end)
navigate("Arena Marshal",function() return game.panel=="dialogue" end)
button("Begin")
waitFor(function() return game.battle and game.battle:active().team=="player" end)
button("Brace (1)")
assert(game.battle.byId.cadet.status.Guarded)
button("Shot (2)")
assert(game.battleAction=="shot")
button("End turn")
assert(game.battleAction==nil)
waitFor(function() return game.battle:active().team=="player" end)
assert(game.battle.round>=2)

-- Simulate relaunch at the pre-battle checkpoint.
dofile("Emberbound.codea/Main.lua")
game=EB.Game
setup()
button("Continue")
assert(game.campaign.cadet.name=="Iris" and game.map.id=="arena")
assert(game.campaign.quest=="accepted" and not game.battle)
print("Codea callbacks: diagnostics, creation, keyboard, zoom, NPC, travel, combat entry, controls and continue passed")

-- The included materials are explicitly selected and can resume the same save.
local terrainFrames, coverLabels = 0, 0
function sprite(image)
    if image.path and image.path:find("^OfficialTerrain/") then terrainFrames=terrainFrames+1 end
end
function text(value)
    if value=="Cover" or value=="Blocks sight" then coverLabels=coverLabels+1 end
end
EB.Assets.new=function(options)
    options.readManifest=function() return nil end
    options.readProjectTexture=function(_,path)
        if path:find("^OfficialTerrain/") then return {width=512,height=256,path=path} end
        return {width=384,height=384,path=path}
    end
    return original(options)
end
dofile("Emberbound.codea/Main.lua")
game=EB.Game
setup()
assert(not game.ready and not game.assets:resolve("terrain.stone_path",true))
button("Enable")
assert(game.ready and game.usingTerrain and not game.manifestReady)
assert(#game.assets.verified.bundledTerrainRoles==5 and #game.assets.verified.missingRoles>0)
button("Disable")
assert(not game.ready and not game.usingTerrain)
button("Enable")
button("Continue")
frame()
assert(game.campaign.cadet.name=="Iris" and game.map.id=="arena" and terrainFrames>0)
navigate("Arena Marshal",function() return game.panel=="dialogue" end)
button("Begin")
waitFor(function() return game.battle and game.battle:active().team=="player" end)
assert(coverLabels>0)
print("Codea callbacks: supplied terrain opt-in, disabled mode, saved campaign and arena overlays passed")
