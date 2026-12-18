local _, P = ...
local active, refresh

local function key(row)
    return row.preference or row.key
end

local function expired(entry,now)
    return entry.untilTime and not entry.departed and entry.untilTime<=now
end

local function arm(db,id,entry)
    if not entry.untilTime then return end
    C_Timer.After(math.max(0,entry.untilTime-time()),function()
        if db~=active or db.snoozes[id]~=entry or entry.departed then return end
        if not expired(entry,time()) then arm(db,id,entry); return end
        db.snoozes[id] = nil
        refresh()
    end)
end

function P.snoozeInit(db,callback)
    active,refresh = db,callback
    db.snoozes = db.snoozes or {}
    for id,entry in pairs(db.snoozes) do
        if expired(entry,time()) then db.snoozes[id] = nil
        else arm(db,id,entry) end
    end
end

function P.clearSessionSnoozes()
    for id,entry in pairs(active.snoozes) do
        if entry.mode=="logout" then active.snoozes[id] = nil end
    end
end

function P.snooze(db,row,mode)
    if not row.key or not row.on then return end
    local id = key(row)
    db.snoozes = db.snoozes or {}
    if not mode then db.snoozes[id] = nil; return end
    if (row.ok and not row.snooze) or (mode~="ten" and mode~="trip" and mode~="logout") then return end
    local entry = {mode=mode}
    if mode=="ten" or (mode=="trip" and IsResting() and not UnitOnTaxi("player")) then
        entry.untilTime = time()+600
    elseif mode=="trip" then
        entry.departed = time()
    end
    db.snoozes[id] = entry
    arm(db,id,entry)
end

-- An exception protects every eligible stack of an item, not a bag slot.
-- Permanent ignores survive even when none of the item is currently held.
function P.keepItem(db,item,mode)
    if mode=="always" then
        db.ignored[item.id] = item.label
        mode = nil
    end
    P.snooze(db,item,mode)
end

function P.snoozeRest()
    P.returningFromTrip = nil
    if not next(active.snoozes) then return end
    local now, flying, resting = time(), UnitOnTaxi("player"), IsResting()
    local returning
    for id,entry in pairs(active.snoozes) do
        if entry.mode=="trip" then
            if expired(entry,now) then
                active.snoozes[id] = nil
            elseif flying or not resting then
                entry.departed = entry.departed or now
                if flying then entry.untilTime = nil end
            elseif entry.departed then
                -- A step over the boundary must not restart the original timer.
                if entry.untilTime and now-entry.departed<5 then
                    entry.departed = nil
                    if expired(entry,now) then active.snoozes[id] = nil end
                else
                    returning = true
                end
            end
        end
    end
    if not returning then return end
    -- One return timer for all tasks. Ignore brief crossings and flyovers.
    local token = {}
    P.returningFromTrip = token
    C_Timer.After(2,function()
        if P.returningFromTrip~=token then return end
        P.returningFromTrip = nil
        if not IsResting() or UnitOnTaxi("player") then return end
        for id,entry in pairs(active.snoozes) do
            if entry.mode=="trip" and entry.departed then active.snoozes[id] = nil end
        end
        refresh()
    end)
end

-- Resolve real shortages first, so bank reserves and quantities never depend
-- on a manual check. A cold item cache cannot prove that a task cleared.
function P.snoozeApply(db,todo,ready,checks,custom,loading,buildID,items,worn)
    if not db.snoozes or not next(db.snoozes) then return end
    if not loading then
        local seen = {}
        for _,list in ipairs({checks,custom}) do
            for _,row in ipairs(list) do
                local id = key(row)
                if id then
                    seen[id] = true
                    if not row.on or row.ok==nil or (row.ok and not row.unverified) then db.snoozes[id] = nil end
                end
            end
        end
        for id in pairs(db.snoozes) do
            -- Eligibility can change while a stack is locked, reserved or
            -- needed for a quest. Only actual absence ends an item hold.
            local item = tonumber(id:match("^keep:(%d+)$"))
            if item and ((items and items[item]) or (worn and worn[item])) then seen[id] = true end
            local spec = id:match("^spec:([^:]+):")
            if not seen[id] and (not spec or spec==tostring(buildID)) then db.snoozes[id] = nil end
        end
    end
    for i=#todo,1,-1 do
        local row = todo[i]
        local entry = db.snoozes[key(row)]
        if entry and not expired(entry,time()) then
            row.ok, row.snooze = true,entry.mode
            table.remove(todo,i)
            ready[#ready+1] = row
        end
    end
end
