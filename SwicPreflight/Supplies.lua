local _, P = ...
local L = P.L

-- Minimum character level, item ID, target, purpose. Optional supplies
-- are suggestions in Checks, not permanent warnings on the flight deck.
local classes = {
    MAGE = {
        {6, 17056, 5, "Study / Slow Fall", reagent=true, spells={130}},
        {20, 17031, 3, "Teleport", reagent=true, spells={3561,3562,3563,3565,3566,3567}},
        {40, 17032, 3, "Portals", reagent=true, spells={10059,11416,11417,11418,11419,11420}},
        {56, 17020, 5, "Arcane Brilliance", reagent=true, optional=true, spells={23028}},
    },
    PRIEST = {
        {34, 17056, 5, "Levitate", reagent=true, spells={1706}},
        {48, 17028, 5, "Prayer of Fortitude I", reagent=true, family="fortitude", optional=true, spells={21562}},
        {48, 17029, 5, "Higher prayers", reagent=true, family="fortitude", optional=true, spells={21564,27681,27683}},
    },
    DRUID = {
        {20, 17034, 2, "Rebirth I", reagent=true, family="rebirth", spells={20484}},
        {30, 17035, 2, "Rebirth II", reagent=true, family="rebirth", spells={20739}},
        {40, 17036, 2, "Rebirth III", reagent=true, family="rebirth", spells={20742}},
        {50, 17037, 2, "Rebirth IV", reagent=true, family="rebirth", spells={20747}},
        {60, 17038, 2, "Rebirth V", reagent=true, family="rebirth", spells={20748}},
        {50, 17021, 5, "Gift of the Wild I", reagent=true, optional=true, family="gift", spells={21849}},
        {60, 17026, 5, "Gift of the Wild II", reagent=true, optional=true, family="gift", spells={21850}},
    },
    SHAMAN = {
        {4, 5175, 1, "Earth Totem", optional=true, tool=true},
        {10, 5176, 1, "Fire Totem", optional=true, tool=true},
        {20, 5177, 1, "Water Totem", optional=true, tool=true},
        {30, 5178, 1, "Air Totem", optional=true, tool=true},
        {22, 17057, 3, "Water Breathing", reagent=true, optional=true, spells={131}},
        {28, 17058, 3, "Water Walking", reagent=true, optional=true, spells={546}},
        {30, 17030, 2, "Reincarnation", reagent=true, spells={20608}},
    },
    PALADIN = {
        {30, 17033, 2, "Divine Intervention", reagent=true, optional=true, spells={19752}},
        {52, 21177, 10, "Greater Blessings", reagent=true, spells={25782,25916,25894,25918,25898,25890,25895,25899}},
    },
    ROGUE = {
        {15, 5060, 1, "Pick Lock", tool=true},
        {22, 5140, 5, "Vanish", reagent=true, spells={1856,1857}},
        {34, 5530, 5, "Blind", reagent=true, spells={2094}},
    },
    WARLOCK = {
        {10, 6265, 3, "Summons and stones", spells={697,691,712,698,6201,6202,5699,11729,11730,693,20752,20755,20756,20757,2362,17727,17728,6366,17951,17952,17953,17877,6353}},
        {50, 5565, 1, "Inferno", reagent=true, optional=true, spells={1122}},
        {60, 16583, 1, "Ritual of Doom", reagent=true, optional=true, spells={18540}},
    },
    WARRIOR = {
        {4, 5631, 2, "Rage", untilLevel=25, optional=true},
        {25, 5633, 2, "Rage", untilLevel=46, optional=true},
        {46, 13442, 2, "Rage", optional=true},
    },
    -- Hunters get live, diet-aware food and weapon-aware ammo checks.
    HUNTER = {},
}

-- Index only spell components, not tools, potions or soulbound shards.
-- Light Feathers have two users; levels and reminder switches don't change that.
P.spellReagents = {}
for class, rows in pairs(classes) do
    for _, row in ipairs(rows) do
        if row.reagent then
            local id = row[2]
            P.spellReagents[id] = P.spellReagents[id] or {}
            P.spellReagents[id][class] = true
        end
    end
end

local function tier(level, tiers)
    for _, t in ipairs(tiers) do
        if level >= t[1] then return t[2] end
    end
end

local drinks = {
    -- level, recommended item, spell, equivalent items
    {1,159,430,5350,252031}, {5,1179,431,2288,17404,252027},
    {15,1205,432,2136,9451,19299}, {25,1708,1133,3772,4791,17405},
    {35,1645,1135,8077,19300}, {45,8766,1137,8078},
    {55,18300,22734,8079},
}
local waterIDs = {[19301]=51, [13724]=45, [20031]=55, [21215]=40,
                  [287964]=45, [262433]=60, [282018]=60}
local waterSpells = {[23692]=51, [1226814]=45, [24384]=55, [25990]=40,
                     [1330734]=45, [1269354]=60, [1312719]=60}
for _, d in ipairs(drinks) do
    waterIDs[d[2]], waterSpells[d[3]] = d[1], d[1]
    for i=4,#d do waterIDs[d[i]] = d[1] end
end

-- Forever spell ranks unlock later than the corresponding innkeeper
-- tiers. Check highest first, including book-taught spells only if known.
local mageWater = {
    {level=60, spell=468766, id=231778, tier=55},
    {level=60, spell=10140, id=8079, tier=55},
    {level=50, spell=10139, id=8078, tier=45},
    {level=40, spell=10138, id=8077, tier=35},
    {level=30, spell=6127, id=3772, tier=25},
    {level=20, spell=5506, id=2136, tier=15},
    {level=10, spell=5505, id=2288, tier=5},
    {level=4, spell=5504, id=5350, tier=1},
}
local mageFood = {
    {level=60, spell=28612, id=22895, tier=55, effect=29073},
    {level=52, spell=10145, id=8076, tier=45, effect=1131},
    {level=42, spell=10144, id=8075, tier=35, effect=1129},
    {level=32, spell=6129, id=1487, tier=25, effect=1127},
    {level=22, spell=990, id=1114, tier=15, effect=435},
    {level=12, spell=597, id=1113, tier=5, effect=434},
    {level=6, spell=587, id=5349, tier=1, effect=433},
}
local conjuredWater = {}
for _,rank in ipairs(mageWater) do conjuredWater[rank.id] = true end
local meals,mealSpells = {},{}
for _,rank in ipairs(mageFood) do
    meals[rank.id],mealSpells[rank.effect] = rank.tier,rank.tier
end
waterIDs[231778],waterSpells[468767] = 55,55

local function learned(level,ranks)
    for _,rank in ipairs(ranks) do
        if level>=rank.level and C_SpellBook.IsSpellKnown(rank.spell) then return rank end
    end
end

function P.mageSupplies(s)
    if not C_SpellBook or not C_SpellBook.IsSpellKnown then return end
    s.mageWater = learned(s.level,mageWater)
    s.mageFood = learned(s.level,mageFood)
    if s.mageWater then s.tier,s.water = s.mageWater.tier,s.mageWater.id end
    s.meals = 0
end

function P.provisionTiers(id, class)
    if waterIDs[id] then return waterIDs[id],nil,conjuredWater[id] end
    if meals[id] then return nil,meals[id] end
    if class == 0 then
        local _, spell = C_Item.GetItemSpell(id)
        return waterSpells[spell],mealSpells[spell]
    end
end

function P.waterTarget(level)
    -- The best conventional vendor water remains useful at level 60.
    local target = drinks[1]
    for _, d in ipairs(drinks) do
        if level >= d[1] and d[1] <= 45 then target = d end
    end
    return target[1], target[2]
end

-- First Aid required to use each standard bandage, not to craft it.
local bandages = {
    {225,14530},{200,14529},{175,8545},{150,8544},{125,6451},
    {100,6450},{75,3531},{50,3530},{20,2581},{1,1251},
}

-- Older versions saved each tier separately. On first use, adopt the
-- highest usable choice and ignore stale tiers from before relearning.
local function migrateBandages(db, rank)
    if db.enabled.bandages ~= nil then return end
    db.enabled.bandages = false
    for _,bandage in ipairs(bandages) do
        local key = "i"..bandage[2]
        if rank >= bandage[1] and db.enabled[key] ~= nil then
            db.enabled.bandages = db.enabled[key]
            db.targets.bandages = db.targets[key]
            local pair = db.ranges[key]
            if pair then db.ranges.bandages = {goal=pair.goal,warn=pair.warn} end
            return
        end
    end
end

-- First skill and trainer level for crafting each soulbound rod.
-- A better rod satisfies a lower requirement, never the reverse.
local rods = {6218,6339,11130,11145,16207}
local rodRanks = {{1,1},{100,10},{150,20},{200,20},{290,35}}
local function rodTier(level, skill)
    for i=#rodRanks,1,-1 do
        if skill >= rodRanks[i][1] and level >= rodRanks[i][2] then return i end
    end
end

-- Profession, basic benefit (20), alternatives (140/300), middle rank override.
-- Both alternatives provide the base benefit, not necessarily each other's.
local campGear = {
    {129,279968,279940,279951},     -- First Aid Kit
    {164,279944,279988,279955},     -- Sharpening Wheel
    {165,279978,279941,279945,125}, -- Camp Tent
    {171,279956,279970,279990},     -- Mana Well
    {182,279962,279964,279947},     -- Incense Candle
    {186,279960,279948,279952},     -- Lodestone
    {197,279973,279943,279959},     -- Alliance Faction Banner
    {202,279950,279949},            -- Reagent Bot
    {333,279976,279985,279987},     -- Enchanted Lute
    {356,279967,279965,279966},     -- Fish Bowl
    {393,279979,279969,279938},     -- Camp Chair
}

-- Reagent IDs are shared with the banking rules; training affects
-- reminders, not which classes may want to keep an item. In each rank
-- family the last learned rank wins, even if the player skipped a trainer.
local function eligible(rows,level)
    local learned, best = {},{}
    for _,row in ipairs(rows) do
        if level>=row[1] and (not row.untilLevel or level<row.untilLevel) then
            if not row.spells then
                learned[row] = true
            elseif C_SpellBook and C_SpellBook.IsSpellKnown then
                for _,id in ipairs(row.spells) do
                    if C_SpellBook.IsSpellKnown(id) then
                        learned[row] = true
                        if row.family and (row.family~="fortitude" or id==21564 or id==21562) then
                            local old = best[row.family]
                            if old then learned[old] = nil end
                            best[row.family] = row
                        end
                        break
                    end
                end
            end
        end
    end
    return learned
end

function P.supplies(s, item, group, packed, db)
    local level, skill = s.level, s.skills
    local classRows = classes[s.class] or {}
    local learned = eligible(classRows,level)
    for _, row in ipairs(classRows) do
        if learned[row] then
            item("Class", row[2], row[3], L(row[4]), row.optional, row.tool)
        end
    end
    if s.class == "ROGUE" and level >= 20 then
        item("Class", tier(level, {{60,8928},{52,8927},{44,8926},{36,6950},{28,6949},{20,6947}}),
             5, L("Instant Poison"), true)
    end

    -- Shared supplies have one target and one alert, regardless of how
    -- many profession headings expose the switch in Settings.
    local function trade(row, primary, secondary)
        if not row then return end -- replaced by a personal entry
        row.profession = primary
        row.also = secondary
    end
    local function tool(ids, purpose, primary, secondary)
        -- Forever TotemCategory 161: one Gnomish Army Knife covers all five.
        if level >= 45 then ids[#ids+1] = 260811 end
        local row = group("Tools", "tool"..ids[1], P.itemName(ids[1]), ids,
            L(purpose) .. ". " .. L("Equivalent tools and the Gnomish Army Knife also count."))
        row.vendorItems = {ids[1]}
        trade(row, primary, secondary)
    end
    if skill[164] or (skill[202] or 0) >= 30 then
        local hammers = {5956}
        if level >= 34 and (skill[164] or 0) >= 195 then hammers[#hammers+1] = 285280 end
        if level >= 49 and (skill[164] or 0) >= 270 then hammers[#hammers+1] = 285281 end
        local engineer = (skill[202] or 0) >= 30
        tool(hammers, "Blacksmithing / Engineering", skill[164] and 164 or 202,
            skill[164] and engineer and 202 or nil)
    end
    if skill[186] then tool(level >= 12 and {2901,259229,6206} or {2901,259229}, "Mining", 186) end
    if skill[393] then tool(level >= 58 and {7005,269716,12709} or {7005,269716}, "Skinning", 393) end
    if skill[356] then
        local pole = group("Tools", "pole", L("Fishing pole"), s.poles,
            L("Any usable fishing pole, equipped or packed."))
        pole.vendorItems = {6256}
        trade(pole,356)
    end
    if skill[202] then
        if skill[202] >= 50 then tool({6219}, "Engineering", 202) end
        -- The trainer teaches the Adjustor at 175. Two earlier schematics
        -- need it, but eligibility to learn a schematic is not ownership.
        local rank = skill[202]
        if (level >= 20 and rank >= 175)
            or (level >= 10 and rank >= 125 and C_SpellBook.IsSpellKnown(1293088)) -- 9-60 Battery Pack
            or (level >= 10 and rank >= 140 and C_SpellBook.IsSpellKnown(1286796)) then -- Hoof-Shaped Foot Pedal
            tool({10498}, "Engineering", 202)
        end
    end
    if skill[333] then
        local i = rodTier(level, skill[333])
        local row = group("Tools", "rod", P.itemName(rods[i]), {unpack(rods,i)},
            L("Enchanting. Higher runed rods also count."))
        row.setting = L("Enchanting rod")
        row.iconItem = rods[i]
        trade(row,333)
    end
    -- Gathering without a required tool (Herbalism) deliberately has no alert.
    if skill[129] then
        migrateBandages(db, skill[129])
        local id = tier(skill[129], bandages)
        if not packed[id] then
            local row = group("Trades", "bandages", P.itemName(id), {id}, L("First Aid"), true, 5)
            row.id, row.setting = id, L("Bandages")
            trade(row,129)
        end
    end
    if skill[165] then trade(item("Trades", 4289, 5, L("Leatherworking"), true), 165) end
    if skill[171] then
        if level >= 20 and skill[171] >= 225 then
            local stones = level >= 45 and skill[171] >= 275 and {9149,13503} or {9149}
            local row = group("Tools", "transmute", P.itemName(9149), stones,
                L("Philosopher's Stone or Alchemist's Stone."))
            row.setting = L("Transmutation stone")
            row.iconItem = stones[1]
            trade(row,171)
        end
        for _, id in ipairs({3371,3372,8925,18256}) do
            trade(item("Trades", id, 5, L("Alchemy"), true), 171)
        end
    end
    if skill[197] or skill[165] then
        for _, id in ipairs({2320,2321,4291,8343,14341}) do
            trade(item("Trades", id, 5, L("Sewing"), true), skill[197] and 197 or 165,
                skill[197] and skill[165] and 165 or nil)
        end
    end

    if skill[185] then
        local kits = {279981}
        if skill[185] >= 90 then kits[#kits+1] = 279961 end
        if skill[185] >= 220 then kits[#kits+1] = 279974 end
        trade(group("Camp", "kits", L("Campfire kits"), kits,
            L("Any kit your Cooking skill can deploy."), true, 1), 185)
    end
    for _,r in ipairs(campGear) do
        local profession, base = r[1], r[2]
        local rank = skill[profession] or 0
        if rank >= 20 then
            if profession == 197 and UnitFactionGroup("player") == "Horde" then base = 279972 end
            local ids = {base}
            if rank >= (r[5] or 140) then ids[#ids+1] = r[3] end
            if rank >= 300 and r[4] then ids[#ids+1] = r[4] end
            local names = {}
            for i,id in ipairs(ids) do
                names[i] = P.itemName(id)
                -- Keep a previous beta's explicit exact-tier preference.
                if i > 1 and db.enabled["i"..id] ~= nil then
                    trade(item("Camp",id,1,L("Camp feature"),true),profession)
                end
            end
            if not packed[base] then
                local tip = L("Camp feature")
                if #ids > 1 then tip = tip.."\n"..L("Any of these counts:").."\n"..table.concat(names,"\n") end
                local row = group("Camp","i"..base,names[1],ids,tip,true,1)
                row.detail, row.search = L("Camp feature"), table.concat(ids," ")
                trade(row,profession)
            end
        end
    end
    -- Feast, oven and workbench serve distinct purposes.
    for _,r in ipairs({{185,140,279957},{185,300,279982},{202,300,279989}}) do
        if (skill[r[1]] or 0) >= r[2] then
            trade(item("Camp", r[3], 1, L("Camp feature"), true), r[1])
        end
    end
    item("Travel", 6948, 1, L("Hearthstone"), true, true)
    item("Travel", tier(level, {{45,13446},{35,3928},{21,1710},{12,929},{3,858},{1,118}}),
         2, L("Healing potions"), true)
end
