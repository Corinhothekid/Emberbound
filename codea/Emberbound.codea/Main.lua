EB = EB or {}

local Game = {}
EB.Game = Game

local function entry(label, detail, buttons)
    return {label=label,detail=detail,buttons=buttons}
end

local function notify(message)
    Game.notice = message
    Game.noticeUntil = (ElapsedTime or 0)+5
end

local function panel(id)
    Game.panel, Game.page = id, 1
    Game.route, Game.arrival = nil, nil
    local hero=Game.hero
    if hero then hero.renderX,hero.renderY,hero.renderZ=hero.x,hero.y,hero.z end
end

local function close()
    panel(nil)
end

local function modal(title, subtitle, rows, onClose)
    EB.UI.modal(title,subtitle,rows,onClose,Game.page,function(page) Game.page=page end)
end

local function persist(quiet)
    local ok, message = Game.campaign:save()
    if not ok then
        notify("Save unavailable. "..tostring(message or "Try again."))
    elseif not quiet then
        notify("Progress saved.")
    end
    return ok
end

local function position(mapId, x, y, remember)
    local map = Game.maps[mapId]
    local cell = map and EB.World.cell(map,x,y)
    if not cell or not EB.World.walkable(map,x,y) or EB.World.blockedByNpc(map,x,y) then
        map = map or Game.maps.academy
        x,y = map.spawn.x,map.spawn.y
        cell = EB.World.cell(map,x,y)
    end
    Game.map = map
    Game.route,Game.arrival = nil,nil
    local cadet = Game.campaign.cadet
    Game.hero = {id="cadet",name=cadet.name,x=x,y=y,z=cell.z,
        renderX=x,renderY=y,renderZ=cell.z,art="character.cadet",appearance=cadet}
    Game.actors = {Game.hero}
    for _,npc in ipairs(map.npcs) do Game.actors[#Game.actors+1]=npc end
    Game.render:focus(x,y,cell.z,true)
    Game.campaign:setLocation(map.id,x,y)
    if remember then persist(true) end
end

local function beginCampaign(campaign)
    Game.campaign = campaign
    local spot=campaign.location
    position(spot.map,spot.x,spot.y)
    close()
end

local function walkTo(x,y,arrival,useAdjacent)
    local hero,map = Game.hero,Game.map
    local function taken(xx,yy) return EB.World.blockedByNpc(map,xx,yy) end
    local path
    if useAdjacent then
        path = EB.World.closestTarget(map,hero.x,hero.y,x,y,taken)
    else
        path = EB.World.path(map,hero.x,hero.y,x,y,taken)
    end
    if not path then notify("No walkable route."); return end
    Game.route,Game.arrival,Game.pathIndex,Game.walkStep = path,arrival,1,0
    hero.renderX,hero.renderY,hero.renderZ=hero.x,hero.y,hero.z
end

local function travel(exit)
    walkTo(exit.x,exit.y,function()
        position(exit.target,exit.spawn.x,exit.spawn.y,true)
    end,not EB.World.walkable(Game.map,exit.x,exit.y))
end

local function talk(npc)
    walkTo(npc.x,npc.y,function()
        Game.speaker = npc
        panel("dialogue")
    end,true)
end

local function stepWalk(dt)
    local route,hero = Game.route,Game.hero
    if not route then return end
    local nextCell = route[Game.pathIndex]
    if not nextCell then
        local arrived = Game.arrival
        Game.route,Game.arrival = nil,nil
        if arrived then arrived()
        elseif #route>0 then persist(true) end
        return
    end
    Game.walkStep = math.min(1,Game.walkStep+dt*7)
    local t = Game.walkStep
    hero.renderX = hero.x+(nextCell.x-hero.x)*t
    hero.renderY = hero.y+(nextCell.y-hero.y)*t
    local z = EB.World.cell(Game.map,nextCell.x,nextCell.y).z
    hero.renderZ = hero.z+(z-hero.z)*t
    if t==1 then
        hero.x,hero.y,hero.z = nextCell.x,nextCell.y,z
        Game.campaign:setLocation(Game.map.id,hero.x,hero.y)
        Game.pathIndex,Game.walkStep = Game.pathIndex+1,0
    end
end

local function apply(method, ...)
    local ok,message = method(Game.campaign,...)
    local saved = not ok or persist(true)
    if message and saved then notify(message) end
    return ok
end

local function startBattle()
    local ready,message = Game.campaign:battleReady()
    if not ready then notify(message or "Report to General Valestryn first."); return end
    close()
    Game.battle = EB.Combat.training(Game.map,Game.campaign)
    Game.battleAction,Game.aiClock,Game.result = nil,0,nil
    Game.explorationZoom=Game.render.zoom
    Game.render:fit(Game.map,120)
end

local function endBattle()
    Game.battle,Game.battleAction,Game.result = nil,nil,nil
    Game.render.zoom=Game.explorationZoom
    local pos = Game.campaign.location
    position(pos.map,pos.x,pos.y)
    close()
end

local function relation(campaign,id)
    local value = campaign.relationships[id]
    return type(value)=="number" and value or 0
end

local function drawDialogue()
    local npc,c = Game.speaker,Game.campaign
    local line=EB.Dialogue[npc.id] or {npc.name,npc.dialogue or "Welcome to Emberbound Academy."}
    local rows={}
    if npc.id=="cademir" then
        if c.quest=="offered" then
            rows[#rows+1]=entry("First Formation","Complete the Basalt Court assessment.",
                {{"Accept",function() apply(c.acceptQuest); close() end}})
        elseif c.quest=="victorious" then
            rows[#rows+1]=entry("First Formation","Report your assessment result.",
                {{"Claim",function() apply(c.claimQuest); close() end}})
        elseif c.quest=="complete" then
            rows[#rows+1]=entry("First Formation complete","The assessment is on your cadet record.")
        else
            rows[#rows+1]=entry("First Formation active","Speak to the marshal in the combat arena.")
        end
    elseif npc.id=="arena_marshal" then
        local ready, message = c:battleReady()
        rows[1]=entry("Basalt Court",ready and "Enter the ring with your current squad."
            or message or "Speak to General Valestryn for your assignment.",{{"Begin",ready and startBattle or nil}})
    elseif npc.id=="merchant" then
        rows[1]=entry("Quartermaster's stock","Buy equipment and workbench materials.",{{"Browse",function() panel("merchant") end}})
        rows[2]=entry("Workbench","Use materials in your inventory.",{{"Craft",function() panel("craft") end}})
    elseif npc.id=="healer" then
        rows[1]=entry("Infirmary","Training injuries are cleared between assessments.")
    elseif EB.Campaign.companions[npc.id] then
        local joined=false
        for _,id in ipairs(c.squad) do if id==npc.id then joined=true end end
        rows[1]=entry("Squad",joined and "Assigned to your squad." or "Available for a training assignment.",
            {{joined and "Dismiss" or "Recruit",function() apply(c.toggleCompanion,npc.id) end}})
        rows[2]=entry("Cadet ties", "Trust "..relation(c,npc.id),
            {{"Talk",function()
                apply(c.bond,npc.id,1,"greeting."..npc.id)
            end}})
    end
    modal(line[1],line[2],rows,close)
end

local function drawCadet()
    local c,def = Game.campaign,EB.Campaign
    local rows={entry("Level "..c.cadet.level.."  ·  "..c.cadet.xp.." XP",c.cadet.realm.."  ·  First year  ·  Unbonded")}
    local ids = {}
    for id in pairs(c.inventory) do ids[#ids+1]=id end
    table.sort(ids)
    for _,id in ipairs(ids) do
        local item=def.items[id]
        if item and c.inventory[id]>0 then
            local equipped=item.slot and c.equipment[item.slot]==id
            rows[#rows+1]=entry(item.name.." ×"..c.inventory[id],item.description,
                item.slot and {{equipped and "Equipped" or "Equip",
                    not equipped and function() apply(c.equip,id) end or nil,equipped}} or nil)
        end
    end
    modal(c.cadet.name,"Inventory  ·  "..c.coins.." marks",rows,close)
end

local function drawSquad()
    local c,def=Game.campaign,EB.Campaign
    local rows={}
    for _,id in ipairs(c.squad) do
        local mate=def.companions[id]
        rows[#rows+1]=entry(mate.name,mate.role.."  ·  Trust "..relation(c,id),
            {{"Dismiss",function() apply(c.toggleCompanion,id) end}})
    end
    if #rows==0 then rows[1]=entry("No companions assigned","Speak with cadets in the academy to recruit them.") end
    modal("Squad","Companions act on their own turns during assessments.",rows,close)
end

local function drawVendor(crafting)
    local c,def=Game.campaign,EB.Campaign
    local rows={}
    for _,id in ipairs(crafting and def.recipes or def.merchant) do
        local item=def.items[id]
        local detail=item.description
        if crafting then
            local cost={}
            for material,count in pairs(def.recipeMaterials[id]) do
                cost[#cost+1]=count.."× "..def.items[material].name
            end
            table.sort(cost)
            detail=table.concat(cost,", ")
        else
            detail=item.price.." marks  ·  "..detail
        end
        rows[#rows+1]=entry(item.name,detail,{{crafting and "Craft" or "Buy",function()
            apply(crafting and c.craft or c.buy,id)
        end}})
    end
    modal(crafting and "Workbench" or "Quartermaster",c.coins.." marks",rows,function() panel("dialogue") end)
end

local quests = {
    offered="Speak to General Valestryn in the Training Courtyard.",
    accepted="Speak to the marshal in the Combat Arena and win the assessment.",
    victorious="Return to General Valestryn to report your victory.",
    complete="Assessment completed and rewards claimed."
}
local function drawJournal()
    local c=Game.campaign
    local rows={entry("First Formation",quests[c.quest]),
        entry("Selection Day","Dragon bonding opens after completion of the first academic year.")}
    local ids={}
    for id in pairs(c.reputation) do ids[#ids+1]=id end
    table.sort(ids)
    for _,id in ipairs(ids) do rows[#rows+1]=entry(id,"Reputation "..c.reputation[id]) end
    modal("Journal",Game.map.name,rows,close)
end

local function drawLocations()
    local rows={}
    for _,exit in ipairs(Game.map.exits) do
        rows[#rows+1]=entry(exit.label,nil,{{"Go",function() close(); travel(exit) end}})
    end
    for _,npc in ipairs(Game.map.npcs) do
        rows[#rows+1]=entry(npc.name,nil,{{"Talk",function() close(); talk(npc) end}})
    end
    modal(Game.map.name,"Choose a destination or a person to approach.",rows,close)
end

local function openKeyboard()
    Game.typing=true
    if showKeyboard then showKeyboard() end
end

local function drawCreation()
    local def,profile = EB.Campaign,Game.profile
    local rows={entry("Name",profile.name,{{"Edit",openKeyboard}})}
    for _,option in ipairs(def.options) do
        local function cycle(direction)
            local idx=1
            for i,value in ipairs(option.values) do if profile[option.key]==value then idx=i; break end end
            profile[option.key]=option.values[(idx-1+direction)%#option.values+1]
        end
        rows[#rows+1]=entry(option.label,profile[option.key],{{"Previous",function() cycle(-1) end},{"Next",function() cycle(1) end}})
    end
    local total=0
    for _,attribute in ipairs(def.attributes) do total=total+profile.attributes[attribute.key] end
    for _,attribute in ipairs(def.attributes) do
        local key=attribute.key
        local value=profile.attributes[key]
        rows[#rows+1]=entry(attribute.label,value,
            {{"–",value>def.attributeMin and function() profile.attributes[key]=value-1 end or nil},
             {"+",value<def.attributeMax and total<def.attributePoints and function() profile.attributes[key]=value+1 end or nil}})
    end
    rows[#rows+1]=entry("Begin first year","Allocate all six attribute points.",{{"Enroll",total==def.attributePoints and function()
        local campaign,message = def.new(profile)
        if not campaign then notify(message or "Check your cadet settings."); return end
        if hideKeyboard then hideKeyboard() end
        Game.typing=false
        beginCampaign(campaign)
        persist(true)
    end or nil}})
    local subtitle
    if Game.typing then subtitle="Editing name. Press Return to finish."
    elseif Game.page<=2 then subtitle="Appearance details use matching official artwork when available."
    else subtitle=(def.attributePoints-total).." attribute points available." end
    modal("Create a cadet",subtitle,
        rows,function() if hideKeyboard then hideKeyboard() end; Game.typing=false; panel("title") end)
end

local function loadWorld(bundledTerrain)
    Game.assets = EB.Assets.new({bundledTerrain=bundledTerrain})
    Game.manifestReady = Game.assets:load() and true or false
    Game.maps,Game.mapError,Game.usingTerrain = nil,nil,bundledTerrain
    Game.ready = false
    if Game.manifestReady or bundledTerrain then
        local ok,maps = pcall(EB.World.build,Game.assets)
        if ok then
            Game.maps=maps
            Game.assets:audit(EB.World.assetRoles(maps))
            Game.ready=true
        else
            Game.mapError=tostring(maps)
        end
    end
    Game.render = EB.Render.new(Game.assets)
end

local function drawAssets()
    local rows={}
    if Game.mapError then rows[#rows+1]=entry("Academy layout could not load.",Game.mapError) end
    for _,message in ipairs(Game.assets:report()) do
        rows[#rows+1]=entry(message)
    end
    if #rows==0 then rows[1]=entry("No issues reported.") end
    modal("Asset diagnostics","EmberboundWorldAssets in Codea Documents",rows,function()
        if Game.campaign then close() else panel("title") end
    end)
end

local function newCadet()
    Game.profile=EB.Campaign.defaultProfile()
    panel("creation")
end

local function confirmNew()
    modal("Start over?","Enrolling a new cadet replaces the current campaign.",
        {entry(Game.saved.cadet.name,"Your current saved cadet.",{{"Create new",newCadet}})},
        function() panel("title") end)
end

local function drawTitle()
    local rows = {
        entry("Emberbound Academy","Create a first-year cadet.",{{"New cadet",Game.ready
            and (Game.saved and function() panel("new_game") end or newCadet) or nil}}),
        entry("Saved cadet",Game.saved and Game.saved.cadet.name or Game.saveMessage or "No save is available.",{{"Continue",
            Game.ready and Game.saved and function() beginCampaign(Game.saved) end or nil}}),
        entry("Official world artwork",Game.manifestReady and "Manifest indexed." or "Open diagnostics to check the world pack.",
            {{"Diagnostics",function() panel("assets") end}})
    }
    if not Game.usingTerrain then
        rows[#rows+1]=entry("Supplied terrain", "Use included ground tiles where Runtime ground art is unavailable.",
            {{"Enable",function() loadWorld(true) end}})
    else
        rows[#rows+1]=entry("Supplied terrain enabled", "Remaining artwork gaps are listed in Diagnostics.",
            {{"Disable",function() loadWorld(false) end}})
    end
    modal("Emberbound",Game.saved and Game.saveMessage or "First Formation",rows)
end

local function battleActors()
    return Game.battle and Game.battle.units or nil
end

local function updateBattle(dt)
    local battle=Game.battle
    if battle.outcome then
        if not Game.result then
            Game.result=battle.outcome
            apply(Game.campaign.recordBattle,Game.result)
        end
        return
    end
    local actor=battle:active()
    if actor and actor.team~="player" then
        Game.aiClock=Game.aiClock+dt
        if Game.aiClock>=0.38 then
            Game.aiClock=0
            battle:stepAI()
        end
    else
        Game.aiClock=0
    end
end

local function drawBattleControls()
    local ui,battle=EB.UI,Game.battle
    local actor=battle:active()
    local m=ui.margin
    local w = WIDTH-2*m
    ui.panel(m,HEIGHT-84,w,73)
    ui.text("Basalt Court  ·  Round "..battle.round,m+10,HEIGHT-33,nil,ui.size+2)
    local turn=actor and (actor.name.."  ·  "..actor.ap.."/"..actor.maxAp.." AP") or ""
    if actor then
        local statuses={}
        for status in pairs(actor.status) do statuses[#statuses+1]=status end
        table.sort(statuses)
        if #statuses>0 then turn=turn.."  ·  "..table.concat(statuses,", ") end
    end
    ui.text(turn,m+10,HEIGHT-57,w-20,ui.size,true)
    local order={}
    for offset=0,#battle.units-1 do
        local unit=battle.units[(battle.turn-1+offset)%#battle.units+1]
        if unit.hp>0 then order[#order+1]=unit.name:match("^%S+") end
    end
    ui.text(table.concat(order,"  ›  "),m+10,HEIGHT-77,w-20,ui.size-2,true)
    if Game.result then
        local victory=Game.result=="victory"
        modal(victory and "Assessment passed" or "Assessment ended",
            victory and "Report to General Valestryn to claim your quest reward." or "Speak to the marshal when you are ready to try again.",
            {entry(victory and "Return to the academy" or "Return to the marshal",nil,{{"Return",endBattle}})})
        return
    end
    local log = Game.battleAction and "Tap a highlighted target." or battle.log[#battle.log]
    if log then
        ui.panel(m,57,w,26)
        ui.text(tostring(log),m+8,62,w-16,ui.size-1,true)
    end
    if not actor or actor.team~="player" then return end
    local actions=battle:actions()
    local count=#actions+2
    local bw=(w-(count-1)*5)/count
    ui.button("Move",m,10,bw,42,function() Game.battleAction=nil end,not Game.battleAction)
    for i,action in ipairs(actions) do
        local available=action.available
        local name=action.name.." ("..(action.cooldown>0 and "CD "..action.cooldown or action.cost) ..")"
        ui.button(name,m+i*(bw+5),10,bw,42,available and function()
            if action.self then
                local ok,message=battle:act(action.id,actor.id)
                if not ok then notify(message) end
                Game.battleAction=nil
            else
                Game.battleAction=action.id
            end
        end or nil,Game.battleAction==action.id)
    end
    ui.button("End turn",m+(count-1)*(bw+5),10,bw,42,function()
        Game.battleAction=nil
        battle:endTurn()
    end)
end

local function drawMapControls()
    local ui=EB.UI
    local m=ui.margin
    ui.panel(m,HEIGHT-53,math.min(430,WIDTH-2*m),43)
    ui.text(Game.map.name,m+10,HEIGHT-(Game.usingTerrain and 32 or 42),
        math.min(410,WIDTH-2*m-20),ui.size+3)
    if Game.usingTerrain then
        ui.text("Supplied terrain enabled",m+10,HEIGHT-48,nil,ui.size-2,true)
    end
    local labels={{"Locations","locations"},{"Journal","journal"},{"Squad","squad"},
        {"Inventory","cadet"},{"Assets","assets"},{"Save",nil}}
    local w=(WIDTH-2*m-5*(#labels-1))/#labels
    for i,item in ipairs(labels) do
        ui.button(item[1],m+(i-1)*(w+5),10,w,42,function()
            if item[2] then panel(item[2]) else persist(false) end
        end)
    end
end

local screens={title=drawTitle,new_game=confirmNew,creation=drawCreation,assets=drawAssets,dialogue=drawDialogue,
    journal=drawJournal,cadet=drawCadet,squad=drawSquad,locations=drawLocations,
    merchant=function() drawVendor(false) end,craft=function() drawVendor(true) end}

function setup()
    if supportedOrientations and LANDSCAPE_ANY then supportedOrientations(LANDSCAPE_ANY) end
    if displayMode and FULLSCREEN then displayMode(FULLSCREEN) end
    loadWorld(false)
    Game.saved,Game.saveMessage = EB.Campaign.load()
    Game.touches = {}
    panel("title")
end

function draw()
    background(16,16,22)
    local dt=math.min(DeltaTime or 0,0.1)
    if Game.campaign then
        if Game.battle then
            updateBattle(dt)
            local actor=Game.battle:active()
            local highlights={}
            if actor and actor.team=="player" then
                if Game.battleAction then
                    for _,unit in ipairs(Game.battle.units) do
                        if Game.battle:preview(Game.battleAction,unit.id) then
                            highlights[#highlights+1]={x=unit.x,y=unit.y,color={238,149,102,225}}
                        end
                    end
                else
                    highlights=Game.battle:reachable()
                end
            end
            Game.render:draw(Game.map,battleActors(),{
                labels=true,healthBars=true,activeId=actor and actor.id,highlights=highlights,
                terrainLabels=Game.usingTerrain})
        else
            if not Game.panel then stepWalk(dt) end
            local hero=Game.hero
            Game.render:focus(hero.renderX,hero.renderY,hero.renderZ)
            Game.render:update(dt)
            Game.render:draw(Game.map,Game.actors,{focus=hero,labels=true,exits=true})
        end
    end
    EB.UI.begin()
    if Game.panel then
        screens[Game.panel]()
    elseif Game.battle then
        drawBattleControls()
    elseif Game.campaign then
        drawMapControls()
    end
    if Game.notice and (ElapsedTime or 0)<Game.noticeUntil then
        local ui=EB.UI
        local x,w=ui.margin,WIDTH-ui.margin*2
        local yy=Game.panel and 0 or 84
        ui.panel(x,yy,w,27)
        ui.text(Game.notice,x+8,yy+5,w-16,ui.size-1)
    end
end

local function tapBattle(x,y)
    local battle=Game.battle
    if Game.result then return end
    local unit=battle:active()
    if not unit or unit.team~="player" then return end
    local cell=Game.render:pick(Game.map,x,y)
    if Game.battleAction then
        local target=Game.render:pickActor(battle.units,x,y)
        if not target and cell then
            for _,candidate in ipairs(battle.units) do
                if candidate.hp>0 and candidate.x==cell.x and candidate.y==cell.y then target=candidate; break end
            end
        end
        if not target then notify("Choose a target."); return end
        local ok,reason=battle:act(Game.battleAction,target.id)
        if ok then Game.battleAction=nil else notify(reason or "Action unavailable.") end
    elseif cell then
        local ok,reason=battle:move(cell.x,cell.y)
        if not ok then notify(reason or "Tile is out of reach.") end
    end
end

local function tapMap(x,y)
    local map=Game.map
    local npc=Game.render:pickActor(map.npcs,x,y)
    if npc then talk(npc); return end
    local labeledExit=Game.render:pickExit(x,y)
    if labeledExit then travel(labeledExit); return end
    local cell=Game.render:pick(map,x,y)
    if not cell then return end
    for _,exit in ipairs(map.exits) do
        if cell.x==exit.x and cell.y==exit.y then travel(exit); return end
    end
    walkTo(cell.x,cell.y)
end

local function pinch()
    local a,b
    for _,touch in pairs(Game.touches) do
        if not a then a=touch elseif not b then b=touch else return end
    end
    if not b then Game.pinch=nil; return end
    a.gesture,b.gesture=true,true
    local distance=math.sqrt((a.x-b.x)^2+(a.y-b.y)^2)
    if distance>8 then
        if Game.pinch and not Game.panel and Game.campaign and not Game.result then
            Game.render:zoomAt(distance/Game.pinch,(a.x+b.x)/2,(a.y+b.y)/2)
        end
        Game.pinch=distance
    end
end

function touched(touch)
    if touch.state==BEGAN then
        Game.touches[touch.id]={x=touch.x,y=touch.y,startX=touch.x,startY=touch.y}
        pinch()
    elseif touch.state==MOVING then
        local tracked=Game.touches[touch.id]
        if not tracked then return end
        local dx,dy=touch.x-tracked.x,touch.y-tracked.y
        tracked.x,tracked.y=touch.x,touch.y
        if math.abs(touch.x-tracked.startX)+math.abs(touch.y-tracked.startY)>14 then
            tracked.drag=true
        end
        pinch()
        if tracked.drag and not tracked.gesture and Game.battle and not Game.result then
            Game.render:pan(dx,dy)
        end
    elseif touch.state==ENDED or touch.state==CANCELLED then
        local tracked=Game.touches[touch.id]
        Game.touches[touch.id]=nil
        Game.pinch=nil
        if touch.state~=ENDED or not tracked or tracked.gesture or tracked.drag then return end
        if EB.UI.tap(touch.x,touch.y) or Game.panel or not Game.campaign then return end
        if Game.battle then tapBattle(touch.x,touch.y) else tapMap(touch.x,touch.y) end
    end
end

function keyboard(key)
    if not Game.typing or not Game.profile then return end
    local name=Game.profile.name
    if key==RETURN or key=="\n" or key=="\r" then
        Game.typing=false
        if hideKeyboard then hideKeyboard() end
    elseif key==BACKSPACE or key=="\b" then
        local start=utf8 and utf8.offset(name,-1) or #name
        if start then Game.profile.name=name:sub(1,math.max(0,start-1)) end
    elseif type(key)=="string" and not key:find("%c") then
        local candidate=name..key
        local length
        if utf8 then length=utf8.len(candidate) else length=#candidate end
        if length and length<=24 and #candidate<=96 then Game.profile.name=candidate end
    end
end
