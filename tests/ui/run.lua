-- From the repo root: lua5.1 tests/ui/run.lua
local lib = os.getenv("SWICUI_DIR") or "../SwicUI"
local wow = dofile(lib.."/tests/wow.lua")
wow.loadAddon(lib.."/SwicUI","SwicUI")
local P = wow.loadAddon("SwicPreflight","SwicPreflight","Main.lua")
local find = wow.find
local bot = "|cffffffff|Hitem:279950:0|h[Reagent Bot]|h|r"
local names = {[279950]="Reagent Bot", [4470]="Simple Wood", [4471]="Flint and Tinder"}
C_Item = {
    GetItemInfo=function(id) return names[id] or "Item "..id end,
    DoesItemExistByID=function(id) return names[id] ~= nil end,
}
C_SpellBook = {IsSpellKnown=function(id) return id==130 or id==3561 or id==10059 end}
function UnitFactionGroup() return "Alliance" end

local db, bags, panel, collector, cursor
function GetCursorInfo() if cursor then return unpack(cursor) end end
function ClearCursor() cursor = nil end
function hooksecurefunc(target, key, fn)
    assert(target == ChatFrameUtil and key == "InsertLink")
    target[key] = fn
end

local function refresh()
    panel:Display(P.checklist(bags,db))
end
local function open(tab,auto)
    if not tab and panel:IsShown() and not panel:IsDeparting() then
        panel:Hide()
    else
        panel:Display(P.checklist(bags,db), tab or 1, auto)
    end
end
local function step(elapsed)
    panel:Fire("OnUpdate",elapsed)
    panel.viewport:Fire("OnUpdate",elapsed)
    panel.settings.body:Fire("OnUpdate",elapsed)
    panel.settings.viewport:Fire("OnUpdate",elapsed)
end
local function setup(drawer, collected, saved, engineering)
    wow.reset()
    P.setLanguage("enUS")
    LibStub, collector = nil, nil
    if collected then
        collector = {}
        function collector:Register(name,launcher,store)
            assert(name == "SwicPreflight" and not self.launcher)
            self.launcher, self.visible = launcher, not store.hide
        end
        function collector:Show() self.visible = true end
        function collector:Hide() self.visible = false end
        LibStub = {GetLibrary=function(_,key)
            assert(key == "LibDBIcon-1.0")
            return collector
        end}
    end
    ChatFrameUtil = {InsertLink=function() end}
    db = P.defaults(saved or {enabled={drawer=drawer}, pack={279950,4470}, targets={p279950=2,p4470=3}})
    bags = {
        class="MAGE", level=46, water=8766, drinks=2, condition=100, free=12, generalSlots=24,
        skills={[202]=engineering or 175,[356]=44}, poles={6256}, worn={}, pending={},
        items={
            [17056]={count=13}, [17032]={count=4}, [17031]={count=1},
            [4470]={count=5}, [279950]={count=1}, [5956]={count=1},
            [6219]={count=1}, [6256]={count=1}, [111]={name="Copper Ore",count=13,reagent=true},
        },
    }
    panel = P.panel(db,refresh,open)
    open(1)
    step(.3)
    assert(panel:IsShown() and SwicPreflightBar:IsShown() == drawer)
end

local function active()
    return panel.settings:IsShown() and panel.settings or panel
end
local function scoped(predicate, window)
    window = window or active()
    return find(function(f)
        local parent = f
        while parent and parent ~= window do parent = parent:GetParent() end
        return parent == window and predicate(f)
    end)
end
local function text(value)
    return scoped(function(f) return f.kind == "FontString" and f:GetText() == value end)
end
local function nav(key)
    scoped(function(f) return f.navKey == key end, panel.settings):Click()
    step(.3)
end
local function click(value) text(value):GetParent():Click() end
local function row(key, group)
    return scoped(function(f)
        return f.data and f.data.key == key and (not group or f.groupKey == group)
    end)
end
local function absent(key)
    for _,f in ipairs(wow.frames) do
        local parent = f
        while parent and parent ~= active() do parent = parent:GetParent() end
        assert(parent ~= active() or not f:IsVisible() or not f.data or f.data.key ~= key, "Unexpected row "..key)
    end
end
local function field(width)
    return scoped(function(f) return f.kind == "EditBox" and f:GetWidth() == width end)
end
local function fold(key)
    scoped(function(f) return f.section == key end):Click()
    step(.3)
end
local function near(a,b) return math.abs(a-b) < .001 end
local function inline(key,group)
    local target = row(key,group)
    local editor = assert(active().inline, "Missing inline editor")
    for _,control in ipairs({editor.box,editor.save}) do
        assert(control:IsVisible() and control:GetLeft() >= target:GetLeft()-.01
            and control:GetRight() <= target:GetRight()+.01
            and control:GetBottom() >= target:GetBottom()-.01
            and control:GetTop() <= target:GetTop()+.01, "Editor detached from "..key)
    end
    assert(editor.box:HasFocus() and editor.box:GetRight() <= editor.save:GetLeft()+.01)
    return editor.box
end
local function edit(key,group)
    step(.25) -- Measure the stable viewport, not the preceding tab change.
    local target = row(key,group)
    local list = active().viewport
    local height,top,offset = list:GetHeight(), list:GetTop(), list:GetVerticalScroll()
    target.modify:Click()
    local editor = active().inline
    assert(not target.modify:IsShown() and editor:GetAlpha()<1)
    local start = editor:GetAlpha()
    editor:Fire("OnUpdate",.04)
    assert(editor:GetAlpha()>start and editor:GetAlpha()<1)
    editor:Fire("OnUpdate",.3)
    assert(editor:GetAlpha()==1 and not editor:GetScript("OnUpdate"))
    step(.3)
    assert(near(height,list:GetHeight()) and near(top,list:GetTop())
        and near(offset,list:GetVerticalScroll()), "Editing moved the list: "..key)
    return inline(key,group)
end
local function closed()
    local editor = panel.settings.inline
    assert(not editor.box:IsVisible() and not editor.save:IsVisible()
        and not editor.box:HasFocus())
end
local function barButton(x)
    return find(function(f)
        return f.kind == "Button" and f:GetParent() == SwicPreflightBar and select(4,f:GetPoint()) == x
    end)
end
local function hover(widget)
    widget:Fire("OnEnter")
    assert(GameTooltip:IsShown() and GameTooltip.owner == widget and GameTooltip.line)
    widget:Fire("OnLeave")
    assert(not GameTooltip:IsShown())
end

local function minimap(collected)
    setup(false,collected)
    local button = SwicPreflightMinimapButton
    local function press(key)
        if collected then collector.launcher.OnClick(nil,key) else button:Click(key) end
    end
    if collected then
        assert(not button and collector.launcher.icon:find("Compass"))
        collector.launcher.OnTooltipShow(GameTooltip)
        assert(GameTooltip:GetText() == "Preflight - Always ready" and GameTooltip.line)
    else
        hover(button)
        local x,y = Minimap:GetCenter()
        wow.mouse(x,y+80,true)
        button:Fire("OnDragStart")
        button:Fire("OnUpdate",.01)
        button:Fire("OnDragStop")
        assert(db.minimap.minimapPos == 90 and not button:GetScript("OnUpdate"))
        Minimap:SetSize(180,180)
        assert(select(5,button:GetPoint()) == 95)
    end
    press("LeftButton"); assert(not panel:IsShown())
    press("LeftButton"); assert(panel:IsShown())
    press("RightButton")
    for _,visible in ipairs({false,true}) do
        row("minimap"):Click()
        assert(db.enabled.minimap == visible)
        if collected then assert(collector.visible == visible)
        else assert(button:IsShown() == visible) end
    end
end

local function packList()
    setup(false)
    open(3)
    local link, quantity = field(280), field(58)
    link:SetFocus()
    link:Fire("OnTabPressed"); assert(quantity:HasFocus())
    quantity:Fire("OnTabPressed"); assert(link:HasFocus())
    ChatFrameUtil.InsertLink(bot)
    assert(link:GetText() == bot and quantity:HasFocus())
    quantity:Fire("OnEscapePressed")
    assert(link:GetText() == "" and not quantity:HasFocus())
    cursor = {"item",279950,bot}
    link:Fire("OnReceiveDrag")
    assert(not cursor and link:GetText() == bot and quantity:HasFocus())
    link:SetText("5x "..bot)
    click("Add")
    assert(#db.pack == 2 and db.targets.p279950 == 5)
    row("p279950"):Click()
    assert(db.enabled.p279950 == false)
    link:SetText("4471")
    quantity:SetText("7")
    if SwicUI.bindLanguage then
        local pick=SwicUI.bindLanguage("AnotherAddon",nil,function() end)
        pick("frFR")
        text(P.L("Link or ID, e.g. 2x 279950   •   Enter to add"))
        assert(link:GetText()=="4471" and quantity:GetText()=="7")
        pick(nil)
    end
    local box = edit("p279950")
    assert(box:GetText()=="5" and box~=quantity and text("Add"))
    box:SetText("9")
    bags.items[279950].count = 2
    refresh()
    assert(inline("p279950"):GetText()=="9" and db.targets.p279950==5)
    box:Fire("OnEnterPressed")
    closed()
    assert(db.targets.p279950 == 9 and db.enabled.p279950)
    assert(link:IsVisible() and link:GetText()=="4471" and quantity:GetText()=="7")
    edit("p279950"):SetText("10")
    link:SetFocus()
    closed()
    assert(link:HasFocus() and db.targets.p279950 == 9)
    link:Fire("OnEscapePressed")
    row("p279950").remove:Click()
    assert(#db.pack == 2 and text("Click again to remove"))
    row("p279950").remove:Click()
    assert(#db.pack == 1 and not db.targets.p279950)
    link:SetText("0")
    link:Fire("OnEnterPressed")
    assert(#db.pack == 1 and text("Use a valid item link, item ID or cached name."))
    link:SetText("2x [Reagent Bot]")
    link:Fire("OnEnterPressed")
    assert(db.targets.p279950 == 2 and db.pack[1] == 279950)
    panel.settings:Hide()
    row("p279950"):Click()
    box = inline("p279950")
    assert(box:GetText()=="2" and link:IsVisible() and quantity:GetText()=="1")
    box:SetText("11")
    box:Fire("OnEscapePressed")
    closed()
    assert(db.targets.p279950 == 2 and link:IsVisible())
end

-- A dual-profession row can sort ahead of its primary copy in translation.
-- The deep link must scroll to the editor, not just any occurrence of the key.
for _,lang in ipairs(P.languages) do
    setup(true)
    bags.skills[333],bags.skills[165],bags.skills[197] = 150,180,170
    db.enabled.i2320 = true
    P.setLanguage(lang[1])
    open(1)
    local r = row("i2320")
    local profession = r.data.profession
    r:Click()
    local box = inline("i2320",profession)
    assert(box:GetTop() <= panel.settings.viewport:GetTop()+.01
        and box:GetBottom() >= panel.settings.viewport:GetBottom()-.01, "Offscreen amount in "..lang[1])
end

for _,drawer in ipairs({true,false}) do
    setup(drawer)
    local saved = P.newerVersion
    db.peerVersion = "1.10.0"
    P.newerVersion = function() return "1.10.0","1.0.0" end
    refresh()
    step(.4)
    absent("updates")
    open(2);nav("Display")
    assert(row("updates").data.label=="Preflight updates" and row("updates").data.on)
    row("updates"):Click()
    assert(db.enabled.updates==false)
    panel.settings:Hide()
    step(.4)
    absent("updates")
    P.newerVersion = saved
end

local function notification()
    local oldPopup,oldShow,oldCombat=StaticPopupDialogs,StaticPopup_Show,InCombatLockdown
    local dialog
    StaticPopupDialogs={}
    StaticPopup_Show=function(key)
        dialog=assert(StaticPopupDialogs[key])
        local box=CreateFrame("EditBox",nil,UIParent)
        dialog.OnShow({GetEditBox=function() return box end})
        assert(box:GetText()=="https://www.curseforge.com/wow/addons/pf" and box:HasFocus())
    end
    InCombatLockdown=function() return false end
    for _,dock in ipairs({"TOP","BOTTOM","LEFT","RIGHT","WINDOW"}) do
        local drawer=dock~="WINDOW"
        setup(drawer)
        panel:Hide()
        local bar=panel.bar
        if drawer then db.drawerDock,db.drawerAnchor,db.drawerY=dock,dock,0;bar:Place() end
        local notice=P.showNotice(panel,db,"1.2.3")
        assert(notice and not panel:IsShown() and notice:IsShown())
        notice:Fire("OnUpdate",.1)
        local link=find(function(o) return o.text=="New version: 1.2.3" end):GetParent()
        assert(link:GetAlpha()>0 and link:GetAlpha()<1 and not link.mouse)
        notice:Fire("OnUpdate",.3)
        assert(link:GetAlpha()==1 and link.mouse)
        if dock=="TOP" then assert(link:GetTop()<=bar:GetBottom())
        elseif dock=="BOTTOM" then assert(link:GetBottom()>=bar:GetTop())
        elseif dock=="LEFT" then assert(link:GetLeft()>=bar:GetRight())
        elseif dock=="RIGHT" then assert(link:GetRight()<=bar:GetLeft()) end
        if dock=="WINDOW" then
            link:Click(); assert(dialog)
        elseif dock=="RIGHT" then
            db.enabled.updates=false; notice:Fire("OnUpdate",.1)
        else
            notice:Fire("OnUpdate",6.45)
            assert(notice:IsShown() and link:GetAlpha()>0 and link:GetAlpha()<1 and not link.mouse)
            notice:Fire("OnUpdate",.4)
        end
        assert(not notice:IsShown() and not notice:GetScript("OnUpdate") and not panel:IsShown())
    end
    StaticPopupDialogs,StaticPopup_Show,InCombatLockdown=oldPopup,oldShow,oldCombat
end
notification()

local function rangeEditor()
    setup(true)
    db.targets.water=7
    open(2);nav("Supplies")
    assert(not row("minMax").data.on)
    absent("warn:water")
    row("minMax"):Click();step(.4)
    assert(row("water").data.goal==7 and row("warn:water").data.goal==7)
    local function set(key,value)
        local box=edit(key)
        box:SetText(tostring(value));box:Fire("OnEnterPressed")
        step(.3)
    end
    set("water",15)
    set("warn:water",4)
    assert(db.ranges.water.goal==15 and db.ranges.water.warn==4 and db.targets.water==7)
    set("warn:water",16)
    assert(panel.settings.inline:IsShown() and db.ranges.water.warn==4)
    panel.settings.inline:Cancel()
    row("warn:water"):Click();assert(inline("warn:water"):GetText()=="4")
    panel.settings.inline:Cancel()
    set("water",3)
    assert(row("warn:water").data.goal==3,"clamp old warning after lowering maximum")
    row("water").remove:Click();step(.3)
    assert(not db.ranges.water and row("water").data.goal==7)
    set("water",12);set("warn:water",4)
    row("minMax"):Click();step(.3)
    assert(row("water").data.goal==7 and db.targets.water==7)
    absent("warn:water")
    row("minMax"):Click();step(.3)
    assert(row("water").data.goal==12 and row("warn:water").data.goal==4)
    bags.builds,bags.activeBuild={{id=1},{id=2}},1
    refresh();step(.4)
    set("warn:water",5)
    assert(row("water").data.goal==12 and row("warn:water").data.goal==5 and db.ranges.water.warn==4,
        "inheriting the refill goal must survive a spec warning edit")
    bags.builds,bags.activeBuild=nil,nil
    refresh();step(.4)
    nav("Pack")
    set("p279950",10);set("warn:p279950",2)
    assert(db.ranges.p279950.goal==10 and db.ranges.p279950.warn==2 and db.targets.p279950==2)
    row("p279950").remove:Click();row("p279950").remove:Click()
    assert(not db.ranges.p279950)
    nav("Town")
    set("space",24);set("warn:space",6)
    assert(db.ranges.space.warn==6 and db.ranges.space.goal==24)
    nav("Supplies")
    set("warn:foodSlots",12)
    set("foodSlots",6)
    assert(db.ranges.foodSlots.warn==12 and db.ranges.foodSlots.goal==6)
end
rangeEditor()

local function settings(drawer)
    setup(drawer)
    bags.skills[333],bags.skills[165],bags.skills[197] = 150,180,170
    bags.items[4470] = {name="Simple Wood",count=6,reagent=true}
    db.pack = {279950}
    open(2)
    local search = field(420)
    assert(not row("campReminders").data.on)
    row("campReminders"):Click()
    assert(db.enabled.campReminders and row("campReminders").data.on)
    row("campReminders"):Click()
    assert(db.enabled.campReminders==false and not row("campReminders").data.on)
    assert(not row("partyRoles").data.on)
    row("partyRoles"):Click()
    assert(db.enabled.partyRoles and row("partyRoles").data.on)
    row("partyRoles"):Click()
    assert(db.enabled.partyRoles==false and not row("partyRoles").data.on)
    for _,key in ipairs({"flightMaster","cityExit","updates"}) do
        assert(row(key).data.on and db.enabled[key]~=false)
        row(key):Click(); assert(db.enabled[key]==false and not row(key).data.on)
        row(key):Click(); assert(db.enabled[key]==true and row(key).data.on)
    end
    nav("Town")
    panel.settings:Fire("OnMouseWheel",-2)
    hover(row("repair").modify)
    local box = edit("repair")
    assert(box:GetText()=="100")
    box:SetText("105")
    active().inline.save:Click()
    assert(not db.targets.repair and inline("repair"):GetText()=="105")
    assert(GameTooltip:IsShown() and GameTooltip.line=="Enter a target from 1 to 100.")
    box:SetText("85")
    active().inline.save:Click()
    closed()
    assert(db.targets.repair == 85 and not GameTooltip:IsShown())
    edit("repair"):SetText("75")
    search:SetFocus()
    closed()
    assert(search:HasFocus() and db.targets.repair==85)
    search:ClearFocus()

    -- One thread key can be displayed in two different profession rows.
    nav("Tradeskill")
    local scroll = panel.settings.viewport
    local thread = row("i2320",165)
    local steps = math.floor((scroll:GetTop()-thread:GetTop())/thread:GetHeight())
    panel.settings:Fire("OnMouseWheel",-steps)
    assert(scroll.offset > 0 and thread:GetTop() <= scroll:GetTop()+.01)
    box = edit("i2320",165)
    box:SetText("17")
    refresh()
    assert(inline("i2320",165):GetText()=="17")
    fold(165)
    closed()
    assert(not db.targets.i2320 and row("i2320",197))
    fold(333); absent("rod")
    assert(db.collapsed[333])
    for _,lang in ipairs(P.languages) do
        search:SetText("")
        nav("Language")
        click(lang[2])
        assert(P.locale == lang[1] and db.language == lang[1])
        search:SetText(P.L("Basic Campfire"))
        assert(row("camping"))
        box = edit("camping")
        box:SetText("0")
        box:Fire("OnEnterPressed")
        assert(GameTooltip:IsShown() and GameTooltip.line == P.L("Enter a target from 1 to %d.",99999))
        search:SetText(P.L("Enchanting rod"))
        closed()
        assert(row("rod"))
    end
    search:Fire("OnEscapePressed")
    assert(search:GetText() == "" and db.collapsed[333])
    nav("Language")
    click(P.L("Automatic"))
    assert(not db.language and P.locale == "enUS")
    if SwicUI.bindLanguage then
        local observed
        local pick = SwicUI.bindLanguage("AnotherAddon",nil,function(code) observed=code end)
        pick("plPL")
        assert(db.language=="plPL" and P.locale=="plPL")
        text(P.L("Automatic"))
        click("Deutsch")
        assert(observed=="deDE")
        pick(nil)
        assert(not db.language and P.locale=="enUS")
    end
    search:SetFocus()
    search:SetText("[")
    assert(text("No matching settings"))
    scoped(function(f) return f.kind=="Button" and f:GetParent()==search:GetParent() end):Click()
    assert(search:HasFocus() and search:GetText()=="")
    search:SetText("  CamPfIre  ")
    search:Fire("OnEnterPressed")
    assert(not search:HasFocus() and not row("camping").data.on)
    row("camping"):Click()
    search:SetText("4470")
    assert(row("camping").data.on and row("camping").data.goal == 2)
    search:SetText("")
    nav("Town")
    assert(not row("bank").tip:find("6x Simple Wood",1,true))
    edit("repair"):SetText("42")
    panel.settings:Hide()
    closed()
    assert(db.targets.repair == 85)
    row("rod"):Click()
    assert(not db.collapsed[333] and not db.collapsed.Tradeskill and scroll.offset > 0)
    panel.settings:Hide()
    if not drawer then
        click("Hide completed")
        assert(db.hideReady)
        click("Show completed")
        assert(not db.hideReady)
    end
    bags.supplySlots, bags.mergeableSlots = 10,2
    refresh()
    assert(row("foodSlots").data.value == "10 / 8")
    row("foodSlots"):Click()
    box = inline("foodSlots")
    assert(box:GetText()=="8")
    box:SetText("3")
    box:Fire("OnEnterPressed")
    closed()
    assert(db.targets.foodSlots == 3)
    row("foodSlots").remove:Click()
    assert(db.targets.foodSlots==nil and row("foodSlots").data.goal==8)
    local target = edit("foodSlots")
    target:SetText("3"); target:Fire("OnEnterPressed")
    nav("Town")
    assert(row("space").data.goal==12)
    target=edit("space")
    target:SetText("9"); target:Fire("OnEnterPressed")
    bags.generalSlots=28;refresh()
    assert(row("space").data.goal==9)
    row("space").remove:Click()
    assert(db.targets.space==nil and row("space").data.goal==14)
    bags.generalSlots=24; refresh()
    panel.settings:Hide()
    assert(row("foodSlots").data.hint == "Merge stacks: save 2")
    fold("Tools"); absent("rod")
    open(1,true); assert(row("rod"))
    fold("Tools"); absent("rod")
    open(1,true); assert(row("rod"))
    if drawer then
        barButton(343):Click(); step(.3)
    else
        local close = find(function(f) return f.kind=="Button" and f.tip and f.tip:find("Close until") end)
        close:Click()
    end
    assert(not panel:IsShown())
end

-- An existing character can still be running the older library after an
-- update. Even a saved opt-in must not request client-rendered borders.
local function textureBorders(drawer)
    local frame = getmetatable(UIParent)
    local load, clear, requests = frame.SetSVG, frame.ClearSVG, 0
    frame.SetSVG = function() requests=requests+1; return true end
    frame.ClearSVG = function() end
    setup(drawer,false,{theme="DRUID:art", enabled={drawer=drawer,vectorArt=true}})
    open(2)
    nav("Theme")
    nav("Display")
    frame.SetSVG, frame.ClearSVG = load, clear
    assert(requests==0,"Legacy preference requested SVG artwork")
    absent("vectorArt")
    assert(row("taskIcons").data.on and db.enabled.vectorArt==true)
    for _,view in ipairs({panel,panel.settings}) do
        assert(not view.options.vectorArt)
        scoped(function(f) return f.texture==SwicUI.media.."Ornaments\\DRUID" end,view)
    end
end

local function drawerEditing()
    setup(true)
    db.enabled.camping = true
    for _,zoom in ipairs({65,75,125}) do
        db.scalePercent = zoom
        panel:Fire("OnEvent","UI_SCALE_CHANGED")
        open(1)
        row("camping"):Click()
        step(.3)
        local box = inline("camping")
        assert(box:GetText()==tostring(db.targets.p4470))
        assert(box:GetTop()<=panel.settings.viewport:GetTop()+.01 and box:GetBottom()>=panel.settings.viewport:GetBottom()-.01)
        box:SetText(tostring(zoom))
        box:Fire("OnEnterPressed")
        closed()
        assert(db.targets.p4470==zoom and not db.targets.camping)
        open(3)
        assert(row("p4470").data.goal==zoom)
        edit("p4470"):SetText("20")
        panel.settings:Hide()
        closed()
        assert(db.targets.p4470 == zoom)
    end
    -- A pack rule may disappear while the Camping row itself survives.
    open(1)
    row("camping"):Click()
    inline("camping"):SetText("37")
    db.enabled.p4470 = false
    refresh()
    closed()
    assert(row("camping").data.goal == 2 and db.targets.p4470 == 125 and not db.targets.camping)
end

local function scrolling()
    setup(false)
    for i=1,48 do db.pack[#db.pack+1] = 90000+i end
    open(3)
    local scroll = scoped(function(f) return f.kind == "ScrollFrame" end)
    local rail = scoped(function(f) return f:GetScript("OnMouseDown") and f:GetWidth()==panel.settings.theme.metrics.track end)
    local thumb = scoped(function(f) return f:GetParent()==rail and f:GetWidth()==6 end)
    local function last()
        local row = row("p90048")
        assert(near(row:GetBottom(),scroll:GetBottom()) and not row.separator:IsShown())
    end
    local function pointer(y)
        wow.mouse(0,(rail:GetTop()-y)*rail:GetEffectiveScale(),true)
    end
    local limit = scroll.child:GetHeight()-scroll:GetHeight()
    for _,scale in ipairs({.64,.9,1,1.5}) do
        UIParent:SetScale(scale)
        panel:Fire("OnEvent","UI_SCALE_CHANGED")
        panel.settings:Fire("OnMouseWheel",999)
        assert(scroll.offset == 0 and row("p279950").separator:IsShown())
        panel.settings:Fire("OnMouseWheel",-999)
        assert(scroll.offset == limit)
        last()
        panel.settings:Fire("OnMouseWheel",999)
        pointer(7)
        rail:Fire("OnMouseDown","LeftButton")
        pointer(7+(rail:GetHeight()-thumb:GetHeight())/2)
        rail:Fire("OnUpdate",.01)
        assert(near(scroll.offset,limit/2))
        pointer(10000)
        rail:Fire("OnUpdate",.01)
        last()
        wow.mouse(0,0,false)
        rail:Fire("OnUpdate",.01)
        assert(not rail:GetScript("OnUpdate"))
        pointer(rail:GetHeight()/2)
        rail:Fire("OnMouseDown","LeftButton")
        assert(near(scroll.offset,limit/2))
        rail:Fire("OnMouseUp","LeftButton")
        assert(not rail:GetScript("OnUpdate"))
    end
    -- Reuse the same row pool for a shorter list; the old separator
    -- should vanish, then return when this is no longer the last row.
    db.pack = {279950}
    refresh()
    assert(not row("p279950").separator:IsShown() and scroll.offset == 0)
    db.pack[2] = 4470
    refresh()
    assert(row("p279950").separator:IsShown() and not row("p4470").separator:IsShown())
end

local function scaling()
    setup(true)
    barButton(302):Click()
    local slider = find(function(f) return f:GetScript("OnMouseDown") and f:GetWidth()>100 end)
    local function drag(x,expected)
        local before = panel:GetScale()
        wow.mouse((slider:GetLeft()+x)*slider:GetEffectiveScale(),0,true)
        slider:Fire("OnMouseDown","LeftButton")
        slider:Fire("OnUpdate",.02)
        refresh()
        assert(panel:GetScale() == before)
        slider:Fire("OnMouseUp","LeftButton")
        assert(not slider:GetScript("OnUpdate"))
        assert(db.scalePercent == expected and panel:GetScale() == expected/100)
        assert(panel:GetScale() == SwicPreflightBar:GetScale())
    end
    for _,scale in ipairs({.64,.85,1,1.25}) do
        UIParent:SetScale(scale)
        panel:Fire("OnEvent","DISPLAY_SIZE_CHANGED")
        drag(-200,65); drag(1000,125); drag(slider:GetWidth()/2,95)
        slider:Fire("OnMouseDown","RightButton")
        assert(panel:GetScale() == .75 and db.scalePercent == 75)
        local symbols = false
        for _,f in ipairs(wow.frames) do
            if f.font then
                local pixels = f.fs*f:GetEffectiveScale()/PixelUtil.GetPixelToUIUnitFactor()
                assert(near(pixels,math.floor(pixels+.5)), "Fractional font size: "..f.font)
                if f.font:find("Symbols.ttf",1,true) then symbols = true end
            end
        end
        assert(symbols, "Missing vector symbols")
    end
end

local function docking(drawer)
    setup(drawer)
    local frame = drawer and SwicPreflightBar or panel
    local grip = drawer and frame or find(function(f)
        return f:GetScript("OnDragStop") and f:GetWidth() == panel:GetWidth()
    end)
    local function drag(x,y)
        grip:Fire("OnDragStart")
        frame:ClearAllPoints()
        frame:SetPoint("CENTER",UIParent,"BOTTOMLEFT",x/frame:GetScale(),y/frame:GetScale())
        grip:Fire("OnDragStop")
    end
    local function check(point,x,y)
        local a,ref,b,dx,dy = frame:GetPoint()
        assert(a==point and b==point and ref==UIParent and frame:GetNumPoints()==1)
        if drawer and frame.side then
            assert(frame.side==point and (point=="LEFT" or point=="RIGHT"))
            local limit=(UIParent:GetHeight()-frame:GetHeight()*frame:GetScale())/2
            y=math.max(-limit,math.min(y,limit))
            assert(frame:GetBottom()>=-.001 and frame:GetTop()*frame:GetScale()<=UIParent:GetHeight()+.001)
        end
        assert(near(dx*frame:GetScale(),x) and near(dy*frame:GetScale(),y))
    end
    local cx,cy = UIParent:GetCenter()
    for _,ui in ipairs({.64,1,1.25}) do
        UIParent:SetScale(ui)
        local px = PixelUtil.GetPixelToUIUnitFactor()/ui
        for _,zoom in ipairs({65,75,100,125}) do
            db.scalePercent = zoom
            panel:Fire("OnEvent","UI_SCALE_CHANGED")
            local w,h = frame:GetWidth()*zoom/200,frame:GetHeight()*zoom/200
            local function cases(center,half,low,high)
                return {
                    {half+5*px, low,0}, {half+6*px, "",half+6*px-center},
                    {2*center-half-5*px, high,0}, {2*center-half-6*px, "",center-half-6*px},
                    {center-12*px,"",0}, {center+12*px,"",0},
                    {center-13*px,"",-13*px}, {center+13*px,"",13*px},
                }
            end
            for _,x in ipairs(cases(cx,w,"LEFT","RIGHT")) do
                for _,y in ipairs(cases(cy,h,"BOTTOM","TOP")) do
                    local point = y[2]..x[2]
                    -- Start each independent five-pixel snap case with the
                    -- same horizontal dimensions used to calculate w/h.
                    if drawer and frame.side then
                        drag(cx,cy)
                        assert(frame:GetWidth()==384 and frame:GetHeight()==42)
                    end
                    drag(x[1],y[1])
                    check(point=="" and "CENTER" or point,x[3],y[3])
                end
            end
            drag(2*cx-w,h)
            check("BOTTOMRIGHT",0,0)
            panel:Hide()
            if drawer then drag(2*cx-w,h) end
            open(2)
            if drawer then assert(near(panel:GetBottom(),frame:GetTop())) end
            panel.settings:Hide(); open(1); step(.3)
            db.scalePercent = 75
            panel:Fire("OnEvent","UI_SCALE_CHANGED")
            check("BOTTOMRIGHT",0,0)
            if drawer then
                assert(near(panel:GetBottom(),frame:GetTop()))
                assert(near(frame:GetBottom(),0) and panel:GetTop()*.75 <= cy*2)
            end
        end
    end
    panel:ResetPosition()
    check(drawer and "TOPLEFT" or "LEFT",42,drawer and -42 or 32)
end

local function departure(drawer,faction)
    local previous = UnitFactionGroup
    function UnitFactionGroup(unit)
        assert(unit=="player")
        return faction
    end
    setup(drawer)
    local bar = SwicPreflightBar
    local function complete()
        bags.items[279950].count = 2
        refresh()
    end
    local function rearm()
        bags.items[279950].count = 1
        refresh()
        step(.3)
        assert(not panel:IsDeparting() and panel:IsShown())
    end
    local function ready()
        step(.3)
        assert(panel:IsShown() and not panel:IsDeparting() and row("p279950").data.ok)
        assert(not panel:GetScript("OnUpdate") and panel:GetAlpha() == 1 and not panel.clip)
    end
    local function shrink()
        local height = panel:GetHeight()
        refresh()
        if drawer then
            assert(panel:GetHeight() == height)
            step(.08)
            assert(panel:GetHeight() < height and panel:GetHeight() > height-66)
            assert(near(panel:GetTop(),bar:GetBottom()))
        end
        step(.25)
        if drawer then assert(panel:GetHeight() == height-66) end
    end
    bags.drinks=5; shrink()
    bags.items[17031].count=3; shrink()
    bags.items[10498]={count=1}; shrink()
    bags.items[111]=nil; shrink()
    if drawer then assert(panel:GetHeight()==66 and not row("p279950").separator:IsShown()) end
    complete()
    assert(panel:IsDeparting())
    step(.7)
    assert(panel:GetWidth()==(drawer and 384 or 328) and panel:GetHeight()==(drawer and 66 or 88))
    assert(text("Cleared for takeoff"))
    local mount = find(function(o)
        return o.texture == "Interface\\AddOns\\SwicPreflight\\Media\\"..(faction=="Horde" and "Wyvern" or "Gryphon")
    end)
    local start,level = mount:GetCenter()
    local u,v = mount.uv[1],mount.uv[3]
    local created = #wow.frames
    refresh(); step(.16)
    assert(mount:GetLeft()>panel:GetLeft() and mount:GetCenter()>start)
    assert(u~=mount.uv[1] or v~=mount.uv[3])
    assert(near(mount.uv[2]-mount.uv[1],.25) and near(mount.uv[4]-mount.uv[3],.25))
    step(1.40)
    assert(panel:IsDeparting() and panel:GetAlpha()==1)
    assert(select(2,mount:GetCenter())>level and mount:GetRight()<=panel:GetRight()+.01)
    step(.19)
    assert(panel:IsDeparting() and #wow.frames == created)
    if drawer then assert(panel:GetHeight()<66 and find(function(f) return f:GetParent()==bar and f.kind=="FontString" and f:GetText()=="15 / 15" end))
    else assert(panel:GetAlpha()<1) end
    step(.19)
    assert(panel:IsDeparting())
    step(.02)
    refresh()
    assert(not panel:IsShown() and not mount:IsVisible() and bar:IsShown()==drawer)
    db.hideReady = true
    if drawer then barButton(343):Click() else open() end
    ready()
    bags.pending[999]=true; refresh()
    bags.pending[999]=nil; refresh(); ready()
    for _,elapsed in ipairs({.1,.75,1.94,2.50}) do
        rearm(); complete(); step(elapsed)
        assert(panel:IsDeparting() and mount:IsVisible())
        if drawer then barButton(343):Click() else open() end
        ready()
        assert(not mount:IsVisible())
        refresh(); step(4); ready()
    end
    rearm(); complete(); step(.45); rearm()
    assert(panel:GetAlpha()==1)
    complete(); step(.5)
    open(2); rearm(); complete(); step(4)
    assert(row("drawer") and not panel:IsDeparting())
    open(3); rearm(); complete(); step(4)
    assert(text("Add") and not panel:IsDeparting())
    panel.settings:Hide(); open(1); rearm()
    db.enabled.hide = false
    complete(); step(4)
    assert(panel:IsShown() and not panel:IsDeparting())
    if not drawer then assert(text("Cleared for departure")) end
    open(1); ready()
    if drawer then
        barButton(343):Click(); step(.24)
        assert(not panel:IsShown() and bar:IsShown())
        bags.items[279950].count=1; refresh()
        assert(not panel:IsShown() and find(function(f) return f:GetParent()==bar and f.kind=="FontString" and f:GetText()=="14 / 15" end))
        barButton(302):Click()
        row("drawer"):Click(); assert(not bar:IsShown())
        row("drawer"):Click(); assert(bar:IsShown())
    end
    UnitFactionGroup = previous
end

local function drawerHover()
    setup(true)
    assert(panel.options.hoverExpand and not panel.settings.options.hoverExpand)
    absent("expandOnHover")
    open(2)
    if not panel.ClaimDrawer then
        absent("expandOnHover")
        return
    end
    for _,lang in ipairs(P.languages) do
        P.setLanguage(lang[1])
        refresh()
        local control = row("expandOnHover").data
        local tip = "Point at the bar to open the checklist until you move away."
        assert(control.on and control.label==P.L("Expand on hover") and control.tip==P.L(tip))
        if lang[1]~="enUS" then
            assert(control.label~="Expand on hover" and control.tip~=tip)
        end
    end
    row("expandOnHover"):Click()
    assert(db.enabled.expandOnHover==false and not row("expandOnHover").data.on)
    setup(true,false,db)
    open(2)
    assert(not row("expandOnHover").data.on and row("drawer").data.on)
    local bar,overBar,overList=panel.bar,true,false
    local driver=assert(bar.hoverDriver)
    function bar:IsMouseOver() return overBar end
    function panel:IsMouseOver() return overList end
    panel:Hide()
    bar:Fire("OnEnter")
    driver:Fire("OnUpdate",.25)
    assert(not panel:IsShown() and not driver:GetScript("OnUpdate"))
    row("expandOnHover"):Click()
    assert(db.enabled.expandOnHover and row("expandOnHover").data.on)
    panel.settings:Hide()
    bar:Fire("OnEnter")
    driver:Fire("OnUpdate",.25)
    step(.25)
    assert(panel:IsPeeking() and panel:IsShown() and row("water"))
    overBar,overList=false,true
    driver:Fire("OnUpdate",1)
    assert(panel:IsPeeking() and not panel:IsClosing())
    overList=false
    driver:Fire("OnUpdate",.4)
    step(.25)
    assert(not panel:IsShown() and not panel:IsPeeking())
end
drawerHover()

local function taskIcons()
    setup(false)
    if not panel.theme or not panel.theme.sizes.badgeCheck then return end
    local before=C_Item.GetItemIconByID
    C_Item.GetItemIconByID=function(id) return id~=17031 and 100000+id or nil end
    bags.ammo,bags.slots,bags.ammoStack,bags.rounds=3,14,200,0
    refresh()
    local function art(key,expected,done)
        local r=row(key)
        assert(r.picture and r.picture:IsShown() and r.picture:GetTexture()==expected,key)
        assert(r.tick:IsShown()==done and r.disk:IsShown()==done and not r.icon:IsShown(),key)
    end
    art("repair","Interface\\Icons\\Trade_BlackSmithing",true)
    art("bank","Interface\\Icons\\INV_Box_01",false)
    art("ammo",102516,false)
    art("wrongAmmo",102512,true)
    art("water",108766,false)
    art("i17031","Interface\\Icons\\INV_Misc_Bag_08",false)
    art("i17032",117032,true)
    bags.ammo=2;bags.rounds=2800;bags.drinks=5; refresh()
    art("ammo",102512,true);art("wrongAmmo",102516,true);art("water",108766,true)
    open(2);assert(row("taskIcons").data.on)
    row("taskIcons"):Click();assert(db.enabled.taskIcons==false)
    panel.settings:Hide(); open(1)
    assert(row("water").icon:GetText()=="C" and row("bank").icon:GetText()=="A")
    assert(row("bank").icon:IsShown() and not row("bank").picture:IsShown() and not row("water").tick:IsShown())
    setup(false,false,db);assert(row("water").icon:IsShown())
    open(2);row("taskIcons"):Click();panel.settings:Hide();open(1)
    art("water",108766,false)
    bags.class,bags.diet="HUNTER","Meat"
    bags.items[3770]={count=2,edible=true}
    bags.ammo,bags.slots,bags.ammoStack,bags.rounds=3,14,200,0
    bags.items[11285]={name="Arrows",count=20,wrongAmmo=true}
    refresh()
    art("food",103770,true)
    art("wrongAmmo",111285,false)
    C_Item.GetItemIconByID=before
end

local function sideDrawer()
    for _,side in ipairs({"LEFT","RIGHT"}) do
        setup(true)
        local bar=SwicPreflightBar
        if not panel.theme or not panel.theme.metrics.sideWidth then return end
        bar:Fire("OnDragStart");bar:ClearAllPoints()
        bar:SetPoint(side,UIParent,side,0,0);bar:Fire("OnDragStop")
        assert(db.drawerDock==side and bar:GetHeight()>bar:GetWidth())
        local function control(y)
            return find(function(o)
                return o.kind=="Button" and o:GetParent()==bar and select(5,o:GetPoint())==y
            end)
        end
        local gear,toggle=control(-135),control(-175)
        local function attached()
            if side=="LEFT" then assert(near(panel:GetLeft(),bar:GetRight()))
            else assert(near(panel:GetRight(),bar:GetLeft())) end
            assert(panel:GetBottom()>=-.01 and panel:GetTop()*panel:GetScale()<=UIParent:GetHeight()+.01)
        end
        attached()
        toggle:Click();step(.06)
        local partial=panel:GetWidth()
        assert(partial<384 and partial>1)
        local alpha=panel.body:GetAlpha()
        toggle:Click()
        assert(panel.body:GetAlpha()==alpha,"reversing the side drawer flashed")
        assert(near(panel:GetWidth(),partial),"reversing the side drawer jumped to full width")
        step(.3); attached()
        toggle:Click();step(.25);assert(not panel:IsShown() and bar:IsShown())
        toggle:Click();step(.08)
        partial=panel:GetWidth()
        bags.drinks=5;refresh()
        assert(near(panel:GetWidth(),partial),"a completed task interrupted the slide")
        bags.drinks=0;refresh();step(.3)
        toggle:Click();step(.25)
        gear:Click();step(.11)
        assert(not panel:IsShown() and panel.settings:IsShown())
        refresh(); assert(not panel:IsShown())
        step(.25); assert(row("drawer"))
        panel.settings:Hide()
        toggle:Click(); step(.25); attached()
        local left,top,width,height = panel:GetLeft(),panel:GetTop(),panel:GetWidth(),panel:GetHeight()
        gear:Click(); step(.3)
        assert(panel:IsShown() and panel.settings:IsShown() and near(panel:GetLeft(),left)
            and near(panel:GetTop(),top) and near(panel:GetWidth(),width) and near(panel:GetHeight(),height))
        panel.settings:Hide()
        if panel.SetTheme then panel:SetTheme("horde") end
        assert(near(panel:GetWidth(),384));attached()
        setup(true,false,db);bar=SwicPreflightBar;assert(bar.side==side);attached()
        bags.drinks,bags.items[17031].count,bags.items[111],bags.items[279950].count=5,3,nil,2
        bags.items[10498]={count=1}
        refresh(); step(2.49)
        assert(panel:IsDeparting() and panel:GetWidth()<384)
        step(.4);assert(not panel:IsShown() and bar:IsShown())
        open(1);step(.3); attached(); assert(panel:GetWidth()==384)
        panel:ResetPosition();assert(bar:GetWidth()==384 and not bar.side and not db.drawerDock)
    end
end

local function settingsMotion()
    for _,bottom in ipairs({false,true}) do
        setup(true)
        if bottom then
            db.drawerAnchor,db.drawerY="BOTTOM",0
            panel:SetDrawer(true)
        end
        local gear = barButton(302)
        local left,top,width,height = panel:GetLeft(),panel:GetTop(),panel:GetWidth(),panel:GetHeight()
        gear:Click()
        assert(panel.settings:IsShown() and panel:IsShown())
        assert(near(panel:GetLeft(),left) and near(panel:GetTop(),top)
            and near(panel:GetWidth(),width) and near(panel:GetHeight(),height))
        assert(panel.settings:GetAlpha()<1)
        step(.09)
        assert(panel.settings:GetAlpha()>0 and panel.settings:GetAlpha()<1)
        refresh(); step(.3)
        assert(panel.settings:GetAlpha()==1 and row("drawer"))
        panel:Hide()
        assert(panel.settings:IsShown())
        panel.settings:Hide()
        gear:Click()
        assert(panel.settings:IsShown() and not panel:IsShown())
        gear:Click()
        assert(panel.settings:IsShown() and not panel:IsShown())
        panel.settings:Hide()
    end
end

local function savedDrawer()
    setup(true,false,nil,170)
    if panel.SetTheme then
        local toggle = barButton(343)
        toggle:Fire("OnUpdate",.3)
        toggle:Click()
        toggle:Fire("OnUpdate",.07)
        refresh()
        toggle:Fire("OnUpdate",.14)
        local icon = find(function(o) return o:GetParent()==toggle and o.kind=="FontString" end)
        assert(icon:GetText()=="D" and not toggle:GetScript("OnUpdate"),"closing reversed on refresh")
        step(.25)
    end
    open(2); nav("Tradeskill")
    absent("tool10498")
    bags.skills[202] = 175; refresh()
    assert(row("tool10498").data.on)
    row("tool10498"):Click()
    bags.skills[202] = 170; refresh(); absent("tool10498")
    bags.skills[202] = 175; refresh()
    assert(not row("tool10498").data.on)

    bags.skills[129] = 124; refresh(); step(.3)
    assert(not row("bandages",129).data.on)
    local amount = edit("bandages",129)
    amount:SetText("8"); amount:Fire("OnEnterPressed")
    assert(db.enabled.bandages and db.targets.bandages==8)
    bags.skills[129] = 125; refresh(); step(.3)
    local bandages = row("bandages",129)
    assert(bandages.data.on and bandages.data.id==6451 and bandages.data.goal==8)
    bandages:Click()
    assert(db.enabled.bandages==false)

    local sky = find(function(o)
        return o:GetParent()==SwicPreflightBar and o.texture and o.texture:find("DrawerHorizon",1,true)
    end)
    local count = find(function(o) return o:GetParent()==SwicPreflightBar and o.kind=="FontString" and o:GetText():find(" / ",1,true) end)
    assert(near(count:GetRight()-SwicPreflightBar:GetLeft(),291))
    assert(sky:GetHeight()==42 and sky:GetWidth()==384)
    assert(near(sky.uv[4]-sky.uv[3],42/88) and sky.uv[3]<.5 and sky.uv[4]>.5)
    SwicPreflightBar:Fire("OnDragStart")
    SwicPreflightBar:ClearAllPoints()
    SwicPreflightBar:SetPoint("BOTTOM",UIParent,"BOTTOM",0,0)
    SwicPreflightBar:Fire("OnDragStop")
    assert(db.drawerAnchor == "BOTTOM")
    setup(true,false,db)
    assert(near(SwicPreflightBar:GetBottom(),0) and near(panel:GetBottom(),SwicPreflightBar:GetTop()))
    open(2); nav("Tradeskill"); assert(not row("tool10498").data.on)
    panel.settings:Hide(); open(1); absent("tool10498")
    bags.drinks, bags.items[17031].count, bags.items[111] = 5,3,nil
    refresh(); step(.3)
    assert(panel:GetHeight()==66)
    for _,lang in ipairs(P.languages) do
        P.setLanguage(lang[1])
        bags.items[279950].count=1; refresh()
        bags.items[279950].count=2; refresh()
        step(.7)
        assert(panel:IsDeparting() and text(P.L("Cleared for takeoff")))
        step(1.75)
        assert(near(panel:GetBottom(),SwicPreflightBar:GetTop()) and panel:GetHeight()<66)
        step(.25)
        assert(not panel:IsShown() and SwicPreflightBar:IsShown())
        barButton(343):Click(); step(.3)
        assert(near(panel:GetBottom(),SwicPreflightBar:GetTop()) and row("p279950").data.ok)
    end
end

local function themes(drawer)
    local class, previous = "MAGE", UnitClass
    function UnitClass(unit) assert(unit=="player"); return "Mage",class end
    setup(drawer)
    open(2)
    if SwicUI.version=="1.3.1" then
        -- Addon managers can update Preflight before its library.
        assert(not db.theme and row("drawer"))
        UnitClass = previous
        return
    end
    assert(#SwicUI.themes >= 15 and panel.theme.id == "default")
    db.collapsed.Theme = true
    nav("Theme")
    local function option(id)
        return scoped(function(o)
            return o.data and o.data.theme and o.data.theme.id == id and not o.data.classTheme
        end)
    end
    local order = {"default","citadel","ember","parchment","alliance","horde","auto",
        "DRUID","HUNTER","MAGE","PALADIN","PRIEST","ROGUE","SHAMAN","WARLOCK","WARRIOR"}
    for _,lang in ipairs(P.languages) do
        P.setLanguage(lang[1]); refresh(); step(.3)
        local last
        for _,id in ipairs(order) do
            local entry = id=="auto" and scoped(function(o) return o.data and o.data.classTheme end) or option(id)
            assert(not last or entry:GetTop()<last, "Theme order: "..lang[1].." "..id)
            last = entry:GetTop()
        end
    end
    P.setLanguage("enUS");refresh()
    assert(option("default").data.on and not option("MAGE").data.on)
    assert(option("alliance").data.label == "Alliance" and option("horde").data.label == "Horde")
    db.collapsed.Tradeskill = true
    for _,theme in ipairs(SwicUI.themes) do
        local selected = option(theme.id)
        assert(selected.name:GetText() == theme.name)
        assert(selected.sample and selected.sample:IsVisible() and selected.sample.kind=="Texture")
        assert(selected.name:GetFont()==theme.fonts.title)
        for i=1,3 do assert(selected.name.textColor[i]==theme.colors.gold[i]) end
        if theme.id=="default" then
            assert(selected.sample.texture:find("DrawerHorizon",1,true))
        elseif theme.drawerBackground or theme.background then
            assert(selected.sample.texture==(theme.drawerBackground or theme.background))
        else
            for i=1,3 do assert(selected.sample.color[i]==theme.colors.night[i]) end
        end
        selected:Click()
        assert(panel.theme.id == theme.id and db.theme == theme.id and option(theme.id).data.on)
        assert(not db.classTheme and db.collapsed.Theme and db.collapsed.Tradeskill)
    end
    nav("Display")
    for _,widget in ipairs(wow.frames) do
        if widget:IsVisible() and widget.data and widget.data.key and widget.sample then
            assert(not widget.sample:IsShown(), "Theme preview leaked onto a setting")
        end
    end
    nav("Theme")
    click("Match my class")
    assert(db.classTheme and db.theme=="MAGE" and not option("MAGE").data.on)
    option("MAGE"):Click()
    assert(not db.classTheme and option("MAGE").data.on)
    click("Match my class")
    for _,token in ipairs({"WARRIOR","DRUID","ROGUE","PRIEST","WARLOCK","SHAMAN","PALADIN","HUNTER","MAGE"}) do
        class = token
        setup(drawer,false,db)
        assert(panel.theme.id==token and db.classTheme)
    end
    open(2)
    local search = field(420)
    for _,lang in ipairs(P.languages) do
        P.setLanguage(lang[1])
        refresh()
        search:SetText(P.L("Parchment"))
        assert(option("parchment").name:GetText()==P.L("Parchment"))
        option("parchment"):Click()
        assert(db.theme == "parchment" and not db.classTheme and db.collapsed.Theme)
    end
    class = "WARRIOR"
    setup(drawer,false,db)
    assert(panel.theme.id=="parchment" and db.collapsed.Tradeskill)
    local function verifyTakeoff()
        bags.drinks, bags.items[17031].count, bags.items[111] = 5,3,nil
        bags.items[10498], bags.items[279950].count = {count=1},2
        refresh()
        step(.7)
        assert(panel:IsDeparting())
        local card = text("Cleared for takeoff"):GetParent():GetParent()
        find(function(o) return o:GetParent()==card and o.texture==panel.theme.background end)
        step(2)
        assert(not panel:IsShown())
    end
    verifyTakeoff()
    open(2)
    nav("Theme")
    option("default"):Click()
    assert(not db.classTheme and panel.theme.id=="default")
    bags.items[279950].count=1
    open(1)
    panel.settings:Hide()
    verifyTakeoff()
    UnitClass = previous
end

local function talentBuilds(drawer)
    local original, builds = P.checklist
    P.checklist = function(...)
        local model = original(...)
        model.builds = builds
        return model
    end
    local function absentSelector()
        for _,widget in ipairs(wow.frames) do
            assert(not widget:IsVisible() or (widget.section~="TalentBuild" and widget.navKey~="TalentBuild"))
        end
    end
    local function option(id)
        return scoped(function(widget)
            local data = widget.data
            return data and data.talent and data.buildID==id
        end)
    end
    setup(drawer)
    open(2)
    absentSelector()
    local frost = {id=41, name="Frost [5%] | PvP", active=true}
    local fire = {id=7, name="Fire"}
    local other = {id=22, name="Fire"}
    builds = {frost}
    refresh()
    absentSelector()
    builds = {frost,fire,other}
    refresh()
    nav("TalentBuild")
    assert(option().data.on and option().name:GetText()=="Automatic")
    assert(option().detail:GetText()=="Frost [5%] || PvP")
    assert(option(7).value:GetText()=="#7" and option(22).value:GetText()=="#22")
    option(7):Click()
    assert(db.talentBuild==7 and option(7).data.on and not option().data.on)
    assert(frost.active and not fire.active and not db.enabled.TalentBuild)
    builds = {other,fire,frost}
    fire.name = "Łódź\n|Ttexture|t "..string.rep("熔",80).." final"
    frost.active,other.active = false,true
    refresh()
    assert(option(7).data.on and option().detail:GetText()=="Fire")
    assert(option(7).tip:find("Łódź ||Ttexture||t",1,true) and option(7).tip:find("final"))
    hover(option(7))
    nav("TalentBuild")
    local search = field(420)
    search:SetText("łódź final")
    assert(option(7).data.on)
    search:SetText("[5%]")
    assert(option(41))
    search:SetText("")
    builds = {other,frost}
    refresh()
    assert(db.talentBuild==7)
    nav("TalentBuild")
    assert(option().data.on and not option(41).data.on)
    builds = {other,frost,fire}
    setup(drawer,false,db)
    open(2)
    nav("TalentBuild")
    assert(option(7).data.on)
    option():Click()
    assert(not db.talentBuild and option().data.on and other.active)
    builds = {{id=33,name="   "},{id=94,name=nil}}
    for _,lang in ipairs(P.languages) do
        P.setLanguage(lang[1])
        refresh()
        assert(text(P.L("Talent build")) and option().name:GetText()==P.L("Automatic"))
        assert(option().data.on and option().detail:GetText()=="")
        assert(option(33).name:GetText()==P.L("Build %d",1))
        assert(option(94).name:GetText()==P.L("Build %d",2))
    end
    builds = nil
    refresh()
    absentSelector()
    P.checklist = original
end

local function scopedSettings(drawer)
    local original, build = P.checklist, 17
    local first, second = "spec:17:water", "spec:46:water"
    P.checklist = function(state, saved)
        local model = original(state,saved)
        model.buildID = build
        for _,check in ipairs(model[2]) do
            if check.key=="water" then
                local key = "spec:"..build..":water"
                check.preference = key
                if saved.enabled[key]~=nil then check.on = saved.enabled[key] end
                check.goal = saved.targets[key] or check.goal
            end
        end
        return model
    end
    setup(drawer)
    db.enabled.water, db.targets.water = true,5
    open(2)
    field(420):SetText("Drinking water")
    row("water"):Click()
    assert(db.enabled[first]==false and db.enabled.water==true and db.enabled[second]==nil)
    local box = edit("water")
    box:SetText("8")
    box:Fire("OnEnterPressed")
    assert(db.enabled[first] and db.targets[first]==8 and db.targets.water==5)
    box = edit("water")
    box:SetText("18")
    refresh()
    assert(inline("water"):GetText()=="18")
    build = 46
    refresh()
    closed()
    box:Fire("OnEnterPressed")
    assert(db.targets[first]==8 and not db.targets[second] and row("water").data.goal==5)
    edit("water"):SetText("12")
    active().inline.save:Click()
    assert(db.targets[first]==8 and db.targets[second]==12 and db.targets.water==5)
    P.checklist = original
end

local function leftoverAmmo(drawer)
    setup(drawer)
    bags.ammo,bags.slots,bags.ammoStack,bags.rounds = 3,14,200,2785
    bags.items[2512] = {name="Rough Arrow",count=37,wrongAmmo=true}
    refresh()
    assert(row("ammo").data.value=="13 / 14 full" and not row("ammo").data.ok)
    bags.rounds=2800; refresh(); step(.3)
    if drawer then absent("ammo") else assert(row("ammo").data.ok and row("ammo").data.value=="14 / 14 full") end
    local warning = row("wrongAmmo")
    assert(warning.data.value=="37" and warning.data.hint=="Arrows with a gun")
    assert(warning.tip:find("37x Rough Arrow",1,true))
    assert(warning.action:IsVisible() and warning.action.disabled,"show a dim stash button away from a bank")
    assert(warning.action.tip:find("37x Rough Arrow",1,true))
    local check,execute=P.townAction,P.execute
    local sent=0
    P.townAction=function(r) return r.key=="wrongAmmo" and "Stash wrong ammo and bags" end
    P.execute=function(r,_,action)
        assert(r.key=="wrongAmmo" and action.icon=="stash" and r.townItems[2512]==37)
        sent=sent+1
        return true
    end
    db.enabled.confirmActions=true
    refresh();row("wrongAmmo").action:Click()
    assert(sent==0 and row("wrongAmmo").action.tip:find("Click again to confirm"))
    row("wrongAmmo").action:Click()
    assert(sent==1)
    P.townAction,P.execute=check,execute
    refresh()
    warning:Click()
    local toggle = row("wrongAmmo")
    assert(toggle.data.on and toggle.groupKey=="Supplies" and not toggle.modify:IsShown())
    toggle:Click()
    assert(db.enabled.wrongAmmo==false and row("ammo").data.on)
    panel.settings:Hide(); open(1); absent("wrongAmmo")
    setup(drawer,false,db)
    bags.ammo,bags.slots,bags.ammoStack,bags.rounds = 2,1,200,200
    bags.items[2516] = {name="Light Shot",count=1,wrongAmmo=true}
    refresh(); absent("wrongAmmo")
    open(2);field(420):SetText("wrong ammo")
    assert(not row("wrongAmmo").data.on)
    row("wrongAmmo"):Click()
    panel.settings:Hide(); open(1)
    assert(row("wrongAmmo").data.hint=="Shot with a bow or crossbow")
    bags.items[2516]=nil; refresh(); step(.3)
    if drawer then absent("wrongAmmo") else assert(row("wrongAmmo").data.ok) end
    local plan,check=P.planAmmo,P.townAction
    P.planAmmo=function(_,_,_,ammo)
        ammo.refill={amount=40,name="Sharp Arrow"}
    end
    P.townAction=function(r) return r.refill end
    P.bankOpen,db.enabled.minMax,db.hideReady=true,true,true
    db.ranges.ammo={warn=190,goal=240}
    refresh();step(.3)
    local top=row("ammo")
    assert(top.data.ok and top.action:IsVisible() and top.action.tip:find("Load 40 × Sharp Arrow"))
    P.planAmmo,P.townAction,P.bankOpen=plan,check,false
end

local function gearSale(drawer)
    setup(drawer)
    local currency,check,execute,timer=C_CurrencyInfo,P.townAction,P.execute,C_Timer
    C_CurrencyInfo={GetCoinTextureString=function(n) return n.."c" end}
    C_Timer={After=function() end}
    bags.items[215376]={name="Crusader's Mace",count=1,unusable=true,guids={mace=true},price=1257}
    db.enabled.confirmActions=true
    refresh();step(.3)
    local sale=row("unusable")
    assert(sale.action:IsVisible() and sale.action.disabled and sale.action.tip:find("Crusader's Mace"))
    assert(sale.waypoint:IsVisible() and sale.waypoint:GetRight()<=sale.action:GetLeft() and text("1257c"))
    local sent=0
    P.townAction=function(r) return r.key=="unusable" end
    P.execute=function(r,_,action)
        assert(r.key=="unusable" and action.icon=="sell" and action.price==1257)
        sent=sent+1
        return true
    end
    refresh();row("unusable").action:Click()
    assert(sent==0 and row("unusable").action.tip:find("Click again to confirm"))
    row("unusable").action:Click()
    assert(sent==1)
    row("unusable"):Click()
    assert(row("unusable").groupKey=="Town")
    row("unusable"):Click()
    panel.settings:Hide();open(1);absent("unusable")
    assert(db.enabled.unusable==false and db.enabled.junk~=false)
    C_CurrencyInfo,P.townAction,P.execute,C_Timer=currency,check,execute,timer
end

local function shopping(drawer)
    local nearest, navigation, service, provider = P.nearestVendor, TomTom, P.nearestService, GetLibQuestieDB
    GetLibQuestieDB = function() end
    local ready, later, timer = nil, nil, C_Timer
    local loading=true
    C_Timer={After=function(_,fn) assert(not later); later=fn end}
    P.nearestService=function(role,redraw)
        ready=redraw or ready
        if loading then return nil,"loading" end
        return {name=role,zone="Town",x=.35,y=.45,map=1429}
    end
    local marked
    P.nearestVendor = function(ids)
        if ids and ids[1] then return {name="Merchant "..ids[1],zone="Town",x=.35,y=.45,map=1429} end
    end
    TomTom={AddWaypoint=function(_,map,x,y,opts)
        assert(map==1429 and x==.35 and y==.45)
        marked=opts.title
        return true
    end}
    setup(drawer)
    assert(not row("water").waypoint:IsVisible() and not row("water").action:IsVisible())
    bags.condition=86
    bags.items[999]={name="Broken Fang",count=2,junk=true}
    refresh(); step(.04)
    assert(ready and row("bank").waypoint.disabled)
    row("bank").waypoint:Click(); assert(not marked)
    local height,alpha=panel:GetHeight(),row("repair"):GetAlpha()
    loading=false
    ready()
    if drawer then
        assert(panel:GetHeight()==height and row("repair"):GetAlpha()==alpha and later,
            "finishing directions must not snap incoming rows")
    end
    step(.3)
    if later then local finish=later; later=nil; finish() end
    assert(not later)
    C_Timer=timer
    local execute=P.execute
    P.execute=function() error("a waypoint must never trigger a transaction") end
    for key,role in pairs({repair="REPAIR",junk="VENDOR",bank="BANKER"}) do
        local r=row(key)
        assert(r.action:IsVisible() and r.waypoint:IsVisible() and not r.waypoint.disabled,key)
        assert(r.waypoint:GetRight()<=r.action:GetLeft(),key)
        r.waypoint:Click()
        assert(marked==role and row(key)==r,key)
    end
    marked=nil
    P.execute=execute
    bags.items[999],bags.condition=nil,100
    refresh(); step(.3)
    if not drawer then assert(not row("repair").waypoint:IsVisible() and not row("junk").waypoint:IsVisible()) end
    bags.class="PRIEST"; refresh()
    local water=row("water")
    assert(water.info:IsVisible() and water.info.tip:find("innkeeper"))
    assert(water.waypoint:IsVisible() and water.waypoint:GetRight()<=water.info:GetLeft())
    assert(water.action:IsVisible() and water.action.disabled and water.action.tip:find("Get 3"))
    assert(water.waypoint:GetRight()<=water.action:GetLeft() and water.action:GetRight()<=water.info:GetLeft())
    water.action:Click();assert(not marked)
    water.waypoint:Click()
    assert(marked=="Merchant 8766" and row("water")==water)
    bags.class="MAGE"; refresh()
    row("i17031").waypoint:Click()
    assert(marked=="Merchant 17031")
    bags.ammo,bags.slots,bags.ammoStack,bags.rounds=2,14,200,650
    refresh()
    local ammo = row("ammo")
    local arrow = ammo.waypoint
    assert(not ammo.info:IsVisible() and arrow:IsVisible() and not arrow.disabled,
        "a known ammo seller needs only the waypoint arrow")
    assert(arrow.tip:find("Merchant 2512 (Town, 35.0, 45.0)",1,true))
    assert(ammo.action:IsVisible() and arrow:GetRight()<=ammo.action:GetLeft())
    arrow:Click()
    assert(marked=="Merchant 2512")
    bags.ammo=3; refresh()
    assert(row("ammo")==ammo and not ammo.info:IsVisible() and arrow.tip:find("Merchant 2516"))
    arrow:Click()
    assert(marked=="Merchant 2516")
    TomTom=nil; refresh()
    assert(arrow:IsVisible() and arrow.disabled and arrow.tip:find("TomTom") and not ammo.info:IsVisible())
    assert(arrow.tip:find("Merchant 2516 (Town, 35.0, 45.0)",1,true))
    marked=nil; arrow:Click()
    assert(not marked and row("ammo").waypoint==arrow)
    local seller = P.nearestVendor
    P.nearestVendor=function() end
    refresh()
    assert(ammo.info:IsVisible() and ammo.info.tip:find("gunsmith") and not ammo.info.tip:find("Merchant"))
    bags.ammo=2; refresh()
    assert(ammo.info.tip:find("bowyer"))
    P.nearestVendor=seller; refresh()
    assert(not ammo.info:IsVisible() and not ammo.info.tip and arrow.tip:find("Merchant 2512"))
    panel:Hide(); ready(); assert(not panel:IsShown(),"directions cannot reopen a hidden panel")
    P.nearestVendor,TomTom,P.nearestService,GetLibQuestieDB=nearest,navigation,service,provider
end

local function merchant(drawer)
    setup(drawer)
    local original, execute = P.action, P.execute
    local clicks=0
    P.interaction={}
    P.action=function(r)
        if r.key=="water" then return {icon="buy",tip="Buy 5 drinks"} end
    end
    P.execute=function(r,_,action)
        assert(r.key=="water" and action.icon=="buy")
        clicks=clicks+1
        return true
    end
    refresh()
    local function buy() row("water").action:Click() end
    buy(); assert(clicks==1,"single click by default")
    db.enabled.confirmActions=true
    buy(); assert(clicks==1 and row("water").action.tip:find("Click again"))
    buy(); assert(clicks==2)
    buy(); refresh(); buy(); assert(clicks==2,"a new list cancels confirmation")
    P.interaction={}; buy(); assert(clicks==2,"closed merchant")
    open(2);panel.settings:Hide();open(1);buy();assert(clicks==2,"opening settings cancels confirmation")
    P.action,P.execute,P.interaction=original,execute,nil
end

local function conjuring(drawer)
    setup(drawer)
    local create,driver,book,spells,lock=CreateFrame,RegisterStateDriver,C_SpellBook,C_Spell,InCombatLockdown
    local proxy,combat,known=nil,false,true
    InCombatLockdown=function() return combat end
    C_SpellBook={IsSpellKnown=function(id) return known and (id==10138 or id==10144) end}
    C_Spell={GetSpellTexture=function(id) return id==10138 and 132796 or 133964 end}
    CreateFrame=function(kind,name,parent,template)
        local b=create(kind,name,parent,template)
        if template=="SecureActionButtonTemplate,SecureHandlerStateTemplate" then
            assert(not combat and parent==UIParent and not proxy)
            proxy=b
            b.attrs={}
            function b:SetAttribute(key,value) assert(not combat);self.attrs[key]=value end
        end
        return b
    end
    RegisterStateDriver=function(b,state,condition)
        assert(b==proxy and state=="combat" and condition=="[combat] fight; rest")
        assert(b.attrs["_onstate-combat"]:find("self:Hide()",1,true))
    end
    bags.mageFood={id=8075,spell=10144,tier=35}
    bags.mageWater={id=8077,spell=10138,tier=35}
    bags.meals=0
    refresh(); step(.5)
    local water,meal=row("water"),row("mageFood")
    for _,r in ipairs({water,meal}) do
        assert(not r.info:IsVisible() and not r.waypoint:IsVisible() and not r.data.action)
        assert(r.action:IsVisible() and r.action.tip=="Click to conjure" and r.action.actionTexture:IsVisible())
        function r.action:GetFrameStrata() return "MEDIUM" end
    end
    local b=water.action
    local top=panel.viewport.GetTop
    panel.viewport.GetTop=function() return b:GetTop()-1 end
    b:Fire("OnEnter");assert(not proxy,"clipped control must not arm")
    panel.viewport.GetTop=top
    known=false; b:Fire("OnEnter"); assert(not proxy)
    known=true; combat=true; b:Fire("OnEnter"); assert(not proxy)
    combat=false; b:Fire("OnEnter")
    assert(proxy and proxy:IsShown() and proxy.attrs.type1=="spell" and proxy.attrs.spell1==10138)
    assert(not proxy:GetScript("OnClick"),"casts belong to the secure template, not Lua")
    proxy:Fire("OnEnter");assert(GameTooltip:GetOwner()==proxy)
    proxy:Fire("OnUpdate",.01);assert(proxy:IsShown())
    proxy:Fire("OnLeave");assert(not proxy:IsShown() and not GameTooltip:IsShown())
    meal.action:Fire("OnEnter");assert(proxy:IsShown() and proxy.attrs.spell1==10144)
    meal.action:Hide();assert(not proxy:IsShown())
    b:Fire("OnEnter"); assert(proxy:IsShown())
    combat=true;proxy:Fire("OnUpdate",.01);proxy:Hide();combat=false
    b:Fire("OnEnter"); assert(proxy:IsShown())
    bags.drinks=5; refresh();step(.4)
    proxy:Fire("OnUpdate",.01); assert(not proxy:IsShown(),"completed row must disarm")
    if not drawer then assert(row("water").action.disabled and row("water").action.tip=="Target reached") end
    db.enabled.minMax,db.hideReady=true,true
    db.ranges.water={warn=2,goal=10}
    refresh();step(.4)
    assert(row("water").data.ok and row("water").action:IsVisible() and not row("water").action.disabled,
        "still offer a conjure top-up when ready rows are hidden")
    CreateFrame,RegisterStateDriver,C_SpellBook,C_Spell,InCombatLockdown=create,driver,book,spells,lock
end

conjuring(false)
conjuring(true)
minimap(true)
minimap(false)
packList()
-- Drive the stock menu API without performing inventory actions.
local function snoozing(drawer)
    setup(drawer)
    local oldMenu,oldTime,oldRest,oldTaxi,oldTimer=MenuUtil,time,IsResting,UnitOnTaxi,C_Timer
    time=function() return 10000 end
    IsResting=function() return true end
    UnitOnTaxi=function() return false end
    C_Timer={After=function() end}
    local choices,owner,title,scroll
    MenuUtil={}
    function MenuUtil.TraverseMenu(root,visit)
        for _,entry in ipairs(root.entries) do
            visit(entry)
            MenuUtil.TraverseMenu(entry,visit)
        end
    end
    function MenuUtil.CreateContextMenu(anchor,generate)
        choices,owner,title,scroll={},anchor,nil,nil
        local style=anchor.menuMixin
        local function menu(list)
            local m={entries={}}
            function m:AddInitializer(fn) self.paint=fn end
            function m:CreateTitle(t)
                title=t
                self.entries[#self.entries+1]=menu({})
            end
            function m:CreateButton(t,fn,data)
                local choice={label=t,press=function() fn(data) end,children={}}
                list[#list+1]=choice
                local entry=menu(choice.children)
                self.entries[#self.entries+1]=entry
                return entry
            end
            function m:SetScrollMode(n) scroll=n end
            return m
        end
        local root=menu(choices)
        generate(anchor,root)
        if panel.ui.contextMenu then
            assert(style and style.Generate and not anchor.menuMixin,"missing or leaked owner menu skin")
            MenuUtil.TraverseMenu(root,function(entry) assert(entry.paint,"unskinned menu entry") end)
        end
    end
    db.enabled.hide=false
    local function choose(key)
        local b=assert(row(key).iconButton,"need dedicated icon")
        assert(b:IsVisible() and b.tip:find("Right%-click"))
        choices=nil
        b:Click("RightButton")
        assert(owner==b and choices and not panel.settings:IsShown())
        assert(choices[1].label=="10 minutes" and choices[2].label=="This trip" and choices[3].label=="Until logout")
    end
    local first=assert(row("bank").iconButton,"missing menu target")
    first:Click()
    assert(panel.settings:IsShown() and row("bank").data.on)
    panel.settings:Hide()
    open(1); step(.4)
    local before=P.checklist(bags,db)
    choose("bank")
    assert(#choices==4 and title:find("Bank reagents",1,true))
    local menu=choices[4]
    assert(menu.label=="Keep an item" and menu.children[1].label:find("Copper Ore",1,true))
    local options=menu.children[1].children
    assert(options[1].label=="10 minutes" and options[2].label=="This trip"
        and options[3].label=="Until logout" and options[4].label=="Always ignore")
    options[2].press();step(.4)
    local held=drawer and panel.bar.progressButton or panel.progressButton
    assert(db.snoozes["keep:111"].mode=="trip" and held:IsVisible())
    if not drawer then
        assert(row("bank").detail:GetText()=="Snoozed items: 1")
        row("bank").iconButton:Click("RightButton")
        assert(choices[1].children[1].children[5].label=="Undo snooze")
    end
    held:Click()
    assert(#choices==1 and choices[1].label:find("Copper Ore",1,true))
    choices[1].press(); step(.4)
    assert(not db.snoozes["keep:111"])
    choose("bank")
    local oldItem=choices[4].children[1].children[4]
    bags.items[112]={count=1,name="Zinc",reagent=true}
    bags.items[111]=nil
    refresh();step(.4)
    oldItem.press()
    assert(not next(db.ignored),"an obsolete menu must not protect the new item")
    bags.items[111]={count=13,name="Copper Ore",reagent=true}
    refresh();step(.4)
    choose("bank")
    choices[4].children[1].children[4].press();step(.4)
    assert(db.ignored[111] and not db.ignored[112] and row("bank").data.actionItems=="1x Zinc")
    bags.items[111]=nil
    db.ignored[113]="Alabaster"
    open(2);nav("Town");row("ignored"):Click()
    assert(choices[1].label:find("Alabaster",1,true) and choices[2].label:find("Copper Ore",1,true))
    choices[2].press()
    assert(db.ignored[113] and not db.ignored[111])
    row("ignored"):Click()
    choices[1].press()
    assert(not next(db.ignored))
    panel.settings:Hide()
    bags.items[111],bags.items[112]={count=13,name="Copper Ore",reagent=true},nil
    open(1);step(.4)
    choose("bank")
    local stale=choices[2]
    choices[1].press()
    step(.4)
    local after=P.checklist(bags,db)
    assert(after.missing==before.missing-1 and after.total==before.total and db.enabled.bank~=false)
    assert(bags.items[111].count==13 and db.snoozes.bank.mode=="ten")
    stale.press();assert(db.snoozes.bank.mode=="ten","obsolete menu entry")
    local counter=drawer and panel.bar.progressButton or panel.progressButton
    assert(counter:IsVisible() and counter.tip)
    if drawer then
        absent("bank")
        panel:Hide()
        local bar=panel.bar
        bar:Fire("OnDragStart"); bar:ClearAllPoints()
        bar:SetPoint("RIGHT",UIParent,"RIGHT",0,0); bar:Fire("OnDragStop")
        assert(counter:IsVisible() and bar.side and counter:GetWidth()==bar:GetWidth())
        assert(counter:GetBottom()>bar:GetBottom() and counter:GetTop()<bar:GetTop())
    else
        local r=row("bank")
        assert(r.tick:IsShown() and r.tick:GetTextColor()>.95 and r.detail:GetText()=="Snoozed: 10 minutes")
        assert(not r.action:IsVisible() and not r.waypoint:IsVisible())
        choose("bank");assert(choices[4].label=="Undo snooze")
        choices[2].press();step(.4)
        assert(row("bank").data.snooze=="trip")
    end
    counter:Click()
    assert(owner==counter and title=="Undo snooze" and #choices==1 and choices[1].label:find("Bank reagents",1,true))
    choices[1].press();step(.4)
    assert(not counter:IsVisible() and not db.snoozes.bank and panel:IsShown()~=drawer)
    open(1);step(.4)
    db.enabled.taskIcons=false
    refresh()
    choose("water");choices[3].press();step(.4)
    assert(db.snoozes.water.mode=="logout")
    if not drawer then
        assert(row("water").icon:GetText()=="C" and row("water").icon:GetTextColor()>.95)
        choose("water");choices[4].press();step(.4)
        assert(not db.snoozes.water)
        choose("water");choices[3].press();step(.4)
    end
    bags.drinks=5;refresh();step(.4)
    assert(not db.snoozes.water and not counter:IsVisible())
    bags.drinks=0;refresh();step(.4)
    choose("water")
    local saved=choices[1]
    bags.drinks=5;refresh();step(.4)
    saved.press()
    assert(not db.snoozes.water,"old menu cannot snooze a satisfied check")
    bags.drinks=0;refresh();step(.4)
    choose("water")
    saved=choices[1]
    bags.drinks=5;refresh();step(.4)
    bags.drinks=0;refresh();step(.4)
    saved.press()
    assert(not db.snoozes.water,"old menu cannot snooze a new shortage")
    choose("water");choices[2].press();step(.4)
    choose("bank");choices[1].press();step(.4)
    counter:Click()
    assert(#choices==2 and scroll==300)
    for _,choice in ipairs(choices) do
        if choice.label:find("Bank reagents",1,true) then choice.press();break end
    end
    step(.4)
    assert(db.snoozes.water and not db.snoozes.bank and counter:IsVisible())
    if not drawer then
        panel:SetTheme("parchment")
        refresh()
        local mark=row("water")
        assert(mark.icon:GetTextColor()<.6 and mark.value:GetTextColor()<.6,"gold must contrast with light paper")
    end
    MenuUtil,time,IsResting,UnitOnTaxi,C_Timer=oldMenu,oldTime,oldRest,oldTaxi,oldTimer
end
snoozing(false)
snoozing(true)

settings(false)
settings(true)
drawerEditing()
settingsMotion()
sideDrawer()
taskIcons()
scrolling()
scaling()
for _,drawer in ipairs({false,true}) do
    textureBorders(drawer)
    talentBuilds(drawer)
    scopedSettings(drawer)
    themes(drawer)
    merchant(drawer)
    shopping(drawer)
    leftoverAmmo(drawer)
    gearSale(drawer)
    docking(drawer)
    departure(drawer,"Alliance")
    departure(drawer,"Horde")
end
savedDrawer()
print("PASS: panel, drawer, docking, scrolling, editor, localization, search, takeoff and minimap")
