local _, P = ...
local L = P.L
local popup = "SWICPREFLIGHT_CURSEFORGE"

-- LaunchURL is restricted. Offer a selected, constant URL, never peer text.
local function showLink()
    StaticPopupDialogs[popup] = {
        text=L("Copy the CurseForge link (Ctrl+C)"), button1=CLOSE,
        hasEditBox=true, editBoxWidth=350, maxLetters=100,
        timeout=0, whileDead=true, hideOnEscape=true,
        EditBoxOnEscapePressed=StaticPopup_StandardEditBoxOnEscapePressed,
        OnShow=function(dialog)
            local box = dialog:GetEditBox()
            box:SetText("https://www.curseforge.com/wow/addons/pf")
            box:SetFocus()
            box:HighlightText()
        end,
    }
    StaticPopup_Show(popup)
end

-- An independent clipped row never opens, resizes or arms the checklist.
function P.showNotice(panel,db,version)
    local bar,ui = panel.bar,panel.ui
    local drawer = db.enabled.drawer~=false
    local side = drawer and bar.side
    local width,height = panel.theme.metrics.width,46
    local clip = CreateFrame("Frame",nil,UIParent)
    clip:SetScale(db.scalePercent/100)
    clip:SetFrameStrata("DIALOG")
    clip:SetSize(width,height)
    clip:SetClipsChildren(true)
    clip:SetClampedToScreen(true)
    local dx,dy = 0,height
    if not drawer then
        clip:SetPoint("TOP",UIParent,"TOP",0,-48)
    elseif side then
        local left = side=="LEFT"
        clip:SetPoint(left and "LEFT" or "RIGHT",bar,side=="LEFT" and "RIGHT" or "LEFT",0,0)
        dx,dy = left and -width or width,0
    elseif bar.growsUp then
        clip:SetPoint("BOTTOM",bar,"TOP",0,0)
        dy = -height
    else
        clip:SetPoint("TOP",bar,"BOTTOM",0,0)
    end

    local function hide()
        clip:SetScript("OnUpdate",nil)
        clip:Hide()
    end
    local b = ui.button(clip,0,0,width,height,function()
        hide()
        showLink()
    end)
    local c = panel.theme.colors
    ui.fill(b,0,0,width,height,c.edge)
    ui.fill(b,1,1,width-2,height-2,c.night,"BORDER")
    ui.fill(b,1,1,3,height-2,c.gold,"ARTWORK")
    ui.label(b,15,3,width-30,21,"name",c.gold,"LEFT",L("New version: %s",version))
    ui.label(b,15,24,width-30,17,"detail",c.white,"LEFT",L("Click to copy the CurseForge link."))
    local age = 0
    b:EnableMouse(false)
    b:SetAlpha(0)
    clip:SetScript("OnUpdate",function(_,dt)
        age = age+dt
        if age>=7 or db.enabled.updates==false or panel:IsShown() or panel.settings:IsShown()
            or drawer~=bar:IsShown() or InCombatLockdown() then hide(); return end
        local t = math.min(1,age/.25,(7-age)/.25)
        local offset = (1-t)^3
        b:SetPoint("TOPLEFT",dx*offset,dy*offset)
        b:SetAlpha(t)
        b:EnableMouse(t==1)
    end)
    return clip
end
