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
    local function actionClick(row)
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
        elseif action.offer or action.icon=="sell" or action.icon=="repair" then
            C_Timer.After(3,refresh)
        end
        refresh()
    end
    local function describe(row)
        local sub = not row.ok and row.hint or (row.id and row.section ~= "Pack" and row.tip)
        local info, waypoint, disabled = P.shoppingTips(row)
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
            texture=db.enabled.taskIcons~=false and taskPicture(row) or nil, complete=row.ok,
            actionIcon=icon, actionTip=tip, actionDisabled=inactive,
            icon=row.ok and "C" or "A", color=row.ok and colors.mint or colors.amber, value=row.value,
            detail=sub, detailWidth=row.key == "camping" and 226 or nil}
    end
    local opts = {
        id="SwicPreflight", title="Preflight - Always ready", brand="P R E F L I G H T", background=media.."Horizon",
        drawerBackground=media.."DrawerHorizon", sideDrawers=true,
        icon=media.."Compass", minimapTip="Left-click: checklist. Right-click: settings.",
        closeTip="Close until the next departure. Open again with /pflight.",
        standalone=true, vectorArt=db.enabled.vectorArt~=false, tabs={"Checklist","Settings","Pack list"}, translate=L,
        open=open, click=click, describe=describe, waypoint=P.navigate, action=actionClick,
        select=open, redraw=function() draw() end,
        hidden=function()
            automatic, armed, confirming = false,false,nil
            if drawer and model then f:SetProgress(model,false) end
        end,
    }
    f = UI.new(opts,db)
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
            if row~=confirming then
                row.action=P.action(row,db)
                if row.action then row.action.session=P.interaction end
            end
        end
        local completed
        if changing then
            completed = {}
            for _,row in ipairs(model[1]) do completed[row.key]=row.ok end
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
            draw(statusChanged(previous))
        end
    end
    return f
end
