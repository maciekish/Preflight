local _, P = ...
local L = P.L
local pendingSales, pendingRepair = {},nil
local repairPrice

local function salePending(row)
    local pendingSale = pendingSales[row.key]
    if not pendingSale or pendingSale.session ~= P.interaction or GetTime() >= pendingSale.expires then
        pendingSales[row.key] = nil
        return false
    end
    -- Multiple stacks need not leave the bags in the same update.
    for id in pairs(row.townItems or {}) do
        if pendingSale.items[id] then return true end
    end
    pendingSales[row.key]=nil
    return false
end

function P.priceText(row)
    local action = row and row.action
    if not action or action.used or action.session ~= P.interaction then return end
    if action.estimate then return "≈ "..C_CurrencyInfo.GetCoinTextureString(action.estimate) end
    local price
    if action.icon == "sell" then
        if not action.pending then price = action.price end
    elseif action.icon == "repair" then
        if not action.pending and action.price == repairPrice() then price = action.price end
    elseif action.icon == "buy" and action.offer and not action.offer.pending and action.offer.amount > 0 then
        local merchant = action.offer.merchant and UnitGUID("npc")
        if not action.offer.merchant or ((not issecretvalue or not issecretvalue(merchant))
            and merchant == action.offer.merchant) then price = action.offer.price end
    end
    if price and price > 0 then return C_CurrencyInfo.GetCoinTextureString(price) end
end

repairPrice = function()
    if not P.merchantOpen or InCombatLockdown() or not MerchantFrame or not MerchantFrame:IsShown()
        or MerchantFrame.selectedTab~=1 or P.bankOpen or SpellIsTargeting()
        or not C_PlayerInteractionManager.IsInteractingWithNpcOfType(Enum.PlayerInteractionType.Merchant)
        or not CanMerchantRepair() or InRepairMode() or GetCursorInfo() then return end
    local price, allowed = GetRepairAllCost()
    if allowed and price and price > 0 then return price end
end

-- A remembered quote is for display only, keyed to every damaged copy.
function P.learnRepair(state,db)
    if not state.damage or (state.damagePoints or 0)<=0 or (state.pending and next(state.pending)) then return end
    local price=repairPrice()
    if price then db.repairQuote={damage=state.damage,price=price,points=state.damagePoints} end
end

-- Keep the exact quote behind the visible button. Never turn an old
-- waypoint click into a purchase just because a merchant opened.
function P.action(row, db)
    if not row.on or row.mage or row.crateOnly then return end
    if row.refill or row.exchange then
        local text = row.refill and L("Load %d × %s",row.refill.amount,row.refill.name)
            or L("Swap %s for %s",row.bankBag.name,row.exchange.name)
        return {icon="stash",tip=text,disabled=not P.townAction(row,db)}
    end
    local sell = row.key=="junk" or row.key=="unusable"
    if sell or row.key=="bank" or (row.key=="recipes" and row.townItems)
        or (row.key=="wrongAmmo" and not row.ok) then
        local title = L(row.key=="junk" and "Sell junk" or row.key=="unusable" and "Sell unusable gear" or row.key=="recipes" and "Bank recipes"
            or row.key=="wrongAmmo" and "Stash wrong ammo and bags" or "Stash reagents")
        local items = row.actionItems or row.depositTip or row.tip
        if row.emptyFirst then items = items.."\n"..L("Click again once the equipped bag is empty.") end
        local pending = sell and salePending(row)
        if sell and row.saleTotal and not pending then title=title.."  "..C_CurrencyInfo.GetCoinTextureString(row.saleTotal) end
        return {icon=sell and "sell" or "stash",price=sell and row.saleTotal or nil,
            pending=pending,disabled=pending or not P.townAction(row,db),
            tip=title.."\n"..(row.ok and L("Clear") or items or L("Action unavailable"))}
    end
    if row.key=="repair" then
        local price=repairPrice()
        if pendingRepair and (pendingRepair.session ~= P.interaction or pendingRepair.price ~= price
            or GetTime() >= pendingRepair.expires) then pendingRepair=nil end
        local tip=L("Repair all")
        if price and not pendingRepair then tip=tip.."  "..C_CurrencyInfo.GetCoinTextureString(price) end
        local estimate=not price and not pendingRepair and row.estimate or nil
        if estimate then tip=tip.."  ≈ "..C_CurrencyInfo.GetCoinTextureString(estimate) end
        return {icon="repair",price=price,estimate=estimate,pending=pendingRepair ~= nil,disabled=pendingRepair~=nil or row.ok or not price or GetMoney()<price,tip=tip}
    end
    local offer=P.restock(row,db)
    if offer then
        local tip=offer.noBundle and L("No full bundle fits your target.")
            or offer.amount==0 and L("Target reached") or L("Buy %d × %s",offer.amount,offer.name)
        if offer.amount>0 and not offer.pending then tip=tip.."  "..C_CurrencyInfo.GetCoinTextureString(offer.price) end
        if offer.upgrade then
            tip=tip.."\n|cffffbc56! "..L("Better ammo available: %s",offer.name).."|r"
        end
        if offer.disabled and offer.amount>0 then tip=tip.."\n"..L("Action unavailable") end
        return {icon="buy",tip=tip,disabled=offer.disabled,offer=offer}
    end
    local estimate=not row.ok and P.supplyEstimate(row,db) or nil
    if estimate or row.key=="ammo" or row.key=="water" or
        (row.id and row.goal and (row.section=="Class" or row.section=="Pack") and P.vendorHint(row.id)) then
        local tip = row.key=="ammo" and L("Best usable ammo at this vendor") or row.label
        if row.key=="water" then tip = row.hint or P.itemName(row.vendorItems[1]) end
        if row.ok and not row.topUp then tip=tip.."\n"..L("Target reached") end
        if estimate then tip=tip.."  ≈ "..C_CurrencyInfo.GetCoinTextureString(estimate) end
        return {icon="buy",tip=tip,estimate=estimate,disabled=true}
    end
end

function P.execute(row,db,action)
    if action.disabled or action.pending or action.used or action.session~=P.interaction then return false end
    action.used=true
    if action.offer then return P.buySupply(row,db,action.offer) end
    if action.icon=="repair" then
        if not row.on or row.ok or db.enabled.repair==false or repairPrice()~=action.price
            or GetMoney()<action.price then return false end
        -- Never draw from guild funds.
        local sent = pcall(RepairAllItems,false)
        if sent then pendingRepair={price=action.price,session=P.interaction,expires=GetTime()+3} end
        return sent
    end
    local sent = P.runTownAction(row,db)
    if sent and action.icon == "sell" and row.townItems then
        pendingSales[row.key] = {items=row.townItems,session=P.interaction,expires=GetTime()+3}
    end
    return sent
end
