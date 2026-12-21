AW = AW or {}

local viewer = {}
AW.Viewer = viewer

local tabs = {
    {"AssetBindings","AssetBindings"},
    {"Assets","Assets","new"},
    {"WorldModel","WorldModel","new"},
    {"WorldRender","Render","new"},
    {"Atlas","Atlas","build"},
    {"PaletteBindings","PaletteBindings"},
    {"RealmPalettes","RealmPalettes","apply"},
    {"Crownreach","Layouts","crownreach"},
    {"Caldrath","Layouts","caldrath_peaks"},
    {"Frostveil","Layouts","frostveil"},
    {"Thornwood","Layouts","thornwood"},
    {"Stormreach","Layouts","stormreach_coast"},
    {"Sunfields","Layouts","sunfields"},
    {"Ashen","Layouts","ashen_marches"},
    {"NorthernRealms","Layouts","crownreach_outdoors"},
    {"SouthernRealms","Layouts","sunfields_watermeadows"},
}

local function tabReady(spec)
    local module=AW[spec[2]]
    if type(module)~="table" then return false end
    local member=spec[3]
    if not member then return true end
    return type(module[member])==(spec[2]=="Layouts" and "table" or "function")
end

local function projectTabSource(name)
    local filename=name..".lua"
    if asset and type(readText)=="function" then
        local ok,source=pcall(function() return readText(asset[filename]) end)
        if ok and type(source)=="string" and source~="" then return source end
    end
    if asset and io and type(io.open)=="function" then
        local ok,source=pcall(function()
            local path=asset.path
            if type(path)~="string" or path=="" then return end
            local file=io.open(path.."/"..filename,"rb")
            if not file then return end
            local contents=file:read("*a")
            file:close()
            return contents
        end)
        if ok and type(source)=="string" and source~="" then return source end
    end
    if type(readProjectTab)=="function" then
        local ok,source=pcall(readProjectTab,name)
        if ok and type(source)=="string" and source~="" then return source end
    end
end

local function checkProjectTabs()
    local missing,detail={}
    for _,spec in ipairs(tabs) do
        if not tabReady(spec) then
            local name=spec[1]
            local source=projectTabSource(name)
            if source and type(load)=="function" then
                local tab,issue=load(source:gsub("^\239\187\191",""),"@"..name..".lua","t",_ENV)
                if tab then
                    local ok,value=pcall(tab)
                    if not ok then issue=value end
                end
                if issue then detail=detail or tostring(issue) end
            end
            if not tabReady(spec) and name~="AssetBindings" then missing[#missing+1]=name end
        end
    end
    if #missing>0 then return "Missing viewer tabs: "..table.concat(missing,", ")..".",detail end
end

local function uiMetrics()
    local inset = WIDTH / HEIGHT > 1.86 and 44 or 15
    local size = HEIGHT < 450 and 14 or 17
    return inset,size
end

local function panel(x,y,width,height,alpha)
    noStroke()
    fill(22,24,30,alpha or 239)
    rect(x,y,width,height)
end

local function caption(value,x,y,maxWidth,size,muted)
    if muted then fill(205,194,178) else fill(247,238,222) end
    fontSize(size)
    textWrapWidth(maxWidth or 0)
    text(value,x,y)
    textWrapWidth(0)
end

local function button(label,x,y,width,height,action,selected)
    local _,size=uiMetrics()
    noStroke()
    if selected then fill(116,79,53,244)
    elseif action then fill(46,47,55,237)
    else fill(38,39,46,207) end
    rect(x,y,width,height)
    fontSize(size)
    local tw,th=textSize(label)
    if tw>width-12 then
        fontSize(math.max(10,size*(width-12)/tw))
        tw,th=textSize(label)
    end
    if action then fill(247,238,222) else fill(172,164,153) end
    text(label,x+(width-tw)/2,y+(height-th)/2)
    viewer.hit[#viewer.hit+1]={x=x,y=y,width=width,height=height,action=action}
end

local function hitAt(x,y)
    for index=#viewer.hit,1,-1 do
        local item=viewer.hit[index]
        if x>=item.x and x<=item.x+item.width and y>=item.y and y<=item.y+item.height then
            return item
        end
    end
end

local function show(sheet)
    viewer.sheet,viewer.page=sheet,1
    for _,finger in pairs(viewer.fingers) do finger.overUI=true end
end

local function elevation(map,x,y)
    local tile=viewer.model:tile(map.id,x,y)
    return tile and tile.z or 0
end

local function focusZone(zone,point,zoom)
    local x,y=viewer.model:zonePosition(viewer.map.id,zone.id,point.x,point.y)
    if not x then return end
    viewer.render:setZoom(zoom)
    viewer.render:focus(x,y,point.z or elevation(viewer.map,x,y),true)
    local court=zone.grandCourtyard
    if court and point.id==court.siteId then
        -- Keep the opening terrain visible on larger displays with the same chunk budget.
        local render=viewer.render
        while render.zoom<2.5 and render:requiresOverview(render:visibleBounds(viewer.map)) do
            render:setZoom(render.zoom*1.14)
        end
    end
end

local function reset()
    local zone=viewer.zone
    if zone then focusZone(zone,zone.spawn,zone.spawn.zoom or 0.65)
    else viewer.render:fit(viewer.map,70) end
end

local function visit(id,site)
    if site and (site.localRegion or site.zoneId) then
        id=site.localRegion or site.zoneId
        local localSiteId=site.localSite or site.zoneSite or site.id
        site=nil
        for _,candidate in ipairs(viewer.model:sites(id)) do
            if candidate.id==localSiteId then site=candidate; break end
        end
    end
    local record=viewer.model:region(id)
    if not record then return end
    if id=="avarenne" then
        viewer.map,viewer.zone=record,nil
        viewer.render:fit(record,70)
    else
        viewer.map=viewer.model:realmMap(record.realmId or record.id)
        viewer.zone=record
        if site then focusZone(record,site,site.zoom or 0.82)
        else reset() end
    end
    show(nil)
end

local function academy()
    local map=viewer.model:region("caldrath_peaks")
    if not map then return end
    local destination=map.grandCourtyard and map.grandCourtyard.siteId or "emberbound_academy"
    for _,site in ipairs(viewer.model:sites(map.id)) do
        if site.id==destination then
            visit(map.id,site)
            return
        end
    end
    visit(map.id)
end

local function action(label,run,active)
    return {label=label,run=run,active=active}
end

local function drawSheet(title,rows)
    local inset,size=uiMetrics()
    local width=math.min(WIDTH-inset*2,485)
    local x,y=WIDTH-inset-width,65
    local height=HEIGHT-y-68
    local gap=5
    local row=39
    local perPage=math.max(1,math.floor((height-91)/(row+gap)))
    local last=math.max(1,math.ceil(#rows/perPage))
    viewer.page=math.min(viewer.page,last)
    panel(x,y,width,height)
    caption(title,x+13,y+height-36,width-110,size+5)
    button("Close",x+width-76,y+height-42,64,32,function() show(nil) end)
    for index=1,perPage do
        local item=rows[(viewer.page-1)*perPage+index]
        local pos=y+height-49-index*(row+gap)
        if item then
            if item.run then
                button(item.label,x+12,pos,width-24,row,item.run,item.active)
            else
                caption(item.label,x+12,pos+5,width-24,size-1,true)
            end
        end
    end
    if last>1 then
        button("Previous",x+12,y+9,88,32,viewer.page>1 and function() viewer.page=viewer.page-1 end or nil)
        caption(viewer.page.." / "..last,x+111,y+15,nil,size-1,true)
        button("Next",x+width-100,y+9,88,32,viewer.page<last and function() viewer.page=viewer.page+1 end or nil)
    end
end

local function drawRealms()
    local rows={}
    if viewer.model:canonicalMap() then
        rows[#rows+1]=action("Avarenne overview",function() visit("avarenne") end,viewer.map.id=="avarenne")
    else
        rows[#rows+1]=action("Canonical atlas unavailable. Select a realm to inspect its local map.")
    end
    for _,realm in ipairs(viewer.model:regions()) do
        rows[#rows+1]=action(realm.name,function() visit(realm.id) end,
            viewer.zone and (viewer.zone.realmId or viewer.zone.id)==realm.id)
    end
    drawSheet("Realms",rows)
end

local function drawSites()
    local rows={}
    local court=viewer.map.grandCourtyard
    for _,site in ipairs(viewer.model:sites(viewer.map.id)) do
        local row=action(site.name,function() visit(viewer.map.id,site) end)
        if court and site.id==court.siteId then table.insert(rows,1,row)
        else rows[#rows+1]=row end
    end
    drawSheet("Sites",rows)
end

local function drawZones()
    local rows={}
    local zone=viewer.zone
    if zone then
        rows[1]=action("Realm overview",function()
            viewer.render:fit(viewer.map,55)
            show(nil)
        end)
        for _,entry in ipairs(viewer.model:zones(zone.realmId or zone.id)) do
            local label=(entry.zoneName or entry.name).."  "..entry.width.."×"..entry.height
            rows[#rows+1]=action(label,function() visit(entry.id) end,zone.id==entry.id)
        end
    else
        rows[1]=action("Choose a realm",function() show("realms") end)
    end
    drawSheet("Zones",rows)
end

local function drawLayers()
    local rows={}
    for _,layer in ipairs({{"regions","Region and site names"},{"zoneNames","Zone names"},
        {"encounters","Encounter boundaries"},{"levels","Suggested encounter levels"},
        {"grid","Isometric grid"},{"collision","Collision footprints"},
        {"landingFootprints","Dragon landing footprints"}}) do
        local key,label=layer[1],layer[2]
        rows[#rows+1]=action(label,function() viewer.layers[key]=not viewer.layers[key] end,viewer.layers[key])
    end
    drawSheet("Layers",rows)
end

local function drawAssets()
    local rows={}
    if viewer.geographyIssue then rows[#rows+1]=action(viewer.geographyIssue) end
    if viewer.paletteIssue then rows[#rows+1]=action(viewer.paletteIssue) end
    for _,line in ipairs(viewer.assets:report()) do rows[#rows+1]=action(line) end
    if #rows==0 then rows[1]=action("No asset issues reported.") end
    drawSheet("Assets",rows)
end

local sheets={realms=drawRealms,sites=drawSites,zones=drawZones,layers=drawLayers,assets=drawAssets}

local function drawControls()
    local inset,size=uiMetrics()
    viewer.hit={}
    pushStyle()
    rectMode(CORNER)
    textMode(CORNER)
    font("AvenirNext-Medium")
    local label=viewer.zone and (viewer.zone.zoneName or viewer.zone.name) or viewer.map.name
    fontSize(size+4)
    local labelWidth=textSize(label)
    panel(inset,HEIGHT-55,labelWidth+27,42)
    caption(label,inset+13,HEIGHT-42,nil,size+4)
    if viewer.render.stats.overview then
        caption("Zoom in for terrain",inset,HEIGHT-75,WIDTH-2*inset,size-1,true)
    elseif not viewer.artReady then
        caption("World artwork unavailable",inset,HEIGHT-75,WIDTH-2*inset,size-1,true)
    end
    local controls={
        action("Realms",function() show("realms") end,viewer.sheet=="realms"),
        action("Zones",function() show("zones") end,viewer.sheet=="zones"),
        action("Sites",function() show("sites") end,viewer.sheet=="sites"),
        action("Academy",academy),
        action("Reset",reset),
        action("Layers",function() show("layers") end,viewer.sheet=="layers"),
        action("Assets",function() show("assets") end,viewer.sheet=="assets")
    }
    local width=math.min(124,(WIDTH-inset*2-(#controls-1)*6)/#controls)
    for index,item in ipairs(controls) do
        button(item.label,inset+(index-1)*(width+6),12,width,44,item.run,item.active)
    end
    if viewer.sheet then sheets[viewer.sheet]() end
    popStyle()
end

local function allRoles(layouts,geography)
    local roles={}
    local present={}
    local function add(art)
        if type(art)=="string" and not present[art] then
            roles[#roles+1],present[art]=art,true
        end
    end
    local function addLayout(layout)
        if layout.default then add(layout.default.ground) end
        for _,layer in ipairs(layout.layers or {}) do
            add(layer.ground)
            add(layer.transition)
        end
        for _,tile in ipairs(layout.tiles or {}) do
            add(tile.ground)
            add(tile.transition)
        end
        for _,object in ipairs(layout.objects or {}) do add(object.art) end
    end
    for _,realm in pairs(layouts) do addLayout(realm) end
    if geography then addLayout(geography) end
    table.sort(roles)
    return roles
end

function setup()
    viewer.map,viewer.zone=nil,nil
    viewer.fingers,viewer.hit={},{}
    viewer.layers={regions=true,zoneNames=true,encounters=false,levels=false,grid=false,collision=false,
        landingFootprints=false}
    viewer.startupIssue,viewer.startupDetail=checkProjectTabs()
    if viewer.startupIssue then return end
    viewer.assets=AW.Assets.new({budget=72*1024*1024,maxTextures=72})
    viewer.artReady=viewer.assets:load() and true or false
    local source,readIssue=viewer.assets:readGeography()
    local geography,atlasIssue=AW.Atlas.build(source)
    local palettes,paletteReadIssue=viewer.assets:readPalettes()
    local layouts,paletteIssue=AW.RealmPalettes.apply(AW.Layouts,palettes,viewer.assets)
    viewer.paletteIssue=paletteReadIssue or paletteIssue
    viewer.model=AW.WorldModel.new(layouts,{assets=viewer.assets,geography=geography,maxChunks=64})
    viewer.geographyIssue=readIssue or atlasIssue or viewer.model:geographyIssue()
    local atlas=viewer.model:canonicalMap()
    if not viewer.geographyIssue then
        if not atlas then
            viewer.geographyIssue="World map data unavailable. Realm maps open independently."
        elseif atlas.placedCount>0 and atlas.placedCount<#viewer.model:regions() then
            viewer.geographyIssue="The atlas places "..atlas.placedCount.." of the seven realms."
        end
    end
    viewer.render=AW.Render.new(viewer.assets,viewer.model)
    local audit=viewer.assets:audit(allRoles(layouts,atlas and geography))
    viewer.artReady=viewer.artReady and (audit.runtimePresent>0 or audit.unverified>0)
    academy()
end

local function drawStartupIssue()
    local inset,size=uiMetrics()
    local x,top=inset+15,HEIGHT-25
    local width=WIDTH-x*2
    pushStyle()
    rectMode(CORNER)
    textMode(CORNER)
    font("AvenirNext-Medium")
    caption("Avarenne World Viewer",x,top-32,width,size+8)
    local instruction="Import and run the complete AvarenneWorld.codea project with all its Lua tabs."
    caption(instruction,x,top-98,width,size)
    caption(viewer.startupIssue,x,top-167,width,size-1,true)
    if viewer.startupDetail then caption(viewer.startupDetail,x,top-229,width,size-2,true) end
    popStyle()
end

function draw()
    background(16,20,24)
    if viewer.startupIssue then drawStartupIssue(); return end
    if not viewer.map then return end
    viewer.render:update(math.min(DeltaTime or 0,0.1))
    viewer.render:draw(viewer.map,viewer.layers)
    if viewer.zone and not viewer.render.stats.overview then
        local tile=viewer.render:pick(viewer.map,WIDTH/2,HEIGHT/2)
        if tile then viewer.zone=viewer.model:zoneAt(viewer.map.id,tile.x,tile.y) or viewer.zone end
    end
    drawControls()
end

local function measurePinch()
    local first,second
    for _,finger in pairs(viewer.fingers) do
        if finger.overUI then return end
        if not first then first=finger
        elseif not second then second=finger
        else return end
    end
    if not second then return end
    first.pinch,second.pinch=true,true
    local x,y=(first.x+second.x)/2,(first.y+second.y)/2
    return math.sqrt((first.x-second.x)^2+(first.y-second.y)^2),x,y
end

function touched(touch)
    if not viewer.map then return end
    local id,x,y=touch.id,touch.x,touch.y
    if touch.state==BEGAN then
        viewer.fingers[id]={x=x,y=y,startX=x,startY=y,overUI=viewer.sheet~=nil or hitAt(x,y)~=nil}
        local distance=measurePinch()
        if distance then viewer.pinchDistance=distance end
    elseif touch.state==MOVING then
        local finger=viewer.fingers[id]
        if not finger then return end
        local dx,dy=x-finger.x,y-finger.y
        finger.x,finger.y=x,y
        if math.abs(x-finger.startX)+math.abs(y-finger.startY)>6 then finger.drag=true end
        if finger.overUI then return end
        local distance,cx,cy=measurePinch()
        if distance and distance>10 then
            if viewer.pinchDistance and viewer.pinchDistance>10 then
                viewer.render:zoomAt(distance/viewer.pinchDistance,cx,cy)
            end
            viewer.pinchDistance=distance
        elseif not finger.pinch and finger.drag then
            viewer.render:pan(dx,dy)
        end
    elseif touch.state==ENDED or touch.state==CANCELLED then
        local finger=viewer.fingers[id]
        viewer.fingers[id]=nil
        viewer.pinchDistance=nil
        if touch.state~=ENDED or not finger or finger.drag or finger.pinch then return end
        local item=hitAt(x,y)
        if item and item.action then
            item.action()
        elseif not item and not viewer.sheet then
            local label=viewer.render:pickLabel(x,y)
            if label and label.site then visit(viewer.map.id,label.site)
            elseif label and label.zoneId then visit(label.zoneId)
            elseif label and viewer.map.id=="avarenne" and viewer.model:region(label.id) then visit(label.id) end
        end
    end
end
