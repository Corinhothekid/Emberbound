AW = AW or {}
AW.Layouts = AW.Layouts or {}

local tiles, objects, riverCenterline = {}, {}, {}

local riverWestBank = {
    17, 16, 16, 15, 15, 14, 14, 14, 15, 15, 15, 15, 15, 15,
    16, 16, 17, 18, 18, 19, 20, 20, 21, 21, 22, 22, 23, 23
}

for y, westBank in ipairs(riverWestBank) do
    riverCenterline[#riverCenterline + 1] = {westBank + 1, y}
    for x = westBank, westBank + 1 do
        tiles[#tiles + 1] = {x=x, y=y, ground="shallow_river", z=0, blocked=true}
    end
end

local trees = {
    {2, 2}, {4, 3}, {7, 2}, {9, 4}, {12, 2}, {14, 5}, {21, 2}, {24, 4}, {27, 3}, {31, 2}, {34, 3},
    {3, 6}, {5, 8}, {8, 5}, {11, 6}, {13, 9}, {18, 6}, {22, 6}, {24, 8}, {31, 7}, {34, 8},
    {2, 11}, {4, 12}, {7, 11}, {12, 11}, {14, 12}, {18, 11}, {20, 12}, {23, 11}, {27, 12}, {32, 11},
    {3, 15}, {6, 17}, {8, 15}, {11, 17}, {14, 16}, {21, 15}, {25, 16}, {29, 15}, {34, 16},
    {2, 20}, {4, 23}, {7, 20}, {6, 22}, {13, 20}, {16, 22}, {20, 23}, {24, 24}, {32, 21}, {35, 22},
    {3, 26}, {6, 27}, {9, 25}, {12, 26}, {15, 25}, {17, 27}, {20, 26}, {26, 27}, {30, 25}, {34, 27}
}

for index, position in ipairs(trees) do
    objects[#objects + 1] = {
        id="tree_" .. index, x=position[1], y=position[2], art=index % 4 == 0 and "pine_tree" or "oak_tree"
    }
end

local landmarks = {
    {id="old_tree_west", x=6, y=6, art="oak_tree", siteId="ancient_forest"},
    {id="old_tree_east", x=22, y=10, art="oak_tree", siteId="hidden_pathways"},
    {id="old_tree_south", x=33, y=24, art="oak_tree"},
    {id="village_house_one", x=8, y=8, art="thornwood_cottage", siteId="silverhollow"},
    {id="village_house_two", x=11, y=8, art="thornwood_cottage", siteId="silverhollow"},
    {id="village_house_three", x=7, y=10, art="cottage", siteId="silverhollow"},
    {id="hamlet_house_one", x=7, y=21, art="thornwood_cottage", siteId="woodland_hamlet"},
    {id="hamlet_house_two", x=11, y=21, art="thornwood_cottage", siteId="woodland_hamlet"},
    {id="hamlet_house_three", x=11, y=24, art="cottage", siteId="woodland_hamlet"},
    {id="woodland_crossing", x=16, y=13, art="wooden_bridge", siteId="river"},
    {id="ruins_main", x=27, y=8, art="ashen_ruined_watchfort", siteId="oathroot_ruins"},
    {id="ruins_arch", x=25, y=10, art="broken_arch", siteId="oathroot_ruins"},
    {id="ruins_pillar", x=29, y=9, art="ruin_pillar", siteId="oathroot_ruins"}
}

for _, object in ipairs(landmarks) do objects[#objects + 1] = object end

AW.Layouts.thornwood = {
    id="thornwood", name="Thornwood", width=36, height=28,
    spawn={x=9,y=10}, overviewZoom=0.35,
    default={ground="forest_moss",z=0},
    note="Ancient woods, a river crossing and paths between the village and ruins.",
    layers={
        {x=6,y=7,w=7,h=5,ground="meadow_grass"},
        {x=7,y=20,w=6,h=5,ground="meadow_grass"},
        {x=24,y=18,w=7,h=5,ground="meadow_grass"},
        {x=8,y=9,w=4,h=1,ground="forest_leaf_litter"},
        {x=9,y=10,w=1,h=14,ground="forest_leaf_litter"},
        {x=9,y=13,w=17,h=1,ground="forest_leaf_litter"},
        {x=8,y=22,w=4,h=1,ground="forest_leaf_litter"},
        {x=25,y=8,w=1,h=9,ground="forest_leaf_litter"},
        {x=25,y=16,w=4,h=1,ground="forest_leaf_litter"},
        {x=28,y=16,w=1,h=3,ground="forest_leaf_litter"},
        {x=25,y=7,w=5,h=4,ground="ruined_cobble"}
    },
    tiles=tiles,
    objects=objects,
    sites={
        {id="ancient_forest",name="Ancient forest",x=6,y=6,kind="forest",
            text="Old trees crowd around the small village and screen its paths."},
        {id="silverhollow",name="Silverhollow",x=9,y=10,kind="village",nameStatus="proposed",
            text="Woodland houses sit together around a break in the canopy."},
        {id="woodland_hamlet",name="Woodland hamlet",x=9,y=22,kind="settlement",
            text="A smaller group of woodland houses stands along a branch of the village path."},
        {id="hidden_pathways",name="Hidden pathways",x=22,y=13,kind="path",
            text="Narrow paths under the canopy branch toward the ruins and clearing."},
        {id="oathroot_ruins",name="Oathroot Ruins",x=27,y=8,kind="ruins",nameStatus="proposed",
            text="Stonework survives beneath the forest canopy at the end of a narrow path."},
        {id="river",name="River",x=16,y=13,kind="water",
            text="The river bends between wooded banks. A short bridge spans this stretch."},
        {id="woodland_clearing",name="Woodland clearing",x=28,y=20,kind="clearing",
            text="A grassy opening breaks the canopy beside the woodland path."}
    },
    roads={
        {id="village_lane",centerline={{9,9},{9,13},{9,22}}},
        {id="ruins_path",centerline={{9,13},{16,13},{25,13},{25,8}}},
        {id="clearing_path",centerline={{25,13},{25,16},{28,16},{28,18}}}
    },
    rivers={{id="woodland_river",centerline=riverCenterline}},
    points={
        {kind="entrance",siteId="silverhollow",x=8,y=9,active=false},
        {kind="entrance",siteId="woodland_hamlet",x=11,y=22,active=false},
        {kind="npc",siteId="silverhollow",x=10,y=9,active=false},
        {kind="encounter",siteId="hidden_pathways",x=22,y=13,active=false}
    }
}
