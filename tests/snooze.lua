-- Run from the repository root: lua5.1 tests/snooze.lua
local now, resting, taxi, queue, refreshes = 1000,true,false,{},0
function time() return now end
function IsResting() return resting end
function UnitOnTaxi() return taxi end
C_Timer={After=function(delay,fn) queue[#queue+1]={at=now+delay,fn=fn} end}
local function advance(n)
    now=now+n
    local again=true
    while again do
        again=false
        for i=#queue,1,-1 do
            if queue[i].at<=now then local task=table.remove(queue,i); task.fn(); again=true end
        end
    end
end
local P={}
assert(loadfile('SwicPreflight/Snooze.lua'))('SwicPreflight',P)
local db={}
local function update() refreshes=refreshes+1 end
P.snoozeInit(db,update)
local function row(key,ok,preference) return {key=key,on=true,ok=ok,preference=preference} end
local function apply(rows,loading)
    local todo,ready={},{}
    for _,r in ipairs(rows) do if r.ok then ready[#ready+1]=r else todo[#todo+1]=r end end
    P.snoozeApply(db,todo,ready,rows,{},loading)
    return todo,ready
end
local a=row('water',false,'spec:1:water')
P.snooze(db,a,'ten'); local todo,ready=apply({a})
assert(#todo==0 and #ready==1 and a.ok and a.snooze=='ten')
local b=row('water',false,'spec:2:water'); todo=apply({b}); assert(#todo==1 and not b.snooze)
advance(599); assert(refreshes==0); advance(1); assert(refreshes==1)
a=row('water',false,'spec:1:water'); todo=apply({a}); assert(#todo==1 and not a.snooze)
P.snooze(db,a,'logout'); P.snoozeInit(db,update)
a=row('water',true,'spec:1:water'); apply({a},true)
a=row('water',false,'spec:1:water'); todo=apply({a}); assert(#todo==0)
a=row('water',true,'spec:1:water'); apply({a})
a=row('water',false,'spec:1:water'); todo=apply({a}); assert(#todo==1)
P.snooze(db,a,'trip'); resting=false; P.snoozeRest(); advance(1); resting=true; P.snoozeRest(); advance(4)
assert(db.snoozes['spec:1:water'] and db.snoozes['spec:1:water'].untilTime,'a quick step through a gate is not a trip')
local due=0
for _,item in ipairs(queue) do if item.at==db.snoozes['spec:1:water'].untilTime then due=due+1 end end
assert(due==1,"stepping back through the gate must not duplicate the expiration timer")
resting=false; P.snoozeRest(); advance(15); resting=true; P.snoozeRest(); advance(1)
resting=false; P.snoozeRest(); advance(2); a=row('water',false,'spec:1:water'); todo=apply({a}); assert(#todo==0)
taxi=true; resting=true; P.snoozeRest(); advance(3); a=row('water',false,'spec:1:water'); todo=apply({a}); assert(#todo==0)
taxi=false; P.snoozeRest(); advance(2); a=row('water',false,'spec:1:water'); todo=apply({a}); assert(#todo==1)
P.snooze(db,a,'trip'); advance(600); a=row('water',false,'spec:1:water'); todo=apply({a}); assert(#todo==1)
P.snooze(db,a,'logout'); P.snooze(db,a,nil); a=row('water',false,'spec:1:water'); todo=apply({a}); assert(#todo==1)
P.snooze(db,{label='Loading'},'ten'); assert(not next(db.snoozes))
P.snooze(db,a,'logout'); a.on=false; apply({a}); assert(not next(db.snoozes))
a.on=true; P.snooze(db,a,'logout'); P.clearSessionSnoozes(); assert(not next(db.snoozes))
-- Reload preserves timed entries and replaces the old timer safely.
a=row('timed',false); P.snooze(db,a,'ten'); advance(100); P.snoozeInit(db,update)
advance(499); assert(db.snoozes.timed); advance(1); assert(not db.snoozes.timed)
-- Replacing a snooze invalidates its former expiration callback.
a=row('timed',false); P.snooze(db,a,'ten'); P.snooze(db,a,'logout'); advance(600)
assert(db.snoozes.timed and db.snoozes.timed.mode=='logout'); P.snooze(db,a,nil)
-- An absent check is pruned, but a different inactive build is retained.
a=row('gone',false); P.snooze(db,a,'logout'); apply({}); assert(not next(db.snoozes))
a=row('water',false,'spec:1:water'); P.snooze(db,a,'logout'); apply({row('water',false,'spec:2:water')}); assert(db.snoozes['spec:1:water'])
P.snooze(db,a,nil)
-- A new return during the debounce must not inherit the first return's timer.
resting=false; P.snooze(db,a,'trip'); resting=true; P.snoozeRest(); advance(1)
resting=false; P.snoozeRest(); resting=true; P.snoozeRest(); advance(1)
assert(db.snoozes['spec:1:water']); advance(1); assert(not db.snoozes['spec:1:water'])
-- Verify the real checklist groups and counts snoozes as ready, without
-- changing its measured durability or the underlying saved settings.
SwicUI={scalePercent=function(n) return n or 75 end,search=function() end}
local modelP={L=function(s,...) if select('#',...)>0 then return string.format(s,...) end return s end,
    itemName=function(id) return tostring(id) end,supplies=function() end,snoozeApply=P.snoozeApply}
assert(loadfile('SwicPreflight/Checklist.lua'))('SwicPreflight',modelP)
local modelDB=modelP.defaults({})
local state={condition=80,generalSlots=0,free=0,items={},worn={},pending={},class='WARRIOR',level=1}
local model=modelP.checklist(state,modelDB)
local original=model.missing
local repair
for _,r in ipairs(model[1]) do if r.key=='repair' then repair=r end end
assert(repair and not repair.ok and repair.value=='80%')
P.snooze(modelDB,repair,'logout')
model=modelP.checklist(state,modelDB)
for _,r in ipairs(model[1]) do if r.key=='repair' then repair=r end end
assert(repair.ok and repair.snooze=='logout' and repair.value=='80%')
assert(model.missing==original-1 and state.condition==80 and modelDB.enabled.repair==nil)
state.condition=100; modelP.checklist(state,modelDB); assert(not next(modelDB.snoozes))
-- A Hunter can leave without arrows and keep loot. Both actual totals
-- survive the override, and the next new shortage is a real one again.
state.class,state.ammo,state.slots,state.ammoStack,state.rounds = "HUNTER",2,14,200,0
state.water,state.drinks=159,5
state.items[999]={count=2,name="Fang",junk=true,price=2}
local function actual()
    local m=modelP.checklist(state,modelDB)
    local rows={}
    for _,r in ipairs(m[1]) do rows[r.key]=r end
    return m.missing,rows
end
local count,rows=actual()
P.snooze(modelDB,rows.ammo,"trip")
P.snooze(modelDB,rows.junk,"logout")
local remaining,checked=actual()
assert(remaining==count-2 and checked.ammo.snooze=="trip" and checked.junk.snooze=="logout")
assert(state.rounds==0 and checked.junk.saleTotal==4 and state.items[999].count==2)
state.rounds,state.items[999]=2800,nil
actual()
assert(not next(modelDB.snoozes))
state.rounds=0
remaining,checked=actual()
assert(remaining==count-1 and not checked.ammo.ok and not checked.ammo.snooze)
-- Exercise the real Main event loop with a hidden panel and live satisfaction.
local dispatch,registered,scans,complete = nil,{},0,false
function CreateFrame() return {SetScript=function(_,_,f) dispatch=f end, RegisterEvent=function(_,e) registered[e]=true end} end
function UnitClass() return 'Warrior','WARRIOR' end
function UnitExists() return false end
function UnitIsDeadOrGhost() return false end
function InCombatLockdown() return false end
function GetTime() return now end
function GetUnitSpeed() return 0 end
SlashCmdList={}
P.defaults=function(d) d.enabled=d.enabled or {drawer=false,exit=false}; return d end
P.setLanguage=function() end
P.partyRoles=function() end
P.updateSharing=function() end
P.resetTalents=function() end
P.scan=function() scans=scans+1; return {pending={}} end
P.checklist=function(_,d)
    local r=row('hidden',complete); r.value,r.tip='0','Missing'; local t,h={},{}
    if r.ok then h[1]=r else t[1]=r end
    P.snoozeApply(d,t,h,{r},{},false)
    return {t,missing=#t,loading=false}
end
local shown,alerts=0,0
P.panel=function() return {IsShown=function() return false end, Display=function() shown=shown+1 end} end
P.playReminder=function() alerts=alerts+1 end
SwicPreflightDB={enabled={drawer=false,exit=false,flightMaster=false,cityExit=false}}
assert(loadfile('SwicPreflight/Main.lua'))('SwicPreflight',P)
local function fire(event,...) assert(registered[event]); dispatch(nil,event,...) end
fire('PLAYER_LOGIN'); fire('PLAYER_ENTERING_WORLD'); advance(1)
P.snooze(SwicPreflightDB,row('hidden',false),'logout')
complete=true; fire('BAG_UPDATE_DELAYED'); advance(1)
assert(scans>0 and not next(SwicPreflightDB.snoozes),'hidden fulfillment not cleared')
complete=false
P.snooze(SwicPreflightDB,row('hidden',false),'logout')
if registered.PLAYER_LOGOUT then fire('PLAYER_LOGOUT') end
fire('PLAYER_LOGIN'); fire('PLAYER_ENTERING_WORLD',false,true); advance(1)
assert(SwicPreflightDB.snoozes.hidden,'reload should preserve a session snooze')
fire('PLAYER_ENTERING_WORLD',false,false); advance(1)
assert(SwicPreflightDB.snoozes.hidden,'zone change should preserve a session snooze')
fire('PLAYER_LOGIN'); fire('PLAYER_ENTERING_WORLD',true,false); advance(1)
assert(not next(SwicPreflightDB.snoozes),'a new login starts a fresh session')
assert(shown==0 and alerts==0)
-- An opt-in arrival reminder waits until the trip really ends.
SwicPreflightDB.enabled.enter=true
P.snooze(SwicPreflightDB,row('hidden',false),'trip')
resting=false; fire('PLAYER_UPDATE_RESTING'); advance(12)
resting=true; fire('PLAYER_UPDATE_RESTING'); advance(1)
assert(shown==0 and alerts==0)
advance(1)
assert(shown==1 and alerts==1 and not next(SwicPreflightDB.snoozes),'arrival lost before snooze reset')
print('snooze lifecycle and hidden event handling passed')
