AW = AW or {}

local function zone(id, realm, name, size, offset, kind, ground, light)
    local layout = {
        id=id, realmId=realm, name=name, zoneKind=kind, width=size, height=size,
        origin={x=offset,y=(256-size)/2+1}, default={ground=ground,z=0}, light=light,
        layers={}, objects={}, roads={}, rivers={}, sites={}, points={}, encounters={}, links={}
    }
    AW.Layouts[id] = layout
    return layout
end

local function surface(map, x, y, w, h, ground, z, blocked)
    local left, top = math.max(1,x), math.max(1,y)
    local right, bottom = math.min(map.width,x+w-1), math.min(map.height,y+h-1)
    if left <= right and top <= bottom then
        map.layers[#map.layers+1] = {
            x=left,y=top,w=right-left+1,h=bottom-top+1,ground=ground,z=z,blocked=blocked
        }
    end
end

local function groveFloor(map, x, y, rx, ry, ground, z)
    for dy=-ry,ry do
        local edge = math.floor(rx*math.sqrt(1-(dy/ry)^2))
        local ripple = math.floor(2*math.sin(dy*0.37+x))
        surface(map,x-edge+ripple,y+dy,edge*2+1,1,ground,z)
    end
end

local function feature(map, list, id, coordinates, ground, width, z, blocked)
    list[#list+1] = {id=id,centerline=coordinates}
    local function stroke(x,y)
        local radius = math.floor(width/2)
        surface(map,x-radius,y-radius,width,width,ground,z,blocked)
    end
    for i=2,#coordinates do
        local a,b = coordinates[i-1], coordinates[i]
        local dx,dy = b[1]-a[1],b[2]-a[2]
        local steps = math.max(math.abs(dx),math.abs(dy),1)
        for step=0,steps do
            stroke(a[1]+math.floor(dx*step/steps+0.5),a[2]+math.floor(dy*step/steps+0.5))
        end
    end
end

local function road(map, id, coordinates, material)
    feature(map,map.roads,id,coordinates,material,3,0,false)
end

local function object(map, art, x, y, siteId, id)
    map.objects[#map.objects+1] = {
        id=id or art.."_"..x.."_"..y, art=art, x=x, y=y, siteId=siteId
    }
end

local function site(map, id, name, x, y, kind)
    map.sites[#map.sites+1] = {id=id,name=name,x=x,y=y,kind=kind}
    if kind=="dungeon" then
        map.points[#map.points+1] = {kind="entrance",siteId=id,x=x,y=y}
    end
end

local function grove(map, x, y, rx, ry, spacing, arts)
    for dx=-rx,rx,spacing do
        for dy=-ry,ry,spacing do
            local mix = (dx*37+dy*23+x*11+y*19) % 17
            if (dx/rx)^2+(dy/ry)^2 < 0.84+mix/50 and mix>1 then
                local px,py = x+dx+mix%3-1,y+dy+mix%5-2
                if px>1 and py>1 and px<map.width and py<map.height then
                    object(map,arts[mix%#arts+1],px,py)
                end
            end
        end
    end
end

local function district(map, id, name, x, y, material, buildings)
    surface(map,x-11,y-8,23,16,material,0,false)
    site(map,id,name,x,y,"settlement")
    for _,placement in ipairs(buildings) do
        object(map,placement[1],x+placement[2],y+placement[3],id)
    end
end

local function encounter(map, id, name, kind, level, maxLevel, difficulty, x, y, w, h)
    map.encounters[#map.encounters+1] = {
        id=id,name=name,kind=kind,minLevel=level,maxLevel=maxLevel,difficulty=difficulty,
        bounds={x=x,y=y,w=w,h=h},
        suggestedSpawns={
            {x=x+math.floor(w*0.30),y=y+math.floor(h*0.30)},
            {x=x+math.floor(w*0.70),y=y+math.floor(h*0.30)},
            {x=x+math.floor(w*0.55),y=y+math.floor(h*0.72)}
        }
    }
end

local function link(first, second)
    local y1,y2 = first.height/2,second.height/2
    first.links[#first.links+1] = {to=second.id,x=first.width,y=y1,targetX=1,targetY=y2}
    second.links[#second.links+1] = {to=first.id,x=1,y=y2,targetX=first.width,targetY=y1}
end

local function extendHub(layout, zoneName)
    layout.width,layout.height = 128,128
    layout.origin,layout.zoneKind,layout.zoneName = {x=1,y=65},"city",zoneName
    layout.links,layout.encounters = {},{}
end

local function expandSouthernRealms()
    local layouts=AW.Layouts
    if not layouts or not layouts.sunfields or not layouts.ashen_marches
        or layouts.sunfields_watermeadows then return end

    local sun = AW.Layouts.sunfields
    extendHub(sun,"Brightford and Farmlands")
    local gold, dirt, tilled = "golden_meadow","compact_dirt","tilled_earth"
    groveFloor(sun,107,92,19,26,gold,1)
    groveFloor(sun,39,94,29,27,gold,1)
    surface(sun,24,78,27,12,tilled,0)
    surface(sun,56,86,23,16,tilled,0)
    road(sun,"east_trade_road",{{92,39},{99,39},{107,50},{107,61},{118,64},{128,64}},dirt)
    road(sun,"brightford_south_road",{{62,64},{70,75},{88,76},{105,62}},dirt)
    district(sun,"east_market","Eastern Produce Market",105,58,"clay_brick_paving",{
        {"market_hall",-4,-3},{"merchant_shop",6,-3},{"stone_well",4,4},{"market_stall",-5,4}
    })
    district(sun,"barley_hamlet","Barley Hamlet",62,77,"clay_brick_paving",{
        {"sunfields_farmhouse",-5,-3},{"sunfields_grain_barn",6,-3},{"cottage",7,4}
    })
    -- Carry the paved through roads across both market squares.
    road(sun,"market_approach",{{105,58},{105,62},{118,64},{128,64}},dirt)
    grove(sun,98,99,19,12,4,{"autumn_tree","golden_grass_tuft","leafy_bush"})

    local meadow = zone("sunfields_watermeadows","sunfields","Watermeadows",192,129,"outdoor",gold,sun.light)
    meadow.spawn = {x=46,y=79,zoom=0.66}
    groveFloor(meadow,42,28,31,21,gold,1)
    groveFloor(meadow,139,27,43,20,gold,1)
    groveFloor(meadow,45,153,35,25,gold,1)
    groveFloor(meadow,145,154,35,29,gold,1)
    groveFloor(meadow,157,158,21,19,gold,2)
    groveFloor(meadow,68,117,18,13,"forest_leaf_litter",0)
    groveFloor(meadow,146,77,24,15,"forest_leaf_litter",0)
    grove(meadow,68,117,16,11,4,{"autumn_tree","oak_tree","fern_cluster"})
    grove(meadow,146,77,19,12,4,{"oak_tree","autumn_tree","fallen_log"})
    for _,plot in ipairs({{33,62,22,10},{58,65,20,12},{131,119,21,13},{149,132,19,10}}) do
        surface(meadow,plot[1],plot[2],plot[3],plot[4],tilled,0)
    end
    road(meadow,"mills_road",{{1,96},{22,96},{41,82},{61,82},{80,87},{104,87},{123,103},{155,106},{174,96},{192,96}},dirt)
    road(meadow,"hay_lane",{{137,105},{140,117},{140,140},{154,147}},dirt)
    feature(meadow,meadow.rivers,"millrace",{{97,1},{101,27},{99,57},{101,72},{101,99},{99,120},{110,148},{107,192}},
        "shallow_river",3,-1,true)
    surface(meadow,100,86,3,3,"dock_planks",0,false)
    object(meadow,"wooden_bridge",101,87,"millrace_bridge")
    site(meadow,"millrace_bridge","Millrace Bridge",101,87,"bridge")
    district(meadow,"haymarket","Haymarket Outpost",46,78,"clay_brick_paving",{
        {"merchant_shop",-5,-4},{"sunfields_grain_barn",6,-4},{"hay_bales",7,4}
    })
    district(meadow,"brookside","Brookside Farms",141,117,"village_cobble",{
        {"sunfields_farmhouse",-5,-3},{"cottage",6,-3},{"sunfields_grain_barn",-5,6}
    })
    site(meadow,"old_culvert","Old Culvert Vault",114,147,"dungeon")
    object(meadow,"broken_arch",114,144,"old_culvert")
    object(meadow,"rubble_pile",117,145,"old_culvert")
    encounter(meadow,"riverbank","West Bank Meadows","low",7,11,1,26,94,25,19)
    encounter(meadow,"orchard","Unfenced Orchard","wandering",9,14,2,112,20,27,27)
    encounter(meadow,"culvert","Old Culvert Approach","dungeon",13,18,3,112,147,25,21)

    local downs = zone("sunfields_giltgrass_downs","sunfields","Giltgrass Downs",256,321,"wilderness",gold,sun.light)
    downs.spawn = {x=22,y=126,zoom=0.57}
    groveFloor(downs,71,63,46,37,"forest_leaf_litter",1)
    groveFloor(downs,210,195,41,42,gold,2)
    groveFloor(downs,216,209,22,25,gold,3)
    groveFloor(downs,125,189,38,33,gold,1)
    groveFloor(downs,194,44,36,30,"limestone_paving",1)
    grove(downs,66,59,35,26,4,{"oak_tree","autumn_tree","fallen_log","gray_boulder"})
    grove(downs,223,207,18,19,4,{"autumn_tree","meadow_flowers","gray_boulder"})
    grove(downs,124,194,22,20,5,{"oak_tree","golden_grass_tuft","autumn_tree"})
    road(downs,"ridge_road",{{1,128},{33,128},{58,119},{83,120},{116,102},{143,102},{169,118},{188,117},{221,139},{245,145}},dirt)
    road(downs,"granary_lane",{{166,116},{169,104},{166,82},{176,71},{188,63}},dirt)
    road(downs,"forester_path",{{59,119},{56,133},{41,147},{27,154},{24,170}},dirt)
    district(downs,"ridge_watch","Ridge Watch",30,125,"sandstone_paving",{
        {"sunfields_farmhouse",-6,-4},{"merchant_shop",7,-3},{"stone_well",3,5},{"hay_bales",-6,4}
    })
    site(downs,"old_granary","Old Granary Cellars",185,66,"dungeon")
    object(downs,"sunfields_grain_barn",187,62,"old_granary")
    object(downs,"broken_arch",181,63,"old_granary")
    site(downs,"spring","Downs Spring",105,156,"landmark")
    groveFloor(downs,104,154,9,6,"shallow_river",-1)
    object(downs,"reeds",113,156,"spring")
    object(downs,"gray_boulder",98,158,"spring")
    site(downs,"white_knoll","White Knoll",231,99,"landmark")
    object(downs,"ruin_pillar",233,96,"white_knoll")
    object(downs,"ruin_pillar",239,98,"white_knoll")
    encounter(downs,"far_fields","Far Fields","high",16,22,2,54,146,27,29)
    encounter(downs,"grove_edge","Grove Edge","rare",19,25,3,86,78,25,22)
    encounter(downs,"ridge","Northern Ridge","elite",22,28,4,116,47,30,25)
    encounter(downs,"stonefold","Stonefold Pastures","group",24,30,4,143,145,35,31)
    encounter(downs,"granary","Granary Cellar Approach","dungeon",21,27,3,177,67,23,25)
    encounter(downs,"knoll","White Knoll Basin","boss",30,36,5,205,74,34,35)
    link(sun,meadow)
    link(meadow,downs)

    local ash = AW.Layouts.ashen_marches
    extendHub(ash,"Blackreach Bastion and the Pass")
    local basalt, dust, cobble = "cracked_basalt","volcanic_ash","ruined_cobble"
    groveFloor(ash,107,32,19,23,basalt,1)
    groveFloor(ash,104,99,19,24,basalt,1)
    groveFloor(ash,52,100,26,20,dust,1)
    road(ash,"blackreach_east_road",{{91,42},{99,42},{106,53},{106,63},{120,64},{128,64}},cobble)
    district(ash,"expedition_court","Expedition Court",105,60,"ruined_cobble",{
        {"ashen_outpost",-5,-3},{"ashen_outpost",6,-4},{"wooden_crates",-5,5},{"notice_board",5,5}
    })
    site(ash,"lower_watch","Lower Watch Ruin",84,85,"ruin")
    object(ash,"ashen_ruined_watchfort",84,82,"lower_watch")
    grove(ash,47,102,18,13,5,{"volcanic_boulder","rubble_pile","volcanic_spires"})

    local cinder = zone("ashen_marches_cinderway","ashen_marches","Cinderway",192,129,"outdoor",dust,ash.light)
    cinder.spawn = {x=35,y=96,zoom=0.65}
    groveFloor(cinder,42,37,34,29,basalt,1)
    groveFloor(cinder,57,32,25,19,"mountain_bedrock",2)
    groveFloor(cinder,113,42,26,22,basalt,1)
    groveFloor(cinder,40,147,32,29,basalt,1)
    groveFloor(cinder,123,152,45,32,basalt,1)
    groveFloor(cinder,146,162,21,22,"mountain_bedrock",2)
    grove(cinder,56,30,25,20,5,{"volcanic_boulder","volcanic_spires","rubble_pile"})
    grove(cinder,136,162,24,21,5,{"volcanic_boulder","volcanic_spires","rubble_pile"})
    feature(cinder,cinder.rivers,"cinder_gully",{{85,1},{87,33},{98,56},{102,90},{95,120},{98,158},{109,192}},basalt,3,-1,true)
    road(cinder,"blackreach_expedition_route",{{1,96},{29,96},{53,89},{70,90},{101,92},{130,110},{151,108},{168,96},{192,96}},cobble)
    road(cinder,"gully_watch_track",{{135,110},{134,119},{139,139},{151,142}},cobble)
    object(cinder,"wooden_bridge",102,93,"gully_crossing")
    site(cinder,"gully_crossing","Cinder Gully Crossing",102,93,"bridge")
    district(cinder,"ashposts","Cinderway Outpost",38,91,cobble,{
        {"ashen_outpost",-7,-4},{"ashen_outpost",6,-4},{"oak_barrels",6,4},{"signpost",2,3}
    })
    district(cinder,"gully_watch","Gully Watch Settlement",145,112,cobble,{
        {"ashen_outpost",-6,-3},{"ashen_ruined_watchfort",7,-4},{"wooden_crates",5,5}
    })
    site(cinder,"buried_post","Buried Post",143,141,"dungeon")
    object(cinder,"broken_arch",143,138,"buried_post")
    object(cinder,"rubble_pile",146,139,"buried_post")
    encounter(cinder,"slag_banks","Slag Banks","low",10,15,2,24,107,27,23)
    encounter(cinder,"northern_shelf","Northern Shelf","high",14,19,3,70,44,21,23)
    encounter(cinder,"track","Northeast Ash Track","wandering",16,20,3,131,40,28,30)
    encounter(cinder,"vault","Buried Post Approach","dungeon",17,22,3,147,126,23,20)

    local hollow = zone("ashen_marches_basalt_hollow","ashen_marches","Basalt Hollow",256,321,"wilderness",dust,ash.light)
    hollow.spawn = {x=23,y=126,zoom=0.62}
    groveFloor(hollow,63,49,49,36,basalt,2)
    groveFloor(hollow,50,40,26,22,"mountain_bedrock",3)
    groveFloor(hollow,183,72,38,27,basalt,2)
    groveFloor(hollow,189,224,53,28,basalt,2)
    groveFloor(hollow,205,229,31,25,"mountain_bedrock",3)
    groveFloor(hollow,106,190,36,40,basalt,1)
    grove(hollow,49,42,34,24,6,{"volcanic_spires","volcanic_boulder","rubble_pile"})
    grove(hollow,201,229,41,21,5,{"volcanic_boulder","volcanic_spires","ruin_pillar"})
    grove(hollow,108,192,17,21,6,{"volcanic_boulder","rubble_pile"})
    feature(hollow,hollow.rivers,"sundered_gorge",{{116,1},{121,43},{116,70},{116,110},{128,147},{142,180},{141,216},{150,256}},
        basalt,5,-2,true)
    road(hollow,"hollow_road",{{1,128},{36,128},{63,116},{91,120},{119,120},{140,134},{169,140},{200,133},{239,135}},cobble)
    road(hollow,"ruins_path",{{174,139},{183,125},{194,112},{207,107},{213,88}},cobble)
    object(hollow,"wooden_bridge",120,120,"gorge_footbridge")
    site(hollow,"gorge_footbridge","Gorge Footbridge",120,120,"bridge")
    district(hollow,"quarry_camp","Old Quarry Camp",32,124,cobble,{
        {"ashen_outpost",-5,-4},{"oak_barrels",6,-3},{"wooden_crates",6,3},{"wooden_chest",-5,4}
    })
    site(hollow,"basalt_catacombs","Basalt Catacombs",213,87,"dungeon")
    object(hollow,"ashen_ruined_watchfort",215,82,"basalt_catacombs")
    object(hollow,"broken_arch",213,85,"basalt_catacombs")
    object(hollow,"ruin_pillar",208,85,"basalt_catacombs")
    site(hollow,"slag_crown","Slag Crown",231,181,"landmark")
    object(hollow,"volcanic_spires",233,177,"slag_crown")
    object(hollow,"gray_boulder",239,179,"slag_crown")
    encounter(hollow,"basalt_banks","Basalt Banks","high",20,25,3,60,137,30,30)
    encounter(hollow,"shard_fields","Shard Fields","rare",24,28,4,93,53,24,26)
    encounter(hollow,"sunken_bowl","Sunken Bowl","elite",26,33,4,154,58,30,27)
    encounter(hollow,"outer_rim","Outer Rim","group",27,34,4,161,156,34,31)
    encounter(hollow,"catacombs","Catacomb Terrace","dungeon",26,32,4,209,90,26,26)
    encounter(hollow,"slag","Slag Crown Basin","boss",34,42,5,210,155,38,38)
    link(ash,cinder)
    link(cinder,hollow)
end

expandSouthernRealms()
