local P={L=function(k,...) if select("#",...)>0 then return k:format(...) end return k end,
    itemName=function(id) return "Item "..id end}
SwicUI={scalePercent=function(n) return n or 75 end}
for _,file in ipairs({"Supplies","Checklist"}) do
    assert(loadfile("SwicPreflight/"..file..".lua"))("SwicPreflight",P)
end
local s={class="HUNTER",level=40,skills={[171]=15},condition=100,generalSlots=36,free=15,items={},pending={},worn={},
    water=1708,drinks=3,ammo=2,rounds=2799,slots=14,ammoStack=200,diet="Meat",supplySlots=9}
local db=P.defaults({pack={555},targets={food=4,water=7,p555=6},enabled={i3371=true,camping=true}})
local function read()
    local m,rows=P.checklist(s,db),{}
    for i=2,3 do for _,r in ipairs(m[i]) do rows[r.key]=r end end
    return rows,m
end
s.items[555]={count=2}
s.items[3371]={count=5}
s.items[123]={count=3,edible=true}
local a,b=read()
assert(a.minMax and not a.minMax.on and not a.ammo.ok and not a.water.ok and not a.food.ok)
db.enabled.minMax=true
local initial,model=read()
assert(initial.ammo.goal==2800 and initial.ammo.warn==2800 and b.missing==model.missing)
s.ammoStack,s.rounds=0,0
assert(read().ammo.goal==2800,"show full capacity even before the first stack")
s.ammoStack=200
db.ranges={ammo={warn=600},water={warn=3,goal=10},food={warn=2,goal=6},p555={warn=2,goal=12},
    i3371={warn=4,goal=10},space={warn=14,goal=20},foodSlots={warn=10,goal=7},camping={warn=1,goal=5}}
s.items[4470],s.items[4471]={count=1},{count=1}
s.rounds=600
a,b=read()
for _,k in ipairs({"ammo","water","food","p555","i3371","space","foodSlots","camping"}) do
    assert(a[k].ok and a[k].warn==db.ranges[k].warn,k)
end
assert(a.ammo.goal==2800 and a.ammo.value=="600 / 2800" and a.water.goal==10)
s.slots=16;assert(read().ammo.goal==3200)
db.ranges.ammo.goal=2000;s.slots=0
assert(read().ammo.ok and read().ammo.goal==2000)
s.rounds,s.drinks,s.items[555].count,s.items[3371].count,s.items[123].count,s.items[4470].count=599,2,1,3,1,0
s.free,s.supplySlots=13,11
local low,m=read()
assert(m.missing==b.missing+8)
assert(low.ammo.hint=="Buy 1401 more" and low.water.hint=="Get 8 x Item 1708")
assert(low.p555.hint=="Pack 11 more" and low.space.hint=="Free 7 more slots")
assert(low.foodSlots.hint=="Slots over limit: 4" and low.camping.hint=="5× Item 4470")
s.builds,s.activeBuild={{id=1},{id=2}},1
db.ranges["spec:1:water"]={warn=2,goal=12}
assert(read().water.ok and read().water.goal==12)
s.activeBuild=2
assert(not read().water.ok and read().water.goal==10)
s.builds=nil
s.class,s.mageWater,s.mageFood,s.meals="MAGE",{id=1708,spell=1},{id=200,spell=2},1
db.ranges.mageFood={warn=1,goal=9}
local mage=read()
assert(mage.mageFood.ok and mage.mageFood.topUp and mage.mageFood.goal==9)
s.class="HUNTER";s.mageFood=nil
db.enabled.minMax=false
s.slots=14
a=read()
assert(not a.ammo.goal and not a.ammo.ok and a.water.goal==7 and a.food.goal==4 and a.p555.goal==6)
assert(a.space.goal==18 and a.foodSlots.goal==8 and db.ranges.ammo.goal==2000)
print("PASS: opt-in thresholds, quivers, quantities, professions, pack, camp, limits, conjuring, specs and rollback")
