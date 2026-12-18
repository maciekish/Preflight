local _, P = ...
-- Never use the account bank, even when its tabs share the same frame.
local L = P.L

local function personalBank()
    return P.bankOpen and not P.merchantOpen and BankFrame and BankFrame:IsShown()
        and BankFrame:GetActiveBankType()==Enum.BankType.Character
        and C_Bank.CanUseBank(Enum.BankType.Character)
end

-- Forever 1.60.1 ItemSparse.ContainerSlots. Never infer capacity from
-- stack size or equip a new bind-on-equip item for the player.
local capacities = {
    [2101]=6,[2102]=6,[5439]=8,[5441]=8,[7278]=8,[7279]=8,
    [3573]=10,[3574]=10,[11362]=10,[11363]=10,[3604]=12,[3605]=12,
    [7371]=14,[7372]=14,[274926]=14,[8217]=16,[8218]=16,[19319]=16,[19320]=16,[18714]=18,
}
-- Ordinary arrows and bullets only. Never withdraw special quest, PvP
-- or raid ammunition just because it has a higher item level.
local rounds = {
    [2512]=true,[2515]=true,[3030]=true,[10579]=true,[11285]=true,[18042]=true,
    [2516]=true,[8067]=true,[2519]=true,[8068]=true,[3033]=true,[8069]=true,
    [10512]=true,[11284]=true,[10513]=true,[15997]=true,
}
local swapped

local function characterTab(id)
    return id and id>=Enum.BagIndex.CharacterBankTab_1 and id<=Enum.BagIndex.CharacterBankTab_9
end

local function available(tab,slot,info)
    if not info or info.isLocked or info.hasLoot then return end
    local quest = C_Container.GetContainerItemQuestInfo(tab,slot)
    if not quest or quest.isQuestItem or quest.questID or quest.isActive then return end
    local loc = ItemLocation:CreateFromBagAndSlot(tab,slot)
    if not C_Item.CanBeRefunded or not C_Item.CanBeRefunded(loc) then return C_Item.GetItemGUID(loc) end
end

local function bankStock(s,db,bag,space)
    local best
    for _,tab in ipairs(C_Bank.FetchPurchasedBankTabData(Enum.BankType.Character) or {}) do
        local b = tab.ID
        if characterTab(b) then
            for i=1,C_Container.GetContainerNumSlots(b) do
                local info = C_Container.GetContainerItemInfo(b,i)
                local id = info and info.itemID
                if (bag and capacities[id] or not bag and rounds[id] and (not space or space[id])) and not db.ignored[id]
                    and not (db.snoozes and db.snoozes["keep:"..id]) then
                    local guid = available(b,i,info)
                    local name,_,_,level,required,_,_,stack,_,_,_,class,sub,bind = C_Item.GetItemInfo(id)
                    if not name then
                        P.loadingNames[id] = true
                        return nil,true
                    end
                    if guid and class==(bag and 11 or 6) and sub==s.ammo and required<=s.level
                        and (bind==0 or info.isBound) and (id~=18714 or s.class=="HUNTER") then
                        local grade = bag and capacities[id] or level
                        if not best or grade>best.grade then
                            best={id=id,name=name,grade=grade,stack=stack,sources={}}
                        end
                        if best.id==id then
                            table.insert(best.sources,{tab=b,slot=i,guid=guid,count=info.stackCount})
                        end
                    end
                end
            end
        end
    end
    return best
end

-- Quote each source at most once: a split can lock its remainder until
-- BAG_UPDATE. Put ammunition in the actual equipped bag, not the backpack.
local function refillPlan(bag,stock,need)
    local free,targets = {},{}
    for i=1,C_Container.GetContainerNumSlots(bag.bag) do
        local info = C_Container.GetContainerItemInfo(bag.bag,i)
        if not info then
            free[#free+1]={slot=i,count=0}
        elseif info.itemID==stock.id and info.stackCount<stock.stack and available(bag.bag,i,info) then
            targets[#targets+1]={slot=i,count=info.stackCount}
        end
    end
    for _,t in ipairs(free) do targets[#targets+1]=t end
    local plan={bag=bag,id=stock.id,name=stock.name,amount=0,moves={}}
    for i,src in ipairs(stock.sources) do
        local t=targets[i]
        if not t or need<=0 then break end
        local n=math.min(need,src.count,stock.stack-t.count)
        plan.moves[i]={source=src,target=t,amount=n}
        plan.amount,need=plan.amount+n,need-n
    end
    if plan.amount>0 then return plan end
end

-- Inventory changes only on explicit clicks. The session marker keeps the
-- final refill available after a swap even with the ammo reminder disabled.
function P.planAmmo(s,db,wrong,ammo,loose,leftovers)
    if not personalBank() or not C_Container.GetContainerItemQuestInfo then return end
    if leftovers then
        if wrong.on and wrong.bankBag and not wrong.townItems and not s.ammoBag then
            local match,waiting = bankStock(s,db,true)
            if waiting then wrong.bankBag=nil else wrong.exchange=match end
        end
        return
    end
    local bag=s.ammoBag
    if not bag then return end
    local loc=ItemLocation:CreateFromEquipmentSlot(bag.slot)
    local guid=C_Item.GetItemGUID(loc)
    if not guid or C_Item.IsLocked(loc) then return end
    local recent=swapped and swapped.session==P.interaction and swapped.guid==guid and swapped.slot==bag.slot
    local row = ammo.on and (not ammo.ok or ammo.topUp) and ammo or recent and wrong.on and wrong
    if not row then return end
    local goal=ammo.warn and ammo.goal or loose.on and loose.goal or s.slots*(s.ammoStack>0 and s.ammoStack or 200)
    if goal<=s.rounds then return end
    local space
    if C_Container.GetContainerNumFreeSlots(bag.bag)==0 then
        space={}
        for i=1,C_Container.GetContainerNumSlots(bag.bag) do
            local info=C_Container.GetContainerItemInfo(bag.bag,i)
            local held=info and s.items[info.itemID]
            if held and info.stackCount<held.stack and available(bag.bag,i,info) then space[info.itemID]=true end
        end
    end
    local stock=bankStock(s,db,false,space)
    if stock then
        bag.guid=guid
        row.refill=refillPlan(bag,stock,goal-s.rounds)
        if row.refill then row.hint=L("Load %d × %s",row.refill.amount,row.refill.name) end
    end
end

-- UseContainerItem changes meaning with the current interaction. The opening
-- event alone is never authority to right-click a slot, even on confirmation.
function P.townAction(row, db)
    if not row or not row.on or row.snooze or (row.ok and not (row.topUp and row.refill))
        or not (row.townItems or row.bankBag or row.refill) or db.enabled[row.key] == false then return end
    if not C_Container or not C_Container.GetContainerItemQuestInfo then return end
    if row.key == "junk" or row.key == "unusable" then
        if not P.merchantOpen or P.bankOpen or not MerchantFrame or not MerchantFrame:IsShown()
            or not C_PlayerInteractionManager.IsInteractingWithNpcOfType(Enum.PlayerInteractionType.Merchant)
            or MerchantFrame.selectedTab ~= 1 or InRepairMode() then return end
    elseif row.key == "bank" or row.key == "recipes" or row.key == "wrongAmmo" or row.refill then
        if not personalBank() then return end
    else
        return
    end
    if InCombatLockdown() or SpellIsTargeting() or GetCursorInfo() then return end
    if row.key=="wrongAmmo" or row.refill then
        if P.currentAmmo()~=row.restockState.ammo then return end
        if row.refill then return "Load ammo from bank" end
    end
    if row.key=="recipes" then return "Bank recipes" end
    if row.key=="unusable" then return "Sell unusable gear" end
    if row.key=="wrongAmmo" then return "Stash wrong ammo and bags" end
    return row.key == "junk" and "Sell junk" or "Stash reagents"
end

local function eligible(stack, sell, white)
    local bag,slot = stack.bag,stack.slot
    local info = C_Container.GetContainerItemInfo(bag,slot)
    if not info or info.itemID~=stack.id or info.stackCount~=stack.count then return false end
    local allowed,guid = P.townSlotAllowed(bag,slot,info,sell,white)
    return allowed and (not white or guid==stack.guid)
end

-- Only place an empty equipped bag into a vacant personal-bank cell. Do
-- not schedule an unequip after BAG_UPDATE: that needs a new player click.
local function emptyBag(bag)
    local n = C_Container.GetContainerNumSlots(bag.bag)
    if n==0 or C_Container.GetContainerNumFreeSlots(bag.bag)~=n then return false end
    for i=1,n do
        if C_Container.GetContainerItemInfo(bag.bag,i) then return false end
    end
    return true
end

local function stashBag(bag)
    if not emptyBag(bag) then return false end
    for _,tab in ipairs(C_Bank.FetchPurchasedBankTabData(Enum.BankType.Character) or {}) do
        local b = tab.ID
        if characterTab(b) then
            local free = C_Container.GetContainerFreeSlots(b)
            local slot = free and free[1]
            if slot and not C_Container.GetContainerItemInfo(b,slot) then
                if GetCursorInfo() or InCombatLockdown() or not personalBank() then return false end
                local picked = pcall(PickupBagFromSlot,bag.slot)
                local kind,id = GetCursorInfo()
                if not picked or kind~="item" or id~=bag.id then return false end
                local placed = personalBank() and not InCombatLockdown() and not C_Container.GetContainerItemInfo(b,slot)
                    and pcall(C_Container.PickupContainerItem,b,slot)
                kind,id = GetCursorInfo()
                -- A rejected drop leaves our bag on the cursor. Return only
                -- that pickup; never clear an unrelated cursor operation.
                if kind=="item" and id==bag.id then ClearCursor() end
                return placed and not kind
            end
        end
    end
    return false
end

local function sameSource(a,b)
    return a.tab==b.tab and a.slot==b.slot and a.count==b.count and a.guid==b.guid
end

local function pickup(src,id,n)
    local info=C_Container.GetContainerItemInfo(src.tab,src.slot)
    if not info or info.itemID~=id or info.stackCount~=src.count
        or available(src.tab,src.slot,info)~=src.guid then return false end
    local ok
    if n<src.count then ok=pcall(C_Container.SplitContainerItem,src.tab,src.slot,n)
    else ok=pcall(C_Container.PickupContainerItem,src.tab,src.slot) end
    local kind,held=GetCursorInfo()
    return ok and kind=="item" and held==id
end

local function dropped(id)
    local kind,held=GetCursorInfo()
    if kind=="item" and held==id then ClearCursor() end
    return not kind
end

local function exchangeBag(row,live)
    local old,match=live.bankBag,live.exchange
    if not match or old.guid~=row.bankBag.guid or old.slot~=row.bankBag.slot
        or not emptyBag(old) or row.exchange.id~=match.id then return false end
    local src=match.sources[1]
    if not sameSource(src,row.exchange.sources[1]) or not pickup(src,match.id,1) then return false end
    local put=personalBank() and not InCombatLockdown() and pcall(PutItemInBag,old.slot)
    local kind,id=GetCursorInfo()
    -- Some clients exchange directly. If the displaced bag is still on
    -- the cursor, the only valid drop is the now-empty original bank cell.
    if put and kind=="item" and id==old.id and personalBank() and not InCombatLockdown()
        and not C_Container.GetContainerItemInfo(src.tab,src.slot) then
        pcall(C_Container.PickupContainerItem,src.tab,src.slot)
    end
    if not dropped(match.id) or not put then return false end
    swapped={session=P.interaction,slot=old.slot,guid=src.guid}
    return true
end

local function loadAmmo(row,plan,db)
    local quote=row.refill
    if not plan or plan.id~=quote.id or plan.bag.guid~=quote.bag.guid
        or plan.bag.slot~=quote.bag.slot or plan.amount~=quote.amount or #plan.moves~=#quote.moves then return false end
    for i,m in ipairs(plan.moves) do
        local prev=quote.moves[i]
        if not sameSource(m.source,prev.source) or prev.amount~=m.amount
            or prev.target.slot~=m.target.slot or prev.target.count~=m.target.count then return false end
    end
    local sent=false
    for _,m in ipairs(plan.moves) do
        local bag,i=plan.bag.bag,m.target.slot
        local info=C_Container.GetContainerItemInfo(bag,i)
        if not P.townAction(row,db) or C_Item.GetItemGUID(ItemLocation:CreateFromEquipmentSlot(plan.bag.slot))~=plan.bag.guid
            or (info and (info.itemID~=plan.id or info.isLocked)) or (info and info.stackCount or 0)~=m.target.count
            or not pickup(m.source,plan.id,m.amount) then break end
        local placed=personalBank() and not InCombatLockdown() and pcall(C_Container.PickupContainerItem,bag,i)
        if not dropped(plan.id) or not placed then break end
        sent=true
    end
    return sent
end

function P.runTownAction(row, db)
    if not P.townAction(row,db) then return false end
    local slots = {}
    local model = P.checklist(P.scan(db.enabled.allConsumables,slots,db),db)
    local remaining,bag,prices
    for _,live in ipairs(model[1]) do
        if live.key == row.key and (not live.ok or (live.refill and live.topUp)) and not live.snooze then
            if not P.townAction(row,db) then return false end
            if row.refill then return loadAmmo(row,live.refill,db) end
            if row.exchange then return exchangeBag(row,live) end
            if live.exchange or live.refill then return false end
            remaining,bag,prices = live.townItems,live.bankBag,live.saleGuids
            break
        end
    end
    local sent = false
    if row.bankBag and bag and row.bankBag.guid==bag.guid and row.bankBag.slot==bag.slot then
        if not P.townAction(row,db) then return false end
        sent = stashBag(bag)
    end
    if not remaining or not row.townItems then return sent end

    -- Intersect the displayed quantities with a fresh scan. Skip a stack
    -- that would touch a reserve rather than splitting or using the cursor.
    local white = row.key=="unusable"
    local sell = row.key=="junk" or white
    local bankType
    if not sell then bankType = Enum.BankType.Character end
    for _,stack in ipairs(slots) do
        local id = stack.id
        local limit = math.min(row.townItems[id] or 0,remaining[id] or 0)
        if stack.count > 0 and stack.count <= limit and not db.ignored[id]
            and not (db.snoozes and db.snoozes["keep:"..id])
            and (not white or (prices and prices[stack.guid] and row.saleGuids and row.saleGuids[stack.guid]==prices[stack.guid]))
            and eligible(stack,sell,white) then
            if not P.townAction(row,db) then break end
            if not pcall(C_Container.UseContainerItem,stack.bag,stack.slot,nil,bankType,false) then break end
            remaining[id] = limit-stack.count
            sent = true
        end
    end
    -- The API has no result. Only BAG_UPDATE_DELAYED can confirm completion.
    return sent
end
