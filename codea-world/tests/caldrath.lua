local function contains(bounds, x, y)
    return x >= bounds.x and x < bounds.x + bounds.w
        and y >= bounds.y and y < bounds.y + bounds.h
end

local function inside(outer, inner)
    return contains(outer, inner.x, inner.y)
        and contains(outer, inner.x + inner.w - 1, inner.y + inner.h - 1)
end

local function checkFlatPaving(model, assets, map, court)
    local bounds, surfaces = court.bounds, {}
    for y=bounds.y,bounds.y+bounds.h-1 do
        for x=bounds.x,bounds.x+bounds.w-1 do
            local tile = model:tile(map.id,x,y)
            if not tile or tile.blocked or tile.z~=court.z then
                error(("Grand Courtyard floor is missing, blocked, or uneven at %d,%d"):format(x,y))
            end
            if not surfaces[tile.ground] then
                local art = assets:resolve(tile.ground,true)
                assert(art and art.ground and art.walkable~=false,
                    "Grand Courtyard requires official, walkable terrain at "..x..","..y)
                surfaces[tile.ground] = true
            end
        end
    end
end

local function checkCourtyardOccupancy(model, assets, campus, bounds)
    local limit = model.chunkSize
    local buildings = {}
    for cy=0,math.ceil(campus.height/limit)-1 do
        for cx=0,math.ceil(campus.width/limit)-1 do
            for _, object in ipairs(assert(model:chunk(campus.id,cx,cy)).objects) do
                assert(not contains(bounds,object.x,object.y),"Courtyard contains object "..object.id)
                for _, cell in ipairs(object.footprint or {}) do
                    assert(not contains(bounds,cell.x,cell.y),"Courtyard footprint overlaps "..object.id)
                end
                local art=assets:resolve(object.art,true)
                assert(not (art and (art.category=="character" or art.category=="creature"))
                    and not object.art:find("^character%."), "Non-environment artwork in campus object "..object.id)
                if object.siteId and art and art.category=="building" then
                    buildings[object.siteId]=buildings[object.siteId] or {}
                    buildings[object.siteId][art.id]=true
                end
            end
        end
    end
    return buildings
end

local function checkLandings(court)
    local pads = court.landingAreas
    assert(type(pads)=="table" and #pads>=4,"Grand Courtyard needs four future landing footprints")
    local used, ids = {}, {}
    for _, pad in ipairs(pads) do
        assert(type(pad.id)=="string" and pad.id~="" and not ids[pad.id],"Landing footprint id must be unique")
        ids[pad.id]=true
        local bounds = assert(pad.bounds,"Landing footprint missing bounds")
        assert(bounds.w>=14 and bounds.h>=14 and inside(court.bounds,bounds),
            pad.id.." does not fit a future landing in the courtyard")
        for y=bounds.y,bounds.y+bounds.h-1 do
            for x=bounds.x,bounds.x+bounds.w-1 do
                local key=x..":"..y
                assert(not used[key],pad.id.." intersects landing footprint "..tostring(used[key]))
                used[key]=pad.id
            end
        end
    end
end

local function checkArchitecture(sites, buildings, court)
    for _, id in ipairs({"emberbound_academy","grand_hall","main_gate","cadet_dormitories",
        "classrooms","combat_arena","library","infirmary","armory","mess_hall",
        "equipment_shops","selection_grounds","flight_grounds","dragon_roosts","crestbridge"}) do
        assert(sites[id],"Campus lost its established "..id.." site")
    end
    for _, id in ipairs({"command_citadel","west_observation_balcony","east_observation_balcony",
        "north_observation_balcony","grand_staircases"}) do
        local site = assert(sites[id],"Campus is missing "..id)
        assert(not contains(court.bounds,site.x,site.y),site.name.." must stand beyond the clear courtyard")
    end
    assert(next(buildings.command_citadel or {}),"Command Citadel did not use official building artwork")
    for index=1,6 do
        local id = "wing_"..index
        local site = assert(sites[id],"Campus is missing "..id)
        assert(not contains(court.bounds,site.x,site.y),site.name.." stands inside the open square")
        local art = buildings[id] or {}
        assert(art.academy_watchtower,site.name.." did not use the official watchtower")
        local hq=false
        for artId in pairs(art) do
            if artId~="academy_watchtower" then hq=true; break end
        end
        assert(hq,site.name.." needs its separate headquarters building")
    end
end

local function checkTranslatedCourtyard(model, campus, composite, native)
    local courtyard = assert(composite.grandCourtyard,"Caldrath composite lost its Grand Courtyard")
    local bounds = courtyard.bounds
    local x,y = model:zonePosition(composite.id,campus.id,native.bounds.x,native.bounds.y)
    assert(bounds.x==x and bounds.y==y and bounds.w==native.bounds.w and bounds.h==native.bounds.h)
    assert(courtyard.z==native.z and #courtyard.landingAreas==#native.landingAreas)
    for index, original in ipairs(native.landingAreas) do
        local pad = courtyard.landingAreas[index]
        x,y = model:zonePosition(composite.id,campus.id,original.bounds.x,original.bounds.y)
        assert(pad.id==original.id and pad.bounds.x==x and pad.bounds.y==y)
        assert(pad.bounds.w==original.bounds.w and pad.bounds.h==original.bounds.h)
    end
    local farX,farY = bounds.x+bounds.w-1,bounds.y+bounds.h-1
    local tile = assert(model:tile(composite.id,farX,farY),"Courtyard is cut off in the realm view")
    assert(tile.zoneId==campus.id and tile.z==native.z and not tile.blocked)
end

local function checkFoothillsApproach(model, campus, composite)
    local link
    for _, candidate in ipairs(campus.links) do
        if candidate.to=="caldrath_foothills" then link=candidate; break end
    end
    assert(link,"Campus lost its road link to the foothills")
    local reciprocal=assert(model:linkAt(link.to,link.targetX,link.targetY,campus.id),"Missing return route")
    assert(reciprocal.targetX==link.x and reciprocal.targetY==link.y)
    local x,y=model:zonePosition(composite.id,campus.id,link.x,link.y)
    local toX,toY=model:zonePosition(composite.id,link.to,link.targetX,link.targetY)
    assert(math.abs(x-toX)+math.abs(y-toY)==1,"Campus and foothill roads no longer connect")
    local first,second=model:tile(composite.id,x,y),model:tile(composite.id,toX,toY)
    assert(first and second and not first.blocked and not second.blocked and first.z==second.z)
    assert(first.zoneId==campus.id and second.zoneId==link.to)
end

return function(model, assets)
    local campus = assert(model:region("caldrath_peaks"))
    assert(campus.width>=128 and campus.height>=128,"Caldrath campus must be at least 128×128")
    assert(#model:encounters(campus.id)==0 and not next(campus.npcs or {})
        and not next(campus.actors or {}) and not next(campus.dragons or {}),
        "The campus viewer must stay free of encounters and live actors")
    local court = assert(campus.grandCourtyard,"The campus needs explicit Grand Courtyard bounds")
    local bounds = court.bounds
    assert(bounds.w>=48 and bounds.h>=48,"Grand Courtyard must be at least 48×48 clear tiles")

    local uses = {}
    for _, use in ipairs(court.uses or {}) do uses[use]=true end
    for _, use in ipairs({"dragon_landing","parade","ceremony","tactical"}) do
        assert(uses[use],"Grand Courtyard is missing its future "..use.." use")
    end
    local sites = {}
    for _, site in ipairs(model:sites(campus.id)) do
        sites[site.id]=site
    end
    local grandSite = sites[court.siteId]
    assert(grandSite and grandSite.name=="Grand Courtyard" and contains(bounds,grandSite.x,grandSite.y),
        "Grand Courtyard site must point into the paved square")

    local composite = assert(model:realmMap(campus.id))
    checkFlatPaving(model,assets,campus,court)
    local buildings = checkCourtyardOccupancy(model,assets,campus,bounds)
    checkArchitecture(sites,buildings,court)
    checkLandings(court)
    checkTranslatedCourtyard(model,campus,composite,court)
    checkFoothillsApproach(model,campus,composite)
end
