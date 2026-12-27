-- Alignment grid, dragger overlay, hover highlight, and mouse-wheel frame inspector.
local _, ns = ...

---------------------------------------------------------------- alignment grid

local gridFrame = CreateFrame("Frame", "FrameTweakerGridOverlay", UIParent)
gridFrame:SetAllPoints(UIParent)
gridFrame:SetFrameStrata("BACKGROUND")
gridFrame:Hide()
ns.gridFrame = gridFrame

local gridLines = {}
local lastGridSize = 0

local function rebuildGrid()
    local size = math.max(8, tonumber(ns.set and ns.set.gridSize) or 8)
    -- Avoid creating thousands of textures on tiny grid sizes
    local step = size < 16 and (size * 2) or size
    if step == lastGridSize and #gridLines > 0 then return end
    lastGridSize = step

    for _, tex in ipairs(gridLines) do tex:Hide() end

    local w, h = UIParent:GetWidth() or 1920, UIParent:GetHeight() or 1080
    local cx, cy = w / 2, h / 2
    local idx = 0

    local function getLine()
        idx = idx + 1
        local t = gridLines[idx]
        if not t then
            t = gridFrame:CreateTexture(nil, "BACKGROUND")
            t:SetTexture("Interface\\Buttons\\WHITE8X8")
            gridLines[idx] = t
        end
        t:ClearAllPoints()
        t:Show()
        return t
    end

    local x = cx % step
    while x < w do
        local t = getLine()
        local isCenter = math.abs(x - cx) < 1
        t:SetVertexColor(isCenter and 0.31 or 1, isCenter and 0.76 or 1, isCenter and 0.97 or 1, isCenter and 0.45 or 0.08)
        t:SetPoint("TOPLEFT", gridFrame, "TOPLEFT", x, 0)
        t:SetPoint("BOTTOMLEFT", gridFrame, "BOTTOMLEFT", x, 0)
        t:SetWidth(1)
        x = x + step
    end

    local y = cy % step
    while y < h do
        local t = getLine()
        local isCenter = math.abs(y - cy) < 1
        t:SetVertexColor(isCenter and 0.31 or 1, isCenter and 0.76 or 1, isCenter and 0.97 or 1, isCenter and 0.45 or 0.08)
        t:SetPoint("BOTTOMLEFT", gridFrame, "BOTTOMLEFT", 0, y)
        t:SetPoint("BOTTOMRIGHT", gridFrame, "BOTTOMRIGHT", 0, y)
        t:SetHeight(1)
        y = y + step
    end
end

function ns.UpdateGridOverlay(dragging)
    if (ns.set and ns.set.showGrid) or (dragging and ns.set and ns.set.snapToGrid) then
        rebuildGrid()
        gridFrame:Show()
    else
        gridFrame:Hide()
    end
end

---------------------------------------------------------------- dragger & hover overlays

local draggerFrame = CreateFrame("Frame", "FrameTweakerDragger", UIParent)
draggerFrame:SetFrameStrata("DIALOG")
draggerFrame:EnableMouse(true)
draggerFrame:SetMovable(true)
draggerFrame:RegisterForDrag("LeftButton")
draggerFrame:Hide()
ns.draggerFrame = draggerFrame

local hlTex = ns.Fill(draggerFrame, "BACKGROUND", 0.31, 0.76, 0.97, 0.25)
hlTex:SetAllPoints()
ns.Border(draggerFrame, 0.31, 0.76, 0.97, 0.9)

local dragLabel = ns.Text(draggerFrame, 11, "CENTER")
dragLabel:SetPoint("CENTER")
dragLabel:SetText("[Drag Me]")

local hoverFrame = CreateFrame("Frame", "FrameTweakerHoverHighlight", UIParent)
hoverFrame:SetFrameStrata("TOOLTIP")
hoverFrame:Hide()
ns.hoverFrame = hoverFrame

local hoverTex = ns.Fill(hoverFrame, "BACKGROUND", 0.31, 0.76, 0.97, 0.2)
hoverTex:SetAllPoints()
ns.Border(hoverFrame, 0.31, 0.76, 0.97, 0.8)

function ns.DetachDragger()
    draggerFrame:Hide()
    draggerFrame:ClearAllPoints()
    draggerFrame:SetParent(UIParent)
    draggerFrame:SetFrameStrata("DIALOG")
    ns.targetFrame = nil
    ns.UpdateGridOverlay(false)
end

function ns.AttachDragger(frame)
    if not frame or not frame:IsShown() then
        ns.DetachDragger()
        return
    end

    ns.targetFrame = frame
    frame:SetMovable(true)

    draggerFrame:Hide()
    draggerFrame:ClearAllPoints()
    draggerFrame:SetParent(frame)
    draggerFrame:SetAllPoints(frame)

    local frameStrata = frame:GetFrameStrata()
    if frameStrata then draggerFrame:SetFrameStrata(frameStrata) end
    draggerFrame:SetFrameLevel((frame:GetFrameLevel() or 1) + 20)
    draggerFrame:Show()
end

function ns.HighlightHoverFrame(frame)
    if not frame or not frame:IsShown() or frame == ns.targetFrame then
        hoverFrame:Hide()
        return
    end
    hoverFrame:ClearAllPoints()
    hoverFrame:SetParent(frame)
    hoverFrame:SetAllPoints(frame)
    hoverFrame:SetFrameStrata(frame:GetFrameStrata() or "MEDIUM")
    hoverFrame:SetFrameLevel((frame:GetFrameLevel() or 1) + 10)
    hoverFrame:Show()
end

draggerFrame:SetScript("OnDragStart", function(self)
    local target = ns.targetFrame
    if not target then return end
    if ns.IsLocked(target) then ns.WarnLocked() return end
    target.isDragging = true
    target:StartMoving()
    ns.UpdateGridOverlay(true)
    self:SetScript("OnUpdate", function()
        if ns.SyncUIControls then ns.SyncUIControls(true) end
    end)
end)

draggerFrame:SetScript("OnDragStop", function(self)
    self:SetScript("OnUpdate", nil)
    ns.UpdateGridOverlay(false)
    local target = ns.targetFrame
    if target and target.isDragging then
        target:StopMovingOrSizing()
        target.isDragging = nil
        if ns.set and ns.set.snapToGrid and not ns.IsLocked(target) then
            local point, relPoint, x, y
            pcall(function() point, relPoint, x, y = ns.GetUIParentAnchor(target) end)
            if point and x and y then
                target.isTweakingPosition = true
                target:ClearAllPoints()
                target:SetPoint(point, UIParent, relPoint, ns.Snap(x), ns.Snap(y))
                target.isTweakingPosition = nil
            end
        end
        if ns.SyncUIControls then ns.SyncUIControls(true) end
        ns.SaveFrameState(target, true)
    end
end)

draggerFrame:RegisterEvent("PLAYER_REGEN_DISABLED")
draggerFrame:SetScript("OnEvent", function(self)
    self:GetScript("OnDragStop")(self)
end)

---------------------------------------------------------------- direct rect highlight inspector

local isInspecting = false
local hoveredFrames = {}
local stackIndex = 1
local currentInspectedFrame = nil

local inspectOverlay = CreateFrame("Frame", "FrameTweakerInspectOverlay", UIParent)
inspectOverlay:SetFrameStrata("TOOLTIP")
inspectOverlay:Hide()
ns.inspectOverlay = inspectOverlay

local inspectTex = ns.Fill(inspectOverlay, "OVERLAY", 0.31, 0.76, 0.97, 0.32)
inspectTex:SetAllPoints()
ns.Border(inspectOverlay, 0.31, 0.76, 0.97, 0.95)

-- Invisible catcher frame to receive mouse-wheel events while inspecting.
local inspectCatcher = CreateFrame("Frame", "FrameTweakerInspectCatcher", UIParent)
inspectCatcher:SetAllPoints(UIParent)
inspectCatcher:SetFrameStrata("TOOLTIP")
inspectCatcher:EnableMouseWheel(true)
inspectCatcher:Hide()
ns.inspectCatcher = inspectCatcher

inspectCatcher:SetScript("OnMouseWheel", function(_, delta)
    if not isInspecting or #hoveredFrames <= 1 then return end
    if delta > 0 then
        stackIndex = stackIndex - 1
        if stackIndex < 1 then stackIndex = #hoveredFrames end
    else
        stackIndex = stackIndex + 1
        if stackIndex > #hoveredFrames then stackIndex = 1 end
    end
end)

local inspectTicker = CreateFrame("Frame", "FrameTweakerInspectTicker", UIParent)
inspectTicker:Hide()

local function isMouseOverFrame(f)
    if not ns.IsFrameValid(f) then return false end
    local isVisible, isMouseOver = false, false
    pcall(function()
        isVisible = f:IsVisible()
        if isVisible and f.IsMouseOver then
            isMouseOver = f:IsMouseOver()
        end
    end)
    return isVisible and isMouseOver
end

local function getFramesUnderCursor()
    local matches = {}
    local visited = {}

    local function checkFrame(f)
        if not ns.IsFrameValid(f) or visited[f] then return end
        visited[f] = true

        if isMouseOverFrame(f) then
            local w, h = 0, 0
            pcall(function() w, h = f:GetSize() end)
            local area = (w > 0 and h > 0) and (w * h) or 999999
            local name
            pcall(function() name = f:GetName() end)
            matches[#matches + 1] = { frame = f, name = name or "<Unnamed>", area = area }
        end

        local parent
        pcall(function() parent = f:GetParent() end)
        if parent then checkFrame(parent) end
    end

    local foci = {}
    if GetMouseFoci then
        foci = GetMouseFoci() or {}
    elseif GetMouseFocus then
        local focus = GetMouseFocus()
        if focus then foci = { focus } end
    end

    for _, f in ipairs(foci) do checkFrame(f) end

    if #matches == 0 then
        local currentFrame = EnumerateFrames()
        while currentFrame do
            if isMouseOverFrame(currentFrame) then checkFrame(currentFrame) end
            currentFrame = EnumerateFrames(currentFrame)
        end
    end

    table.sort(matches, function(a, b) return a.area < b.area end)
    return matches
end

function ns.StopInspecting()
    isInspecting = false
    inspectTicker:Hide()
    inspectCatcher:Hide()
    inspectOverlay:Hide()
    GameTooltip:Hide()
    SetCursor(nil)
    currentInspectedFrame = nil
    hoveredFrames = {}
    stackIndex = 1
end

function ns.StartInspecting()
    isInspecting = true
    stackIndex = 1
    SetCursor("CAST_CURSOR")
    inspectCatcher:Show()
    inspectTicker:Show()
end

inspectTicker:SetScript("OnUpdate", function()
    if not isInspecting then return end

    if IsKeyDown("ESCAPE") then
        ns.StopInspecting()
        return
    end

    if IsMouseButtonDown("LeftButton") then
        local sel = currentInspectedFrame
        ns.StopInspecting()
        if sel and ns.IsFrameValid(sel) and ns.OpenEditorForFrame then
            ns.OpenEditorForFrame(sel)
        end
        return
    elseif IsMouseButtonDown("RightButton") then
        ns.StopInspecting()
        return
    end

    local matches = getFramesUnderCursor()

    local same = (#matches == #hoveredFrames)
    if same then
        for i = 1, #matches do
            if matches[i].frame ~= hoveredFrames[i] then
                same = false
                break
            end
        end
    end

    if not same then
        hoveredFrames = {}
        for i, item in ipairs(matches) do hoveredFrames[i] = item.frame end
        stackIndex = 1
    end

    if #hoveredFrames > 0 then
        if stackIndex > #hoveredFrames then stackIndex = 1 end
        local target = hoveredFrames[stackIndex]
        currentInspectedFrame = target

        inspectOverlay:ClearAllPoints()
        inspectOverlay:SetParent(UIParent)
        inspectOverlay:SetFrameStrata("TOOLTIP")
        inspectOverlay:SetAllPoints(target)
        inspectOverlay:Show()

        GameTooltip:SetOwner(UIParent, "ANCHOR_CURSOR")
        GameTooltip:ClearLines()

        local fName, pName
        pcall(function() fName = target:GetName() end)
        pcall(function() pName = target:GetParent() and target:GetParent():GetName() end)

        local containerTag = ns.IsMainContainer(target) and " |cffffd100[MAIN]|r" or ""

        GameTooltip:AddLine("FrameTweaker Inspector", 0.31, 0.76, 0.97)
        GameTooltip:AddLine(string.format("Target (%d/%d): |cffffffff%s|r%s", stackIndex, #hoveredFrames, fName or "<Unnamed>", containerTag), 1, 0.82, 0)
        GameTooltip:AddLine("Parent: |cffaaaaaa" .. (pName or "<Root>") .. "|r", 0.7, 0.7, 0.7)
        GameTooltip:AddLine("|cff4fc3f7Scroll:|r Cycle  |  |cff55dd77Left-Click:|r Select  |  |cffff6666Right-Click/ESC:|r Cancel", 0.7, 0.7, 0.7)
        GameTooltip:Show()
    else
        currentInspectedFrame = nil
        inspectOverlay:Hide()
        GameTooltip:Hide()
    end
end)
