local _, P = ...
local inspect = SwicUI.inspect
local roles = {
    WARRIOR={"DAMAGER","DAMAGER","TANK"}, PALADIN={"HEALER","TANK","DAMAGER"},
    PRIEST={"HEALER","HEALER","DAMAGER"}, SHAMAN={"DAMAGER","DAMAGER","HEALER"},
    -- Feral Combat is shared by bears and cats. A tree alone cannot tell.
    DRUID={"DAMAGER",false,"HEALER"},
}
local damage = {HUNTER=true,MAGE=true,ROGUE=true,WARLOCK=true}
local function plain(value)
    if not (issecretvalue and issecretvalue(value)) then return value end
end

local function party()
    return IsInGroup(LE_PARTY_CATEGORY_HOME) and not IsInGroup(LE_PARTY_CATEGORY_INSTANCE)
        and not IsInRaid() and not HasLFGRestrictions() and not C_Scenario.IsInScenario()
end

local function allowed(unit,role)
    if not CanShowSetRoleButton() or UnitInPartyIsAI(unit) then return false end
    if AreClassRolesSoftSuggestions() then return true end
    local tank,heal,dps = UnitGetAvailableRoles(unit)
    return role=="TANK" and plain(tank) or role=="HEALER" and plain(heal) or role=="DAMAGER" and plain(dps)
end

-- The first role (including Forever's automatic DPS) is a baseline, not
-- an override. A later change locks this GUID, even if changed back.
local history, subscribed
local checks = {}
local function observe(guid,unit)
    local role = plain(UnitGroupRolesAssigned(unit))
    if not role then return end
    if history[guid]==nil then history[guid]=role end
    if history[guid]~=role then history[guid]=false; return end
    return role
end

local function inspected(guid,record)
    local check = checks[guid]
    if not check or check.done or not record.tree or not record.checked or record.checked<check.due then return end
    if not party() or not plain(UnitIsGroupLeader("player")) or InCombatLockdown() then return end
    local unit = check.unit
    if plain(UnitGUID(unit))~=guid or not plain(UnitIsConnected(unit)) then return end
    local class = plain(select(2,UnitClass(unit)))
    if not class or class~=record.class then return end
    local role = damage[class] and "DAMAGER" or roles[class] and roles[class][record.tree]
    local current = observe(guid,unit)
    if not current then return end
    check.done = true
    if not role or current==role or not allowed(unit,role) then return end
    -- Role events can fire inside UnitSetRole. Publish our expectation
    -- first; never keep trying if the client declines the change.
    history[guid] = role
    if not UnitSetRole(unit,role) and history[guid]==role then history[guid]=current end
end

local function cancel(guid)
    inspect.cancel(checks[guid])
    checks[guid]=nil
end

-- ROLE_CHANGED_INFORM can precede the unit API update. Use its target
-- (not the person who made the change), including the realm if supplied.
local function matches(unit,target)
    local name,realm=UnitName(unit)
    name,realm=plain(name),plain(realm)
    if not name then return false end
    if target==name then return true end
    if not realm or realm=="" then realm=GetRealmName() end
    return target==name.."-"..realm:gsub("%s","")
end

function P.partyRoles(db,inWorld,reset,target,oldRole,newRole)
    if inWorld and db.enabled.partyRoles and not IsInGroup(LE_PARTY_CATEGORY_HOME) then reset=true end
    if reset then db.partyRoles=nil end
    local active = inWorld and db.enabled.partyRoles and inspect and UnitSetRole and party()
    local leader = active and plain(UnitIsGroupLeader("player"))
    if reset or not leader then
        for guid in pairs(checks) do cancel(guid) end
    end
    if not active then return end
    db.partyRoles = db.partyRoles or {}
    history = db.partyRoles
    target,oldRole,newRole=plain(target),plain(oldRole),plain(newRole)
    local present,complete = {},true
    for i=0,GetNumGroupMembers()-1 do
        local unit = i==0 and "player" or "party"..i
        local guid = plain(UnitGUID(unit))
        if guid then
            present[guid]=true
            -- An explicit change from a known role can arrive while the
            -- first roster read is restricted. Initial NONE → DPS is normal.
            if target and oldRole~=newRole and history[guid]~=newRole
                and (history[guid]~=nil or oldRole~="NONE") and matches(unit,target) then
                history[guid]=false
            end
            local role=observe(guid,unit)
            if history[guid]==false then
                if checks[guid] then cancel(guid) end
            elseif leader and role then
                if not subscribed then inspect.subscribe(inspected); subscribed=true end
                if not checks[guid] then
                    local check = {due=time()}
                    checks[guid]=check
                    inspect.request(check,guid,check.due)
                end
                checks[guid].unit=unit
            end
        else
            complete=false
        end
    end
    if complete then
        for guid in pairs(history) do
            if not present[guid] then
                history[guid]=nil
                if checks[guid] then cancel(guid) end
            end
        end
    end
end
