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
-- Quickcoin and the bank shipment are neutral, but their supply camps are not.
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
    if type(wx)~="number" or type(wy)~="number" then return end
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
                        spot.side = (id==258878 or id==258880) and campFaction[area] or side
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
    local x,y = pos:GetXY()
    if type(x)=="number" and type(y)=="number" then return side,continent,x,y end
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

local function connect()
    local lib = assert(GetLibQuestieDB(6,addon,warning))
    assert(type(lib.Item.vendors) == "function" and type(lib.Npc.name) == "function"
        and type(lib.Npc.spawns) == "function" and type(lib.Npc.friendlyToFaction) == "function")
    maps = areaMaps(lib)
    db = lib
end

local function ready()
    if unavailable then return false end
    if not GetLibQuestieDB then
        if C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("QuestieDB") then
            unavailable = true
        end
        return
    end
    if not db and not pcall(connect) then unavailable = true end
    return not unavailable
end

local function nearest(ids, allowAuction, side, continent, x, y)
    local vendor = closest(ids,sellers,side,continent,x,y)
    if vendor or not allowAuction then return vendor end
    local auctioneer = closest(auctioneers,locations,side,continent,x,y)
    if auctioneer then auctioneer.auctioneer = true end
    return auctioneer
end

function P.nearestVendor(ids, allowAuction)
    if not ids or not ids[1] or not ready() then return end
    -- Player positions may temporarily be inaccessible. Retry those normally.
    local positioned,side,continent,x,y = pcall(position)
    if not positioned or not side then return end
    -- Do not keep invoking a broken provider every time the list redraws.
    local ok,target = pcall(nearest,ids,allowAuction,side,continent,x,y)
    if not ok then unavailable = true end
    if not unavailable then return target end
end

-- Forever lists these merchants year-round, even when the fair or
-- holiday is over. Use permanent shops for junk, not event stalls.
local temporary = {
    [14844]=true,[14860]=true, -- Darkmoon Faire
    [15353]=true,[15354]=true, -- Hallow's End
    [15864]=true,[15898]=true,[15909]=true, -- Lunar Festival
    [13418]=true,[13430]=true,[13431]=true,[13432]=true,[13434]=true,[13436]=true, -- Winter Veil
    [14961]=true,[14962]=true,[14963]=true,[14964]=true,[15124]=true,[15125]=true,
    [216902]=true,[216924]=true,
}

-- QuestieDB has item-to-seller lists, but no service-to-NPC index. Build
-- one for the session on first demand. Spread both flag reads and map
-- projections over frames; a partial index could send players too far.
local services, indexing, failed
local function indexServices(redraw)
    indexing = true
    local ids, masks, at = nil, nil, 1
    local result = {VENDOR={}, REPAIR={}, BANKER={}}
    local function batch()
        if not ids then
            ids = db.Npc.GetAllIds()
            masks = db.Enum.npcFlags
        end
        for i=at,math.min(at+199,#ids) do
            local id = ids[i]
            local flags = db.Npc.npcFlags(id) or 0
            if flags~=0 and not temporary[id] then
                for role,list in pairs(result) do
                    if math.floor(flags/masks[role])%2==1 and #locations(id)>0 then
                        list[#list+1]=id
                    end
                end
            end
            at=i+1
        end
        return at>#ids
    end
    local function advance()
        local ok, done = pcall(batch)
        if ok and not unavailable and not done then
            C_Timer.After(0,advance)
            return
        end
        indexing = false
        if ok and not unavailable then services = result else failed = true end
        if redraw then redraw() end
    end
    C_Timer.After(0,advance)
end

function P.nearestService(role, redraw)
    if not ready() or failed then return nil,"unavailable" end
    if not services then
        if not indexing then indexServices(redraw) end
        return nil,"loading"
    end
    local ok,side,continent,x,y = pcall(position)
    if ok and side and services[role] then
        return closest(services[role],locations,side,continent,x,y)
    end
end
