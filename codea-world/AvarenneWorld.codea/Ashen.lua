AW = AW or {}
AW.Layouts = AW.Layouts or {}

local ashen = {
    id="ashen_marches", name="Ashen Marches", width=91,height=72,
    spawn={x=49,y=43,zoom=0.63},
    default={ground="terrain.volcanic_ash",z=0},light={235,216,204},
    layers={},objects={},tiles={},
    sites={
        {id="abandoned",name="Abandoned Settlement",x=48,y=43,kind="settlement"},
        {id="pass",name="Rocky Mountain Pass",x=23,y=27,kind="pass"},
        {id="blackreach_bastion",name="Blackreach Bastion",x=61,y=27,kind="fortification"},
        {id="basalt",name="Blackened Basalt Flats",x=27,y=56,kind="landmark"},
        {id="vent",name="Volcanic Basin",x=75,y=54,kind="landmark"}
    },
    roads={
        {id="pass_road",centerline={{1,27},{27,27},{27,33},{41,33},{41,42},{91,42}}},
        {id="fort_road",centerline={{61,42},{61,25}}},
        {id="settlement_loop",centerline={{42,42},{42,49},{54,49},{54,42}}}
    },
    rivers={{id="volcanic_channel",kind="dry_ravine",centerline={{86,6},{86,31},{78,31},{78,50},{73,50},{73,72}}}},
    points={
        {kind="entrance",siteId="abandoned",x=46,y=39},
        {kind="entrance",siteId="blackreach_bastion",x=61,y=35},
        {kind="npc",siteId="abandoned",x=49,y=42},
        {kind="encounter",siteId="pass",x=24,y=27}
    }
}

local function layer(x,y,w,h,ground,z,blocked)
    ashen.layers[#ashen.layers+1]={x=x,y=y,w=w,h=h,ground="terrain."..ground,z=z,blocked=blocked}
end

local function place(art,x,y,id,site)
    ashen.objects[#ashen.objects+1]={id=id or art.."."..x.."."..y,art=art,x=x,y=y,
        siteId=site,building=art:match("^building%.")~=nil}
end

-- Shelves climb away from the pass, with a lower basalt plain on its south side.
layer(1,1,36,22,"cracked_basalt",1)
layer(1,1,28,16,"mountain_bedrock",2)
layer(1,1,16,11,"mountain_bedrock",3)
layer(1,1,9,6,"volcanic_cliff",4,true)
layer(22,2,19,12,"cracked_basalt",1)
layer(2,33,25,15,"cracked_basalt",1)
layer(1,37,14,10,"mountain_bedrock",2)
layer(1,39,7,8,"volcanic_cliff",3,true)
layer(14,49,26,13,"cracked_basalt",0)
layer(18,61,35,8,"cracked_basalt",0)
layer(39,54,20,5,"cracked_basalt",0)
layer(54,19,17,15,"cracked_basalt",1)
layer(58,16,11,4,"volcanic_cliff",2,true)
layer(72,49,20,24,"cracked_basalt",0)
layer(82,48,10,25,"mountain_bedrock",1)
layer(88,53,4,17,"volcanic_cliff",2,true)

-- Use the pack's exposed basalt for this dry channel.
layer(85,6,3,27,"cracked_basalt",-1,true)
layer(77,30,11,3,"cracked_basalt",-1,true)
layer(77,32,3,20,"cracked_basalt",-1,true)
layer(72,49,8,4,"cracked_basalt",-1,true)
layer(72,51,3,22,"cracked_basalt",-1,true)
layer(1,26,28,3,"ruined_cobble",0)
layer(26,28,3,7,"ruined_cobble",0)
layer(26,32,17,3,"ruined_cobble",0)
layer(40,34,3,10,"ruined_cobble",0)
layer(41,41,36,3,"ruined_cobble",0)
layer(80,41,12,3,"ruined_cobble",0)
layer(60,34,3,8,"ruined_cobble",0)
layer(60,24,3,10,"ruined_cobble",1)
layer(41,43,3,8,"ruined_cobble",0)
layer(43,48,13,3,"ruined_cobble",0)
layer(53,43,3,6,"ruined_cobble",0)

for _,entry in ipairs({
    {"building.ruined_house",46,37,"ruined_house_north","abandoned"},
    {"building.ruined_house",52,38,"ruined_house_east","abandoned"},
    {"building.ruined_house",47,46,"ruined_house_south","abandoned"},
    {"building.ruined_house",57,45,"ruined_house_edge","abandoned"},
    {"building.ruined_tower",55,22,"ruined_keep_west","blackreach_bastion"},
    {"building.ruined_tower",68,24,"ruined_keep_east","blackreach_bastion"},
    {"building.ruined_gate",61,25,"fort_gate","blackreach_bastion"},
    {"prop.stairs",61,34,"fort_approach","blackreach_bastion"},
    {"prop.bridge",78,42,"channel_crossing","vent"}
}) do place(entry[1],entry[2],entry[3],entry[4],entry[5]) end

for x=55,67,2 do
    place("prop.ruined_wall",x,21)
    if x<60 or x>62 then place("prop.ruined_wall",x,30) end
end
for _,point in ipairs({
    {5,14},{8,17},{11,21},{14,18},{17,22},{22,21},{29,20},{33,17},
    {6,31},{9,33},{12,32},{15,35},{19,34},{23,36},{26,39},{29,41},
    {12,47},{18,52},{24,54},{24,56},{26,58},{30,58},{34,57},{38,55},
    {43,63},{49,63},{53,61},{62,53},{67,50},{69,54},{78,55},{79,60}
}) do place("prop.rock",point[1],point[2]) end
for _,point in ipairs({{42,38},{47,34},{53,35},{45,45},{51,46},{58,47},{64,30},{67,28}}) do
    place("prop.rubble",point[1],point[2])
end
for _,point in ipairs({{80,53},{82,57},{77,62},{84,64},{76,68}}) do place("prop.volcanic_vent",point[1],point[2]) end

AW.Layouts.ashen_marches=ashen
