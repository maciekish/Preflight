-- Simulate the TOC event loop and delayed, shared inspection results.
local lib = os.getenv("SWICUI_DIR") or "../SwicUI"
local wow = dofile(lib.."/tests/wow.lua")
local UI = wow.loadAddon(lib.."/SwicUI","SwicUI")
local now, leader, combat, raid, instance, restricted = 1000, false
local members, writes, requests, callback = {}, {}, {}
local function join(id,class,role)
    local m = {guid=id,class=class,role=role or "DAMAGER"}
    members[#members+1]=m
    return m
end
local me = join("Me","PALADIN")
local warrior = join("War","WARRIOR")
local function unit(u) return members[u=="player" and 1 or tonumber(u:sub(6))+1] end
function time() return now end
GetTime=time
function GetRealmName() return "Realm" end
function UnitName(u) local m=unit(u); return m.name or m.guid,m.realm end
function UnitGUID(u) return unit(u).guid end
function UnitClass(u) return "",unit(u).class end
function UnitIsConnected(u) return not unit(u).offline end
function UnitIsGroupLeader(u) assert(u=="player"); return leader end
function UnitGroupRolesAssigned(u) return unit(u).role end
function UnitIsPlayer() return true end
function GetNumGroupMembers() return #members>1 and #members or 0 end
function IsInRaid() return raid end
LE_PARTY_CATEGORY_HOME,LE_PARTY_CATEGORY_INSTANCE=1,2
function IsInGroup(category) if category==2 then return instance end return #members>1 end
function IsResting() return false end
function InCombatLockdown() return combat end
local scenario
C_Scenario={IsInScenario=function() return scenario end}
function UnitInPartyIsAI(u) return unit(u).ai end
function HasLFGRestrictions() return restricted end
function CanShowSetRoleButton() return true end
function AreClassRolesSoftSuggestions() return false end
function UnitGetAvailableRoles(u) return not unit(u).noTank,true,true end
function issecretvalue(x) return x=="secret" end
C_Timer={After=function() end}
SlashCmdList={}
local db={enabled={drawer=false,updates=false}}
local event, registered, refresh
function CreateFrame()
    return {RegisterEvent=function(_,e) registered[e]=true end,SetScript=function(_,_,f) event=f end}
end
local function fire(e,...)
    assert(registered[e],"missing event "..e)
    event(nil,e,...)
end
local function login(reload)
    registered,callback,requests={},nil,{}
    SwicPreflightDB=db
    local P=wow.loadAddon("SwicPreflight","SwicPreflight")
    P.scan=function() return {pending={}} end
    P.panel=function(_,fn) refresh=fn; return {IsShown=function() return false end} end
    fire("PLAYER_LOGIN")
    fire("PLAYER_ENTERING_WORLD",not reload,reload)
end
function UI.inspect.subscribe(fn) assert(not callback); callback=fn end
function UI.inspect.request(k,g,due) assert(due>=now); requests[k]=g end
function UI.inspect.cancel(k) requests[k]=nil end
local function waiting(m)
    for _,g in pairs(requests) do if g==m.guid then return true end end
end
local function result(m,tree,checked)
    for k,g in pairs(requests) do if g==m.guid then requests[k]=nil end end
    callback(m.guid,{class=m.class,tree=tree,checked=checked or now,at=now})
end
local attempts=0
function UnitSetRole(u,r)
    assert(leader and not combat and not raid and not instance and not restricted and db.enabled.partyRoles)
    local m=unit(u)
    assert(m.role~=r and not m.offline)
    attempts=attempts+1
    if m.reject then return false end
    writes[#writes+1]=m.guid..":"..r
    local before=m.role
    m.role=r
    fire("ROLE_CHANGED_INFORM",m.guid,"Me",before,r)
    fire("PLAYER_ROLES_ASSIGNED")
    return true
end
local function toggle(on)
    db.enabled.partyRoles=on
    refresh("partyRoles")
end
local function roster() fire("GROUP_ROSTER_UPDATE") end
local function promote(on)
    leader=on
    fire("PARTY_LEADER_CHANGED")
end
login()
roster()
assert(not callback and not next(requests) and not db.enabled.partyRoles)
toggle(true)
assert(not next(requests),"nonleader must not initiate checks")
local priest=join("Priest","PRIEST")
roster()
priest.role="TANK"
fire("PLAYER_ROLES_ASSIGNED")
priest.role="DAMAGER"
roster()
promote(true)
assert(waiting(warrior) and waiting(me) and not waiting(priest))
result(warrior,3,now-1)
assert(#writes==0,"old cache")
result(warrior,3)
result(me,1)
assert(writes[1]=="War:TANK" and writes[2]=="Me:HEALER")
result(priest,2)
assert(#writes==2,"override before leadership")
warrior.role="DAMAGER"
fire("ROLE_CHANGED_INFORM","War","Other","TANK","DAMAGER")
members[2],members[3]=members[3],members[2]
roster()
promote(false)
promote(true)
result(warrior,3)
assert(#writes==2,"manual change followed a party slot instead of the player")
local slow=join("Slow","WARRIOR")
roster()
fire("ROLE_CHANGED_INFORM","Slow-Realm","Other","DAMAGER","HEALER")
result(slow,3)
assert(#writes==2,"manual event arrived before the roster")
local shaman=join("Sham","SHAMAN")
roster()
assert(waiting(shaman))
shaman.role="NONE"
result(shaman,3)
assert(#writes==2,"late inspect undid an unannounced clear")
login(true)
result(warrior,3)
result(shaman,3)
assert(#writes==2,"reload lost manual choices")
local druid=join("Bear","DRUID")
roster()
result(druid,2)
result(druid,3)
assert(#writes==2,"ambiguous Feral or later spec changes")
members={me}
fire("GROUP_LEFT",1)
assert(not next(requests))
local classes={
    WARRIOR="DDT", PALADIN="HTD", PRIEST="HHD", DRUID="D-H", SHAMAN="DDH",
    MAGE="DDD", WARLOCK="DDD", ROGUE="DDD", HUNTER="DDD",
}
local roles={H="HEALER",D="DAMAGER",T="TANK"}
for class,s in pairs(classes) do
    for tree=1,3 do
        local m=join("New",class,"NONE")
        roster()
        result(m,tree)
        assert(m.role==(roles[s:sub(tree,tree)] or "NONE"),class..tree)
        table.remove(members)
        roster()
    end
end
combat=true
local late=join("Late","PRIEST","secret")
roster()
late.role="DAMAGER"
combat=false
fire("PLAYER_REGEN_ENABLED")
assert(waiting(late),"join with unreadable role")
result(late,1)
assert(late.role=="HEALER")
table.remove(members)
roster()
local hidden=join("Hidden","PRIEST","secret")
combat=true
roster()
fire("ROLE_CHANGED_INFORM","Hidden","Other","DAMAGER","NONE")
hidden.role="NONE"
combat=false
fire("PLAYER_REGEN_ENABLED")
result(hidden,1)
assert(hidden.role=="NONE","manual clear before first readable role")
local twin=join("Cross","PRIEST")
twin.name,twin.realm="Hidden","Different"
roster()
fire("ROLE_CHANGED_INFORM","Hidden-Realm","Other","NONE","DAMAGER")
fire("ROLE_CHANGED_INFORM","Hidden-Different","Other","DAMAGER","DAMAGER")
result(twin,1)
assert(twin.role=="HEALER","same-name player on a different realm")
local rejected=join("Reject","PRIEST")
rejected.reject=true
roster()
local before=attempts
result(rejected,1)
roster()
result(rejected,1)
assert(attempts==before+1 and rejected.role=="DAMAGER","never retry a declined assignment in a loop")
members={me}
fire("GROUP_LEFT",1)
local alt=join("New","WARRIOR")
roster()
combat=true
result(alt,3)
assert(alt.role=="DAMAGER")
combat=false
fire("PLAYER_REGEN_ENABLED")
result(alt,3)
assert(alt.role=="TANK")
local spare=join("Other","PRIEST")
roster()
promote(false)
result(spare,1)
assert(spare.role=="DAMAGER" and not next(requests))
promote(true)
toggle(false)
result(spare,2)
assert(not next(requests) and spare.role=="DAMAGER")
toggle(true)
for _,flag in ipairs({"raid","instance","lfg"}) do
    raid,instance,restricted=flag=="raid",flag=="instance",flag=="lfg"
    roster()
    result(spare,2)
    assert(spare.role=="DAMAGER")
end
raid,instance,restricted=false,false,false
roster()
result(spare,nil)
assert(spare.role=="DAMAGER","unknown talent points")
spare.offline=true
result(spare,1)
assert(spare.role=="DAMAGER")
spare.offline=false
roster()
result(spare,1)
assert(spare.role=="HEALER")
local bot=join("Bot","WARRIOR")
bot.ai=true
roster()
result(bot,3)
assert(bot.role=="DAMAGER")
table.remove(members)
roster()
local gone=join("Gone","WARRIOR")
roster()
table.remove(members)
local other=join("Different","WARRIOR")
roster()
result(gone,3)
assert(other.role=="DAMAGER","slot reused")
scenario=true
result(other,3)
assert(other.role=="DAMAGER")
scenario=false
other.noTank=true
result(other,3)
assert(other.role=="DAMAGER","disallowed role")
fire("PLAYER_LEAVING_WORLD")
result(other,3)
assert(not next(requests))
print("PASS: party joins, promotion, delayed inspections, class trees and manual overrides")
