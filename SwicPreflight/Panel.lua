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
-- Keep manual completion distinct even on green and light themes.
local snoozeTick = {1,.82,.27}
local durations = {ten="10 minutes", trip="This trip", logout="Until logout"}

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

-- Keep the secure button independent of the animated checklist. Anchoring
-- a protected frame to a pooled row would protect its ancestors in combat.
-- Arm a single, short-lived hit target only while hovering a cast icon.
local function conjureBinder(viewport)
    local cast, source
    local function disarm()
        if not InCombatLockdown() then cast:Hide() end
    end
    local function arm(button)
        local row=button:GetParent().data
        if InCombatLockdown() or not row or not row.conjure or (row.ok and not row.topUp) or button.disabled
            or not button:IsVisible() or not C_SpellBook.IsSpellKnown(row.conjure) then return end
        local top,bottom=button:GetTop(),button:GetBottom()
        if not top or not bottom or top>(viewport:GetTop() or 0)
            or bottom<(viewport:GetBottom() or top) then return end
        if not cast then
            cast=CreateFrame("Button",nil,UIParent,"SecureActionButtonTemplate,SecureHandlerStateTemplate")
            cast:Hide()
            cast:RegisterForClicks("AnyUp","AnyDown")
            cast:SetAttribute("type1","spell")
            cast:SetAttribute("_onstate-combat",[[if newstate=="fight" then self:Hide() end]])
            RegisterStateDriver(cast,"combat","[combat] fight; rest")
            cast:SetScript("OnLeave",disarm)
            cast:SetScript("OnHide",function(self)
                source=nil
                if GameTooltip:GetOwner()==self then GameTooltip:Hide() end
            end)
            cast:SetScript("OnEnter",function(self)
                GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
                GameTooltip:SetText(source.title)
                GameTooltip:AddLine(source.tip)
                GameTooltip:Show()
            end)
            cast:SetScript("OnUpdate",function(self)
                if InCombatLockdown() then return end
                if not source or not source:IsVisible() or source.disabled
                    or source:GetParent().data~=self.boundRow
                    or source:GetLeft()~=self.x or source:GetBottom()~=self.y
                    or source:GetEffectiveScale()~=self.sizeScale then disarm() end
            end)
        end
        local x,y=button:GetLeft(),button:GetBottom()
        if not x or not y then return end
        local scale=button:GetEffectiveScale()
        local ratio=scale/UIParent:GetEffectiveScale()
        source=button
        cast.boundRow,cast.x,cast.y,cast.sizeScale=row,x,y,scale
        cast:SetAttribute("spell1",row.conjure)
        cast:SetFrameStrata(button:GetFrameStrata())
        cast:SetFrameLevel(button:GetFrameLevel()+1)
        cast:ClearAllPoints()
        cast:SetPoint("BOTTOMLEFT",UIParent,"BOTTOMLEFT",x*ratio,y*ratio)
        cast:SetSize(button:GetWidth()*ratio,button:GetHeight()*ratio)
        cast:Show()
    end
    return function(button,row)
        if not row.conjure or button.castHook then return end
        button.castHook=true
        button:HookScript("OnEnter",arm)
        button:HookScript("OnHide",function(self)
            if source==self then disarm() end
        end)
    end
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
        if classTheme and db.classTheme then
            local artistic = UI.variants and type(db.theme)=="string" and db.theme:match(":art$")
            db.theme = (artistic and UI.variants[class] or classTheme).id
        end
    end
    local model, drawer = nil, db.enabled.drawer ~= false
    local automatic, reveal, armed, confirming, reminderFolds
    local f, draw, settings
    local function click(row)
        if not row.key then return end
        confirming = nil
        settings:Update(model,nil,row)
    end
    -- A menu can outlive a bag scan. Match the original task and talent
    -- build, never the pooled button or whatever now occupies its slot.
    local revision = 0
    local function choose(data)
        if data.revision~=revision then return end
        local before = data.row
        for _,row in ipairs(model[1]) do
            if row.key==before.key and row.preference==before.preference and row.snooze==before.snooze
                and row.iconItem==before.iconItem then
                if data.item then
                    local live = row.keepOptions and row.keepOptions[data.item.id]
                    if not live or live.snooze~=data.item.snooze then return end
                    P.keepItem(db,live,data.mode)
                elseif row.snooze or not row.ok then
                    P.snooze(db,row,data.mode)
                else return end
                refresh()
                return
            end
        end
    end
    local function options(menu,row,item)
        for _,mode in ipairs({"ten","trip","logout"}) do
            menu:CreateButton(L(durations[mode]),choose,{row=row,item=item,mode=mode,revision=revision})
        end
        if item then
            menu:CreateButton(L("Always ignore"),choose,{row=row,item=item,mode="always",revision=revision})
        end
        if (item or row).snooze then
            menu:CreateButton(L("Undo snooze"),choose,{row=row,item=item,revision=revision})
        end
    end
    local function sortedItems(row)
        local items = {}
        for _,item in pairs(row.keepOptions) do items[#items+1] = item end
        table.sort(items,function(a,b)
            return a.label<b.label or (a.label==b.label and a.id<b.id)
        end)
        return items
    end
    local function iconClick(row,owner)
        if not row.key or (row.ok and not row.snooze and not row.kept) then return end
        if confirming then confirming = nil; draw() end
        local contextMenu = f.ui.contextMenu or MenuUtil.CreateContextMenu
        contextMenu(owner,function(_,menu)
            menu:CreateTitle(L("Snooze")..": "..row.label)
            if not row.ok or row.snooze then options(menu,row) end
            if row.keepOptions then
                local list = menu:CreateButton(L("Keep an item"))
                list:SetScrollMode(300)
                for _,item in ipairs(sortedItems(row)) do
                    local label = item.count.."× "..item.label
                    if item.snooze then label = label.." — "..L(durations[item.snooze]) end
                    options(list:CreateButton(label),row,item)
                end
            end
        end)
    end
    local function progressClick(owner)
        if not model.progressTip then return end
        local contextMenu = f.ui.contextMenu or MenuUtil.CreateContextMenu
        contextMenu(owner,function(_,menu)
            menu:CreateTitle(L("Undo snooze"))
            menu:SetScrollMode(300)
            for _,row in ipairs(model[1]) do
                if row.snooze then
                    menu:CreateButton(row.label.." — "..L(durations[row.snooze]),choose,{row=row,revision=revision})
                end
                if row.kept then
                    for _,item in ipairs(sortedItems(row)) do
                        if item.snooze then
                            menu:CreateButton(item.label.." — "..L(durations[item.snooze]),choose,
                                {row=row,item=item,revision=revision})
                        end
                    end
                end
            end
        end)
    end
    local function actionClick(row)
        local action = row.action
        if row.snooze or not action then return end
        if action.disabled or action.used or action.session~=P.interaction then return end
        if db.enabled.confirmActions and confirming~=row then
            confirming=row
            draw()
            return
        end
        confirming=nil
        if not P.execute(row,db,action) then
            print("Preflight: "..L("Action unavailable"))
        elseif action.offer or action.icon=="sell" or action.icon=="repair" then
            C_Timer.After(3,refresh)
        end
        refresh()
    end
    local function directionsReady()
        if not f:IsShown() or f:IsClosing() or f:IsDeparting() then return end
        -- A full repaint would interrupt a slide or an incoming row.
        if f:GetScript("OnUpdate") or f.viewport:GetScript("OnUpdate") then
            C_Timer.After(.2,directionsReady)
        else
            draw()
        end
    end
    local function describe(row)
        local texture = db.enabled.taskIcons~=false and taskPicture(row) or nil
        if row.snooze or (row.ok and row.kept) then
            local duration = row.snooze and L(durations[row.snooze])
            local detail = duration and (f.theme.housing and duration or L("Snoozed: %s",duration))
                or L("Snoozed items: %d",row.kept)
            local ink = colors.night[1]>.5 and colors.gold or snoozeTick
            return {texture=texture,complete=true,tickColor=snoozeTick,icon="C",color=ink,
                iconTip=L("Right-click to change or undo the snooze."),
                detail=detail,value=row.value}
        end
        local sub = not row.ok and row.hint or (row.id and row.section ~= "Pack" and row.tip)
        local info, waypoint, disabled = P.shoppingTips(row,directionsReady)
        local action = row.action
        local coins = P.priceText(row)
        if coins then sub = coins end
        local icon,tip,inactive
        if action then
            icon,tip,inactive = action.icon,action.tip,action.disabled
            if confirming==row then
                icon = "confirm"
                sub = coins or L("Click again to confirm")
                tip = L("Click again to confirm").."\n"..tip
            end
        end
        return {infoTip=info, waypointTip=waypoint, waypointDisabled=disabled,
            texture=texture, complete=row.ok,
            iconTip=row.key and not row.ok and L("Right-click to snooze this check.") or nil,
            actionIcon=icon, actionTip=row.conjure and L(row.ok and not row.topUp and "Target reached" or "Click to conjure") or tip,
            actionTexture=row.conjure and C_Spell.GetSpellTexture(row.conjure),
            actionDisabled=inactive or (row.conjure and row.ok and not row.topUp),
            icon=row.ok and "C" or "A", color=row.ok and colors.mint or colors.amber, value=row.value,
            detail=sub, detailWidth=row.key == "camping" and 226 or nil}
    end
    local opts = {
        id="SwicPreflight", title="Preflight - Always ready", brand="P R E F L I G H T", background=media.."Horizon",
        drawerBackground=media.."DrawerHorizon", sideDrawers=true, hoverExpand=true,
        icon=media.."Compass", minimapTip="Left-click: checklist. Right-click: settings.",
        closeTip="Close until the next departure. Open again with /pflight.",
        standalone=true, tabs={"Checklist","Settings","Pack list"}, translate=L,
        open=open, click=click, describe=describe, waypoint=P.navigate, action=actionClick,
        iconClick=iconClick, progressClick=progressClick,
        select=open, redraw=function() draw() end,
        hidden=function()
            automatic, armed, confirming = false,false,nil
            if drawer and model then f:SetProgress(model,false) end
        end,
    }
    f = UI.new(opts,db)
    opts.bindAction=conjureBinder(f.viewport)
    colors = f.theme and f.theme.colors or UI.colors
    local metrics = f.theme and f.theme.metrics or {padding=16,width=UI.width,footerHeight=38}
    settings = P.settingsWindow(db,refresh,f,f.ui.minimap(db,open),classTheme)
    f.settings = settings
    local foot = f.foot
    local button, label = f.ui.button, f.ui.label
    local function missingOnly()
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
    local filterText = label(filter,inset-6,0,width-68+inset,metrics.footerHeight-6,f.theme and "footer" or 12,colors.gold)

    draw = function(changing)
        local transition = f:Restore()
        if transition then changing = false end
        for _,row in ipairs(model[1]) do
            if not row.snooze and row~=confirming then
                row.action=P.action(row,db)
                if row.action then row.action.session=P.interaction end
                local offer = row.action and row.action.offer
                row.offerTopUp = row.topUp and (row.refill or row.conjure or (offer and offer.amount>0))
            end
        end
        local completed
        if changing then
            completed = {}
            for _,row in ipairs(model[1]) do
                completed[row.key] = row.ok and (row.snooze or row.kept) and snoozeTick or row.ok
            end
        end
        local groups = P.sections(model[1],false,missingOnly())
        local n = model.missing
        local text = model.total == 0 and L("No active checks") or n == 0 and L("Cleared for departure")
            or L("Remaining: %d",n)
        local start = f:Layout(1,drawer,text)
        f:LayoutSearch(start,false)
        filterText:SetText(missingOnly() and L("Show completed") or L("Hide completed"))
        f:Render(groups,{compact=drawer,wholeRows=true,shrinking=changing,completed=completed,start=start,
            folds=automatic and reminderFolds or db.checklistCollapsed,
            empty=L(model.total == 0 and "Turn on a check to get started" or "Cleared for departure")})
        if transition then f:Reveal(transition) end
    end
    local function statusChanged(previous)
        if not previous or previous.loading or model.loading or previous.buildID~=model.buildID then return false end
        if previous.missing~=model.missing then return true end
        local done = {}
        for _,row in ipairs(previous[1]) do done[row.key] = row.ok end
        for _,row in ipairs(model[1]) do if row.ok~=done[row.key] then return true end end
        return false
    end
    function f:Display(newModel, index, auto)
        local previous = model
        model = newModel
        local changed = statusChanged(previous)
        if changed or not previous or previous.loading or model.loading or previous.buildID~=model.buildID then
            revision = revision+1
        end
        for _,row in ipairs(model[1]) do
            if row.snooze or row.kept then
                model.progressTip = L("Click to restore a snoozed check.")
                break
            end
        end
        drawer = db.enabled.drawer~=false
        confirming = nil
        settings:Update(model,index)
        local opening = index==1
        self:SetProgress(model,opening or (self:IsShown() and not self:IsClosing()))
        if not opening and (not self:IsShown() or self:IsClosing()) then return end
        local complete = model.total>0 and model.missing==0
        if not complete and not model.loading then reveal = false end
        local launch = not index and not settings:IsShown() and armed and complete and db.enabled.hide~=false
        if opening or not model.loading then armed = not model.loading and model.missing>0 end
        if opening then
            local expand = drawer and not self:IsShown()
            automatic, reveal = auto,complete
            if auto then reminderFolds = {} end
            self:ResetScroll()
            draw()
            self:Show()
            if expand then self:Slide(0,self:GetHeight()) end
        elseif self:IsDeparting() and (complete or model.loading) then
            return
        elseif launch then
            self:Animate(P.takeoffCard,L("Cleared for takeoff"),2.65)
        else
            draw(changed)
        end
    end
    return f
end
