-- Real inventory and checklist logic; no spell casts or item actions are available.
local P={}
SwicUI={scalePercent=function() return 75 end}
ITEM_SOULBOUND="Seelengebunden"
ITEM_DISENCHANT_ANY_SKILL="Entzauberbar"
ITEM_DISENCHANT_NOT_DISENCHANTABLE="Kann nicht entzaubert werden"
ITEM_DISENCHANT_MIN_SKILL="Entzaubern benötigt %1$s (%2$d)"
for _,file in ipairs({"Language","Supplies","Talents","Waylaid","Inventory","Checklist"}) do
    assert(loadfile("SwicPreflight/"..file..".lua"))("SwicPreflight",P)
end
local skill, known, calls=100,true,0
local bags={}
local db=P.defaults({pack={110}})
function UnitClass() return "", "MAGE" end
function UnitLevel() return 40 end
function GetProfessions() if skill then return 1 end end
function GetProfessionInfo() return "Enchanting",nil,skill,nil,nil,nil,2940 end
function GetInventoryItemID(_,i) if i==2 then return 111 end end
function GetInventoryItemDurability() end
C_PaperDollInfo={GetInventorySlotInfo=function() return 18 end}
C_SpellBook={IsSpellKnown=function(spell) return spell==13262 and known end}
C_TradeSkillUI={GetProfessionInfoBySkillLineID=function() end}
C_EquipmentSet={
    CanUseEquipmentSets=function() return true end,
    GetEquipmentSetIDs=function() return {40} end,
    GetItemIDs=function(set) assert(set==40); return {[12]=112} end,
}
Enum={BagIndex={ReagentBag=5}}
ItemLocation={CreateFromBagAndSlot=function(_,bag,slot) return {bag=bag,slot=slot} end}
C_Item={
    GetItemInfo=function(id)
        local quality=({[102]=3,[103]=4,[115]=1,[116]=5})[id] or 2
        local class=({[103]=2,[114]=7})[id] or 4
        local equip=id==117 and "INVTYPE_BODY" or "INVTYPE_HEAD"
        return "Item "..id,"link",quality,24,15,"","",1,equip,1,20,class,1,1,1,nil,false
    end,
    GetItemInfoInstant=function() return nil,nil,nil,nil,nil,4,1 end,
    IsCosmeticItem=function(id) return id==118 end,
    CanBeRefunded=function(loc) return bags[loc.slot].itemID==119 end,
}
C_Container={
    GetContainerNumSlots=function(b) assert(b<=5); return b==0 and #bags or 0 end,
    GetContainerNumFreeSlots=function() return 0,0 end,
    GetContainerItemInfo=function(_,s) return bags[s] end,
    GetContainerItemQuestInfo=function(_,s) return {isQuestItem=bags[s].quest} end,
}
C_TooltipInfo={GetBagItem=function(b,s)
    calls=calls+1
    assert(b==0)
    local info=bags[s]
    if info.noTip then return end
    local lines={}
    for _,text in ipairs(info.lines) do lines[#lines+1]={leftText=text} end
    return {lines=lines}
end}
local function add(id,...)
    local info={itemID=id,itemName="Gear "..id,stackCount=1,isBound=true,
        lines={ITEM_SOULBOUND,ITEM_DISENCHANT_ANY_SKILL}}
    if select("#",...)>0 then info.lines={...} end
    bags[#bags+1]=info
    return info
end
local function scan()
    local model=P.checklist(P.scan(),db)
    local found,visible
    for _,row in ipairs(model[2]) do if row.key=="disenchant" then found=row end end
    for _,row in ipairs(model[1]) do if row.key=="disenchant" then visible=row end end
    return found,visible
end

add(101)
add(101).isBound=false
add(101).itemName="Gear 101 of the Eagle"
add(102,ITEM_SOULBOUND,"Entzaubern benötigt Verzauberkunst (100)")
add(103)
add(104,ITEM_SOULBOUND,"Entzaubern benötigt Verzauberkunst (101)")
add(105,"Account",ITEM_DISENCHANT_ANY_SKILL)
add(106,ITEM_SOULBOUND,ITEM_DISENCHANT_ANY_SKILL,ITEM_DISENCHANT_NOT_DISENCHANTABLE)
add(107,ITEM_SOULBOUND)
add(108).isLocked=true
add(109).quest=true
add(110)
add(112)
add(113).noTip=true
for id=114,119 do add(id) end
skill=nil
assert(not scan() and calls==0)
skill=100; known=false
assert(not scan() and calls==0)
known=true
local row,visible=scan()
assert(row and row==visible and row.on and not row.ok and not row.townItems)
assert(row.tip=="1x Gear 101\n1x Gear 101 of the Eagle\n1x Gear 102\n1x Gear 103",row.tip)
db.enabled.disenchant=false
row,visible=scan()
assert(row and not row.on and not visible)
db=P.defaults(db)
assert(not scan().on)
bags={}
db.enabled.disenchant=true
assert(scan().ok)
add(121);add(121)
assert(scan().tip=="2x Gear 121")
print("PASS: enchanter-only reminder, soulbound slots, skill, quest, set and pack exclusions")
