local _, P = ...
local L = P.L
local events = CreateFrame("Frame")
local panel, db, resting, pending, scheduled, waiting
local lastWarning, warnedAt
local inWorld = false
local talentEvents = {
    PLAYER_TALENT_UPDATE=true, ACTIVE_TALENT_GROUP_CHANGED=true, ACTIVE_COMBAT_CONFIG_CHANGED=true,
    TRAIT_CONFIG_UPDATED=true, TRAIT_CONFIG_LIST_UPDATED=true,
}

local function read()
    local state = P.scan(db.enabled.allConsumables)
    waiting = state.pending
    return P.checklist(state, db)
end

local function shouldRemind(model)
    -- Keep the pending crossing until all carried items are known.
    if not pending or model.loading then return false end
    local direction = pending
    pending = nil
    if model.missing == 0 then lastWarning = nil; return false end
    local issues = {direction}
    for _, row in ipairs(model[1]) do
        if not row.ok and not row.unverified then
            issues[#issues+1] = row.key .. ":" .. row.value .. ":" .. row.tip
        end
    end
    if #issues == 1 then return false end
    table.sort(issues)
    local signature = table.concat(issues, ";")
    if signature == lastWarning and GetTime()-warnedAt < 60 then return false end
    lastWarning, warnedAt = signature, GetTime()
    return true
end

local function tracking()
    return db.enabled.drawer ~= false or panel:IsShown()
end

local function refresh()
    if not inWorld or not panel or InCombatLockdown() then return end
    if pending and (panel:IsShown() or pending ~= (IsResting() and "enter" or "exit")
        or db.enabled[pending] == false or UnitIsDeadOrGhost("player") or UnitOnTaxi("player")) then
        pending = nil
    end
    local visible = tracking()
    if not visible and not pending then return end
    -- The bar and any reminder share one scan. Only an explicit tab opens it.
    local model = read()
    if shouldRemind(model) then
        panel:Display(model, 1, true)
    elseif visible then
        panel:Display(model)
    end
end

local function schedule()
    if scheduled or not inWorld or not (pending or tracking()) then return end
    scheduled = true
    C_Timer.After(.25, function()
        scheduled = false
        refresh()
    end)
end

local function restChanged()
    local now = not not IsResting()
    if resting ~= now then
        resting = now
        local direction = now and "enter" or "exit"
        local configured = db.enabled[direction]
        if configured == nil then configured = direction == "exit" end
        pending = configured and direction or nil
    end
    schedule()
end

local function open(index)
    if not panel then return end
    pending = nil
    if not index and panel:IsShown() and not panel:IsDeparting() then panel:Hide(); return end
    if InCombatLockdown() then
        print("Preflight: " .. L("Open after combat."))
        return
    end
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
    if cmd == "reset" then panel:ResetPosition(); open(1)
    elseif cmd == "pack" then open(3)
    elseif cmd == "checks" then open(2)
    else open() end
end

events:SetScript("OnEvent", function(_, event, arg)
    if event == "PLAYER_LOGIN" then
        SwicPreflightDB = P.defaults(SwicPreflightDB or {})
        db = SwicPreflightDB
        P.setLanguage(db.language)
        panel = P.panel(db, refresh, open)
    elseif event == "PLAYER_LEAVING_WORLD" then
        inWorld = false
        P.merchantOpen, P.bankOpen, P.interaction = false, false, nil
    elseif event == "PLAYER_ENTERING_WORLD" then
        inWorld = true
        P.resetTalents()
        -- Establish a baseline at login; never infer an exit from a reload.
        if resting == nil then resting = false end
        restChanged()
    elseif not inWorld then
        return
    elseif talentEvents[event] then
        P.resetTalents()
        schedule()
    elseif event == "MERCHANT_SHOW" or event == "MERCHANT_CLOSED" or
        event == "BANKFRAME_OPENED" or event == "BANKFRAME_CLOSED" then
        P.interaction = {}
        P.merchantOpen = event == "MERCHANT_SHOW"
        P.bankOpen = event == "BANKFRAME_OPENED"
        schedule()
    elseif event == "MERCHANT_UPDATE" or event == "PLAYER_MONEY" then
        if P.merchantOpen then schedule() end
    elseif event == "PLAYER_UPDATE_RESTING" then
        restChanged()
    elseif event == "GET_ITEM_INFO_RECEIVED" then
        if (waiting and waiting[arg]) or P.loadingNames[arg] then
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
for _, event in ipairs({
    "MERCHANT_SHOW", "MERCHANT_CLOSED", "MERCHANT_UPDATE", "PLAYER_MONEY",
    "BANKFRAME_OPENED", "BANKFRAME_CLOSED",
    "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "PLAYER_LEAVING_WORLD",
    "PLAYER_UPDATE_RESTING", "PLAYER_REGEN_ENABLED", "PLAYER_EQUIPMENT_CHANGED",
    "BAG_UPDATE_DELAYED", "GET_ITEM_INFO_RECEIVED", "UPDATE_INVENTORY_DURABILITY",
    "SKILL_LINES_CHANGED", "NEW_RECIPE_LEARNED", "UNIT_PET", "PLAYER_LEVEL_UP", "PET_BAR_UPDATE",
}) do events:RegisterEvent(event) end
