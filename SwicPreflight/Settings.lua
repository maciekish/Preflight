local _, P = ...
local media = "Interface\\AddOns\\SwicPreflight\\Media\\"
local L, UI = P.L, SwicUI

local sounds = {classic="Classic", soft="Soft", harp="Harp", crystal="Crystal", forge="Forge"}
local soundHandle
local function selectedSound(db)
    return (db.reminderSound == "off" or sounds[db.reminderSound]) and db.reminderSound or "classic"
end

function P.playReminder(db)
    if soundHandle then StopSound(soundHandle); soundHandle = nil end
    local clip = sounds[selectedSound(db)]
    if clip then
        local played, handle = PlaySoundFile(media..clip..".ogg", "SFX")
        if played then soundHandle = handle end
    end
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
    local sections = {}
    local index = {}
    for _,theme in ipairs(UI.themes) do index[theme.id] = theme end
    local function section(name, ids)
        local rows = {}
        for _,id in ipairs(ids) do
            local auto = id=="auto"
            local theme = auto and classTheme or index[id]
            if theme then
                local variant = UI.variants and UI.variants[theme.id]
                local match = auto == not not (classTheme and follow)
                local variantOn = match and variant and chosen==variant.id
                rows[#rows+1] = {theme=theme, variant=variant, variantOn=variantOn,
                    label=L(auto and "Match my class" or theme.name),
                    classTheme=auto or nil, search=theme.name.." "..L(theme.name),
                    on=match and (chosen==theme.id or variantOn)}
            end
        end
        if #rows>0 then
            sections[#sections+1]={name=name,key="Theme:"..name,rows=rows}
        end
    end
    section("General",{"default","citadel","ember","parchment"})
    section("Faction",{"alliance","horde"})
    section("Class",{"auto","DRUID","HUNTER","MAGE","PALADIN","PRIEST","ROGUE","SHAMAN","WARLOCK","WARRIOR"})
    section("Festive",{"winter"})
    return sections
end

function P.settingsWindow(db,refresh,host,showMinimap,classTheme)
    local model, f, draw, selectPage, submit, clear, link, quantity, hint, sync
    local selected, deleting, jump, jumpGroup = "Display"
    local packHint = "Link or ID, e.g. 2x 279950   •   Enter to add"
    local function applyLanguage(code,initial)
        if initial and db.language==code then return end
        local showHint = hint and hint:GetText()==L(packHint)
        db.language = code
        P.setLanguage(code)
        if showHint then hint:SetText(L(packHint)) end
        if not initial then refresh() end
    end
    local pickLanguage = UI.bindLanguage and UI.bindLanguage("SwicPreflight",db.language,applyLanguage) or applyLanguage
    local function toggle(row)
        db.enabled[row.preference or row.key] = not row.on
        if row.key == "drawer" then host:SetDrawer(db.enabled.drawer) end
        if row.key == "minimap" then showMinimap(db.enabled.minimap) end
        clear()
        refresh(row.key)
    end
    local function remove(row)
        if row.rangeKey and row.section~="Pack" then
            db.ranges[row.rangeKey] = nil
            clear()
            refresh()
            return
        end
        if row.key=="space" or row.key=="foodSlots" then
            db.targets[row.key] = nil
            clear()
            refresh()
            return
        end
        if deleting ~= row.id then
            deleting = row.id
            draw()
            return
        end
        for i, id in ipairs(db.pack) do
            if id == row.id then table.remove(db.pack,i); break end
        end
        db.enabled[row.key], db.targets[row.key], db.ranges[row.key] = nil, nil, nil
        clear()
        refresh()
    end
    local function click(row,group,artistic)
        if row.threshold then
            f.inline:Begin(row,group)
        elseif row.key=="ignored" then
            local contextMenu = f.ui.contextMenu or MenuUtil.CreateContextMenu
            contextMenu(f,function(_,menu)
                menu:CreateTitle(L("Ignored items"))
                menu:SetScrollMode(300)
                local ids = {}
                for id in pairs(db.ignored) do ids[#ids+1] = id end
                table.sort(ids,function(a,b) return db.ignored[a]<db.ignored[b] end)
                for _,id in ipairs(ids) do
                    menu:CreateButton(db.ignored[id].." (#"..id..")",function(key)
                        db.ignored[key] = nil
                        refresh()
                    end,id)
                end
            end)
        elseif row.talent then
            db.talentBuild = row.buildID
            clear()
            refresh()
        elseif row.key=="themeSync" then
            clear()
            sync:Toggle()
        elseif row.theme then
            clear()
            local theme = artistic and row.variant or row.theme
            if sync then return sync:Pick(theme.id,row.classTheme) end
            db.classTheme = row.classTheme
            host:SetTheme(theme.id)
            f:SetTheme(theme.id)
        elseif row.sound then
            db.reminderSound = row.code
            P.playReminder(db)
            clear()
            refresh()
        elseif row.language then
            f:ResetScroll()
            pickLanguage(row.code)
            clear()
        else toggle(row) end
    end
    local function describe(row)
        if row.threshold then
            return {icon="",name=row.label,detail=row.detail,amount=tostring(row.goal),editTip=row.tip}
        elseif row.key=="ignored" then
            return {icon="",detail=row.detail,value="",wide=true}
        elseif row.talent then
            return {icon=row.on and "C" or "", name=row.setting, detail=row.detail,
                value=row.value or "", wide=not row.value}
        elseif row.theme then
            return {icon=row.on and "C" or "", value="", preview=row.theme, variant=row.variant,
                detail=row.classTheme and L(row.theme.name), wide=true}
        elseif row.sound then
            return {icon=row.on and "C" or "0", value="", muted=not row.on, wide=true}
        elseif row.language then
            return {icon=row.on and "C" or "0", value="", detail=row.code or P.locale,
                muted=not row.on, wide=true}
        end
        local sub = row.detail or (row.setting and row.label) or (row.id and row.tip)
        local confirm = deleting ~= nil and deleting == row.id
        if row.section == "Pack" then
            sub = L("In bags: %d",row.carried) .. (row.on and "" or "  /  " .. L("Paused"))
            if confirm then sub = L("Click again to remove") end
        end
        local reset = (row.key=="space" or row.key=="foodSlots") and db.targets[row.key]~=nil
        if row.rangeKey then
            reset = row.section~="Pack" and db.ranges[row.rangeKey]~=nil
            if not confirm then
                sub = L(row.ceiling and "Reduce to" or row.key=="space" and "Free up to" or "Refill to")
                if row.section=="Pack" then sub = sub.." · "..L("In bags: %d",row.carried) end
            end
        end
        local amount = row.goal and ((row.ceiling and not row.rangeKey and "≤ " or "")..row.goal..(row.max == 100 and "%" or ""))
        return {name=row.setting, detail=sub, amount=amount, muted=not row.on, wide=not row.goal,
            editTip=L("Change the target amount."), removable=reset or row.section=="Pack", confirm=confirm,
            removeTip=reset and L("Restore the default limit.") or L("Remove from the pack list. Click twice to confirm.")}
    end
    local placement = db.settingsPosition or {anchor="CENTER",x=0,y=0}
    db.settingsPosition = placement
    placement.enabled, placement.scalePercent, placement.theme = {drawer=false},db.scalePercent,db.theme
    local opts = {
        id="SwicPreflightSettings", title="Preflight - Always ready", brand="P R E F L I G H T",
        background=media.."Horizon", drawerBackground=media.."DrawerHorizon",
        tabs={"Checklist","Settings","Pack list"}, translate=L,
        open=function() selectPage("Display") end,
        select=function(i)
            if i==1 then f:Hide() else selectPage(i==3 and "Pack" or "Display") end
        end,
        sidebar=function(key) selectPage(key) end,
        scaleChanged=function(n) db.scalePercent=n; host:Resize() end,
        click=click, describe=describe, remove=remove,
        redraw=function() draw() end,
        invalidAmount=function(max) return L("Enter a target from 1 to %d.",max) end,
        commitAmount=function(row,n)
            deleting = nil
            local main = row.threshold or row
            local key = main.preference or main.key
            db.enabled[key] = true
            if main.rangeKey then
                local pair = db.ranges[main.rangeKey]
                if not pair then
                    -- Keep inherited quantities when editing one field of a
                    -- build. Automatic goals (such as quiver size) stay live.
                    pair = {}
                    if main.preference and db.ranges[main.key] then pair.goal = main.goal end
                end
                if row.threshold then
                    pair.warn = n
                else
                    pair.goal = n
                    local clamp = main.ceiling and math.max or math.min
                    pair.warn = clamp(main.warn,n)
                end
                db.ranges[main.rangeKey] = pair
            else
                db.targets[row.targetKey or key] = n
            end
            refresh()
        end,
        cancel=function() clear() end,
    }
    local clicks = 0
    opts.hidden = function() clicks=0; clear() end
    f = UI.new(opts,placement)
    local colors = f.theme and f.theme.colors or UI.colors
    local metrics = f.theme and f.theme.metrics or {formHeight=66}
    local form = UI.editor(f,
        function() submit() end,
        function() clear(); draw() end)
    link, quantity, hint = form.link, form.quantity, form.hint
    link:SetScript("OnEditFocusGained",f.inline.Cancel)
    quantity:SetScript("OnEditFocusGained",f.inline.Cancel)
    local ui = f.ui
    if f.Navigation then
        local version = C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata("SwicPreflight","Version")
        local width, height = metrics.sidebarWidth-1,metrics.footerHeight
        local popup = ui.place(CreateFrame("Frame",nil,f),metrics.sidebarWidth+metrics.padding,
            metrics.settingsHeader+metrics.padding,metrics.width-2*metrics.padding,metrics.searchHeight)
        popup:SetFrameLevel(f:GetFrameLevel()+30)
        popup:Hide()
        ui.fill(popup,0,0,popup:GetWidth(),popup:GetHeight(),colors.field)
        ui.fill(popup,0,0,metrics.progress,popup:GetHeight(),colors.mint,"ARTWORK")
        ui.label(popup,0,0,popup:GetWidth(),popup:GetHeight(),"name",colors.mint,"CENTER","You are now a pilot!")
        local function dismiss()
            popup:SetScript("OnUpdate",nil)
            popup:Hide()
        end
        f:HookScript("OnHide",dismiss)
        local info = ui.button(f.body,-width-1,metrics.settingsHeight-height,width,height,function()
            if db.pilot or not UI.instrumentTheme then return end
            clicks = clicks+1
            if clicks~=5 then return end
            db.pilot = true
            draw()
            popup:SetAlpha(1)
            popup:Show()
            local t=0
            popup:SetScript("OnUpdate",function(_,dt)
                t = t+dt
                if t>=2.6 then dismiss() else popup:SetAlpha(UI.ramp((2.6-t)/.3)) end
            end)
        end)
        ui.fill(info,0,0,width,1,colors.edge)
        ui.label(info,metrics.padding,0,width-2*metrics.padding,height,"footer",colors.dim,"LEFT","v"..(version or UI.version))
    end
    clear = function()
        f.inline:Cancel()
        deleting = nil
        quantity:ClearFocus()
        link:ClearFocus()
        link:SetText("")
        quantity:SetText("1")
        hint:SetTextColor(unpack(colors.dim))
        hint:SetText(L(packHint))
    end

    -- Add controls only in Settings, never a second checklist task.
    local function editable(rows)
        if not db.enabled.minMax then return rows end
        local list = {}
        for _,row in ipairs(rows) do
            if row.key~="loose" then list[#list+1] = row end
            if row.rangeKey and row.on then
                local name = L(row.ceiling and "Warn above" or "Warn below")
                local detail = row.setting or row.label
                local tip = L(row.ceiling and "Limit: %d · Target: %d" or "Minimum: %d · Target: %d",row.warn,row.goal)
                local control = {key="warn:"..row.key,label=name,detail=detail,section=row.section,
                    profession=row.profession,also=row.also,threshold=row,goal=row.warn,on=true,tip=tip,
                    search=detail.." "..name.." "..(row.search or ""),targetKey="warn:"..row.rangeKey}
                if not row.ceiling then control.max = row.goal end
                list[#list+1] = control
            end
        end
        return list
    end
    local function categories()
        local groups = P.sections(editable(model[2]),true)
        if host.ClaimDrawer then
            for _,group in ipairs(groups) do
                if group.key=="Display" then
                    table.insert(group.rows,2,{key="expandOnHover",label=L("Expand on hover"),
                        tip=L("Point at the bar to open the checklist until you move away."),
                        on=db.enabled.expandOnHover~=false})
                    break
                end
            end
        end
        if model.builds and #model.builds>1 then
            groups[#groups+1] = {key="TalentBuild", name="Talent build", rows=talentOptions(model.builds,db.talentBuild)}
        end
        if UI.themes and host.theme then
            local follow = db.classTheme
            if sync then follow=sync.follow end
            local themes = themeOptions(host.theme.id,follow,classTheme)
            if sync then table.insert(themes[1].rows,1,sync:Row()) end
            if db.pilot and UI.instrumentTheme then
                local theme = UI.instrumentTheme
                local general = themes[1].rows
                general[#general+1] = {theme=theme,label=theme.name,on=host.theme.id==theme.id}
            end
            groups[#groups+1] = {key="Theme",name="Theme",children=themes,divider=true}
        end
        local languages = {{language=true, label=L("Automatic"), on=not db.language}}
        for _,lang in ipairs(P.languages) do
            languages[#languages+1] = {language=true,label=lang[2],code=lang[1],on=db.language==lang[1]}
        end
        groups[#groups+1] = {key="Language",name="Language",rows=languages}
        local sound = selectedSound(db)
        local options = {}
        for _,option in ipairs({{"classic","Classic cabin"},{"soft","Soft double"},
                {"harp","Hearth harp"},{"crystal","Arcane crystal"},
                {"forge","Dwarven forge"},{"off","Off"}}) do
            options[#options+1] = {sound=true, code=option[1], label=L(option[2]), on=sound==option[1]}
        end
        groups[#groups+1] = {key="Sound",name="Sound",rows=options}
        return groups
    end
    draw = function()
        local groups = categories()
        local pack = selected=="Pack"
        local start = f:Layout(pack and 3 or 2,false,L("Settings"))
        local query
        start,query = f:LayoutSearch(start,not pack)
        local flat = pack
        form:SetShown(pack)
        if f.Navigation then
            local chosen
            for _,g in ipairs(groups) do if selected==g.key then chosen=g end end
            chosen = chosen or groups[1]
            if not pack then selected = chosen.key end
            local menu = {}
            for i,g in ipairs(groups) do menu[i]=g end
            menu[#menu+1] = {key="Pack",name="Pack list",divider=true}
            local height = metrics.padding/2 + #menu*metrics.navHeight
            for _,item in ipairs(menu) do if item.divider then height=height+metrics.padding end end
            local available = metrics.settingsHeight-metrics.settingsHeader-metrics.progress-metrics.footerHeight
            if height>available then
                for i,item in ipairs(menu) do
                    if item.divider then menu[i]={key=item.key,name=item.name} end
                end
            end
            f:Navigation(menu,query=="" and selected or nil)
            if not pack and query=="" then
                groups = chosen.key=="Theme" and chosen.children or {chosen}
                flat = not chosen.children
            end
        end
        if pack then
            groups = P.sections(editable(model[3]),false)
            form:Layout(start,false)
            start = start+metrics.formHeight
        end
        f:Render(groups,{start=start,folds=db.collapsed,flat=flat,jump=jump,jumpGroup=jumpGroup,
            empty=L(pack and "Add your first item above" or "No matching settings")})
        jump,jumpGroup = nil,nil
    end
    selectPage = function(key,row)
        f:ResetSearch()
        f:ResetScroll()
        clear()
        selected = key
        if row then
            jump,jumpGroup = row.key,row.profession or row.section
            if row.profession then
                db.collapsed.Tradeskill = false
                db.collapsed[row.profession] = false
            end
            db.collapsed[row.section] = false
        end
        f:Show()
        draw()
        if row and row.goal then f.inline:Begin(row,row.profession or row.section) end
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
        if db.enabled.minMax and db.targets[key] then
            local pair = db.ranges[key] or {}
            db.ranges[key] = {goal=result,warn=math.min(result,pair.warn or pair.goal or db.targets[key])}
        else
            db.targets[key] = result
        end
        db.enabled[key] = true
        clear()
        refresh()
    end
    function f:Update(current,index,row)
        if model and model.buildID~=current.buildID then self.inline:Cancel() end
        model = current
        if row then
            selectPage(row.profession and "Tradeskill" or row.section,row)
        elseif index==3 then selectPage("Pack")
        elseif index==2 and not self:IsShown() then selectPage("Display")
        elseif self:IsShown() then draw() end
    end
    if UI.bindThemes then sync=UI.bindThemes(host,f,db,classTheme and classTheme.id) end
    return f
end
