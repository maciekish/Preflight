-- No live inventory calls. Exercise the real scanner, protections and slot dispatch.
local P={}
ITEM_MIN_SKILL="Benötigt %1$s (%2$d)"
ITEM_MIN_LEVEL="Benötigt Stufe %d"
ITEM_SPELL_KNOWN="Bereits bekannt"
SwicUI={scalePercent=function() return 75 end}
for _,file in ipairs({"Language","Supplies","Talents","Waylaid","Inventory","Snooze","Checklist","Town","Actions"}) do
    assert(loadfile("SwicPreflight/"..file..".lua"))("SwicPreflight",P)
end
local bags, db, calls, merchant, bank, tab, combat, targeting, cursor, repairing
local lockedBank, denied, excluded, pending, afterUse, hunter
Enum={BagIndex={ReagentBag=5},BankType={Character=0,Account=1},
    PlayerInteractionType={Merchant=5},BagSlotFlags={ExcludeJunkSell=6}}
function UnitClass() return "",hunter and "HUNTER" or "MAGE" end
function UnitLevel() return 20 end
function GetProfessions() end
function GetInventoryItemID() end
function InCombatLockdown() return combat end
function SpellIsTargeting() return targeting end
function GetCursorInfo() return cursor end
function InRepairMode() return repairing end
function HasPetUI() return true,true end
function UnitExists() return true end
C_PetInfo={GetPetFoodTypes=function() return {"Meat"} end,CanPetEatItem=function(id) return id==723 end}
C_PaperDollInfo={GetInventorySlotInfo=function() return 18 end}
C_PlayerInteractionManager={IsInteractingWithNpcOfType=function(kind)
    assert(kind==Enum.PlayerInteractionType.Merchant)
    return merchant
end}
MerchantFrame={IsShown=function() return merchant end,selectedTab=1}
BankFrame={IsShown=function() return bank end,GetActiveBankType=function() return tab end}
ItemLocation={CreateFromBagAndSlot=function(_,bag,slot) return {bag=bag,slot=slot} end}
C_Bank={
    CanUseBank=function(kind) assert(kind==0); return bank and not lockedBank end,
    IsItemAllowedInBankType=function(kind,location)
        assert(kind==0 and location.bag and location.slot)
        return not denied
    end,
}
C_Item={GetItemInfo=function(id)
    if id==pending then return end
    local quality=id<100 and 0 or 1
    local crafting=id>=200 and id~=17057 and id~=17058
    return "Item "..id,"link",quality,1,1,"","",20,"",1,id==9 and 0 or id==1 and 17 or 1,7,0,1,1,nil,crafting
end}
C_Container={
    GetContainerNumSlots=function(b) assert(b<=5);return bags[b] and #bags[b] or 0 end,
    GetContainerNumFreeSlots=function() return 0,0 end,
    ContainerIDToInventoryID=function(b) return b+19 end,
    GetContainerItemInfo=function(b,s) return bags[b][s] end,
    GetContainerItemQuestInfo=function(b,s) return {isQuestItem=bags[b][s].quest} end,
    GetBackpackSellJunkDisabled=function() return excluded==0 end,
    GetBagSlotFlag=function(b,flag) assert(flag==6); return excluded==b end,
    UseContainerItem=function(b,s,unit,kind,reagent)
        assert(not unit and not reagent)
        local id=bags[b][s].itemID
        assert((merchant and not kind and id<100) or (bank and kind==0 and id>=200))
        calls[#calls+1]={id=id,count=bags[b][s].stackCount}
        if afterUse then afterUse() end
    end,
}
local function stack(id,n)
    return {itemID=id,stackCount=n or 1,quality=id<100 and 0 or 1,isLocked=false,hasNoValue=false}
end
local function rows()
    local result={}
    for _,r in ipairs(P.checklist(P.scan(),db)[2]) do result[r.key]=r end
    return result.junk,result.bank,result.recipes
end
local function reset()
    db=P.defaults({pack={3,201}})
    calls, bags = {}, {[0]={stack(1),stack(2),stack(3),stack(9),stack(100),stack(200),stack(201),stack(17056)},
        [1]={stack(4)}, [5]={stack(202)}, [6]={stack(5),stack(203)}}
    P.merchantOpen,P.bankOpen,merchant,bank,tab=false,false,false,false,0
    combat,targeting,cursor,repairing,lockedBank,denied,excluded,pending,afterUse,hunter=nil,nil,nil,nil,nil,nil,nil,nil,nil,nil
end
reset()
local junk,stash=rows()
assert(junk.saleTotal==19 and junk.actionItems=="1x Item 1\n1x Item 2\n1x Item 4")
assert(not P.townAction(junk,db) and not P.runTownAction(stash,db))
P.merchantOpen=true
assert(not P.runTownAction(junk,db),"stale event without live merchant")
merchant=true
assert(P.townAction(junk,db)=="Sell junk" and not P.townAction(stash,db))
assert(not P.runTownAction(stash,db) and not P.runTownAction({key="repair",on=true},db))
combat=true; assert(not P.runTownAction(junk,db)); combat=nil
cursor="item"; assert(not P.runTownAction(junk,db)); cursor=nil
targeting=true; assert(not P.runTownAction(junk,db)); targeting=nil
repairing=true; assert(not P.runTownAction(junk,db)); repairing=nil
MerchantFrame.selectedTab=2; assert(not P.runTownAction(junk,db),"buyback"); MerchantFrame.selectedTab=1
db.enabled.junk=false; assert(not P.runTownAction(junk,db)); db.enabled.junk=true
pending=1; assert(not P.runTownAction(junk,db)); pending=nil
assert(#calls==0)
assert(P.runTownAction(junk,db) and #calls==3,"only untracked, sellable poor items")
calls={}
bags[0][1].quest=true
bags[0][2].isLocked=true
excluded=1
assert(not P.runTownAction(junk,db))
assert(rows().ok and not rows().saleTotal,"do not quote locked, quest or excluded junk")
bags[0][1].quest=nil
bags[0][1].hasNoValue=true
bags[0][2].isLocked=false
bags[0][2].quality=1
assert(not P.runTownAction(junk,db),"never sell a non-poor or valueless slot")
bags[0][1]=stack(7); bags[0][2]=stack(2,2)
assert(not P.runTownAction(junk,db),"new items and larger stacks require a fresh view")
excluded=0; bags[1][1].isLocked=true
assert(not P.runTownAction(rows(),db) and #calls==0)
reset()
merchant,P.merchantOpen=true,true
bags={[0]={stack(1,7),stack(1),stack(1),stack(1),stack(1),stack(1),stack(1,3)},[1]={stack(1,9)}}
bags[0][2].hasNoValue=true; bags[0][3].hasLoot=true; bags[0][4].quest=true
bags[0][5].isLocked=true; bags[0][6].quality=1
excluded=1
junk=rows()
assert(junk.saleTotal==170 and junk.actionItems=="10x Item 1" and junk.townItems[1]==10)
assert(P.runTownAction(junk,db) and #calls==2 and calls[1].count+calls[2].count==10)
bags={[0]={}}
for id=10,21 do bags[0][#bags[0]+1]=stack(id) end
junk=rows()
assert(junk.saleTotal==12 and junk.tip:find("+2",1,true) and junk.actionItems:find("1x Item 21",1,true))
reset()
merchant,P.merchantOpen=true,true
junk=rows()
afterUse=function() merchant=false end
assert(P.runTownAction(junk,db) and #calls==1,"stop as soon as interaction ends")
reset()
merchant,P.merchantOpen=true,true
junk=rows()
afterUse=function()
    bags[0][2]=stack(201)
    bags[1][1].isLocked=true
end
assert(P.runTownAction(junk,db) and #calls==1,"recheck both the slot ID and its lock just before use")
local use=C_Container.UseContainerItem
local attempted=0
C_Container.UseContainerItem=function() attempted=attempted+1; error("not available") end
bags[1][1].isLocked=false
assert(not P.runTownAction(junk,db) and attempted==1,"stop on an API error, never retry automatically")
C_Container.UseContainerItem=use
reset()
bank,P.bankOpen=true,true
junk,stash=rows()
assert(stash.actionItems=="1x Item 200\n1x Item 202")
assert(P.townAction(stash,db)=="Stash reagents" and not P.townAction(junk,db))
tab=1; assert(not P.runTownAction(stash,db),"never use account bank"); tab=0
lockedBank=true; assert(not P.runTownAction(stash,db)); lockedBank=nil
denied=true; assert(not P.runTownAction(stash,db)); denied=nil
bank=false; assert(not P.runTownAction(stash,db),"stale bank event"); bank=true
assert(P.runTownAction(stash,db) and #calls==2,"skip class supplies, personal items and bank contents")
bags={[0]={stack(1205)}}
junk,stash=rows()
assert(stash.ok and not P.runTownAction(stash,db),"active drinking water beats reagent classification")
db.enabled.water=false
junk,stash=rows()
assert(P.runTownAction(stash,db) and calls[3].id==1205)
reset()
bank,P.bankOpen,hunter=true,true,true
bags={[0]={stack(723,3)}}
junk,stash=rows()
assert(not stash.ok and not P.runTownAction(stash,db),"do not split a reserved pet-food stack")
assert(not stash.actionItems and not P.townAction(stash,db))
bags[0]={stack(723,2),stack(723)}
junk,stash=rows()
assert(stash.actionItems=="1x Item 723")
assert(P.runTownAction(stash,db) and #calls==1 and calls[1].count==1,"deposit only the spare stack")
db.pack={723}
assert(not P.runTownAction(stash,db),"newly protected items win over a stale action")
reset()
hunter=true
bags={[0]={stack(17058),stack(17057,3),stack(17058)}}
bags[0][3].quest=true
junk,stash=rows()
assert(junk.ok and stash.tip=="3x Item 17057","skip quest reagents even before reaching a bank")
assert(not P.runTownAction(stash,db))
bank,P.bankOpen=true,true
junk,stash=rows()
assert(stash.actionItems=="3x Item 17057" and #calls==0)
bags[0][2].quest=true
assert(not P.runTownAction(stash,db),"new quest takes precedence over a stale bank click")
bags[0][2].quest=nil
db.pack={17057}
assert(not P.runTownAction(stash,db),"honor a new Pack list reserve before stashing spell reagents")
db.pack={}
db.enabled.bank=false
assert(not P.runTownAction(stash,db))
db.enabled.bank=true
assert(P.runTownAction(stash,db) and #calls==1 and calls[1].id==17057 and calls[1].count==3)
-- A kept item must disappear from every total and from the fresh
-- transaction, even if the player saw the unfiltered offer first.
reset()
merchant,P.merchantOpen=true,true
bags[0][2]=stack(1,3)
junk,stash=rows()
assert(junk.keepOptions and junk.keepOptions[1].count==4 and not junk.keepOptions[3])
local old=junk
P.keepItem(db,junk.keepOptions[1],"always")
junk,stash=rows()
assert(junk.saleTotal==1 and not junk.townItems[1] and junk.actionItems=="1x Item 4")
assert(P.runTownAction(old,db) and #calls==1 and calls[1].id==4)
bags[0][1],bags[0][2]=stack(7),stack(8)
rows()
bags[0][1],bags[0][2]=stack(1),stack(1)
junk=rows()
assert(db.ignored[1] and not junk.townItems[1],"future pickups of an ignored item stay protected")
db.ignored[1]=nil
junk=rows();assert(junk.townItems[1]==2 and junk.saleTotal==35)
P.keepItem(db,junk.keepOptions[1],"logout")
bags[0][1].isLocked,bags[0][2].isLocked=true,true
rows()
bags[0][1].isLocked,bags[0][2].isLocked=nil,nil
junk=rows()
assert(junk.kept and not junk.townItems[1],"a temporary lock must not unprotect a sale")
P.keepItem(db,junk.keepOptions[1],nil)
merchant,P.merchantOpen=false,false
P.bankOpen,bank=true,true
calls={}
local now=0
function time() return now end
local timer
C_Timer={After=function(delay,fn) assert(delay==600);timer=fn end}
P.snoozeInit(db,function() end)
junk,stash=rows()
local before=stash
assert(stash.keepOptions[200] and stash.keepOptions[202] and not stash.keepOptions[201])
P.keepItem(db,stash.keepOptions[200],"ten")
junk,stash=rows()
assert(stash.townItems[202] and not stash.townItems[200] and stash.kept)
assert(P.runTownAction(before,db) and #calls==1 and calls[1].id==202)
now=600;timer()
junk,stash=rows()
assert(stash.townItems[200] and not stash.kept)
P.keepItem(db,stash.keepOptions[200],"logout")
bags[0][6].isLocked=true;rows();bags[0][6].isLocked=nil
bags[0][6].quest=true;rows();bags[0][6].quest=nil
junk,stash=rows()
assert(stash.kept and not stash.townItems[200],"locked and quest stacks retain their exception")
pending=200;rows();pending=nil
junk,stash=rows()
assert(stash.kept and not stash.townItems[200],"cold cache must not remove an exception")
bags[0][6]=stack(212);rows()
bags[0][6]=stack(200);junk,stash=rows()
assert(not stash.kept and stash.townItems[200],"clearing the item ends its temporary exception")
print("PASS: explicit merchant and character-bank actions, reserved items and stale interactions")

-- Forever class 9. The tooltip follows the client language, not Preflight's.
reset();bank,P.bankOpen=true,true
local rank,profession,level=75,2941,19
C_SpellBook={IsSpellKnown=function() return false end}
function GetProfessions() if profession then return nil,2 end end
function GetProfessionInfo(i) assert(i==2);return "Ingenieurskunst",nil,rank,nil,nil,nil,profession end
function UnitLevel() return level end
C_TradeSkillUI={GetProfessionInfoBySkillLineID=function() end}
local records={
    [4408]={3,"Ingenieurskunst",75}, [13310]={3,"Ingenieurskunst",180},
    [2598]={2,"Schneiderei",25}, [16083]={9,"Angeln",125,20},
    [275598]={1,"Schmiedekunst",285}, [273097]={0,"Bergbau",140}, [11111]={0,"",0},
}
local normal=C_Item.GetItemInfo
function C_Item.GetItemInfo(id)
    local r=records[id]
    if not r then return normal(id) end
    return "Recipe "..id,"link",1,1,r[4] or 0,"","",1,"",1,500,9,r[1],0,0,nil,true
end
local unusable
function C_Item.IsUsableItem(id) return id~=unusable end
Enum.TooltipDataLineType={NestedBlock=19,UsageRequirement=43}
Enum.TooltipDataUsageRequirementType={NotAlreadyKnown=14}
C_TooltipInfo={GetBagItem=function(b,s)
    local info=bags[b][s]
    local r=assert(records[info.itemID])
    if info.noTip then return end
    local lines={{leftText="Benötigt "..r[2].." ("..r[3]..")",type=43,requirementType=2}}
    if info.known then lines[#lines+1]={leftText=ITEM_SPELL_KNOWN} end
    if info.blocked then lines[#lines+1]={type=43,leftColor={r=1,g=.12,b=.12},leftText="Spezialisierung"} end
    lines[#lines+1]={type=19}
    lines[#lines+1]={leftText=ITEM_SPELL_KNOWN}
    return {lines=lines}
end}
local function recipes(...)
    bags={[0]={}}
    for _,id in ipairs({...}) do table.insert(bags[0],stack(id)) end
    return select(3,rows())
end
local row=recipes(4408,13310,2598,11111)
assert(row and row.on and not row.ok and row.value=="Types: 3","one check for all actionable profession recipes")
assert(row.tip:find("Learn: Recipe 4408") and row.tip:find("Bank for later: Recipe 13310")
    and row.tip:find("Ingenieurskunst") and row.tip:find("Sell or auction: Recipe 2598"))
assert(row.iconItem==4408 and row.hint=="Learn: 1 · Bank: 1 · Sell: 1" and not row.tip:find("11111"))
junk,stash=rows()
assert(junk.ok and stash.ok and row.actionItems=="1x Recipe 13310","recipe instructions separate from junk and materials")
local button=P.action(row,db)
assert(button.icon=="stash" and not button.disabled and button.tip=="Bank recipes\n1x Recipe 13310")
assert(#calls==0 and P.execute(row,db,button) and #calls==1 and calls[1].id==13310)
assert(not P.execute(row,db,button),"one click cannot be replayed")
rank=180
assert(not P.runTownAction(row,db),"do not bank a newly learnable recipe")
rank=75;profession=nil
assert(not P.runTownAction(row,db),"do not bank after unlearning the profession")
profession=2941
P.keepItem(db,row.keepOptions[13310],"logout")
assert(not P.runTownAction(row,db))
P.keepItem(db,row.keepOptions[13310],nil)
db.pack={13310};assert(not P.runTownAction(row,db))
db.pack={};db.enabled.recipes=false;assert(not P.runTownAction(row,db))
assert(not recipes(4408).on)
db.enabled.recipes=true
row=recipes(13310)
P.keepItem(db,row.keepOptions[13310],"always")
assert(not P.runTownAction(row,db));db.ignored[13310]=nil
for _,field in ipairs({"quest","isLocked","hasLoot","noTip","known"}) do
    bags[0][1][field]=true
    assert(not P.runTownAction(row,db),"revalidate recipe "..field)
    bags[0][1][field]=nil
end
assert(#calls==1)
tab=1;assert(not P.runTownAction(row,db));tab=0
bank,P.bankOpen=false,false;merchant,P.merchantOpen=true,true
assert(not P.runTownAction(row,db))
row=recipes(2598)
assert(not row.townItems and not P.runTownAction(row,db))
bags[0][1].isBound=true
assert(select(3,rows()).tip=="Sell to vendor: Recipe 2598")
bags[0][1].hasNoValue=true;assert(not select(3,rows()).value)
bags[0][1].isBound=false;assert(select(3,rows()).tip=="Auction: Recipe 2598")
row=recipes(4408);bags[0][1].known=true
assert(select(3,rows()).tip=="Sell or auction: Recipe 4408","already learned")
bags[0][1].known=false;bags[0][1].blocked=true
assert(not select(3,rows()).value,"no Learn for missing specialization")
unusable=4408;assert(not recipes(4408).value);unusable=nil
rank=74;assert(recipes(4408).townItems[4408]);rank=75
assert(not recipes(4408).townItems and #calls==1)
profession,rank=356,125
row=recipes(16083)
assert(row.townItems[16083] and row.tip:find("Benötigt Stufe 20"),"show the unmet level, not a satisfied skill")
level=20
assert(recipes(16083).tip=="Learn: Recipe 16083","Expert Fishing requires both level and skill")
profession,rank=164,280
assert(recipes(275598).townItems[275598],"Forever mislabels these plans as leatherworking")
profession,rank=186,140
assert(recipes(273097).tip=="Learn: Recipe 273097","Mining blueprints use the book subclass")
profession,rank=2941,75
row=recipes(4408,4408)
assert(row.tip=="Learn: Recipe 4408","learn one copy before advising on extras")
bank,P.bankOpen=true,true;merchant,P.merchantOpen=false,false
row=recipes(13310)
P.snooze(db,row,"logout")
for _,field in ipairs({"isLocked","noTip"}) do
    bags[0][1][field]=true
    local state=P.scan(true,nil,db)
    local model=P.checklist(state,db)
    assert(model.loading or select(3,rows()).snooze,"don't silently complete a transiently unavailable check")
    assert(db.snoozes.recipes and not P.runTownAction(row,db))
    bags[0][1][field]=false
    assert(select(3,rows()).snooze=="logout","temporarily unavailable recipes must retain a snooze")
end
P.snooze(db,row,nil)
assert(P.runTownAction(row,db),"deposit once unlocked, loaded and no longer snoozed")
assert(not recipes().value,"no empty check without recipes")
print("PASS: learn, bank or sell advice, profession and level changes, holds and fresh bank clicks")

-- Waylaid Crates use one complete bundle. The row, stash preview and
-- last-moment rescan must agree even as materials arrive or disappear.
reset()
bank,P.bankOpen=true,true
level,profession=35,nil
local spells={}
function UnitFactionGroup() return "Horde" end
function C_Item.GetItemSpell(id)
    if id==248686 then return "Stock Crate",1247430 end
end
function C_Item.GetItemInfo(id)
    if id==pending then return end
    if not P.waylaid[id] then return normal(id) end
    local min=10
    if id>=248711 or (id>=248695 and id<=248699) then min=35
    elseif id>=248708 or (id>=248690 and id<=248694) then min=20 end
    return "Item "..id,"link",1,1,min,"","",5,"",1,0,0,8,0,0,nil,false
end
C_SpellBook.IsSpellKnown=function(id) return spells[id]==true end
local function crates(...)
    bags={[0]={...}}
    local _,r=rows()
    return r
end
local herb=248686
local stale=crates(stack(herb),stack(3356,9),stack(2453,1))
assert(stale.tip:find("Bank for later: 1x Item 248686") and stale.townItems[herb],"never mix different herbs")
bags[6]={stack(3356)}
assert(select(2,rows()).townItems[herb],"bank stock cannot complete a bundle")
bags[1]={stack(3356)}
assert(P.runTownAction(stale,db) and #calls==1 and calls[1].id==2453,"new bundle and its crate protected")
local r=select(2,rows())
assert(r.tip:find("Fill with 10 × Item 3356") and r.actionItems=="1x Item 2453")
assert(not r.townItems[herb] and not r.townItems[3356])
r=crates(stack(herb),stack(3820,10))
assert(r.crateOnly and not r.ok and not r.townItems and not P.action(r,db) and not P.runTownAction(r,db))
assert(r.keepOptions[herb])
P.keepItem(db,r.keepOptions[herb],"logout")
assert(select(2,rows()).townItems[3820],"held crate does not reserve materials")
db.snoozes={}
db.ignored[herb]="Crate";assert(select(2,rows()).townItems[3820]);db.ignored={}
db.pack={3820};assert(select(2,rows()).townItems[herb],"respect the Pack list");db.pack={}
pending=3820
assert(not select(2,rows()).townItems and not P.runTownAction(stale,db))
pending=nil
r=crates(stack(herb,2),stack(3356,10))
assert(r.tip:find("Fill with 10") and r.tip:find("Bank for later: 1x") and not r.townItems,
    "do not move a whole stack with one fillable crate")
r=crates(stack(herb),stack(herb),stack(3356,10))
assert(r.townItems[herb]==1 and P.runTownAction(r,db) and #calls==2 and calls[2].id==herb)
level=9
assert(crates(stack(herb),stack(3356,10)).townItems[herb],"respect the crate level")
level=35
assert(crates(stack(248549)).tip:find("Read the label"))

-- Having the profession without the recipe is insufficient. A partial
-- stock of finished bolts reduces the cloth required to complete the set.
profession=2948
local fabric=248705
assert(crates(stack(fabric),stack(2997,2),stack(2592,12)).townItems[fabric])
spells[2964]=true
assert(crates(stack(fabric),stack(2997,2),stack(2592,11)).townItems[fabric])
r=crates(stack(fabric),stack(2997,2),stack(2592,12))
assert(r.crateOnly and r.tip:find("Craft 4 × Item 2997\nFill with 6 × Item 2997"))
r=crates(stack(fabric),stack(2592,18),stack(4305,10))
assert(not r.tip:find("Craft") and r.townItems[2592]==18 and not r.townItems[4305],"finished bundle first")
r=crates(stack(fabric),stack(248688),stack(2592,20))
assert(r.townItems[fabric] and not r.townItems[248688] and not r.townItems[2592],"no double-use of wool")
spells[2963]=true
r=crates(stack(248684),stack(248702),stack(2589,40),stack(2318,20))
assert(r.crateOnly and r.tip:find("Fill with 20 × Item 2318") and r.tip:find("Craft 20 × Item 2996")
    and not P.runTownAction(r,db),"save the linen for bolts and fill Textiles with leather")
r=crates(stack(248702),stack(248684),stack(2318,20),stack(2589,40))
assert(r.crateOnly and not r.townItems,"decisions must not depend on slot order")
profession=nil
assert(crates(stack(fabric),stack(2592,18)).townItems[fabric],"unlearned tailoring")

profession=2946
spells={[2657]=true,[3304]=true,[2659]=true}
r=crates(stack(248703),stack(2770,5),stack(2771,5))
assert(r.crateOnly and r.tip:find("Craft 5 × Item 2840\nCraft 5 × Item 3576\nCraft 10 × Item 2841"))
assert(crates(stack(248703),stack(2770,5),stack(2771,4)).townItems[248703])
spells[3304]=false
assert(crates(stack(248703),stack(2770,5),stack(2771,5)).townItems[248703])
profession=2941
C_TradeSkillUI.GetRecipeInfo=function(id) return {learned=id==12584} end
r=crates(stack(248707),stack(3577,15))
assert(r.crateOnly and r.tip:find("Craft 45 × Item 10558"))
assert(r.tip:find("Missing: Item 5956, Item 6219"),"show missing engineering tools")
local equip,durability,instant=GetInventoryItemID,GetInventoryItemDurability,C_Item.GetItemInfoInstant
function GetInventoryItemDurability() end
C_Item.GetItemInfoInstant=function() end
function GetInventoryItemID(_,slot) if slot==16 then return 5956 end end
r=crates(stack(248707),stack(3577,15),stack(6219))
assert(r.tip:find("Craft 45") and not r.tip:find("Missing"),"carried and equipped tools count")
GetInventoryItemID,GetInventoryItemDurability,C_Item.GetItemInfoInstant=equip,durability,instant
level=45
assert(not crates(stack(248707),stack(3577,15),stack(260811)).tip:find("Missing"))
level=35
assert(crates(stack(248707),stack(3577,14)).townItems[248707])
local professions,info=GetProfessions,GetProfessionInfo
function GetProfessions() return 1,2 end
function GetProfessionInfo(i)
    if i==1 then return "Mining",nil,75,nil,nil,nil,2946 end
    return info(i)
end
spells={[2657]=true,[3922]=true}
r=crates(stack(248704),stack(2770,14),stack(2840,2),stack(5956))
assert(r.tip:find("Craft 14 × Item 2840\nCraft 16 × Item 4359\nFill with 16 × Item 4359"))
assert(not r.townItems,"reserve all ore and bars for the bolts")
spells[2657]=false
assert(select(2,rows()).townItems[248704],"cannot smelt the missing bars")
GetProfessions,GetProfessionInfo=professions,info
profession=nil
r=crates(stack(248685),stack(10938,12))
assert(r.crateOnly and r.tip:find("Combine 12 × Item 10938") and not r.tip:find("Craft"))
assert(crates(stack(248685),stack(10938,11)).townItems[248685])
r=crates(stack(herb),stack(210),stack(211),stack(212),stack(213),stack(214),stack(215),
    stack(216),stack(217),stack(218),stack(219),stack(220))
assert(r.tip:find("Bank for later: 1x Item 248686"),"keep crate advice visible on a long bank list")
local types,bundles=0,0
for crate,choices in pairs(P.waylaid) do
    if #choices>0 then types=types+1 end
    for i=1,#choices,2 do
        local id,n=choices[i],choices[i+1]
        r=crates(stack(crate),stack(id,n))
        assert(r.crateOnly and r.tip:find("Fill with "..n.." × Item "..id) and not r.townItems,crate)
        assert(crates(stack(crate),stack(id,n-1)).townItems[crate],crate)
        bundles=bundles+1
    end
end
assert(types==30 and bundles==96)
print("PASS: all 96 Waylaid bundles, crafting, holds, levels and stale bank clicks")
