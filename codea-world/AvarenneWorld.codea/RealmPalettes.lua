AW = AW or {}

local RealmPalettes = {}
AW.RealmPalettes = RealmPalettes

local function copy(value)
    local clone={}
    for key,item in pairs(value) do clone[key]=item end
    return clone
end

local function preference(official)
    local result={}
    for _,group in ipairs({"ground","building","props"}) do
        for _,id in ipairs(official[group] or {}) do result[id]=true end
    end
    return result
end

function RealmPalettes.apply(layouts,data,assets)
    if type(data)~="table" or type(data.palettes)~="table" then
        return layouts,"Realm_Asset_Palettes.json is unavailable or invalid."
    end

    local result={}
    for key,layout in pairs(layouts) do
        local realm=layouts[layout.realmId] or layout
        local shared=(AW.PaletteBindings or {})[realm.id] or {}
        local omissions=(AW.PaletteMissing or {})[realm.id] or {}
        local official=data.palettes[realm.name]
        local preferred=type(official)=="table" and preference(official) or {}
        local overridden=AW.AssetBindings or {}
        local function bind(role)
            if type(role)~="string" then return role end
            local scoped=layout.id.."/"..role
            local selected=overridden[scoped] or overridden[realm.id.."/"..role] or overridden[role]
            if selected then
                assets:bind(scoped,selected)
                return scoped
            end
            local suffix=role:match("^[^.]+%.(.+)$")
            if suffix and preferred[suffix] and assets:exact(suffix) then return suffix end
            local mapped=shared[role]
            if mapped and assets:exact(mapped) then return mapped end
            if omissions[role] then return scoped end
            return role
        end

        local compiled=copy(layout)
        compiled.default=copy(layout.default)
        compiled.default.ground=bind(compiled.default.ground)
        for _,field in ipairs({"layers","tiles","objects"}) do
            compiled[field]={}
            for index,item in ipairs(layout[field] or {}) do
                local row=copy(item)
                row.ground=bind(row.ground)
                row.art=bind(row.art)
                compiled[field][index]=row
            end
        end
        result[key]=compiled
    end
    return result
end
