-- Shared drawing helpers, matching the CrusaderRaidTools style.
local _, ns = ...

local WHITE = "Interface\\Buttons\\WHITE8X8"
local FONT = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"

function ns.Fill(parent, layer, r, g, b, a)
    local t = parent:CreateTexture(nil, layer)
    t:SetTexture(WHITE)
    t:SetVertexColor(r, g, b, a)
    return t
end

function ns.Border(parent, r, g, b, a)
    r, g, b, a = r or 0.18, g or 0.21, b or 0.26, a or 1
    local top = ns.Fill(parent, "BORDER", r, g, b, a)
    top:SetPoint("TOPLEFT")
    top:SetPoint("TOPRIGHT")
    top:SetHeight(1)

    local bot = ns.Fill(parent, "BORDER", r, g, b, a)
    bot:SetPoint("BOTTOMLEFT")
    bot:SetPoint("BOTTOMRIGHT")
    bot:SetHeight(1)

    local left = ns.Fill(parent, "BORDER", r, g, b, a)
    left:SetPoint("TOPLEFT")
    left:SetPoint("BOTTOMLEFT")
    left:SetWidth(1)

    local right = ns.Fill(parent, "BORDER", r, g, b, a)
    right:SetPoint("TOPRIGHT")
    right:SetPoint("BOTTOMRIGHT")
    right:SetWidth(1)
end

function ns.Text(parent, size, justify)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    fs:SetFont(FONT, size or 12, "")
    fs:SetShadowOffset(1, -1)
    fs:SetShadowColor(0, 0, 0, 0.9)
    fs:SetJustifyH(justify or "LEFT")
    fs:SetWordWrap(false)
    return fs
end

function ns.TextButton(parent, label, width, onClick)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(width, 20)
    b.bg = ns.Fill(b, "BACKGROUND", 0.16, 0.18, 0.22, 1)
    b.bg:SetAllPoints()
    b.text = ns.Text(b, 11, "CENTER")
    b.text:SetPoint("CENTER")
    b.text:SetText(label)
    b.normalColor = { 0.16, 0.18, 0.22, 1 }
    b:SetScript("OnEnter", function()
        if b:IsEnabled() then b.bg:SetVertexColor(0.24, 0.42, 0.55, 1) end
    end)
    b:SetScript("OnLeave", function()
        local c = b.normalColor
        b.bg:SetVertexColor(c[1], c[2], c[3], c[4])
    end)
    b:SetScript("OnClick", onClick)
    return b
end

function ns.EditBox(parent, width, height)
    local e = CreateFrame("EditBox", nil, parent)
    e:SetSize(width, height or 20)
    e:SetFont(FONT, 12, "")
    e:SetAutoFocus(false)
    e:SetTextInsets(5, 5, 0, 0)
    e.bg = ns.Fill(e, "BACKGROUND", 0.02, 0.03, 0.04, 1)
    e.bg:SetAllPoints()
    ns.Border(e, 0.20, 0.23, 0.29, 1)
    return e
end

function ns.Toggle(parent, label, get, set)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(240, 20)
    local box = ns.Fill(b, "BACKGROUND", 0.12, 0.14, 0.18, 1)
    box:SetSize(14, 14)
    box:SetPoint("LEFT", 0, 0)
    local mark = ns.Fill(b, "ARTWORK", 0.31, 0.76, 0.97, 1)
    mark:SetSize(8, 8)
    mark:SetPoint("CENTER", box, "CENTER")
    local text = ns.Text(b, 12)
    text:SetPoint("LEFT", box, "RIGHT", 8, 0)
    text:SetText(label)

    local function refresh()
        mark:SetShown(get() and true or false)
    end
    b:SetScript("OnClick", function()
        set(not get())
        refresh()
    end)
    b.Refresh = refresh
    refresh()
    return b
end

function ns.Slider(parent, label, width, minVal, maxVal, step, formatVal, onChanged)
    local holder = CreateFrame("Frame", nil, parent)
    holder:SetSize(width, 36)

    local title = ns.Text(holder, 11)
    title:SetPoint("TOPLEFT", 0, 0)
    title:SetText(label)

    local valText = ns.Text(holder, 11, "RIGHT")
    valText:SetPoint("TOPRIGHT", 0, 0)
    valText:SetTextColor(0.31, 0.76, 0.97)

    local s = CreateFrame("Slider", nil, holder)
    s:SetPoint("TOPLEFT", 0, -16)
    s:SetPoint("TOPRIGHT", 0, -16)
    s:SetHeight(14)
    s:SetOrientation("HORIZONTAL")
    s:SetMinMaxValues(minVal, maxVal)
    s:SetValueStep(step)
    if s.SetObeyStepOnDrag then s:SetObeyStepOnDrag(true) end

    local track = ns.Fill(s, "BACKGROUND", 0.12, 0.14, 0.18, 1)
    track:SetPoint("LEFT")
    track:SetPoint("RIGHT")
    track:SetHeight(4)

    local thumb = s:CreateTexture(nil, "ARTWORK")
    thumb:SetTexture(WHITE)
    thumb:SetVertexColor(0.31, 0.76, 0.97, 1)
    thumb:SetSize(10, 14)
    s:SetThumbTexture(thumb)

    s:SetScript("OnValueChanged", function(self, value)
        valText:SetText(formatVal and formatVal(value) or tostring(math.floor(value + 0.5)))
        if onChanged then onChanged(value) end
    end)

    holder.slider = s
    holder.valText = valText
    return holder
end

---------------------------------------------------------------- moving

function ns.PinCorner(frame, key)
    if not ns.pos then return end
    local left, top = frame:GetLeft(), frame:GetTop()
    if not left or not top then return end
    frame:ClearAllPoints()
    frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
    frame:SetUserPlaced(false)
    ns.pos[key] = { "TOPLEFT", "BOTTOMLEFT", left, top }
end

function ns.MakeMovable(frame, handle, key)
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)
    handle:EnableMouse(true)
    handle:RegisterForDrag("LeftButton")
    handle:SetScript("OnDragStart", function() frame:StartMoving() end)
    handle:SetScript("OnDragStop", function()
        frame:StopMovingOrSizing()
        ns.PinCorner(frame, key)
    end)
end

function ns.RestorePosition(frame, key)
    local p = ns.pos and ns.pos[key]
    frame:ClearAllPoints()
    if p then frame:SetPoint(p[1], UIParent, p[2], p[3], p[4]) else frame:SetPoint("CENTER") end
end

---------------------------------------------------------------- window with a title bar

function ns.Window(name, title, width, height)
    local f = CreateFrame("Frame", name, UIParent)
    f:SetFrameStrata("DIALOG")
    f:SetToplevel(true)
    f:SetSize(width, height)
    f:EnableMouse(true)
    ns.Fill(f, "BACKGROUND", 0.06, 0.07, 0.09, 0.96):SetAllPoints()
    ns.Border(f, 0.18, 0.21, 0.26, 1)

    local bar = CreateFrame("Frame", nil, f)
    bar:SetPoint("TOPLEFT")
    bar:SetPoint("TOPRIGHT")
    bar:SetHeight(26)
    ns.Fill(bar, "BACKGROUND", 0.11, 0.13, 0.17, 1):SetAllPoints()
    local accent = ns.Fill(bar, "ARTWORK", 0.31, 0.76, 0.97, 1)
    accent:SetPoint("BOTTOMLEFT")
    accent:SetPoint("BOTTOMRIGHT")
    accent:SetHeight(1)

    local text = ns.Text(bar, 13)
    text:SetPoint("LEFT", 10, 0)
    text:SetText(title)
    f.titleText = text
    f.headerBar = bar

    ns.TextButton(bar, "X", 20, function() f:Hide() end):SetPoint("RIGHT", -3, 0)
    ns.MakeMovable(f, bar, name)
    ns.RestorePosition(f, name)
    f:Hide()
    if UISpecialFrames then UISpecialFrames[#UISpecialFrames + 1] = name end
    return f
end

function ns.SubPanel(name, parent, title, width, height)
    local f = CreateFrame("Frame", name, parent)
    f:SetSize(width, height)
    f:EnableMouse(true)
    ns.Fill(f, "BACKGROUND", 0.06, 0.07, 0.09, 0.96):SetAllPoints()
    ns.Border(f, 0.18, 0.21, 0.26, 1)

    local bar = CreateFrame("Frame", nil, f)
    bar:SetPoint("TOPLEFT")
    bar:SetPoint("TOPRIGHT")
    bar:SetHeight(24)
    ns.Fill(bar, "BACKGROUND", 0.11, 0.13, 0.17, 1):SetAllPoints()
    local accent = ns.Fill(bar, "ARTWORK", 0.31, 0.76, 0.97, 1)
    accent:SetPoint("BOTTOMLEFT")
    accent:SetPoint("BOTTOMRIGHT")
    accent:SetHeight(1)

    local text = ns.Text(bar, 12)
    text:SetPoint("LEFT", 8, 0)
    text:SetPoint("RIGHT", -28, 0)
    text:SetText(title)
    f.titleText = text

    ns.TextButton(bar, "X", 18, function() f:Hide() end):SetPoint("RIGHT", -3, 0)
    f:Hide()
    return f
end

---------------------------------------------------------------- minimap button

function ns.CreateMinimapButton()
    local b = CreateFrame("Button", "FrameTweakerMinimapButton", Minimap)
    ns.minimapButton = b
    b:SetSize(31, 31)
    b:SetFrameStrata("MEDIUM")
    b:SetFrameLevel(8)

    local icon = b:CreateTexture(nil, "BACKGROUND")
    icon:SetSize(20, 20)
    icon:SetPoint("CENTER", 0, 1)
    icon:SetTexture("Interface\\Icons\\Trade_Engineering")
    icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)

    local border = b:CreateTexture(nil, "OVERLAY")
    border:SetSize(53, 53)
    border:SetPoint("TOPLEFT")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")

    local function place()
        b:SetShown(ns.set.minimap)
        local a = math.rad(ns.set.minimapAngle or 215)
        b:ClearAllPoints()
        b:SetPoint("CENTER", Minimap, "CENTER", 80 * math.cos(a), 80 * math.sin(a))
    end

    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:RegisterForDrag("LeftButton")
    b:SetScript("OnDragStart", function()
        b:SetScript("OnUpdate", function()
            local mx, my = Minimap:GetCenter()
            local x, y = GetCursorPosition()
            local scale = Minimap:GetEffectiveScale()
            ns.set.minimapAngle = math.deg(math.atan2(y / scale - my, x / scale - mx))
            place()
        end)
    end)
    b:SetScript("OnDragStop", function() b:SetScript("OnUpdate", nil) end)
    b:SetScript("OnClick", function(_, button)
        if button == "RightButton" then
            if ns.ToggleOptions then ns.ToggleOptions() end
        else
            if ns.ToggleBrowser then ns.ToggleBrowser() end
        end
    end)
    b:SetScript("OnEnter", function()
        GameTooltip:SetOwner(b, "ANCHOR_LEFT")
        GameTooltip:AddLine("FrameTweaker")
        GameTooltip:AddLine("Click: open frame browser", 1, 1, 1)
        GameTooltip:AddLine("Right-click: options", 1, 1, 1)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)

    place()
    ns.RefreshMinimapButton = place
end
