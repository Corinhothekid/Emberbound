local fixture = assert(loadfile(assert(arg[1],"Pass the official JSON fixture.")))()
local base = "AvarenneWorld.codea/"

local function readTab(tab)
    local file = assert(io.open(base..tab..".lua","rb"))
    local source = file:read("*a")
    file:close()
    return source
end

local function runtime(skip, legacy)
    local frame = {}
    local env = setmetatable({
        WIDTH=844, HEIGHT=390, DeltaTime=1/60,
        BEGAN=1, MOVING=2, ENDED=3, CANCELLED=4, CORNER=5, CENTER=6,
        asset={}
    }, {__index=_G})
    env._G = env
    env.load = function(source,name,mode,moduleEnv)
        return load(source,name,mode,moduleEnv or env)
    end
    env.text = function(value) frame[#frame+1]=tostring(value) end
    env.textSize = function(value) return #value*7,14 end
    for _,name in ipairs({"background","fill","rect","font","line","smooth","textMode","rectMode",
        "textWrapWidth","fontSize","noStroke","stroke","strokeWidth","noTint","tint","noFill",
        "sprite","spriteMode","pushStyle","popStyle"}) do
        env[name]=function() end
    end
    if legacy then
        env.supportedOrientations = function() error("Called legacy supportedOrientations") end
        env.displayMode = function() error("Called legacy displayMode") end
        env.LANDSCAPE_ANY,env.FULLSCREEN=1,2
    end
    for _,tab in ipairs(fixture.__tabs) do
        if not skip[tab] then
            assert(loadfile(base..tab..".lua","t",env))()
        end
    end
    return env,frame
end

local standard = runtime({},false)
assert(not standard.supportedOrientations and not standard.displayMode)
standard.setup()
assert(not standard.AW.Viewer.startupIssue and standard.AW.Viewer.zone.id=="caldrath_peaks")
standard.draw()

local legacy = runtime({},true)
legacy.setup()
assert(not legacy.AW.Viewer.startupIssue and legacy.AW.Viewer.zone.id=="caldrath_peaks")
legacy.draw()

for _,tab in ipairs({"Assets","WorldModel","WorldRender","Sunfields"}) do
    local missing,frame = runtime({[tab]=true},false)
    missing.setup()
    local issue=missing.AW.Viewer.startupIssue
    assert(type(issue)=="string" and issue:find(tab,1,true), "No startup issue for missing " .. tab)
    missing.draw()
    missing.draw()
    assert(table.concat(frame," "):find(tab,1,true), "Missing tab was not explained on screen: " .. tab)
    missing.touched({id=1,x=100,y=110,state=missing.BEGAN})
    missing.touched({id=1,x=100,y=110,state=missing.ENDED})
end

local withoutOverrides = runtime({AssetBindings=true},false)
withoutOverrides.setup()
assert(not withoutOverrides.AW.Viewer.startupIssue and withoutOverrides.AW.Viewer.map)

local incomplete = runtime({Assets=true},false)
local restored = {}
incomplete.readProjectTab = function(tab)
    restored[#restored+1]=tab
    if tab=="Assets" then return readTab(tab) end
end
assert(incomplete.AW.Assets==nil)
incomplete.setup()
assert(restored[1]=="Assets")
assert(incomplete.AW.Assets and not incomplete.AW.Viewer.startupIssue)
assert(incomplete.AW.Viewer.zone.id=="caldrath_peaks")
incomplete.draw()

local onDisk = runtime({Assets=true},false)
onDisk.asset = {path=base:gsub("/$","")}
onDisk.setup()
assert(onDisk.AW.Assets and not onDisk.AW.Viewer.startupIssue)
assert(onDisk.AW.Viewer.zone.id=="caldrath_peaks")

local adjacent = runtime({Assets=true},false)
adjacent.asset["Assets.lua"] = {source="\239\187\191"..readTab("Assets")}
adjacent.readText = function(key) return key and key.source end
adjacent.setup()
assert(adjacent.AW.Assets and not adjacent.AW.Viewer.startupIssue)

local broken = runtime({Assets=true},false)
broken.readProjectTab = function() return "local =" end
broken.setup()
assert(broken.AW.Viewer.startupIssue:find("Assets",1,true))
assert(type(broken.AW.Viewer.startupDetail)=="string")
broken.draw()

print("Startup passes without legacy APIs, with missing-tab diagnostics and with tab recovery.")
