-- Lua 5.1 side of tools/preview.py. Keep the game's layout and hit regions
-- in one place by extending the same frame mock as the interaction tests.
local root, library = ...
local wow = dofile(library.."/tests/wow.lua")
local Frame = getmetatable(UIParent).__index

function Frame:SetDrawLayer(layer, order) self.layer, self.order = layer, order end
function Frame:SetJustifyH(align) self.align = align end
function Frame:SetTextInsets(...) self.insets = {...} end
function Frame:SetVertexColor(...) self.vertex = {...} end
function Frame:GetUnboundedStringWidth()
    return measure(self.font, self.fs, self.text, self:GetEffectiveScale()/PixelUtil.GetPixelToUIUnitFactor())
end

local class
-- Exact Forever item records, with no assumed stock or simulated addons.
C_Item = {
    GetItemInfo=function(id)
        -- The Camp toggle reads the name even on non-owners. No fixture
        -- owns this item, so it has no inventory or task-icon record.
        if id==211527 then return "Cozy Sleeping Bag" end
        local item=assert(previewItems[id],"Missing preview item "..id)
        return item.name,nil,1,nil,nil,nil,nil,item.stackSize,nil,item.fileDataID,
            item.sellPrice,item.classID,item.subclassID,item.bindType
    end,
    GetItemIconByID=function(id) return previewItems[id].fileDataID end,
    GetItemUniquenessByID=function(id) return previewItems[id].maxCount==1 end,
}
-- These two Forever spell icons share their FileDataIDs with the items.
local mageSpells = {[10138]=8077, [10144]=8075}
local learned = {
    MAGE={[130]=true,[3561]=true,[10059]=true,[10138]=true,[10144]=true},
    PRIEST={[1706]=true,[21562]=true}, SHAMAN={[131]=true,[546]=true,[20608]=true},
    DRUID={[20747]=true,[21849]=true}, ROGUE={[1856]=true,[2094]=true},
    PALADIN={[19752]=true,[25782]=true}, WARLOCK={[697]=true,[1122]=true,[18540]=true},
}
C_SpellBook = {IsSpellKnown=function(id) return learned[class] and learned[class][id] or false end}
C_Spell = {GetSpellTexture=function(id) return previewItems[assert(mageSpells[id])].fileDataID end}
function UnitClass() return class,class end
function UnitFactionGroup() return "Alliance" end

wow.loadAddon(library.."/SwicUI", "SwicUI")
local P = wow.loadAddon(root.."/SwicPreflight", "SwicPreflight", "Main.lua")

-- Match the listing's original five outstanding checks, not hard-coded rows.
local levels = {HUNTER=30, PRIEST=48, MAGE=42, SHAMAN=35, DRUID=52, ROGUE=34,
                WARRIOR=30, PALADIN=54, WARLOCK=60}
local function inventory(theme, db)
    class = levels[theme] and theme or "HUNTER"
    local _, water = P.waterTarget(levels[class])
    local bags = {
        class=class, level=levels[class], condition=92, free=19, generalSlots=36, skills={[186]=60,[202]=90},
        water=water, drinks=2,
        worn={}, pending={}, items={
            [2589]={name="Linen Cloth", count=12, reagent=true},
            [2592]={name="Wool Cloth", count=2, reagent=true},
            [2770]={name="Copper Ore", count=6, reagent=true},
            [5956]={count=1}, [6219]={count=1}, [2901]={count=1},
            [279950]={count=2}, [4470]={count=5}, [4471]={count=1},
        },
    }
    -- Opt into optional supplies exactly as a player would. Leave class
    -- eligibility, quantities, labels, hints and sorting to the checklist.
    local enabled = db.enabled
    -- Reproduce the original listing character's selected checks and count.
    enabled.space, enabled.foodSlots = false, false
    if class=="HUNTER" then
        bags.diet, bags.ammo, bags.slots, bags.ammoStack, bags.rounds = "Meat",3,14,200,1876
        bags.items[2512] = {name="Rough Arrow", count=178, wrongAmmo=true}
        bags.items[3770] = {name="Mutton Chop", count=theme=="HUNTER" and 1 or 4, edible=true}
    elseif class=="MAGE" then
        P.mageSupplies(bags)
        bags.items[bags.water] = {name=P.itemName(bags.water),count=bags.drinks,water=true}
    elseif class=="WARRIOR" then
        bags.skills[129] = 100
        enabled.i5633, enabled.bandages, enabled.i1710 = true,true,true
    elseif class=="PALADIN" then enabled.i17033 = true
    elseif class=="PRIEST" then enabled.i17028 = true
    elseif class=="DRUID" then enabled.i17021 = true
    elseif class=="ROGUE" then bags.items[5060] = {count=1}
    elseif class=="SHAMAN" then enabled.i17057, enabled.i17058 = true,true
    elseif class=="WARLOCK" then enabled.i5565, enabled.i16583 = true,true
    end
    return bags
end

local function checkReference(model)
    assert(model.total==13 and model.missing==5, "Preview checklist drifted from 8 / 13")
    local keys = {"repair","bank","ammo","water","wrongAmmo"}
    local count = 0
    for _,section in ipairs(P.sections(model[1],false,true)) do
        for _,row in ipairs(section.rows) do
            count = count+1
            assert(row.key == keys[count], "Unexpected check: "..row.key)
        end
    end
end

local locales = {PALADIN="plPL", PRIEST="frFR"}
-- For each edge, the panel's outer side must meet the bar's inner side.
local docks = {
    top={"TOP",Frame.GetTop,Frame.GetBottom}, bottom={"BOTTOM",Frame.GetBottom,Frame.GetTop},
    left={"LEFT",Frame.GetLeft,Frame.GetRight}, right={"RIGHT",Frame.GetRight,Frame.GetLeft},
}
local function checkDock(panel, dock)
    local anchor, outer, inner = unpack(dock)
    local bar = panel.bar
    local edge = outer(UIParent)*UIParent:GetEffectiveScale()/bar:GetEffectiveScale()
    assert(bar:IsVisible() and panel:IsVisible(), anchor.." drawer is hidden")
    assert(math.abs(outer(bar)-edge) < .01, anchor.." bar is not flush with screen")
    assert(math.abs(outer(panel)-inner(bar)) < .01, anchor.." drawer is detached")
    if anchor=="LEFT" or anchor=="RIGHT" then
        assert(bar:GetHeight() > bar:GetWidth(), anchor.." rail is not vertical")
        local _, barY = bar:GetCenter()
        local _, panelY = panel:GetCenter()
        assert(math.abs(barY-panelY) < .01, anchor.." rail and drawer are not centered")
    end
end

local function scene(theme, view, zoom, locale)
    wow.reset()
    Minimap:Hide()
    UIParent:SetScale(zoom*PixelUtil.GetPixelToUIUnitFactor()/.75)
    local base = theme:gsub(":art$","")
    if locale=="auto" then locale = locales[base] or "enUS" end
    P.setLanguage(locale)
    local dock = docks[view]
    local drawer = dock~=nil or view=="drawer" or view=="bar"
    local db = P.defaults({
        theme=theme, enabled={drawer=drawer}, hideReady=view~="window",
        pack={279950,4470,4471}, targets={p279950=2,p4470=3},
    })
    if dock then
        db.drawerDock, db.drawerAnchor, db.drawerX, db.drawerY = dock[1],dock[1],0,0
    end
    local bags, panel = inventory(base,db)
    C_AddOns = {GetAddOnMetadata=function(_,key)
        if key=="Version" then
            local file = assert(io.open(root.."/SwicPreflight/SwicPreflight.toc","r"))
            local version = file:read("*a"):match("## Version: ([^\r\n]+)")
            file:close()
            return version
        end
    end}
    local function update(tab)
        panel:Display(P.checklist(bags,db),tab)
    end
    panel = P.panel(db,update,update)
    local model = P.checklist(bags,db)
    if theme=="default" then checkReference(model) end
    local tabs = {drawer=1, window=1, settings=2, selector=2, pack=3}
    panel:Display(model,dock and 1 or tabs[view])
    panel:Fire("OnUpdate",.4)
    panel.settings.body:Fire("OnUpdate",.4)
    for _,widget in ipairs(wow.frames) do
        if widget:GetParent()==panel.bar then widget:Fire("OnUpdate",.4) end
    end
    if dock then checkDock(panel,dock) end
    if view=="selector" then
        panel = panel.settings
        wow.find(function(f) return f.navKey=="Theme" end):Click()
        panel.viewport:Fire("OnUpdate",.4)
        local selected = wow.find(function(f) return f.data and f.data.theme and f.data.on end)
        local gap = panel.viewport:GetBottom()-selected:GetBottom()
        if gap>0 then panel:Fire("OnMouseWheel",-math.ceil(gap/selected:GetHeight())) end
        assert(selected:GetBottom()>=panel.viewport:GetBottom()-.01, "Selected theme is clipped")
    end
    return wow.frames
end

local catalog = {}
for _,theme in ipairs(SwicUI.themes) do catalog[#catalog+1]=theme end
if SwicUI.variants then
    for _,theme in ipairs(SwicUI.themes) do
        catalog[#catalog+1]={id=SwicUI.variants[theme.id].id,name=theme.name.." Art"}
    end
end
return catalog, scene
