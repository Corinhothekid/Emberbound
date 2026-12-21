AW = AW or {}
local Atlas = {}
AW.Atlas = Atlas

local WIDTH, HEIGHT = 132, 75
local REGION_IDS = {caldrath="caldrath_peaks",stormreach="stormreach_coast"}
local LANDMARKS = {
    emberbound_academy="academy_grand_hall", crestbridge="wooden_bridge",
    valecrown="town_gatehouse", winterwatch="frostveil_lodge",
    silverhollow="thornwood_cottage", oathroot_ruins="broken_arch",
    seabreak="harbor_warehouse", beaconwatch="coastal_lighthouse",
    brightford="market_hall", blackreach_bastion="ashen_ruined_watchfort"
}
local ROUTE_GROUND = {road="compact_dirt",trail="compact_dirt",
    mountain_pass="gravel",expedition_road="ruined_cobble"}

local function point(nx,ny)
    assert(type(nx)=="number" and type(ny)=="number" and nx>=0 and nx<=1 and ny>=0 and ny<=1,
        "Official world coordinate is outside the normalized map.")
    return 1+math.floor(nx*(WIDTH-1)+0.5),1+math.floor(ny*(HEIGHT-1)+0.5)
end

local function realmAt(realms,x,y)
    local closest,best
    for _,realm in ipairs(realms) do
        local distance=((x-realm.x)/WIDTH)^2+((y-realm.y)/HEIGHT)^2
        if not best or distance<best then closest,best=realm,distance end
    end
    return closest
end

local function landAt(realm,x,y)
    local id=realm.id
    local dx,dy=(x-realm.x)/WIDTH,(y-realm.y)/HEIGHT
    local near=dx*dx+dy*dy
    if id=="frostveil" then
        if near<0.013 then return "snow",3 end
        return "snow",1
    elseif id=="caldrath_peaks" then
        if near<0.012 then return "mountain_bedrock",4 end
        if near<0.032 then return "mountain_bedrock",2 end
        return "meadow_grass",1
    elseif id=="thornwood" then
        if near<0.012 then return "forest_leaf_litter",1 end
        if near<0.025 then return "forest_moss",1 end
    elseif id=="stormreach_coast" then
        if x>=WIDTH-2 then return "deep_water",0 end
        if x>=WIDTH-7+math.floor(2*math.sin(y*0.33)) then return "coastal_water",0 end
        if x>=WIDTH-12 then return "beach_sand",0 end
        return "meadow_grass",1
    elseif id=="sunfields" then
        if near<0.028 then return "golden_meadow",1 end
    elseif id=="ashen_marches" then
        if near<0.015 then return "cracked_basalt",2 end
        return "volcanic_ash",1
    end
    return "meadow_grass",1
end

local function routeBetween(from,to,paint)
    local x,y=from.x,from.y
    local dx,dy=math.abs(to.x-x),math.abs(to.y-y)
    local xStep,yStep=to.x>=x and 1 or -1,to.y>=y and 1 or -1
    local errorTerm=dx-dy
    while x~=to.x or y~=to.y do
        local doubled=2*errorTerm
        if doubled>=-dy and x~=to.x then
            errorTerm=errorTerm-dy
            x=x+xStep
            paint(x,y)
        end
        if doubled<=dx and y~=to.y then
            errorTerm=errorTerm+dx
            y=y+yStep
            paint(x,y)
        end
    end
end

local function build(source)
    assert(source.id=="avarenne" and source.schemaVersion==1 and #source.regions==7,
        "world_map.json must provide Avarenne's seven official realm locators.")
    local atlas={version=1,width=WIDTH,height=HEIGHT,placements={},layers={},tiles={},
        sites={},labels={},objects={},roads={},rivers={},source=source.canonRevision}
    local realmBySource={}
    for _,region in ipairs(source.regions) do
        local x,y=point(region.labelX,region.labelY)
        local id=REGION_IDS[region.id] or region.id
        assert(not realmBySource[region.id], "Duplicate world-map realm.")
        local label={id=id,regionId=id,name=region.name,x=x,y=y}
        atlas.labels[#atlas.labels+1]=label
        realmBySource[region.id]=label
    end

    for y=1,HEIGHT do
        local span
        for x=1,WIDTH do
            local realm=realmAt(atlas.labels,x,y)
            local ground,z=landAt(realm,x,y)
            if span and span.ground==ground and span.z==z and span.regionId==realm.id then
                span.w=span.w+1
            else
                span={x=x,y=y,w=1,h=1,ground=ground,z=z,regionId=realm.id}
                atlas.layers[#atlas.layers+1]=span
            end
        end
    end

    local sites={}
    for _,location in ipairs(source.locations) do
        local x,y=point(location.x,location.y)
        local realm=assert(realmBySource[location.regionId],"A location names an unknown official realm.")
        local site={id=location.id,name=location.name,x=x,y=y,kind=location.kind,
            regionId=realm.id, localRegion=realm.id, localSite=location.id, nameStatus=location.nameStatus}
        assert(not sites[site.id], "Duplicate world-map location.")
        atlas.sites[#atlas.sites+1]=site
        sites[site.id]=site
        local art=LANDMARKS[location.id]
        if art then
            atlas.objects[#atlas.objects+1]={id=location.id,art=art,x=x,y=y,regionId=realm.id}
        end
    end

    local painted={}
    for _,route in ipairs(source.routes) do
        local from=assert(sites[route.from],"A route starts at an unknown location.")
        local to=assert(sites[route.to],"A route ends at an unknown location.")
        local points={{x=from.x,y=from.y}}
        for _,vertex in ipairs(route.path) do
            local x,y=point(vertex[1],vertex[2])
            points[#points+1]={x=x,y=y}
        end
        points[#points+1]={x=to.x,y=to.y}
        local road={id=route.id,from=route.from,to=route.to,mode=route.mode,
            bidirectional=route.bidirectional,centerline={},sourcePath=route.path}
        atlas.roads[#atlas.roads+1]=road
        local function paint(x,y)
            road.centerline[#road.centerline+1]={x,y}
            local key=(y-1)*WIDTH+x
            if not painted[key] then
                painted[key]={x=x,y=y,ground=ROUTE_GROUND[route.mode] or "compact_dirt",
                    regionId=realmAt(atlas.labels,x,y).id}
                atlas.tiles[#atlas.tiles+1]=painted[key]
            end
        end
        paint(from.x,from.y)
        for index=2,#points do routeBetween(points[index-1],points[index],paint) end
    end

    local crossing=sites.crestbridge
    if crossing then
        local valley={id="crestbridge_valley",centerline={}}
        atlas.rivers[1]=valley
        for delta=-5,8 do
            local x=crossing.x+math.floor(delta*0.4)
            local y=crossing.y+delta
            valley.centerline[#valley.centerline+1]={x,y}
            local key=(y-1)*WIDTH+x
            local tile=painted[key]
            if not tile then
                tile={x=x,y=y,regionId=realmAt(atlas.labels,x,y).id}
                atlas.tiles[#atlas.tiles+1]=tile
            end
            tile.ground,tile.z,tile.blocked="shallow_river",1,delta~=0 and not painted[key]
        end
    end

    local start=assert(sites[source.startingLocationId],"The official start location is missing.")
    atlas.spawn={x=start.x,y=start.y}
    return atlas
end

function Atlas.build(source)
    if type(source)~="table" then return nil end
    if source.version==1 and source.placements then return source end
    local ok,result=pcall(build,source)
    if ok then return result end
    return nil,"World map could not load. "..tostring(result):gsub("^.-:%d+: ","")
end
