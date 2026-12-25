local _, P = ...
local L = P.L
P.scalePercent = SwicUI.scalePercent
function P.searchSettings(groups, text)
    return SwicUI.search(groups, text, L)
end

function P.defaults(db)
    db.scalePercent = P.scalePercent(db.scalePercent)
    db.enabled = db.enabled or {}
    db.targets = db.targets or {}
    db.ranges = db.ranges or {}
    db.pack = db.pack or {}
    db.ignored = db.ignored or {}
    db.collapsed = db.collapsed or {}
    db.checklistCollapsed = db.checklistCollapsed or {}
    -- Beta 6 recorded each damaged copy as itemID:current:maximum.
    local quote=db.repairQuote
    if quote and not quote.points and quote.damage then
        quote.points=0
        for now,max in quote.damage:gmatch("%d+:(%d+):(%d+)") do
            quote.points=quote.points+(tonumber(max)-tonumber(now))
        end
    end
    if db.enabled.camping == nil and (db.enabled.i4470 or db.enabled.i4471) then
        db.enabled.camping = true
    end
    db.targets.camping = db.targets.camping or db.targets.i4470
    -- Beta 1 stored separate rod toggles. An explicit higher-tier choice
    -- wins; defaults were never written. Keep old keys for a safe rollback.
    if db.enabled.rod == nil then
        for i=5,1,-1 do
            local old = db.enabled["rod"..i]
            if old ~= nil then db.enabled.rod = old; break end
        end
    end
    return db
end

local function listItems(items)
    table.sort(items)
    local n = #items
    if n > 10 then
        return table.concat(items, "\n", 1, 10) .. "\n+" .. (n - 10)
    end
    return table.concat(items, "\n")
end

function P.checklist(s, db)
    local checks, custom, ready, todo, keep = {}, {}, {}, {}, {}
    local builds = s.builds
    local build = builds and (builds[db.talentBuild] or builds[s.activeBuild])
    local buildID = build and #builds>1 and build.id or nil
    -- Separate storage makes the entire feature reversible. An untouched
    -- target still follows its original source (gear, spec, or personal list).
    local function range(row,key,goal)
        if not db.enabled.minMax or not goal or goal<1 then return end
        local pair = db.ranges[key] or db.ranges[row.key] or {}
        row.rangeKey = key
        row.goal = pair.goal or goal
        local clamp = row.key=="foodSlots" and math.max or math.min
        row.warn = clamp(pair.warn or row.goal,row.goal)
    end
    local function add(section, key, label, tip, on, goal)
        -- Preserve pre-dual-spec choices as fallbacks. Scope only class
        -- supplies, drinks and food, never town, profession or Pack rows.
        local preference
        if buildID and (section=="Class" or key=="water" or key=="food" or key=="mageFood") then
            preference = "spec:"..buildID..":"..key
        end
        local enabled = db.enabled[preference or key]
        if enabled == nil then enabled = db.enabled[key] end
        if enabled == nil then
            enabled = on
            -- Tool rows only exist once eligible. Record that first unlock;
            -- a saved false is a decision, even after relearning the skill.
            if section == "Tools" and on then db.enabled[key] = true end
        end
        local row = {section=section, key=key, label=label, tip=tip, on=enabled,
                     preference=preference, goal=goal and (db.targets[preference or key] or db.targets[key] or goal)}
        if key~="repair" and key~="loose" then range(row,preference or key,row.goal) end
        row.restockState = s
        local dest = section == "Pack" and custom or checks
        dest[#dest+1] = row
        return row
    end
    local bundled = {}
    local function status(row, ok, value, hint)
        row.ok, row.value, row.hint = ok, value, hint
        if row.on and not bundled[row.key] then
            local dest = ok and ready or todo
            dest[#dest+1] = row
        end
    end
    local function count(row, n)
        local goal = row.goal or 1
        local text = row.goal and (n .. " / " .. goal) or (n >= goal and L("Packed") or L("Missing"))
        local minimum = row.warn or goal
        row.topUp = row.warn and n>=minimum and n<goal
        status(row, n >= minimum, text, n < minimum and L("Pack %d more", goal-n) or nil)
    end
    local function group(section, key, label, ids, tip, optional, goal)
        local row = add(section, key, label, tip, not optional, goal)
        local n = 0
        for _, id in ipairs(ids) do
            if row.on then keep[id] = true end
            n = n + (s.items[id] and s.items[id].count or 0)
            if not goal and s.worn[id] then n = n + 1 end
        end
        count(row, n)
        return row
    end
    local packed = {}
    for _, id in ipairs(db.pack) do packed[id] = true end
    local function item(section, id, amount, purpose, optional, tool)
        -- A personal entry replaces, rather than duplicates, a suggestion.
        if section ~= "Pack" and packed[id] then return end
        local goal
        if not tool then goal = amount end
        local row = group(section, (section == "Pack" and "p" or "i")..id, P.itemName(id), {id}, purpose, optional, goal)
        row.id = id
        row.carried = s.items[id] and s.items[id].count or 0
        return row
    end

    add("Display", "drawer", L("Drawer layout"), L("Keep a compact bar on screen. Expand it to see remaining checks."), true)
    add("Display", "taskIcons", L("Task icons"), L("Show game icons with a green check when complete. Turn off for simple marks."), true)
    add("Display", "minimap", L("Minimap button"), L("Left-click: checklist. Right-click: settings."), true)
    add("Display", "exit", L("Show on leaving rest"), L("Open when the resting Zzz disappears. Waits for combat to end."), true)
    add("Display", "flightMaster", L("Near flight masters"), L("Show missing checks when approaching or talking to a flight master."), true)
    add("Display", "cityExit", L("Near city exits"), L("Show missing checks on the way out of a capital, before leaving rest."), true)
    add("Display", "enter", L("Show on entering rest"), L("Also open in town or when logging in rested."), false)
    add("Display", "campReminders", L("Camp reminders"),
        L("Apply your rest reminders to sleeping bags, campfires and rest in dungeons or raids."), false)
    add("Display", "hide", L("Auto-close when clear"), L("Play the takeoff animation and collapse the checklist when the last task clears."), true)
    add("Display", "partyRoles", L("Auto-assign party roles"),
        L("As leader, assign roles by primary talents on join or promotion. Keep manual changes. Skip ties and Feral."),false)
    add("Display", "updates", L("Preflight updates"),
        L("Share versions with guild and group members. Show a brief notice at login, never a checklist task."),true)
    add("Town", "confirmActions", L("Confirm actions"), L("Click twice to buy, sell, repair or bank items."), false)
    local bank = add("Town", "bank", L("Bank reagents"), L("Bank spare crafting materials and other classes’ spell reagents. Keep active supplies."), true)
    local junk = add("Town", "junk", L("Sell junk"), L("Poor-quality items with a vendor price. Tracked items are kept."), true)
    local recipes = add("Town","recipes",L("Recipes"),L("Learn recipes, bank them for later or sell extras."),true)
    if next(db.ignored) then
        local list = add("Town","ignored",L("Ignored items"),L("Select an item to stop ignoring it."),true)
        list.detail = list.tip
    end
    local disenchant
    if s.disenchant then
        local title = L("Disenchant soulbound items")
        disenchant = add("Town","disenchant",title,title,true)
    end
    local gear = add("Town", "repair", L("Repair gear"), L("Minimum durability of your most worn equipped item (%)."), true, 100)
    gear.max = 100
    if s.damage then
        local saved=db.repairQuote
        gear.estimate=s.estimate
        if saved and (saved.price or 0)>0 then
            if saved.damage==s.damage then
                gear.estimate=saved.price
            elseif not gear.estimate and (saved.points or 0)>0 and (s.damagePoints or 0)>0 then
                -- The old total only applies to the old damage. Scale its
                -- per-point cost to the full repair when tooltips are incomplete.
                gear.estimate=math.max(1,math.floor(saved.price*s.damagePoints/saved.points+.5))
            end
        end
    end
    status(gear, s.condition >= gear.goal, s.condition .. "%", L("Repair to %d%%", gear.goal))
    -- This target follows equipment changes until the player saves a fixed number.
    local half = math.ceil((s.generalSlots or 0)/2)
    local space = add("Town", "space", L("Free bag slots"), L("General storage only; excludes specialty bags."), true, half)
    space.setting = L("Minimum free slots")
    space.detail = not db.targets.space and L("Automatic: half of bag space") or nil
    space.search = space.setting
    if half > 0 then
        count(space, s.free)
        if not space.ok then space.hint = L("Free %d more slots", space.goal-s.free) end
    end

    local unusable = add("Town","unusable",L("Sell unusable gear"),
        L("White weapons and armor your class can never equip."),true)

    add("Supplies","minMax",L("Min / max targets"),
        L("Warn below the minimum and refill to the maximum. Turn off to restore your previous targets."),false)
    local arrows = s.ammo == 2
    local ammo = add("Supplies", "ammo", s.ammo and (arrows and L("Arrows") or L("Shot")) or L("Ranged ammo"),
        L("Count usable ammo in all bags against the capacity of your quiver or pouch."), true)
    local loose = add("Supplies", "loose", L("Use a fixed ammo target"), L("Set a fixed target instead of using quiver or pouch capacity."), false, 200)
    local wrong = add("Supplies", "wrongAmmo", L("Wrong ammo type in bags"),
        L("Flag arrows carried with a gun or shot carried with a bow or crossbow, even if the refill check is off."), true)
    ammo.iconItem = arrows and 2512 or 2516
    wrong.iconItem = arrows and 2516 or 2512
    wrong.search = L("Arrows").." "..L("Shot")
    local loading = next(s.pending) ~= nil
    -- A newly equipped, empty quiver has no stack to inspect. Forever
    -- arrows and bullets stack to 200; the merchant quote uses live data.
    local capacityAmmo = (s.slots or 0)*((s.ammoStack or 0)>0 and s.ammoStack or 200)
    range(ammo,"ammo",loose.on and loose.goal or (capacityAmmo>0 and capacityAmmo or 200))
    local fixed = loose.on or (ammo.warn and db.ranges.ammo and db.ranges.ammo.goal)
    if s.ammo and not loading then
        if fixed or s.slots > 0 then ammo.vendorItems = {arrows and 2512 or 2516} end
        if ammo.warn and (fixed or capacityAmmo>0) then
            count(ammo,s.rounds)
            if not ammo.ok then ammo.hint=L("Buy %d more",ammo.goal-s.rounds) end
        elseif loose.on then
            status(ammo, s.rounds >= loose.goal, s.rounds .. " / " .. loose.goal,
                s.rounds < loose.goal and L("Buy %d more", loose.goal-s.rounds) or nil)
        elseif s.slots == 0 then
            status(ammo, false, L(arrows and "No quiver" or "No ammo pouch"),
                L(arrows and "Equip a quiver or set an ammo count" or "Equip a pouch or set an ammo count"))
        else
            -- Show stacks for shopping, but count every usable round, wherever carried.
            local full = s.ammoStack > 0 and math.floor(s.rounds / s.ammoStack) or 0
            status(ammo, full >= s.slots, L("%d / %d full", math.min(full, s.slots), s.slots),
                L(arrows and "Fill the quiver" or "Fill the ammo pouch"))
        end
    end
    local function conjured(key, label, rank, held)
        local name = P.itemName(rank.id)
        local row = add("Supplies",key,L(label),name,true,5)
        row.mage, row.conjure, row.iconItem = true,rank.spell,rank.id
        count(row,held)
        if not row.ok then row.hint = L("Conjure %d × %s",row.goal-held,name) end
        return row
    end
    local water, meal
    if s.class == "MAGE" then
        if s.mageWater then
            water = conjured("water","Conjure Water",s.mageWater,s.drinks)
            water.search = L("Drinking water")
        else
            local learn = s.level>=4 and L("Learn Conjure Water")
            water = add("Supplies","water",L("Drinking water"),learn or P.itemName(s.water),true,5)
            water.mage, water.iconItem = true,s.water
            count(water,s.drinks)
            if learn and not water.ok then water.hint = learn end
        end
        if s.mageFood then meal = conjured("mageFood","Conjure Food",s.mageFood,s.meals) end
    elseif s.class ~= "ROGUE" and s.class ~= "WARRIOR" then
        local tip = L("%s or equivalent. Leftovers from the previous tier and usable conjured water count too.", P.itemName(s.water))
        local feral = s.class=="DRUID" and build and build.feral
        if s.class=="DRUID" then
            tip = tip.."\n"..L("Feral druids skip this by default. Your choice takes priority.")
        end
        water = add("Supplies", "water", L("Drinking water"), tip, not feral, 5)
        water.vendorItems = {s.water}
        count(water, s.drinks)
        if not water.ok then water.hint = L("Get %d x %s", water.goal-s.drinks, P.itemName(s.water)) end
    end

    local capacity = add("Supplies", "foodSlots", L("Food & drink slots"),
        L("Maximum bag slots for food and drink combined. Each stack uses one slot."), true, 8)
    local all = add("Supplies","allConsumables",L("Include all consumables"),
        L("Include potions, flasks and other consumables in the same limit."),true)
    local units = add("Supplies","countItems",L("Count individual items"),
        L("Count every item instead of occupied slots."),false)
    capacity.setting = L("Maximum consumables")
    local search = table.concat({capacity.setting,capacity.label,capacity.tip,L("Consumable slots"),
        all.label,all.tip,units.label,units.tip}," ")
    capacity.search, all.search, units.search = search,search,search
    capacity.ceiling = true
    if all.on then capacity.label, capacity.tip = L("Consumable slots"), all.tip end
    if units.on then
        capacity.label = L(all.on and "Consumable items" or "Food & drink items")
        capacity.tip = units.tip
    end
    local used, stacks = 0, {}
    if (s.supplySlots or 0)>0 then
        for _,v in pairs(s.items) do
            if v.supplySlots then
                local n = units.on and v.supplyCount or v.supplySlots
                used = used+n
                stacks[#stacks+1] = n.."× "..v.name
            end
        end
        capacity.tip = capacity.tip.."\n"..listItems(stacks)
    end
    if not units.on then used = s.supplySlots or 0 end
    local excess, hint = used-capacity.goal
    if used > (capacity.warn or capacity.goal) then
        if units.on then hint = L("Items over limit: %d",excess)
        elseif (s.mergeableSlots or 0)>0 then hint = L("Merge stacks: save %d",s.mergeableSlots)
        else hint = L("Slots over limit: %d",excess) end
    end
    status(capacity,used <= (capacity.warn or capacity.goal),used.." / "..capacity.goal,hint)

    P.supplies(s, item, group, packed, db)
    -- This unique, soulbound item has no quantity or shopping controls.
    if not packed[211527] then
        local bag = add("Camp","i211527",P.itemName(211527),
            L("Check the sleeping bag only when owned. Banked items are not packed."),true)
        bag.iconItem = 211527
        if s.sleepingBag and not s.pending[211527] then
            if bag.on then keep[211527] = true end
            local carried = s.items[211527] and s.items[211527].count > 0
            status(bag,not not carried,carried and L("Packed") or L("Missing"),
                not carried and L("Collect from your bank") or nil)
        end
    end
    local camp = add("Camp","camping",L("Camping"),L("Basic Campfire"),false,2)
    local missing, needs = {}, {}
    local function component(id, goal, minimum)
        local key = "p"..id
        if packed[id] and db.enabled[key] ~= false then
            goal = db.targets[key] or 1
            local pair = db.enabled.minMax and db.ranges[key]
            goal = pair and pair.goal or goal
            minimum = pair and math.min(pair.warn or goal,goal) or goal
            if id == 4470 then
                camp.targetKey, camp.goal = key, goal
                if db.enabled.minMax then camp.rangeKey,camp.warn=key,minimum end
            end
        end
        if camp.on then keep[id], bundled[key] = true, true end
        local name = P.itemName(id)
        local n = s.items[id] and s.items[id].count or 0
        camp.tip = camp.tip.."\n"..name.."   "..n.." / "..goal
        needs[#needs+1] = goal.."× "..name
        if n < (minimum or goal) then
            camp.vendorItems = camp.vendorItems or {id}
            missing[#missing+1] = (goal-n).."× "..name
        end
    end
    component(4470,camp.goal,camp.warn)
    component(4471,1)
    camp.detail = table.concat(needs," · ")
    camp.targetLabel = P.itemName(4470)
    camp.search = "camping campfire simple wood flint and tinder 4470 4471"
    status(camp,#missing == 0,L(#missing == 0 and "Packed" or "Missing"),table.concat(missing," · "))
    for _, id in ipairs(db.pack) do
        item("Pack", id, 1, L("Personal item #%d. Counts bags only.", id))
    end
    if s.class == "HUNTER" and s.level >= 10 then
        local food = add("Supplies", "food", L("Pet food"),
            s.diet and L(s.livePet and "Active pet diet: %s" or "Last pet diet: %s", s.diet) or L("Call your pet to check its diet"), true, 2)
        if not s.diet then
            -- Keep the manual check incomplete, but don't interrupt on a guess.
            food.unverified = true
            status(food, false, L("Call pet"), L("Call your pet to check its diet"))
        else
            food.vendorHint = L("Check the pet diet, then look for a matching food vendor.")
            local n, unknown, candidates = 0, 0, {}
            for id, v in pairs(s.items) do
                if v.edible then
                    if not food.iconItem or id<food.iconItem then food.iconItem=id end
                    n = n + v.count
                    if v.reagent and not keep[id] then candidates[#candidates+1] = id end
                elseif v.uncertainFood then
                    unknown = unknown + v.count
                end
            end
            -- Prefer ordinary food. Keep only as many edible materials as needed.
            table.sort(candidates)
            local spare = math.max(0, n - food.goal)
            for _, id in ipairs(candidates) do
                local total = s.items[id].count
                if food.on and total > spare then keep[id] = total - spare end
                spare = math.max(0, spare - total)
            end
            if food.on and n<food.goal and unknown>0 then
                for id,v in pairs(s.items) do
                    if v.uncertainFood and v.reagent then keep[id] = true end
                end
            end
            local minimum = food.warn or food.goal
            if n<minimum and n+unknown>=minimum then
                food.unverified = true
                status(food,false,L("Call pet"),L("Call your pet to check its diet"))
            else
                count(food,n)
                if not food.ok then food.hint = L("Get %d more: %s",food.goal-n,s.diet) end
            end
        end
    end
    local plans = s.crates and bank.on and not loading and P.cratePlans(s,db,keep)
    local crateTips,bankCrates,fillCount,toBank,split = {},{},0,0,0
    local materials, trash, leftovers, wrongCount = {}, {}, {}, 0
    local bagCount,bagIcon = 0,nil
    local gearNames, recipeNames, whiteGear = {}, {}, {}
    -- One exception covers every loose or equipped copy of the same item.
    local function held(row,id,name,n)
        local key = "keep:"..id
        local entry = db.snoozes and db.snoozes[key]
        if not loading then
            row.keepOptions = row.keepOptions or {}
            local prior = row.keepOptions[id]
            if prior then prior.count=prior.count+n; return entry end
            row.keepOptions[id] = {key=key,id=id,on=row.on,label=name,count=n,snooze=entry and entry.mode}
        end
        if entry then row.kept = (row.kept or 0)+1 end
        return entry
    end
    for id, v in pairs(s.items) do
        if keep[id] ~= true and not (v.ammo and ammo.on) and not (v.water and water and water.on)
            and not (v.meal and meal and meal.on) then
            if disenchant and v.disenchant and not keep[id] then
                for name,count in pairs(v.disenchant) do
                    gearNames[#gearNames+1] = count.."x "..name
                end
            end
            local n = v.count - (keep[id] or 0)
            local dest = (v.wrongAmmo or v.wrongBag) and leftovers
                or (v.junk and trash) or (v.unusable and whiteGear) or (v.reagent and materials) or (v.recipe and recipeNames)
            if dest and n > 0 and not db.ignored[id] then
                -- Respect reserves in bag order, exactly as the click will.
                -- A partial surplus still warrants a manual banking reminder.
                local plan = plans and plans[id]
                local deposit = plan and plan.left or n
                local allowed = deposit
                if v.eligibleStacks then
                    allowed = 0
                    for _,size in ipairs(v.eligibleStacks) do
                        if allowed+size <= deposit then allowed = allowed+size end
                    end
                end
                if v.junk or v.unusable then n = allowed end
                local row = dest==leftovers and wrong or (v.junk and junk) or (v.unusable and unusable)
                    or (v.recipe and recipes or bank)
                if n>0 and held(row,id,v.name,n) then n,allowed = 0,0 end
                if n>0 and row==wrong then
                    leftovers[#leftovers+1] = n.."x "..v.name
                    if v.wrongBag then
                        bagCount,bagIcon = bagCount+n,math.min(bagIcon or id,id)
                    else
                        if wrongCount==0 or id<wrong.iconItem then wrong.iconItem=id end
                        wrongCount = wrongCount+n
                    end
                elseif n>0 and v.recipe then
                    -- Only one copy can be learned. Reassess extras after use.
                    local name = (n>1 and v.recipe~="Learn" and n.."× " or "")..v.name
                    local title = L(v.recipe)..": "..name
                    dest[#dest+1] = {id=id,tip=v.skill and title.." — "..v.skill or title,
                        order=v.recipe=="Learn" and 1 or (v.recipe=="Bank for later" and 2 or 3)}
                    if v.recipe~="Bank for later" then allowed = 0 end
                elseif n>0 and v.crate then
                    if deposit<n then
                        if id~=248549 then fillCount=fillCount+n-deposit end
                        if deposit>0 then split=split+1 end
                        crateTips[#crateTips+1] = v.name.."\n"..table.concat(plan.lines,"\n")
                    end
                    if deposit>0 then
                        toBank=toBank+deposit
                        bankCrates[#bankCrates+1] = (loading and L("Loading") or L("Bank for later"))..": "..deposit.."x "..v.name
                    end
                elseif n>0 then dest[#dest+1] = n .. "x " .. v.name end
                if allowed > 0 and not loading then
                    row.townItems = row.townItems or {}
                    row.townItems[id] = allowed
                    if v.unusable then
                        row.iconItem = math.min(row.iconItem or id,id)
                        row.saleGuids = row.saleGuids or {}
                        for guid in pairs(v.guids) do row.saleGuids[guid] = v.price end
                    end
                    if (v.junk or v.unusable) and v.price then
                        row.saleTotal = (row.saleTotal or 0) + allowed * v.price
                    end
                end
            end
        end
    end
    local function town(row, values)
        local n = #values
        if row==bank and toBank>0 then
            -- Never truncate the crate decision in a long list of reagents.
            table.sort(bankCrates)
            n = n+#bankCrates
            bank.depositTip = table.concat(bankCrates,"\n")
            if #values>0 then bank.depositTip = bank.depositTip.."\n"..listItems(values) end
        end
        if row==bank and #crateTips>0 then
            -- Only actual deposits belong to the stash button and waypoint.
            local types = n+#crateTips-split
            bank.crateOnly = n==0
            if bank.crateOnly then bank.setting,bank.label = bank.label,L("Waylaid crates") end
            table.sort(crateTips)
            if n>0 then
                bank.depositTip = bank.depositTip or listItems(values)
                crateTips[#crateTips+1]=bank.depositTip
            end
            bank.tip = table.concat(crateTips,"\n")
            local hint = fillCount>0 and L("Fill: %d",fillCount) or L("Read the label")
            if n>0 then hint = hint.." · "..L("Bank")..": "..n end
            status(bank,false,L("Types: %d",types),hint)
        else
            status(row,n==0,n==0 and L("Clear") or L("Types: %d",n))
            if row==recipes and n>0 then
                table.sort(values,function(a,b)
                    if a.order~=b.order then return a.order<b.order end
                    return a.tip<b.tip
                end)
                row.iconItem=values[1].id
                local counts,summary = {0,0,0},{}
                for i,recipe in ipairs(values) do
                    counts[recipe.order]=counts[recipe.order]+1
                    values[i]=recipe.tip
                end
                for i,key in ipairs({"Learn","Bank","Sell"}) do
                    if counts[i]>0 then summary[#summary+1]=L(key)..": "..counts[i] end
                end
                row.hint = table.concat(summary," · ")
                row.tip = table.concat(values,"\n")
            elseif n>0 then
                row.tip = row.depositTip or listItems(values)
                if row==bank and toBank>0 then
                    row.hint = loading and L("Loading") or L("Waylaid crates")..": "..toBank
                else
                    row.hint = values[1] .. (n > 1 and ("  + " .. (n-1)) or "")
                end
            end
        end
    end
    local function describeItems(row)
        if row.townItems or row.bankBag then
            local items = {}
            for id,count in pairs(row.townItems or {}) do
                items[#items+1] = count.."x "..s.items[id].name
            end
            if row.bankBag then items[#items+1] = L("Equipped: %s",row.bankBag.name) end
            table.sort(items)
            row.actionItems = table.concat(items,"\n")
        end
    end
    town(bank, materials)
    town(junk, trash)
    if #whiteGear>0 or unusable.kept then town(unusable,whiteGear) end
    if #recipeNames>0 or recipes.kept then town(recipes,recipeNames) end
    if disenchant and (#gearNames>0 or not loading) then
        town(disenchant,gearNames)
        if #gearNames>0 then disenchant.tip = table.concat(gearNames,"\n") end
    end

    for _,bag in ipairs(s.wrongBags or {}) do
        local id = bag.id
        if not keep[id] and not db.ignored[id] and not held(wrong,id,bag.name,1) then
            bagCount,bagIcon = bagCount+1,math.min(bagIcon or id,id)
            leftovers[#leftovers+1] = L("Equipped: %s",bag.name)
            if not bag.empty then
                wrong.emptyFirst = true
            elseif bag.guid and not loading and not wrong.bankBag then
                wrong.bankBag = bag
            end
        end
    end
    for _,row in ipairs({bank,junk,recipes,wrong,unusable}) do describeItems(row) end
    if not loading and P.bankOpen and s.ammo and P.planAmmo then
        P.planAmmo(s,db,wrong,ammo,loose,#leftovers>0)
    end
    if wrong.refill then
        wrong.label = L("Load ammo from bank")
        status(wrong,false,tostring(wrong.refill.amount),wrong.refill.name)
    elseif s.ammo and (#leftovers > 0 or not loading) then
        local hint = L(arrows and "Shot with a bow or crossbow" or "Arrows with a gun")
        if #leftovers>0 then
            wrong.tip = wrong.tip.."\n\n"..listItems(leftovers)
        end
        if wrongCount==0 and bagCount>0 then
            wrong.iconItem = bagIcon
            hint = L(arrows and "Ammo pouch" or "Quiver")
        end
        status(wrong,#leftovers==0,#leftovers==0 and L("Clear") or tostring(wrongCount>0 and wrongCount or bagCount),hint)
    end
    if loading then
        todo[#todo+1] = {label=L("Checking inventory"), value=L("Loading"), tip=L("Waiting for item data.")}
    end
    if P.snoozeApply then P.snoozeApply(db,todo,ready,checks,custom,loading,buildID,s.items,s.worn) end
    local visible = {}
    for _, row in ipairs(todo) do visible[#visible+1] = row end
    for _, row in ipairs(ready) do visible[#visible+1] = row end
    return {visible, checks, custom, builds=builds, buildID=buildID, missing=#todo, total=#todo+#ready, loading=loading}
end

-- Only Settings nests by profession. Keep one checklist entry per need,
-- and stable skill IDs for saved fold states even when the language changes.
local professionNames = {
    [164]="Blacksmithing", [165]="Leatherworking", [171]="Alchemy",
    [182]="Herbalism",
    [186]="Mining", [197]="Tailoring", [202]="Engineering", [333]="Enchanting",
    [393]="Skinning", [129]="First Aid", [185]="Cooking", [356]="Fishing",
}

function P.sections(list, settings, missingOnly)
    local groups, index = {}, {}
    local function get(container, key)
        if not index[key] then
            local group = {key=key, name=professionNames[key] or key, rows={}}
            index[key] = group
            container[#container+1] = group
        end
        return index[key]
    end
    local function add(group, row)
        group.rows[#group.rows+1] = row
    end
    for _,row in ipairs(list) do
        if not missingOnly or not row.ok or row.offerTopUp then
            if settings and row.profession then
                local parent = get(groups, "Tradeskill")
                parent.children = parent.children or {}
                add(parent, row)
                add(get(parent.children, row.profession), row)
                if row.also then add(get(parent.children, row.also), row) end
            else
                add(get(groups, row.section or "Inventory"), row)
            end
        end
    end
    if index.Tradeskill then
        table.sort(index.Tradeskill.children, function(a,b) return P.L(a.name) < P.L(b.name) end)
    end
    return groups
end
