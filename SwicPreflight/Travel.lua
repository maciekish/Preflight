local _, P = ...

-- Forever 1.60.1: world coordinates in yards, matching UnitPosition.
-- Routed TaxiNodes only; exclude BG, quest, transport and PvP tower nodes.
-- {north, west, reference elevation, Alliance/Horde/both, druid-only}.
local flights = {
    [0] = {
        {-8833,479,110,"A"}, -- Stormwind
        {-10629,1037,34,"A"}, -- Sentinel Hill
        {-9429,-2231,69,"A"}, -- Lakeshire
        {-4822,-1155,502,"A"}, -- Ironforge
        {-3792,-783,9,"A"}, -- Menethil Harbor
        {-5422,-2930,347,"A"}, -- Thelsamar
        {479,1537,131,"H"}, -- The Sepulcher
        {1567,266,-43,"H"}, -- Undercity: Michael Garrett (63.25, 48.56), not the mount spawn
        {-10515,-1262,41,"A"}, -- Darkshire
        {0,-860,59,"H"}, -- Tarren Mill
        {-711,-515,26,"A"}, -- Southshore
        {-1241,-2515,22,"A"}, -- Refuge Pointe
        {-916,-3497,70,"H"}, -- Hammerfall
        {-14444,510,26,"H"}, -- Booty Bay
        {-14473,464,36,"A"}, -- Booty Bay
        {-12414,146,3,"H"}, -- Grom'gol
        {-6634,-2180,244,"H"}, -- Kargath
        {284,-2003,195,"A"}, -- Aerie Peak
        {-11112,-3436,79,"A"}, -- Nethergarde Keep
        {-10457,-3279,21,"H"}, -- Stonard
        {931,-1430,65,"A"}, -- Chillwind Camp
        {2271,-5341,87,"A"}, -- Light's Hope Chapel
        {2327,-5287,82,"H"}, -- Light's Hope Chapel
        {-7504,-2188,166,"H"}, -- Flame Crest
        {-8365,-2738,185,"A"}, -- Morgan's Vigil
        {-6553,-1168,309,"A"}, -- Thorium Point
        {-6555,-1100,310,"H"}, -- Thorium Point
        {-635,-4720,5,"H"}, -- Revantusk Village
        {-7924,-4783,22,"H"}, -- Rog'mar
        {-9104,-4830,23,"A"}, -- Farholde Keep
    },
    [1] = {
        {-1197,30,177,"H"}, -- Thunder Bluff
        {1676,-4313,61,"H"}, -- Orgrimmar: Doras (45.1, 63.9), not the mount spawn
        {-442,-2596,96,"H"}, -- Crossroads
        {6341,558,16,"A"}, -- Auberdine
        {8644,841,23,"A"}, -- Rut'theran Village
        {2827,-289,107,"A"}, -- Astranaar
        {967,1040,104,"H"}, -- Sun Rock Retreat
        {-5408,-2414,90,"H"}, -- Freewind Post
        {-4492,-776,-40,"A"}, -- Thalanaar
        {-3825,-4517,10,"A"}, -- Theramore
        {2681,1462,233,"A"}, -- Stonetalon Peak
        {139,1326,194,"A"}, -- Nijel's Point
        {-1768,3264,5,"H"}, -- Shadowprey Village
        {-7224,-3735,8,"A"}, -- Gadgetzan
        {-7049,-3780,10,"H"}, -- Gadgetzan
        {-4374,3339,12,"A"}, -- Feathermoon
        {-4420,199,25,"H"}, -- Camp Mojache
        {3662,-4390,113,"H"}, -- Valormok
        {5068,-337,367,"H"}, -- Bloodvenom Post
        {7458,-2487,462,"A"}, -- Moonglade
        {6799,-4742,702,"A"}, -- Everlook
        {6813,-4611,711,"H"}, -- Everlook
        {-3147,-2842,35,"H"}, -- Brackenwall Village
        {3375,997,5,"H"}, -- Zoram'gar Outpost
        {2302,-2525,104,"H"}, -- Splintertree Post
        {7794,-2403,489,"A",true}, -- Nighthaven (druids)
        {7788,-2404,490,"H",true}, -- Nighthaven (druids)
        {2722,-3881,101,"A"}, -- Talrendis Point
        {6206,-1950,571,"A"}, -- Talonbranch Glade
        {7470,-2123,492,"H"}, -- Moonglade
        {-6811,837,50,"H"}, -- Cenarion Hold
        {-6762,772,89,"A"}, -- Cenarion Hold
        {-2381,-1883,96,"H"}, -- Camp Taurajo
        {-6114,-1143,-188,"B"}, -- Marshal's Refuge
        {-895,-3773,11,"B"}, -- Ratchet
        {5283,-3307,1659,"B"}, -- Summit of Eternity
        {4394,-2836,1108,"B"}, -- Tainted Foothills
    },
}

-- A short outbound lane on the city side of each gate, not a radius
-- around a busy intersection. North and west are positive in world space.
-- {north,west, outward north/west unit vector, length, half-width, floor}.
local exits = {
    [0] = {
        A = {
            {-8940,565, -.71,-.71, 70,27}, -- Stormwind, Valley of Heroes
            {-4982,-895, -.71,.71, 54,22}, -- Ironforge, Gates of Ironforge
        },
        H = {
            {1700,239, 1,0, 54,33,-90},    -- Undercity, Trade Quarter lifts
            {1795,239, 1,0, 59,31,42},     -- Ruins of Lordaeron, north
            {1670,553, 0,1, 52,27},        -- west sewer tunnel
        },
    },
    [1] = {
        A = {
            {9950,2010, 0,-1, 63,25},      -- Darnassus, Warrior's Terrace
            {9947,2630, 0,1, 46,21},       -- portal to Rut'theran
        },
        H = {
            {1476,-4405, -1,0, 62,25},     -- Orgrimmar, Valley of Strength
            {1692,-3902, -.45,.89, 59,37}, -- Valley of Spirits west bridge
            {-1298,188, -.71,.71, 46,24,90}, -- Thunder Bluff, southwest lift
            {-1033,-39, .89,-.45, 44,21,90}, -- northeast lift
        },
    },
}
local sides = {Horde="H", Alliance="A"}
local lastX, lastY, lastMap, latched
local candidate, startX, startY, quietDistance

-- Forever reports zero even on Doras's tower. Don't rely on elevation
-- at any flight master. Keep the horizontal approach radius tight.
local function flightAt(x,y,map,side)
    for _,p in ipairs(flights[map]) do
        if (p[4]==side or p[4]=="B") and math.abs(x-p[1])<42 then
            local radius = latched==p and not quietDistance and 41 or 14
            if (x-p[1])^2+(y-p[2])^2<=radius^2 and (not p[5] or select(2,UnitClass("player"))=="DRUID") then
                return p
            end
        end
    end
end

local function exitAt(x,y,z,map,side)
    for _,p in ipairs(exits[map][side]) do
        local a,b = p[1]-x,p[2]-y
        local distance = a*p[3]+b*p[4]
        local across = math.abs(a*p[4]-b*p[3])
        if (not p[7] or z>=p[7]) then
            if p==latched and distance>=-15 and distance<p[5]+15 and across<p[6]+12 then return p end
            if distance>=0 and distance<=p[5] and across<=p[6] then
                if candidate~=p then
                    candidate,startX,startY = p,x,y
                else
                    local dx,dy = x-startX,y-startY
                    local forward = dx*p[3]+dy*p[4]
                    if forward<0 then
                        startX,startY = x,y
                    elseif forward>=12 and forward>=.55*math.sqrt(dx*dx+dy*dy) then
                        return p
                    end
                end
                return
            end
        end
    end
    candidate=nil
end

-- A missing world position should not disable approaches on the UC ramp.
-- Convert only map 1458 using Forever UiMapAssignment 46768.
-- Never infer a city exit from the map fallback.
function P.travelPosition()
    local x,y,z,map
    if UnitPosition then x,y,z,map = UnitPosition("player") end
    if x and y and map then return x,y,z,map end
    if (not map or map==0) and C_Map and C_Map.GetBestMapForUnit and C_Map.GetPlayerMapPosition
        and C_Map.GetBestMapForUnit("player")==1458 then
        local point = C_Map.GetPlayerMapPosition(1458,"player")
        if point then
            local h,v = point:GetXY()
            if h and v then return 1877.945-v*640.104,873.193-h*959.375,nil,0 end
        end
    end
    if z then return x,y,z,map end
end

-- Sample only while moving. A map transition, teleport, landing or reload
-- establishes a baseline. Stopping at a flight master never rearms the alert.
function P.approach(enabled, reset)
    local x,y,z,map = P.travelPosition()
    local side = sides[UnitFactionGroup("player")]
    if not side or not flights[map] or not x or not y
        or UnitOnTaxi("player") or UnitIsDeadOrGhost("player") then
        lastMap,latched,candidate,quietDistance = nil,nil,nil,nil
        return
    end
    local dx,dy = x-(lastX or x),y-(lastY or y)
    local previous = latched
    local baseline = reset or map~=lastMap or dx*dx+dy*dy>50^2
    lastX,lastY,lastMap = x,y,map
    if baseline then latched,candidate=nil,nil end
    local flight = enabled.flightMaster~=false and flightAt(x,y,map,side)
    local place = flight or (z and not baseline and enabled.cityExit~=false and exitAt(x,y,z,map,side))
    local entered = place and place~=latched and not baseline
    -- A baseline inside the radius suppresses only the arrival itself.
    -- Require real inward travel before warning. Walking away, including
    -- dismounting from a taxi, must never be interpreted as departing.
    if not flight then
        quietDistance = nil
    elseif baseline then
        quietDistance = math.sqrt((x-flight[1])^2+(y-flight[2])^2)
    elseif quietDistance then
        local distance = math.sqrt((x-flight[1])^2+(y-flight[2])^2)
        quietDistance = math.max(quietDistance,distance)
        local inward = math.max(3,math.min(6,quietDistance/2))
        if distance<=13 and quietDistance-distance>=inward then
            quietDistance,entered = nil,true
        end
    end
    latched = place
    if place then return flight and "flightMaster" or "cityExit",entered,place==previous end
end
