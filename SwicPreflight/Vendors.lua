local addon, P = ...
local db, maps
local unavailable = false

function P.vendorUnavailable()
    return unavailable
end

-- QuestieDB owns its warnings. An advance notice is not an incompatibility.
local function warning(_, reason)
    if type(reason) ~= "table" or reason.kind == "removed" or reason.kind == "refused" then
        unavailable = true
    end
end

-- Validate provider data inside the protected lookup. A changed array shape
-- must not silently behave like a valid item with no sellers.
local function array(values)
    if values == nil then return {} end
    assert(type(values) == "table")
    local count = 0
    for index in pairs(values) do
        count = count + 1
        assert(type(index) == "number" and index >= 1 and index <= #values and index % 1 == 0)
    end
    assert(count == #values)
    return values
end

local byItem, byNpc = {}, {}
local factions = {Alliance="A", Horde="H"}

-- Forever 1.60.1 auctioneers. Resolve names, factions and actual spawn
-- points through QuestieDB, without scanning every NPC at login.
local auctioneers = {
    8670,8719,15659, 8671,8720,9859, 8669,8723,15678,15679, -- Alliance capitals
    8673,8724,9856, 8674,8722, 8672,8721,15675,15676,15682,15683,15684,15686, -- Horde
    8661,9857,9858,15677,15681,257037,258878, -- neutral towns and supply camps
}
-- Quickcoin is neutral, but the Barrens and Redridge supply camps are not.
local campFaction = {[17]="H", [44]="A"}

-- QuestieDB contract 6 stores these tables as source strings. Read only the
-- numeric pairs, never execute addon data. An override of zero hides an area.
local function areaMaps(lib)
    local zones = lib.Support.Get("ZoneDB").private
    local result = {}
    for _,key in ipairs({"areaIdToUiMapId", "areaIdToUiMapIdOverride"}) do
        local source = zones[key]:gsub("%-%-[^\n]*","")
        local entries = assert(source:match("^%s*return%s*{(.*)}%s*$"))
        for entry in entries:gmatch("[^,]+") do
            if entry:find("%S") then
                local area,map = entry:match("^%s*%[(%d+)%]%s*=%s*(%d+)%s*$")
                assert(area and map)
                result[tonumber(area)] = tonumber(map)
            end
        end
        assert(next(result))
    end
    return result
end

local function project(map, zone, point)
    local x,y = point[1],point[2]
    -- QuestieDB uses (-1,-1) for presence in an instance without a map position.
    assert(type(x) == "number" and type(y) == "number")
    if x < 0 or x > 100 or y < 0 or y > 100 then return end
    x,y = x/100,y/100
    local continent, pos = C_Map.GetWorldPosFromMapPos(map, CreateVector2D(x,y))
    if not continent or not pos then return end
    local wx,wy = pos:GetXY()
    return {continent=continent, wx=wx, wy=wy, map=map, x=x, y=y, zone=zone}
end

-- Resolve each NPC only once, even when several drinks share the same sellers.
local function locations(id)
    if byNpc[id] then return byNpc[id] end
    local result = {}
    local side, name = db.Npc.friendlyToFaction(id), db.Npc.name(id)
    assert(side == nil or side == "H" or side == "A" or side == "AH")
    if side and name then
        assert(type(name) == "string")
        local spawns = db.Npc.spawns(id)
        if spawns == nil then spawns = {} end
        for area,points in pairs(spawns) do
            assert(type(area) == "number" and type(points) == "table")
            local map = maps[area]
            local info = map and map > 0 and C_Map.GetMapInfo(map)
            if info and info.mapType == Enum.UIMapType.Zone then
                for _,point in ipairs(array(points)) do
                    local spot = project(map, info.name, point)
                    if spot then
                        spot.side = id==258878 and campFaction[area] or side
                        spot.name = name
                        result[#result+1] = spot
                    end
                end
            end
        end
    end
    byNpc[id] = result
    return result
end

local function sellers(item)
    if byItem[item] then return byItem[item] end
    local result = {}
    for _,id in ipairs(array(db.Item.vendors(item))) do
        assert(type(id) == "number" and id > 0 and id % 1 == 0)
        for _,spot in ipairs(locations(id)) do result[#result+1] = spot end
    end
    byItem[item] = result
    return result
end

local function position()
    local side = factions[UnitFactionGroup("player")]
    local map = C_Map.GetBestMapForUnit("player")
    local player = map and C_Map.GetPlayerMapPosition(map,"player")
    if not player or not side then return end
    local continent, pos = C_Map.GetWorldPosFromMapPos(map,player)
    if not continent or not pos then return end
    return side,continent,pos:GetXY()
end

local function closest(ids, resolve, side, continent, x, y)
    -- Recompute distance from the current position, not from the last bag event.
    local target, best = nil, math.huge
    for _,id in ipairs(ids) do
        for _,spot in ipairs(resolve(id)) do
            if spot.continent == continent and (spot.side == side or spot.side == "AH") then
                local distance = (spot.wx-x)^2 + (spot.wy-y)^2
                if distance < best then target,best = spot,distance end
            end
        end
    end
    if target then
        return {map=target.map, x=target.x, y=target.y, name=target.name, zone=target.zone}
    end
end

local function nearest(ids, allowAuction, side, continent, x, y)
    if not db then
        local lib = assert(GetLibQuestieDB(6,addon,warning))
        assert(type(lib.Item.vendors) == "function" and type(lib.Npc.name) == "function"
            and type(lib.Npc.spawns) == "function" and type(lib.Npc.friendlyToFaction) == "function")
        maps = areaMaps(lib)
        db = lib
    end
    local vendor = closest(ids,sellers,side,continent,x,y)
    if vendor or not allowAuction then return vendor end
    local auctioneer = closest(auctioneers,locations,side,continent,x,y)
    if auctioneer then auctioneer.auctioneer = true end
    return auctioneer
end

function P.nearestVendor(ids, allowAuction)
    if unavailable or not ids or not ids[1] then return end
    if not GetLibQuestieDB then
        if C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("QuestieDB") then
            unavailable = true
        end
        return
    end
    -- Player positions may temporarily be inaccessible. Retry those normally.
    local ready,side,continent,x,y = pcall(position)
    if not ready or not side then return end
    -- Do not keep invoking a broken provider every time the list redraws.
    local ok,target = pcall(nearest,ids,allowAuction,side,continent,x,y)
    if not ok then unavailable = true end
    if not unavailable then return target end
end
