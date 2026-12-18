local P={L=string.format,loadingNames={}}
local target, calls, arrow, failure, unavailable
local market, vendor
function P.vendorUnavailable() return unavailable end
function P.nearestVendor(ids,allowAuction)
    if ids and ids[1]==17031 then return target end
    if ids and ids[1]==1710 and vendor then return vendor end
    if allowAuction then return market end
end
local services={}
function P.nearestService(role) return services[role],unavailable and "unavailable" end
local supplies = {}
for _,id in ipairs({5631,5633,13442,1251,3530,6450,8544,14530,118,858,929,1710,3928,13446,2455}) do
    supplies[id]={0,0,5,25}
end
supplies[17056]={15,0,20,7} -- Light Feather
supplies[4306]={7,0,20,150} -- Silk Cloth
supplies[2516]={6,0,200,1} -- Light Shot
supplies[6265]={5,1,1,0} -- Soul Shard
supplies[8079]={0,0,20,0} -- Conjured Crystal Water
supplies[6947]={0,1,20,25}
supplies[9001]={12,0,10,30}
supplies[9002]={0,4,5,10}
supplies[9003]={0,0,5,10}
supplies[9004]={0,0,1,10}
C_Item={
    GetItemInfo=function(id)
        local item=supplies[id]
        if item then return "Supply",nil,1,1,1,nil,nil,item[3],"",nil,item[4],item[1],1,item[2] end
    end,
    GetItemUniquenessByID=function(id) return id==9003 end,
}
assert(loadfile("SwicPreflight/Shopping.lua"))("SwicPreflight",P)
local function tips(id)
    return P.shoppingTips({id=id,on=true})
end
assert(tips(1708):find("innkeeper") and tips(2512):find("bowyer") and tips(2516):find("gunsmith"))
assert(tips(17031):find("reagent") and tips(17032):find("reagent"))
assert(tips(4470):find("trade") and tips(5140):find("poison"))
assert(not tips(6265) and not P.shoppingTips({on=false,id=17031}))
assert(not tips(6219) and not tips(3464) and not tips(3465) and tips(3371):find("trade"))
local _,both,disabled=tips(1708)
assert(disabled and both:find("QuestieDB + TomTom",1,true))
local info,missing,dim=tips(5633)
assert(info and info:find("auction house") and dim and missing:find("QuestieDB + TomTom",1,true),
    "Great Rage Potion should have a waypoint hint even without addons")
local repair, junk, bank={on=true,key="repair"},{on=true,key="junk"},{on=true,key="bank"}
for _,r in ipairs({repair,junk,bank}) do
    local _,help,inactive=P.shoppingTips(r)
    assert(inactive and help:find("QuestieDB + TomTom",1,true),"missing service arrow: "..r.key)
end
local rune={on=true,id=17031}
target={name="Rune seller",map=1453,zone="Stormwind",x=.345,y=.567}
local info,tip=tips(17031)
assert(info:find("34.5, 56.7") and tip:find("TomTom") and select(3,tips(17031)))
P.navigate(rune)
TomTom={
    AddWaypoint=function(self,map,x,y,options)
        calls={self,map,x,y,options}
        return {arrivaldistance=15}
    end,
    SetCrazyArrow=function(self,uid,distance,name)
        arrow={self,uid,distance,name}
    end,
}
info,tip=tips(17031)
assert(info:find("Rune seller") and tip:find("Set a waypoint"))
local _,missing,dim=tips(1708)
assert(dim and missing:find("QuestieDB") and not missing:find("TomTom"))
GetLibQuestieDB=function() end
assert(not select(2,tips(1708)),"no known vendor is not a missing addon")
market={name="Auctioneer Chilton",map=1453,zone="Stormwind",x=.6085,y=.7152,auctioneer=true}
local ammoInfo,ammoArrow=P.shoppingTips({on=true,key="ammo",vendorItems={2516}})
assert(ammoInfo:find("gunsmith") and ammoInfo:find("Listings vary") and ammoArrow:find("Chilton"),
    "an auctioneer is not a known ammo seller")
vendor={name="Glyx Brewright",map=1434,zone="Stranglethorn",x=.2814,y=.7811}
for _,id in ipairs({5631,5633,13442,1251,3530,6450,8544,14530,118,858,929,3928,13446,2455,17056,4306}) do
    local guidance,waypoint,inactive=tips(id)
    assert(guidance:find("Nearest auctioneer") and guidance:find("Listings vary") and
        waypoint:find("Auctioneer Chilton") and not inactive and not calls,"fallback "..id)
end
local guidance,waypoint=tips(1710)
assert(guidance:find("Nearest known vendor") and waypoint:find("Glyx") and not guidance:find("auctioneer"))
for _,id in ipairs({6265,8079,6947,9001,9002,9003,9004,9005}) do
    assert(not tips(id),"not an ordinary tradable supply: "..id)
end
assert(P.loadingNames[9005],"cold item should be retried")
supplies[9005]=supplies[6450]
assert(select(2,tips(9005)):find("Chilton"),"an uncached item is not permanently excluded")
supplies[9006]={0,0,nil,50}
supplies[9007]={0,0,5,nil}
assert(not tips(9006) and not tips(9007),"incomplete metadata cannot establish tradability")
local uniqueness=C_Item.GetItemUniquenessByID
C_Item.GetItemUniquenessByID=nil
assert(not tips(6450) and select(2,tips(1710)):find("Glyx"),"no uniqueness API: keep real sellers only")
C_Item.GetItemUniquenessByID=function() error("item data unavailable") end
assert(not tips(6450) and select(2,tips(1710)):find("Glyx"),"temporary item errors cannot hide real sellers")
C_Item.GetItemUniquenessByID=function() return false,"Limited",1 end
assert(not tips(6450),"limited category")
C_Item.GetItemUniquenessByID=function() end
assert(not tips(6450),"no uniqueness result is not a positive trade check")
C_Item.GetItemUniquenessByID=uniqueness
local tom=TomTom
TomTom=nil
assert(select(3,tips(6450)) and select(2,tips(6450)):find("TomTom"))
TomTom=tom
assert(not calls,"rendering hints must not navigate")
market.x=.42
P.navigate({on=true,id=6450})
assert(calls[2]==1453 and calls[3]==.42 and calls[5].title=="Auctioneer Chilton" and not calls[5].persistent)
P.navigate({on=true,id=1710})
assert(calls[2]==1434 and calls[5].title=="Glyx Brewright")
calls,market,vendor=nil,nil,nil
P.navigate({id=17031,on=true,ok=true})
assert(not calls and not P.shoppingTips({id=17031,on=true,ok=true}))
target.x=.4
P.navigate(rune)
assert(calls[1]==TomTom and calls[2]==1453 and calls[3]==.4 and calls[4]==.567)
assert(calls[5].silent and calls[5].crazy and not calls[5].persistent)
assert(arrow[1]==TomTom and arrow[3]==15 and arrow[4]=="Rune seller")
services.REPAIR={name="Smith",map=1429,zone="Elwynn",x=.43,y=.65}
services.VENDOR={name="Innkeeper",map=1429,zone="Elwynn",x=.44,y=.65}
services.BANKER={name="Banker",map=1453,zone="Stormwind",x=.64,y=.80}
calls=nil
assert(select(2,P.shoppingTips(repair)):find("Smith") and not calls)
TomTom=nil
local _,location,inactive=P.shoppingTips(repair)
assert(inactive and location:find("Smith") and location:find("TomTom"))
P.navigate(repair); assert(not calls)
TomTom=tom
services.REPAIR.x=.57
P.navigate(repair)
assert(calls[3]==.57 and calls[5].title=="Smith" and calls[5].persistent==false)
P.navigate(junk); assert(calls[5].title=="Innkeeper")
calls=nil
P.navigate({key="unusable",on=true}); assert(calls and calls[5].title=="Innkeeper")
P.navigate(bank); assert(calls[5].title=="Banker")
calls=nil
P.navigate({key="wrongAmmo",on=true}); assert(calls and calls[5].title=="Banker")
calls=nil
repair.ok=true; junk.on=false
P.navigate(repair); P.navigate(junk)
assert(not calls and not P.shoppingTips(repair) and not P.shoppingTips(junk))
services={}
assert(select(3,P.shoppingTips(bank)) and select(2,P.shoppingTips(bank)):find("No known location"))
local oldPrint=print
print=function(s) failure=s end
TomTom.AddWaypoint=function() error("unavailable") end
P.navigate(rune)
assert(failure=="Preflight: Could not set a waypoint.")
failure,target=nil,nil
P.navigate(rune)
assert(failure)
unavailable=true
assert(tips(1708):find("innkeeper") and tips(1708):find("updates") and not select(2,tips(1708)))
assert(tips(17031):find("Vendor locations unavailable"))
assert(tips(6450):find("updates") and not select(2,tips(6450)))
assert(select(2,P.shoppingTips({on=true,key="junk"})):find("updates"))
print=oldPrint
print("PASS: optional vendor hints, waypoint selection, stale targets and failures")

assert(not select(2,P.shoppingTips({key="bank",on=true,crateOnly=true})),"no banker arrow for ready crates")
