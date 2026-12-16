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
local repairs,orders=0,0
function RepairAllItems(guild)
    assert(guild==false); repairs=repairs+1
end
function P.townAction(row) if row.key=="junk" then return "Sell junk" end end
function P.runTownAction() return true end
local offer
function P.restock() return offer end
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
local a=button(gear)
assert(a.icon=="repair" and a.tip:find("123c"))
price=130;assert(not P.execute(gear,db,a))
a=button(gear);money=110;assert(not P.execute(gear,db,a) and button(gear).disabled)
money=200;repairing=true;assert(button(gear).disabled)
repairing=false;possible=false;assert(button(gear).disabled)
possible=true;a=button(gear)
P.interaction={};assert(not P.execute(gear,db,a))
a=button(gear);assert(P.execute(gear,db,a) and repairs==1)
assert(not P.execute(gear,db,a) and repairs==1)
local junk={key="junk",on=true}
assert(P.execute(junk,db,button(junk)))
local ammo={key="ammo",on=true}
offer={amount=200,price=150,name="Shot",upgrade=true}
a=button(ammo)
assert(a.tip:find("200 × Shot") and a.tip:find("150c") and a.tip:find("! Better ammo available"))
assert(P.execute(ammo,db,a) and orders==1)
offer.disabled=true;offer.amount=0
a=button(ammo)
assert(a.disabled and a.tip:find("Target reached") and not P.execute(ammo,db,a))
P.merchantOpen=false
offer=nil
assert(button(ammo).disabled and button(gear).disabled)
junk.saleTotal=349; junk.actionItems="2x Old Boot"
local preview=button(junk)
assert(preview.tip:find("349c") and preview.tip:find("2x Old Boot"))
print("PASS: repair prices, personal funds, changed interactions, upgrade tooltip, disabled offers")
