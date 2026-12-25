-- Simulate the actual event loop. The motion ticker must never scan the bags
-- until it finds an approach; opening a taxi map cannot wait for a timer.
local event, registered, queue, tick, settingsRefresh = nil, {}, {}, nil, nil
local clock, scans, shown, alerts, ready = 0,0,false,0,false
local faction, class, resting, combat, flying, dead, cold = "Horde","WARRIOR",true
local x,y,z,map, speed = 1600,-4400,12,1,0
local gossip = {}
function UnitPosition() return x,y,z,map end
function UnitFactionGroup() return faction end
function UnitClass() return "",class end
function IsResting() return resting end
function UnitIsDeadOrGhost() return dead end
function UnitOnTaxi() return flying end
function GetUnitSpeed() return speed end
function GetTime() return clock end
function InCombatLockdown() return combat end
function GetLocale() return "enUS" end
C_GossipInfo={GetOptions=function() return gossip end}
C_Timer={
    After=function(_,fn) queue[#queue+1]=fn end,
    NewTicker=function(seconds,fn)
        assert(not tick and seconds>=.2 and seconds<=.55)
        tick=fn
        return {Cancel=function() tick=nil end}
    end,
}
local function fire(e,arg)
    assert(registered[e],"missing event "..e)
    event(nil,e,arg)
end
local function flush()
    local old=queue
    clock=clock+1;queue={}
    for _,fn in ipairs(old) do fn() end
end
local function expect(n,why)
    assert(alerts==n,why..": expected "..n..", got "..alerts)
end
local function move(a,b,c)
    x,y,z=a,b,c
    clock=clock+.4
    assert(tick,"not tracking movement")()
end
local function reset()
    shown=false;clock=clock+70
end
local root = os.getenv("SWICUI_DIR") or "../SwicUI"
local wow=dofile(root.."/tests/wow.lua")
wow.loadAddon(root.."/SwicUI","SwicUI")
function CreateFrame()
    return {SetScript=function(_,_,fn) event=fn end,RegisterEvent=function(_,e) registered[e]=true end,
        RegisterUnitEvent=function(_,e,unit) assert(unit=="player"); registered[e]=true end}
end
SlashCmdList={}
local P=wow.loadAddon("SwicPreflight","SwicPreflight")
local db=P.defaults({enabled={drawer=false}})
SwicPreflightDB=db
P.playReminder=function() end
local item="Bring water"
P.scan=function() scans=scans+1;return {pending=cold and {[1]=true} or {}} end
P.checklist=function()
    return {loading=cold,missing=ready and 0 or 1,{{key="test",value="1",tip=item,ok=ready}}}
end
P.panel=function(_,refresh)
    settingsRefresh=refresh
    return {IsShown=function() return shown end,Display=function(_,model,tab,auto)
        if auto then
            assert(not shown and tab==1 and not model.loading and model.missing==1)
            alerts,shown=alerts+1,true
        end
    end}
end
fire("PLAYER_LOGIN");fire("PLAYER_ENTERING_WORLD");flush()
fire("PLAYER_STARTED_MOVING");fire("PLAYER_STARTED_MOVING")
for i=1,40 do move(1600-i,-4400,12) end
assert(scans==0,"scans while merely moving")
for i=1,22 do move(1560-4*i,-4400,12) end
expect(1,"leaving Orgrimmar before Zzz goes away")
shown=false
resting=false;fire("PLAYER_UPDATE_RESTING");flush()
expect(1,"duplicate when Zzz goes away")
reset()
for i=1,36 do move(1472+4*i,-4400,12) end
expect(1,"running into town")
resting=true;fire("PLAYER_UPDATE_RESTING");flush()
db.enabled.cityExit=false
for i=1,36 do move(1616-4*i,-4400,12) end
expect(1,"disabled city exit")
db.enabled.exit=false
fire("PLAYER_STOPPED_MOVING");assert(not tick)
x,y,z=1678,-4362,11
fire("PLAYER_STARTED_MOVING")
for i=1,8 do move(1678,-4362+4*i,11) end
expect(1,"outside the tight tower radius")
move(1678,-4324,11)
expect(2,"even a nonzero height must not veto an approach")
for i=1,12 do move(1678,-4316,11+4*i) end
expect(2,"moving vertically must not chime again")
shown=false
gossip={{icon=132057}};fire("GOSSIP_SHOW");fire("GOSSIP_CLOSED")
fire("TAXIMAP_OPENED")
expect(2,"same reminder at dialogue and map")
fire("TAXIMAP_CLOSED")
clock=clock+70;move(1678,-4316,61)
expect(2,"staying next to a flight master")
move(1678,-4316,61)
fire("PLAYER_STOPPED_MOVING")
x=nil
gossip={{icon=12}};fire("GOSSIP_SHOW")
expect(2,"unrelated NPC")
gossip={{icon=132057}};fire("GOSSIP_SHOW")
expect(3,"flight dialogue without coordinates")
fire("GOSSIP_CLOSED");shown=false
item="New shortage"
fire("TAXIMAP_OPENED")
expect(4,"immediate click with different shortage")
fire("TAXIMAP_CLOSED");reset()
db.enabled.flightMaster=false
fire("GOSSIP_SHOW");fire("TAXIMAP_OPENED")
fire("PLAYER_STARTED_MOVING");assert(not tick,"both proximity settings off")
expect(4,"disabled flight master")
db.enabled.flightMaster=true
cold=true;fire("TAXIMAP_OPENED");fire("TAXIMAP_CLOSED")
cold=false;fire("GET_ITEM_INFO_RECEIVED",1);flush()
expect(4,"no delayed popup after closing")
ready=true;fire("TAXIMAP_OPENED");fire("TAXIMAP_CLOSED")
expect(4,"ready")
ready=false;combat=true;fire("TAXIMAP_OPENED")
combat=false;flying=true;fire("PLAYER_REGEN_ENABLED");flush()
expect(4,"too late during flight")
fire("TAXIMAP_CLOSED")
x,y,z=1678,-4316,61
fire("PLAYER_CONTROL_LOST");flying=false;fire("PLAYER_CONTROL_GAINED")
fire("PLAYER_STARTED_MOVING");move(1678,-4317,61)
expect(4,"landing is not departing")
fire("PLAYER_LEAVING_WORLD");assert(not tick)
speed=7;fire("PLAYER_ENTERING_WORLD");flush()
move(1678,-4316,61)
expect(4,"reload next to the tower")
move(1678,-4350,61);move(1678,-4370,61)
combat=true;move(1678,-4324,61)
move(1678,-4350,61);move(1678,-4370,61)
combat=false;fire("PLAYER_REGEN_ENABLED");flush()
expect(4,"combat ended away from flight master")
cold=true;move(1678,-4324,61)
cold=false;fire("GET_ITEM_INFO_RECEIVED",1);flush()
expect(5,"cold cache resolved before boarding")
reset();fire("PLAYER_STOPPED_MOVING")
db.enabled.cityExit=true
local function walk(side,m,a,b,c,dx,dy,n)
    faction,map,x,y,z=side,m,a,b,c
    fire("PLAYER_STARTED_MOVING")
    for i=1,n do move(a+i*dx,b+i*dy,c) end
    fire("PLAYER_STOPPED_MOVING")
end
walk("Alliance",1,1678,-4370,61,0,4,13)
expect(5,"opposite faction")
walk("Horde",0,1678,-4370,61,0,4,13)
expect(5,"wrong world")
walk("Alliance",0,-8850,650,96,-4,-4,20)
expect(6,"Stormwind bridge while Zzz reminder off")
reset();walk("Alliance",0,-4900,-974,500,-3,3,20)
expect(7,"Ironforge")
reset();walk("Horde",1,-1225,110,130,-3,3,21)
expect(8,"Thunder Bluff southwest lift")
reset();walk("Alliance",1,9947,2550,1319,0,4,19)
expect(9,"Darnassus portal")
reset();walk("Horde",0,1600,240,-62,4,0,22)
expect(10,"Undercity from below")
reset();walk("Horde",1,1722,-3962,18,-2,4,22)
expect(11,"Orgrimmar west gate")
reset();walk("Horde",1,1674,-3912,18,-2,-4,22)
expect(11,"arriving through the west gate")
reset();walk("Alliance",1,9950,2100,1320,0,-4,24)
expect(12,"Darnassus land gate")
reset();walk("Alliance",1,7794,-2453,489,0,4,12)
expect(12,"druid-only route")
class="DRUID";walk("Alliance",1,7794,-2453,489,0,4,12)
expect(13,"Nighthaven as a druid")
reset();walk("Horde",1,-895,-3829,11,0,4,13)
expect(14,"neutral flight point")
print("PASS: early departures, both factions, six capitals, flights and duplicate suppression")

-- A taxi interaction is part of the same approach until the player leaves.
reset(); faction,map,x,y,z="Horde",1,1678,-4316,61
fire("PLAYER_CONTROL_GAINED"); fire("TAXIMAP_OPENED")
local first=alerts
shown=false; fire("TAXIMAP_CLOSED"); clock=clock+70
fire("TAXIMAP_OPENED"); expect(first,"taxi map reopened after a minute within radius")
item="Another shortage"; fire("TAXIMAP_OPENED"); expect(first+1,"new shortage at same flight master")
shown=false; ready=true; fire("TAXIMAP_OPENED"); ready=false
fire("TAXIMAP_OPENED"); expect(first+2,"shortage returned after a ready state")
shown=false; fire("TAXIMAP_CLOSED"); speed=7; fire("PLAYER_STARTED_MOVING")
move(1678,-4360,61); clock=clock+70; move(1678,-4324,61)
expect(first+3,"return after leaving flight radius")

-- Enabling either proximity setting while already moving restarts the ticker.
shown=false; db.enabled.flightMaster=false; db.enabled.cityExit=false
settingsRefresh("flightMaster"); assert(not tick,"disabled tracking must stop")
db.enabled.cityExit=true; settingsRefresh("cityExit")
assert(tick,"enabling city exit while moving must start tracking")
fire("PLAYER_STOPPED_MOVING"); db.enabled.cityExit=false; db.enabled.flightMaster=true
settingsRefresh("flightMaster"); assert(tick,"enabling flight master while moving must start tracking")
fire("PLAYER_STOPPED_MOVING"); speed=0

-- Test geometry in isolation; each trajectory begins with a reset baseline.
local function trajectory(points)
    local enabled={flightMaster=false,cityExit=true}
    faction,map,z="Horde",1,12
    x,y=points[1][1],points[1][2]; P.approach(enabled,true)
    local hits=0
    for i=2,#points do
        x,y=points[i][1],points[i][2]
        local _,entered=P.approach(enabled)
        if entered then hits=hits+1 end
    end
    return hits
end
assert(trajectory({{1510,-4370},{1506,-4370},{1502,-4370},{1498,-4370},{1494,-4370},{1490,-4370}})==0,"parallel traffic outside exit path")
assert(trajectory({{1510,-4450},{1509,-4430},{1508,-4410},{1507,-4400}})==0,"side entry is not an exit")
assert(trajectory({{1510,-4405},{1509,-4405},{1510,-4405},{1509,-4405},{1510,-4405}})==0,"jitter is not an exit")
assert(trajectory({{1490,-4405},{1494,-4405},{1498,-4405},{1502,-4405},{1506,-4405}})==0,"reverse is not an exit")
assert(trajectory({{1510,-4405},{1506,-4405},{1502,-4405},{1498,-4405},{1494,-4405},{1490,-4405}})==1,"sustained outbound movement triggers once")

-- Instance IDs are not overworld map IDs; world PvP leaves faction/position usable.
local enabled={flightMaster=true,cityExit=true}
faction,map,x,y,z="Horde",30,1678,-4316,61
assert(P.approach(enabled,true)==nil,"instance map ignored")
map=1; assert(P.approach(enabled,true)=="flightMaster","overworld detection does not depend on PvP state")
print("PASS: approach geometry, rearming and movement-setting regressions")

-- Michael Garrett stands at about 63.25,48.56 on the Undercity map.
-- Login in the trade quarter, then deliberately walk up to the platform.
local before=alerts
reset();faction,map,x,y,z,speed="Horde",0,1580,266,-43,0
fire("PLAYER_CONTROL_GAINED");fire("PLAYER_STARTED_MOVING")
move(1580,265,-43); move(1579,265,-43)
expect(before,"login and small movement in the flight radius")
move(1577,265,-43); move(1575,266,-43);move(1573,266,-43)
expect(before+1,"walk closer to the UC handler from inside the radius")
shown=false;clock=clock+70;fire("TAXIMAP_OPENED");fire("TAXIMAP_CLOSED")
expect(before+1,"map should not repeat a triggered approach")
fire("PLAYER_STOPPED_MOVING")
reset();walk("Horde",0,1615,282,-63,-4,0,12)
expect(before+1,"passing beside the UC platform")
-- An approach after landing must not depend on clearing the full
-- 41-yard hysteresis ring, but walking away must remain quiet.
reset();x,y,z=1567,266,-43;fire("PLAYER_CONTROL_GAINED");fire("PLAYER_STARTED_MOVING")
move(1571,266,-43);move(1580,266,-43);move(1597,266,-43)
expect(before+1,"walking away from landing")
move(1583,266,-43);move(1575,266,-43)
expect(before+2,"returning after leaving the approach area")
fire("PLAYER_STOPPED_MOVING")
local previous=C_Map
local posX,posY,zone=.6325,.4856,1458
C_Map={GetBestMapForUnit=function() return zone end,GetPlayerMapPosition=function(m)
    assert(m==1458);return {GetXY=function() return posX,posY end}
end}
local function onMap()
    reset();x,y,z,map=nil,nil,nil,nil
    posY=.413;fire("PLAYER_CONTROL_GAINED");fire("PLAYER_STARTED_MOVING")
    for i=1,8 do posY=.413+i*.009;move(nil,nil,nil) end
    fire("PLAYER_STOPPED_MOVING")
end
zone=1457;onMap();expect(before+2,"no fallback outside UC")
zone=1458;faction="Alliance";onMap();expect(before+2,"no opposing flight master")
faction="Horde";onMap();expect(before+3,"approach using the city map without world coordinates")
shown=false;fire("TAXIMAP_OPENED");fire("TAXIMAP_CLOSED");expect(before+3,"no double cue after map fallback")
shown=false;clock=clock+70;fire("PLAYER_CONTROL_GAINED");fire("TAXIMAP_OPENED")
expect(before+3,"control reset must not rearm the same taxi map")
fire("TAXIMAP_CLOSED")
reset();map,x,y,z=0,1604,266,1
fire("PLAYER_CONTROL_GAINED");fire("PLAYER_STARTED_MOVING")
for i=1,5 do posY=.43+i*.006;move(1604-4*i,266,1) end
expect(before+3,"use the same tight radius with a nonzero height")
fire("PLAYER_STOPPED_MOVING")
reset();x,y,z=1572,266,-43
fire("PLAYER_CONTROL_GAINED");fire("PLAYER_STARTED_MOVING")
move(1571,266,-43);expect(before+3,"one yard is not an approach")
move(1568,266,-43);expect(before+4,"walk up from five yards away")
fire("PLAYER_STOPPED_MOVING")
C_Map=previous
print("PASS: Undercity ramp, near start, reapproach and city-map fallback")

-- The last issue can be snoozed and restored without leaving the tower.
-- Drive the actual snooze and reminder code, including the chime.
local chimes=0
function time() return math.floor(clock) end
P.playReminder=function() chimes=chimes+1 end
local issue={key="foodSlots",on=true,ok=false,value="12 / 8",tip="Consumable slots"}
P.checklist=function()
    local row={key=issue.key,on=true,ok=false,value=issue.value,tip=issue.tip}
    local todo,done={row},{}
    P.snoozeApply(db,todo,done,{row},{},false)
    return {todo,total=16,missing=#todo}
end
reset();db.enabled.drawer=true
faction,map,x,y,z="Horde",1,1678,-4355,61
fire("PLAYER_CONTROL_GAINED");fire("PLAYER_STARTED_MOVING")
move(1678,-4325,61)
assert(chimes==1 and shown,"initial approach to Doras")
P.snooze(db,issue,"logout");settingsRefresh()
shown=false
P.snooze(db,issue,nil);settingsRefresh()
assert(not shown and chimes==1,"undo alone must not chime")
move(1678,-4324,61)
assert(chimes==1,"no chime from jitter")
move(1678,-4322,61);move(1678,-4317,61)
assert(chimes==2 and shown,"15/16 after undo should chime on a fresh approach to Doras")
shown=false;fire("TAXIMAP_OPENED");fire("TAXIMAP_CLOSED")
clock=clock+70;move(1678,-4316,61)
assert(chimes==2,"no second chime on the same visit")
fire("PLAYER_STOPPED_MOVING")

-- A silent crossing while ready must not consume the next real approach.
reset();P.snooze(db,issue,"logout");settingsRefresh()
x,y,z=1676,-4356,61
fire("PLAYER_CONTROL_GAINED");fire("PLAYER_STARTED_MOVING")
move(1676,-4326,61);move(1676,-4323,61)
assert(chimes==2 and not shown)
P.snooze(db,issue,nil);settingsRefresh()
move(1676,-4325,61);assert(chimes==2 and not shown,"walking away after undo")
move(1676,-4322,61);move(1676,-4313,61)
assert(chimes==3 and shown,"walk back after crossing while snoozed")
fire("PLAYER_STOPPED_MOVING")
print("PASS: Doras, 15/16 after undo, silent entry, fresh chime and duplicate suppression")

-- Forever returned (1676, -4313.5, 0, 1) beside Doras, even on the
-- tower. Zero is an unavailable elevation, not a measured street level.
reset();faction,map,x,y,z="Horde",1,1676,-4353.5,0
fire("PLAYER_CONTROL_GAINED");fire("PLAYER_STARTED_MOVING")
move(1676,-4337,0);move(1676,-4329,0)
assert(chimes==3 and not shown,"keep a smaller radius without elevation")
move(1676,-4325,0)
assert(chimes==4 and shown,"Doras must chime before interaction with Forever's zero height")
shown=false;move(1676,-4313.5,0)
fire("PLAYER_STOPPED_MOVING");fire("TAXIMAP_OPENED");fire("TAXIMAP_CLOSED")
assert(chimes==4 and not shown,"no repeat at Doras")
reset();x,y,z=-442,-2596,0
fire("PLAYER_CONTROL_GAINED");fire("PLAYER_CONTROL_LOST")
x,y=1676,-4313.5
fire("PLAYER_CONTROL_GAINED");fire("PLAYER_STARTED_MOVING")
move(1676,-4318,0);move(1676,-4323,0)
assert(chimes==4 and not shown,"no chime walking away after landing")
move(1676,-4315,0)
assert(chimes==5 and shown,"walking back to Doras after landing")
fire("PLAYER_STOPPED_MOVING")
print("PASS: live Forever coordinates at Doras, landing and dialogue")
reset();map,x,y,z=0,1604,266,0
fire("PLAYER_CONTROL_GAINED");fire("PLAYER_STARTED_MOVING")
move(1584,266,0)
assert(chimes==5 and not shown,"a distant pass in Undercity with no height")
move(1579,266,0)
assert(chimes==6 and shown,"Forever zero height at the Undercity handler")
fire("PLAYER_STOPPED_MOVING")
reset();map,x,y,z=1,1520,-4405,0
db.enabled.cityExit=true
fire("PLAYER_CONTROL_GAINED");fire("PLAYER_STARTED_MOVING")
move(1510,-4405,0);move(1490,-4405,0)
assert(chimes==7 and shown,"zero elevation must not disable city exits")
fire("PLAYER_STOPPED_MOVING")
reset();faction,map,x,y,z="Alliance",0,-8833,442,nil
fire("PLAYER_CONTROL_GAINED");fire("PLAYER_STARTED_MOVING")
move(-8833,460,nil);assert(chimes==7 and not shown)
move(-8833,470,nil)
assert(chimes==8 and shown,"no elevation at Stormwind must use planar distance too")
fire("PLAYER_STOPPED_MOVING")

-- A restricted number still has type "number" in Forever. Treat 7 as
-- secret here: a type check alone would incorrectly start the ticker.
local restricted=true
function issecretvalue(value) return restricted and value==7 end
reset(); speed=7
fire("PLAYER_CONTROL_LOST"); fire("PLAYER_CONTROL_GAINED")
assert(not tick and not shown,"do not infer motion from restricted speed")
settingsRefresh("cityExit"); settingsRefresh("flightMaster")
assert(not tick,"switches must not compare restricted speed")
fire("PLAYER_STARTED_MOVING"); assert(tick,"a movement event is sufficient")
fire("PLAYER_STOPPED_MOVING"); assert(not tick)
fire("PLAYER_CONTROL_GAINED")
restricted=false
fire("PLAYER_REGEN_ENABLED")
assert(tick,"recover after combat without a second movement event")
fire("PLAYER_STOPPED_MOVING"); speed=0
fire("PLAYER_CONTROL_GAINED"); assert(not tick)
print("PASS: restricted movement speed, settings and recovery")

-- Portable rest can lose its aura before the Zzz change arrives. Observe both
-- outputs: swallowing the sound alone would still interrupt the player.
local instance,auras,blocked="none",{}
function IsInInstance() return instance~="none",instance end
C_UnitAuras={GetPlayerAuraBySpellID=function(id)
    if blocked then error("aura access restricted") end
    return auras[id]
end}
local function rest(value)
    resting=value
    fire("PLAYER_UPDATE_RESTING")
    flush()
end
local function quiet(n,why)
    assert(not shown and chimes==n,why)
end
local function camp(id)
    auras[id]={}
    rest(true)
    auras[id]=nil
    rest(false)
end
reset()
-- Finish the earlier town visit without generating a reminder.
db.enabled.exit=false; rest(false); db.enabled.exit=true
local n=chimes
camp(1331671)
quiet(n,"sleeping bag must not chime or open")
for _,id in ipairs({1289723,1229739}) do
    reset(); camp(id); quiet(n,"campfire must not chime or open")
end
rest(true);rest(false)
assert(shown and chimes==n+1,"camp must not consume the next real departure")
n=chimes; reset()
-- A delayed aura may only appear after sitting. Never rescan bags on aura updates.
rest(true)
local reads=scans
auras[1289723]={}; fire("UNIT_AURA","player"); flush()
assert(scans==reads,"aura-only update must not read the bags")
auras={}; fire("UNIT_AURA","player"); clock=clock+75
rest(false); quiet(n,"lost camp aura followed by departure")
-- These buffs can persist for hours or reach a nearby inn.
auras={[429959]={},[1229741]={},[1283391]={}}
rest(true); rest(false)
assert(shown and chimes==n+1,"nearby smoke and lasting buffs are not a camp visit")
n=chimes; reset(); auras={}
for _,kind in ipairs({"party","raid"}) do
    instance=kind; blocked=true; combat=true
    rest(true); rest(false)
    combat=false; blocked=false;fire("PLAYER_REGEN_ENABLED");flush()
    quiet(n,"no delayed instance alert")
end
-- Crossing an instance boundary may change both IsResting and IsInInstance.
rest(true); fire("PLAYER_LEAVING_WORLD")
instance="none"; resting=false; fire("PLAYER_ENTERING_WORLD");flush()
quiet(n,"leaving a dungeon while rested")
rest(true);fire("PLAYER_LEAVING_WORLD")
instance="party"; resting=false; fire("PLAYER_ENTERING_WORLD");flush()
quiet(n,"zoning into a dungeon must not pop a queued departure")
-- Zoning from rested to rested must not carry the camp flag into an inn.
rest(true);fire("PLAYER_LEAVING_WORLD")
instance="none";fire("PLAYER_ENTERING_WORLD");flush()
rest(false)
assert(shown and chimes==n+1,"inn departure after a dungeon")
n=chimes;reset()
db.enabled.enter=true
resting=true; fire("PLAYER_UPDATE_RESTING")
auras[1331671]={};fire("UNIT_AURA","player");flush()
quiet(n,"late sleeping bag aura overrides opt-in arrival")
auras={};rest(false);quiet(n,"sleeping bag exit")
db.enabled.campReminders=true;db.enabled.enter=false
camp(1331671)
assert(shown and chimes==n+1,"explicitly restored camp alerts")
n=chimes;reset();db.enabled.exit=false
camp(1289723);quiet(n,"camp switch cannot enable a disabled direction")
db.enabled.exit=true;db.enabled.campReminders=false
-- A secret result or failed query is not proof of portable rest.
restricted=true; auras[1331671]=7
rest(true);blocked=true;fire("UNIT_AURA","player");rest(false)
assert(shown and chimes==n+1,"unreadable auras must not disable ordinary departures")
restricted=false;blocked=false;auras={}
n=chimes;reset()
combat=true;rest(true)
auras[1229739]={};combat=false;fire("PLAYER_REGEN_ENABLED");flush()
auras={};rest(false);quiet(n,"recover campsite detection after combat")
print("PASS: portable rest, dungeon transitions, delayed and restricted auras, independent inn alerts")
