local _, P = ...
local media = "Interface\\AddOns\\SwicPreflight\\Media\\"
local L, UI = P.L, SwicUI

-- Native textures come from the player's client. Item art follows the
-- actual tier, independent of the UI locale or any auction listings.
local taskIcons = {
    repair="Trade_BlackSmithing", bank="INV_Box_01", junk="INV_Misc_Coin_01",
    space="INV_Misc_Bag_10", disenchant="INV_Misc_Gem_Amethyst_01",
    food="INV_Misc_Food_14", foodSlots="INV_Misc_Food_15",
    camping="Spell_Fire_Fire", kits="Spell_Fire_Fire",
    ammo="INV_Misc_Ammo_Arrow_01", wrongAmmo="INV_Misc_Ammo_Bullet_02",
    water="INV_Drink_07", Tools="INV_Misc_EngGizmos_15",
}
local function taskPicture(row)
    local id = row.iconItem or row.id or (row.vendorItems and row.vendorItems[1])
    local file = id and C_Item.GetItemIconByID and C_Item.GetItemIconByID(id)
    if file and file~=0 then return file end
    if row.key=="ammo" or row.key=="wrongAmmo" then
        return "Interface\\Icons\\"..taskIcons[id==2512 and "ammo" or "wrongAmmo"]
    end
    local path = taskIcons[row.key] or taskIcons[row.section] or
        (not row.key and "INV_Misc_PocketWatch_01" or "INV_Misc_Bag_08")
    return "Interface\\Icons\\"..path
end

-- Names are player-entered text, not WoW markup or stable identifiers.
local function talentOptions(builds, selected)
    local note = L("Only affects this checklist. Your active talents stay unchanged.")
    local auto = {talent=true, label=L("Automatic"), on=true, tip=note}
    local options, counts = {auto}, {}
    for i,build in ipairs(builds) do
        local name = (build.name or ""):gsub("%c"," "):match("^%s*(.-)%s*$")
        if name=="" then name = L("Build %d",i) end
        counts[name] = (counts[name] or 0)+1
        local on = build.id==selected
        if on then auto.on = false end
        options[i+1] = {talent=true, buildID=build.id, on=on, label=L("Talent build"),
            setting=name:gsub("|","||"), search=name}
    end
    for i,build in ipairs(builds) do
        local row = options[i+1]
        local name = row.setting
        if counts[row.search]>1 then
            row.value = "#"..build.id
            name = name.." "..row.value
        end
        row.tip = name.."\n"..note
        if build.active then auto.detail, auto.tip = name, row.tip end
    end
    return options
end

-- Keep the artwork catalog and its preview numbering stable. Sort only
-- the picker, never the localized display strings or the shared registry.
local function themeOptions(chosen, follow, classTheme)
    local general, special = {}, {}
    for _,theme in ipairs(UI.themes) do
        local row = {theme=theme, label=L(theme.name), search=theme.name,
            on=not (classTheme and follow) and chosen==theme.id}
        if theme.id:match("^[A-Z]+$") or theme.id=="alliance" or theme.id=="horde" then
            special[theme.id] = row
        else
            general[#general+1] = row
        end
    end
    general[#general+1] = special.alliance
    general[#general+1] = special.horde
    if classTheme then
        general[#general+1] = {theme=classTheme, classTheme=true, label=L("Match my class"),
            on=follow, search=L(classTheme.name)}
    end
    for _,token in ipairs({"DRUID","HUNTER","MAGE","PALADIN","PRIEST","ROGUE","SHAMAN","WARLOCK","WARRIOR"}) do
        general[#general+1] = special[token]
    end
    return general
end

function P.panel(db, refresh, open)
    local colors, classTheme
    -- Use the locale-independent class token. An older SwicUI still works
    -- without a selector while an addon manager is updating the two addons.
    if UI.themes and UnitClass then
        local _, class = UnitClass("player")
        for _,theme in ipairs(UI.themes) do
            if theme.id == class then classTheme = theme; break end
        end
        if classTheme and db.classTheme then db.theme = classTheme.id end
    end
    local tab, model, drawer = 1, nil, db.enabled.drawer ~= false
    local jump, jumpGroup, reminderFolds, armed
    local deleting, automatic, reveal, confirming
    local f, draw, selectTab, submit, clear, showMinimap, link, quantity, hint
    local function toggle(row)
        automatic = false
        db.enabled[row.preference or row.key] = not row.on
        if row.key == "drawer" then
            drawer = db.enabled.drawer
            f:SetDrawer(drawer)
        end
        if row.key == "minimap" then showMinimap(db.enabled.minimap) end
        clear()
        refresh()
    end
    local function remove(row)
        if deleting ~= row.id then
            deleting = row.id
            draw()
            return
        end
        for i, id in ipairs(db.pack) do
            if id == row.id then table.remove(db.pack,i); break end
        end
        db.enabled[row.key], db.targets[row.key] = nil, nil
        clear()
        refresh()
    end
    local function click(row)
        if row.talent then
            db.talentBuild = row.buildID
            clear()
            refresh()
        elseif row.theme then
            clear()
            db.classTheme = row.classTheme
            f:SetTheme(row.theme.id)
        elseif row.language then
            db.language = row.code
            P.setLanguage(db.language)
            db.collapsed.Language = true
            f:ResetScroll()
            clear()
            refresh()
        elseif tab == 1 then
            if row.key then
                selectTab(row.section == "Pack" and 3 or 2, row.key)
                if row.goal then f.inline:Begin(row,row.profession or row.section) end
            end
        else toggle(row) end
    end
    local function actionClick(row)
        if tab~=1 then return end
        local action = row.action
        if not action then return end
        if action.disabled or action.used or action.session~=P.interaction then return end
        if db.enabled.confirmActions and confirming~=row then
            confirming=row
            draw()
            return
        end
        confirming=nil
        if not P.execute(row,db,action) then
            print("Preflight: "..L("Action unavailable"))
        elseif action.offer then
            C_Timer.After(3,refresh)
        end
        refresh()
    end
    local function describe(row)
        if row.talent then
            return {icon=row.on and "C" or "", name=row.setting, detail=row.detail,
                value=row.value or "", wide=not row.value}
        elseif row.theme then
            return {icon=row.on and "C" or "", value="", swatch=row.theme.colors,
                detail=row.classTheme and L(row.theme.name), wide=true}
        elseif row.language then
            return {icon=row.on and "C" or "0", value="", detail=row.code or P.locale,
                muted=not row.on, wide=true}
        end
        if tab == 1 then
            local sub = not row.ok and row.hint or (row.id and row.section ~= "Pack" and row.tip)
            local info, waypoint, disabled = P.shoppingTips(row)
            local action = row.action
            local icon,tip,inactive
            if action then
                icon,tip,inactive = action.icon,action.tip,action.disabled
                if confirming==row then
                    icon,sub = "confirm",L("Click again to confirm")
                    tip = sub.."\n"..tip
                end
            end
            return {infoTip=info, waypointTip=waypoint, waypointDisabled=disabled,
                texture=db.enabled.taskIcons~=false and taskPicture(row) or nil, complete=row.ok,
                actionIcon=icon, actionTip=tip, actionDisabled=inactive,
                icon=row.ok and "C" or "A", color=row.ok and colors.mint or colors.amber, value=row.saleTotal and row.saleTotal>0 and C_CurrencyInfo.GetCoinTextureString(row.saleTotal) or row.value,
                detail=sub, detailWidth=row.key == "camping" and 226 or nil}
        end
        local sub = row.detail or (row.setting and row.label) or (row.id and row.tip)
        local confirm = deleting ~= nil and deleting == row.id
        if row.section == "Pack" then
            sub = L("In bags: %d",row.carried) .. (row.on and "" or "  /  " .. L("Paused"))
            if confirm then sub = L("Click again to remove") end
        end
        local amount = row.goal and ((row.ceiling and "≤ " or "")..row.goal..(row.max == 100 and "%" or ""))
        return {name=row.setting, detail=sub, amount=amount, muted=not row.on, wide=not row.goal,
            editTip=L("Change the target amount."), removable=tab == 3, confirm=confirm,
            removeTip=L("Remove from the pack list. Click twice to confirm.")}
    end
    local opts = {
        id="SwicPreflight", title="Preflight - Always ready", brand="P R E F L I G H T", background=media.."Horizon",
        drawerBackground=media.."DrawerHorizon", sideDrawers=true,
        icon=media.."Compass", minimapTip="Left-click: checklist. Right-click: settings.",
        closeTip="Close until the next departure. Open again with /pflight.",
        tabs={"Checklist","Settings","Pack list"}, translate=L,
        open=open, click=click, describe=describe, remove=remove, waypoint=P.navigate, action=actionClick,
        select=function(i) selectTab(i) end,
        redraw=function() draw() end,
        invalidAmount=function(max) return L("Enter a target from 1 to %d.",max) end,
        commitAmount=function(row,n)
            deleting = nil
            local key = row.preference or row.key
            db.enabled[key], db.targets[row.targetKey or key] = true, n
            refresh()
        end,
        cancel=function() clear() end,
        hidden=function()
            automatic, armed = false, false
            if drawer and model then f:SetProgress(model,false) end
            clear()
        end,
    }
    f = UI.new(opts,db)
    colors = f.theme and f.theme.colors or UI.colors
    local metrics = f.theme and f.theme.metrics or {width=UI.width, padding=16, footerHeight=38, formHeight=66}
    showMinimap = f.ui.minimap(db,open)
    local form = UI.editor(f,
        function() submit() end,
        function() clear(); draw() end)
    link, quantity, hint = form.link, form.quantity, form.hint
    link:SetScript("OnEditFocusGained",f.inline.Cancel)
    quantity:SetScript("OnEditFocusGained",f.inline.Cancel)
    local foot = f.foot
    local button, label = f.ui.button, f.ui.label
    local function missingOnly()
        if tab ~= 1 then return false end
        if drawer then return model.missing > 0 end
        return automatic or (db.hideReady and not reveal)
    end
    local filter = button(foot,6,3,metrics.width-74,metrics.footerHeight-6,function()
        db.hideReady = not missingOnly()
        automatic, reveal = false, false
        f:ResetScroll()
        refresh()
    end)
    local inset, width = metrics.padding, metrics.width-2*metrics.padding
    local footerSize = f.theme and "footer" or 12
    local filterText = label(filter,inset-6,0,width-68+inset,metrics.footerHeight-6,footerSize,colors.gold)
    local footer = label(foot,inset,0,width,metrics.footerHeight,footerSize,colors.dim)
    clear = function()
        f.inline:Cancel()
        deleting,confirming = nil,nil
        quantity:ClearFocus()
        link:ClearFocus()
        link:SetText("")
        quantity:SetText("1")
        hint:SetTextColor(unpack(colors.dim))
        hint:SetText(L("Link or ID, e.g. 2x 279950   •   Enter to add"))
    end

    draw = function(shrinking)
        local transition = f:Restore()
        if transition and f.bar.side then shrinking = false end
        local compact = drawer and tab == 1
        if tab==1 then
            for _,row in ipairs(model[1]) do
                if row~=confirming then
                    row.action=P.action(row,db)
                    if row.action then row.action.session=P.interaction end
                end
            end
        end
        local groups = P.sections(model[tab], tab == 2, missingOnly())
        if tab == 2 then
            local options = {{language=true, label=L("Automatic"), on=not db.language}}
            for _,lang in ipairs(P.languages) do
                options[#options+1] = {language=true, label=lang[2], code=lang[1], on=db.language==lang[1]}
            end
            table.insert(groups,1,{key="Language", name="Language", rows=options})
            if model.builds and #model.builds>1 then
                table.insert(groups,2,{key="TalentBuild", name="Talent build",
                    rows=talentOptions(model.builds,db.talentBuild)})
            end
            if f.SetTheme and UI.themes then
                local themes = themeOptions(f.theme.id,db.classTheme,classTheme)
                table.insert(groups,2,{key="Theme", name="Theme", rows=themes})
            end
        end
        local n = model.missing
        local text = model.total == 0 and L("No active checks") or n == 0 and L("Cleared for departure")
            or L("Remaining: %d",n)
        local start = f:Layout(tab,compact,text)
        start = f:LayoutSearch(start,tab == 2)
        local showForm = tab == 3
        form:SetShown(showForm)
        if showForm then
            form:Layout(start,false)
            start = start+metrics.formHeight
        end
        filter:SetShown(tab == 1)
        filterText:SetText(missingOnly() and L("Show completed") or L("Hide completed"))
        footer:SetShown(tab == 3)
        footer:SetText(L("Saved for this character"))
        local empty = L(tab == 2 and "No matching settings" or tab == 3 and "Add your first item above" or
            (model.total == 0 and "Turn on a check to get started" or "Cleared for departure"))
        local folds = db.collapsed
        if tab == 1 then folds = automatic and reminderFolds or db.checklistCollapsed end
        f:Render(groups,{compact=compact, wholeRows=tab==1, shrinking=shrinking, start=start, folds=folds,
            flat=tab == 3, empty=empty, jump=jump, jumpGroup=jumpGroup})
        if transition and not shrinking then f:Reveal(transition) end
        jump, jumpGroup = nil, nil
    end

    selectTab = function(index, key, auto)
        local from
        if drawer and f.Reveal then
            if f:IsShown() then
                if tab~=index or f:IsClosing() or f:IsDeparting() then from=f:GetHeight() end
            elseif index~=1 then from=0 end
        end
        local interrupted = f:Restore()
        if interrupted and f.bar.side and interrupted.from==0 then from=interrupted end
        from = from or interrupted
        f:ResetSearch()
        automatic = auto
        db.collapsed.Language = true
        db.collapsed.Theme = true
        db.collapsed.TalentBuild = true
        reveal = index == 1 and model.missing == 0
        if auto then reminderFolds = {} end
        clear()
        tab, jump = index, key
        f:ResetScroll()
        if key and tab == 2 then
            for _,row in ipairs(model[tab]) do
                if row.key == key then
                    jumpGroup = row.profession or row.section
                    if row.profession then
                        db.collapsed.Tradeskill = false
                        db.collapsed[row.profession] = false
                    else
                        db.collapsed[row.section] = false
                    end
                    break
                end
            end
        end
        draw()
        if from then f:Reveal(from) end
    end
    submit = function()
        local id, result = P.parse(link:GetText(),quantity:GetText())
        if not id then
            hint:SetTextColor(unpack(colors.amber))
            hint:SetText(result)
            return
        end
        local key = "p"..id
        for i, other in ipairs(db.pack) do
            if id == other then table.remove(db.pack,i); break end
        end
        table.insert(db.pack,1,id)
        f:ResetScroll()
        db.enabled[key], db.targets[key] = true, result
        clear()
        refresh()
    end
    function f:Display(newModel, index, auto)
        local previous = model
        model = newModel
        if previous and previous.buildID~=model.buildID then self.inline:Cancel() end
        confirming = nil
        self:SetProgress(model,index or (self:IsShown() and not self:IsClosing()))
        if not index and (not self:IsShown() or self:IsClosing()) then return end
        -- Opening takes a fresh baseline. A cold item cache is neither a
        -- shortage nor a clearance and must not re-arm a completed list.
        local complete = model.total > 0 and model.missing == 0
        if not complete and not model.loading then reveal = false end
        local launch = not index and tab == 1 and armed and complete and db.enabled.hide ~= false
        if index or not model.loading then armed = not model.loading and model.missing > 0 end
        if index then
            local expand = drawer and index == 1 and not self:IsShown()
            selectTab(index, nil, auto)
            self:Show()
            if expand then self:Slide(0,self:GetHeight()) end
        elseif self:IsDeparting() and (complete or model.loading) then
            return
        elseif launch then
            self:Animate(P.takeoffCard,L("Cleared for takeoff"),2.65)
        else
            draw(drawer and tab == 1 and previous and not previous.loading and not model.loading
                and model.missing > 0 and model.missing < previous.missing)
        end
    end
    return f
end
