AW = AW or {}

-- The recovery path may replay this tab after loading missing city survey tabs.
if not AW.Layouts or not AW.Layouts.crownreach or not AW.Layouts.frostveil then return end
if AW.Layouts.crownreach_wilds and AW.Layouts.frostveil_wilds then return end

local function paint(map, x, y, w, h, ground, z, blocked)
    map.layers[#map.layers + 1] = {x=x, y=y, w=w, h=h, ground=ground, z=z, blocked=blocked}
end

local function contour(map, cx, cy, rx, ry, ground, z, blocked)
    for y=math.max(1,cy-ry),math.min(map.height,cy+ry) do
        local dy=(y-cy)/ry
        local span=math.floor(rx*math.sqrt(1-dy*dy))
        local left=math.max(1,cx-span)
        local right=math.min(map.width,cx+span)
        if left<=right then paint(map,left,y,right-left+1,1,ground,z,blocked) end
    end
end

local function route(map, field, id, points, ground, radius, level, gap)
    map[field][#map[field]+1]={id=id,centerline=points}
    if not ground then return end
    for index=2,#points do
        local a,b=points[index-1],points[index]
        local steps=math.max(math.abs(b[1]-a[1]),math.abs(b[2]-a[2]),1)
        for step=0,steps do
            local x=math.floor(a[1]+(b[1]-a[1])*step/steps+0.5)
            local y=math.floor(a[2]+(b[2]-a[2])*step/steps+0.5)
            if not gap or not gap(x,y) then
                local left,right=math.max(1,x-radius),math.min(map.width,x+radius)
                local top,bottom=math.max(1,y-radius),math.min(map.height,y+radius)
                paint(map,left,top,right-left+1,bottom-top+1,ground,level,field=="rivers")
            end
        end
    end
end

local function props(map, art, positions)
    for _,p in ipairs(positions) do
        map.objects[#map.objects+1]={id=art.."."..p[1].."."..p[2],art=art,x=p[1],y=p[2]}
    end
end

local function grove(map, art, x, y, w, h, spacing)
    local trees={}
    for row=0,math.floor((h-1)/spacing) do
        for column=0,math.floor((w-2)/spacing) do
            local tx=x+column*spacing+(row%2)
            local ty=y+row*spacing+((column+row)%3)
            if tx<x+w and ty<y+h and (row*3+column*5)%11~=2 then
                trees[#trees+1]={tx,ty}
            end
        end
    end
    props(map,art,trees)
end

local function site(map, id, name, x, y, kind, text)
    map.sites[#map.sites+1]={id=id,name=name,x=x,y=y,kind=kind,text=text}
end

local function point(map, kind, siteId, x, y)
    map.points[#map.points+1]={kind=kind,siteId=siteId,x=x,y=y,active=false}
end

local function reserve(map, id, name, kind, minimum, maximum, difficulty, x, y, w, h)
    map.encounters[#map.encounters+1]={
        id=id,name=name,kind=kind,minLevel=minimum,maxLevel=maximum,difficulty=difficulty,
        bounds={x=x,y=y,w=w,h=h},
        suggestedSpawns={{x=x+math.floor(w/3),y=y+math.floor(h/3)},
            {x=x+math.floor(w*2/3),y=y+math.floor(h*2/3)}}
    }
end

local function extendCity(map, dx, dy)
    local function translate(p)
        p.x,p.y=p.x+dx,p.y+dy
    end
    translate(map.spawn)
    for _,key in ipairs({"layers","tiles","objects","sites","points"}) do
        for _,p in ipairs(map[key] or {}) do translate(p) end
    end
    for _,key in ipairs({"roads","rivers"}) do
        for _,way in ipairs(map[key] or {}) do
            for _,p in ipairs(way.centerline) do p[1],p[2]=p[1]+dx,p[2]+dy end
        end
    end
    map.width,map.height=128,128
    map.realmId,map.zoneKind=map.id,"city"
    map.origin,map.links,map.encounters={x=1,y=65},{},{}
    map.overviewZoom=0.115
end

local function territory(realm,id,name,size,originX,originY,kind,ground,light,spawnX,spawnY,note)
    return {
        id=id,name=name,realmId=realm,zoneKind=kind,width=size,height=size,
        origin={x=originX,y=originY},spawn={x=spawnX,y=spawnY,zoom=0.58},
        default={ground=ground,z=0},light=light,note=note,
        layers={},objects={},sites={},points={},roads={},rivers={},links={},encounters={}
    }
end

local function connect(west,east)
    local yWest,yEast=west.height/2,east.height/2
    west.links[#west.links+1]={to=east.id,x=west.width,y=yWest,targetX=1,targetY=yEast}
    east.links[#east.links+1]={to=west.id,x=1,y=yEast,targetX=west.width,targetY=yWest}
end

local crown=AW.Layouts.crownreach
extendCity(crown,40,30)
crown.note="Valecrown's royal terraces and market neighborhoods give way to fortified roads and river farms."

-- The original capital is surrounded by new city districts, floodplains, and a broad outer park.
contour(crown,19,22,15,13,"golden_meadow",0)
contour(crown,109,14,18,11,"meadow_grass",1)
contour(crown,19,99,17,19,"golden_meadow",0)
contour(crown,106,98,16,24,"golden_meadow",0)
route(crown,"rivers","west_capital_river",{{1,55},{15,55},{24,53},{34,55},{41,55}},"shallow_river",1,0)
route(crown,"rivers","east_capital_river",{{87,55},{99,55},{110,57},{128,57}},"shallow_river",1,0)
route(crown,"rivers","north_branch",{{86,1},{86,16},{84,22},{84,31}},"shallow_river",1,0)
paint(crown,7,31,29,14,"clay_brick_paving",0)
paint(crown,90,29,32,15,"clay_brick_paving",0)
paint(crown,47,7,31,11,"palace_marble",1)
paint(crown,55,18,17,11,"limestone_paving",1)
paint(crown,13,62,18,11,"village_cobble",0)
paint(crown,99,67,16,10,"village_cobble",0)
for _,field in ipairs({{8,77,12,17},{26,80,15,14},{12,106,19,15},{45,90,14,22},
    {73,87,13,18},{96,81,13,15},{112,87,13,15},{89,111,15,12}}) do
    paint(crown,field[1],field[2],field[3],field[4],"tilled_earth",0)
end
route(crown,"roads","west_city_avenue",{{5,46},{43,46}},"limestone_paving",1,0)
route(crown,"roads","east_city_avenue",{{88,46},{122,46}},"limestone_paving",1,0)
route(crown,"roads","north_garden_walk",{{63,28},{63,18},{63,8}},"limestone_paving",1,1)
route(crown,"roads","western_bridge_road",{{22,32},{22,74}},"limestone_paving",1,0,function(_,y) return y>=52 and y<=56 end)
route(crown,"roads","eastern_bridge_road",{{107,30},{107,75}},"limestone_paving",1,0,function(_,y) return y>=53 and y<=60 end)
route(crown,"roads","south_gate_road",{{63,65},{63,122}},"village_cobble",1,0)
route(crown,"roads","farm_link_road",{{1,64},{28,64},{40,64},{88,64},{128,64}},"limestone_paving",1,0)
route(crown,"roads","south_farm_lane",{{21,74},{21,99},{107,99},{107,78}},"compact_dirt",1,0)
paint(crown,125,63,4,3,"compact_dirt",0,false)

props(crown,"townhouse",{{11,34},{16,34},{28,34},{33,34},{10,42},{17,42},{28,42},{35,42},
    {94,33},{100,33},{113,33},{119,33},{94,42},{100,42},{113,42},{120,42}})
props(crown,"market_hall",{{30,38},{114,38}})
props(crown,"merchant_shop",{{14,38},{99,38}})
props(crown,"civic_hall",{{58,13},{69,13}})
props(crown,"stone_fountain",{{20,39},{108,38},{63,14}})
props(crown,"town_gatehouse",{{64,81}})
props(crown,"wooden_bridge",{{22,54},{107,56}})
props(crown,"cottage",{{15,68},{28,68},{16,73},{30,73},{101,72},{114,72},{102,77},{114,77}})
props(crown,"sunfields_grain_barn",{{36,87},{50,101},{118,94}})
props(crown,"oak_tree",{{10,18},{17,14},{24,17},{29,21},{35,22},{95,15},{101,9},{110,10},{115,15},{121,13}})
grove(crown,"oak_tree",4,87,12,18,5)
grove(crown,"oak_tree",117,104,11,20,5)
props(crown,"wood_fence_nw_se",{{9,75},{14,75},{19,75},{27,78},{33,78},{40,78},{75,85},{82,85},{96,79},{102,79}})
props(crown,"market_stall",{{12,37},{16,42},{24,39},{31,42},{93,37},{96,40},{111,36},{119,40}})
props(crown,"wooden_wagon",{{18,70},{34,81},{103,68},{117,82}})
props(crown,"stone_well",{{16,69},{112,75}})

site(crown,"western_trade_ward","Western Trade Ward",22,46,"district","Tall houses and merchant courts line the road west of central Valecrown.")
site(crown,"eastern_trade_ward","Eastern Trade Ward",107,46,"district","A stone avenue and trade courts look toward the timber ferry bridge.")
site(crown,"north_royal_gardens","Northern Royal Gardens",63,22,"landmark","Marble walks lead through landscaped grounds above the castle terrace.")
site(crown,"west_bank_village","West Bank Village",22,70,"settlement","A sheltered crossing village stands amid southern farm plots.")
site(crown,"east_bank_village","East Bank Village",107,70,"settlement","Storehouses and fields line the road beyond the river.")
site(crown,"crown_south_gate","Southern Gate Road",63,84,"district","The capital pavement gives way to a broad farm road and open pasture.")
point(crown,"entrance","western_trade_ward",22,44)
point(crown,"npc","east_bank_village",107,70)
point(crown,"encounter","crown_south_gate",66,83)
reserve(crown,"south_gate_training","South Gate Pasture","low",4,8,1,65,79,13,13)
reserve(crown,"farmland_patrol","Farmland Patrol Route","wandering",7,12,2,36,104,13,15)

local crownOut=territory("crownreach","crownreach_outdoors","Crownreach River Plains",192,129,33,"outdoor",
    "meadow_grass",{254,246,224},12,96,"A farm road runs between hamlets, limestone rises, and the river before reaching the wild marches.")
contour(crownOut,28,38,22,24,"golden_meadow",1)
contour(crownOut,145,31,31,23,"golden_meadow",1)
contour(crownOut,154,152,26,26,"mountain_bedrock",1)
contour(crownOut,171,154,17,21,"mountain_bedrock",2)
contour(crownOut,33,151,23,22,"forest_moss",0)
contour(crownOut,45,151,23,17,"forest_leaf_litter",0)
contour(crownOut,106,145,28,18,"golden_meadow",0)
contour(crownOut,139,62,22,12,"golden_meadow",0)
route(crownOut,"rivers","plains_river",{{118,1},{118,34},{124,49},{124,70},{121,92},
    {121,106},{128,121},{128,140},{117,159},{117,176},{122,192}},"shallow_river",2,0)
for _,field in ipairs({{22,61,17,20},{43,62,16,20},{20,107,17,21},{42,113,13,17},
    {68,66,16,15},{88,65,17,15},{76,100,22,16},{72,128,22,15},{140,69,23,14},{165,74,13,14},
    {140,111,25,14},{144,128,20,12},{22,172,21,14},{82,170,24,15}}) do
    paint(crownOut,field[1],field[2],field[3],field[4],"tilled_earth",0)
end
paint(crownOut,25,81,31,27,"village_cobble",0)
paint(crownOut,76,82,23,17,"limestone_paving",0)
paint(crownOut,141,86,26,22,"village_cobble",0)
paint(crownOut,72,144,22,16,"clay_brick_paving",0)
route(crownOut,"roads","royal_plains_road",{{1,96},{40,96},{67,96},{82,93},{106,93},{117,96},
    {129,96},{151,96},{170,96},{192,96}},"compact_dirt",1,0,function(x) return x>=118 and x<=124 end)
route(crownOut,"roads","west_farm_lanes",{{38,64},{38,129},{58,145},{81,151}},"compact_dirt",1,0)
route(crownOut,"roads","southern_market_lane",{{89,95},{89,114},{84,132},{84,165},{84,184}},"compact_dirt",1,0)
route(crownOut,"roads","limestone_cave_approach",{{151,96},{151,114},{159,128},{160,145}},"compact_dirt",1,0)

props(crownOut,"cottage",{{29,86},{35,86},{46,86},{52,86},{28,104},{35,104},{47,104},{53,104},
    {145,90},{152,90},{160,90},{164,102},{150,105},{145,104},{76,149},{78,156},{91,156}})
props(crownOut,"sunfields_grain_barn",{{25,72},{55,74},{53,121},{97,75},{160,77},{160,116},{79,137}})
props(crownOut,"sunfields_farmhouse",{{45,77},{26,115},{80,108},{149,80},{147,118}})
props(crownOut,"market_hall",{{84,87},{92,149}})
props(crownOut,"inn",{{92,90},{157,103}})
props(crownOut,"wooden_bridge",{{121,96}})
props(crownOut,"stone_well",{{43,91},{86,91},{153,101},{89,154}})
props(crownOut,"market_stall",{{80,91},{85,90},{92,94},{78,153},{88,151}})
props(crownOut,"wooden_wagon",{{27,93},{54,89},{99,93},{146,94},{154,107},{91,147}})
props(crownOut,"granite_cliff_nw_se_h64",{{161,147},{165,147},{169,147}})
props(crownOut,"broken_arch",{{164,149}})
props(crownOut,"gray_boulder",{{155,146},{159,151},{168,151},{174,144}})
grove(crownOut,"oak_tree",8,10,47,44,7)
grove(crownOut,"oak_tree",8,132,46,32,6)
grove(crownOut,"oak_tree",145,13,39,34,7)
grove(crownOut,"autumn_tree",142,165,43,22,6)

site(crownOut,"western_farm_hamlet","Western Farm Hamlet",40,94,"settlement","Cottages and barns face the same compact dirt road from Valecrown.")
site(crownOut,"plains_market","Plains Market",89,93,"settlement","A market hall and roadside inn stand above the river crossing.")
site(crownOut,"farm_bridge","Farm Bridge",121,96,"crossing","A timber span carries the farm road over the river.")
site(crownOut,"east_riverside_hamlet","East Riverside Hamlet",152,94,"settlement","A second farming district stretches onto the drier east bank.")
site(crownOut,"south_orchard_hamlet","South Orchard Hamlet",84,152,"settlement","Orchard lanes and an open market square sit beside the southern fields.")
site(crownOut,"limestone_cave","Limestone Cave",163,150,"cave","A narrow rock opening rises above the eastern fields. The nearby hardpan leaves room for a staging camp.")
point(crownOut,"entrance","limestone_cave",163,151)
point(crownOut,"npc","plains_market",90,95)
point(crownOut,"entrance","east_riverside_hamlet",156,96)
point(crownOut,"encounter","south_orchard_hamlet",97,148)
reserve(crownOut,"riverbank_wanderers","Riverbank Meadow","wandering",8,13,2,99,51,16,19)
reserve(crownOut,"south_meadow_band","Southern Grassland","group",11,17,3,59,156,18,18)
reserve(crownOut,"outlying_estate","Outlying Estate Commons","high",15,20,3,164,110,23,18)
reserve(crownOut,"limestone_threshold","Limestone Threshold","dungeon",15,22,4,148,144,25,21)

local crownWild=territory("crownreach","crownreach_wilds","Crownreach Outer Country",256,321,1,"wilderness",
    "golden_meadow",{248,237,211},13,128,"The king's road opens into broad meadows, limestone hills and ruined river country.")
contour(crownWild,59,59,47,34,"forest_moss",0)
contour(crownWild,63,51,36,29,"forest_leaf_litter",0)
contour(crownWild,183,48,52,33,"mountain_bedrock",1)
contour(crownWild,198,43,31,20,"mountain_bedrock",2)
contour(crownWild,207,45,19,13,"mountain_bedrock",3)
contour(crownWild,47,215,38,33,"forest_moss",0)
contour(crownWild,179,213,51,30,"meadow_grass",0)
contour(crownWild,216,216,39,28,"mountain_bedrock",1)
contour(crownWild,226,230,25,19,"mountain_bedrock",2)
contour(crownWild,188,83,26,14,"meadow_grass",0)
contour(crownWild,221,168,28,25,"meadow_grass",0)
route(crownWild,"rivers","outer_country_river",{{128,1},{124,42},{125,76},{120,104},
    {120,147},{111,174},{111,210},{122,256}},"shallow_river",2,0)
paint(crownWild,41,117,20,22,"village_cobble",0)
paint(crownWild,160,115,21,21,"village_cobble",0)
paint(crownWild,180,190,34,27,"ruined_cobble",0)
route(crownWild,"roads","outer_country_road",{{1,128},{56,128},{84,127},{112,128},{130,128},
    {170,125},{202,130},{252,130}},"compact_dirt",1,0,function(x) return x>=117 and x<=123 end)
route(crownWild,"roads","northern_cave_trail",{{177,124},{177,95},{168,78},{165,56},{171,43}},
    "compact_dirt",0,0)
route(crownWild,"roads","ruined_court_trail",{{174,126},{186,144},{189,164},{197,181},{197,196}},
    "compact_dirt",1,0)
route(crownWild,"roads","western_woodland_trail",{{54,129},{54,176},{48,192}},
    "compact_dirt",1,0)
props(crownWild,"cottage",{{45,122},{51,122},{61,133},{166,120},{174,120},{165,134},{178,132}})
props(crownWild,"merchant_shop",{{51,135}})
props(crownWild,"inn",{{171,133}})
props(crownWild,"wooden_bridge",{{120,128}})
props(crownWild,"granite_cliff_nw_se_h64",{{170,44},{174,44},{178,44},{216,219},{220,219},{224,219}})
props(crownWild,"broken_arch",{{173,47},{196,200},{197,208},{221,222}})
props(crownWild,"ruin_pillar",{{187,197},{189,210},{203,196},{205,210},{211,205}})
props(crownWild,"rubble_pile",{{185,203},{191,194},{204,215},{208,213},{173,52},{225,221}})
props(crownWild,"gray_boulder",{{165,42},{179,50},{218,216},{224,217},{227,222}})
grove(crownWild,"oak_tree",14,20,70,58,8)
grove(crownWild,"pine_tree",84,48,18,37,7)
grove(crownWild,"oak_tree",9,164,58,73,8)
grove(crownWild,"autumn_tree",65,201,32,38,8)
grove(crownWild,"oak_tree",146,230,52,23,7)
site(crownWild,"western_waystation","Western Waystation",52,128,"settlement","A roadside cluster of cottages and a supply shop serve the woodland approach.")
site(crownWild,"eastern_waystation","Eastern Waystation",169,126,"settlement","A second waystation sits beyond the bridge below the higher limestone ridge.")
site(crownWild,"north_limestone_hollow","Northern Limestone Hollow",173,48,"cave","The approach narrows beneath an exposed cliff and opens beside the cave mouth.")
site(crownWild,"fallen_court","Fallen Stone Court",197,203,"ruins","Ruined archways enclose a broad, dry court at the south end of the valley.")
site(crownWild,"southern_ridge_cave","Southern Ridge Cave",221,224,"cave","Bare rock and broken stone mark a second cavern entrance beyond the ruins.")
point(crownWild,"entrance","north_limestone_hollow",173,50)
point(crownWild,"entrance","southern_ridge_cave",221,226)
point(crownWild,"npc","western_waystation",53,131)
point(crownWild,"encounter","fallen_court",197,204)
reserve(crownWild,"wild_meadow_ambush","Outer Meadow","wandering",18,25,3,71,145,27,24)
reserve(crownWild,"hidden_limestone_basin","Hidden Limestone Basin","rare",24,30,4,180,67,27,25)
reserve(crownWild,"crown_cliff_band","High Cliff Approach","elite",27,34,4,162,44,23,23)
reserve(crownWild,"old_ridge_dungeon","Southern Ridge Threshold","dungeon",28,36,4,199,221,24,21)
reserve(crownWild,"fallen_court_boss","Fallen Court Reserve","boss",36,45,5,184,189,28,28)

AW.Layouts[crownOut.id]=crownOut
AW.Layouts[crownWild.id]=crownWild
connect(crown,crownOut)
connect(crownOut,crownWild)

local frost=AW.Layouts.frostveil
extendCity(frost,42,30)
frost.light={235,242,255}
frost.note="Winterwatch, the two mountain villages, and the lakeside wards occupy an extended northern basin."

-- The new wards leave clear routes across the old hamlets, the frozen basin, and the upper approaches.
contour(frost,20,16,18,13,"mountain_bedrock",2)
contour(frost,20,14,12,9,"snow",3)
contour(frost,109,18,13,15,"mountain_bedrock",1)
contour(frost,110,15,9,9,"snow",2)
contour(frost,19,46,14,10,"frozen_ice",0,true)
contour(frost,22,100,17,16,"snow",1)
contour(frost,97,107,24,15,"mountain_bedrock",1)
contour(frost,106,109,15,11,"snow",2)
paint(frost,11,59,25,23,"compact_dirt",0)
paint(frost,91,39,27,15,"stone_flagstones",0)
paint(frost,91,65,26,13,"compact_dirt",0)
paint(frost,43,85,28,17,"stone_flagstones",0)
route(frost,"roads","winterwatch_outer_road",{{1,64},{29,64},{44,64}},"compact_dirt",1,0)
route(frost,"roads","eastern_highland_link",{{82,62},{85,62},{85,64},{128,64}},"compact_dirt",1,0)
route(frost,"roads","north_ward_lane",{{104,64},{104,34},{104,28}},"compact_dirt",1,0)
route(frost,"roads","south_settlement_lane",{{56,72},{56,93},{56,116}},"compact_dirt",1,0)
route(frost,"roads","western_outer_hamlet_lane",{{29,64},{29,82},{41,91},{56,91}},"compact_dirt",1,0)

props(frost,"frostveil_cabin",{{15,62},{22,62},{33,62},{16,72},{22,72},{32,73},{17,79},{34,79},
    {95,45},{100,45},{111,45},{116,45},{95,70},{100,70},{110,70},{116,70},
    {46,89},{51,89},{64,89},{69,89},{46,99},{51,99},{63,99},{70,99}})
props(frost,"frostveil_lodge",{{99,50},{114,50},{92,75},{114,75},{61,96},{26,77}})
props(frost,"academy_watchtower",{{96,38},{114,38},{119,61},{12,60}})
props(frost,"stone_wall_nw_se",{{93,39},{99,39},{102,39},{109,39},{112,39},{117,39}})
props(frost,"lantern_post",{{23,66},{35,66},{103,55},{106,57},{97,67},{111,67},{56,96}})
props(frost,"wooden_crates",{{31,74},{100,52},{109,74},{62,97}})
grove(frost,"snow_pine",6,5,28,23,5)
grove(frost,"snow_pine",94,6,24,21,5)
grove(frost,"snow_pine",4,86,33,37,6)
grove(frost,"snow_pine",86,95,38,29,6)
props(frost,"snow_rock",{{5,31},{13,35},{26,32},{29,54},{37,80},{82,78},{97,84},{106,86},{123,78},{78,108},{79,113}})

site(frost,"west_winter_ward","Western Winter Ward",29,67,"district","Snowbound houses surround the broad approach to the mountain villages.")
site(frost,"outer_ramparts","Outer Ramparts",104,43,"district","Low stone walls and towers guard the outer roads below Winterwatch.")
site(frost,"east_winter_ward","Eastern Winter Ward",104,67,"district","The lodge district serves caravans beginning the highland road.")
site(frost,"southern_snow_ward","Southern Snow Ward",56,93,"settlement","Lodges and cottages are spaced around a stone court among the pines.")
site(frost,"western_ice_basin","Western Ice Basin",19,46,"landmark","A shallow frozen basin separates the raised western woodland from the ward roads.")
point(frost,"entrance","outer_ramparts",104,44)
point(frost,"npc","east_winter_ward",105,67)
point(frost,"entrance","southern_snow_ward",56,92)
reserve(frost,"basin_training_flats","Southern Snow Flats","low",6,11,1,72,82,17,19)
reserve(frost,"pines_wandering_route","Southern Pine Margin","wandering",8,12,2,54,107,19,15)

local frostOut=territory("frostveil","frostveil_outdoors","Frostveil Highlands",192,129,33,"outdoor",
    "snow",{232,240,255},12,96,"Highland cabins and lodges stand between frozen lakes, rocky slopes and the northern pass.")
contour(frostOut,38,27,31,18,"mountain_bedrock",1)
contour(frostOut,34,19,19,11,"mountain_bedrock",2)
contour(frostOut,30,18,13,8,"snow",3)
contour(frostOut,158,34,25,22,"mountain_bedrock",1)
contour(frostOut,165,30,21,16,"mountain_bedrock",2)
contour(frostOut,172,29,11,10,"snow",3)
contour(frostOut,101,49,26,19,"frozen_ice",0,true)
contour(frostOut,134,134,30,24,"frozen_ice",0,true)
contour(frostOut,32,155,27,24,"mountain_bedrock",1)
contour(frostOut,25,160,17,13,"snow",2)
contour(frostOut,168,164,19,16,"mountain_bedrock",1)
contour(frostOut,176,173,13,12,"snow",2)
route(frostOut,"rivers","highland_meltwater",{{64,1},{65,32},{62,52},{62,81},{65,96},{65,118},
    {59,139},{57,161},{62,192}},"shallow_river",1,0)
paint(frostOut,19,82,32,24,"compact_dirt",0)
paint(frostOut,80,84,34,21,"stone_flagstones",0)
paint(frostOut,141,84,29,16,"compact_dirt",0)
paint(frostOut,74,137,22,18,"stone_flagstones",0)
route(frostOut,"roads","highland_road",{{1,96},{45,96},{59,96},{70,96},{87,96},{109,96},
    {133,97},{151,97},{169,96},{192,96}},"compact_dirt",1,0,function(x) return x>=63 and x<=67 end)
route(frostOut,"roads","mountain_observation_lane",{{43,96},{43,64},{48,51},{49,37}},"compact_dirt",1,0)
route(frostOut,"roads","north_cavern_lane",{{154,95},{154,70},{151,59},{155,42}},"compact_dirt",1,0)
route(frostOut,"roads","south_lake_lane",{{84,96},{84,121},{84,149},{88,166},{92,178}},"compact_dirt",1,0)

props(frostOut,"frostveil_cabin",{{24,88},{30,88},{39,88},{46,88},{26,102},{34,103},{42,103},{49,103},
    {84,89},{91,89},{102,89},{110,89},{84,103},{100,103},{111,103},{147,88},{153,88},{165,89},
    {144,104},{151,104},{164,104},{78,144},{89,143},{93,151},{78,155}})
props(frostOut,"frostveil_lodge",{{32,92},{44,92},{97,93},{108,93},{159,91},{81,149},{95,154},{49,39}})
props(frostOut,"wooden_bridge",{{65,96}})
props(frostOut,"academy_watchtower",{{143,89},{174,94},{46,56}})
props(frostOut,"lantern_post",{{36,95},{49,96},{88,96},{102,97},{151,98},{160,96},{84,151}})
props(frostOut,"wooden_crates",{{27,94},{95,95},{106,96},{159,96}})
props(frostOut,"frost_cliff_nw_se_h64",{{155,39},{159,39},{163,39}})
props(frostOut,"broken_arch",{{158,43}})
props(frostOut,"ice_crystals",{{97,32},{122,52},{135,116},{148,141},{161,43}})
props(frostOut,"snow_rock",{{43,34},{52,33},{150,40},{164,46},{28,147},{28,154},{48,155},{158,159},{169,163},{176,172}})
grove(frostOut,"snow_pine",3,33,34,38,7)
grove(frostOut,"snow_pine",72,7,44,26,7)
grove(frostOut,"snow_pine",122,8,26,22,6)
grove(frostOut,"snow_pine",6,119,39,59,7)
grove(frostOut,"snow_pine",147,161,36,20,7)

site(frostOut,"west_highland_hamlet","Western Highland Hamlet",35,96,"settlement","Cottages flank a broad lane through the lower snow valley.")
site(frostOut,"north_lake_basin","Northern Lake Basin",101,50,"landmark","The frozen lake shelters below the north ridge beyond the river crossing.")
site(frostOut,"central_lodge_square","Central Lodge Square",96,97,"settlement","Lodges and cottages gather beside a hard-packed crossroads.")
site(frostOut,"watch_road_hamlet","Watch Road Hamlet",155,95,"settlement","A row of highland homes and two watchtowers face the eastern road.")
site(frostOut,"southern_lake_hamlet","Southern Lake Hamlet",84,152,"settlement","A small settlement on the west bank overlooks the southern ice.")
site(frostOut,"highland_ice_cavern","Highland Ice Cavern",158,44,"cave","An open forecourt sits below the blue ice face and the cavern mouth.")
point(frostOut,"entrance","highland_ice_cavern",157,46)
point(frostOut,"entrance","central_lodge_square",94,96)
point(frostOut,"npc","watch_road_hamlet",155,96)
point(frostOut,"encounter","southern_lake_hamlet",94,157)
reserve(frostOut,"river_ford_wanderers","Upper Meltwater Pasture","wandering",9,14,2,71,69,17,14)
reserve(frostOut,"west_snowfield_group","Western Snowfield","group",12,18,3,20,106,26,18)
reserve(frostOut,"highland_pass_band","Highland Pass","high",16,22,3,163,114,24,20)
reserve(frostOut,"highland_cave_reserve","Ice Cavern Forecourt","dungeon",17,24,4,145,40,22,21)

local frostWild=territory("frostveil","frostveil_wilds","Frostveil Northern Wilds",256,321,1,"wilderness",
    "snow",{226,239,255},13,128,"Wind-scoured slopes, remote ridge settlements, and ice caves lie beyond the highland road.")
contour(frostWild,49,40,34,30,"mountain_bedrock",1)
contour(frostWild,47,30,26,19,"mountain_bedrock",2)
contour(frostWild,41,29,19,12,"snow",3)
contour(frostWild,40,24,11,9,"snow",4)
contour(frostWild,183,53,43,33,"mountain_bedrock",2)
contour(frostWild,203,45,27,21,"mountain_bedrock",3)
contour(frostWild,204,41,18,14,"snow",4)
contour(frostWild,69,80,39,27,"frozen_ice",0,true)
contour(frostWild,158,182,40,25,"frozen_ice",0,true)
contour(frostWild,217,211,34,30,"mountain_bedrock",1)
contour(frostWild,223,221,23,24,"mountain_bedrock",2)
contour(frostWild,238,220,15,14,"snow",3)
contour(frostWild,38,211,27,29,"mountain_bedrock",1)
contour(frostWild,26,218,16,18,"snow",2)
paint(frostWild,34,114,28,25,"compact_dirt",0)
paint(frostWild,183,119,26,19,"stone_flagstones",0)
paint(frostWild,198,219,27,23,"stone_flagstones",1)
route(frostWild,"roads","northern_wild_road",{{1,128},{48,128},{78,129},{112,126},{144,126},
    {170,129},{195,129},{222,127},{255,127}},"compact_dirt",1,0)
route(frostWild,"roads","upper_ice_cave_trail",{{180,129},{180,101},{169,80},{169,62}},
    "compact_dirt",1,0)
route(frostWild,"roads","southern_basin_trail",{{207,129},{207,156},{210,179},{210,205},{210,220}},
    "compact_dirt",1,0)
route(frostWild,"roads","winter_wood_lane",{{47,128},{47,163},{39,183}},
    "compact_dirt",1,0)
props(frostWild,"frostveil_cabin",{{39,119},{47,119},{59,119},{39,137},{58,137},
    {186,124},{192,124},{203,124},{186,136},{203,136}})
props(frostWild,"frostveil_lodge",{{54,123},{199,134}})
props(frostWild,"academy_watchtower",{{66,120},{207,133}})
props(frostWild,"frost_cliff_nw_se_h64",{{168,62},{172,62},{176,62},{215,217},{219,217},{223,217}})
props(frostWild,"broken_arch",{{172,66},{220,222}})
props(frostWild,"ice_crystals",{{77,64},{92,78},{158,162},{175,181},{169,65},{173,66},{216,219},{224,220}})
props(frostWild,"snow_rock",{{162,63},{178,65},{190,65},{185,80},{208,218},{214,224},{224,223},
    {199,234},{219,239},{230,226},{48,104},{53,105},{102,96},{115,188},{121,198}})
grove(frostWild,"snow_pine",7,47,23,61,8)
grove(frostWild,"snow_pine",80,19,45,25,8)
grove(frostWild,"snow_pine",15,153,49,74,8)
grove(frostWild,"snow_pine",72,196,36,49,8)
grove(frostWild,"snow_pine",117,217,49,30,8)
grove(frostWild,"snow_pine",223,63,29,37,7)
site(frostWild,"western_snow_waystation","Western Snow Waystation",49,129,"settlement","Scattered cabins mark the lower pass between the lake and the pine forest.")
site(frostWild,"eastern_ridge_waystation","Eastern Ridge Waystation",196,129,"settlement","A stone-paved stopping point overlooks the road into the northern basin.")
site(frostWild,"northern_glacial_lake","Northern Glacial Lake",70,80,"landmark","A wide ice sheet fills the foot of the western escarpment.")
site(frostWild,"upper_ice_cavern","Upper Ice Cavern",171,67,"cave","An ice-worn rock opening breaks the foot of the high eastern ridge.")
site(frostWild,"southern_frozen_basin","Southern Frozen Basin",160,183,"landmark","The frozen basin spreads between forested foothills and the higher pass.")
site(frostWild,"southern_ice_vault","Southern Ice Vault",220,223,"cave","Stonework and ice mark a larger cave opening beyond the basin.")
site(frostWild,"lower_ridge_court","Lower Ridge Court",209,231,"ruins","A wide terrace below the vault is sheltered by stone and the south ridge.")
point(frostWild,"entrance","upper_ice_cavern",171,69)
point(frostWild,"entrance","southern_ice_vault",220,225)
point(frostWild,"npc","eastern_ridge_waystation",196,131)
point(frostWild,"encounter","lower_ridge_court",210,232)
reserve(frostWild,"cold_pass_wandering","Cold Pass Flats","wandering",18,26,3,81,112,29,22)
reserve(frostWild,"ice_margin_rare","Eastern Ice Margin","rare",25,32,4,182,146,24,22)
reserve(frostWild,"northern_ridge_elite","Northern Ridge Approach","elite",27,35,4,162,67,27,25)
reserve(frostWild,"upper_ice_threshold","Upper Ice Threshold","dungeon",30,38,4,157,58,24,24)
reserve(frostWild,"lower_ridge_boss","Lower Ridge Court Reserve","boss",38,48,5,197,215,28,28)

AW.Layouts[frostOut.id]=frostOut
AW.Layouts[frostWild.id]=frostWild
connect(frost,frostOut)
connect(frostOut,frostWild)
