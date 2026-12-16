local _, P = ...
local media = "Interface\\AddOns\\SwicPreflight\\Media\\"
local UI = SwicUI
local ramp = UI.ramp
local size = 50

function P.takeoffCard(parent)
    local metrics = parent.theme and parent.theme.metrics or UI
    local colors = parent.theme and parent.theme.colors or UI.colors
    local gold,mint,white = colors.gold,colors.mint,colors.white
    local W, H = metrics.width, metrics.windowHeaderHeight or 88
    local art,fill,place,label = parent.ui.art,parent.ui.fill,parent.ui.place,parent.ui.label
    local card = CreateFrame("Frame",nil,parent)
    card:SetFrameLevel(parent:GetFrameLevel()+12)
    card:SetClipsChildren(true)
    local horizon = parent.ui.backdrop and parent.ui.backdrop(card,"takeoff",0,0,W,H)
        or art(card,media.."Horizon",0,0,W,H,{.63,.71,.84})
    if not parent.ui.backdrop then horizon:SetTexCoord(0,.86,0,1) end
    local shade = fill(card,0,0,W,H,colors.shade or {.02,.05,.11,.35},"OVERLAY")
    shade:SetAllPoints(card)
    local sky = CreateFrame("Frame",nil,card)
    sky:SetAllPoints(card)
    -- Leave the right of the floating card clear for the final climb,
    -- including the longer French, Spanish and Portuguese captions.
    local brand = place(CreateFrame("Frame",nil,sky),-20,0,328,28)
    label(brand,0,9,328,18,parent.theme and "hint" or 11,gold,"CENTER","P R E F L I G H T")
    fill(brand,78,18,24,1,mint)
    fill(brand,226,18,24,1,mint)
    local title = label(sky,2,24,284,28,parent.theme and "takeoff" or 18,white,"CENTER")
    local sparks = {}
    for i=1,9 do
        local d = i%3 == 0 and 2.5 or 1.5
        sparks[i] = fill(sky,0,0,d,d,i%2 == 0 and mint or gold)
    end
    local creature = UnitFactionGroup("player") == "Horde" and "Wyvern" or "Gryphon"
    local mount = art(sky,media..creature,0,0,size,size)
    mount:SetRoundLayoutToNearestPixel(false)

    local width,height
    function card:Start(compact,up)
        width = compact and metrics.width or 328
        height = compact and metrics.headerHeight+metrics.rowHeight or (metrics.windowHeaderHeight or 88)
        self:SetSize(width,height)
        self:ClearAllPoints()
        self:SetPoint(compact and (up and "TOP" or "BOTTOM") or "CENTER")
        brand:SetShown(not compact)
        local h = metrics.windowHeaderHeight or 88
        horizon:SetSize(width,h)
        horizon:SetPoint("TOPLEFT",0,h-height)
        title:SetPoint("TOPLEFT",compact and (width-284)/2 or 2,compact and -3 or -24)
        title:SetText(P.L("Cleared for takeoff"))
        self:SetAlpha(0)
        self:Show()
    end

    -- Stay under the caption until the last quarter, then climb past it.
    local function altitude(x)
        local u = ramp((x-width+82)/(82-size/2))
        return height-15-(height-40)*u*u
    end

    function card:Fly(t)
        self:SetAlpha(ramp((t-.13)/.22))
        title:SetAlpha(ramp((t-.28)/.23))
        local p = ramp((t-.3)/1.56)
        local x = size/2+(width-size)*p*(.65+.35*p)
        -- The atlas holds a full wingbeat. Sample elapsed time, not FPS;
        -- the body rises with each downstroke.
        local beat = t*2.25
        local frame = math.floor(beat*16)%16
        local u,v = (frame%4)/4, math.floor(frame/4)/4
        mount:SetTexCoord(u,u+.25,v,v+.25)
        local y = altitude(x)+1.5*math.cos(beat*2*math.pi)
        mount:SetPoint("TOPLEFT",x-size/2,size/2-y)
        for i,spark in ipairs(sparks) do
            local tail = x-19-6*i
            spark:SetShown(tail>6)
            spark:SetPoint("TOPLEFT",tail,-altitude(tail)+3*math.sin(i*2+t*9))
            spark:SetAlpha(.9*(1-i/10))
        end
    end
    return card
end
