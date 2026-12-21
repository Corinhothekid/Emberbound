AW = AW or {}
AW.Layouts = AW.Layouts or {}
local placed=setmetatable({},{__mode="k"})

local function survey(id, name, size, kind, originX, x, y, note)
    return {
        id=id, name=name, width=size, height=size, zoneKind=kind,
        realmId=kind~="city" and "thornwood" or nil,
        origin={x=originX, y=(256-size)/2+1}, spawn={x=x,y=y,zoom=0.62},
        default={ground="forest_moss",z=0}, note=note,
        layers={}, objects={}, sites={}, roads={}, rivers={}, points={}, encounters={}, links={}
    }
end

local function terrain(map, ground, x, y, w, h, z, blocked)
    map.layers[#map.layers+1]={x=x,y=y,w=w,h=h,ground=ground,z=z,blocked=blocked}
end

local function oval(map, ground, x, y, rx, ry, z)
    for offset=-ry,ry do
        local half=math.floor(rx*math.sqrt(1-(offset/ry)^2))
        terrain(map,ground,x-half,y+offset,half*2+1,1,z)
    end
end

local function road(map, id, points, ground, halfWidth)
    map.roads[#map.roads+1]={id=id,centerline=points}
    for index=2,#points do
        local a,b=points[index-1],points[index]
        local x=math.min(a[1],b[1])
        local y=math.min(a[2],b[2])
        if a[2]==b[2] then
            terrain(map,ground,x,y-halfWidth,math.abs(a[1]-b[1])+1,halfWidth*2+1,0,false)
        else
            terrain(map,ground,x-halfWidth,y,halfWidth*2+1,math.abs(a[2]-b[2])+1,0,false)
        end
    end
end

local function river(map, points, radius)
    map.rivers[1]={id="woodland_river",centerline=points}
    local segment=2
    for x=1,map.width do
        if x>points[segment][1] then segment=segment+1 end
        local a,b=points[segment-1],points[segment]
        local fraction=(x-a[1])/(b[1]-a[1])
        local y=math.floor(a[2]+(b[2]-a[2])*fraction+0.5)
        terrain(map,"mud",x,y-radius-1,1,radius*2+3,0,false)
        terrain(map,"shallow_river",x,y-radius,1,radius*2+1,0,true)
    end
end

local function add(map, art, x, y, siteId, id)
    id=id or art.."_"..x.."_"..y
    local index=placed[map]
    if not index then index={}; placed[map]=index end
    if index[id] then return end
    index[id]=true
    map.objects[#map.objects+1]={id=id,art=art,x=x,y=y,siteId=siteId}
end

local function cluster(map, art, siteId, positions)
    for _,p in ipairs(positions) do add(map,art,p[1],p[2],siteId) end
end

local function cellGround(map, x, y)
    for index=#map.layers,1,-1 do
        local row=map.layers[index]
        if x>=row.x and x<row.x+row.w and y>=row.y and y<row.y+row.h then return row.ground end
    end
    return map.default.ground
end

local function grove(map, x, y, rx, ry, step, siteId)
    for dy=-ry,ry,step do
        for dx=-rx,rx,step do
            local tx=x+dx+(dx+dy+256)%3
            local ty=y+dy+(dx-dy+256)%3
            if (dx/rx)^2+(dy/ry)^2<1 and cellGround(map,tx,ty)=="forest_moss"
                and cellGround(map,tx-1,ty)=="forest_moss" and cellGround(map,tx,ty-1)=="forest_moss" then
                local art=(tx+ty)%5<2 and "pine_tree" or "oak_tree"
                add(map,art,tx,ty,siteId)
            end
        end
    end
end

local function site(map, id, name, x, y, kind, description, proposed)
    map.sites[#map.sites+1]={id=id,name=name,x=x,y=y,kind=kind,text=description,
        nameStatus=proposed and "proposed" or nil}
end

local function reserve(map, kind, siteId, x, y)
    map.points[#map.points+1]={kind=kind,siteId=siteId,x=x,y=y,active=false}
end

local function encounter(map, id, name, kind, levels, difficulty, bounds, spawns)
    map.encounters[#map.encounters+1]={id=id,name=name,kind=kind,minLevel=levels[1],maxLevel=levels[2],
        difficulty=difficulty,bounds={x=bounds[1],y=bounds[2],w=bounds[3],h=bounds[4]},
        suggestedSpawns=spawns}
end

local function crossing(map, x, firstY, lastY, siteId)
    terrain(map,"dock_planks",x-1,firstY,3,lastY-firstY+1,0,false)
    add(map,"wooden_bridge",x,lastY-2,siteId)
end

local city=survey("thornwood","Thornwood",128,"city",1,61,64,
    "Woodland neighborhoods, a market, and the trail to the ancient ruins.")
city.zoneName="Silverhollow and Oathroot"
city.links={{to="thornwood_outdoors",x=128,y=64,targetX=1,targetY=96}}

oval(city,"forest_moss",28,26,25,19,1)
oval(city,"forest_moss",28,24,16,11,2)
oval(city,"forest_moss",101,104,22,20,1)
oval(city,"forest_moss",108,110,12,12,2)
oval(city,"meadow_grass",48,57,29,24,0)
oval(city,"meadow_grass",42,107,22,13,0)
oval(city,"meadow_grass",81,103,18,12,0)
terrain(city,"village_cobble",46,53,29,21,0,false)
terrain(city,"village_cobble",32,41,18,8,0,false)
terrain(city,"ruined_cobble",97,29,22,19,0,false)
terrain(city,"forest_leaf_litter",28,99,28,15,0,false)

road(city,"silverhollow_road",{{14,64},{128,64}},"forest_leaf_litter",1)
road(city,"market_lane",{{60,42},{60,80}},"village_cobble",1)
road(city,"north_village_lane",{{24,45},{60,45}},"forest_leaf_litter",1)
road(city,"hamlet_lane",{{41,64},{41,106},{84,106}},"forest_leaf_litter",1)
road(city,"oathroot_trail",{{101,64},{101,36},{108,36}},"forest_leaf_litter",0)
road(city,"hidden_path",{{111,64},{111,54},{119,54},{119,42},{114,42}},"forest_leaf_litter",0)
river(city,{{1,90},{24,81},{41,86},{64,92},{86,85},{103,78},{128,80}},2)
crossing(city,41,82,90,"river")
grove(city,28,28,23,20,6,"ancient_forest")
grove(city,82,29,20,18,6)
grove(city,111,53,15,18,5,"hidden_pathways")
grove(city,109,103,16,18,6)
grove(city,15,107,12,14,6)
grove(city,63,116,25,10,6)

cluster(city,"thornwood_cottage","silverhollow",{
    {28,42},{35,42},{44,42},{52,42},{68,40},{76,44},{26,51},{35,53},{41,55},
    {79,52},{86,56},{28,72},{35,74},{44,75},{74,77},{83,72},{88,65}})
cluster(city,"cottage","silverhollow",{{23,57},{40,49},{83,45},{26,78},{50,78},{68,77}})
cluster(city,"thornwood_cottage","woodland_hamlet",{{30,101},{38,100},{45,101},{53,103},{42,114},{74,110},{83,110}})
cluster(city,"market_stall","silverhollow_market",{{49,58},{55,58},{66,58},{72,58},{51,70},{69,70}})
cluster(city,"wooden_bench","silverhollow_market",{{50,64},{70,64}})
cluster(city,"oak_tree","woodland_clearing",{{76,95},{90,103},{93,107}})
cluster(city,"broken_arch","oathroot_ruins",{{101,35},{113,35},{113,44}})
cluster(city,"ruin_pillar","oathroot_ruins",{{102,30},{114,30},{104,44},{116,44}})
add(city,"ashen_ruined_watchfort",109,34,"oathroot_ruins")
add(city,"cottage",57,51,"silverhollow")
add(city,"stone_well",59,70,"silverhollow_market")
add(city,"signpost",105,63,"hidden_pathways")

site(city,"silverhollow","Silverhollow",61,64,"village","Woodland neighborhoods meet around the village square.",true)
site(city,"silverhollow_market","Village market",64,61,"market","Cottages and timber stalls surround the paved market lane.")
site(city,"ancient_forest","Ancient forest",28,28,"forest","Moss and old trees cover the rise above the village.")
site(city,"woodland_hamlet","Woodland hamlet",44,107,"settlement","A row of cottages on the far bank shares the village bridge.")
site(city,"hidden_pathways","Hidden pathways",113,54,"path","A narrow approach to the ruins winds through the undergrowth.")
site(city,"oathroot_ruins","Oathroot Ruins",108,37,"ruins","Broken arches and pillars mark the end of the forest trail.",true)
site(city,"river","River crossing",41,86,"crossing","The bridge links the wooded banks and the hamlet.")
site(city,"woodland_clearing","Woodland clearing",84,104,"clearing","The hamlet trail opens onto grass below the wooded rise.")
reserve(city,"entrance","silverhollow",56,53)
reserve(city,"npc","silverhollow_market",63,64)
reserve(city,"entrance","oathroot_ruins",108,39)
reserve(city,"encounter","hidden_pathways",111,54)

local outdoors=survey("thornwood_outdoors","Thornwood River Valleys",192,"outdoor",129,13,96,
    "Wooded ridges funnel the roads between the river, remote hamlets, and a hillside cave.")
outdoors.links={
    {to="thornwood",x=1,y=96,targetX=128,targetY=64},
    {to="thornwood_wilds",x=192,y=96,targetX=1,targetY=128}
}
oval(outdoors,"forest_moss",49,48,44,35,1)
oval(outdoors,"forest_moss",46,45,32,26,2)
oval(outdoors,"forest_moss",43,42,21,17,3)
oval(outdoors,"forest_moss",139,45,43,34,1)
oval(outdoors,"forest_moss",141,41,30,23,2)
oval(outdoors,"forest_moss",142,40,17,14,3)
oval(outdoors,"forest_moss",36,150,29,32,1)
oval(outdoors,"forest_moss",31,154,20,23,2)
oval(outdoors,"forest_moss",142,164,30,19,1)
oval(outdoors,"meadow_grass",72,144,25,16,0)
oval(outdoors,"meadow_grass",128,81,25,13,0)
oval(outdoors,"meadow_grass",161,145,19,17,0)
oval(outdoors,"marsh_ground",111,159,24,23,0)
oval(outdoors,"marsh_water",114,166,12,9,0)
terrain(outdoors,"marsh_water",108,159,12,11,0,true)
terrain(outdoors,"village_cobble",59,137,25,13,0,false)
terrain(outdoors,"village_cobble",151,144,20,11,0,false)

road(outdoors,"valley_road",{{1,96},{43,96},{43,91},{103,91},{103,96},{192,96}},"forest_leaf_litter",1)
road(outdoors,"river_hamlet_road",{{65,91},{65,144},{92,144}},"forest_leaf_litter",1)
road(outdoors,"marsh_approach",{{92,144},{92,165},{103,165}},"forest_leaf_litter",0)
road(outdoors,"ridge_road",{{129,96},{129,76},{158,76},{158,63},{166,63}},"forest_leaf_litter",1)
road(outdoors,"ferry_road",{{155,96},{155,150},{174,150}},"forest_leaf_litter",1)
road(outdoors,"woodcutters_lane",{{108,96},{108,80},{139,80}},"forest_leaf_litter",1)
river(outdoors,{{1,112},{28,104},{65,114},{101,124},{126,127},{155,130},{192,134}},3)
crossing(outdoors,65,108,120,"river_hamlet")
crossing(outdoors,155,124,136,"ferry_hamlet")
grove(outdoors,44,47,38,33,7)
grove(outdoors,98,46,22,25,7)
grove(outdoors,143,46,40,31,7)
grove(outdoors,33,149,26,29,6)
grove(outdoors,90,125,14,23,6)
grove(outdoors,149,176,29,13,6)
grove(outdoors,176,111,14,15,6)

cluster(outdoors,"thornwood_cottage","river_hamlet",{{60,139},{69,138},{76,138},{69,150},{85,148},{78,153}})
cluster(outdoors,"thornwood_cottage","ferry_hamlet",{{150,144},{161,145},{168,145},{166,155},{171,152}})
cluster(outdoors,"cottage","woodcutters",{{116,79},{123,75},{137,77},{137,84}})
cluster(outdoors,"fallen_log","woodcutters",{{115,83},{121,85},{141,83}})
cluster(outdoors,"fern_cluster","marsh_bank",{{96,154},{99,161},{104,171},{115,177},{124,168}})
cluster(outdoors,"gray_boulder","hillside_cave",{{161,60},{165,59},{170,61}})
add(outdoors,"broken_arch",166,61,"hillside_cave")
add(outdoors,"stone_well",70,145,"river_hamlet")
add(outdoors,"signpost",156,97,"ferry_hamlet")

site(outdoors,"river_hamlet","River hamlet",67,143,"settlement","A raised bridge links the cottage yards to the valley road.")
site(outdoors,"ferry_hamlet","Far-bank hamlet",159,150,"settlement","A small cluster of houses sits where the upper bank narrows.")
site(outdoors,"woodcutters","Woodcutters’ cottages",127,80,"settlement","Timber yards occupy a sheltered break below the ridge.")
site(outdoors,"marsh_bank","Marsh margin",101,165,"marsh","Patches of water and reeds interrupt the forest floor.")
site(outdoors,"hillside_cave","Hillside cave entrance",166,63,"cave","A timber trail approaches the broken stone arch below the ridge.")
site(outdoors,"western_ridge","Wooded ridge",48,47,"ridge","Old trees spread across three moss-covered terraces.")
reserve(outdoors,"entrance","hillside_cave",166,63)
reserve(outdoors,"npc","river_hamlet",67,142)
reserve(outdoors,"encounter","marsh_bank",101,165)
encounter(outdoors,"valley_edge","Valley edge","low",{2,5},"easy",{24,84,21,19},{{x=27,y=95},{x=37,y=92}})
encounter(outdoors,"marsh_group","Marsh path group","group",{5,9},"moderate",{90,153,24,23},{{x=96,y=165},{x=102,y=165}})
encounter(outdoors,"ridge_roam","Ridge wanderers","wandering",{5,10},"moderate",{119,64,29,23},{{x=129,y=77},{x=137,y=80}})
encounter(outdoors,"riverbank_rare","River-bank rare sighting","rare",{8,12},"hard",{140,102,23,22},{{x=153,y=112},{x=159,y=119}})

local wilds=survey("thornwood_wilds","Thornwood Deep Forest",256,"wilderness",321,14,128,
    "Old-growth slopes, marsh channels, and ruin approaches beyond the last maintained trail.")
wilds.links={{to="thornwood_outdoors",x=1,y=128,targetX=192,targetY=96}}
oval(wilds,"forest_moss",68,62,62,53,1)
oval(wilds,"forest_moss",60,59,47,40,2)
oval(wilds,"forest_moss",53,52,29,24,3)
oval(wilds,"forest_moss",188,64,59,52,1)
oval(wilds,"forest_moss",194,57,43,40,2)
oval(wilds,"forest_moss",203,52,28,24,3)
oval(wilds,"forest_moss",54,211,46,38,1)
oval(wilds,"forest_moss",49,222,31,25,2)
oval(wilds,"forest_moss",182,219,64,34,1)
oval(wilds,"forest_moss",197,225,40,25,2)
oval(wilds,"meadow_grass",96,111,25,16,0)
oval(wilds,"meadow_grass",126,196,23,19,0)
oval(wilds,"meadow_grass",201,141,21,19,0)
oval(wilds,"marsh_ground",216,177,28,24,0)
oval(wilds,"marsh_water",219,177,16,12,0)
terrain(wilds,"marsh_water",211,172,16,11,0,true)
terrain(wilds,"ruined_cobble",178,76,23,23,1,false)
terrain(wilds,"ruined_cobble",186,213,28,17,1,false)

road(wilds,"old_forest_trail",{{1,128},{50,128},{50,120},{119,120},{119,128},{209,128}},"forest_leaf_litter",1)
road(wilds,"camp_trail",{{90,120},{90,107},{105,107}},"forest_leaf_litter",0)
road(wilds,"arch_approach",{{190,128},{190,111},{188,111},{188,97}},"forest_leaf_litter",1)
road(wilds,"southern_crossing",{{129,128},{129,196},{107,196}},"forest_leaf_litter",1)
road(wilds,"vault_trail",{{129,196},{158,196},{158,217},{193,217}},"forest_leaf_litter",0)
road(wilds,"cave_trail",{{76,196},{107,196},{107,217},{72,217}},"forest_leaf_litter",0)
river(wilds,{{1,166},{39,148},{73,159},{103,174},{129,163},{164,174},{199,172},{228,181},{256,174}},4)
crossing(wilds,129,156,170,"deep_ford")
grove(wilds,65,62,54,50,8)
grove(wilds,168,67,47,46,7)
grove(wilds,221,88,28,33,7)
grove(wilds,47,208,34,35,8)
grove(wilds,107,235,30,18,7)
grove(wilds,174,225,29,24,7)
grove(wilds,234,209,18,30,7)

cluster(wilds,"cottage","trail_camp",{{94,104},{101,110},{105,104}})
cluster(wilds,"fallen_log","trail_camp",{{93,113},{109,111}})
cluster(wilds,"ashen_ruined_watchfort","ridge_ruins",{{194,84}})
cluster(wilds,"ruin_pillar","ridge_ruins",{{182,83},{195,91},{200,92}})
cluster(wilds,"broken_arch","ridge_ruins",{{188,94},{198,88}})
cluster(wilds,"gray_boulder","forest_cave",{{68,216},{72,213},{74,214}})
cluster(wilds,"ruin_pillar","root_vault",{{193,213},{198,214},{205,214},{210,217}})
cluster(wilds,"rubble_pile","root_vault",{{189,216},{204,220},{213,215}})
add(wilds,"broken_arch",200,215,"root_vault")
add(wilds,"broken_arch",71,215,"forest_cave")
add(wilds,"stone_well",99,106,"trail_camp")
add(wilds,"signpost",130,197,"deep_ford")

site(wilds,"trail_camp","Forest trail camp",98,108,"settlement","Three old huts and a well stand beside the maintained approach.")
site(wilds,"ridge_ruins","Ridge ruins",188,97,"ruins","The remains of an old enclosure sit above the trail.")
site(wilds,"deep_ford","Deep forest crossing",129,164,"crossing","A wooden span threads between the deep river banks.")
site(wilds,"open_hollow","Old-growth hollow",201,141,"clearing","A small meadow opens in the enclosed valley.")
site(wilds,"forest_cave","Forest cave entrance",72,217,"cave","A low arch stands under the southern ridge.")
site(wilds,"root_vault","Overgrown vault entrance",200,218,"dungeon","Ruin pillars and fallen stone mark the approach to the vault.")
reserve(wilds,"entrance","forest_cave",72,217)
reserve(wilds,"entrance","root_vault",200,218)
reserve(wilds,"npc","trail_camp",98,108)
reserve(wilds,"encounter","ridge_ruins",188,97)
encounter(wilds,"hollow_high","Old-growth hollow","high",{10,15},"hard",{185,131,28,22},{{x=198,y=141},{x=208,y=145}})
encounter(wilds,"ridge_elite","Ridge ruins","elite",{13,18},"elite",{176,86,26,21},{{x=186,y=96},{x=197,y=98}})
encounter(wilds,"forest_cave_dungeon","Forest cave mouth","dungeon",{14,20},"hard",{62,209,23,17},{{x=72,y=217},{x=78,y=217}})
encounter(wilds,"vault_boss","Vault approach","boss",{19,24},"boss",{187,209,27,23},{{x=200,y=218},{x=206,y=224}})

AW.Layouts.thornwood=city
AW.Layouts.thornwood_outdoors=outdoors
AW.Layouts.thornwood_wilds=wilds
