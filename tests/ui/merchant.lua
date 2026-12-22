-- Real checklist, live-offer filters and drawer with a simulated merchant.
local lib = os.getenv("SWICUI_DIR") or "../SwicUI"
local wow = dofile(lib.."/tests/wow.lua")
wow.loadAddon(lib.."/SwicUI","SwicUI")
SlashCmdList = {}
local P = wow.loadAddon("SwicPreflight","SwicPreflight")
local events = wow.frames[#wow.frames]
local bags = {
    class="HUNTER", level=32, water=1708, drinks=2, ammo=2, rounds=199, slots=1, ammoStack=200,
    condition=100, free=2, generalSlots=24, skills={[171]=50}, poles={}, worn={}, pending={}, items={},
}
local queue, stock, combat, cold, visiting = {}, {}
local resting = true
C_Timer = {After=function(_,fn) queue[#queue+1]=fn end}
function UnitExists() return false end
function UnitClass() return "",bags.class end
function UnitFactionGroup() return "Horde" end
function UnitGUID() return "merchant" end
function IsResting() return resting end
function UnitOnTaxi() return false end
function UnitIsDeadOrGhost() return false end
function InCombatLockdown() return combat end
function GetTime() return 1 end
time = GetTime
function CanMerchantRepair() return false end
function InRepairMode() return false end
function SpellIsTargeting() return false end
function GetCursorInfo() end
function GetMoney() return 10000 end
function GetInventoryItemID() end
function GetMerchantNumItems() return #stock end
function GetMerchantItemID(i) return stock[i] end
function GetMerchantItemMaxStack() return 200 end
function GetMerchantItemCostInfo() return 0 end
function BuyMerchantItem() error("automatic purchase") end
MERCHANT_HIGH_PRICE_COST = 1500000
MerchantFrame = {selectedTab=1,IsShown=function() return visiting end}
C_PlayerInteractionManager = {IsInteractingWithNpcOfType=function() return visiting end}
Enum = {PlayerInteractionType={Merchant=5}}
C_MerchantFrame = {GetItemInfo=function(i)
    return {isPurchasable=true,isUsable=true,numAvailable=-1,price=25,stackCount=stock[i]==1708 and 5 or 1}
end}
local function kind(id)
    if id==2512 or id==2516 then return 6,id==2512 and 2 or 3 end
    return 0,5
end
C_CurrencyInfo = {GetCoinTextureString=tostring}
C_Item = {
    GetItemInfoInstant=function(id) return id,nil,nil,nil,1,kind(id) end,
    GetItemInfo=function(id)
        if cold~=id then return "Item "..id,nil,1,1,1,nil,nil,20,nil,nil,1,kind(id) end
    end,
}
C_SpellBook = {IsSpellKnown=function() return false end}
ChatFrameUtil = {}
function hooksecurefunc() end
P.scan = function() return bags end
P.playReminder = function() error("merchant visit chimed") end
P.updateSharing = function() end
local db = {enabled={drawer=true,hide=false,i3371=true},pack={17031}}
SwicPreflightDB = db
local function fire(event,arg) events:Fire("OnEvent",event,arg) end
fire("PLAYER_LOGIN")
fire("PLAYER_ENTERING_WORLD")
local panel = SwicPreflightPanel
local function flush(event,arg)
    if event then fire(event,arg) end
    local old = queue
    queue = {}
    for _,fn in ipairs(old) do fn() end
    panel:Fire("OnUpdate",.4)
    panel.viewport:Fire("OnUpdate",.4)
end
local function visit(...)
    stock, visiting = {...}, true
    flush("MERCHANT_SHOW")
end
local function leave()
    visiting = false
    flush("MERCHANT_CLOSED")
end
flush()
visit(2516,1179)
assert(not panel:IsShown(),"wrong projectile and drink")
leave()
visit(1708,2512)
assert(panel:IsShown(),"matching vendor must open the drawer")
bags.drinks = 5
flush("BAG_UPDATE_DELAYED")
assert(panel:IsShown(),"arrows still missing")
bags.rounds = 200
flush("BAG_UPDATE_DELAYED")
assert(not panel:IsShown(),"unrelated tasks must not hold the drawer open")
bags.drinks = 4
flush("BAG_UPDATE_DELAYED")
assert(panel:IsShown(),"new shortage at same vendor")
bags.drinks = 5
leave()

-- Learned prices, optional top-ups and unfilled checks at other vendors
-- aren't a reason to open. Wait for the actual stock and bag data.
visit(1708,2512)
assert(not panel:IsShown(),"already supplied")
leave()
bags.drinks = 2
visit(2516)
assert(not panel:IsShown(),"remembered quote")
leave()
db.enabled.minMax,db.ranges.water = true,{warn=2,goal=10}
visit(1708)
assert(not panel:IsShown(),"optional top-up")
leave()
db.ranges.water = {warn=4,goal=5}
visit(1708)
assert(not panel:IsShown(),"no bundle fits the maximum")
leave()
db.enabled.minMax = false
db.enabled.water = false
visit(1708)
assert(not panel:IsShown(),"disabled water")
leave()
db.enabled.water = true
P.snooze(db,{key="water",on=true},"logout")
visit(1708)
assert(not panel:IsShown(),"snoozed water")
leave()
P.snooze(db,{key="water",on=true},nil)
visit()
assert(not panel:IsShown())
stock,cold = {1708},1708
flush("MERCHANT_UPDATE")
assert(not panel:IsShown() and P.loadingNames[1708])
cold = nil
flush("GET_ITEM_INFO_RECEIVED",1708)
assert(panel:IsShown(),"late stock")
stock = {}
flush("PLAYER_MONEY")
assert(panel:IsShown(),"price update is not a bag update")
bags.pending[1708],bags.drinks = true,5
flush("BAG_UPDATE_DELAYED")
assert(panel:IsShown(),"incomplete scan")
bags.pending = {}
flush("GET_ITEM_INFO_RECEIVED",1708)
assert(not panel:IsShown(),"complete scan")
leave()

-- Visit ownership is not the same as visibility.
bags.drinks = 0
SwicPreflight_Toggle()
visit(1708)
bags.drinks = 5
flush("BAG_UPDATE_DELAYED")
leave()
assert(panel:IsShown(),"manual drawer closed")
SwicPreflight_Toggle()
bags.drinks = 0
visit(1708)
assert(panel:IsShown())
local toggle = wow.find(function(f)
    return f.kind=="Button" and f:GetParent()==panel.bar and select(4,f:GetPoint())==343
end)
toggle:Click()
flush()
flush("MERCHANT_UPDATE")
assert(not panel:IsShown(),"dismissed drawer reopened")
leave()
visit(1708)
toggle:Click()
toggle:Click()
leave()
assert(panel:IsShown(),"manual reopen mid-slide")
SwicPreflight_Toggle()
stock,visiting = {1708},true
fire("MERCHANT_SHOW")
leave()
assert(not panel:IsShown(),"late opening after leaving")
combat = true
visit(1708)
assert(not panel:IsShown())
combat = false
flush("PLAYER_REGEN_ENABLED")
assert(panel:IsShown(),"combat recovery")
leave()
assert(not panel:IsShown(),"merchant closed")

-- A hover preview belongs to the pointer, not to the merchant.
local over = true
function panel.bar:IsMouseOver() return over end
function panel:IsMouseOver() return false end
panel.bar:Fire("OnEnter")
panel.bar.hoverDriver:Fire("OnUpdate",.25)
flush()
visit(1708)
leave()
assert(panel:IsShown() and panel:IsPeeking())
over = false
panel.bar.hoverDriver:Fire("OnUpdate",.4)
flush()
assert(not panel:IsShown())

-- Hover during a cold visit is temporary; a click makes it manual.
local function peekWhileLoading()
    visit()
    over = true
    panel.bar:Fire("OnEnter")
    panel.bar.hoverDriver:Fire("OnUpdate",.25)
    flush()
    assert(panel:IsPeeking())
    stock = {1708}
end
peekWhileLoading()
toggle:Click()
flush("MERCHANT_UPDATE")
leave()
assert(panel:IsShown() and not panel:IsPeeking(),"manual claim while loading")
SwicPreflight_Toggle()
peekWhileLoading()
flush("MERCHANT_UPDATE")
assert(panel:IsShown() and not panel:IsPeeking(),"late stock after temporary hover")
leave()
assert(not panel:IsShown())
over = false

-- A real reminder during the merchant's opening delay takes precedence.
local alerts = 0
P.playReminder = function() alerts=alerts+1 end
stock,visiting,resting = {1708},true,false
fire("MERCHANT_SHOW")
flush("PLAYER_UPDATE_RESTING")
leave()
assert(panel:IsShown() and alerts==1)
SwicPreflight_Toggle()
resting = true
flush("PLAYER_UPDATE_RESTING")
P.playReminder = function() error("merchant visit chimed") end

-- The old slide-out can overlap the next vendor's coalesced refresh.
visit(1708)
assert(panel:IsShown())
visiting = false
fire("MERCHANT_CLOSED")
assert(panel:IsClosing())
visit(3371)
assert(panel:IsShown(),"next matching vendor during slide-out")
leave()

bags.rounds = 0
visit(2512)
assert(panel:IsShown())
bags.ammo = 3
flush("PLAYER_EQUIPMENT_CHANGED")
assert(not panel:IsShown(),"arrows cannot satisfy a changed weapon")
leave()
bags.ammo = 2

visit(1708)
MerchantFrame.selectedTab = 2
bags.drinks = 5
flush("BAG_UPDATE_DELAYED")
assert(not panel:IsShown(),"check passed on Buyback tab")
MerchantFrame.selectedTab = 1
leave()
bags.drinks = 0

visit(3371)
assert(panel:IsShown(),"alchemy vial")
bags.items[3371] = {count=5}
flush("BAG_UPDATE_DELAYED")
assert(not panel:IsShown())
leave()
visit(17031)
assert(panel:IsShown(),"custom Pack supply")
leave()
assert(not panel:IsShown())
bags.class = "MAGE"
C_SpellBook.IsSpellKnown = function(id) return id==130 end
visit(1708)
assert(not panel:IsShown(),"Mage conjures water")
leave()
visit(17056)
assert(panel:IsShown(),"learned class reagent")
flush("PLAYER_LEAVING_WORLD")
assert(not panel:IsShown(),"world change")
flush("PLAYER_ENTERING_WORLD")
panel:SetDrawer(false)
visit(17056)
assert(not panel:IsShown(),"full window")
leave()
print("Merchant drawer: matching stock, completion and manual ownership passed")
