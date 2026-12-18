local P={L=string.format,merchantOpen=true,interaction={}}
local price,money,repairing,possible=123,200,false,true
MerchantFrame={IsShown=function() return true end,selectedTab=1}
Enum={PlayerInteractionType={Merchant=5}}
C_PlayerInteractionManager={IsInteractingWithNpcOfType=function() return true end}
function SpellIsTargeting() return false end
function CanMerchantRepair() return true end
function InRepairMode() return repairing end
function GetCursorInfo() end
function GetMoney() return money end
function GetRepairAllCost() return price,possible end
function InCombatLockdown() return false end
C_CurrencyInfo={}
function C_CurrencyInfo.GetCoinTextureString(n) return n.."c" end
local clock=0
function GetTime() return clock end
local repairs,orders=0,0
function RepairAllItems(guild)
    assert(guild==false); repairs=repairs+1
end
function P.townAction(row) if row.key=="junk" then return "Sell junk" end end
function P.runTownAction() return true end
local offer
function P.restock() return offer end
function P.supplyEstimate(row) return row.key=="ammo" and 700 end
function P.buySupply(_,_,original) assert(original==offer);orders=orders+1;return true end
assert(loadfile("SwicPreflight/Actions.lua"))("SwicPreflight",P)
local db={enabled={}}
local gear={on=true,key="repair"}
local function button(row)
    local a=P.action(row,db)
    if a then a.session=P.interaction end
    return a
end
assert(not button({on=false}))
assert(not button({on=true, key="water", mage=true,conjure=10138}))
assert(not button({on=true, key="water", mage=true,ok=true}))
local a=button(gear)
assert(a.icon=="repair" and a.tip:find("123c"))
assert(P.priceText({action=a})=="123c")
assert(not P.priceText(nil) and not P.priceText({}))
price=130;assert(not P.priceText({action=a}) and not P.execute(gear,db,a))
a=button(gear);money=110;assert(not P.execute(gear,db,a) and button(gear).disabled)
money=200;repairing=true;assert(button(gear).disabled)
repairing=false;possible=false;assert(button(gear).disabled)
possible=true;a=button(gear)
P.interaction={};assert(not P.execute(gear,db,a))
a=button(gear);assert(P.execute(gear,db,a) and repairs==1)
assert(not P.execute(gear,db,a) and repairs==1)
a=button(gear); assert(a.disabled and a.pending and not P.priceText({action=a}),"pending repair is not a new quote")
clock=clock+3; a=button(gear); assert(not a.pending and P.priceText({action=a})=="130c")
local junk={key="junk",on=true,townItems={[10]=2},saleTotal=349}
local white={key="unusable",on=true,townItems={[215376]=1},saleTotal=1257}
a=button(white);assert(a and a.icon=="sell" and P.priceText({action=a})=="1257c")
a=button(junk); assert(P.priceText({action=a})=="349c")
assert(P.execute(junk,db,a))
assert(not button(white).pending,"the gear action must not inherit or cancel the junk guard")
a=button(junk); assert(a.disabled and a.pending and not P.priceText({action=a}) and not a.tip:find("349c"))
junk.townItems={[10]=1}; junk.saleTotal=100
a=button(junk); assert(a.pending and not P.priceText({action=a}))
clock=clock+3
a=button(junk); assert(not a.pending and P.priceText({action=a})=="100c")
junk.townItems[11]=1
assert(P.execute(junk,db,a))
junk.townItems={[10]=1}
a=button(junk)
assert(a.pending and a.disabled and not P.execute(junk,db,a),"partial bag update must not resell")
junk.townItems={[12]=2}
a=button(junk);assert(not a.pending and P.priceText({action=a})=="100c")
local ammo={key="ammo",on=true}
offer={amount=200,price=150,name="Shot",upgrade=true}
a=button(ammo)
assert(a.tip:find("200 × Shot") and a.tip:find("150c") and a.tip:find("! Better ammo available"))
assert(P.priceText({action=a})=="150c")
offer.pending=true; local waiting=button(ammo)
assert(not P.priceText({action=waiting}) and not waiting.tip:find("150c"))
offer.pending=false
assert(P.execute(ammo,db,a) and orders==1)
offer.disabled=true;offer.amount=0
a=button(ammo)
assert(a.disabled and a.tip:find("Target reached") and not P.execute(ammo,db,a))
assert(not P.priceText({action=a}))
P.merchantOpen=false
offer=nil
assert(button(ammo).disabled and button(gear).disabled)
local estimate=button(ammo)
assert(P.priceText({action=estimate})=="≈ 700c" and not estimate.offer)
assert(not P.execute(ammo,db,estimate))
gear.damage="1:86:100"; gear.damagePoints=14; gear.estimate=147
a=button(gear)
assert(a.disabled and not a.price and P.priceText({action=a})=="≈ 147c")
assert(not P.execute(gear,db,a))
P.merchantOpen=true
P.learnRepair(gear,db)
assert(db.repairQuote.price==130 and db.repairQuote.damage==gear.damage and db.repairQuote.points==14)
price=88; P.learnRepair(gear,db)
assert(db.repairQuote.price==88 and P.priceText({action=button(gear)})=="88c")
local saved=db.repairQuote
price=0; P.learnRepair(gear,db)
price=55; P.learnRepair({damage=gear.damage,damagePoints=0},db)
P.learnRepair({damage=gear.damage},db)
P.learnRepair({damage=gear.damage,damagePoints=14,pending={[123]=true}},db)
assert(db.repairQuote==saved,"an empty or incomplete sample must not replace a usable quote")
P.merchantOpen=false
P.learnRepair(gear,db)
assert(db.repairQuote.price==88,"closing merchant does not erase the quote")
gear.ok=true; a=button(gear)
assert(a.disabled and P.priceText({action=a})=="≈ 147c" and not P.execute(gear,db,a))
assert(repairs==1,"a displayed estimate must never dispatch a repair")
junk.saleTotal=349; junk.actionItems="2x Old Boot"
local preview=button(junk)
assert(preview.tip:find("349c") and preview.tip:find("2x Old Boot"))
assert(P.priceText({action=preview})=="349c")
P.interaction={}; assert(not P.priceText({action=a}))
a={icon="buy",session=P.interaction,offer={amount=1,price=40,pending=true}}
assert(not P.priceText({action=a}))
a.offer.pending=false; a.offer.merchant="one"
function UnitGUID() return "two" end
assert(not P.priceText({action=a}),"merchant change invalidates old price")
function UnitGUID() return "one" end
assert(P.priceText({action=a})=="40c")
print("PASS: repair prices, personal funds, changed interactions, upgrade tooltip, disabled offers")
