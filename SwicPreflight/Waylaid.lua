local _, P = ...
local L = P.L

-- Forever 1.60.1.71427: ItemXItemEffect → ItemEffect → Stock Crate.
-- Each $M in Spell.Description names ONE alternative, not a shopping list.
-- Pairs are item ID, quantity (SpellEffect.EffectBasePointsF).
local crates = {
    [248549]={}, -- Read Label: contents unknown until the player uses it.
    [248682]={2447,20, 765,20, 2449,10, 785,10, 2450,10}, -- Apprentice Herbs
    [248683]={2770,20, 2771,20}, -- Apprentice Ore
    [248684]={2589,40, 2318,20}, -- Apprentice Textiles
    [248685]={10940,20, 10939,4, 10978,6, 11084,2}, -- Apprentice Curiosities
    [248686]={3820,10, 2453,10, 3355,10, 3369,10, 3356,10}, -- Journeyman Herbs
    [248687]={2775,10, 2772,20}, -- Journeyman Ore
    [248688]={2592,20, 4306,40, 2319,20}, -- Journeyman Textiles
    [248689]={11083,20, 11082,4, 11138,6, 11139,2}, -- Journeyman Curiosities
    [248690]={3357,20, 3818,10, 3821,10, 3358,10}, -- Earthly Expert Herbs
    [248691]={3819,10, 4625,10, 8831,20, 8836,10}, -- Flowering Expert Herbs
    [248692]={2776,10, 3858,20}, -- Expert Ore
    [248693]={4338,40, 4234,20}, -- Expert Textiles
    [248694]={11137,20, 11135,4, 11177,6, 11178,2}, -- Expert Curiosities
    [248695]={13464,10, 8838,20, 8839,10, 8845,10, 8846,10}, -- Earthly Artisan Herbs
    [248696]={13463,20, 13465,20, 13466,20, 13467,20}, -- Flowering Artisan Herbs
    [248697]={7911,10, 10620,20, 11370,20}, -- Artisan Ore
    [248698]={14047,40, 4304,20, 8170,20}, -- Artisan Textiles
    [248699]={11176,20, 11175,4, 14343,6, 14344,2}, -- Artisan Curiosities
    [248702]={4231,2, 2996,20}, -- Apprentice Fabrics
    [248703]={2840,20, 3576,20, 2841,10}, -- Apprentice Ingots
    [248704]={4359,16, 4361,16, 4363,4}, -- Apprentice Parts
    [248705]={2997,6, 4305,10, 4233,2}, -- Journeyman Fabrics
    [248706]={2842,10, 3575,20}, -- Journeyman Ingots
    [248707]={4371,8, 4375,7, 4382,4, 10558,45}, -- Journeyman Parts
    [248708]={4339,8, 4236,2}, -- Expert Fabrics
    [248709]={3860,20, 3859,15, 3577,10}, -- Expert Ingots
    [248710]={4387,8, 10559,5, 10560,12, 10561,5}, -- Expert Parts
    [248711]={14048,8, 8172,2}, -- Artisan Fabrics
    [248712]={11371,2, 6037,10, 12359,20}, -- Artisan Ingots
    [248713]={15994,5, 18631,5, 16000,2}, -- Artisan Parts
}
P.waylaid = crates

-- Only deterministic intermediate crafts for the bundles above. From
-- SpellEffect (create item), SkillLineAbility and SpellReagents:
-- profession, learned spell, output per craft, then input ID/count pairs.
-- Exclude cooldown transmutes and the test profession.
local crafts = {
    [2318]={165,2881,1, 2934,3}, -- Light Leather
    [4231]={165,3816,1, 783,1, 4289,1}, -- Cured Light Hide
    [4233]={165,3817,1, 4232,1, 4289,1}, -- Cured Medium Hide
    [4236]={165,3818,1, 4235,1, 4289,3}, -- Cured Heavy Hide
    [8172]={165,10482,1, 8169,1, 8150,1}, -- Cured Thick Hide
    [2319]={165,20648,1, 2318,4}, -- Medium Leather
    [4234]={165,20649,1, 2319,5}, -- Heavy Leather
    [4304]={165,20650,1, 4234,6}, -- Thick Leather
    [8170]={165,22331,1, 4304,6}, -- Rugged Leather
    [2840]={186,2657,1, 2770,1}, -- Copper Bar
    [2842]={186,2658,1, 2775,1}, -- Silver Bar
    [2841]={186,2659,2, 2840,1, 3576,1}, -- Bronze Bar
    [3576]={186,3304,1, 2771,1}, -- Tin Bar
    [3575]={186,3307,1, 2772,1}, -- Iron Bar
    [3577]={186,3308,1, 2776,1}, -- Gold Bar
    [3859]={186,3569,1, 3575,1, 3857,1}, -- Steel Bar
    [3860]={186,10097,1, 3858,1}, -- Mithril Bar
    [6037]={186,10098,1, 7911,1}, -- Truesilver Bar
    [11371]={186,14891,1, 11370,8}, -- Dark Iron Bar
    [12359]={186,16153,1, 10620,1}, -- Thorium Bar
    [2996]={197,2963,1, 2589,2}, -- Bolt of Linen Cloth
    [2997]={197,2964,1, 2592,3}, -- Bolt of Woolen Cloth
    [4305]={197,3839,1, 4306,4}, -- Bolt of Silk Cloth
    [4339]={197,3865,1, 4338,5}, -- Bolt of Mageweave
    [14048]={197,18401,1, 14047,5}, -- Bolt of Runecloth
    [4359]={202,3922,1, 2840,1}, -- Handful of Copper Bolts
    [4361]={202,3924,1, 2840,2, 2880,1}, -- Copper Tube
    [4363]={202,3926,1, 4359,2, 2840,1, 2589,2}, -- Copper Modulator
    [4371]={202,3938,1, 2841,2, 2880,1}, -- Bronze Tube
    [4375]={202,3942,1, 2841,2, 2592,1}, -- Whirring Bronze Gizmo
    [4382]={202,3953,1, 2841,2, 2319,1, 2592,1}, -- Bronze Framework
    [4387]={202,3958,1, 3575,2}, -- Iron Strut
    [10558]={202,12584,3, 3577,1}, -- Gold Power Core
    [10505]={202,12585,1, 7912,2}, -- Solid Blasting Powder
    [10559]={202,12589,1, 3860,3}, -- Mithril Tube
    [10560]={202,12591,1, 3860,1, 4338,1, 10505,1}, -- Unstable Trigger
    [10561]={202,12599,1, 3860,3}, -- Mithril Casing
    [15994]={202,19791,1, 12359,3, 14047,1}, -- Thorium Widget
    [16000]={202,19795,1, 12359,6}, -- Thorium Tube
    [18631]={202,23071,1, 6037,2, 7067,2, 7069,1}, -- Truesilver Transformer
    -- The right-click conversion consumes the used essence plus two more.
    [10939]={0,13361,1, 10938,3},
    [11082]={0,13497,1, 10998,3},
    [11135]={0,13632,1, 11134,3},
    [11175]={0,13739,1, 11174,3},
}

local function held(db,id)
    return db.ignored[id] or (db.snoozes and db.snoozes["keep:"..id])
end

local function learned(s,recipe)
    local profession,spell = recipe[1],recipe[2]
    if profession==0 then return true end
    if not s.skills[profession] then return false end
    if C_SpellBook and C_SpellBook.IsSpellKnown and C_SpellBook.IsSpellKnown(spell) then return true end
    local info = C_TradeSkillUI and C_TradeSkillUI.GetRecipeInfo and C_TradeSkillUI.GetRecipeInfo(spell)
    return info and info.learned
end

-- Each attempt gets a private ledger. A failed alternative (including a
-- missing intermediate) cannot consume ingredients needed by another one.
local function take(s,db,keep,trial,id,need)
    local item = s.items[id]
    local available = 0
    if item and keep[id]~=true and not held(db,id) then
        available = item.count - (keep[id] or 0) - (trial.used[id] or 0)
    end
    local used = math.max(0,math.min(available,need))
    if used>0 then trial.used[id] = (trial.used[id] or 0)+used end
    local missing = need-used
    if missing==0 then return true end
    if not trial.steps then return false end
    local spare = trial.spare[id] or 0
    trial.spare[id] = math.max(0,spare-missing)
    missing = missing-spare
    if missing<=0 then return true end

    -- This fixed list is acyclic: e.g. bolts → copper bars → copper ore.
    local recipe = crafts[id]
    if not recipe or not learned(s,recipe) then return false end
    local batches = math.ceil(missing/recipe[3])
    for i=4,#recipe,2 do
        if not take(s,db,keep,trial,recipe[i],recipe[i+1]*batches) then return false end
    end
    local output = batches*recipe[3]
    trial.spare[id] = output-missing
    trial.steps[#trial.steps+1] = {id,output}
    return true
end

-- Forever SpellTotems: category 162 alone, or 162 and 14. Tools are
-- reusable, so flag missing ones without releasing the bundle to the bank.
local tools = {
    [4359]=1, [4361]=1, [4371]=1, [4387]=1, [10559]=1,
    [4363]=2, [4375]=2, [10558]=2, [10561]=2, [10560]=2,
    [16000]=2, [15994]=2, [18631]=2,
}

local function instructions(s,trial)
    local lines,required = {},0
    for _,step in ipairs(trial.steps or {}) do
        local recipe = crafts[step[1]]
        if recipe[1]==0 then
            lines[#lines+1] = L("Combine %d × %s",step[2]*recipe[5],P.itemName(recipe[4]))
        else
            required = math.max(required,tools[step[1]] or 0)
            lines[#lines+1] = L("Craft %d × %s",step[2],P.itemName(step[1]))
        end
    end
    local function has(id)
        return s.worn[id] or (s.items[id] and s.items[id].count>0)
    end
    if required>0 and not (s.level>=45 and has(260811)) then
        local missing,rank = {},s.skills[164] or 0
        if not (has(5956) or (s.level>=34 and rank>=195 and has(285280))
            or (s.level>=49 and rank>=270 and has(285281))) then
            missing[1]=P.itemName(5956)
        end
        if required==2 and not has(6219) then missing[#missing+1]=P.itemName(6219) end
        if #missing>0 then table.insert(lines,1,L("Missing")..": "..table.concat(missing,", ")) end
    end
    local item = s.items[trial.id]
    lines[#lines+1] = L("Fill with %d × %s",trial.n,item and item.name or P.itemName(trial.id))
    return table.concat(lines,"\n")
end

local function bundle(s,db,keep,options,craft,spare)
    for i=1,#options,2 do
        local id,n = options[i],options[i+1]
        local trial = {used={},spare=spare}
        if craft then
            trial.steps,trial.spare = {},{}
            for k,v in pairs(spare) do trial.spare[k]=v end
        end
        if take(s,db,keep,trial,id,n) then
            for k,v in pairs(trial.used) do keep[k]=(keep[k] or 0)+v end
            trial.id,trial.n = id,n
            return trial
        end
    end
end

local function allocate(s,db,keep,ids,first)
    local plans,spare,reserved,total = {},{},{},0
    for id,n in pairs(keep) do reserved[id]=n end
    for _,id in ipairs(ids) do plans[id]={left=s.items[id].count,lines={}} end
    local function fill(id,craft)
        local plan = plans[id]
        while plan.left>0 do
            local trial = bundle(s,db,reserved,crates[id],craft,spare)
            if not trial then break end
            plan.lines[#plan.lines+1] = trial
            plan.left,spare,total = plan.left-1,trial.spare,total+1
        end
    end
    -- First try all ready bundles. A retry can reserve inputs for a
    -- blocked craft before another crate consumes its only option.
    for _,id in ipairs(first) do fill(id,false);fill(id,true) end
    for _,craft in ipairs({false,true}) do
        for _,id in ipairs(ids) do fill(id,craft) end
    end
    return plans,reserved,total
end

function P.cratePlans(s,db,keep)
    local ids,first,unread = {},{}
    for _,id in ipairs(s.crates) do
        local item = s.items[id]
        if item.canFill and not keep[id] and not held(db,id) then
            if id==248549 then unread=true else ids[#ids+1]=id end
        end
    end
    table.sort(ids)
    local plans,reserved,total = allocate(s,db,keep,ids,first)
    -- One retry per competing type, never a search over permutations.
    -- Keep the ready-first plan on ties. Only commit the winning ledger.
    for _,id in ipairs(ids) do
        if total>0 and plans[id].left>0 and #ids>1 then
            table.insert(first,1,id)
            local nextPlans,nextKeep,count = allocate(s,db,keep,ids,first)
            if count>total then
                plans,reserved,total = nextPlans,nextKeep,count
            else
                table.remove(first,1)
            end
        end
    end
    for id,n in pairs(reserved) do keep[id]=n end
    for _,plan in pairs(plans) do
        for i,trial in ipairs(plan.lines) do plan.lines[i]=instructions(s,trial) end
    end
    if unread then plans[248549]={lines={L("Read the label")},left=0} end
    return plans
end
