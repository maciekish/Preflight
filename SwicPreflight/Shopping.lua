local _, P = ...
local L = P.L

-- Always provide useful guidance without either optional addon. Look up
-- exact item IDs, not localized NPC titles or guessed nearby merchants.
local drinks = {159,1179,1205,1708,1645,8766}
local arrows = {2512,2515,3030,11285}
local shot = {2516,2519,3033,11284}
local hints = {}
for _,id in ipairs(drinks) do hints[id] = "Try an innkeeper or a food and drink vendor." end
for _,id in ipairs(arrows) do hints[id] = "Try a bowyer or a general goods vendor." end
for _,id in ipairs(shot) do hints[id] = "Try a gunsmith or a general goods vendor." end
for _,id in ipairs({17020,17021,17026,17028,17029,17030,17031,17032,17033,17034,
    17035,17036,17037,17038,21177,5565,16583}) do hints[id] = "Try a reagent vendor." end
for _,id in ipairs({4470,4471,5956,2901,7005,6256,4289,3371,3372,8925,18256,2320,2321,4291,8343,14341}) do hints[id] = "Try a trade supplies vendor." end
hints[5140] = "Try a poison vendor."

function P.vendorHint(id)
    return hints[id]
end

local function canNavigate()
    return type(TomTom) == "table" and type(TomTom.AddWaypoint) == "function"
end

local function installTip(addons)
    return L("Install or enable %s for vendor waypoints.",addons)
end

function P.shoppingTips(row)
    if row.ok or not row.on then return end
    local ids = row.vendorItems or (row.id and {row.id})
    local hint = ids and P.vendorHint(ids[1])
    local info = hint and L(hint) or row.vendorHint
    local vendor = ids and P.nearestVendor(ids)
    if not vendor then
        if ids and P.vendorUnavailable() then
            local warning = L("Vendor locations unavailable. Check for QuestieDB and Preflight updates, then reload.")
            return info and info.."\n\n"..warning or warning
        end
        if ids and hint and not GetLibQuestieDB then
            return info, installTip(canNavigate() and "QuestieDB" or "QuestieDB + TomTom"), true
        end
        if hint and not canNavigate() then return info, installTip("TomTom"), true end
        return info
    end
    local location = vendor.name.." ("..vendor.zone..", "..("%.1f, %.1f"):format(vendor.x*100,vendor.y*100)..")"
    local nearest = L("Nearest known vendor: %s",location)
    info = info and info.."\n"..nearest or nearest
    if not canNavigate() then return info, installTip("TomTom"), true end
    return info, L("Set a waypoint to %s",location)
end

function P.navigate(row)
    if not row.on or row.ok or not canNavigate() then return end
    -- The player may have moved since the list was opened.
    local v = P.nearestVendor(row.vendorItems or (row.id and {row.id}))
    if v then
        local ok, uid = pcall(TomTom.AddWaypoint,TomTom,v.map,v.x,v.y,
            {title=v.name,from="SwicPreflight",silent=true,persistent=false,crazy=true})
        if ok and uid then
            -- Adding an existing waypoint returns its handle without changing the arrow.
            if type(uid)=="table" and type(TomTom.SetCrazyArrow)=="function" then
                pcall(TomTom.SetCrazyArrow,TomTom,uid,uid.arrivaldistance,v.name)
            end
            return
        end
    end
    print("Preflight: "..L("Could not set a waypoint."))
end
