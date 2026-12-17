local lib = os.getenv("SWICUI_DIR") or "../SwicUI"
local wow = dofile(lib.."/tests/wow.lua")
wow.reset()
local UI = wow.loadAddon(lib.."/SwicUI","SwicUI")
local P = wow.loadAddon("SwicPreflight","SwicPreflight","Main.lua")
local panel,db,model
local function open(i) panel:Display(model,i) end
local function label(t)
    for _,o in ipairs(wow.frames) do
        if o:IsVisible() and o.kind=="FontString" and o:GetText()==t then return o end
    end
end
local function option(id)
    for _,o in ipairs(wow.frames) do
        if o:IsVisible() and o.data and o.data.theme and o.data.theme.id==id then return o end
    end
end
local function nav(key)
    wow.find(function(o) return o.navKey==key end):Click()
end
local function setup(saved)
    wow.reset()
    C_AddOns = {GetAddOnMetadata=function(name,key)
        assert(name=="SwicPreflight" and key=="Version")
        return "1.2.3"
    end}
    db=P.defaults(saved or {})
    model={ {},{{section="Display",key="drawer",label="Drawer",on=true}}, {}, total=1,missing=1 }
    panel=P.panel(db,open,open)
    open(2)
    panel.settings.body:Fire("OnUpdate",1)
    assert(not panel:IsShown() and panel.settings:IsShown())
    nav("Theme")
end
setup()
local dialog=panel.settings
dialog.options.select(3)
assert(label("Add") and dialog:IsShown())
dialog.options.select(2)
assert(label("Drawer"))
dialog.options.select(1)
assert(not dialog:IsShown())
dialog.options.open()
assert(dialog:IsShown() and label("Drawer"))
nav("Theme")
local info = assert(label("v1.2.3")):GetParent()
for i=1,4 do info:Click(); assert(not option("fms") and not db.pilot) end
panel.settings:Hide()
open(2);nav("Theme")
for i=1,4 do info:Click();assert(not db.pilot) end
info:Click()
local notice=assert(label("You are now a pilot!")):GetParent()
assert(db.pilot and option("fms") and panel.theme.id=="default" and #UI.themes==15)
notice:Fire("OnUpdate",2.4)
assert(notice:GetAlpha()>0 and notice:GetAlpha()<1)
notice:Fire("OnUpdate",.3)
info:Click()
assert(not notice:IsShown() and not notice:GetScript("OnUpdate"))
option("fms"):Click()
assert(db.theme=="fms" and panel.settings.theme.id=="fms" and option("fms").data.on)
assert(option("fms").name.font==UI.instrumentTheme.fonts.title)
setup(db)
assert(option("fms").data.on and panel.theme.id=="fms")
for _,theme in ipairs(UI.themes) do
    local swatch=option(theme.id)
    assert(swatch.sample:IsShown() and swatch.name.font==theme.fonts.title)
    assert(swatch.sample:GetTexture()==(theme.drawerBackground or panel.options.drawerBackground))
    for i=1,3 do assert(swatch.name.textColor[i]==theme.colors.gold[i]) end
end
option("parchment"):Click()
assert(panel.theme.id=="parchment" and panel.settings.theme.id=="parchment")
nav("Display")
local r=wow.find(function(o) return o.data and o.data.key=="drawer" end)
assert(not r.sample:IsShown() and r.name.font==panel.theme.fonts.body)
setup()
assert(not option("fms") and not db.pilot)
panel.settings:Hide()
P.shoppingTips=function() end
P.interaction={}
local offers = {
    junk={tip="Sell",icon="sell",price=41912},
    ammo={tip="Buy",icon="buy",offer={amount=400,price=12750}},
    water={tip="Buy",icon="buy",offer={amount=5,price=250}},
}
C_CurrencyInfo={GetCoinTextureString=function(n) return "coin:"..n end}
db.enabled.taskIcons=false
db.enabled.confirmActions=true
P.action=function(row) return offers[row.key] end
for _,mode in ipairs({true,false}) do
    db.enabled.drawer=mode
    panel:SetDrawer(mode)
    model[1]={}
    for _,key in ipairs({"junk","ammo","water"}) do
        model[1][#model[1]+1]={key=key,label=key,section="Town",on=true,hint="Stock up",value="3"}
    end
    open(1)
    panel:Fire("OnUpdate",.5)
    for key,a in pairs(offers) do
        local row=wow.find(function(o) return o.data and o.data.key==key end)
        local expected = "coin:"..(a.price or a.offer.price)
        assert(row.value:GetText()=="3" and row.detail:GetText()==expected)
        a.tip="Confirm"
        row.action:Click()
        assert(row.detail:GetText()==expected and row.action.tip:find("Click again"))
        a.pending=true
        if a.offer then a.offer.pending=true end
        open()
        assert(row.detail:GetText()=="Stock up")
        a.pending=nil
        if a.offer then a.offer.pending=nil end
        open()
    end
end
print("PASS: version, account isolation, live header samples, dialog and action totals")
