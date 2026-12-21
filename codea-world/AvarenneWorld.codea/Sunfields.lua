AW = AW or {}
AW.Layouts = AW.Layouts or {}

local sunfields = {
    id="sunfields", name="Sunfields", width=92, height=70,
    spawn={x=48,y=39,zoom=0.65},
    default={ground="terrain.golden_meadow",z=0},
    light={255,244,222},
    layers={}, objects={}, tiles={},
    sites={
        {id="brightford",name="Brightford",x=48,y=39,kind="settlement"},
        {id="north_farms",name="Northern Farms",x=25,y=24,kind="farm"},
        {id="orchards",name="Orchard Community",x=68,y=28,kind="village"},
        {id="south_barns",name="Southern Barns",x=58,y=55,kind="farm"},
        {id="west_road",name="Western Country Road",x=13,y=41,kind="road"},
        {id="river_meadow",name="Riverside Meadow",x=77,y=54,kind="landmark"}
    },
    roads={
        {id="trade_road",centerline={{1,41},{39,41},{39,39},{92,39}}},
        {id="north_farm_lane",centerline={{25,41},{25,16}}},
        {id="orchard_lane",centerline={{68,39},{68,20}}},
        {id="barn_road",centerline={{55,39},{55,64},{72,64}}}
    },
    rivers={{id="field_brook",centerline={{81,1},{81,23},{77,23},{77,46},{82,46},{82,70}}}},
    points={
        {kind="entrance",siteId="brightford",x=45,y=36},
        {kind="entrance",siteId="north_farms",x=20,y=26},
        {kind="npc",siteId="brightford",x=49,y=38},
        {kind="encounter",siteId="west_road",x=11,y=40}
    }
}

local function layer(x,y,w,h,ground,z,blocked)
    local entry={x=x,y=y,w=w,h=h,ground="terrain."..ground,z=z,blocked=blocked}
    sunfields.layers[#sunfields.layers+1]=entry
end

local function prop(art,x,y,id,site)
    sunfields.objects[#sunfields.objects+1]={id=id or art.."."..x.."."..y,
        art=art,x=x,y=y,siteId=site,building=art:match("^building%.")~=nil}
end

local cropClearance={
    [2320]=true,[2620]=true,[2730]=true,[5357]=true,[5359]=true
}

-- Plantable slopes leave a low terrace for the road and the watercourse.
layer(1,1,18,20,"golden_meadow",1)
layer(1,1,9,9,"golden_meadow",2)
layer(71,1,8,17,"golden_meadow",1)
layer(5,53,24,18,"golden_meadow",1)
layer(1,59,15,12,"golden_meadow",2)
layer(32,56,11,15,"golden_meadow",1)

for _,field in ipairs({
    {13,19,8,9},{29,17,9,12},{30,31,8,6},{18,31,5,8},
    {60,18,5,12},{71,26,4,9},{56,46,9,8},{58,59,11,4},{39,45,10,8},
    {8,45,12,6}
}) do
    layer(field[1],field[2],field[3],field[4],"farmland",0)
    for x=field[1]+1,field[1]+field[3]-1,2 do
        for y=field[2]+1,field[2]+field[4]-1,3 do
            if not cropClearance[y*100+x] then prop("prop.crops",x,y) end
        end
    end
end

-- The brook has a stepped course and its banks remain open on each side.
layer(80,1,3,24,"river_water",0,true)
layer(77,22,6,3,"river_water",0,true)
layer(76,23,3,25,"river_water",0,true)
layer(76,46,8,3,"river_water",0,true)
layer(81,47,3,24,"river_water",0,true)

layer(1,40,40,3,"compact_dirt",0)
layer(39,38,3,5,"compact_dirt",0)
layer(41,38,35,3,"compact_dirt",0)
layer(79,38,14,3,"compact_dirt",0)
layer(24,16,3,25,"compact_dirt",0)
layer(67,20,3,19,"compact_dirt",0)
layer(54,41,3,25,"compact_dirt",0)
layer(55,63,18,3,"compact_dirt",0)
layer(44,34,9,10,"clay_brick_paving",0)
layer(46,32,3,6,"clay_brick_paving",0)

for _,building in ipairs({
    {"trade_house",44,33,"brightford", "trade_hall"}, {"inn",53,35,"brightford","roadside_inn"},
    {"market",50,36,"brightford","market_hall"}, {"cottage",46,45,"brightford","trade_cottage_west"},
    {"cottage",51,45,"brightford","trade_cottage_east"}, {"barn",20,23,"north_farms","north_barn"},
    {"farmhouse",29,24,"north_farms","north_house"}, {"windmill",22,17,"north_farms","north_mill"},
    {"cottage",65,27,"orchards","orchard_house"}, {"farmhouse",72,23,"orchards","orchard_farm"},
    {"barn",60,55,"south_barns","dairy_barn"}, {"barn",68,56,"south_barns","hay_barn"},
    {"farmhouse",52,57,"south_barns","south_house"}
}) do
    prop("building."..building[1],building[2],building[3],building[5],building[4])
end

prop("prop.bridge",77,39,"trade_brook_bridge")
prop("prop.market_stall",47,36,"trade_stall_west")
prop("prop.market_stall",50,42,"trade_stall_south")
prop("prop.well",47,42,"trade_well")
prop("prop.cart",53,43,"trade_cart")
for _,point in ipairs({
    {5,33},{8,36},{12,35},{15,34},{6,46},{7,48},{21,44},{22,48},
    {31,50},{33,52},{72,14},{73,17},{64,21},{63,23},{62,25},{63,27},
    {65,21},{62,29},{64,30},{71,30},{71,32},{72,34},{72,49},{71,51},
    {76,54},{77,57},{76,60},{86,50},{87,52},{88,53},{89,55}
}) do prop("prop.tree",point[1],point[2]) end
for _,point in ipairs({
    {17,24},{17,25},{17,26},{17,27},{17,28},{29,27},{30,27},{31,27},
    {56,53},{57,53},{58,53},{59,53},{63,57},{64,57},{65,57}
}) do prop("prop.fence",point[1],point[2]) end

AW.Layouts.sunfields=sunfields
