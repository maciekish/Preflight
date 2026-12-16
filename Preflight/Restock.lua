local _, P = ...
local session, pending = nil, {}
local supplyClasses = {[0]=true,[5]=true,[6]=true,[7]=true,[15]=true}

local function eligible(row, db)
    return P.merchantOpen and row and row.on and db.enabled[row.key] ~= false
        and (row.key == "ammo" or row.key == "water"
            or (row.id and row.goal and (row.section == "Class" or row.section == "Pack")))
        and not P.bankOpen and not InCombatLockdown() and MerchantFrame and MerchantFrame:IsShown()
        and C_PlayerInteractionManager.IsInteractingWithNpcOfType(Enum.PlayerInteractionType.Merchant)
        and MerchantFrame.selectedTab == 1 and not InRepairMode() and not SpellIsTargeting() and not GetCursorInfo()
end

-- Restrict quotes to ordinary coin purchases. Grade comes from the current
-- merchant, not the selected projectile or what's already in the player's bags.
local function stock(index, exact, s, pack)
    local id = GetMerchantItemID(index)
    if not id or (exact and id ~= exact) then return end
    local item = C_MerchantFrame.GetItemInfo(index)
    if not item or not item.isPurchasable or not item.isUsable or item.hasExtendedCost or item.currencyID
        or item.spellID or item.isQuestStartItem or item.numAvailable == 0 or item.stackCount < 1
        or item.price <= 0 or item.price >= MERCHANT_HIGH_PRICE_COST or GetMerchantItemCostInfo(index) ~= 0 then return end
    if not exact then
        local _, _, _, _, _, class, sub = C_Item.GetItemInfoInstant(id)
        if class ~= 6 or sub ~= s.ammo then return end
    end
    local name, _, quality, level, required, _, _, stack, _, _, _, class = C_Item.GetItemInfo(id)
    if not name then
        -- Never fall back to a lower grade while a candidate is still loading.
        if P.loadingNames then P.loadingNames[id] = true end
        return nil,true
    end
    if required > s.level or stack < 1 then return end
    -- Custom lists may contain gear, mounts or quest items. Leave those and any
    -- purchase needing Blizzard's extended or high-cost prompt to the merchant UI.
    if pack and (stack == 1 or quality > 2 or not supplyClasses[class]) then return end
    local limit = GetMerchantItemMaxStack(index)
    if not limit then return end
    if item.numAvailable > 0 then limit = math.min(limit,item.numAvailable) end
    local bundles = math.floor(limit/item.stackCount)
    if bundles < 1 then return end
    return {id=id, index=index, name=name, level=level, quality=quality, stack=stack,
        bundle=item.stackCount, cost=item.price, limit=bundles}
end

local function higher(item, level, quality)
    return item.level > level or (item.level == level and item.quality > quality)
end

local function upgrade(item,s)
    -- Slot zero mirrors a carried stack. Use it for comparison, never for quantity.
    local equipped = GetInventoryItemID("player",0)
    if equipped then
        local name, _, quality, level, required, _, _, _, _, _, _, class, sub = C_Item.GetItemInfo(equipped)
        if name and class == 6 and sub == s.ammo and required <= s.level then
            return higher(item,level,quality)
        end
    end
    local carried = false
    for id,held in pairs(s.items) do
        if held.ammo and held.count > 0 then
            local name, _, quality, level = C_Item.GetItemInfo(id)
            if not name or not higher(item,level,quality) then return false end
            carried = true
        end
    end
    return carried
end

local function quote(row,db,s)
    if next(s.pending) then return end
    local exact,goal,held = row.id,row.goal,0
    if row.key == "ammo" then
        if not s.ammo or (not db.enabled.loose and s.slots == 0) then return end
        held = s.rounds
    elseif row.key == "water" then
        exact,held = s.water,s.drinks
    elseif s.items[exact] then
        held = s.items[exact].count
    end
    local best
    for index=1,GetMerchantNumItems() do
        local item, loading = stock(index,exact,s,row.section=="Pack")
        if loading then return end
        if item and (not best or higher(item,best.level,best.quality)) then
            best = item
        end
    end
    if not best then return end
    if row.key == "ammo" then
        best.upgrade = upgrade(best,s)
        goal = db.enabled.loose and (db.targets.loose or 200)
            or s.slots * (s.ammoStack > 0 and s.ammoStack or best.stack)
    end
    -- The merchant quotes a price per bundle. BuyMerchantItem takes units,
    -- and the client limits a single purchase to GetMerchantItemMaxStack.
    local bundles = math.min(best.limit, math.ceil(math.max(0,goal-held)/best.bundle))
    best.amount, best.price = bundles*best.bundle, bundles*best.cost
    if best.price >= MERCHANT_HIGH_PRICE_COST then return end
    best.session = P.interaction
    if session ~= best.session then session,pending = best.session,{} end
    -- MERCHANT_UPDATE and PLAYER_MONEY can redraw earlier than the bag update.
    -- A silent rejection permits another deliberate click after a short timeout.
    -- An exact pack entry and a group (e.g. water) may sell the same item.
    -- Counts and goals from different rows are not comparable.
    best.count = s.items[best.id] and s.items[best.id].count or 0
    local order = pending[best.id]
    if order and (GetTime() >= order.expires or order.count ~= best.count
        or (order.key == row.key and (order.held ~= held or order.goal ~= goal))) then
        pending[best.id] = nil
    end
    best.disabled = bundles == 0 or GetMoney() < best.price or pending[best.id] ~= nil
    best.key, best.held, best.goal = row.key,held,goal
    best.merchant = UnitGUID("npc")
    if (issecretvalue and issecretvalue(best.merchant)) or not best.merchant then return end
    return best
end

function P.restock(row,db)
    if not eligible(row,db) then return end
    return quote(row,db,row.restockState or P.scan(db.enabled.allConsumables))
end

function P.buySupply(row,db,offer)
    if not offer or offer.disabled or offer.used or offer.session ~= P.interaction
        or not eligible(row,db) or row.key ~= offer.key then return false end
    offer.used = true
    -- Rebuild the actual active row: the player may have gained a level,
    -- removed a pack item, switched gear, or changed a target while deciding.
    local state = P.scan(db.enabled.allConsumables)
    local model = P.checklist(state,db)
    for _,active in ipairs(model[1]) do
        if active.key == row.key and eligible(active,db) then
            local fresh = quote(active,db,state)
            if not fresh or fresh.disabled then return false end
            for key,value in pairs(fresh) do
                if offer[key] ~= value then return false end
            end
            pending[fresh.id] = {key=fresh.key,count=fresh.count,held=fresh.held,goal=fresh.goal,expires=GetTime()+3}
            local ok, result = pcall(BuyMerchantItem,fresh.index,fresh.amount)
            return ok and result ~= false
        end
    end
    return false
end
