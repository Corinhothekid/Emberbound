AW = AW or {}
AW.Layouts = AW.Layouts or {}

local width, height = 36, 36
local tiles = {}
local firstWater = {
    27, 28, 29, 30, 30, 29, 28, 26, 23, 21, 20, 20, 19, 19,
    19, 20, 21, 22, 24, 26, 26, 25, 24, 24, 24, 25, 26, 27,
    28, 27, 26, 25, 25, 26, 27, 27
}
local pierEnds = {[11]=25, [12]=25, [15]=23, [16]=23, [32]=27, [33]=27}
local shoreRoadEnds = {[13]=18, [24]=21, [32]=23}

for y, waterline in ipairs(firstWater) do
    local cliff = y <= 8 or (y >= 19 and y <= 21)
    for x = waterline - 3, width do
        local ground, z, blocked = "beach_sand", 0, false
        if x >= waterline then
            ground, blocked = x >= waterline + 7 and "deep_water" or "coastal_water", true
        elseif cliff then
            ground = "mountain_bedrock"
            z = x == waterline - 3 and 1 or 2
        elseif shoreRoadEnds[y] and x <= shoreRoadEnds[y] then
            ground = "stone_flagstones"
        end
        if pierEnds[y] and x >= waterline - 1 and x <= pierEnds[y] then
            ground, blocked = "dock_planks", false
        end
        tiles[#tiles + 1] = {x=x,y=y,ground=ground,z=z,blocked=blocked}
    end
end

AW.Layouts.stormreach_coast = {
    id="stormreach_coast", name="Stormreach Coast", width=width, height=height,
    spawn={x=13,y=12}, overviewZoom=0.35,
    default={ground="river_pebbles",z=0},
    note="A sheltered harbor and fishing beach below the coastal cliffs.",
    layers={
        {x=10,y=8,w=9,h=9,ground="stone_flagstones"},
        {x=13,y=6,w=13,h=1,ground="stone_flagstones"},
        {x=13,y=6,w=1,h=27,ground="stone_flagstones"},
        {x=14,y=13,w=5,h=1,ground="stone_flagstones"},
        {x=14,y=23,w=10,h=4,ground="beach_sand"},
        {x=13,y=24,w=9,h=1,ground="stone_flagstones"},
        {x=16,y=30,w=9,h=5,ground="beach_sand"},
        {x=13,y=32,w=11,h=1,ground="stone_flagstones"}
    },
    tiles=tiles,
    objects={
        {id="settlement_house_one",x=11,y=9,art="coastal_fisher_cottage",siteId="seabreak"},
        {id="settlement_house_two",x=14,y=9,art="inn",siteId="seabreak"},
        {id="settlement_house_three",x=11,y=13,art="coastal_fisher_cottage",siteId="seabreak"},
        {id="settlement_house_four",x=11,y=16,art="market_hall",siteId="seabreak"},
        {id="warehouse_one",x=18,y=10,art="harbor_warehouse",siteId="warehouses"},
        {id="warehouse_two",x=17,y=14,art="harbor_warehouse",siteId="warehouses"},
        {id="warehouse_crate",x=19,y=11,art="wooden_crates",siteId="docks"},
        {id="warehouse_barrel",x=19,y=15,art="oak_barrels",siteId="docks"},
        {id="harbor_mooring",x=24,y=11,art="mooring_post",siteId="docks"},
        {id="harbor_boat_one",x=25,y=13,art="fishing_boat",siteId="harbor"},
        {id="harbor_boat_two",x=24,y=16,art="fishing_boat",siteId="harbor"},
        {id="lighthouse_tower",x=28,y=5,art="coastal_lighthouse",siteId="beaconwatch"},
        {id="village_hut_one",x=16,y=23,art="coastal_fisher_cottage",siteId="fishing_village"},
        {id="village_hut_two",x=19,y=25,art="coastal_fisher_cottage",siteId="fishing_village"},
        {id="village_hut_three",x=21,y=23,art="coastal_fisher_cottage",siteId="fishing_village"},
        {id="village_boat",x=25,y=24,art="fishing_boat",siteId="fishing_village"},
        {id="village_barrel",x=21,y=25,art="oak_barrels",siteId="fishing_village"},
        {id="landing_hut_one",x=18,y=31,art="coastal_fisher_cottage",siteId="fishing_landing"},
        {id="landing_hut_two",x=21,y=33,art="coastal_fisher_cottage",siteId="fishing_landing"},
        {id="landing_hut_three",x=23,y=31,art="coastal_fisher_cottage",siteId="fishing_landing"},
        {id="landing_boat",x=28,y=33,art="fishing_boat",siteId="fishing_landing"},
        {id="landing_nets",x=26,y=32,art="fishing_nets",siteId="fishing_landing"}
    },
    sites={
        {id="seabreak",name="Seabreak",x=13,y=12,kind="port",nameStatus="proposed",
            text="Stone lanes connect the settlement's houses with the harbor."},
        {id="harbor",name="Harbor",x=24,y=14,kind="water",
            text="The coast curves inward here, sheltering boats between two piers."},
        {id="docks",name="Docks",x=22,y=11,kind="dock",
            text="Timber piers extend into the cove beside the warehouses."},
        {id="warehouses",name="Warehouses",x=18,y=10,kind="building",
            text="Storehouses stand beside the shore road and dock approach."},
        {id="beaconwatch",name="Beaconwatch",x=28,y=5,kind="outpost",nameStatus="proposed",
            text="A lighthouse overlooks the approach from the raised headland."},
        {id="fishing_village",name="Fishing village",x=20,y=24,kind="settlement",
            text="Fishing huts and a small landing occupy the beach below the cliffs."},
        {id="coastal_cliffs",name="Coastal cliffs",x=24,y=20,kind="cliff",
            text="Rock ledges stand above the water where the coast widens."},
        {id="fishing_landing",name="Fishing landing",x=22,y=32,kind="settlement",
            text="A few fishing huts stand beside a short pier at the end of the beach road."}
    },
    roads={
        {id="coastal_road",centerline={{13,6},{13,13},{13,24},{13,32}}},
        {id="headland_approach",centerline={{13,6},{25,6}}},
        {id="harbor_approach",centerline={{13,13},{18,13}}},
        {id="village_lane",centerline={{13,24},{20,24}}},
        {id="landing_lane",centerline={{13,32},{22,32},{24,32}}}
    },
    rivers={},
    points={
        {kind="entrance",siteId="warehouses",x=18,y=11,active=false},
        {kind="entrance",siteId="fishing_landing",x=18,y=32,active=false},
        {kind="npc",siteId="seabreak",x=14,y=12,active=false},
        {kind="encounter",siteId="docks",x=22,y=12,active=false}
    }
}
