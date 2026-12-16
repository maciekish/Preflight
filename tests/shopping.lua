local P={L=string.format}
local target, calls, arrow, failure, unavailable
function P.vendorUnavailable() return unavailable end
function P.nearestVendor(ids)
    if ids and ids[1]==17031 then return target end
end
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
P.navigate({id=17031,on=true,ok=true})
assert(not calls and not P.shoppingTips({id=17031,on=true,ok=true}))
target.x=.4
P.navigate(rune)
assert(calls[1]==TomTom and calls[2]==1453 and calls[3]==.4 and calls[4]==.567)
assert(calls[5].silent and calls[5].crazy and not calls[5].persistent)
assert(arrow[1]==TomTom and arrow[3]==15 and arrow[4]=="Rune seller")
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
assert(not P.shoppingTips({on=true,key="junk"}))
print=oldPrint
print("PASS: optional vendor hints, waypoint selection, stale targets and failures")
