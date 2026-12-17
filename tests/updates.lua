-- No network. Exercise the TOC event loop with several independent copies.
local root = os.getenv("SWICUI_DIR") or "../SwicUI"
local wow = dofile(root.."/tests/wow.lua")
wow.loadAddon(root.."/SwicUI","SwicUI")
local queue, sent, regs, clock = {},{},0,1800000000
local guild,party,raid,combat = true,true,false,false
local version, event, events, result
function GetTime() return clock end
function time() return clock end
function GetLocale() return "enUS" end
function UnitClass() return "Hunter","HUNTER" end
function IsResting() return false end
function IsInGuild() return guild end
function IsInGroup(category) assert(category==1); return party end
function IsInRaid(category) assert(category==1); return raid end
function InCombatLockdown() return combat end
function UnitIsDeadOrGhost() return false end
function UnitOnTaxi() return false end
function issecretvalue(s) return s=="secret" end
LE_PARTY_CATEGORY_HOME=1
Enum={RegisterAddonMessagePrefixResult={Success=0,DuplicatePrefix=1}}
SlashCmdList={}
C_Item={GetItemInfo=function(id) return "Item "..id end}
C_Timer={After=function(delay,fn) assert(delay>=0); queue[#queue+1]=fn end}
C_AddOns={GetAddOnMetadata=function(name,key)
    assert(name=="SwicPreflight" and key=="Version")
    return version
end}
C_ChatInfo={
    RegisterAddonMessagePrefix=function(prefix)
        assert(prefix=="SwicPreflight")
        regs=regs+1
        return result
    end,
    SendAddonMessage=function(prefix,message,channel,target)
        assert(not target and prefix=="SwicPreflight")
        assert(channel=="GUILD" or channel=="PARTY" or channel=="RAID")
        sent[#sent+1]={message,channel}
        return 0
    end,
}
function CreateFrame()
    return {SetScript=function(_,_,fn) event=fn end,RegisterEvent=function(_,e) events[e]=true end}
end
local function flush()
    local pending=queue
    clock=clock+5
    queue={}
    for _,fn in ipairs(pending) do fn() end
end
local function login(v, saved, reload)
    events,version,queue,sent,regs={},v,{},{},0
    SwicPreflightDB=saved
    local P=wow.loadAddon("SwicPreflight","SwicPreflight")
    local handler,registered=event,events
    local t={scans=0,pops=0,notices={}}
    function P.showNotice(_,_,value) t.notices[#t.notices+1]=value end
    t.version=function() return P.newerVersion(t.db) end
    P.panel=function(db,refresh)
        t.db,t.refresh=db,refresh
        return {IsShown=function() return false end, Display=function(_,model,_,auto)
            t.model=model
            if auto then t.pops=t.pops+1 end
        end}
    end
    P.scan=function()
        t.scans=t.scans+1
        return {class="HUNTER",level=1,skills={},condition=100,free=8,generalSlots=16,
            pending={},items={},worn={},drinks=0,water=159}
    end
    P.playReminder=function() t.sound=true end
    function t.fire(e,...)
        assert(registered[e],"missing event "..e)
        handler(nil,e,...)
    end
    function t.hear(msg,channel,prefix)
        t.fire("CHAT_MSG_ADDON",prefix or "SwicPreflight",msg,channel or "GUILD","Other-Realm")
    end
    function t.row(list)
        for _,r in ipairs(t.model[list or 1]) do if r.key=="updates" then return r end end
    end
    t.fire("PLAYER_LOGIN")
    t.fire("PLAYER_ENTERING_WORLD",not reload,reload)
    flush()
    return t
end
result=0
local a=login("1.0.9")
assert(a.row(2) and a.row(2).on and not a.row(),"on by default without a speculative warning")
assert(regs==1 and #sent==2 and sent[1][1]=="1?1.0.9")
local baseline=a.model.total
a.fire("PLAYER_GUILD_UPDATE","player")
a.fire("GROUP_JOINED")
a.fire("PLAYER_ENTERING_WORLD")
flush()
assert(#sent==2,"no duplicate hello on roster or zone events")
local scans=a.scans
for _,s in ipairs({"1!1.0.8","1!1.0.9","1!1.0.10-beta.2","1!1.00.10","1!1.0.10x","1!1.1",
    "1!1.2.3\nfoo","2!1.2.3","1!99.99.99","1!1.0.99999","1!|H1.0.10|h","secret",false}) do a.hear(s) end
a.hear("1!1.0.10","WHISPER"); a.hear("1!1.0.10","RAID"); a.hear("1!1.0.10","GUILD","Other")
a.hear("1!1.0.10","GUILD","secret"); a.hear("1!1.0.10","secret")
flush()
assert(a.scans==scans and not a.row() and #sent==2,"ignore unrelated, malformed or stale messages")
a.hear("1!1.0.10"); flush()
assert(a.version()=="1.0.10" and not a.row() and a.scans==scans)
assert(a.model.total==baseline and a.pops==0 and not a.sound,"a report never changes readiness")
scans=a.scans
for i=1,100 do a.hear("1!1.0.10"); a.hear("1!1.0.8") end
flush()
assert(scans==a.scans and #sent==2,"duplicates or replies don't cause scans or more replies")
a.hear("1?1.1.0","PARTY"); a.hear("1!1.0.12"); flush()
assert(a.version()=="1.1.0" and #sent==2 and not a.row() and #a.notices==0,"late reports wait for next login")
local saved=a.db
local b=login("1.0.9",saved)
assert(not b.row() and b.notices[1]=="1.1.0" and b.model.total==baseline,"persist newer version across login")
b.fire("PLAYER_ENTERING_WORLD",false,false);b.hear("1!1.2.0");flush()
assert(#b.notices==1 and not b.row(),"one notification per login")
local reload=login("1.0.9",saved,true)
assert(#reload.notices==0 and reload.version()=="1.2.0","reload is not login")
saved.peerVersion="1.1.0"
local c=login("1.1.0",saved)
assert(not c.row() and not c.db.peerVersion,"clear after installing")
local d=login("1.0.0")
local hello=sent[1][1]
local e=login("1.0.1")
for i=1,100 do e.hear(hello) end
flush()
assert(#sent==3 and sent[3][1]=="1!1.0.1" and sent[3][2]=="GUILD","one delayed reply to older copies")
d.hear(sent[3][1]); flush()
assert(d.version()=="1.0.1" and not d.row() and not e.row(),"older player gets the newer player's actual version")
e.hear(hello); flush(); assert(#sent==3,"rate limit replies")
clock=clock+400
e.hear(hello); e.hear("1!1.0.1"); flush()
assert(#sent==3,"another reply already covered this version")
e.hear(hello); e.db.enabled.updates=false; e.refresh("updates"); flush()
assert(#sent==3 and not e.row(2).on,"off cancels scheduled reply")
e.hear("1!1.0.2"); flush(); assert(not e.row())
e=login("1.0.1",e.db)
assert(regs==0 and #sent==0 and not e.row(2).on,"preserve explicit opt-out")
e.db.enabled.updates=true; e.refresh("updates"); flush()
assert(regs==1 and #sent==2,"enable without reload")
e.hear("1!2.0.0"); flush()
assert(e.version()=="2.0.0" and not e.row())
e.db.enabled.updates=false; e.refresh("updates")
assert(not e.row() and not e.db.peerVersion,"off removes the reminder and forgets the sighting")
guild,party=false,false
local f=login("1.0.0")
assert(#sent==0)
f.hear("1?1.0.1"); flush(); assert(not f.row())
party,raid=true,true
f.fire("GROUP_JOINED"); flush()
assert(#sent==1 and sent[1][2]=="RAID")
f.hear("1?0.9.0","RAID"); party=false; flush(); assert(#sent==1,"recheck membership before delayed reply")
party=true
f.hear("1?0.9.0","RAID"); f.fire("PLAYER_LEAVING_WORLD"); flush(); assert(#sent==1)
f.fire("PLAYER_ENTERING_WORLD"); flush()
f.hear("1!1.2.3","RAID"); flush(); assert(f.version()=="1.2.3" and not f.row())
clock=clock+7*86400
f.refresh(); assert(not f.version() and not f.row() and not f.db.peerVersion,"expire stale reports")
guild=true;party,raid=false,false
result=3
local g=login("1.0.0")
g.hear("1?1.0.1"); flush()
assert(#sent==0 and not g.row(),"prefix refused")
result=1
local h=login("1.0.0")
assert(#sent==1,"already registered prefix")
h.hear("1!1.0.1"); flush()
assert(h.version()=="1.0.1" and not h.row())
assert(not login("dev").row() and #sent==0)
local stale=login("1.0.0",{peerAt=clock+300,peerVersion="1.1.0"})
assert(not stale.row() and not stale.db.peerVersion,"ignore a future timestamp")
stale.hear("1?1.0.1")
combat=true
flush()
assert(stale.version()=="1.0.1" and not stale.row() and not stale.sound and stale.pops==0)
local deferred=login("1.0.0",stale.db)
for i=1,12 do flush() end
assert(#deferred.notices==0,"no notice in combat")
combat=false;flush()
assert(#deferred.notices==1 and not deferred.sound)
local early
-- Simulate a guild report arriving after the hello, before the notice.
local oldAfter=C_Timer.After
local later
C_Timer.After=function(delay,fn)
    if delay==8 then later=fn else oldAfter(delay,fn) end
end
early=login("1.0.0")
early.hear("1!1.2.1");assert(later);later()
assert(early.notices[1]=="1.2.1" and not early.row())
local gone=login("1.0.0",early.db)
gone.fire("PLAYER_LEAVING_WORLD");later()
assert(#gone.notices==0,"cancel after leaving world")
local off=login("1.0.0",early.db)
off.db.enabled.updates=false;off.refresh("updates");later()
assert(not off.db.peerVersion and #off.notices==0)
C_Timer.After=oldAfter
combat=false
party=true
local switched=login("1.0.1")
switched.hear("1?1.0.0","PARTY")
switched.fire("GROUP_LEFT",1)
switched.fire("GROUP_JOINED",1)
flush()
assert(#sent==3 and sent[3][1]=="1?1.0.1" and sent[3][2]=="PARTY","do not reply to a different party")
local send=C_ChatInfo.SendAddonMessage
C_ChatInfo.SendAddonMessage=function() return 3 end
switched.hear("1?1.0.0","PARTY"); flush()
C_ChatInfo.SendAddonMessage=send
clock=clock+90
switched.hear("1?1.0.0","PARTY"); flush()
assert(#sent==4 and sent[4][1]=="1!1.0.1","throttled reply should not consume cooldown")
C_ChatInfo.SendAddonMessage=function() error("unavailable") end
local failed=login("1.0.0")
C_ChatInfo.SendAddonMessage=send
failed.fire("PLAYER_GUILD_UPDATE","player"); flush()
assert(#sent==2,"failed hello should not consume cooldown")
C_ChatInfo=nil
assert(not login("1.0.0").row() and #sent==0)
print("PASS: peer version exchange, semantic ordering, privacy, caching, expiry and opt-out")
