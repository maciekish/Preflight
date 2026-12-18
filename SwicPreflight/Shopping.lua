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

-- A missing item has no bag slot for IsSellItemValid. Limit auction hints
-- to ordinary unbound supplies; skip gear, quest items and conjured goods.
local supplyClasses = {[0]=true,[5]=true,[6]=true,[7]=true,[15]=true}
local function tradable(id)
    local name, _, _, _, _, _, _, stack, _, _, price, class, _, bind = C_Item.GetItemInfo(id)
    if not name or type(stack) ~= "number" or type(price) ~= "number" then
        P.loadingNames[id] = true
        return false
    end
    if bind ~= 0 or not supplyClasses[class] or stack <= 1 or price <= 0
        or not C_Item.GetItemUniquenessByID then return false end
    local ok, unique, _, limit = pcall(C_Item.GetItemUniquenessByID,id)
    return ok and unique == false and (not limit or limit == 0)
end

local roles = {repair="REPAIR", junk="VENDOR", unusable="VENDOR", bank="BANKER", wrongAmmo="BANKER"}
local function destination(row, redraw)
    local role = roles[row.key]
    if role then return P.nearestService(role,redraw) end
    local ids = row.vendorItems or (row.id and {row.id})
    if not ids or not ids[1] then return end
    local auction = tradable(ids[1])
    return P.nearestVendor(ids,auction), ids[1], auction
end

local function address(vendor)
    return vendor.name.." ("..vendor.zone..", "..("%.1f, %.1f"):format(vendor.x*100,vendor.y*100)..")"
end

-- A dim arrow can still show the destination without TomTom.
local function locationTip(vendor)
    local location = address(vendor)
    if not canNavigate() then return nil,location.."\n"..installTip("TomTom"),true end
    return nil,L("Set a waypoint to %s",location)
end

local function serviceTip(row, redraw)
    local vendor, state = destination(row,redraw)
    if not GetLibQuestieDB and not P.vendorUnavailable() then
        return nil,installTip(canNavigate() and "QuestieDB" or "QuestieDB + TomTom"),true
    end
    if state=="unavailable" then
        return nil,L("Vendor locations unavailable. Check for QuestieDB and Preflight updates, then reload."),true
    end
    if state=="loading" then return nil,L("Loading"),true end
    if not vendor then return nil,L("No known location nearby."),true end
    return locationTip(vendor)
end

function P.shoppingTips(row, redraw)
    if row.refill or row.exchange then return end
    if row.ok or not row.on or row.mage or row.crateOnly then return end
    if roles[row.key] then return serviceTip(row,redraw) end
    local vendor, id, auction = destination(row)
    if row.key=="ammo" and vendor and not vendor.auctioneer then return locationTip(vendor) end
    local hint = id and P.vendorHint(id)
    local info = hint and L(hint) or row.vendorHint
    if not vendor then
        if auction and not info then info = L("Try the auction house. Listings vary.") end
        if id and P.vendorUnavailable() then
            local warning = L("Vendor locations unavailable. Check for QuestieDB and Preflight updates, then reload.")
            return info and info.."\n\n"..warning or warning
        end
        if (hint or auction) and not GetLibQuestieDB then
            return info, installTip(canNavigate() and "QuestieDB" or "QuestieDB + TomTom"), true
        end
        if (hint or auction) and not canNavigate() then return info, installTip("TomTom"), true end
        return info
    end
    local location = address(vendor)
    local nearest = vendor.auctioneer and L("Nearest auctioneer: %s\nListings vary.",location)
        or L("Nearest known vendor: %s",location)
    info = info and info.."\n"..nearest or nearest
    if not canNavigate() then return info, installTip("TomTom"), true end
    return info, L("Set a waypoint to %s",location)
end

function P.navigate(row)
    if row.refill or row.exchange then return end
    if not row.on or row.ok or row.crateOnly or not canNavigate() then return end
    -- The player may have moved since the list was opened.
    local v = destination(row)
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
