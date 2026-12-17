local _, P = ...

-- UseContainerItem changes meaning with the current interaction. The opening
-- event alone is never authority to right-click a slot, even on confirmation.
function P.townAction(row, db)
    if not row or not row.on or row.ok or not row.townItems or db.enabled[row.key] == false then return end
    if not C_Container or not C_Container.GetContainerItemQuestInfo then return end
    if row.key == "junk" then
        if not P.merchantOpen or P.bankOpen or not MerchantFrame or not MerchantFrame:IsShown()
            or not C_PlayerInteractionManager.IsInteractingWithNpcOfType(Enum.PlayerInteractionType.Merchant)
            or MerchantFrame.selectedTab ~= 1 or InRepairMode() then return end
    elseif row.key == "bank" or row.key == "recipes" then
        if not P.bankOpen or P.merchantOpen or not BankFrame or not BankFrame:IsShown()
            or BankFrame:GetActiveBankType() ~= Enum.BankType.Character
            or not C_Bank.CanUseBank(Enum.BankType.Character) then return end
    else
        return
    end
    if InCombatLockdown() or SpellIsTargeting() or GetCursorInfo() then return end
    if row.key=="recipes" then return "Bank recipes" end
    return row.key == "junk" and "Sell junk" or "Stash reagents"
end

local function eligible(stack, sell)
    local bag,slot = stack.bag,stack.slot
    local info = C_Container.GetContainerItemInfo(bag,slot)
    return info and info.itemID == stack.id and info.stackCount == stack.count
        and P.townSlotAllowed(bag,slot,info,sell)
end

function P.runTownAction(row, db)
    if not P.townAction(row,db) then return false end
    local slots = {}
    local model = P.checklist(P.scan(db.enabled.allConsumables,slots,db),db)
    local remaining
    for _,live in ipairs(model[1]) do
        if live.key == row.key and not live.ok then remaining = live.townItems; break end
    end
    if not remaining then return false end

    -- Intersect the displayed quantities with a fresh scan. Skip a stack
    -- that would touch a reserve rather than splitting or using the cursor.
    local sell = row.key == "junk"
    local bankType
    if not sell then bankType = Enum.BankType.Character end
    local sent = false
    for _,stack in ipairs(slots) do
        local id = stack.id
        local limit = math.min(row.townItems[id] or 0,remaining[id] or 0)
        if stack.count > 0 and stack.count <= limit and not db.ignored[id]
            and not (db.snoozes and db.snoozes["keep:"..id]) and eligible(stack,sell) then
            if not P.townAction(row,db) then break end
            if not pcall(C_Container.UseContainerItem,stack.bag,stack.slot,nil,bankType,false) then break end
            remaining[id] = limit-stack.count
            sent = true
        end
    end
    -- The API has no result. Only BAG_UPDATE_DELAYED can confirm completion.
    return sent
end
