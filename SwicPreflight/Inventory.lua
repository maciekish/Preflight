local _, P = ...
local L = P.L

-- CanPetEatItem needs a live hunter pet. Save confirmed IDs, never counts:
-- spending or restocking the same food must still update the checklist.
local function pet(s,db)
    local last = db and db.lastPet
    local _, hunterPet = HasPetUI()
    if hunterPet and UnitExists("pet") then
        local diet = C_PetInfo.GetPetFoodTypes()
        local guid = UnitGUID and UnitGUID("pet")
        if diet and #diet>0 then
            local text, level = table.concat(diet,", "), UnitLevel("pet")
            if not last or last.diet~=text or (guid and guid~=last.guid)
                or (level>0 and last.level~=level) then
                last = {diet=text,guid=guid,level=level,foods={}}
                if db then db.lastPet = last end
            end
            s.livePet = true
        elseif last and guid and last.guid and guid~=last.guid then
            -- The replacement pet's data has not arrived. Don't feed it on
            -- the previous pet's authority, or discard the saved diet yet.
            return
        end
    end
    if last then s.diet, s.petFoods = last.diet, last.foods end
end

-- Forever can return the expansion-specific skill line instead of its parent.
local parentSkill = {
    [2937]=171, [2938]=164, [2939]=185, [2940]=333, [2941]=202, [2942]=129,
    [2943]=356, [2944]=182, [2945]=165, [2946]=186, [2947]=393, [2948]=197,
}
local poleRank = {[6365]=10,[6367]=100,[19022]=100,[19970]=300,[285094]=50}

-- ItemRecipeSubclass 1–9. Forever 1.60.1 ItemSparse.RequiredSkill
-- differs from the subclass on these plans and six gathering books.
local recipeSkills = {165,197,202,164,185,171,129,333,356}
local recipeOverrides = {
    [215149]=197,[215153]=202,[215368]=197,[215429]=202,[215431]=202,[215432]=202,
    [239150]=197,[273097]=186,[273098]=393,[273106]=182,[273109]=393,[273120]=182,
    [273122]=186,[275586]=165,[275587]=165,[275598]=164,[275599]=164,[275600]=164,
    [275601]=164,[275602]=164,[275603]=164,
}

local function professions()
    local result = {}
    -- The first profession slot can be empty, even with Fishing learned.
    for _, index in pairs({GetProfessions()}) do
        local _, _, rank, _, _, _, id = GetProfessionInfo(index)
        if id then
            local info = C_TradeSkillUI.GetProfessionInfoBySkillLineID(id)
            if info and info.skillLevel and info.skillLevel > 0 then rank = info.skillLevel end
            if rank and rank > 0 then result[parentSkill[id] or id] = rank end
        end
    end
    return result
end

local function projectile(id)
    if not id then return end
    local _, _, _, _, _, class, sub = C_Item.GetItemInfoInstant(id)
    if class ~= 2 then return end
    if sub == 2 or sub == 18 then return 2 end -- bow / crossbow
    if sub == 3 then return 3 end              -- gun
end

function P.currentAmmo()
    local slot = C_PaperDollInfo.GetInventorySlotInfo("RangedSlot")
    return projectile(slot and GetInventoryItemID("player",slot))
end

-- Repair All covers each damaged instance, including spare gear. Never
-- confuse a partial sum with a full estimate or count a banked item.
local function damage(s,id,slot,now,max,bag)
    if not s.wear or not now or not max or now>=max then return end
    s.wear[#s.wear+1] = id..":"..now..":"..max
    s.damagePoints = s.damagePoints + (max-now)
    if not s.estimate then return end
    local tip
    if bag then
        if C_TooltipInfo.GetBagItem then tip=C_TooltipInfo.GetBagItem(bag,slot) end
    elseif C_TooltipInfo.GetInventoryItem then
        tip=C_TooltipInfo.GetInventoryItem("player",slot)
    end
    local cost=tip and tip.repairCost
    if (issecretvalue and issecretvalue(cost)) or type(cost)~="number" or cost<=0 then
        s.estimate=nil
    else
        s.estimate=s.estimate+cost
    end
end

local function equipped(s)
    for slot=1,18 do
        local id = GetInventoryItemID("player", slot)
        if id then
            s.worn[id] = true
            local _, _, _, _, _, class, sub = C_Item.GetItemInfoInstant(id)
            if class == 2 and sub == 20 then s.poles[#s.poles+1] = id end
            local now, max = GetInventoryItemDurability(slot)
            if now and max and max > 0 then
                damage(s,id,slot,now,max)
                s.condition = math.min(s.condition, math.floor(100 * now / max))
            end
        end
    end
    s.ammo = P.currentAmmo()
end

-- Forever 1.60.1 places these ready-to-eat meals and drinks in Other
-- or Miscellaneous instead of Consumable / Food & Drink (0 / 5).
local otherMeals = {
    [5845]=true, [6458]=true, [11950]=true, [13813]=true, [17405]=true,
    [19318]=true, [19997]=true, [20388]=true, [20389]=true, [20390]=true,
    [21241]=true, [23161]=true, [23175]=true, [23176]=true, [206177]=true,
    [232436]=true, [232438]=true, [238637]=true, [238639]=true, [240945]=true,
    [251917]=true, [275893]=true,
}

-- A starter can lose its bag quest marker after acceptance. Check its
-- localized item labels once per scan, independently of individual stacks.
local function questLabel(id)
    if not C_TooltipInfo or not C_TooltipInfo.GetItemByID then return false end
    local tip = C_TooltipInfo.GetItemByID(id)
    for _,line in ipairs(tip and tip.lines or {}) do
        local text = line.leftText
        if (not issecretvalue or not issecretvalue(text)) and type(text)=="string"
            and (text==ITEM_BIND_QUEST or text==ITEM_STARTS_QUEST) then return true end
    end
    return false
end

-- Forever 1.60.1 SkillRaceClassInfo: union of all training levels for
-- each proficiency. Missing classes or subclasses are NOT evidence to sell.
local classBit = {WARRIOR=1,PALADIN=2,HUNTER=4,ROGUE=8,PRIEST=16,SHAMAN=64,MAGE=128,WARLOCK=256,DRUID=1024}
local weaponUsers = {
    [0]=79, [1]=71, [2]=13, [3]=13,       -- axes, bows, guns
    [4]=1115, [5]=1091, [6]=1031,          -- maces, polearms
    [7]=399, [8]=7, [10]=1493,             -- swords, staves
    [13]=1101, [15]=1501, [16]=13, [18]=13, [19]=400, -- fists, daggers, thrown, crossbows, wands
}
local armorUsers = {[2]=1103,[3]=71,[4]=3,[6]=67} -- leather, mail, plate, shields
-- Tools that have a regular weapon subclass rather than Miscellaneous.
local tools = {[6206]=true,[269716]=true,[285280]=true,[285281]=true}
local function incompatible(token,class,sub)
    local users = class==2 and weaponUsers or class==4 and armorUsers
    local mask,bit = users and users[sub],classBit[token]
    return mask and bit and math.floor(mask/bit)%2==0
end

local function readItem(s, id, allConsumables)
    local name, _, quality, _, required, _, _, stack, equip, _, price, class, sub, bind, _, _, reagent =
        C_Item.GetItemInfo(id)
    if not name then
        s.pending[id] = true
        return
    end
    local usable = required <= s.level
    local drink,meal,conjured = P.provisionTiers(id,class)
    local possible = not drink and quality>0 and
        (class==0 and sub==5 or class==7 and sub==8 or otherMeals[id])
    if s.livePet and quality>0 and class~=12 then
        -- Keep negative observations only for plausible food, not every
        -- piece of gear the character has ever looted.
        local accepted = C_PetInfo.CanPetEatItem(id)
        if accepted or possible then s.petFoods[id] = accepted end
    end
    -- The client flag describes crafting only. Bank known spell components
    -- for other classes, but keep our own even when also used in crafting.
    local users = P.spellReagents[id]
    if users then reagent = s.class and not users[s.class] and class ~= 12 end
    local crate = P.waylaid[id]
    if crate then
        s.crates = s.crates or {}
        s.crates[#s.crates+1] = id
        reagent = true
    end
    local supply = (allConsumables and class == 0) or (not reagent and ((class == 0 and sub == 5) or otherMeals[id]))
    -- Projectile and quiver subclasses both use 2 for arrows and 3 for shot.
    local mismatch = s.ammo and (sub==2 or sub==3) and sub~=s.ammo and (class==6 or class==11)
    local item = {
        name=name, count=0, stack=stack, reagent=not mismatch and class~=9 and reagent,
        crate=crate~=nil, canFill=crate and usable,
        junk=not mismatch and not crate and class~=9 and not users and quality == 0 and price > 0, price=price,
        unusable=quality==1 and incompatible(s.class,class,sub) and price>0 and not reagent
            and equip and equip~="" and equip~="INVTYPE_CLOAK" and equip~="INVTYPE_BODY" and equip~="INVTYPE_TABARD"
            and not s.worn[id] and not tools[id] and bind~=4 and not questLabel(id)
            and not C_Item.IsCosmeticItem(id) and not (C_Item.GetItemSpell and C_Item.GetItemSpell(id)),
        recipeSkill=class==9 and (recipeOverrides[id] or recipeSkills[sub]),
        recipeLevel=class==9 and not usable and required,
        gear=s.disenchant and quality >= 2 and quality <= 4 and (class == 2 or class == 4)
            and stack == 1 and equip ~= "" and equip ~= "INVTYPE_BODY" and equip ~= "INVTYPE_TABARD",
        ammo=usable and class == 6 and sub == s.ammo,
        -- Type and level are separate: a high-level arrow is still an arrow.
        wrongAmmo=mismatch and class==6, wrongBag=mismatch and class==11,
        drinkTier=usable and drink,
        water=usable and ((drink or 0) >= s.tier or (conjured and s.class~="MAGE")),
        meal=usable and s.mageFood and (meal or 0) >= s.mageFood.tier,
        supply=not crate and supply and bind ~= 4 and not questLabel(id), -- ItemBind.Quest
        uncertainFood=s.petFoods and possible and s.petFoods[id]==nil,
        edible=s.petFoods and quality>0 and class~=12 and s.petFoods[id],
    }
    if class == 2 and sub == 20 and usable and not s.worn[id] and (s.skills[356] or 0) >= (poleRank[id] or 1) then
        s.poles[#s.poles+1] = id
    end
    s.items[id] = item
    return item
end

local function questItem(bag,slot)
    local quest = C_Container.GetContainerItemQuestInfo(bag,slot)
    return not quest or quest.isQuestItem or quest.questID or quest.isActive
end

-- The preview and last-moment click validation use the same physical slot rules.
function P.townSlotAllowed(bag,slot,info,sell,white)
    if info.isLocked or info.hasLoot or questItem(bag,slot) then return false end
    if sell then
        if info.quality ~= (white and 1 or 0) or info.hasNoValue then return false end
        local guid
        if white then
            local enchant = info.hyperlink and info.hyperlink:match("item:%d+:(%d*):")
            if not enchant or (enchant~="" and enchant~="0") then return false end
            local loc = ItemLocation:CreateFromBagAndSlot(bag,slot)
            if C_Item.CanBeRefunded(loc) then return false end
            guid = C_Item.GetItemGUID(loc)
            if not guid then return false end
        end
        if bag == 0 then return not C_Container.GetBackpackSellJunkDisabled(),guid end
        return not C_Container.GetBagSlotFlag(bag,Enum.BagSlotFlags.ExcludeJunkSell),guid
    end
    local location = ItemLocation:CreateFromBagAndSlot(bag,slot)
    return C_Bank.IsItemAllowedInBankType(Enum.BankType.Character,location)
end

-- Compare the client's own localized tooltip text, not the addon's language.
-- German, for example, uses numbered placeholders (%1$s and %2$d).
local function rankPattern(template)
    local pattern = (template or ""):gsub("%%[12]%$","%%")
        :gsub("([%(%)%.%+%-%*%?%[%]%^%$])","%%%1"):gsub("%%s",".-"):gsub("%%d","(%%d+)")
    return "^"..pattern.."$"
end
local skillPattern = rankPattern(ITEM_DISENCHANT_MIN_SKILL)
local recipePattern = rankPattern(ITEM_MIN_SKILL)

local function recipeAdvice(s,bag,slot,info,item)
    -- Locks prevent the actual move, not the advice or an existing snooze.
    if info.hasLoot or questItem(bag,slot) then return end
    local tip = C_TooltipInfo.GetBagItem(bag,slot)
    if not tip or not tip.lines or not tip.lines[1] then
        s.pending[info.itemID]=true
        return
    end
    local rank = s.skills[item.recipeSkill]
    local required,skill,known,blocked
    for _,line in ipairs(tip.lines) do
        -- A crafted item's nested tooltip has its own, unrelated requirements.
        if line.type==Enum.TooltipDataLineType.NestedBlock then break end
        local text = line.leftText
        if issecretvalue and issecretvalue(text) then return end
        if type(text)=="string" then
            if text==ITEM_SPELL_KNOWN then known=true end
            local n = tonumber(text:match(recipePattern))
            if n and not required then required,skill=n,text end
        end
        local color = line.leftColor
        if line.type==Enum.TooltipDataLineType.UsageRequirement and color and color.r>.8 and color.g<.4 then
            blocked = true
            if line.requirementType==Enum.TooltipDataUsageRequirementType.NotAlreadyKnown then known=true end
        end
    end
    if not required then return end
    if not rank or known then
        local vendor = not info.hasNoValue and item.price>0
        if not info.isBound then return vendor and "Sell or auction" or "Auction" end
        if vendor then return "Sell to vendor" end
    elseif rank<required then
        return "Bank for later",skill
    elseif item.recipeLevel then
        return "Bank for later",ITEM_MIN_LEVEL:format(item.recipeLevel)
    elseif not blocked and C_Item.IsUsableItem(info.itemID) then
        return "Learn"
    end
end

local function disenchantable(bag,slot,info,rank)
    if not info.isBound or info.isLocked or info.hasLoot or questItem(bag,slot)
        or C_Item.IsCosmeticItem(info.itemID)
        or C_Item.CanBeRefunded(ItemLocation:CreateFromBagAndSlot(bag,slot)) then return false end
    local tip = C_TooltipInfo.GetBagItem(bag,slot)
    local bound,allowed = false,false
    for _,line in ipairs(tip and tip.lines or {}) do
        local text = line.leftText
        if (not issecretvalue or not issecretvalue(text)) and type(text) == "string" then
            if text == ITEM_DISENCHANT_NOT_DISENCHANTABLE then return false end
            if text == ITEM_SOULBOUND then bound = true end
            if text == ITEM_DISENCHANT_ANY_SKILL then allowed = true end
            local required = tonumber(text:match(skillPattern))
            if required then
                if required > rank then return false end
                allowed = true
            end
        end
    end
    return bound and allowed
end

local function savedGear()
    local saved = {}
    if C_EquipmentSet and C_EquipmentSet.CanUseEquipmentSets and C_EquipmentSet.CanUseEquipmentSets() then
        for _,set in ipairs(C_EquipmentSet.GetEquipmentSetIDs()) do
            for _,id in pairs(C_EquipmentSet.GetItemIDs(set) or {}) do saved[id] = true end
        end
    end
    return saved
end

local function countSupplySlot(s, item, info, bag, slot)
    if C_Container.GetContainerItemQuestInfo and questItem(bag,slot) then return end
    item.supplySlots = (item.supplySlots or 0) + 1
    item.supplyCount = (item.supplyCount or 0) + info.stackCount
    s.supplySlots = s.supplySlots + 1
    local cap, n = item.stack, info.stackCount
    if info.isLocked or cap <= 1 or n <= 0 or n >= cap then return end
    -- One stack's worth of unused capacity frees one slot. Never mix
    -- different items or bound and unbound copies of the same item.
    local key = info.isBound and "boundRoom" or "room"
    local room = (item[key] or 0) + cap - n
    if room >= cap then
        s.mergeableSlots = s.mergeableSlots + 1
        room = room - cap
    end
    item[key] = room
end

local function ammoBag(bag, family)
    if bag == 0 then return end
    local kind = family==1 and 2 or family==2 and 3 or nil
    local slot = C_Container.ContainerIDToInventoryID(bag)
    local id = slot and GetInventoryItemID("player", slot)
    if not id then return kind end
    local _, _, _, _, _, class, sub = C_Item.GetItemInfoInstant(id)
    if class==11 and (sub==2 or sub==3) and (not kind or kind==sub) then
        return sub,id,slot
    end
    return kind
end

-- Keep one generation of leftovers. Snapshot by item, not slot: splitting
-- stacks is harmless, and buying weaker water cannot replenish the allowance.
local function countWater(s,db,level,uncached)
    local last = db and db.waterStock
    local credit
    if last then
        if s.tier > last.tier then credit = last.current
        elseif s.tier == last.tier then credit = last.left end
    end
    local stock = {tier=s.tier,trained=s.mageWater~=nil,current={},left={}}
    for id,item in pairs(s.items) do
        if item.water then
            s.drinks = s.drinks + item.count
            if item.drinkTier==s.tier then stock.current[id]=item.count end
        elseif item.drinkTier and credit and credit[id] then
            stock.left[id] = math.min(item.count,credit[id])
            s.drinks = s.drinks + stock.left[id]
            item.water = true
        end
    end
    if not db or s.class=="WARRIOR" or s.class=="ROGUE" or level<1
        or C_Container.GetContainerNumSlots(0)==0 then return end
    -- A spellbook still loading at login can report a lower rank or
    -- fall back to the innkeeper's tier. Neither is a real upgrade.
    if last and last.trained and (not s.mageWater or s.tier<last.tier) then return end
    -- Bag IDs and quantities are available before item descriptions.
    -- Preserve only those stacks, without declaring them usable yet.
    for id,n in pairs(uncached) do
        if credit and credit[id] then
            stock.left[id] = math.min(n,credit[id])
        elseif P.provisionTiers(id)==s.tier or (last and last.tier==s.tier and last.current[id]) then
            stock.current[id] = n
        end
    end
    db.waterStock = stock
end

function P.scan(allConsumables, townSlots, db)
    local _, class = UnitClass("player")
    local level,uncached = UnitLevel("player"),{}
    local s = {
        class=class, level=math.max(1, level), skills=professions(),
        condition=100, free=0, generalSlots=0, drinks=0, rounds=0, ammoStack=0, slots=0,
        supplySlots=0, mergeableSlots=0,
        items={}, worn={}, pending={}, poles={},
    }
    if class == "HUNTER" then pet(s,db) end
    s.tier, s.water = P.waterTarget(s.level)
    if class=="MAGE" then P.mageSupplies(s) end
    if not townSlots and (not db or db.enabled.repair~=false) then
        s.wear={}
        s.damagePoints=0
        s.estimate=C_TooltipInfo and C_Container.GetContainerItemDurability and 0 or nil
    end
    equipped(s)
    s.disenchant = not townSlots and s.skills[333] and C_SpellBook.IsSpellKnown(13262)
    local saved = s.disenchant and savedGear()

    -- Stop before bank tab 1, even while the bank is open. The ammo slot
    -- mirrors carried stacks and must never be counted a second time.
    for bag=0,Enum.BagIndex.ReagentBag do
        local slots = C_Container.GetContainerNumSlots(bag)
        if slots > 0 then
            local free, family = C_Container.GetContainerNumFreeSlots(bag)
            local kind,bagID,inv = ammoBag(bag, family)
            if bagID then s.worn[bagID] = true end
            local matches = kind and kind == s.ammo
            if matches then s.slots = s.slots + slots end
            if matches and bagID and P.bankOpen and not s.ammoBag then
                s.ammoBag = {id=bagID,bag=bag,slot=inv}
            end
            if bagID and s.ammo and not matches and bag<Enum.BagIndex.ReagentBag then
                -- Equipped bags aren't loose items. Never add them to stack
                -- counts, or right-click a packed copy to remove a worn one.
                local worn = {id=bagID,bag=bag,slot=inv,name=P.itemName(bagID),empty=free==slots}
                if P.bankOpen and worn.empty and not P.merchantOpen then
                    local loc = ItemLocation:CreateFromEquipmentSlot(inv)
                    if not C_Item.IsLocked(loc) and C_Bank.IsItemAllowedInBankType(Enum.BankType.Character,loc) then
                        worn.guid = C_Item.GetItemGUID(loc)
                    end
                end
                s.wrongBags = s.wrongBags or {}
                s.wrongBags[#s.wrongBags+1] = worn
            end
            if not kind and (family or 0) == 0 and bag ~= Enum.BagIndex.ReagentBag then
                s.generalSlots = s.generalSlots + slots
                s.free = s.free + free
            end
            for slot=1,slots do
                local info = C_Container.GetContainerItemInfo(bag, slot)
                if info then
                    local id, n = info.itemID, info.stackCount
                    if s.wear and C_Container.GetContainerItemDurability then
                        local now,max=C_Container.GetContainerItemDurability(bag,slot)
                        damage(s,id,slot,now,max,bag)
                    end
                    if id == 211527 then s.sleepingBag = true end
                    local item = s.items[id] or readItem(s, id, allConsumables ~= false)
                    if not item then
                        uncached[id] = (uncached[id] or 0) + n
                    else
                        item.count = item.count + n
                        -- Binding, bonuses and refund eligibility belong to the
                        -- physical instance. Never infer them from another copy.
                        if item.gear and not saved[id] and disenchantable(bag,slot,info,s.skills[333]) then
                            local name = info.itemName or item.name
                            item.disenchant = item.disenchant or {}
                            item.disenchant[name] = (item.disenchant[name] or 0)+1
                        end
                        -- A quest may need any copy. Keep all stacks of this
                        -- spell component out of the reminder and the action.
                        if item.reagent and P.spellReagents[id] and C_Container.GetContainerItemQuestInfo
                            and questItem(bag,slot) then item.reagent = false end
                        if item.recipeSkill and (not db or db.enabled.recipes~=false) then
                            local advice,skill = recipeAdvice(s,bag,slot,info,item)
                            -- If copies disagree (bound or quest), don't
                            -- promise that the same action applies to all of them.
                            if item.count==n then item.recipe,item.skill=advice,skill
                            elseif item.recipe~=advice then item.recipe=nil end
                        end
                        if item.unusable then
                            saved = saved or savedGear()
                            if saved[id] or not C_Container.GetContainerItemQuestInfo then item.unusable=false end
                        end
                        if item.junk or item.unusable or (P.bankOpen and (item.reagent or item.wrongAmmo or item.wrongBag
                            or item.recipe=="Bank for later")) then
                            if C_Container.GetContainerItemQuestInfo then
                                item.eligibleStacks = item.eligibleStacks or {}
                                local allowed,guid = P.townSlotAllowed(bag,slot,info,item.junk or item.unusable,item.unusable)
                                if allowed then
                                    if guid then
                                        item.guids = item.guids or {}
                                        item.guids[guid] = true
                                    end
                                    item.eligibleStacks[#item.eligibleStacks+1] = n
                                    if townSlots then
                                        townSlots[#townSlots+1] = {bag=bag,slot=slot,id=id,count=n,guid=guid}
                                    end
                                end
                            elseif info.hasNoValue then
                                item.junk = false
                            end
                        end
                        if item.supply then countSupplySlot(s, item, info, bag, slot) end
                        if item.meal then s.meals = s.meals + n end
                        if item.ammo then
                            s.rounds = s.rounds + n
                            -- Keep capacity independent of bag order, including mixed grades.
                            s.ammoStack = math.max(s.ammoStack, item.stack)
                        end
                    end
                end
            end
        end
    end
    countWater(s,db,level,uncached)
    -- Compare client counts, not a cached ownership flag: a stale carried
    -- count must not be mistaken for an item in this character's bank.
    -- The bank count may also be available while the bank is closed.
    if not s.sleepingBag and C_Item.GetItemCount then
        local carried = C_Item.GetItemCount(211527, false, false, false, false)
        local withBank = C_Item.GetItemCount(211527, true, false, false, false)
        if carried and carried > 0 then
            -- A count without a physical slot is not a confirmed bank item.
            s.pending[211527] = true
        elseif carried and withBank and withBank > carried then
            s.sleepingBag = true
        end
    end
    if s.wear and #s.wear>0 then
        table.sort(s.wear)
        s.damage=table.concat(s.wear,";")
    end
    P.readTalents(s)
    return s
end

P.loadingNames = {}
function P.itemName(id)
    local name = C_Item.GetItemInfo(id)
    if not name then P.loadingNames[id] = true end
    return name or L("Item #%d", id)
end

function P.parse(text, amount)
    local raw = text:match("^%s*(.-)%s*$")
    local prefix, rest = raw:match("^(%d+)%s*[xX]%s*(.+)$")
    raw = rest or raw
    local id = tonumber(raw:match("|Hitem:(%d+)") or raw:match("^item:(%d+)")
        or raw:match("^%d+$") or raw:match("/item=(%d+)"))
    if not id then
        local name = raw:match("^%[(.-)%]$") or raw
        if name:lower() == "reagent bot" then
            id = 279950
        elseif name ~= "" and not name:find("|", 1, true) then
            id = C_Item.GetItemInfoInstant(name)
        end
    end
    if not id or id < 1 or id > 2147483647 or not C_Item.DoesItemExistByID(id) then
        return nil, L("Use a valid item link, item ID or cached name.")
    end
    local n = tonumber(prefix or amount)
    if not n or n < 1 or n > 99999 or n ~= math.floor(n) then
        return nil, L("Enter a quantity from 1 to 99999.")
    end
    return id, n
end
