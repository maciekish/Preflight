local _, P = ...
local events = CreateFrame("Frame")
local panel, db, resting, pending, scheduled, waiting
local campRest
local lastWarning, warnedAt, approachWarning, wasReady
local nearby, talking, movement
local inWorld, hunter = false, false
local waterClass, waterDirty
local shopping
local startMoving, stopMoving, speedPending
local talentEvents = {
    PLAYER_TALENT_UPDATE=true, ACTIVE_TALENT_GROUP_CHANGED=true, ACTIVE_COMBAT_CONFIG_CHANGED=true,
    TRAIT_CONFIG_UPDATED=true, TRAIT_CONFIG_LIST_UPDATED=true,
}

local function read(visit)
    local state = P.scan(db.enabled.allConsumables,nil,db)
    waiting = state.pending
    local model=P.checklist(state, db)
    -- A snooze can clear the last shortage between movement events. Once
    -- it returns, require a new approach, not a click or a full trip away.
    if not model.loading then
        if model.missing==0 then
            lastWarning,approachWarning = nil,nil
        elseif wasReady and nearby=="flightMaster" and not pending then
            nearby = P.approach(db.enabled,true)
        end
        wasReady = model.missing==0
    end
    if P.merchantOpen then
        P.learnRepair(state,db)
        return model, P.learnSupplies(model,db,state,visit)
    end
    return model
end

local function shouldRemind(model)
    -- Keep the pending crossing until all carried items are known.
    if not pending or model.loading then return false end
    -- Don't consume the arrival before its trip snoozes have reset.
    if pending=="enter" and P.returningFromTrip then return false end
    local direction = pending
    pending = nil
    if model.missing == 0 then return false end
    -- One departure may cross a gate, open a map and lose Zzz.
    local issues = {direction=="enter" and "enter" or "exit"}
    for _, row in ipairs(model[1]) do
        if not row.ok and not row.unverified then
            issues[#issues+1] = row.key .. ":" .. row.value .. ":" .. row.tip
        end
    end
    if #issues == 1 then return false end
    table.sort(issues)
    local signature = table.concat(issues, ";")
    if (direction=="flightMaster" or direction=="cityExit") and signature==approachWarning then return false end
    if direction=="flightMaster" or direction=="cityExit" then approachWarning=signature end
    if signature == lastWarning and GetTime()-warnedAt < 60 then return false end
    lastWarning, warnedAt = signature, GetTime()
    return true
end

local function tracking()
    return db.enabled.drawer ~= false or panel:IsShown() or (panel.settings and panel.settings:IsShown())
end

-- A temporary peek has not handled a departure reminder.
local function checklistOpen()
    return panel:IsShown() and not (panel.IsPeeking and panel:IsPeeking())
end

local function stillRelevant()
    if db.enabled[pending]==false or checklistOpen() or UnitIsDeadOrGhost("player") or UnitOnTaxi("player") then
        return false
    end
    if pending=="flightMaster" then return talking or nearby==pending end
    if pending=="cityExit" then return nearby==pending end
    if campRest and not db.enabled.campReminders then return false end
    return pending==(IsResting() and "enter" or "exit")
end

local function drawerOpen()
    return checklistOpen() and not panel:IsClosing()
end

-- A visit starts empty while the merchant loads. The first match grants
-- ownership of the drawer until the player takes it back or the visit ends.
local function endShopping()
    if shopping and next(shopping) and db.enabled.drawer~=false and drawerOpen() and not panel:IsDeparting() then
        panel:Slide(panel:GetHeight(),0)
    end
    shopping = nil
end

-- Forever can restrict movement speed on landing or during combat.
-- Never compare a secret number. A movement event supersedes the retry.
local function resumeMovement()
    local speed = GetUnitSpeed("player")
    speedPending = issecretvalue and issecretvalue(speed)
    if not speedPending and type(speed)=="number" and speed>0 then startMoving() end
end

local function refresh(key)
    if key=="partyRoles" then P.partyRoles(db,inWorld) end
    if inWorld and key=="updates" then P.updateSharing(db,true) end
    if inWorld and (key=="flightMaster" or key=="cityExit") then
        if db.enabled.flightMaster==false and db.enabled.cityExit==false then
            stopMoving()
            nearby = nil
        else
            resumeMovement()
        end
    end
    if not inWorld or not panel then return end
    if pending and not stillRelevant() then pending = nil end
    local visible = tracking()
    local checkWater = waterDirty
    waterDirty = nil
    if not visible and not pending and not P.merchantOpen and not next(db.snoozes) then
        if checkWater or (hunter and UnitExists("pet")) then
            waiting = P.scan(db.enabled.allConsumables,nil,db).pending
        end
        return
    end
    local owned = shopping and next(shopping)~=nil
    if shopping and (db.enabled.drawer==false or owned~=drawerOpen()) then
        shopping = nil
    end
    local model,needed = read(shopping)
    -- Defer automatic opens, not player input or visible checklist updates.
    local remind = not InCombatLockdown() and shouldRemind(model)
    if remind or (needed and not owned) then
        if remind then shopping = nil end
        if panel.ClaimDrawer then panel:ClaimDrawer() end
        panel:Display(model, 1, true)
        if remind then P.playReminder(db) end
    elseif visible then
        if shopping and owned and not needed and not model.loading then
            endShopping()
            shopping = {} -- A fresh shortage can reopen it; manual dismissal cannot.
        end
        panel:Display(model)
    end
end

local function schedule()
    if scheduled or not inWorld or not (waterDirty or pending or P.merchantOpen or tracking() or next(db.snoozes) or (hunter and UnitExists("pet"))) then return end
    scheduled = true
    C_Timer.After(.25, function()
        scheduled = false
        refresh()
    end)
end

-- The sleeping bag's Resting aura and both Welcoming Campfire variants
-- can vanish before Zzz does. Remember them only for this rest. Nearby
-- smoke reaches inns, and the earned XP and camp buffs travel with you.
local campAuras = {1331671, 1289723, 1229739}
local function noteCamp()
    if not resting or campRest or InCombatLockdown() then return end
    local lookup = C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID
    if not lookup or (C_Secrets and C_Secrets.ShouldAurasBeSecret and C_Secrets.ShouldAurasBeSecret()) then return end
    for _,id in ipairs(campAuras) do
        local ok,aura = pcall(lookup,id)
        if ok and not (issecretvalue and issecretvalue(aura)) and aura then
            campRest = true
            return
        end
    end
end

local function restChanged(world)
    P.snoozeRest()
    local now = not not IsResting()
    -- Zoning can replace one rested location with another, or remove
    -- rest on either side of a dungeon portal. Auras may be hidden there.
    if now and (world or not resting) then campRest = nil end
    if IsInInstance then
        local inside,kind = IsInInstance()
        if inside and (kind=="party" or kind=="raid") then campRest = true end
    end
    if resting ~= now then
        resting = now
        local direction = now and "enter" or "exit"
        local configured = db.enabled[direction]
        if configured == nil then configured = direction == "exit" end
        pending = configured and direction or nil
    end
    noteCamp()
    schedule()
end

local function early(key)
    if talking and UnitPosition and not P.travelPosition() then nearby,approachWarning=nil,nil end
    if not checklistOpen() and db.enabled[key]~=false and not UnitOnTaxi("player")
        and not UnitIsDeadOrGhost("player") then
        pending = key
        refresh()
    end
end

stopMoving = function()
    speedPending = nil
    if movement then movement:Cancel(); movement=nil end
end

local function sample()
    if not inWorld or (db.enabled.flightMaster==false and db.enabled.cityExit==false) then
        stopMoving()
        nearby = nil
        return
    end
    local key,entered = P.approach(db.enabled)
    nearby = key
    if not nearby and not talking then approachWarning=nil end
    if entered then early(key) end
end

startMoving = function()
    speedPending = nil
    if movement or not UnitPosition or UnitOnTaxi("player") then return end
    if db.enabled.flightMaster==false and db.enabled.cityExit==false then return end
    sample()
    movement = C_Timer.NewTicker(.4,sample)
end

local function baseline()
    stopMoving()
    nearby,talking = nil,nil
    if pending=="cityExit" or pending=="flightMaster" then pending=nil end
    if UnitPosition then
        local key,_,same = P.approach(db.enabled,true)
        nearby = key
        if not same then approachWarning=nil end
        resumeMovement()
    end
end

local function open(index,peek)
    if not panel then return end
    if not peek then
        if not index or index==1 then shopping=nil end
        pending = nil
        if panel.ClaimDrawer and (not index or index==1) then
            local claimed = panel:ClaimDrawer()
            if claimed and not index then return end
        end
    end
    if not index and panel:IsShown() and not panel:IsDeparting() then panel:Hide(); return end
    panel:Display(read(), index or 1, false)
end

function SwicPreflight_Toggle() open() end
-- Keep our own command even when another addon already owns a short alias.
SLASH_SWICPREFLIGHT1 = "/pflight"
local exists = C_AddOns and (C_AddOns.DoesAddOnExist or C_AddOns.GetAddOnInfo) or GetAddOnInfo
local other = exists and exists("Preflight")
local used = {["/preflight"]=other, ["/pf"]=other}
for key, value in pairs(_G) do
    if type(key) == "string" and key:match("^SLASH_") and type(value) == "string" then
        used[value:lower()] = true
    end
end
local index = 2
for _, alias in ipairs({"/preflight", "/pf"}) do
    if not used[alias] then
        _G["SLASH_SWICPREFLIGHT"..index] = alias
        index = index + 1
    end
end
SlashCmdList.SWICPREFLIGHT = function(text)
    local cmd = text:lower():match("^%s*(.-)%s*$")
    if cmd == "reset" then
        panel:ResetPosition()
        if panel.settings then panel.settings:ResetPosition() end
        open(1)
    elseif cmd == "pack" then open(3)
    elseif cmd == "checks" then open(2)
    else open() end
end

events:SetScript("OnEvent", function(_, event, arg, message, channel, newRole)
    if event == "PLAYER_LOGIN" then
        SwicPreflightDB = P.defaults(SwicPreflightDB or {})
        db = SwicPreflightDB
        P.snoozeInit(db,refresh)
        local class = select(2,UnitClass("player"))
        hunter = class=="HUNTER"
        waterClass = class~="WARRIOR" and class~="ROGUE" and class
        P.setLanguage(db.language)
        panel = P.panel(db, refresh, open)
    elseif event == "PLAYER_LEAVING_WORLD" then
        inWorld = false
        endShopping()
        P.partyRoles(db,false)
        P.updateSharing(db,false)
        stopMoving()
        nearby,talking,pending = nil,nil,nil
        approachWarning = nil
        P.merchantOpen, P.bankOpen, P.interaction = false, false, nil
    elseif event == "PLAYER_ENTERING_WORLD" then
        inWorld = true
        waterDirty = waterClass
        -- PLAYER_LOGOUT also fires for /reload. Forever supplies
        -- isInitialLogin and isReloadingUi here, before the first scan.
        if arg and not message then P.clearSessionSnoozes() end
        P.partyRoles(db,true,arg and not message)
        P.updateSharing(db,true,arg and not message and panel or nil)
        baseline()
        P.resetTalents()
        -- Establish a baseline at login; never infer an exit from a reload.
        if resting == nil then resting = false end
        restChanged(true)
    elseif event=="GROUP_LEFT" then
        if db and arg==LE_PARTY_CATEGORY_HOME then P.partyRoles(db,false,true) end
        P.leftGroup(arg)
    elseif not inWorld then
        return
    elseif waterClass and (event=="BAG_UPDATE_DELAYED" or event=="PLAYER_LEVEL_UP"
        or (waterClass=="MAGE" and (event=="SPELLS_CHANGED" or event=="LEARNED_SPELL_IN_SKILL_LINE"))) then
        -- A closed floating checklist still needs to observe depletion.
        waterDirty = true
        schedule()
    elseif event=="CHAT_MSG_ADDON" then
        P.receiveVersion(db,arg,message,channel)
    elseif event=="PLAYER_GUILD_UPDATE" or event=="GROUP_JOINED" then
        if event=="GROUP_JOINED" then P.partyRoles(db,true) end
        P.updateSharing(db,true)
    elseif event=="ROLE_CHANGED_INFORM" then
        P.partyRoles(db,true,false,arg,channel,newRole)
    elseif event=="GROUP_ROSTER_UPDATE" or event=="PARTY_LEADER_CHANGED"
        or event=="PLAYER_ROLES_ASSIGNED" then
        P.partyRoles(db,true)
    elseif event=="PLAYER_REGEN_ENABLED" then
        noteCamp()
        if speedPending then resumeMovement() end
        P.partyRoles(db,true)
        schedule()
    elseif event=="PLAYER_STARTED_MOVING" then
        startMoving()
    elseif event=="PLAYER_STOPPED_MOVING" then
        if movement then sample() end
        stopMoving()
    elseif event=="PLAYER_CONTROL_LOST" then
        stopMoving()
        nearby,talking=nil,nil
        if pending=="flightMaster" or pending=="cityExit" then pending=nil end
    elseif event=="PLAYER_CONTROL_GAINED" then
        baseline()
        P.snoozeRest()
    elseif event=="TAXIMAP_OPENED" then
        talking="taxi"
        early("flightMaster")
    elseif event=="TAXIMAP_CLOSED" or (event=="GOSSIP_CLOSED" and talking=="gossip") then
        talking=nil
        if not nearby then approachWarning=nil end
        if pending=="flightMaster" then pending=nil end
    elseif event=="GOSSIP_SHOW" then
        if db.enabled.flightMaster~=false then
            for _,option in ipairs(C_GossipInfo.GetOptions() or {}) do
                if option.icon==132057 then -- Interface/GossipFrame/TaxiGossipIcon
                    talking="gossip"
                    early("flightMaster")
                    break
                end
            end
        end
    elseif event=="GOSSIP_CLOSED" then
        return
    elseif talentEvents[event] then
        P.resetTalents()
        schedule()
    elseif event == "MERCHANT_SHOW" or event == "MERCHANT_CLOSED" or
        event == "BANKFRAME_OPENED" or event == "BANKFRAME_CLOSED" then
        endShopping()
        P.interaction = {}
        P.merchantOpen = event == "MERCHANT_SHOW"
        P.bankOpen = event == "BANKFRAME_OPENED"
        if P.merchantOpen and db.enabled.drawer~=false and (not panel:IsShown() or panel:IsClosing()) then
            shopping = {}
        end
        -- A quick close or another addon's auto-repair can beat the
        -- coalesced refresh. Sample now and retry when stock is populated.
        if P.merchantOpen and inWorld and not InCombatLockdown() then read() end
        schedule()
    elseif event == "MERCHANT_UPDATE" or event == "PLAYER_MONEY" then
        if P.merchantOpen then schedule() end
    elseif event == "PLAYER_UPDATE_RESTING" then
        restChanged()
    elseif event == "UNIT_AURA" then
        noteCamp()
    elseif event == "GET_ITEM_INFO_RECEIVED" then
        if (waiting and waiting[arg]) or P.loadingNames[arg] then
            if waiting and waiting[arg] and waterClass then waterDirty=true end
            P.loadingNames[arg] = nil
            schedule()
        end
    elseif event == "UNIT_PET" and arg ~= "player" then
        return
    else
        schedule()
    end
end)
for event in pairs(talentEvents) do events:RegisterEvent(event) end
if events.RegisterUnitEvent then events:RegisterUnitEvent("UNIT_AURA","player") end
for _, event in ipairs({
    "MERCHANT_SHOW", "MERCHANT_CLOSED", "MERCHANT_UPDATE", "PLAYER_MONEY",
    "BANKFRAME_OPENED", "BANKFRAME_CLOSED",
    "GROUP_ROSTER_UPDATE", "PARTY_LEADER_CHANGED", "PLAYER_ROLES_ASSIGNED", "ROLE_CHANGED_INFORM",
    "CHAT_MSG_ADDON", "GROUP_JOINED", "GROUP_LEFT", "PLAYER_GUILD_UPDATE",
    "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "PLAYER_LEAVING_WORLD",
    "PLAYER_STARTED_MOVING", "PLAYER_STOPPED_MOVING", "PLAYER_CONTROL_LOST", "PLAYER_CONTROL_GAINED",
    "TAXIMAP_OPENED", "TAXIMAP_CLOSED", "GOSSIP_SHOW", "GOSSIP_CLOSED",
    "PLAYER_UPDATE_RESTING", "PLAYER_REGEN_ENABLED", "PLAYER_EQUIPMENT_CHANGED",
    "BAG_UPDATE_DELAYED", "GET_ITEM_INFO_RECEIVED", "UPDATE_INVENTORY_DURABILITY",
    "SKILL_LINES_CHANGED", "NEW_RECIPE_LEARNED", "LEARNED_SPELL_IN_SKILL_LINE", "SPELLS_CHANGED", "UNIT_PET", "PLAYER_LEVEL_UP", "PET_BAR_UPDATE",
}) do events:RegisterEvent(event) end
