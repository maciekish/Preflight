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

local names = {
    [1708]="Sweet Nectar", [4470]="Simple Wood", [4471]="Flint and Tinder",
    [279950]="Reagent Bot", [5956]="Blacksmith Hammer", [6219]="Arclight Spanner",
    [2901]="Mining Pick", [279960]="Lodestone", [6948]="Hearthstone", [1710]="Greater Healing Potion",
    [1645]="Moonberry Juice", [8766]="Morning Glory Dew", [3928]="Superior Healing Potion",
    [13446]="Major Healing Potion", [5633]="Great Rage Potion", [6450]="Silk Bandage",
    [17056]="Light Feather", [17031]="Rune of Teleportation", [17032]="Rune of Portals",
    [17030]="Ankh", [17057]="Shiny Fish Scales", [17058]="Fish Oil", [17028]="Holy Candle",
    [17037]="Hornbeam Seed", [17021]="Wild Berries", [21177]="Symbol of Kings",
    [17033]="Symbol of Divinity", [6265]="Soul Shard", [5565]="Infernal Stone",
    [16583]="Demonic Figurine", [5060]="Thieves' Tools", [5140]="Flash Powder",
    [5530]="Blinding Powder", [6949]="Instant Poison II", [279968]="First Aid Kit",
    [5175]="Earth Totem", [5176]="Fire Totem", [5177]="Water Totem", [5178]="Air Totem",
}
local class
C_Item = {GetItemInfo=function(id) return assert(names[id],"Missing preview item "..id) end}
C_SpellBook = {IsSpellKnown=function() return false end}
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
        class=class, level=levels[class], condition=92, free=9, skills={[186]=60,[202]=90},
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
    if class=="HUNTER" then
        bags.diet, bags.ammo, bags.slots, bags.ammoStack, bags.rounds = "Meat",3,14,200,1876
        bags.items[2512] = {name="Rough Arrow", count=178, wrongAmmo=true}
        bags.items[3770] = {name="Mutton Chop", count=theme=="HUNTER" and 1 or 4, edible=true}
    elseif class=="WARRIOR" then
        bags.skills[129] = 100
        enabled.i5633, enabled.i6450, enabled.i1710 = true,true,true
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
local function scene(theme, view, zoom, locale)
    wow.reset()
    Minimap:Hide()
    UIParent:SetScale(zoom*PixelUtil.GetPixelToUIUnitFactor()/.75)
    if locale=="auto" then locale = locales[theme] or "enUS" end
    P.setLanguage(locale)
    local drawer = view=="drawer" or view=="bar"
    local db = P.defaults({
        theme=theme, enabled={drawer=drawer}, hideReady=true,
        pack={279950,4470,4471}, targets={p279950=2,p4470=3},
    })
    local bags, panel = inventory(theme,db)
    local function update(tab)
        panel:Display(P.checklist(bags,db),tab)
    end
    panel = P.panel(db,update,update)
    local model = P.checklist(bags,db)
    if theme=="default" then checkReference(model) end
    local tabs = {drawer=1, window=1, settings=2, selector=2, pack=3}
    panel:Display(model,tabs[view])
    panel:Fire("OnUpdate",.4)
    for _,widget in ipairs(wow.frames) do
        if widget:GetParent()==panel.bar then widget:Fire("OnUpdate",.4) end
    end
    if view=="selector" then
        wow.find(function(f) return f.section=="Theme" end):Click()
        panel.viewport:Fire("OnUpdate",.4)
        local selected = wow.find(function(f) return f.data and f.data.theme and f.data.on end)
        local gap = panel.viewport:GetBottom()-selected:GetBottom()
        if gap>0 then panel:Fire("OnMouseWheel",-math.ceil(gap/selected:GetHeight())) end
        assert(selected:GetBottom()>=panel.viewport:GetBottom()-.01, "Selected theme is clipped")
    end
    return wow.frames
end

return SwicUI.themes or {{id="default",name="Default"}}, scene
