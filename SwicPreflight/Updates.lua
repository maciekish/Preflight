local addon, P = ...
local prefix = "SwicPreflight"
local installed = C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(addon,"Version")

-- Only canonical, bounded stable releases may appear in a notice.
-- Treat every report as a hint: never relay it or accept arbitrary text.
local function number(version)
    if type(version)~="string" or #version>11 then return end
    local a,b,c = version:match("^(%d%d?%d?)%.(%d%d?%d?)%.(%d%d?%d?)$")
    if not a or a:match("^0%d") or b:match("^0%d") or c:match("^0%d") then return end
    return tonumber(a)*1000000 + tonumber(b)*1000 + tonumber(c)
end
local mine = number(installed)
local function plausible(n)
    return mine and n and math.floor(n/1000000)<=math.floor(mine/1000000)+1
end

function P.newerVersion(db)
    local n = number(db.peerVersion)
    local age = type(db.peerAt)=="number" and time()-db.peerAt
    if db.enabled.updates~=false and plausible(n) and n>mine and age and age>=0 and age<7*86400 then
        return db.peerVersion,installed
    end
    db.peerVersion,db.peerAt = nil,nil
end

local registered, active, hello
local sent, replied, pending = {}, {}, {}
local function member(channel)
    if channel=="GUILD" then return IsInGuild() end
    if channel~="PARTY" and channel~="RAID" then return false end
    if not IsInGroup(LE_PARTY_CATEGORY_HOME) then return false end
    return channel==(IsInRaid(LE_PARTY_CATEGORY_HOME) and "RAID" or "PARTY")
end

-- Protocol 1: '?' announces our version and asks for newer ones;
-- '!' answers an older copy without requesting any further replies.
local function send(kind,channel,history)
    local ok,result = pcall(C_ChatInfo.SendAddonMessage,prefix,kind..installed,channel)
    if ok and (result==0 or result==true) then history[channel] = GetTime() end
end

function P.leftGroup(category)
    if category~=LE_PARTY_CATEGORY_HOME then return end
    for _,channel in ipairs({"PARTY","RAID"}) do
        pending[channel],sent[channel],replied[channel] = nil,nil,nil
    end
end

local function announce()
    hello = nil
    if not active then return end
    local now = GetTime()
    for _,channel in ipairs({"GUILD","PARTY","RAID"}) do
        local interval = channel=="GUILD" and 1800 or 60
        if member(channel) and (not sent[channel] or now-sent[channel]>=interval) then
            send("1?",channel,sent)
        end
    end
end

local loginPanel
local function loginNotice(db)
    if not loginPanel then return end
    local latest = P.newerVersion(db)
    local panel = loginPanel
    if latest and (InCombatLockdown() or panel:IsShown() or (panel.settings and panel.settings:IsShown())) then
        C_Timer.After(2,function() loginNotice(db) end)
        return
    end
    loginPanel = nil
    if latest then P.showNotice(panel,db,latest) end
end

function P.updateSharing(db, inWorld, login)
    active = nil
    if not inWorld or db.enabled.updates==false then
        pending,loginPanel = {},nil
        if not inWorld then return end
        db.peerVersion,db.peerAt = nil,nil
        return
    end
    if login and not loginPanel then
        -- Allow our hello and the randomized peer reply before taking
        -- one snapshot. Later reports are saved for the next login.
        loginPanel = login
        C_Timer.After(8,function() loginNotice(db) end)
    end
    if not mine or not C_ChatInfo or not C_ChatInfo.SendAddonMessage then return end
    if not registered then
        local ok,result = pcall(C_ChatInfo.RegisterAddonMessagePrefix,prefix)
        registered = ok and (result==true or result==0 or result==1)
        if not registered then return end
    end
    active = true
    if not hello then
        hello = true
        C_Timer.After(3,announce)
    end
end

function P.receiveVersion(db, key, message, channel)
    if not active or db.enabled.updates==false then return end
    if issecretvalue and (issecretvalue(key) or issecretvalue(message) or issecretvalue(channel)) then return end
    if key~=prefix or type(message)~="string" or #message>13 or not member(channel) then return end
    local kind,version = message:match("^1([?!])(.+)$")
    local n = number(version)
    if not plausible(n) then return end
    if n>=mine then
        pending[channel] = nil
        if n==mine then return end
        local last = number(P.newerVersion(db))
        if last and last>n then return end
        db.peerVersion,db.peerAt = version,time()
        return n~=last
    end
    if kind~="?" or pending[channel] or (replied[channel] and GetTime()-replied[channel]<300) then return end
    -- Give someone else a chance to answer first. A matching or newer
    -- announcement, disabling the check or leaving the world cancels this.
    local token = {}
    pending[channel] = token
    C_Timer.After(.5+math.random()*3,function()
        if pending[channel]~=token then return end
        pending[channel] = nil
        if active and db.enabled.updates~=false and member(channel) then
            send("1!",channel,replied)
        end
    end)
end
