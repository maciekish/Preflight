-- From the repository root: SWICUI_DIR=../SwicUI lua5.1 tests/run.lua
local root = os.getenv("SWICUI_DIR") or "../SwicUI"
local wow = dofile(root.."/tests/wow.lua")
wow.loadAddon(root.."/SwicUI","SwicUI")
local assertions = 0
local function eq(actual, expected, why)
    assertions = assertions + 1
    assert(actual == expected, (why or "mismatch")..": "..tostring(actual).." ~= "..tostring(expected))
end
local class, level, skills, bags, gear, pet, condition, unknown
local data = {}
local function define(id, classID, sub, min, stack, quality, reagent, price, bind)
    data[id]={classID,sub,min,stack,quality,reagent,price,bind}
end
define(11,2,2); define(12,2,18); define(13,2,3); define(14,2,19)
define(15,2,16); define(16,11,2); define(17,11,3)
define(2512,6,2,1,200); define(2516,6,3,1,200)
define(11285,6,2,40,200); define(6256,2,20)
define(4470,7,0,1,20,1,true); define(17056,7,0,1,20,1,true)
define(999,7,0,1,20,0,false,2); define(998,7,0,1,20,0,false,0)
define(159,0,5,1); define(8766,0,5,45); define(8078,0,5,45)
define(1645,0,5,35); define(500,0,5,1)
define(117,0,5,1,20); define(723,7,0,1,20,1,true)
Enum={BagIndex={ReagentBag=5}}
C_Item={
    GetItemInfo=function(id)
        if unknown == id then return end
        local d=data[id] or {}
        return "Item "..id,"link",d[5] or 1,50,d[3] or 1,"","",d[4] or 1,"",1,
            d[7] or 0,d[1] or 0,d[2] or 0,d[8] or 0,0,nil,d[6] or false
    end,
    GetItemInfoInstant=function(id)
        if id=="Simple Wood" then return 4470 end
        if type(id)=="number" then
            local d=data[id] or {}
            return id,"","","",1,d[1],d[2]
        end
    end,
    DoesItemExistByID=function(id) return id==279950 or data[id]~=nil end,
    GetItemSpell=function(id) if id==500 then return "Drink",1137 end end,
}
C_Container={
    ContainerIDToInventoryID=function(b) return 19+b end,
    GetContainerNumSlots=function(b) assert(b<=5); return bags[b] and bags[b].size or 0 end,
    GetContainerNumFreeSlots=function(b) return bags[b].free or 0,bags[b].family end,
    GetContainerItemInfo=function(b,i)
        local slot=bags[b][i]
        if slot then return {itemID=slot[1],stackCount=slot[2],hasNoValue=slot[3],
            isBound=slot.bound,isLocked=slot.locked} end
    end,
}
C_TradeSkillUI={GetProfessionInfoBySkillLineID=function() end}
local recipes = {}
-- Most scans model characters who trained every eligible class spell.
local trained = {
    [130]=true,[3561]=true,[10059]=true,[23028]=true,[1706]=true,[21562]=true,[21564]=true,
    [20484]=true,[20739]=true,[20742]=true,[20747]=true,[20748]=true,[21849]=true,[21850]=true,
    [131]=true,[546]=true,[20608]=true,[19752]=true,[25782]=true,[1856]=true,[2094]=true,
    [697]=true,[1122]=true,[18540]=true,
}
C_SpellBook={IsSpellKnown=function(id) return recipes[id] == true or trained[id]==true end}
C_PaperDollInfo={GetInventorySlotInfo=function(name) eq(name,"RangedSlot"); return 18 end}
C_PetInfo={GetPetFoodTypes=function() return {"Meat"} end,
    CanPetEatItem=function(id) return pet and (id==117 or id==723 or id==724) or false end}
function GetInventoryItemID(_,i) return gear[i] end
function GetInventoryItemDurability(i) if i==1 then return condition,100 end end
function UnitClass() return class,class end
local faction = "Alliance"
function UnitFactionGroup() return faction end
function UnitLevel() return level end
function HasPetUI() return pet,pet end
function UnitExists() return pet end
function GetProfessions() return unpack(skills,1,5) end
function GetProfessionInfo(id) return "",nil,300,nil,nil,nil,id end

-- Load the shipping TOCs in dependency order, including the real event handler.
local dependencies={}
local title, saved
for line in io.lines("SwicPreflight/SwicPreflight.toc") do
    title = line:match("^##%s*Title:%s*(.*)") or title
    saved = line:match("^##%s*SavedVariablesPerCharacter:%s*(.*)") or saved
    local required=line:match("^##%s*Dependencies:%s*(.*)") or ""
    for name in required:gmatch("[^,%s]+") do dependencies[name]=true end
end
eq(title,"Preflight - Always ready","WoW AddOns display title")
eq(saved,"SwicPreflightDB","dedicated character settings")
eq(dependencies.SwicUI,true,"WoW must load SwicUI before Preflight")
local events,registered={},{}
function events:SetScript(kind,fn) eq(kind,"OnEvent"); self.dispatch=fn end
function events:RegisterEvent(name) registered[name]=true end
function CreateFrame() return events end
-- Simulate a second addon that owns the generic name and both of its commands.
local otherDB, otherHandler, otherAddon = {}, function() end, {}
PreflightDB, Preflight = otherDB, otherAddon
SLASH_PREFLIGHT1, SLASH_PREFLIGHT2 = "/preflight", "/pf"
SlashCmdList={PREFLIGHT=otherHandler}
local P=wow.loadAddon("SwicPreflight","SwicPreflight")
eq(SlashCmdList.PREFLIGHT,otherHandler,"do not replace another addon's command")
eq(SLASH_SWICPREFLIGHT1,"/pflight","distinct command")
eq(SLASH_SWICPREFLIGHT2,nil,"do not claim generic commands from another addon")

local client = "enUS"
function GetLocale() return client end
for _, lang in ipairs(P.languages) do
    P.setLanguage(lang[1])
    eq(P.locale,lang[1])
    if lang[1] ~= "enUS" then
        local catalog = P.translations[lang[1]]
        local function arguments(text)
            local parts = {}
            for part in text:gmatch("%%[sd%%]") do parts[#parts+1] = part end
            return table.concat(parts)
        end
        for key in pairs(P.translations.plPL) do
            eq(type(catalog[key]), "string", key)
            eq(arguments(catalog[key]),arguments(key),key)
        end
    end
    eq(P.L("Repair to %d%%",80):find("80%s*%%") ~= nil,true)
end
client="esMX"; P.setLanguage(); eq(P.locale,"esES")
client="ptPT"; P.setLanguage(); eq(P.locale,"ptBR")
eq(P.L("Untranslated %s","key"),"Untranslated key")
client="koKR"; P.setLanguage(); eq(P.locale,"enUS")
P.setLanguage("plPL"); eq(P.L("Language"),"Język")
client="enUS"; P.setLanguage()
eq(P.defaults({}).scalePercent,75,"default panel scale")
eq(P.defaults({scalePercent=90}).scalePercent,90,"saved scale")
eq(P.scalePercent("invalid"),75)
eq(P.scalePercent(0),65)
eq(P.scalePercent(200),125)
eq(P.scalePercent(93),95,"snap to five percent")
local db, model, rows
local function reset(c,l)
    class,level,skills,bags,gear,pet,condition,unknown=c,l,{}, {},{},false,100,nil
    db=P.defaults({})
end
local function scan()
    model=P.checklist(P.scan(db.enabled.allConsumables,nil,db),db)
    rows={}
    for _, list in ipairs({model[2],model[3]}) do
        for _,row in ipairs(list) do
            eq(rows[row.key],nil,"duplicate "..row.key)
            rows[row.key]=row
        end
    end
    return model.missing
end
for _, c in ipairs({"WARRIOR","ROGUE","MAGE","PRIEST","SHAMAN","PALADIN","HUNTER","WARLOCK","DRUID"}) do
    for l=1,60 do
        reset(c,l); scan()
        eq(rows.water~=nil,c~="WARRIOR" and c~="ROGUE","water "..c)
        eq(rows.food~=nil,c=="HUNTER" and l>=10)
        eq(rows.i17032~=nil,c=="MAGE" and l>=40)
        eq(rows.i17056~=nil,c=="MAGE" and l>=6 or c=="PRIEST" and l>=34)
    end
end

-- A character can skip trainers. Rank selection is independent for
-- each type of reagent; manually requested items remain unconditional.
do
    local all=trained
    trained={}
    reset("MAGE",60);scan()
    eq(rows.i17031,nil);eq(rows.i17032,nil);eq(rows.i17056,nil);eq(rows.i17020,nil)
    trained[3567]=true;scan();eq(rows.i17031.on,true);eq(rows.i17032,nil)
    db.pack={17032};scan();eq(rows.p17032.on,true)
    trained[11417]=true;scan();eq(rows.i17032,nil);eq(rows.p17032.on,true)
    db.pack={};scan();eq(rows.i17032.on,true)
    reset("DRUID",60);scan();eq(rows.i17038,nil)
    trained[20739],trained[21849]=true,true;scan()
    eq(rows.i17035.on,true);eq(rows.i17038,nil);eq(rows.i17021.on,false);eq(rows.i17026,nil)
    trained[20748],trained[21850]=true,true;scan()
    eq(rows.i17035,nil);eq(rows.i17038.on,true);eq(rows.i17021,nil);eq(rows.i17026.on,false)
    reset("PRIEST",60);trained[21562]=true;scan()
    eq(rows.i17028.on,false);eq(rows.i17029,nil);eq(rows.i17056,nil)
    trained[27681]=true;scan();eq(rows.i17029.on,false);eq(rows.i17028.on,false)
    trained[21564]=true;scan();eq(rows.i17028,nil);eq(rows.i17029.on,false)
    reset("ROGUE",60);trained[1857]=true;scan();eq(rows.i5140.on,true);eq(rows.i5530,nil)
    reset("PALADIN",60);trained[25898]=true;scan();eq(rows.i21177.on,true);eq(rows.i17033,nil)
    reset("SHAMAN",60);trained[546]=true;scan();eq(rows.i17030,nil);eq(rows.i17057,nil);eq(rows.i17058.on,false)
    reset("WARLOCK",60);trained[688]=true;scan();eq(rows.i6265,nil);eq(rows.i5565,nil)
    trained[697]=true;scan();eq(rows.i6265.on,true)
    trained=all
end

-- Forever uses a combat config per spec slot, not the current shapeshift.
do
    reset("DRUID",60)
    local active, groups, staged, fail, hidden, unavailable, calls = 1,1,false,false,false,false,0
    local names = {"", "Raid healing"}
    local points = {{4,31,16},{0,10,41}}
    local reordered, cold = false,false
    local function talentAPI()
        if cold then return {} end
        local trees={{groupID=40,skillLineID=574,displayName="Balance"},
            {groupID=88,skillLineID=134,displayName="Farouche"},
            {groupID=21,skillLineID=573,displayName="Restauration"}}
        if reordered then trees[1],trees[2] = trees[2],trees[1] end
        return trees
    end
    GetNumSpecGroups = function() return groups end
    C_SpecializationInfo = {
        GetActiveSpecGroup=function() return active end,
        GetCombatConfigIDForSpecGroup=function(i) if not hidden then return i+30 end end,
    }
    C_ClassTalents = {GetActiveConfigID=function() return active+30 end}
    C_Traits = {
        GetConfigInfo=function(config)
            if fail then error("not ready") end
            if not unavailable then return {treeIDs={44}, name=names[config-30]} end
        end,
        ConfigHasStagedChanges=function(config) return staged and config==31 end,
        GetGroupDisplayInfoByTreeID=function(tree) assert(tree==44);return talentAPI() end,
        GetGroupCurrencyInfo=function(config,ids)
            calls=calls+1
            assert(table.concat(ids,",")== (reordered and "88,40,21" or "40,88,21"))
            ids={40,88,21}
            local result={}
            for i=3,1,-1 do
                local n=points[config-30][i]
                if n>0 then result[#result+1]={traitNodeGroupID=ids[i],currencyInfos={{spent=n}}} end
            end
            return result
        end,
    }
    local function update()
        P.resetTalents()
        scan()
    end
    scan(); eq(rows.water.on,false,"Feral lead");eq(rows.i17038.on,true,"still carries Rebirth")
    eq(model.buildID,nil);eq(db.enabled.water,nil)
    scan(); eq(calls,1,"do not rescan talent trees on every bag event")
    reordered=true; update(); eq(rows.water.on,false,"Feral is a skill line, not a column number")
    cold=true; update(); eq(rows.water.on,true)
    cold=false; scan(); eq(rows.water.on,false,"retry incomplete talent data")
    local count,which=GetNumSpecGroups,C_SpecializationInfo.GetActiveSpecGroup
    GetNumSpecGroups=function() error("not available during login") end
    update(); eq(rows.water.on,true)
    GetNumSpecGroups=count; C_SpecializationInfo.GetActiveSpecGroup=nil
    update(); eq(rows.water.on,true)
    C_SpecializationInfo.GetActiveSpecGroup=which
    reordered=false; update()
    db.enabled.water=true; scan(); eq(rows.water.on,true,"Feral can opt in")
    db.enabled.water=nil
    groups=2; update()
    eq(model.buildID,1);eq(model.builds[1].active,true);eq(model.builds[1].name,"Farouche")
    eq(model.builds[2].name,"Raid healing")
    local water,rebirth=rows.water.preference, rows.i17038.preference
    assert(water and rebirth);eq(rows.camping.preference,nil)
    db.targets[water]=11; db.enabled[water]=true; db.enabled[rebirth]=false
    scan();eq(rows.water.goal,11);eq(rows.water.on,true);eq(rows.i17038.on,false)
    active=2; update();eq(rows.water.on,true);eq(rows.water.goal,5);eq(rows.i17038.on,true)
    eq(model.buildID,2);eq(model.builds[2].active,true)
    db.enabled[rows.water.preference]=false
    db.talentBuild=1; scan();eq(model.buildID,1);eq(rows.water.goal,11);eq(active,2)
    db.enabled[water]=nil; scan();eq(rows.water.on,false)
    db.enabled.water=true; scan();eq(rows.water.on,true,"inherit previous explicit setting")
    db.talentBuild=99; scan();eq(model.buildID,2);eq(rows.water.on,false);eq(db.talentBuild,99)
    db.enabled.water=nil; db.talentBuild=1
    staged=true; points[1]={40,11,0}; update(); eq(rows.water.on,false,"ignore talent previews")
    staged=false; update();eq(rows.water.on,true,"committed Balance build")
    points[1]={12,12,0}; update();eq(rows.water.on,true,"no unique winner")
    points[1]={0,0,0}; update();eq(rows.water.on,true,"no points assigned")
    points[1]={3,39,9}; hidden=true; active=1; update()
    eq(rows.water.on,false,"fallback reads active only");eq(model.builds[2].name,"Build 2")
    fail=true; update();eq(rows.water.on,true,"API failure is safe")
    fail=false; unavailable=true; update();eq(rows.water.on,true,"uncached configuration")
    unavailable=false; hidden=false
    reset("MAGE",60); update();eq(rows.water.on,true,"middle tree is not always Feral")
    recipes[587]=true; scan()
    eq(rows.mageFood.preference,"spec:1:mageFood")
    db.enabled[rows.mageFood.preference]=false; db.targets[rows.mageFood.preference]=9
    scan(); eq(rows.mageFood.on,false); eq(rows.mageFood.goal,9)
    db.enabled[rows.i17032.preference]=false; scan();eq(rows.i17032.on,false)
    active=2; update();eq(rows.i17032.on,true,"portal setting scoped to first build only")
    eq(rows.mageFood.on,true); eq(rows.mageFood.goal,5)
    recipes[587]=nil
    reset("HUNTER",60);update();assert(rows.food.preference)
    reset("ROGUE",60);update();eq(rows.water,nil)
    C_Traits,C_ClassTalents,C_SpecializationInfo,GetNumSpecGroups=nil,nil,nil,nil
    P.resetTalents()
end

-- The optional-by-ownership sleeping bag is a default-on Camp setting.
do
    reset("ROGUE",30)
    local total, carried = 0, 0
    C_Item.GetItemCount = function(id, bank, uses, reagent, account)
        eq(id,211527); eq(uses,false); eq(reagent,false); eq(account,false)
        return bank and total or carried
    end
    local function visible()
        for _,row in ipairs(model[1]) do if row.key=="i211527" then return true end end
        return false
    end
    scan(); eq(rows.i211527.on,true); eq(rows.i211527.ok,nil,"not owned: no active check"); eq(visible(),false)
    total=1; bags[0]={size=1,[1]={211527,1}}; scan()
    eq(rows.i211527.ok,true,"carried sleeping bag"); eq(visible(),true)
    P.bankOpen=true; bags[0][1]=nil; scan(); eq(rows.i211527.ok,false,"personal bank is not carried")
    eq(rows.i211527.hint,"Collect from your bank")
    P.bankOpen=false; scan(); eq(rows.i211527.ok,false,"client count available with bank closed")
    bags[0][1]={211527,1}; scan(); eq(rows.i211527.ok,true,"withdrawn into bags")
    bags[0][1]=nil; carried=1; scan()
    eq(rows.i211527.ok,nil,"stale carried count is not a banked item"); eq(visible(),false)
    eq(model.loading,true,"inconsistent counts cannot report Ready")
    carried=0; total=0; scan(); eq(rows.i211527.ok,nil,"destroyed or transferred: no phantom check"); eq(visible(),false)
    total=1; bags[0][1]={211527,1}; unknown=211527; scan()
    eq(model.loading,true); eq(rows.i211527.ok,nil,"uncached carried item cannot be ready")
    unknown=nil; db.enabled.i211527=false; scan(); eq(rows.i211527.on,false); eq(visible(),false)
    db.enabled.i211527=true; db.targets.i211527=2; scan(); eq(rows.i211527.ok,true,"unique item ignores quantity")
    eq(rows.i211527.goal,nil); eq(rows.i211527.iconItem,211527); eq(rows.i211527.id,nil)
    db.pack={211527}; scan(); eq(rows.i211527,nil); eq(rows.p211527.ok,true)
    C_Item.GetItemCount=nil
end

-- A stale preference or a class-inspired skin must not change eligibility.
for _, c in ipairs({"WARRIOR","ROGUE"}) do
    reset(c,30)
    db.theme,db.enabled.water,db.enabled.food = "MAGE",true,true
    db.enabled.wrongAmmo,db.enabled.ammo = true,true
    scan()
    eq(rows.water,nil); eq(rows.food,nil)
    eq(rows.ammo.value,nil); eq(rows.wrongAmmo.value,nil)
    db.pack={159}; scan()
    eq(rows.p159.ok,false,"only explicit water goes on the personal checklist")
end
reset("DRUID",30)
db.theme="ROGUE"
UnitPowerType=function() return 3,"ENERGY" end
scan(); eq(rows.water.on,true,"shapeshifted druid still needs water")
db.enabled.water=false; scan(); eq(rows.water.on,false)
UnitPowerType=nil

-- Check actual recommended supplies, not only whether each class can render.
for _,case in ipairs({
    {"DRUID",30,17035,17034,2,true}, {"PRIEST",34,17056,nil,5,true},
    {"MAGE",40,17032,nil,3,true}, {"SHAMAN",30,17030,nil,2,true},
    {"PALADIN",52,21177,nil,10,true}, {"ROGUE",52,8927,8926,5,false},
    {"WARLOCK",10,6265,nil,3,true}, {"WARRIOR",46,13442,5633,2,false},
}) do
    local c,l,id,old,goal,on=unpack(case,1,6)
    reset(c,l-1); scan(); eq(rows["i"..id],nil,c.." before unlock")
    level=l; scan()
    eq(rows["i"..id].goal,goal,c.." target"); eq(rows["i"..id].on,on,c.." default")
    if old then eq(rows["i"..old],nil,c.." replaced tier") end
end
for _,case in ipairs({{1,159},{5,1179},{15,1205},{25,1708},{35,1645},{45,8766},{60,8766}}) do
    local tier,water=P.waterTarget(case[1])
    eq(tier,math.min(45,case[1])); eq(water,case[2])
end

-- Only stock held through a change of recommendation gets a grace period.
do
    define(1205,0,5,15,20); define(1708,0,5,25,20)
    define(3772,0,5,25,20); define(8077,0,5,35,20)
    reset("PRIEST",24)
    db.targets.water=4
    bags[0]={size=5,{1205,1},{159,20}}
    bags[1]={size=2,{1205,2}}
    bags[6]={size=2,{1205,20},{1708,20}}
    scan(); eq(rows.water.value,"3 / 4")
    level=25; scan()
    eq(rows.water.value,"3 / 4","ding keeps the previous drink across stacks")
    eq(rows.water.vendorItems[1],1708); eq(rows.water.hint,"Get 1 x Item 1708")
    db.supplyQuotes={[1205]={cost=5,bundle=1,required=15},[1708]={cost=30,bundle=1,required=25}}
    eq(P.supplyEstimate(rows.water,db),30,"only price the shortfall at the new tier")
    db=P.defaults(db)
    bags[0][3]={1708,1}; scan(); eq(rows.water.ok,true,"old and new combine after reload")
    bags[0][1]=nil; bags[1][1][2]=1; scan()
    eq(rows.water.value,"2 / 4","consume some old stock")
    bags[1][1][2]=8; scan(); eq(rows.water.value,"2 / 4","extra old water cannot extend credit")
    db.enabled.minMax=true; db.ranges.water={warn=2,goal=6}
    db.pack={1708}; db.targets.p1708=2; scan()
    eq(rows.water.topUp,true); eq(rows.p1708.ok,false,"pack still needs its exact item")
    bags[1][1]=nil; scan(); eq(rows.water.ok,false)
    bags[1][1]={1205,5}; scan()
    eq(rows.water.value,"1 / 6","old stock cannot return once depleted")
    level=35; scan(); eq(rows.water.value,"1 / 6","next upgrade keeps only the last tier")
    level=45; scan(); eq(rows.water.value,"0 / 6","two tiers back no longer qualify")

    reset("PRIEST",24)
    bags[0]={size=4,{1205,3},{4470,1}}
    unknown=4470; scan()
    level=25; unknown=nil; scan()
    eq(rows.water.value,"3 / 5","unrelated cache miss before upgrade")
    level=0; scan(); level=25; scan()
    eq(rows.water.value,"3 / 5","unavailable player level cannot wipe credit")
    bags[0][1]=nil; unknown=4470; scan()
    bags[0][1]={1205,3}; unknown=nil; scan()
    eq(rows.water.value,"0 / 5","unrelated cache miss during depletion")

    reset("SHAMAN",34)
    bags[0]={size=3,{1708,2},{4791,1}}; scan()
    level=35; unknown=1708; scan(); eq(model.loading,true)
    unknown=nil; scan(); eq(rows.water.value,"3 / 5","cold cache and equivalent drink survive upgrade")
    bags[0][1]=nil; bags[0][2][2]=3; scan()
    eq(rows.water.value,"1 / 5","credit is per item, not a shared allowance")
    db.enabled.water=false; bags[0][2]=nil; scan()
    db.enabled.water=true; bags[0][2]={4791,3}; scan(); eq(rows.water.value,"0 / 5")

    reset("HUNTER",34)
    bags[0]={size=5,{3772,2},{2288,3},{8077,5},{1205,8}}
    bags[6]={size=1,{3772,99}}
    scan(); eq(rows.water.value,"5 / 5","gifted water counts once, only when usable and carried")
    level=35; scan(); eq(rows.water.value,"10 / 5","gifted water never gets double credit")
    bags[0][1],bags[0][2],bags[0][3]=nil,nil,nil
    scan(); eq(rows.water.value,"0 / 5","no lower-tier purchases on a fresh character")

    reset("MAGE",39)
    recipes={[6127]=true,[990]=true}
    bags[0]={size=3,{3772,3},{1114,3}}
    scan(); level=40; scan(); eq(rows.water.conjure,6127)
    recipes[10138]=true; scan()
    eq(rows.water.hint,"Conjure 2 × Item 8077","rank changes preserve earlier conjured water")
    eq(rows.water.conjure,10138); eq(rows.mageFood.conjure,990)
    eq(P.shoppingTips(rows.water),nil); eq(P.shoppingTips(rows.mageFood),nil)
    level=49; recipes={}; scan()
    recipes={[6127]=true,[10138]=true}; scan()
    eq(rows.water.value,"3 / 5","a cold spellbook cannot replace the highest trained rank")
    recipes[10138]=nil; scan(); recipes[10138]=true; scan()
    eq(rows.water.value,"3 / 5","partial spellbook cannot erase grace")
    bags[0][1]=nil; scan(); eq(rows.water.value,"0 / 5")
    bags[0][1]={3772,3}; scan(); eq(rows.water.value,"0 / 5","do not keep making weaker water")
    recipes={}
end

-- Mage supplies use learned spells, not the innkeeper's tier. Both
-- ordinary and conjured supplies count, but only if they are usable.
do
    reset("MAGE",3); scan()
    eq(rows.water.mage,true); eq(rows.water.vendorItems,nil); eq(rows.water.conjure,nil)
    eq(rows.water.hint,"Pack 5 more")
    level=60; scan()
    eq(rows.water.hint,"Learn Conjure Water"); eq(rows.mageFood,nil)
    local ranks={
        {4,5504,5350,6,587,5349,1}, {10,5505,2288,12,597,1113,5},
        {20,5506,2136,22,990,1114,15}, {30,6127,3772,32,6129,1487,25},
        {40,10138,8077,42,10144,8075,35}, {50,10139,8078,52,10145,8076,45},
        {60,10140,8079,60,28612,22895,55},
    }
    for i,rank in ipairs(ranks) do
        local l,water,drink,m,food,meal,tier=unpack(rank)
        define(drink,0,5,tier,20); define(meal,0,5,tier,20)
        recipes[water],recipes[food]=true,true
        level=l-1;scan();eq(rows.water.conjure,i>1 and ranks[i-1][2] or nil)
        level=m-1;scan();eq(rows.mageFood and rows.mageFood.conjure,i>1 and ranks[i-1][5] or nil)
        level=m;bags[0]={size=3,{drink,3},{meal,2},{meal,2}};bags[6]={size=2,{drink,20},{meal,20}}
        scan()
        eq(rows.water.conjure,water); eq(rows.mageFood.conjure,food)
        eq(rows.water.iconItem,drink); eq(rows.mageFood.iconItem,meal)
        eq(rows.water.hint,"Conjure 2 × Item "..drink); eq(rows.mageFood.hint,"Conjure 1 × Item "..meal)
        eq(rows.water.vendorItems,nil); eq(rows.mageFood.vendorItems,nil)
        eq(P.shoppingTips(rows.water),nil); eq(P.shoppingTips(rows.mageFood),nil)
        bags[0][1][2]=5; bags[0][2][2]=3; scan()
        eq(rows.water.ok,true); eq(rows.mageFood.ok,true)
    end
    recipes[468766]=true; bags[0][1]={231778,5}; scan()
    eq(rows.water.conjure,468766); eq(rows.water.ok,true)
    recipes={ [5505]=true,[597]=true }
    level=15; bags[0]={size=8,{5350,10},{5349,10},{2288,2},{1113,1},{2136,3},{1114,4},{8078,20},{8076,20}}
    scan();eq(rows.water.value,"5 / 5");eq(rows.mageFood.value,"5 / 5")
    define(4541,0,5,5,20)
    bags[0][5],bags[0][6]={1179,3},{4541,4}
    local savedSpell=C_Item.GetItemSpell
    C_Item.GetItemSpell=function(id) if id==4541 then return "Food",434 end end
    unknown=4541; scan(); eq(model.loading,true);eq(rows.mageFood.ok,false)
    unknown=nil; scan(); eq(model.loading,false)
    eq(rows.water.ok,true);eq(rows.mageFood.ok,true,"matching ordinary food effect")
    C_Item.GetItemSpell=savedSpell
    db.enabled.mageFood=false;db.targets.water=8; db=P.defaults(db);scan()
    eq(rows.mageFood.on,false);eq(rows.water.hint,"Conjure 3 × Item 2288")
    level=22; recipes[990]=true; scan()
    eq(rows.mageFood.on,false,"training does not re-enable a dismissed check")
    eq(rows.mageFood.conjure,990)
    class="PRIEST";scan();eq(rows.mageFood,nil);eq(rows.water.vendorItems[1],1205)
    recipes={}
end

reset("WARRIOR",35)
skills={186,356}
scan()
eq(P.shoppingTips(rows.tool2901),"Try a trade supplies vendor.")
eq(P.shoppingTips(rows.pole),"Try a trade supplies vendor.")
reset("HUNTER",35)
gear[18],gear[20],gear[0]=11,16,2512
bags[0]={size=4,{2512,200},{159,20},{1645,5},{117,1}}
bags[1]={size=2,family=1,{2512,200},{2512,199}}
bags[6]={size=1,{117,20}}
scan()
eq(rows.food.ok,false); eq(rows.food.value,"Call pet")
eq(rows.ammo.ok,true); eq(rows.ammo.value,"2 / 2 full","cap progress at quiver size")
pet=true; bags[0][1][2]=199; bags[1][2]={11285,200}; scan()
eq(rows.ammo.ok,false,"over-level arrows"); eq(rows.food.value,"1 / 2","no bank")
eq(rows.ammo.value,"1 / 2 full")
bags[0][1][2]=200; bags[1][2]={2512,200}; gear[18]=12; scan(); eq(rows.ammo.ok,true)
-- Family information can be absent. Inspect the equipped bag, not its contents.
bags[1].family=nil; bags[1].free=1; bags[1][2]=nil
bags[2]={size=3,free=2,{2512,200}}
bags[3]={size=3,free=3,family=8}
scan(); eq(rows.ammo.value,"2 / 2 full"); eq(rows.space.value,"2 / 4","only 7 slots accept ordinary loot")
bags[1].free=0; bags[1][2]={2512,200}; bags[2],bags[3]=nil,nil
scan(); eq(rows.ammo.ok,true)
gear[18]=13; scan(); eq(rows.ammo.ok,false); eq(rows.ammo.value,"No ammo pouch")
bags[1].family=2; gear[20]=17; scan(); eq(rows.ammo.ok,false)
bags[1][1],bags[1][2]={2516,200},{2516,200}; scan(); eq(rows.ammo.ok,true)
eq(rows.wrongAmmo and rows.wrongAmmo.on,true,"wrong ammo enabled by default")
eq(rows.wrongAmmo.ok,false,"full pouch does not hide leftover arrows")
eq(rows.wrongAmmo.value,"200","exclude the mirrored slot")
eq(rows.wrongAmmo.hint,"Arrows with a gun")
gear[18]=14; scan(); eq(rows.ammo.value,nil,"wand")
eq(rows.wrongAmmo.value,nil,"wand ignores both kinds")
gear[18]=15; scan(); eq(rows.ammo.value,nil,"thrown")
eq(rows.wrongAmmo.value,nil,"thrown ignores both kinds")
gear[18]=11; db.enabled.loose=true; db.targets.loose=201; scan()
eq(rows.ammo.value,"200 / 201","do not double count")
eq(rows.wrongAmmo.value,"400","swap to bow includes leftover stacks in specialty bag")
eq(rows.wrongAmmo.hint,"Shot with a bow or crossbow")
bags[5]={size=4,free=3,{723,1}}; scan()
eq(rows.food.ok,true); eq(rows.bank.ok,true); eq(rows.space.value,"0 / 2","ignore reagent bag and quiver")
bags[5][1]={723,2}; scan(); eq(rows.bank.tip,"1x Item 723")
define(724,12,0,1,20)
bags[0][4]={724,5}; scan()
eq(rows.food.value,"2 / 2","quest items are not rations")
eq(rows.bank.ok,true,"ordinary meat is still needed")
db.enabled.food=false; scan(); eq(rows.bank.tip,"2x Item 723")
pet=false; scan(); eq(rows.food.ok,true,"dismissal keeps confirmed rations")
-- Reproduce flight: one pet disappears, but the two portions are still packed.
do
    local getDiet,canEat=C_PetInfo.GetPetFoodTypes,C_PetInfo.CanPetEatItem
    local current="cat"
    function UnitGUID(unit) return unit=="pet" and pet and current or nil end
    reset("HUNTER",35);pet=true
    bags[0]={size=16,free=14,{117,2},{1645,5}}
    scan();eq(rows.food.ok,true)
    local full=model.total
    pet=false;db=P.defaults(db)
    C_PetInfo.CanPetEatItem=function() error("cannot query an absent pet") end
    scan();eq(rows.food.value,"2 / 2","diet survives flight and reload")
    eq(model.missing,0);eq(model.total,full);eq(rows.food.tip,"Last pet diet: Meat")
    bags[0][1][2]=1;scan();eq(rows.food.value,"1 / 2");eq(rows.food.ok,false)
    bags[0][1]=nil;bags[6]={size=1,{117,5}};scan();eq(rows.food.value,"0 / 2")
    define(99998,7,8,1,20,1,true)
    bags[0][1]={99998,2};scan()
    eq(rows.food.unverified,true,"don't guess about new meat with no pet")
    eq(rows.bank.ok,true,"don't bank possible rations")
    bags[0][1]={117,2};scan();eq(rows.food.ok,true)
    C_PetInfo.GetPetFoodTypes=function() return {} end
    pet=true;scan();eq(rows.food.ok,true,"same pet temporarily has no diet data")
    current="fox"
    C_PetInfo.GetPetFoodTypes=function() return {"Fish"} end
    C_PetInfo.CanPetEatItem=function(id) return id==723 end
    scan();eq(rows.food.ok,false,"another pet drops old known foods")
    bags[0][3]={723,2};scan();eq(rows.food.ok,true)
    pet=false;scan();eq(rows.food.value,"2 / 2");eq(rows.food.tip,"Last pet diet: Fish")
    bags[0][3]=nil;scan();eq(rows.food.ok,false,"old pet food cannot satisfy new diet")
    C_PetInfo.GetPetFoodTypes,C_PetInfo.CanPetEatItem=getDiet,canEat
    UnitGUID=nil
    reset("HUNTER",35);scan();eq(rows.food.unverified,true,"another character learns its own diet")
end

-- Progress is measured in stacks, not occupied slots. Rearranging bags
-- must never change the result, even when the last stack is split.
reset("HUNTER",35)
gear[18],gear[20],gear[0]=13,17,2516
bags[1]={size=14,family=2,{2516,185}}
for i=2,14 do bags[1][i]={2516,200} end
bags[0]={size=3,{2512,200}}
bags[6]={size=1,{2516,200}}
scan(); eq(rows.ammo.ok,false); eq(rows.ammo.value,"13 / 14 full")
bags[0][2]={2516,14}
scan(); eq(rows.ammo.ok,false,"one short"); eq(rows.ammo.value,"13 / 14 full")
bags[0][2][2]=15
scan(); eq(rows.ammo.ok,true,"185 + 15 completes the last stack")
eq(rows.ammo.value,"14 / 14 full"); eq(rows.wrongAmmo.ok,false)
bags[0][3],bags[1][2]=bags[1][2],nil
scan(); eq(rows.ammo.ok,true,"moving a stack changes nothing")
bags[1][1],bags[0][2]={2516,200},{2516,200}
scan(); eq(rows.ammo.value,"14 / 14 full")
bags[0],bags[1]={size=1},{size=14,family=2}
scan(); eq(rows.ammo.ok,false); eq(rows.ammo.value,"0 / 14 full")
define(9002,6,3,1,100)
bags[1].size=2
bags[0][1],bags[1][1]={9002,100},{9002,99}
scan(); eq(rows.ammo.ok,false); eq(rows.ammo.value,"1 / 2 full")
bags[1][1][2]=100
scan(); eq(rows.ammo.ok,true,"use the item stack limit, not a constant")
bags[2]={size=1,family=2}
scan(); eq(rows.ammo.ok,false); eq(rows.ammo.value,"2 / 3 full")
unknown=9002; scan(); eq(model.loading,true); eq(rows.ammo.ok,nil,"wait for stack data")
unknown=nil; scan(); eq(rows.ammo.value,"2 / 3 full")
bags[2]=nil
bags[0][1]={2516,200}
scan(); eq(rows.ammo.value,"1 / 2 full","mixed stack limits use the larger capacity")
bags[0][1],bags[1][1]=bags[1][1],bags[0][1]
scan(); eq(rows.ammo.value,"1 / 2 full","bag order cannot affect capacity")
bags[0].size=2; bags[0][2]={9002,100}
scan(); eq(rows.ammo.ok,true,"combined count reaches 400")

-- Count incompatible units across bags even when the refill check is off.
reset("WARRIOR",30)
gear[18]=13
db.enabled.ammo=false
bags[0]={size=3,{2512,17},{11285,4},{2516,5}}
bags[1]={size=1,{2512,3}}
bags[6]={size=1,{2512,200}}
define(9001,6,0,1,200)
bags[2]={size=1,{9001,30}}
local mixed=scan()
eq(rows.wrongAmmo.value,"24","include high-level wrong type, ignore bank and unrelated subclasses")
eq(rows.wrongAmmo.tip:find("20x Item 2512",1,true)~=nil,true,"merged tooltip")
eq(rows.wrongAmmo.tip:find("4x Item 11285",1,true)~=nil,true)
eq(rows.wrongAmmo.tip:find("Item 2516",1,true),nil)
db.enabled.wrongAmmo=false; db=P.defaults(db)
eq(scan(),mixed-1,"saved opt-out")
eq(rows.wrongAmmo.on,false)
db.enabled.wrongAmmo=true
gear[18]=12; scan()
eq(rows.wrongAmmo.value,"5","crossbow flags only shot, not over-level arrows")
gear[18]=nil; scan(); eq(rows.wrongAmmo.value,nil,"empty ranged slot")
gear[18]=13; bags[0][2],bags[1]=nil,nil
unknown=2512; scan()
eq(model.loading,true); eq(rows.wrongAmmo.value,nil,"unresolved item is not an all-clear")
unknown=nil; scan(); eq(rows.wrongAmmo.value,"17")
bags[0][1]=nil; scan(); eq(rows.wrongAmmo.ok,true,"last stray stack removed")
eq(rows.wrongAmmo.value,"Clear")
db.enabled.ammo=true; scan(); eq(rows.ammo.ok,false,"no matching bag still fails refill")
eq(rows.wrongAmmo.ok,true)

-- Spell reagents can be useful to another class without being marked
-- as crafting materials. Keep the player's own, even with alerts off.
do
    define(17057,15,0,1,20,1,false,7)
    define(17058,15,0,1,20,1,false,7)
    reset("HUNTER",35)
    bags[0]={size=16,{17058,1},{17057,3}}
    scan()
    eq(rows.bank.tip,"1x Item 17058\n3x Item 17057","Fish Oil and Shiny Fish Scales")
    eq(rows.bank.value,"Types: 2"); eq(rows.junk.ok,true)
    db.pack={17057}; scan()
    eq(rows.bank.tip,"1x Item 17058","keep the entire Pack list stack")
    unknown=17058; scan()
    eq(model.loading,true); eq(rows.bank.townItems,nil)
    reset("SHAMAN",35)
    bags[0]={size=16,{17058,1},{17057,3},{17030,2}}
    db.enabled.i17030=false; scan()
    eq(rows.bank.ok,true,"optional and disabled class spells still use their reagents")
    level=5; scan(); eq(rows.bank.ok,true,"keep before the spell unlocks")
    for _,owner in ipairs({"MAGE","PRIEST","HUNTER"}) do
        reset(owner,40)
        db.enabled.i17056=false
        bags[0]={size=16,{17056,3},{5175,1},{5060,1},{5633,1},{6265,1}}
        scan()
        eq(rows.bank.ok,owner~="HUNTER","shared Light Feather: "..owner)
        if owner=="HUNTER" then eq(rows.bank.tip,"3x Item 17056","no tools, potions or soul shards") end
    end
end

reset("MAGE",45)
bags[0]={size=8,{17056,5},{8766,2},{8078,2},{1645,20},{500,1},{999,3},{998,3},{4470,2}}
scan()
eq(rows.water.ok,true); eq(rows.water.value,"5 / 5")
eq(rows.junk.tip,"3x Item 999"); eq(rows.bank.tip,"2x Item 4470")
local function search(text)
    return P.searchSettings(P.sections(model[2],true,false),text)
end
eq(rows.camping.on,false); eq(rows.camping.goal,2); eq(rows.i4471,nil)
eq(#search("CaMpFiRe")[1].rows,1,"one campfire bundle")
eq(search("camp 4470")[1].rows[1].key,"camping")
eq(search("tinder")[1].rows[1].key,"camping")
eq(P.defaults({enabled={i4470=true}}).enabled.camping,true)
eq(P.defaults({enabled={i4471=true}}).enabled.camping,true)
eq(P.defaults({enabled={i4471=true,camping=false}}).enabled.camping,false)
eq(P.defaults({targets={i4470=7}}).targets.camping,7)
eq(#search("["),0,"literal search")
eq(#P.searchSettings({{name="Camp",rows={{label="Łódź"}}}},"ŁÓDŹ"),1)
eq(#P.searchSettings({{name="Camp",rows={{label="Раскрывающаяся панель"}}}},"раскрывающаяся"),1)
bags[0][8][2]=6
db.enabled.camping=true; bags[0][6][3]=true; scan()
eq(rows.bank.ok,true,"reserve all six, not just the target"); eq(rows.junk.ok,true)
eq(rows.camping.ok,false); eq(rows.camping.hint,"1× Item 4471")
bags[0][7]={4471,1};scan();eq(rows.camping.ok,true)
db.pack={4470};db.targets.p4470=8;scan()
eq(rows.camping.goal,8);eq(rows.camping.hint,"2× Item 4470")
for _,r in ipairs(model[1]) do assert(r.key~="p4470","avoid duplicate component") end
db.pack={};scan();eq(rows.camping.goal,2)
level=44; scan(); eq(rows.water.value,"21 / 5")
skills[4]=356; gear[16]=6256; scan(); eq(rows.pole.ok,true)
gear[16]=nil; scan(); eq(rows.pole.ok,false)
bags[0][1]={6256,1}; scan(); eq(rows.pole.ok,true)
skills={164,202,129,356,185}; scan()
eq(rows.tool5956.ok,false); eq(rows.tool6219.ok,false); eq(rows.kits.on,false)
eq(search("blacksmithing")[1].children[1].key,164)
-- One parent, independent skills. A shared tool is visible in each
-- eligible profession, but has one target and one checklist entry.
local function sections()
    local groups = P.sections(model[2],true,false)
    local lookup = {}
    for _,g in ipairs(groups) do
        lookup[g.key] = g
        for _,child in ipairs(g.children or {}) do lookup[child.key] = child end
    end
    return lookup
end
local groups = sections()
eq(groups.Tools,nil);eq(groups.Trades,nil)
eq(groups[164].rows[1],rows.tool5956);eq(groups[202].rows[1],rows.tool5956)
eq(groups[129].rows[1].profession,129);eq(rows.kits.profession,185)
eq(rows.i279950.profession,202);eq(rows.pole.profession,356)
local total = 0
for _,child in ipairs(groups.Tradeskill.children) do total=total+#child.rows end
eq(total,#groups.Tradeskill.rows+1)
db.collapsed.Tradeskill=true;db.collapsed[164]=true
local before=model.missing
eq(scan(),before,"collapsing is not disabling")
skills={197,165};scan();groups=sections()
eq(rows.i2320.profession,197);eq(rows.i2320.also,165)
eq(groups[164],nil);eq(groups[202],nil)
skills={171,333};scan();groups=sections()
eq(groups[333].rows[1],rows.rod);eq(groups[171].rows[1],rows.transmute)
skills={};scan();eq(sections().Tradeskill,nil)
skills={393,186}; gear[16]=12709; scan()
eq(rows.tool7005.ok,false); eq(rows.tool2901.ok,false); eq(rows.tool5956,nil)
level=58;scan();eq(rows.tool7005.ok,true)
skills={2941,2946};level=45;gear[16]=260811;scan()
eq(rows.tool5956.ok,true);eq(rows.tool2901.ok,true);eq(rows.tool6219.ok,true)
bags[0][7]=nil; scan()
eq(rows.camping.ok,false,"army knife is not tinder")
skills={333};gear[16]=nil;bags[0][1]={16207,1};scan()
eq(rows.rod.ok,true);eq(rows.rod.label,"Item 16207");eq(rows.rod1,nil)
eq(rows.rod.setting,"Enchanting rod")
local rank
C_TradeSkillUI.GetProfessionInfoBySkillLineID=function() return {skillLevel=rank} end
for _, case in ipairs({
    {1,1,6218},{9,100,6218},{10,99,6218},{10,100,6339},{19,150,6339},
    {20,150,11130},{20,199,11130},{20,200,11145},{34,290,11145},
    {35,289,11145},{35,290,16207},
}) do
    level,rank=case[1],case[2];scan()
    eq(rows.rod.label,"Item "..case[3]);eq(rows.rod.on,true);eq(rows.rod.ok,true)
    eq(rows.rod5,nil,"one toggle")
end
bags[0][1]={6218,1};scan();eq(rows.rod.ok,false,"lower rod")
db.enabled.rod=false;level=60;scan();eq(rows.rod.on,false)
eq(P.defaults({enabled={rod1=false}}).enabled.rod,false)
eq(P.defaults({enabled={rod1=false,rod3=true}}).enabled.rod,true)
do
    reset("WARRIOR",30)
    scan();eq(rows.bandages,nil,"no First Aid")
    skills={2942}
    local previous
    for _,case in ipairs({
        {1,1251},{20,2581},{50,3530},{75,3531},{100,6450},
        {125,6451},{150,8544},{175,8545},{200,14529},{225,14530},
    }) do
        if previous then
            rank=case[1]-1;scan();eq(rows.bandages.id,previous,"previous bandage at "..rank)
        end
        rank=case[1];scan()
        eq(rows.bandages.id,case[2],"usable bandage at "..rank)
        eq(rows.bandages.on,false);eq(rows.bandages.goal,5)
        eq(rows.bandages.profession,129);eq(rows.bandages.setting,"Bandages")
        rank=rank+1;scan();eq(rows.bandages.id,case[2])
        previous=case[2]
    end
    skills={129};rank=124
    db.enabled.bandages=true;db.targets.bandages=7
    bags[0]={size=4,{6450,7},{6451,4},{6451,2},{19066,20}}
    bags[6]={size=1,{6451,20}}
    scan();eq(rows.bandages.ok,true);eq(rows.bandages.id,6450)
    rank=125;db=P.defaults(db);scan()
    eq(rows.bandages.on,true);eq(rows.bandages.value,"6 / 7");eq(rows.bandages.ok,false)
    eq(rows.bandages.label,"Item 6451");eq(search("bandages")[1].children[1].key,129)
    unknown=6451;scan();eq(model.loading,true)
    unknown=nil;bags[0][2][2]=5;scan();eq(rows.bandages.ok,true)
    db.pack={6451};scan();eq(rows.bandages,nil);eq(rows.p6451.carried,7)
    db.pack={};db.enabled.bandages=false;skills={};scan();eq(rows.bandages,nil)
    skills={129};level=60;rank=300;scan();eq(rows.bandages.on,false);eq(rows.bandages.id,14530)
    db=P.defaults({enabled={i6450=true,minMax=true},targets={i6450=9},ranges={i6450={goal=12,warn=4}}})
    scan();eq(rows.bandages.on,true);eq(rows.bandages.goal,12);eq(rows.bandages.warn,4)
    db.enabled.minMax=false;scan();eq(rows.bandages.goal,9)
    db.enabled.bandages=false;db=P.defaults(db);scan();eq(rows.bandages.on,false)
    db=P.defaults({enabled={i6450=true,i14530=false}})
    scan();eq(rows.bandages.on,false,"respect the current tier's saved Off")
    db=P.defaults({enabled={i6450=true,i14530=false},targets={i6450=9,i14530=20}})
    skills={};scan();eq(rows.bandages,nil)
    skills={2942};rank=125;scan()
    eq(rows.bandages.on,true,"a higher tier from before relearning must not override Silk")
    eq(rows.bandages.goal,9);eq(rows.bandages.id,6451)
    rank=300;scan();eq(rows.bandages.on,true);eq(rows.bandages.goal,9)
    db=P.defaults({enabled={i14530=true}})
    rank=1;scan();eq(rows.bandages.on,false)
    rank=300;scan();eq(rows.bandages.on,false,"never reactivate a stale choice later")
end
reset("MAGE",1)
skills={202,171};rank=1;scan()
eq(rows.tool5956,nil);eq(rows.tool6219,nil);eq(rows.transmute,nil)
rank=50;scan();eq(rows.tool6219.on,true);eq(rows.tool10498,nil)
rank=170;level=35;scan();eq(rows.tool10498,nil,"no Adjustor at 170 without a special recipe")
eq(db.enabled.tool10498,nil,"do not spend the one-time unlock early")
rank=174;scan();eq(rows.tool10498,nil)
rank=175;level=19;scan();eq(rows.tool10498,nil)
level=20;scan();eq(rows.tool10498.on,true);eq(db.enabled.tool10498,true,"remember the unlock")
db.enabled.tool10498=false
db=P.defaults(db);rank=225;level=40;scan();eq(rows.tool10498.on,false,"respect Off after reload and skill gain")
skills={};scan();eq(rows.tool10498,nil)
skills={2941,171};rank=170;scan();eq(rows.tool10498,nil)
rank=175;scan();eq(rows.tool10498.on,false,"relearning does not override Off")
for _,case in ipairs({{1293088,125},{1286796,140}}) do
    db=P.defaults({})
    local id,required=case[1],case[2]
    rank=required;level=20;scan();eq(rows.tool10498,nil,"not learned")
    recipes[id]=true
    rank=required-1;scan();eq(rows.tool10498,nil)
    rank=required;level=9;scan();eq(rows.tool10498,nil)
    level=10;scan();eq(rows.tool10498.on,true,"known early recipe")
    db.enabled.tool10498=false
    recipes[id]=nil;rank=175;level=35;scan();eq(rows.tool10498.on,false,"no second unlock")
end
db=P.defaults({enabled={tool10498=false}})
rank=175;scan();eq(rows.tool10498.on,false,"beta 6 opt-out")
db=P.defaults({})
level=20;rank=224;scan();eq(rows.transmute,nil)
rank=225;scan();eq(rows.transmute.on,true)
level=45; rank=274; gear[1]=13503; scan(); eq(rows.transmute.ok,false)
rank=275; scan(); eq(rows.transmute.ok,true)
level=45;rank=300
skills={};skills[4]=2943;bags[0]={size=1,{19970,1}};define(19970,2,20)
rank=40
scan();eq(rows.pole.ok,false,"too little Fishing skill")
gear[1]=123; condition=89; db.targets.repair=90; scan(); eq(rows.repair.ok,false)
condition=90; scan(); eq(rows.repair.ok,true)
do
    local worn, carried, queries = 10023, 105, 0
    local oldTip=C_TooltipInfo
    C_TooltipInfo={
        GetInventoryItem=function(unit,index)
            eq(unit,"player"); eq(index,1); queries=queries+1
            return {repairCost=worn}
        end,
        GetBagItem=function(b,i)
            eq(b,0); eq(i,1); queries=queries+1
            return carried and {repairCost=carried}
        end,
    }
    C_Container.GetContainerItemDurability=function(b,i)
        if b==0 and i==1 then return 0,80 end
    end
    condition=86; gear[1]=19970
    scan(); eq(rows.repair.estimate,10128,"damaged equipped and bagged copies")
    eq(queries,2)
    local damage=rows.repair.restockState.damage
    eq(rows.repair.restockState.damagePoints,94,"all damaged copies, including broken bag gear")
    db.repairQuote={damage=damage,price=9000}
    P.defaults(db)
    eq(db.repairQuote.points,94,"upgrade a saved beta 6 quote")
    scan(); eq(rows.repair.estimate,9000,"use saved price for identical damage")
    condition=85; scan(); eq(rows.repair.estimate,10128,"wear invalidates quote")
    condition=86; gear[1]=123; scan(); eq(rows.repair.estimate,10128,"changed gear invalidates quote")
    condition=85; carried=nil; scan()
    eq(rows.repair.estimate,9096,"price all 95 points, not just the available tooltip or last quote")
    carried=105; worn=0; scan()
    eq(rows.repair.estimate,9096,"continue counting bag wear after a missing equipped price")
    unknown=19970; scan(); eq(rows.repair.estimate,9096,"damage is independent of item names"); unknown=nil
    local tips=C_TooltipInfo
    C_TooltipInfo=nil; bags[0][1]=nil; scan()
    eq(rows.repair.estimate,1436,"recalculate when damaged spare gear leaves bags")
    db.repairQuote={price=1,points=94}; condition=99; scan()
    eq(rows.repair.estimate,1,"round a positive estimate up to at least a copper")
    condition=100; scan(); eq(rows.repair.estimate,nil,"nothing to repair")
    condition=85; db.repairQuote.points=0; scan(); eq(rows.repair.estimate,nil,"zero denominator")
    db.repairQuote={price=0,points=14}; scan(); eq(rows.repair.estimate,nil,"zero quote")
    db.repairQuote=nil; bags[0][1]={19970,1}; C_TooltipInfo=tips
    scan(); eq(rows.repair.estimate,nil,"missing equipped price without a quote")
    worn=10023; carried=nil; scan(); eq(rows.repair.estimate,nil,"no partial estimate")
    db.enabled.repair=false; queries=0; scan(); eq(queries,0)
    C_TooltipInfo=oldTip; C_Container.GetContainerItemDurability=nil
end

reset("MAGE",60)
for _,case in ipairs({
    {129,279968,279940,279951},{164,279944,279988,279955},{165,279978,279941,279945,125},
    {171,279956,279970,279990},{182,279962,279964,279947},{186,279960,279948,279952},
    {197,279973,279943,279959},{202,279950,279949},{333,279976,279985,279987},
    {356,279967,279965,279966},{393,279979,279969,279938},
}) do
    local key = "i"..case[2]
    skills={case[1]}; bags[0]={size=1,{case[3],1}}
    rank=19; scan(); eq(rows[key],nil)
    rank=20; scan(); eq(rows[key].on,false); eq(rows[key].profession,case[1])
    rank=(case[5] or 140)-1; scan(); eq(rows[key].ok,false)
    rank=rank+1; scan(); eq(rows[key].ok,true)
    bags[0][1]={case[4] or 279989,1}
    rank=299;scan();eq(rows[key].ok,false)
    rank=300;scan();eq(rows[key].ok,case[4]~=nil)
    if not case[4] then eq(rows.i279989.ok,true,"workbench is not a bot") end
end
skills={197}; faction="Horde"; scan(); eq(rows.i279973,nil);eq(rows.i279972.profession,197)
faction="Alliance";skills={185};scan();eq(rows.i279982.on,false);eq(rows.i279957.on,false)
skills={202}; db.enabled.i279949=true; bags[0][1]={279950,1};scan()
eq(rows.i279949.ok,false,"do not weaken an explicit Repair Bot request")

-- A percentage tracks bag replacements without writing a fixed target.
reset("WARRIOR",20)
bags[0]={size=16,free=8}
bags[1]={size=8,free=8,family=32}
bags[5]={size=20,free=20}
bags[6]={size=24,free=24}
scan();eq(rows.space.on,true); eq(rows.space.value,"8 / 8");eq(rows.space.ok,true)
eq(db.targets.space,nil);eq(rows.space.hint,nil)
bags[2]={size=1,free=0}
scan();eq(rows.space.value,"8 / 9");eq(rows.space.ok,false)
bags[2]={size=10,free=5}
scan();eq(rows.space.value,"13 / 13");eq(rows.space.ok,true)
db.targets.space=15;db=P.defaults(db);scan();eq(rows.space.value,"13 / 15")
bags[2]=nil;scan();eq(rows.space.goal,15)
db.enabled.space=false;db=P.defaults(db);scan();eq(rows.space.on,false);eq(model.missing,0)
db.targets.space=nil;db.enabled.space=true;scan();eq(rows.space.goal,8)

reset("MAGE",60)
define(118,0,1,1,5); define(4604,0,5,1,20,1,true)
bags[0]={size=7,{117,3},{117,4},{117,10},{159,1},{118,2},{4604,5},{8078,20}}
bags[6]={size=1,{117,1}}
local pantry=P.scan(false)
eq(pantry.supplySlots,5,"food and drink stacks, not pieces, potions, reagents or bank")
eq(pantry.items[117].supplySlots,3); eq(pantry.mergeableSlots,2)
scan();eq(rows.foodSlots.on,true);eq(rows.foodSlots.goal,8);eq(rows.allConsumables.on,true)
eq(rows.foodSlots.value,"7 / 8");eq(rows.foodSlots.ok,true)
bags[0].size=8;bags[0][8]={118,1};scan();eq(rows.foodSlots.value,"8 / 8");eq(rows.foodSlots.ok,true)
bags[0].size=9;bags[0][9]={117,2};scan();eq(rows.foodSlots.value,"9 / 8");eq(rows.foodSlots.ok,false)
db.enabled.foodSlots=false;db=P.defaults(db);scan();eq(rows.foodSlots.on,false)
db.enabled.foodSlots=true;bags[0].size=7;bags[0][8],bags[0][9]=nil,nil
db.enabled.allConsumables=false;db.targets.foodSlots=4;db=P.defaults(db);scan();eq(rows.foodSlots.ok,false);eq(rows.foodSlots.value,"5 / 4")
eq(rows.foodSlots.hint,"Merge stacks: save 2")
db.targets.foodSlots=5;scan();eq(rows.foodSlots.ok,true)
bags[0][1][2]=20;bags[0][2][2]=20
db.targets.foodSlots=4;scan();eq(rows.foodSlots.hint,"Slots over limit: 1")

eq(rows.allConsumables.on,false)
define(13511,0,3,1,20); define(6149,0,1,1,5); define(4306,7,5,1,20,1,true)
bags[0]={size=7,{117,3},{117,4},{13511,1},{6149,2},{6149,2},{159,20},{4306,2}}
scan();eq(rows.foodSlots.value,"3 / 4"); eq(rows.foodSlots.ok,true)
eq(#search("food & drink slots")[1].rows,3,"limit, scope and unit stay together")
db.enabled.allConsumables=true;scan();eq(rows.foodSlots.value,"6 / 4")
eq(rows.foodSlots.label,"Consumable slots"); eq(rows.foodSlots.ok,false)
eq(rows.foodSlots.hint,"Merge stacks: save 2")
eq(P.scan(true).mergeableSlots,2)
db.enabled.countItems=true; scan(); eq(rows.foodSlots.value,"32 / 4")
eq(rows.foodSlots.hint,"Items over limit: 28");eq(rows.foodSlots.tip:find("20× Item 159")~=nil,true)
db.enabled.allConsumables=false;scan();eq(rows.foodSlots.value,"27 / 4")
db.enabled.countItems=false;scan();eq(rows.foodSlots.ok,true)

-- Occupied slots include locked stacks. Merge hints must not combine stacks
-- with different binding rules, different items or a lock in progress.
define(5845,15,0,1,20)
bags[0]={size=5,{117,5,bound=true},{117,5},{117,5,locked=true},{5845,2},{117,20}}
pantry=P.scan(); eq(pantry.supplySlots,5); eq(pantry.mergeableSlots,0)
bags[0][3].locked=false; eq(P.scan().mergeableSlots,1)
bags[0][1].bound=false; eq(P.scan().mergeableSlots,2)

do
    reset("WARRIOR",25)
    -- Forever classifies Crate With Holes and Runed Scroll as Consumable / Other.
    define(5880,0,8,1,1,1,false,0,4)
    define(10621,0,8,15,1,1,false,0,1)
    define(99001,0,8,1,1,1,false,0,1)
    bags[0]={size=6,free=1,{5880,1},{10621,1,bound=true,questID=3513},{117,3},{118,2},{99001,1,bound=true}}
    local oldQuest,oldTip=C_Container.GetContainerItemQuestInfo,C_TooltipInfo
    local oldBind,oldStarts=ITEM_BIND_QUEST,ITEM_STARTS_QUEST
    function C_Container.GetContainerItemQuestInfo(b,i)
        local slot=bags[b][i]
        return {isQuestItem=slot.quest,questID=slot.questID,isActive=slot.active}
    end
    db.targets.foodSlots=3
    scan();eq(rows.foodSlots.value,"3 / 3","skip quest bindings and unaccepted quest starters")
    eq(rows.foodSlots.ok,true);eq(rows.foodSlots.tip:find("Item 5880"),nil)
    eq(rows.foodSlots.tip:find("Item 10621"),nil)
    eq(rows.foodSlots.tip:find("Item 99001")~=nil,true,"ordinary soulbound consumable")
    bags[0][2].questID,bags[0][2].active=nil,true
    db.enabled.countItems=true
    scan();eq(rows.foodSlots.value,"6 / 3","active quest starter")
    bags[0][2].active=nil
    ITEM_BIND_QUEST,ITEM_STARTS_QUEST="Objet de quête","Cet objet permet de lancer une quête"
    local labels={[10621]=ITEM_STARTS_QUEST,[99001]=ITEM_BIND_QUEST}
    C_TooltipInfo={GetItemByID=function(id)
        if labels[id] then return {lines={{},{leftText=labels[id]}}} end
    end}
    scan();eq(rows.foodSlots.value,"5 / 3","localized quest labels without slot flags")
    eq(rows.foodSlots.tip:find("Item 10621"),nil)
    bags[0][6],bags[0].free={117,2,quest=true},0
    db.pack={117};db.targets.p117=5
    db.enabled.allConsumables=false
    scan();eq(rows.foodSlots.value,"3 / 3","only count non-quest copies")
    eq(rows.p117.ok,true,"Pack still sees all five")
    eq(P.scan(false).mergeableSlots,0,"do not suggest merging quest stacks")
    db.enabled.countItems=false
    scan();eq(rows.foodSlots.value,"1 / 3")
    C_Container.GetContainerItemQuestInfo,C_TooltipInfo=oldQuest,oldTip
    ITEM_BIND_QUEST,ITEM_STARTS_QUEST=oldBind,oldStarts
end

-- Forever marks the same Waylaid Crate as both Consumable / Other and a reagent.
do
    reset("HUNTER",30)
    define(248686,0,8,10,5,1,true)
    bags[0]={size=9,{248686,1},{117,2},{117,2},{159,3},{118,1},{279950,1},{99001,1},{500,1},{500,1}}
    scan()
    eq(rows.foodSlots.value,"8 / 8","Waylaid Crate must not take a consumable slot")
    eq(rows.foodSlots.tip:find("248686"),nil)
    eq(rows.bank.tip,"Bank for later: 1x Item 248686")
    db.enabled.countItems=true
    bags[0][1][2]=3
    scan();eq(rows.foodSlots.value,"12 / 8")
    eq(rows.bank.townItems[248686],3)
    db.pack={248686};scan()
    eq(rows.p248686.carried,3);eq(rows.bank.ok,true)
end

reset("WARRIOR",35)
bags[0]={size=12}
for i=1,12 do
    define(8000+i,7,0,1,20,1,true)
    bags[0][i]={8013-i,1}
end
scan(); eq(rows.bank.value,"Types: 12")
eq(rows.bank.hint,"1x Item 8001  + 11")
eq(rows.bank.tip:match("1x Item 8010\n%+%d+$"),"1x Item 8010\n+2","sorted and capped tooltip")
eq(#P.sections(model[1],false,true)[1].rows,2,"only bank and free space need attention")
db.pack={8001,999}; bags[0][12]={999,5}; scan()
eq(rows.junk.ok,true,"protect active pack items")
eq(rows.p8001.ok,false);eq(rows.p999.ok,true)
db.enabled.p999=false; scan(); eq(rows.junk.ok,false,"paused pack items no longer reserved")

local id,n=P.parse("2x |cffffffff|Hitem:279950:0:0|h[Reagent Bot]|h|r","1")
eq(id,279950); eq(n,2)
eq(P.parse("2x [Reagent Bot]","1"),279950)
eq(P.parse("279950","0"),nil); eq(P.parse("999999999999","1"),nil)
eq(P.parse("|Hspell:123|h[Test]|h","1"),nil); eq(P.parse("2512","2"),2512)
for _,input in ipairs({"  [Simple Wood] ","item:4470:0","https://www.wowhead.com/classic/item=4470/simple-wood"}) do
    id,n=P.parse(input,"99999"); eq(id,4470); eq(n,99999)
end
for _,input in ipairs({"","[Uncached item]","0","1234567","0x 4470"}) do
    eq(P.parse(input,"1"),nil,"invalid item or prefix")
end
for _,amount in ipairs({"-1","1.5","100000","many"}) do
    eq(P.parse("4470",amount),nil,"invalid quantity "..amount)
end
reset("MAGE",60)
db.targets.i17032=5; db.pack={17032}; db.targets.p17032=9
scan();eq(rows.i17032,nil);eq(rows.p17032.goal,9)
db.pack={};scan();eq(rows.i17032.goal,5)
reset("WARRIOR",30)
db.enabled.space=false -- isolate the Pack reminder in this two-slot bag
db.pack={279950}; db.targets.p279950=2
bags[0]={size=2,{279950,1},{279950,1}}
eq(scan(),0); bags[0][2]=nil; eq(scan(),1)
db.enabled.p279950=false; eq(scan(),0)
unknown=279950; eq(scan(),1,"unknown cannot mean ready")

-- Real event loop with a fake clock and a panel spy.
local queue,clock,rest,combat,shown,pops={},0,false,false,false,0
local dings=0
P.playReminder=function() dings=dings+1 end
local scans,displays,latest,departing,open=0,0
local readBags=P.scan
function P.scan(...)
    scans=scans+1
    return readBags(...)
end
function GetTime() return clock end
function IsResting() return rest end
function InCombatLockdown() return combat end
local dead=false
function UnitIsDeadOrGhost() return dead end
local flying=false
function UnitOnTaxi() return flying end
C_Timer={After=function(_,fn) queue[#queue+1]=fn end}
local function fire(event,arg)
    assert(registered[event],"missing event registration: "..event)
    events:dispatch(event,arg)
end
local function flush()
    local old=queue
    queue={};clock=clock+1
    for _,fn in ipairs(old) do fn() end
end
local function crossing(value)
    rest=value; fire("PLAYER_UPDATE_RESTING"); flush()
end
local lastTab,resets,peeking=nil,0,false
P.panel=function(_,_,toggle)
    open=toggle
    return {IsShown=function() return shown end,
        IsPeeking=function() return peeking end,
        ClaimDrawer=function()
            local claimed=peeking
            peeking=false
            return claimed
        end,
        IsDeparting=function() return departing end,
        Hide=function() shown,departing=false,false end,
        ResetPosition=function() resets=resets+1 end,
        Display=function(_,state,index,automatic)
            displays,latest=displays+1,state
            if index then shown,departing,lastTab=true,false,index end
            if automatic then pops=pops+1; assert(index==1 and state.missing>0 and not state.loading) end
        end}
end
reset("WARRIOR",1)
db.enabled.space=false -- the following one-slot event fixtures test junk only
SwicPreflightDB=db
fire("PLAYER_LOGIN"); fire("PLAYER_ENTERING_WORLD"); flush()
eq(pops,0,"outdoor login")
eq(displays,1,"initialize drawer bar"); eq(latest.missing,0); eq(shown,false)
crossing(true); crossing(false); eq(pops,0,"ready stays quiet")
bags[0]={size=1,{999,1}}; crossing(true)
eq(latest.missing,1,"bar stays current"); eq(shown,false)
combat=true; crossing(false); eq(pops,0)
bags[0][1]=nil; combat=false; fire("PLAYER_REGEN_ENABLED"); flush()
eq(pops,0,"recheck after combat")
bags[0][1]={999,1}; crossing(true); unknown=999; crossing(false); eq(pops,0)
eq(latest.loading,true,"pending data does not pop")
peeking=true; open(1,true)
eq(shown and peeking,true,"a peek must not consume a pending departure")
unknown=nil; fire("GET_ITEM_INFO_RECEIVED",999); flush(); eq(pops,1)
eq(peeking,false,"a real departure reminder stays open after pointer exit")
peeking=true; SlashCmdList.SWICPREFLIGHT("")
eq(shown and not peeking,true,"manual open converts a peek to a normal drawer")
eq(scans,displays,"one scan and display per drawer update")
shown=false; crossing(true); crossing(false); eq(pops,1,"boundary bounce")
eq(shown,false,"bounce keeps drawer collapsed")
clock=clock+61; crossing(true); crossing(false); eq(pops,2)
shown=false;define(997,7,0,1,20,0,false,2)
bags[0][1]={997,1}; crossing(true);crossing(false)
eq(pops,3,"different junk, same count")
shown=false; db.enabled.exit=false; clock=clock+61; crossing(true); crossing(false)
eq(pops,3,"disabled")
local baseline=scans
bags[0][1]=nil
fire("BAG_UPDATE_DELAYED"); fire("BAG_UPDATE_DELAYED"); fire("PLAYER_EQUIPMENT_CHANGED"); flush()
eq(scans,baseline+1,"coalesced bar refresh"); eq(latest.missing,0); eq(shown,false)
db.enabled.drawer=false
fire("BAG_UPDATE_DELAYED"); crossing(true); crossing(false)
eq(scans,baseline+1,"hidden window stays idle")
db.enabled.exit=true
bags[0][1]={999,1}; crossing(true); crossing(false)
eq(pops,4,"window still opens on exit")
bags[0][1]=nil; fire("BAG_UPDATE_DELAYED"); flush(); eq(latest.missing,0)
departing=true; SlashCmdList.SWICPREFLIGHT("")
eq(shown,true,"slash reopens during takeoff"); eq(departing,false)
departing=true; open()
eq(shown,true,"minimap reopens during takeoff"); eq(departing,false)
SwicPreflight_Toggle(); eq(shown,false,"toggle still closes normally")
SlashCmdList.SWICPREFLIGHT("  ChEcKs  "); eq(lastTab,2)
SlashCmdList.SWICPREFLIGHT("pack"); eq(lastTab,3)
SlashCmdList.SWICPREFLIGHT("reset"); eq(lastTab,1); eq(resets,1)
SwicPreflight_Toggle(); eq(shown,false)
-- Combat only suppresses automatic opens. A player who checks manually
-- has dealt with the queued warning, even if they close before combat ends.
clock=clock+61
bags[0][1]={999,1}
combat=true; crossing(true); crossing(false)
eq(shown,false); eq(pops,4); eq(dings,4)
SwicPreflight_Toggle(); eq(shown,true,"compartment opens in combat")
eq(latest.missing,1); eq(lastTab,1)
bags[0][1]=nil; fire("BAG_UPDATE_DELAYED"); flush()
eq(latest.missing,0,"visible checklist refreshes in combat")
SwicPreflight_Toggle(); eq(shown,false)
db.enabled.drawer=true
open(1); eq(shown,true,"drawer expands in combat")
open(); eq(shown,false)
open(); eq(shown,true,"minimap opens in combat")
open(2); eq(lastTab,2,"gear and minimap settings in combat")
SlashCmdList.SWICPREFLIGHT("pack"); eq(lastTab,3)
SlashCmdList.SWICPREFLIGHT(""); eq(shown,false)
SlashCmdList.SWICPREFLIGHT(""); eq(shown,true,"slash opens in combat")
SwicPreflight_Toggle(); eq(shown,false)
db.enabled.drawer=false
bags[0][1]={999,1}
combat=false; fire("PLAYER_REGEN_ENABLED"); flush()
eq(pops,4,"no second reminder after manual check"); eq(dings,4); eq(shown,false)

-- A cancelled crossing must not pop later, and an arrival is opt-in.
bags[0][1]={999,1}; clock=clock+61
dead=true; crossing(true); crossing(false); dead=false
fire("BAG_UPDATE_DELAYED"); flush(); eq(pops,4,"dead players stay quiet")
combat=true; crossing(true); crossing(false); crossing(true)
combat=false; fire("PLAYER_REGEN_ENABLED"); flush(); eq(pops,4,"returned to rest while in combat")
db.enabled.exit=false;db.enabled.enter=true
crossing(false); crossing(true); eq(pops,5,"opt-in arrival"); eq(shown,true)

baseline=scans
fire("UNIT_PET","party1"); fire("GET_ITEM_INFO_RECEIVED",7777); flush()
eq(scans,baseline,"irrelevant events do not scan")
unknown=17032; eq(P.itemName(17032),"Item #17032"); eq(P.loadingNames[17032],true)
unknown=nil; fire("GET_ITEM_INFO_RECEIVED",17032); flush()
eq(scans,baseline+1); eq(P.loadingNames[17032],nil); eq(P.itemName(17032),"Item 17032")
for _,event in ipairs({"UNIT_PET","PET_BAR_UPDATE","NEW_RECIPE_LEARNED","SKILL_LINES_CHANGED",
    "PLAYER_LEVEL_UP","UPDATE_INVENTORY_DURABILITY"}) do
    baseline=scans
    fire(event,"player"); flush(); eq(scans,baseline+1,event)
end
eq(P.defaults({enabled={confirmActions=true}}).enabled.confirmActions,true)
local learn,memorized,previousDrawer,previousShown=P.learnSupplies,0,db.enabled.drawer,shown
P.learnSupplies=function(m,owner,s)
    eq(owner,db); eq(type(m[1]),"table");eq(type(s.pending),"table")
    memorized=memorized+1
end
db.enabled.drawer=false; shown=false
fire("MERCHANT_SHOW"); fire("MERCHANT_CLOSED"); flush()
eq(memorized,1,"capture even a visit shorter than the refresh delay")
fire("MERCHANT_SHOW"); flush()
eq(memorized,3,"hidden checklist retries prices after opening")
eq(P.merchantOpen,true); eq(P.bankOpen,false)
local interaction=P.interaction
fire("MERCHANT_UPDATE"); fire("PLAYER_MONEY"); flush()
eq(memorized,4,"price change at the same merchant")
fire("MERCHANT_CLOSED"); flush()
eq(memorized,4)
P.learnSupplies,db.enabled.drawer,shown=learn,previousDrawer,previousShown
eq(P.interaction~=interaction,true);eq(P.merchantOpen,false)
fire("BANKFRAME_OPENED"); flush(); eq(P.bankOpen,true);eq(P.merchantOpen,false)
fire("BANKFRAME_CLOSED"); flush();eq(P.bankOpen,false)
baseline=scans
fire("BAG_UPDATE_DELAYED"); fire("PLAYER_LEAVING_WORLD"); flush()
fire("UNIT_PET","player"); flush(); eq(scans,baseline,"no stale scans during transfer")
fire("PLAYER_ENTERING_WORLD"); flush()
eq(scans,baseline+1); eq(pops,5,"same rest state is not a new arrival")
-- An unverifiable diet is not evidence of a shortage. The manual list
-- can still ask to call the pet, without making a blank diet a vendor tip.
reset("HUNTER",35)
SwicPreflightDB=db
shown=false
fire("PLAYER_LOGIN")
bags[0]={size=2,free=1,{1645,5}}
clock=clock+65
crossing(false)
eq(pops,5,"a dismissed pet must not pop the checklist")
eq(latest.missing,1,"do not claim a dismissed pet is fed")
eq(latest[1][1].value,"Call pet")
local diet=C_PetInfo.GetPetFoodTypes
pet=true
C_PetInfo.GetPetFoodTypes=function() return {} end
crossing(true); crossing(false)
eq(pops,5,"a cold pet cache is not a shortage")
eq(latest[1][1].value,"Call pet")
C_PetInfo.GetPetFoodTypes=diet
crossing(true); crossing(false)
eq(pops,6,"active hungry pet")
shown=false; pet=false; bags[0][1]=nil
crossing(true); crossing(false)
eq(pops,7,"a real water shortage still opens the list")
shown=false; flying=true; clock=clock+65
crossing(true); crossing(false)
eq(pops,7,"do not remind on a flight path")
flying=false; fire("BAG_UPDATE_DELAYED"); flush()
eq(pops,7,"no stale in-flight reminder")
crossing(true); crossing(false)
eq(pops,8,"normal reminders resume after landing")
eq(dings,pops,"one chime per automatic reminder and none on refresh")
-- A still-relevant shortage that wasn't opened manually should trigger
-- exactly once when combat ends, regardless of the display mode.
for _,drawer in ipairs({false,true}) do
    shown=false; db.enabled.drawer=drawer; clock=clock+65
    local before=pops
    combat=true; crossing(true); crossing(false)
    eq(shown,false); eq(pops,before); eq(dings,before)
    combat=false; fire("PLAYER_REGEN_ENABLED"); flush()
    eq(shown,true); eq(pops,before+1); eq(dings,before+1)
    fire("BAG_UPDATE_DELAYED"); flush()
    eq(pops,before+1); eq(dings,before+1)
end
-- In floating-window mode the UI can stay hidden throughout the pet call.
reset("HUNTER",35); db.enabled.drawer=false; SwicPreflightDB=db; shown=false
bags[0]={size=16,free=14,{117,2},{1645,5}}
pet=true;unknown=117;fire("PLAYER_LOGIN");fire("PLAYER_ENTERING_WORLD");fire("UNIT_PET","player");flush()
unknown=nil;fire("GET_ITEM_INFO_RECEIVED",117);flush()
pet=false;fire("UNIT_PET","player");flush()
eq(db.lastPet.diet,"Meat","learn without opening the panel")
SlashCmdList.SWICPREFLIGHT("");flush();eq(latest.missing,0,"manual reopen checks the saved diet")
eq(dings,pops,"manual opening is quiet")
local beforeTalent=scans
for _,e in ipairs({"PLAYER_TALENT_UPDATE","TRAIT_CONFIG_UPDATED","TRAIT_CONFIG_LIST_UPDATED",
    "ACTIVE_TALENT_GROUP_CHANGED","ACTIVE_COMBAT_CONFIG_CHANGED"}) do fire(e) end
flush()
eq(scans,beforeTalent+1,"coalesce spec events")
eq(PreflightDB,otherDB,"do not replace another addon's settings")
eq(next(otherDB),nil,"leave the other saved table alone")
eq(Preflight,otherAddon,"keep the other global")
eq(SLASH_PREFLIGHT1,"/preflight")
eq(SLASH_PREFLIGHT2,"/pf")
eq(SlashCmdList.PREFLIGHT,otherHandler)
-- Hidden floating checklists must see both the upgrade and exhaustion.
do
    reset("PRIEST",24); db.enabled.drawer=false; SwicPreflightDB=db; shown=false
    bags[0]={size=16,free=15,{1205,4}}
    fire("PLAYER_LOGIN");fire("PLAYER_ENTERING_WORLD");flush()
    bags[0][1][2]=5;fire("BAG_UPDATE_DELAYED");flush()
    level=25;fire("PLAYER_LEVEL_UP",25);flush()
    eq(shown,false);scan();eq(rows.water.value,"5 / 5","closed panel tracks carried water")
    bags[0][1]=nil;fire("BAG_UPDATE_DELAYED");flush()
    bags[0][1]={1205,5};fire("BAG_UPDATE_DELAYED");flush()
    scan();eq(rows.water.value,"0 / 5","depletion while hidden clears credit")
    eq(dings,pops,"water tracking is silent")
end
-- Exercise clean Forever installs and individually occupied aliases.
local function checkCommands(long, short, installed)
    local env = setmetatable({
        CreateFrame=function() return { SetScript=function() end, RegisterEvent=function() end } end,
        C_AddOns={DoesAddOnExist=function(name) return installed and name == "Preflight" end},
        SlashCmdList={}, SLASH_OTHER1=long, SLASH_OTHER2=short,
    },{__index=_G})
    env._G = env
    setfenv(assert(loadfile("SwicPreflight/Main.lua")),env)("SwicPreflight",P)
    return env
end
local late = checkCommands(nil,nil,true)
eq(late.SLASH_SWICPREFLIGHT1,"/pflight")
eq(late.SLASH_SWICPREFLIGHT2,nil,"defer to an installed Preflight even if it loads later")
local fresh = checkCommands()
eq(fresh.SLASH_SWICPREFLIGHT1,"/pflight")
eq(fresh.SLASH_SWICPREFLIGHT2,"/preflight")
eq(fresh.SLASH_SWICPREFLIGHT3,"/pf")
local partial = checkCommands(nil,"/PF")
eq(partial.SLASH_SWICPREFLIGHT2,"/preflight")
eq(partial.SLASH_SWICPREFLIGHT3,nil)
eq(checkCommands("/preflight").SLASH_SWICPREFLIGHT2,"/pf")
-- Use the real scanner and merchant quote. A gift after the quote
-- must invalidate a purchase, not just change the next displayed total.
do
    reset("PRIEST",24)
    db.targets.water=4
    bags[0]={size=6,{1205,3}}; scan()
    level=25; scan()
    Enum.PlayerInteractionType={Merchant=5}
    MERCHANT_HIGH_PRICE_COST=150000
    MerchantFrame={selectedTab=1,IsShown=function()return true end}
    C_PlayerInteractionManager={IsInteractingWithNpcOfType=function() return true end}
    C_MerchantFrame={GetItemInfo=function(id) return {isPurchasable=true,isUsable=true,stackCount=1,numAvailable=-1,price=id*5} end}
    function GetMerchantNumItems() return 2 end
    function GetMerchantItemID(n) return n==1 and 1205 or 1708 end
    function GetMerchantItemMaxStack(n) return 20 end
    function GetMerchantItemCostInfo() return 0 end
    function GetMoney() return 1000 end
    function UnitGUID() return "merchant" end
    function InRepairMode() return false end
    function SpellIsTargeting()return false end
    function GetCursorInfo()return nil end
    local purchases=0
    function BuyMerchantItem(id,n) purchases=purchases+1;eq(id,2);eq(n,1) end
    P.merchantOpen=true;P.interaction={}
    local first=P.restock(rows.water,db)
    eq(first.id,1708);eq(first.amount,1);eq(first.price,10)
    bags[0][2]={2288,2}
    eq(P.buySupply(rows.water,db,first),false); eq(purchases,0)
    bags[0][2]=nil;scan()
    local retry=P.restock(rows.water,db)
    eq(P.buySupply(rows.water,db,retry),true);eq(purchases,1)
    eq(P.buySupply(rows.water,db,retry),false);eq(purchases,1)
    P.merchantOpen=false; P.interaction=nil
end
print("PASS: "..assertions.." assertions (including all 9 classes x 60 levels)")
