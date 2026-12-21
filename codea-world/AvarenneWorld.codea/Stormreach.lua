AW = AW or {}
AW.Layouts = AW.Layouts or {}

local function survey(id, name, size, kind, originX, x, y, note)
    return {
        id=id, name=name, width=size, height=size, zoneKind=kind,
        realmId=kind~="city" and "stormreach_coast" or nil,
        origin={x=originX,y=(256-size)/2+1},spawn={x=x,y=y,zoom=0.62},
        default={ground="river_pebbles",z=0},note=note,
        layers={},objects={},sites={},roads={},rivers={},points={},encounters={},links={}
    }
end

local function terrain(map, ground, x, y, w, h, z, blocked)
    map.layers[#map.layers+1]={ground=ground,x=x,y=y,w=w,h=h,z=z,blocked=blocked}
end

local function shelf(map, x, y, rx, ry, z)
    for offset=-ry,ry do
        local half=math.floor(rx*math.sqrt(1-(offset/ry)^2))
        terrain(map,"mountain_bedrock",x-half,y+offset,half*2+1,1,z)
    end
end

local function shoreline(map, points, headlands)
    local segment, cliffIndex=2,1
    for x=1,map.width do
        if x>points[segment][1] then segment=segment+1 end
        local a,b=points[segment-1],points[segment]
        local fraction=(x-a[1])/(b[1]-a[1])
        local y=math.floor(a[2]+(b[2]-a[2])*fraction+0.5)
        local headland=headlands[cliffIndex]
        if headland and x>headland[2] then
            cliffIndex=cliffIndex+1
            headland=headlands[cliffIndex]
        end
        if headland and x>=headland[1] then
            local edge=math.min(x-headland[1],headland[2]-x)
            terrain(map,"mountain_bedrock",x,y-10,1,10,1)
            if edge>=2 then terrain(map,"mountain_bedrock",x,y-6,1,6,2) end
            if edge>=6 and headland[3] then terrain(map,"mountain_bedrock",x,y-4,1,4,3) end
        else
            terrain(map,"beach_sand",x,y-7,1,7,0,false)
        end
        local shallowDepth=math.min(12,map.height-y+1)
        terrain(map,"coastal_water",x,y,1,shallowDepth,0,true)
        if y+shallowDepth<=map.height then
            terrain(map,"deep_water",x,y+shallowDepth,1,map.height-y-shallowDepth+1,0,true)
        end
    end
end

local function road(map, id, points, ground, radius)
    map.roads[#map.roads+1]={id=id,centerline=points}
    for index=2,#points do
        local a,b=points[index-1],points[index]
        local x,y=math.min(a[1],b[1]),math.min(a[2],b[2])
        if a[2]==b[2] then
            terrain(map,ground,x,y-radius,math.abs(a[1]-b[1])+1,radius*2+1,0,false)
        else
            terrain(map,ground,x-radius,y,radius*2+1,math.abs(a[2]-b[2])+1,0,false)
        end
    end
end

local function add(map, art, x, y, siteId)
    map.objects[#map.objects+1]={id=art.."_"..x.."_"..y,art=art,x=x,y=y,siteId=siteId}
end

local function cluster(map, art, siteId, positions)
    for _,p in ipairs(positions) do add(map,art,p[1],p[2],siteId) end
end

local function pier(map, x, y, length, siteId)
    terrain(map,"dock_planks",x-1,y,3,length,0,false)
    add(map,"mooring_post",x,y+length-1,siteId)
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
        difficulty=difficulty,bounds={x=bounds[1],y=bounds[2],w=bounds[3],h=bounds[4]},suggestedSpawns=spawns}
end

local city=survey("stormreach_coast","Stormreach Coast",128,"city",1,60,64,
    "A harbor city with warehouse quays, fishing landings, and a lighthouse above the cliffs.")
city.zoneName="Seabreak and Beaconwatch"
city.links={{to="stormreach_outdoors",x=128,y=64,targetX=1,targetY=96}}

shelf(city,30,37,24,18,1)
shelf(city,98,31,25,19,1)
shelf(city,101,31,15,12,2)
shoreline(city,{{1,99},{16,95},{33,101},{49,92},{61,81},{75,78},{91,83},{102,96},{113,99},{128,85}},
    {{12,39,true},{101,121}})
terrain(city,"clay_brick_paving",33,46,20,13,0,false)
terrain(city,"stone_flagstones",52,53,35,22,0,false)
terrain(city,"clay_brick_paving",88,44,23,17,0,false)
terrain(city,"stone_flagstones",49,74,12,7,0,false)
terrain(city,"stone_flagstones",62,70,25,6,0,false)
terrain(city,"stone_flagstones",89,70,12,10,0,false)
terrain(city,"dock_planks",59,76,31,3,0,false)
terrain(city,"beach_sand",45,84,11,6,0,false)
terrain(city,"beach_sand",107,91,12,4,0,false)

road(city,"seabreak_road",{{13,64},{128,64}},"stone_flagstones",1)
road(city,"upper_quarter_lanes",{{41,64},{41,49},{98,49},{98,64}},"stone_flagstones",1)
road(city,"market_to_quays",{{66,49},{66,76},{91,76}},"stone_flagstones",1)
road(city,"west_landing_lane",{{46,64},{46,87},{48,87},{48,91}},"stone_flagstones",1)
road(city,"lighthouse_road",{{34,64},{34,87},{28,87},{28,91}},"stone_flagstones",1)
road(city,"east_landing_lane",{{114,64},{114,94}},"stone_flagstones",1)
terrain(city,"stone_flagstones",27,92,3,2,1,false)
terrain(city,"stone_flagstones",27,94,3,2,2,false)
terrain(city,"stone_flagstones",27,96,3,1,3,false)
pier(city,64,78,21,"docks")
pier(city,77,78,19,"docks")
pier(city,90,78,17,"docks")
pier(city,48,90,11,"fishing_village")
pier(city,114,96,9,"fishing_landing")

cluster(city,"coastal_fisher_cottage","seabreak",{
    {29,50},{35,46},{39,53},{46,46},{49,53},{38,60},{48,60},{30,69},{39,70},
    {51,67},{56,72},{83,58},{88,53},{96,43},{104,45},{98,52},{108,52},{104,60},
    {96,66},{105,69},{90,66},{91,57},{57,48},{64,46},{72,47},{79,48},{88,45}})
cluster(city,"townhouse","seabreak",{{54,55},{60,54},{73,54},{81,54},{44,71},{91,69},{104,56}})
cluster(city,"market_stall","seabreak_market",{{55,58},{59,58},{71,58},{74,58},{78,58},{71,66},{76,66}})
cluster(city,"harbor_warehouse","warehouses",{{54,76},{59,72},{70,74},{76,73},{83,74},{95,77},{100,72}})
cluster(city,"oak_barrels","docks",{{60,79},{64,84},{76,80},{89,83},{92,78}})
cluster(city,"wooden_crates","warehouses",{{61,76},{77,76},{86,75},{99,79}})
cluster(city,"fishing_boat","harbor",{{67,90},{72,96},{81,84},{87,91},{93,93}})
cluster(city,"coastal_fisher_cottage","fishing_village",{{45,83},{50,83},{53,86},{52,90}})
cluster(city,"coastal_fisher_cottage","fishing_landing",{{109,88},{116,89},{119,93},{109,94}})
cluster(city,"fishing_nets","fishing_landing",{{112,98},{114,101}})
add(city,"inn",61,48,"seabreak")
add(city,"market_hall",74,51,"seabreak_market")
add(city,"stone_fountain",67,59,"seabreak_market")
add(city,"coastal_lighthouse",30,96,"beaconwatch")
add(city,"gray_boulder",109,92,"coastal_cliffs")
add(city,"fishing_boat",117,104,"fishing_landing")
add(city,"fishing_boat",51,101,"fishing_village")

site(city,"seabreak","Seabreak",60,64,"port","Stone streets link the city's upper quarters to the harbor.",true)
site(city,"seabreak_market","Harbor market",67,61,"market","The market square connects the main street to the warehouse quays.")
site(city,"harbor","Harbor",70,88,"water","The protected inlet has separate berths along the quay.")
site(city,"docks","Docks",77,82,"dock","Three timber piers project from the stone quay.")
site(city,"warehouses","Warehouses",85,73,"building","A line of storehouses faces the harbor road.")
site(city,"beaconwatch","Beaconwatch",28,96,"outpost","A coastal lighthouse overlooks the raised headland.",true)
site(city,"fishing_village","Fishing village",49,86,"settlement","A group of fishing cottages stands near the western landing.")
site(city,"coastal_cliffs","Coastal cliffs",110,95,"cliff","Bare stone shelves rise above the outer harbor.")
site(city,"fishing_landing","Fishing landing",113,93,"settlement","Fishing cottages flank the farther beach and short pier.")
reserve(city,"entrance","warehouses",85,74)
reserve(city,"entrance","beaconwatch",28,96)
reserve(city,"npc","seabreak_market",64,62)
reserve(city,"encounter","docks",77,84)

local outdoors=survey("stormreach_outdoors","Stormreach Coastal Road",192,"outdoor",129,11,96,
    "A stone coastal road links sheltered coves below raised limestone and granite shelves.")
outdoors.links={
    {to="stormreach_coast",x=1,y=96,targetX=128,targetY=64},
    {to="stormreach_wilds",x=192,y=96,targetX=1,targetY=128}
}
shelf(outdoors,43,56,37,28,1)
shelf(outdoors,42,54,26,18,2)
shelf(outdoors,144,59,36,27,1)
shelf(outdoors,154,52,20,17,2)
shelf(outdoors,166,79,20,14,1)
shoreline(outdoors,{{1,117},{19,116},{38,123},{57,143},{77,132},{93,118},{114,121},
    {133,143},{157,142},{175,130},{192,133}},{{30,63,true},{124,165,true}})
terrain(outdoors,"beach_sand",78,105,29,6,0,false)
terrain(outdoors,"stone_flagstones",88,106,16,8,0,false)
terrain(outdoors,"stone_flagstones",144,119,25,8,0,false)
terrain(outdoors,"beach_sand",172,117,12,7,0,false)

road(outdoors,"coastal_road",{{1,96},{40,96},{40,91},{78,91},{78,96},{129,96},{129,103},
    {168,103},{168,96},{192,96}},"stone_flagstones",1)
road(outdoors,"beach_village_road",{{92,96},{92,111},{96,111},{96,118}},"stone_flagstones",1)
road(outdoors,"inland_hamlet_road",{{60,91},{60,74},{81,74}},"stone_flagstones",1)
road(outdoors,"cliff_cottages_lane",{{154,103},{154,124},{166,124}},"stone_flagstones",1)
road(outdoors,"cave_approach",{{48,91},{48,119},{49,119}},"stone_flagstones",0)
road(outdoors,"small_landing_lane",{{176,96},{176,121},{178,121},{178,130}},"stone_flagstones",0)
pier(outdoors,96,117,13,"beach_village")
pier(outdoors,178,129,10,"small_landing")
terrain(outdoors,"mountain_bedrock",48,120,3,4,1,false)
terrain(outdoors,"mountain_bedrock",48,124,3,3,2,false)
terrain(outdoors,"mountain_bedrock",48,127,3,2,3,false)

cluster(outdoors,"coastal_fisher_cottage","beach_village",{{82,106},{86,109},{92,105},{101,108},{105,111},{101,115}})
cluster(outdoors,"coastal_fisher_cottage","cliff_cottages",{{147,119},{151,121},{158,120},{162,119},{168,121}})
cluster(outdoors,"cottage","inland_hamlet",{{65,70},{69,77},{76,71},{80,77}})
cluster(outdoors,"coastal_fisher_cottage","small_landing",{{174,121},{181,122},{184,124}})
cluster(outdoors,"gray_boulder","cliff_cave",{{46,124},{51,126},{46,129},{53,130}})
cluster(outdoors,"gray_boulder","windward_ridge",{{31,53},{43,55},{49,58},{53,48},{142,59},{146,62}})
cluster(outdoors,"leafy_bush","inland_hamlet",{{63,79},{70,80},{76,75},{82,77}})
cluster(outdoors,"oak_barrels","beach_village",{{92,114},{95,122},{97,113},{103,113}})
cluster(outdoors,"fishing_boat","beach_village",{{98,125},{101,124}})
cluster(outdoors,"fishing_nets","small_landing",{{177,130},{179,131}})
add(outdoors,"broken_arch",49,126,"cliff_cave")
add(outdoors,"fishing_boat",181,137,"small_landing")
add(outdoors,"inn",77,75,"inland_hamlet")
add(outdoors,"signpost",154,104,"cliff_cottages")

site(outdoors,"beach_village","Beach village",94,111,"settlement","Fishing cottages and a timber landing sit inside the sandy cove.")
site(outdoors,"inland_hamlet","Inland hamlet",71,74,"settlement","Cottages stand where the road turns out of the coastal wind.")
site(outdoors,"cliff_cottages","Cliff cottages",155,124,"settlement","A short spur connects the houses below the broad rock shelf.")
site(outdoors,"cliff_cave","Cliff cave entrance",49,128,"cave","Stepped stone makes a narrow approach to a break in the cliff.")
site(outdoors,"small_landing","Outer landing",178,128,"landing","A small pier serves scattered fishing cottages.")
site(outdoors,"windward_ridge","Windward ridge",43,55,"ridge","Stepped rock and wind-cut ledges interrupt the inland road.")
reserve(outdoors,"entrance","cliff_cave",49,128)
reserve(outdoors,"npc","beach_village",94,111)
reserve(outdoors,"encounter","windward_ridge",44,57)
encounter(outdoors,"road_low","Coastal road verge","low",{2,5},"easy",{18,85,24,20},{{x=28,y=96},{x=34,y=94}})
encounter(outdoors,"landing_group","Landing approach group","group",{5,9},"moderate",{166,112,20,22},{{x=176,y=119},{x=178,y=128}})
encounter(outdoors,"ridge_wander","Windward ridge wanderers","wandering",{5,10},"moderate",{34,46,22,21},{{x=44,y=57},{x=48,y=54}})
encounter(outdoors,"cove_rare","Cove rare sighting","rare",{8,12},"hard",{101,103,23,18},{{x=108,y=113},{x=116,y=116}})

local wilds=survey("stormreach_wilds","Stormreach Outer Headlands",256,"wilderness",321,12,128,
    "A remote coastal track passes raised headlands, a fishing camp, and ruined cliff defenses.")
wilds.links={{to="stormreach_outdoors",x=1,y=128,targetX=192,targetY=96}}
shelf(wilds,59,73,51,51,1)
shelf(wilds,52,68,39,37,2)
shelf(wilds,48,64,23,21,3)
shelf(wilds,167,76,55,48,1)
shelf(wilds,169,71,41,34,2)
shelf(wilds,174,65,24,20,3)
shelf(wilds,224,103,27,25,1)
shoreline(wilds,{{1,165},{24,162},{50,178},{74,168},{98,151},{122,148},{141,171},
    {166,190},{189,177},{215,192},{235,185},{256,192}},{{27,64,true},{137,170,true},{201,245,true}})
terrain(wilds,"beach_sand",89,139,26,7,0,false)
terrain(wilds,"stone_flagstones",93,140,23,7,0,false)
terrain(wilds,"stone_flagstones",185,151,18,8,0,false)
terrain(wilds,"ruined_cobble",151,137,25,18,1,false)
terrain(wilds,"ruined_cobble",207,155,29,20,1,false)
terrain(wilds,"ruined_cobble",213,160,18,12,2,false)

road(wilds,"outer_coastal_track",{{1,128},{53,128},{53,124},{89,124},{89,128},{140,128},{140,124},
    {179,124},{179,128},{245,128}},"stone_flagstones",1)
road(wilds,"fishing_camp_path",{{102,128},{102,143},{108,143},{108,149}},"stone_flagstones",1)
road(wilds,"outer_hamlet_track",{{189,128},{189,155},{199,155},{199,175}},"stone_flagstones",1)
road(wilds,"cliff_cave_track",{{43,128},{43,148},{54,148},{54,163}},"stone_flagstones",0)
road(wilds,"broken_fort_track",{{162,124},{162,136},{165,136},{165,140}},"ruined_cobble",1)
road(wilds,"headland_ruins_track",{{215,128},{215,151},{224,151},{224,163}},"ruined_cobble",1)
terrain(wilds,"mountain_bedrock",53,164,3,4,1,false)
terrain(wilds,"mountain_bedrock",53,168,3,2,2,false)
terrain(wilds,"mountain_bedrock",53,170,3,2,3,false)
terrain(wilds,"ruined_cobble",224,156,1,3,1,false)
terrain(wilds,"ruined_cobble",224,159,1,5,2,false)
pier(wilds,108,148,11,"outer_fishing_camp")
pier(wilds,199,176,13,"outer_hamlet")

cluster(wilds,"coastal_fisher_cottage","outer_fishing_camp",{{94,141},{101,139},{107,140},{111,144},{115,142}})
cluster(wilds,"cottage","outer_hamlet",{{185,153},{194,152},{191,158},{198,154},{200,159}})
cluster(wilds,"gray_boulder","outer_cliff_cave",{{50,166},{55,167},{57,169}})
cluster(wilds,"ruin_pillar","broken_fort",{{155,141},{158,145},{171,146},{173,143}})
cluster(wilds,"rubble_pile","broken_fort",{{154,143},{171,150},{173,152}})
cluster(wilds,"ruin_pillar","headland_dungeon",{{216,157},{228,163},{230,169},{220,170}})
cluster(wilds,"broken_arch","headland_dungeon",{{223,160},{229,166}})
cluster(wilds,"gray_boulder","outer_rocks",{{74,146},{78,148},{83,148},{87,150},{236,146},{239,150}})
cluster(wilds,"fishing_nets","outer_fishing_camp",{{107,150},{108,154},{103,145}})
cluster(wilds,"fishing_boat","outer_fishing_camp",{{110,156},{112,157}})
add(wilds,"fishing_boat",202,185,"outer_hamlet")
add(wilds,"broken_arch",54,170,"outer_cliff_cave")
add(wilds,"ashen_ruined_watchfort",164,141,"broken_fort")
add(wilds,"ashen_ruined_watchfort",221,158,"headland_dungeon")
add(wilds,"stone_well",192,155,"outer_hamlet")

site(wilds,"outer_fishing_camp","Outer fishing camp",101,143,"settlement","A handful of huts and a narrow pier sit below the outer track.")
site(wilds,"outer_hamlet","Headland hamlet",189,155,"settlement","The last group of cottages overlooks the farther mooring.")
site(wilds,"outer_cliff_cave","Outer cliff cave entrance",54,172,"cave","Cut stone leads up to an arch in the raised cliff.")
site(wilds,"broken_fort","Ruined coastal fort",163,145,"ruins","The remains of low defenses sit on a shelf above the track.")
site(wilds,"headland_dungeon","Headland vault entrance",224,163,"dungeon","A vaulted approach remains below the broken high fortification.")
site(wilds,"outer_rocks","Outer rock field",79,148,"cliff","Fallen rock lies between the coastal track and the high shore.")
reserve(wilds,"entrance","outer_cliff_cave",54,172)
reserve(wilds,"entrance","headland_dungeon",224,163)
reserve(wilds,"npc","outer_fishing_camp",102,143)
reserve(wilds,"encounter","broken_fort",163,145)
encounter(wilds,"outer_rocks_high","Outer rock field","high",{10,15},"hard",{71,137,25,22},{{x=76,y=145},{x=84,y=151}})
encounter(wilds,"fort_elite","Ruined coastal fort","elite",{13,18},"elite",{150,139,29,19},{{x=161,y=146},{x=168,y=151}})
encounter(wilds,"cliff_cave_dungeon","Outer sea cave","dungeon",{15,20},"hard",{47,158,18,19},{{x=54,y=172},{x=58,y=168}})
encounter(wilds,"headland_boss","Headland vault approach","boss",{20,25},"boss",{211,153,25,22},{{x=224,y=163},{x=225,y=170}})

AW.Layouts.stormreach_coast=city
AW.Layouts.stormreach_outdoors=outdoors
AW.Layouts.stormreach_wilds=wilds
