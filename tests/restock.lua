-- Simulated merchant: never perform a live purchase in a test.
local db={enabled={},targets={}}
local row={key="ammo",section="Supplies",on=true}
local state={ammo=3,level=35,slots=14,ammoStack=200,rounds=2785,
    pending={},items={[2516]={count=2785,ammo=true}},water=1708,drinks=2}
local P={scan=function() return state end,checklist=function() return {{row}} end}
assert(loadfile("SwicPreflight/Restock.lua"))("SwicPreflight",P)
local combat, money, merchant, limit = false,10000,"merchant1",200
function InCombatLockdown() return combat end
function GetMoney() return money end
local equipped = 2516
function GetInventoryItemID(unit,slot)
    assert(unit=="player" and slot==0)
    return equipped
end
function UnitGUID() return merchant end
function issecretvalue(v) return v=="secret" end
local interacting = true
local clock,cursor,targeting=10,nil,false
function GetTime() return clock end
function GetCursorInfo() return cursor end
function SpellIsTargeting() return targeting end
function GetMerchantItemCostInfo() return 0 end
MERCHANT_HIGH_PRICE_COST=1500000
P.interaction={}
MerchantFrame={selectedTab=1,IsShown=function() return true end}
C_PlayerInteractionManager={IsInteractingWithNpcOfType=function() return interacting end}
Enum={PlayerInteractionType={Merchant=5}}
function InRepairMode() return false end
local goods={
    [2516]={"Light Shot",1,200,6,3},[3033]={"Solid Shot",25,200,6,3},
    [11284]={"Accurate Slugs",40,200,6,3},[2512]={"Rough Arrow",1,200,6,2},
    [1708]={"Sweet Nectar",25,20,0,5},[1645]={"Moonberry Juice",35,20,0,5},
    [17031]={"Rune of Teleportation",1,20,15,0},[17032]={"Rune of Portals",1,20,15,0},
}
local cold
C_Item={
    GetItemInfoInstant=function(id)
        local d=goods[id]
        return id,nil,nil,nil,1,d[4],d[5]
    end,
    GetItemInfo=function(id)
        local d=goods[id]
        if d and cold~=id then return d[1],nil,1,d[2],d[2],nil,nil,d[3],nil,nil,1,d[4],d[5] end
    end,
}
local function listing(id,price,n)
    return {id=id,name=goods[id][1],price=price,stackCount=n,numAvailable=-1,isPurchasable=true,
        isUsable=true,hasExtendedCost=false}
end
local stock={listing(2512,5,200),listing(3033,70,200),listing(2516,9,200),listing(11284,80,200)}
function GetMerchantNumItems() return #stock end
function GetMerchantItemID(i) return stock[i].id end
function GetMerchantItemMaxStack() return limit end
C_MerchantFrame={GetItemInfo=function(i) return stock[i] end}
local purchases={}
function BuyMerchantItem(index,units) purchases[#purchases+1]={index,units} end
local function quote() return P.restock(row,db) end
local function buy(offer) return P.buySupply(row,db,offer) end
assert(not quote())
P.merchantOpen=true
interacting=false; assert(not quote())
interacting=true; cold=3033; assert(not quote(),"wait for a higher grade to load")
cold=nil; merchant="secret"; assert(not quote())
merchant="merchant1"
local offer=assert(quote())
MerchantFrame.selectedTab=2; assert(not quote() and not buy(offer))
MerchantFrame.selectedTab=1; cursor="item"; assert(not quote() and not buy(offer))
cursor=nil; targeting=true; assert(not quote() and not buy(offer))
targeting=false
assert(offer.id==3033 and offer.name=="Solid Shot" and offer.amount==200 and offer.price==70)
assert(not offer.disabled and #purchases==0 and offer.upgrade)
state.items[3033]={count=100,ammo=true}
assert(quote().upgrade,"currently equipped grade has priority over carried")
equipped=nil; assert(not quote().upgrade,"compare with best carried grade if no ammo equipped")
state.items[3033]=nil; assert(quote().upgrade)
equipped=2512; assert(quote().upgrade,"wrong equipped type falls back to carried")
equipped=2516
local stale=quote()
assert(buy(offer) and purchases[1][1]==2 and purchases[1][2]==200)
assert(not buy(offer) and #purchases==1,"one call per confirmation")
assert(quote().disabled and not buy(stale) and not buy(quote()) and #purchases==1,
    "a redraw or a second pending click cannot buy the same unchanged stock")
local ammo=row
row={key="p3033",section="Pack",id=3033,on=true,goal=200}
assert(quote().disabled and quote().pending,"a duplicate pack row cannot order the pending item again")
row=ammo
clock=clock+2.9; assert(quote().disabled)
clock=clock+0.2; assert(not quote().disabled,"allow explicit retry if the server never updated bags")
state.rounds=2800; assert(quote().disabled and quote().upgrade and not buy(quote()))
state.rounds=2700; offer=quote(); state.rounds=2701
assert(not buy(offer),"reject even if bundle amount stayed the same")
stock[2].numAvailable=0; assert(quote().id==2516,"next usable grade if best out of stock")
stock[3].numAvailable=0; assert(not quote(),"no compatible stock")
stock[3].numAvailable=-1; stock[3].hasExtendedCost=true; assert(not quote())
stock[3].hasExtendedCost=false; stock[3].currencyID=5; assert(not quote())
stock[3].currencyID=nil; stock[3].isUsable=false; assert(not quote())
stock[3].isUsable=true; stock[3].isPurchasable=false; assert(not quote())
stock[3].isPurchasable=true; stock[2].numAvailable=-1; state.pending[123]=true; assert(not quote())
state.pending={}; state.items={}; state.rounds=0; state.ammoStack=0; equipped=nil
assert(not quote().upgrade,"no ammo to compare")
assert(quote().id==3033 and quote().amount==200,"single transaction, best usable grade")
state.slots=0; assert(not quote())
db.enabled.loose=true; db.targets.loose=600; limit=400
assert(quote().amount==400 and quote().price==140)
state.ammo=2; assert(quote().id==2512)
state.ammo=nil; assert(not quote())

stock={listing(1645,50,5),listing(1708,30,5),listing(17031,1000,1),listing(17032,2000,1)}
limit=20
row={key="water",section="Supplies",on=true,goal=5}
offer=assert(quote())
assert(not offer.upgrade and offer.id==1708 and offer.amount==5 and offer.price==30,"water by tier, whole bundle only")
row.preference="spec:1:water"
db.enabled.water=false
assert(quote(),"explicit build override beats old character setting")
db.enabled[row.preference]=false
assert(not quote(),"disabled for this build")
db.enabled[row.preference]=true
offer=assert(quote())
local original=P.checklist
P.checklist=function() return {{{key="water",section="Supplies",on=true,goal=5,preference="spec:2:water"}}} end
assert(not buy(offer),"old quote cannot cross a build switch")
P.checklist=original
row.preference=nil; db.enabled.water=nil
offer=assert(quote())
state.drinks=5; assert(quote().disabled and not buy(offer))
state.drinks=0; row.goal=11; assert(quote().amount==15 and quote().price==90)
stock[2].numAvailable=5; assert(quote().amount==5)
stock[2].numAvailable=-1
row={key="i17031",section="Class",id=17031,on=true,goal=3}
state.items[17031]={count=1}
stock[3].price=MERCHANT_HIGH_PRICE_COST; assert(not quote())
stock[3].price=MERCHANT_HIGH_PRICE_COST/2; assert(not quote(),"high-priced order total")
stock[3].price=1000; stock[3].isQuestStartItem=true; assert(not quote())
stock[3].isQuestStartItem=false
GetMerchantItemCostInfo=function() return 1 end
assert(not quote(),"alternate currency even if the flag is stale")
GetMerchantItemCostInfo=function() return 0 end
offer=assert(quote())
assert(offer.amount==2 and offer.price==2000 and offer.id==17031)
money=100; assert(quote().disabled and not buy(offer))
money=10000; offer=quote(); merchant="merchant2"; assert(not buy(offer))
offer=quote(); stock[3].price=1200; assert(not buy(offer))
offer=quote(); stock[3],stock[4]=stock[4],stock[3]; assert(not buy(offer))
offer=quote(); row.goal=4; assert(not buy(offer))
offer=quote(); row.on=false; assert(not quote() and not buy(offer))
row.on=true; offer=quote(); combat=true; assert(not quote() and not buy(offer))
combat=false; offer=quote(); P.merchantOpen=false; assert(not quote() and not buy(offer))
P.merchantOpen=true; assert(#purchases==1)
row={key="p17032",section="Pack",id=17032,on=true,goal=2}
goods[17032][3]=1; assert(not quote(),"do not buy single nonstackable pack items")
goods[17032][3]=20; goods[17032][4]=4; assert(not quote(),"not a supply")
goods[17032][4]=15
assert(buy(quote()) and #purchases==2 and purchases[2][1]==3 and purchases[2][2]==2)
assert(quote().disabled)
state.items[17032]={count=1}; assert(not quote().disabled and not quote().pending,"bag update allows next purchase")
state.items[17032]=nil; offer=quote()
P.interaction={}; assert(not quote().disabled and not buy(offer),"same NPC, new session")
assert(buy(quote()) and quote().disabled)
P.interaction={}; assert(not quote().disabled,"new session never inherits a pending order")
offer=quote(); interacting=false; assert(not buy(offer)); interacting=true
offer=quote()
local current = row
row={key="ammo",on=true}
assert(not P.buySupply(current,db,offer),"removed pack entry")
row=current
row={key="water",section="Supplies",on=true,goal=5,preference="spec:1:water"}
state.drinks=2
assert(buy(quote()))
local n=#purchases
row={key="water",section="Supplies",on=true,goal=7,preference="spec:2:water"}
assert(quote().disabled and not buy(quote()) and #purchases==n,"pending purchase survives target or slot change")
state.items[1708]={count=5}; state.drinks=7
assert(quote().disabled)
row=current
BuyMerchantItem=function() error("merchant closed") end
assert(not buy(quote()))
row.section="Tools"; assert(not quote())
row={key="wrongAmmo",on=true}; assert(not quote())
assert(not buy(nil))

-- Visiting a merchant with full bags still teaches the prices. No call to
-- quote() or a purchase handler is needed, including with the panel hidden.
db={enabled={},targets={}}
state={ammo=3,level=35,slots=14,ammoStack=200,rounds=2800,
    pending={},items={[17031]={count=1}},water=1708,drinks=5}
local shot={key="ammo",section="Supplies",on=true,restockState=state}
local drink={key="water",section="Supplies",on=true,goal=5,restockState=state}
assert(not P.restock({key="water",on=true,mage=true,goal=5,restockState=state},db))
local rune={key="i17031",section="Class",id=17031,on=true,goal=3,restockState=state}
local pack={key="p17032",section="Pack",id=17032,on=true,goal=2,restockState=state}
local model={{shot,drink,rune,pack,{label="Checking inventory"}}}
local function learn() P.learnSupplies(model,db,state) end
local function estimate(entry) return P.supplyEstimate(entry,db) end
stock={listing(2512,5,200),listing(3033,70,200),listing(2516,9,200),listing(11284,80,200),
    listing(1708,30,5),listing(1645,50,5),listing(17031,1000,1),listing(17032,2000,1)}
limit=200
assert(not estimate(shot))
P.merchantOpen=false; learn(); assert(not db.supplyQuotes)
P.merchantOpen=true; interacting=false; learn(); assert(not db.supplyQuotes)
interacting=true; learn()
assert(db.supplyQuotes and not db.supplyQuotes[1645],"ignore drinks outside the selected tier")
assert(not estimate(shot) and not estimate(drink))
assert(estimate(rune)==2000 and estimate(pack)==4000)
P.merchantOpen=false
db={supplyQuotes=db.supplyQuotes,enabled={},targets={}} -- reload
state.rounds=2399; state.drinks=1
assert(estimate(shot)==210 and estimate(drink)==30,"round up the entire shortfall, not one click")
assert(not P.restock(shot,db) and not P.buySupply(shot,db,nil),"no order from a saved price")
state.ammo=2; assert(not estimate(shot),"never quote bullets for a bow")
state.ammo=nil; assert(not estimate(shot))
state.ammo=3; state.level=20; assert(not estimate(shot),"unusable grade")
state.level=35; state.slots=0; assert(not estimate(shot))
db.enabled.loose=true; db.targets.loose=2500; assert(estimate(shot)==70)
state.water=1645; assert(not estimate(drink),"tier change")
state.water=1708; drink.goal=13; assert(estimate(drink)==90)
state.pending[1708]=true; assert(not estimate(drink)); state.pending={}
stock[5].price=25
P.merchantOpen=true
assert(P.restock(drink,db).price==75 and estimate(drink)==90,"a fresh offer must ignore the cached estimate")
learn()
assert(estimate(drink)==75,"learn a new price on the next visit")
drink.preference="spec:1:water"; db.enabled[drink.preference]=false
stock[5].price=15; learn()
assert(not estimate(drink))
db.enabled[drink.preference]=true
assert(estimate(drink)==75,"disabled talent-build checks do not learn new prices")
stock[5].price=12; stock[5].hasExtendedCost=true
stock[2].price=2; cold=3033
learn()
assert(estimate(drink)==75 and estimate(shot)==70,"invalid and unresolved stock must not corrupt a quote")
cold=nil; stock[2].numAvailable=0
learn(); assert(estimate(shot)==9,"learn the best usable in-stock grade at this merchant")
state.ammo=2; learn(); assert(estimate(shot)==5)
state.ammo=3; assert(estimate(shot)==9,"retain independent quotes for both weapon types")
pack.on=false; assert(not estimate(pack)); pack.on=true
pack.id=1645; assert(not estimate(pack),"new personal item")
drink.ok=true; assert(not estimate(drink))
assert(#purchases==n,"learning and estimates never buy")
-- With explicit min/max, a vendor can sell complete bundles up to
-- the selected maximum. A green check does not mean a full quiver.
state.rounds=600
db.enabled.loose=false;db.ranges={ammo={goal=2800}}
shot.goal,shot.warn,shot.ok=2800,600,true
stock[2].numAvailable=-1
local top=assert(P.restock(shot,db))
assert(top.goal==2800 and top.amount==200 and not top.disabled)
state.rounds=2799
local almost=assert(P.restock(shot,db))
assert(almost.amount==0 and almost.disabled and almost.noBundle)
state.rounds=599;shot.ok=false
assert(P.restock(shot,db).amount==200 and estimate(shot)==99)
state.slots=0
assert(P.restock(shot,db).goal==2800)
state.slots,state.rounds,state.ammoStack=14,0,0
db.ranges.ammo={warn=100}
shot.goal,shot.warn=200,100
assert(P.restock(shot,db).goal==2800,"empty quivers use actual merchant stack size")
print("PASS: confirmed single merchant orders, exact items, grades, bundles, targets and stale quotes")
