local _, P = ...
local L = P.L

local function repairPrice()
    if not P.merchantOpen or InCombatLockdown() or not MerchantFrame or not MerchantFrame:IsShown()
        or MerchantFrame.selectedTab~=1 or P.bankOpen or SpellIsTargeting()
        or not C_PlayerInteractionManager.IsInteractingWithNpcOfType(Enum.PlayerInteractionType.Merchant)
        or not CanMerchantRepair() or InRepairMode() or GetCursorInfo() then return end
    local price, allowed = GetRepairAllCost()
    if allowed and price and price > 0 then return price end
end

-- Keep the exact quote behind the visible button. Never turn an old
-- waypoint click into a purchase just because a merchant opened.
function P.action(row, db)
    if not row.on then return end
    if row.key=="junk" or row.key=="bank" then
        local sell = row.key=="junk"
        local title = L(sell and "Sell junk" or "Stash reagents")
        local items = row.actionItems or row.tip
        if sell and row.saleTotal then title=title.."  "..C_CurrencyInfo.GetCoinTextureString(row.saleTotal) end
        return {icon=sell and "sell" or "stash",disabled=not P.townAction(row,db),
            tip=title.."\n"..(row.ok and L("Clear") or items or L("Action unavailable"))}
    end
    if row.key=="repair" then
        local price=repairPrice()
        local tip=L("Repair all")
        if price then tip=tip.."  "..C_CurrencyInfo.GetCoinTextureString(price) end
        return {icon="repair",price=price,disabled=row.ok or not price or GetMoney()<price,tip=tip}
    end
    local offer=P.restock(row,db)
    if offer then
        local tip=offer.amount==0 and L("Target reached") or
            L("Buy %d × %s",offer.amount,offer.name).."  "..C_CurrencyInfo.GetCoinTextureString(offer.price)
        if offer.upgrade then
            tip=tip.."\n|cffffbc56! "..L("Better ammo available: %s",offer.name).."|r"
        end
        if offer.disabled and offer.amount>0 then tip=tip.."\n"..L("Action unavailable") end
        return {icon="buy",tip=tip,disabled=offer.disabled,offer=offer}
    end
    if row.key=="ammo" or row.key=="water" or
        (row.id and row.goal and (row.section=="Class" or row.section=="Pack") and P.vendorHint(row.id)) then
        local tip = row.key=="ammo" and L("Best usable ammo at this vendor") or row.label
        if row.key=="water" then tip = row.hint or P.itemName(row.vendorItems[1]) end
        if row.ok then tip=tip.."\n"..L("Target reached") end
        return {icon="buy",tip=tip,disabled=true}
    end
end

function P.execute(row,db,action)
    if action.disabled or action.used or action.session~=P.interaction then return false end
    action.used=true
    if action.offer then return P.buySupply(row,db,action.offer) end
    if action.icon=="repair" then
        if not row.on or row.ok or db.enabled.repair==false or repairPrice()~=action.price
            or GetMoney()<action.price then return false end
        -- Never draw from guild funds.
        return pcall(RepairAllItems,false)
    end
    return P.runTownAction(row,db)
end
