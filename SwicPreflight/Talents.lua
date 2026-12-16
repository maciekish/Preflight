local _, P = ...
local cached, committed = nil, {}

function P.resetTalents()
    cached = nil
end

-- Forever's three columns are displayed in tree order. Currency rows need
-- matching by group ID: zero-point trees can be absent or out of order.
local function readConfig(id)
    local info = C_Traits.GetConfigInfo(id)
    if not info or not info.treeIDs or not info.treeIDs[1] then return end
    if C_Traits.ConfigHasStagedChanges(id) then return committed[id] end
    local columns = C_Traits.GetGroupDisplayInfoByTreeID(info.treeIDs[1])
    if not columns or #columns==0 then return end
    local ids, points = {}, {}
    for i,tree in ipairs(columns) do ids[i] = tree.groupID end
    for _,group in ipairs(C_Traits.GetGroupCurrencyInfo(id,ids)) do
        local currency = group.currencyInfos[1]
        points[group.traitNodeGroupID] = currency and currency.spent or 0
    end
    local high, winner = 0, nil
    for i,key in ipairs(ids) do
        local spent = points[key] or 0
        if spent > high then high,winner = spent,i
        elseif spent == high then winner = nil end
    end
    local tree = winner and columns[winner]
    local name = info.name
    if not name or not name:find("%S") then name = tree and tree.displayName end
    -- Forever 1.60.1 TraitNodeGroupDisplayInfo: Feral Combat is skill line
    -- 134. Never infer the specialization from a translated name or form.
    local result = {name=name, feral=tree and tree.skillLineID==134 or false}
    committed[id] = result
    return result
end

local function readSlots(n,active)
    local builds, complete = {}, true
    for slot=1,n do
        local config = C_SpecializationInfo.GetCombatConfigIDForSpecGroup(slot)
        if not config and slot==active and C_ClassTalents then
            config = C_ClassTalents.GetActiveConfigID()
        end
        local ok, data
        if config then ok, data = pcall(readConfig,config) end
        if not ok or not data then
            complete, data = false, {}
        end
        builds[slot] = {id=slot, active=slot==active, name=data.name or P.L("Build %d",slot),
            feral=data.feral}
    end
    if complete then cached = {builds=builds,active=active,locale=P.locale} end
    return builds
end

function P.readTalents(s)
    if not GetNumSpecGroups or not C_SpecializationInfo or not C_Traits then return end
    local known,n = pcall(GetNumSpecGroups)
    if not known or type(n)~="number" or n<1 or (n==1 and s.class~="DRUID") then return end
    local valid,active = pcall(C_SpecializationInfo.GetActiveSpecGroup)
    if not valid or type(active)~="number" or active<1 or active>n then return end
    if cached and cached.active==active and #cached.builds==n and cached.locale==P.locale then
        s.builds = cached.builds
    else
        -- Invalidate on confirmed changes, not on every bag or money event.
        local ok, builds = pcall(readSlots,n,active)
        if ok then s.builds = builds end
    end
    s.activeBuild = active
end
