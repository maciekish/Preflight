-- Load the optional adapter alone so its mocks cannot change the checklist.
local previous = {}
local names = {"C_Map", "GetLibQuestieDB", "CreateVector2D", "UnitFactionGroup", "Enum", "C_AddOns", "C_Timer"}
for _,key in ipairs(names) do previous[key] = _G[key] end
local P
local function reload()
    P = {}
    assert(loadfile("SwicPreflight/Vendors.lua"))("SwicPreflight", P)
    assert(P.vendorUnavailable()==false)
end
reload()
local function nectar() return P.nearestVendor({1708}) end
GetLibQuestieDB=nil
C_AddOns={IsAddOnLoaded=function() return false end}
assert(not nectar() and not P.vendorUnavailable())
C_AddOns.IsAddOnLoaded=function(name) return name=="QuestieDB" end
assert(not nectar() and P.vendorUnavailable(),"loaded but incompatible provider")
reload()
local requests, reads, projections = 0,0,0
local player, faction = {0.4,0.65}, "Alliance"
local zones = {
    [1429]={"Elwynn Forest",0,0}, [1453]={"Stormwind City",0,0.1},
    [1412]={"Mulgore",1,0}, [300]={"Dungeon",0,0},
    [1413]={"The Barrens",1,0}, [1433]={"Redridge Mountains",0,0},
}
Enum={UIMapType={Zone=3,Dungeon=4}}
function UnitFactionGroup() return faction end
function CreateVector2D(x,y)
    return { GetXY=function() return x,y end }
end
C_Map={
    GetBestMapForUnit=function() return player and (player.map or 1429) end,
    GetPlayerMapPosition=function()
        if player[1] then return CreateVector2D(player[1],player[2]) end
    end,
    GetMapInfo=function(map)
        if zones[map] then return {name=zones[map][1], mapType=map==300 and 4 or 3} end
    end,
    GetWorldPosFromMapPos=function(map, pos)
        local x,y=pos:GetXY()
        if x == 0 then return end
        projections=projections+1
        return zones[map][2],CreateVector2D((x+zones[map][3])*2000, y*1000)
    end,
}

-- The support data is source text. Numeric pairs are data, never executable code.
local merchants = {
    [1708]={1,2,3,4,5,295,465}, [159]={6,295}, [1179]={1,2,3,4,5},
}
local npcs = {
    [1]={"Enemy","H",{[12]={{40,65}}}},
    [2]={"Hostile",nil,{[12]={{40,65}}}},
    [3]={"Distant","AH",{[215]={{40,65}}}},
    [4]={"Unusable","AH",{[12]={{-1,-1},{101,25},{0,0}},[999]={{40,65}}}},
    [5]={"Hidden","A",{[100]={{40,65}},[101]={{40,65}}}},
    [6]={"Other zone","AH",{[1519]={{30.1,65}}}},
    [295]={"Innkeeper Farley","A",{[12]={{91,20},{43.77,65.8}}}},
    [465]={"Barkeep Dobbins","A",{[12]={{44,65.69}}}},
    [8670]={"Auctioneer Chilton","A",{[1519]={{32,65}}}},
    [8672]={"Auctioneer Leeka","H",{[12]={{40,65}}}},
    [9858]={"Auctioneer Kresky","AH",{[12]={{70,65}}}},
    [258878]={"Auctioneer Quickcoin","AH",{[44]={{55,65}},[17]={{50,65}}}},
    [8661]={"Auctioneer Beardo","AH",{[215]={{72,65}}}},
}
local db={
    Item={vendors=function(id)
        reads=reads+1
        if id==500 then error("addon error") end
        return merchants[id]
    end},
    Npc={
        name=function(id) return npcs[id] and npcs[id][1] end,
        friendlyToFaction=function(id) return npcs[id] and npcs[id][2] end,
        spawns=function(id) return npcs[id][3] end,
    },
    Support={Get=function(key)
        assert(key=="ZoneDB")
        return {private={
            areaIdToUiMapId="return {\n [12] = 1429, -- Elwynn\n [1519] = 1453, [215]=1412, [100]=1429, [101]=300, [999]=999 }",
            areaIdToUiMapIdOverride="return { [100] = 0, [17]=1413, [44]=1433 }",
        }}
    end},
}
local function incompatible(lib)
    reload()
    local attempts=0
    GetLibQuestieDB=function()
        attempts=attempts+1
        return lib
    end
    assert(not nectar() and P.vendorUnavailable(), "incompatible provider must not yield a waypoint")
    assert(not nectar() and attempts==1, "failed provider must stay disabled until reload")
end
incompatible(nil)
incompatible({})
incompatible({Npc=db.Npc,Item=db.Item,Support={Get=function()
    return {private={areaIdToUiMapId="return {bad}",areaIdToUiMapIdOverride="return {}"}}
end}})
incompatible({Npc=db.Npc,Support=db.Support,Item={vendors=function() return {npc=295} end}})
incompatible({Npc=db.Npc,Support=db.Support,Item={vendors=function() return {"295"} end}})
npcs[295][3][12][1]={x=40,y=65}
incompatible(db)
npcs[295][3][12][1]={91,20}
npcs[295][2]="Alliance"
incompatible(db)
npcs[295][2]="A"
reload()
local warn
reads,projections=0,0
function GetLibQuestieDB(contract, addon, onWarning)
    warn=onWarning
    requests=requests+1
    assert(contract==6 and addon=="SwicPreflight")
    return db
end
player=nil; assert(not nectar())
player={}; assert(not nectar())
player={0,0}; assert(not nectar())
player={0.4,0.65}
local v=assert(nectar())
assert(v.name=="Innkeeper Farley" and v.map==1429 and v.zone=="Elwynn Forest")
assert(math.abs(v.x-0.4377)<1e-6 and math.abs(v.y-0.658)<1e-6)
v.name="mutated"
assert(nectar().name=="Innkeeper Farley","callers cannot change cached vendor data")
local count=projections
player={0.44,0.6569}
assert(nectar().name=="Barkeep Dobbins")
assert(projections==count+1 and reads==1 and requests==1, "cache vendor positions, never the player")
player={0.4,0.65}
v=P.nearestVendor({1708,159})
assert(v.name=="Other zone" and v.map==1453 and v.zone=="Stormwind City")
assert(not P.nearestVendor({1179}),"skip hostile, invalid, hidden, dungeon or other continent")
assert(not P.vendorUnavailable(),"no suitable vendors is normal")
local function bandage() return P.nearestVendor({6450},true) end
assert(not P.nearestVendor({6450}),"auction fallback requires a tradable item")
assert(bandage() and bandage().auctioneer and bandage().name=="Auctioneer Chilton",
    "Silk Bandage should route to a friendly auctioneer when there is no seller")
assert(P.nearestVendor({1708},true).name=="Innkeeper Farley","a real seller beats a closer auctioneer")
assert(P.nearestVendor({1179},true).auctioneer,"inaccessible sellers cannot block the fallback")
count=projections
player={.70,.65}
assert(bandage().name=="Auctioneer Kresky" and projections==count+1,"recompute nearest, not NPC coordinates")
player={.55,.65}
assert(bandage().map==1433)
faction="Horde"; assert(bandage().map~=1433,"avoid Alliance supply camp")
player={.50,.65,map=1413}
assert(bandage().map==1413,"use this continent")
faction="Alliance"; assert(bandage().name=="Auctioneer Beardo","avoid Horde supply camp")
player={.4,.65}
assert(not P.nearestVendor({0}) and not P.nearestVendor({}) and not P.nearestVendor(nil))
faction="Horde"; assert(nectar().name=="Enemy")
assert(bandage().name=="Auctioneer Leeka")
faction="Neutral"; assert(not nectar())

-- Build one service index on demand, in small chunks. Do not mark the
-- first match while a closer one may still be waiting to be indexed.
faction="Alliance"
npcs[15354]={"Event vendor","AH",{[12]={{40,65}}}}
npcs[54]={"Smith","A",{[12]={{43,65}}}}
npcs[55]={"Tinker","AH",{[12]={{67,65}}}}
npcs[56]={"Banker","AH",{[12]={{41,65}}}}
npcs[258880]={"Shipment","AH",{[44]={{55,65}},[17]={{50,65}}}}
local ids={15354,1,2,3,4,5,54,55,56,8670,258880}
for i=1,600 do ids[#ids+1]=10000+i end
ids[#ids+1]=6
local flags={[15354]=4,[1]=16388,[2]=16388,[3]=16388,[4]=16388,[5]=16388,[6]=5,
    [54]=16388,[55]=16384,[56]=256,[8670]=4096,[258880]=256}
local queued, runs, redraws, checked = {},0,0,0
C_Timer={After=function(_,fn) queued[#queued+1]=fn end}
local function finish()
    while #queued>0 do assert(#queued==1); table.remove(queued,1)() end
end
local function redraw() redraws=redraws+1 end
db.Enum={npcFlags={VENDOR=4,REPAIR=16384,BANKER=256}}
db.Npc.GetAllIds=function() runs=runs+1; return ids end
db.Npc.npcFlags=function(id) checked=checked+1; return flags[id] end
assert(not P.nearestService("REPAIR",redraw))
assert(not P.nearestService("VENDOR",redraw))
assert(#queued==1 and checked<#ids and redraws==0)
finish()
assert(redraws==1 and runs==1 and checked==#ids)
assert(P.nearestService("REPAIR").name=="Smith","skip closer merchant, enemy, dungeon and other continent")
assert(P.nearestService("VENDOR").name=="Other zone","skip the closer holiday vendor")
assert(P.nearestService("BANKER").name=="Banker")
count=projections
player={.67,.65}
assert(P.nearestService("REPAIR").name=="Tinker")
assert(P.nearestService("VENDOR").name=="Smith","repair alone is not a vendor")
assert(projections==count+2 and checked==#ids and #queued==0,"reuse service locations, not distances")
player={.55,.65}
assert(P.nearestService("BANKER").map==1433)
faction="Horde"; assert(P.nearestService("BANKER").map==1429)
assert(P.nearestService("REPAIR").name=="Tinker","nearer neutral smith beats a distant Horde one")
player={.40,.65}
assert(P.nearestService("REPAIR").name=="Enemy","use the same NPC when friendly to the current faction")
player={.5,.65,map=1413}
assert(P.nearestService("BANKER").map==1413 and P.nearestService("VENDOR").name=="Distant")
faction="Alliance"; assert(not P.nearestService("BANKER"),"no Alliance bank on this continent")
player=nil; assert(not P.nearestService("REPAIR"))
local projection=C_Map.GetWorldPosFromMapPos
player={.4,.65}
C_Map.GetWorldPosFromMapPos=function() return 0,CreateVector2D(nil,nil) end
assert(not P.nearestService("REPAIR") and not P.vendorUnavailable(),"unavailable world coordinates")
C_Map.GetWorldPosFromMapPos=projection
assert(P.nearestService("REPAIR").name=="Smith","retry after map transition")
reload()
db.Npc.npcFlags=function(id) if id==6 then error("broken flag read") end; return flags[id] end
assert(not P.nearestService("REPAIR",redraw)); finish()
assert(redraws==2 and not P.nearestService("REPAIR") and #queued==0,"no partial index or endless retries")
assert(nectar(),"optional service failure must not disable item pins")
reload()
db.Npc.GetAllIds=nil
assert(not P.nearestService("VENDOR",redraw)); finish()
assert(nectar(),"older service API missing, item directions remain available")
faction="Alliance"
assert(not P.nearestVendor({500}) and P.vendorUnavailable(),"database errors must not break the host")
assert(not nectar(),"cached vendors must not survive a compatibility failure")
assert(not bandage(),"never fall back to a cached pin from a broken provider")
reload(); assert(nectar() and not P.vendorUnavailable())
warn("Test warning",{kind="contract"})
assert(not P.vendorUnavailable() and nectar(),"advance warning is not a failure")
warn("Removed field",{kind="removed"})
assert(P.vendorUnavailable() and not nectar())
reload()
C_Map=nil; assert(not nectar() and not P.vendorUnavailable())
for _,key in ipairs(names) do _G[key]=previous[key] end
print("PASS: optional QuestieDB vendors, maps, distances, factions, caching and failure cases")
