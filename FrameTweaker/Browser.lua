-- Main category browser, docked hierarchy inspector, and properties editor.
local _, ns = ...

local browserFrame
local hierarchyFrame
local editorFrame
local searchBox
local scrollContent
local hScrollContent
local undoBtn, redoBtn
local categoryExpanded = { ["Modified Frames"] = true }
local poolHeaderButtons = {}
local poolChildFrames = {}
local poolHierarchyButtons = {}

local sliderX, inputX
local sliderY, inputY
local sliderScale, inputScale
local isUpdatingUI = false
local gesture = 0 -- one per slider drag, typed value or button press

local function refreshUndoButtons()
    if undoBtn then
        local on = ns.CanUndo()
        undoBtn:SetEnabled(on)
        undoBtn:SetAlpha(on and 1 or 0.45)
    end
    if redoBtn then
        local on = ns.CanRedo()
        redoBtn:SetEnabled(on)
        redoBtn:SetAlpha(on and 1 or 0.45)
    end
end
ns.RefreshUndoButtons = refreshUndoButtons

local function applyTransformsFromUI()
    local target = ns.targetFrame
    if not target or isUpdatingUI or not ns.IsFrameValid(target) then return end
    if ns.IsLocked(target) then ns.WarnLocked() return end

    local x = tonumber(inputX:GetText()) or sliderX:GetValue()
    local y = tonumber(inputY:GetText()) or sliderY:GetValue()
    local scale = tonumber(inputScale:GetText()) or sliderScale:GetValue()
    scale = math.max(0.2, math.min(3.0, scale))

    x = ns.Snap(x)
    y = ns.Snap(y)

    local point, relativePoint = "CENTER", "CENTER"
    pcall(function()
        local p, rPoint = ns.GetUIParentAnchor(target)
        if p then
            point = p
            relativePoint = rPoint or p
        end
    end)

    target.isTweakingPosition = true
    target:ClearAllPoints()
    target:SetPoint(point, UIParent, relativePoint, x, y)
    target:SetScale(scale)
    target.isTweakingPosition = nil

    ns.SaveFrameState(target, true, gesture)
    ns.SyncUIControls(false)
end

function ns.SyncUIControls(fromFrameState)
    local target = ns.targetFrame
    if not target or not ns.IsFrameValid(target) or not editorFrame then return end
    isUpdatingUI = true

    local xOfs, yOfs, currentScale
    pcall(function()
        local _, _, x, y = ns.GetUIParentAnchor(target)
        xOfs, yOfs, currentScale = x, y, target:GetScale()
    end)

    xOfs = xOfs and math.floor(xOfs + 0.5) or 0
    yOfs = yOfs and math.floor(yOfs + 0.5) or 0
    currentScale = currentScale or 1.0

    if fromFrameState then
        sliderX:SetValue(math.max(-1000, math.min(1000, xOfs)))
        sliderY:SetValue(math.max(-1000, math.min(1000, yOfs)))
        sliderScale:SetValue(math.max(0.2, math.min(3.0, currentScale)))
    end

    inputX:SetText(tostring(xOfs))
    inputY:SetText(tostring(yOfs))
    inputScale:SetText(string.format("%.2f", currentScale))

    isUpdatingUI = false
end

local function openHierarchyInspector(startFrame)
    if not ns.IsFrameValid(startFrame) then return end
    for _, btn in ipairs(poolHierarchyButtons) do btn:Hide() end

    local chain = {}
    local curr = startFrame
    while curr and ns.IsFrameValid(curr) do
        table.insert(chain, 1, curr)
        local parent
        pcall(function() parent = curr:GetParent() end)
        curr = parent
    end

    local yOffset = 0
    for idx, frameObj in ipairs(chain) do
        local btn = poolHierarchyButtons[idx]
        if not btn then
            btn = ns.TextButton(hScrollContent, "", 240, nil)
            btn.text:SetJustifyH("LEFT")
            btn.text:ClearAllPoints()
            btn.text:SetPoint("LEFT", 6, 0)
            btn.text:SetPoint("RIGHT", -4, 0)
            poolHierarchyButtons[idx] = btn
        end

        local indent = math.min((idx - 1) * 10, 120)
        btn:SetSize(250 - indent, 20)
        btn:ClearAllPoints()
        btn:SetPoint("TOPLEFT", hScrollContent, "TOPLEFT", indent, yOffset)

        local name
        pcall(function() name = frameObj:GetName() end)
        name = name or "<Unnamed Frame>"

        local tag = ns.IsMainContainer(frameObj) and " |cffffd100[MAIN]|r" or ""
        if frameObj == ns.targetFrame then
            btn.text:SetText("|cff4fc3f7>|r " .. name .. tag)
            btn.normalColor = { 0.16, 0.25, 0.34, 1 }
        else
            btn.text:SetText(name .. tag)
            btn.normalColor = { 0.14, 0.16, 0.20, 1 }
        end
        btn.bg:SetVertexColor(unpack(btn.normalColor))

        btn:SetScript("OnClick", function() ns.OpenEditorForFrame(frameObj) end)
        btn:SetScript("OnEnter", function()
            btn.bg:SetVertexColor(0.24, 0.42, 0.55, 1)
            ns.HighlightHoverFrame(frameObj)
        end)
        btn:SetScript("OnLeave", function()
            btn.bg:SetVertexColor(unpack(btn.normalColor))
            ns.hoverFrame:Hide()
        end)

        btn:Show()
        yOffset = yOffset - 22
    end

    hScrollContent:SetHeight(math.max(100, math.abs(yOffset) + 12))
    hierarchyFrame:Show()
end

function ns.OpenEditorForFrame(frame)
    if not ns.IsFrameValid(frame) then return end
    if ns.IsLocked(frame) then ns.WarnLocked() return end
    if not browserFrame then ns.CreateBrowser() end
    if not browserFrame:IsShown() then browserFrame:Show() end

    local name
    pcall(function() name = frame:GetName() end)
    if name then ns.CacheDefaultPosition(name) end
    editorFrame.titleText:SetText(name or "<Unnamed Frame>")

    ns.AttachDragger(frame)
    ns.SyncUIControls(true)
    openHierarchyInspector(frame)
    editorFrame:Show()
end

function ns.RenderCategoryTree()
    if not browserFrame or not scrollContent then return end
    for _, btn in ipairs(poolHeaderButtons) do btn:Hide() end
    for _, row in ipairs(poolChildFrames) do row:Hide() end

    local framesDB = ns.GetFrames()
    local filterText = searchBox:GetText():lower()
    local isFiltering = (filterText ~= "")

    -- Build category list with "Modified Frames" on top when any exist
    local categories = {}
    local modified = {}
    for frameName in pairs(framesDB) do modified[#modified + 1] = frameName end
    table.sort(modified)
    if #modified > 0 then
        categories[#categories + 1] = { name = "Modified Frames", frames = modified }
    end
    for _, cat in ipairs(ns.CATEGORIES) do
        categories[#categories + 1] = cat
    end

    local yOffset = 0
    local headerIdx, childIdx = 0, 0

    for _, cat in ipairs(categories) do
        local hasMatch = false
        if isFiltering then
            for _, frameName in ipairs(cat.frames) do
                if frameName:lower():find(filterText, 1, true) then
                    hasMatch = true
                    break
                end
            end
        end

        if not isFiltering or hasMatch then
            headerIdx = headerIdx + 1
            local headerBtn = poolHeaderButtons[headerIdx]
            if not headerBtn then
                headerBtn = ns.TextButton(scrollContent, "", 326, nil)
                headerBtn:SetHeight(22)
                headerBtn.text:SetJustifyH("LEFT")
                headerBtn.text:ClearAllPoints()
                headerBtn.text:SetPoint("LEFT", 8, 0)
                headerBtn.normalColor = { 0.11, 0.13, 0.17, 1 }
                poolHeaderButtons[headerIdx] = headerBtn
            end

            headerBtn:ClearAllPoints()
            headerBtn:SetPoint("TOPLEFT", scrollContent, "TOPLEFT", 0, yOffset)
            local isExp = isFiltering or categoryExpanded[cat.name]
            local countStr = string.format(" |cff7c8694(%d)|r", #cat.frames)
            headerBtn.text:SetText((isExp and "|cff4fc3f7-|r " or "|cff4fc3f7+|r ") .. cat.name .. countStr)
            headerBtn.bg:SetVertexColor(unpack(headerBtn.normalColor))

            headerBtn:SetScript("OnClick", function()
                if not isFiltering then
                    categoryExpanded[cat.name] = not categoryExpanded[cat.name]
                    ns.RenderCategoryTree()
                end
            end)

            headerBtn:Show()
            yOffset = yOffset - 24

            if isExp then
                for _, frameName in ipairs(cat.frames) do
                    if not isFiltering or frameName:lower():find(filterText, 1, true) then
                        local obj = _G[frameName]
                        childIdx = childIdx + 1

                        local row = poolChildFrames[childIdx]
                        if not row then
                            row = CreateFrame("Frame", nil, scrollContent)
                            row:SetSize(316, 20)

                            local dot = ns.Fill(row, "ARTWORK", 0.31, 0.76, 0.97, 1)
                            dot:SetSize(6, 6)
                            dot:SetPoint("LEFT", 4, 0)
                            row.dot = dot

                            local btn = ns.TextButton(row, "", 240, nil)
                            btn:SetPoint("LEFT", 16, 0)
                            btn.text:SetJustifyH("LEFT")
                            btn.text:ClearAllPoints()
                            btn.text:SetPoint("LEFT", 6, 0)
                            btn.text:SetPoint("RIGHT", -4, 0)
                            btn.normalColor = { 0.12, 0.14, 0.18, 1 }
                            row.btn = btn

                            local resetBtn = ns.TextButton(row, "Reset", 50, nil)
                            resetBtn:SetPoint("RIGHT", 0, 0)
                            row.resetBtn = resetBtn

                            poolChildFrames[childIdx] = row
                        end

                        row:ClearAllPoints()
                        row:SetPoint("TOPLEFT", scrollContent, "TOPLEFT", 10, yOffset)

                        local isEdited = framesDB[frameName] ~= nil
                        row.dot:SetShown(isEdited)

                        if isEdited then
                            row.resetBtn:Show()
                            row.btn:SetWidth(246)
                            row.resetBtn:SetScript("OnClick", function()
                                ns.ResetFrameToBase(frameName, true)
                            end)
                        else
                            row.resetBtn:Hide()
                            row.btn:SetWidth(300)
                        end

                        if obj and ns.IsFrameValid(obj) and obj.IsObjectType then
                            local isShown = false
                            pcall(function() isShown = obj:IsShown() end)
                            local prefix = isEdited and "|cff4fc3f7" or "|cffffffff"
                            row.btn.text:SetText(prefix .. frameName .. "|r" .. (isShown and "" or " |cff7c8694(Hidden)|r"))
                            row.btn.bg:SetVertexColor(unpack(row.btn.normalColor))
                            row.btn:SetScript("OnClick", function()
                                if not isShown then pcall(function() obj:Show() end) end
                                ns.OpenEditorForFrame(obj)
                            end)
                            row.btn:SetScript("OnEnter", function()
                                row.btn.bg:SetVertexColor(0.24, 0.42, 0.55, 1)
                                if isShown then ns.HighlightHoverFrame(obj) end
                            end)
                            row.btn:SetScript("OnLeave", function()
                                row.btn.bg:SetVertexColor(unpack(row.btn.normalColor))
                                ns.hoverFrame:Hide()
                            end)
                        else
                            row.btn.text:SetText("|cff6e7681" .. frameName .. " (Not Loaded)|r")
                            row.btn.bg:SetVertexColor(0.09, 0.10, 0.13, 1)
                            row.btn:SetScript("OnClick", nil)
                            row.btn:SetScript("OnEnter", nil)
                            row.btn:SetScript("OnLeave", nil)
                        end

                        row:Show()
                        yOffset = yOffset - 22
                    end
                end
                yOffset = yOffset - 4
            end
        end
    end

    scrollContent:SetHeight(math.max(100, math.abs(yOffset) + 16))
end

local function createPropertyRow(parent, labelText, yOfs, minVal, maxVal, step, fmt)
    local holder = ns.Slider(parent, labelText, 210, minVal, maxVal, step, fmt, nil)
    holder:SetPoint("TOPLEFT", parent, "TOPLEFT", 12, yOfs)

    local editBox = ns.EditBox(parent, 64, 20)
    editBox:SetPoint("LEFT", holder, "RIGHT", 10, -4)
    editBox:SetScript("OnEnterPressed", function(self)
        local val = tonumber(self:GetText())
        if val then
            gesture = gesture + 1
            holder.slider:SetValue(math.max(minVal, math.min(maxVal, val)))
            applyTransformsFromUI()
        end
        self:ClearFocus()
    end)

    holder.slider:SetScript("OnMouseDown", function() gesture = gesture + 1 end)
    holder.slider:SetScript("OnValueChanged", function(_, val)
        holder.valText:SetText(fmt and fmt(val) or tostring(math.floor(val + 0.5)))
        if not isUpdatingUI then
            editBox:SetText(fmt and fmt(val) or tostring(math.floor(val + 0.5)))
            applyTransformsFromUI()
        end
    end)

    return holder.slider, editBox
end

function ns.CreateBrowser()
    if browserFrame then return browserFrame end

    browserFrame = ns.Window("FrameTweakerBrowser", "FrameTweaker", 380, 480)
    browserFrame:HookScript("OnHide", function()
        if editorFrame then editorFrame:Hide() end
        if hierarchyFrame then hierarchyFrame:Hide() end
        ns.DetachDragger()
        ns.hoverFrame:Hide()
        ns.StopInspecting()
    end)

    -- Toolbar
    searchBox = ns.EditBox(browserFrame, 148, 20)
    searchBox:SetPoint("TOPLEFT", 10, -34)
    local placeholder = ns.Text(searchBox, 11)
    placeholder:SetPoint("LEFT", 6, 0)
    placeholder:SetTextColor(0.5, 0.54, 0.6)
    placeholder:SetText("Search frame...")
    searchBox:SetScript("OnTextChanged", function(self)
        placeholder:SetShown(self:GetText() == "")
        ns.RenderCategoryTree()
    end)
    searchBox:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)

    local inspectBtn = ns.TextButton(browserFrame, "Inspect", 58, function() ns.StartInspecting() end)
    inspectBtn:SetPoint("LEFT", searchBox, "RIGHT", 6, 0)

    undoBtn = ns.TextButton(browserFrame, "Undo", 44, function() ns.Undo() end)
    undoBtn:SetPoint("LEFT", inspectBtn, "RIGHT", 4, 0)

    redoBtn = ns.TextButton(browserFrame, "Redo", 44, function() ns.Redo() end)
    redoBtn:SetPoint("LEFT", undoBtn, "RIGHT", 4, 0)

    local optBtn = ns.TextButton(browserFrame, "Opts", 44, function()
        if ns.ToggleOptions then ns.ToggleOptions() end
    end)
    optBtn:SetPoint("LEFT", redoBtn, "RIGHT", 4, 0)

    -- Category scroll frame
    local scrollFrame = CreateFrame("ScrollFrame", "FT_ScrollFrame", browserFrame, "UIPanelScrollFrameTemplate")
    scrollFrame:SetPoint("TOPLEFT", 10, -62)
    scrollFrame:SetPoint("BOTTOMRIGHT", -28, 10)
    scrollContent = CreateFrame("Frame", "FT_ScrollContent", scrollFrame)
    scrollContent:SetSize(330, 100)
    scrollFrame:SetScrollChild(scrollContent)

    -- Docked Hierarchy Inspector (top-right)
    hierarchyFrame = ns.SubPanel("FrameTweakerHierarchy", browserFrame, "Frame Hierarchy", 310, 226)
    hierarchyFrame:SetPoint("TOPLEFT", browserFrame, "TOPRIGHT", 6, 0)
    hierarchyFrame:SetScript("OnHide", function() ns.hoverFrame:Hide() end)

    local hScrollFrame = CreateFrame("ScrollFrame", "FT_HScrollFrame", hierarchyFrame, "UIPanelScrollFrameTemplate")
    hScrollFrame:SetPoint("TOPLEFT", 8, -30)
    hScrollFrame:SetPoint("BOTTOMRIGHT", -28, 8)
    hScrollContent = CreateFrame("Frame", "FT_HScrollContent", hScrollFrame)
    hScrollContent:SetSize(260, 100)
    hScrollFrame:SetScrollChild(hScrollContent)

    -- Docked Properties Editor (bottom-right)
    editorFrame = ns.SubPanel("FrameTweakerEditor", browserFrame, "Frame Properties", 310, 248)
    editorFrame:SetPoint("TOPLEFT", hierarchyFrame, "BOTTOMLEFT", 0, -6)
    editorFrame:SetScript("OnHide", function() ns.DetachDragger() end)

    sliderX, inputX = createPropertyRow(editorFrame, "X Offset", -34, -1000, 1000, 1)
    sliderY, inputY = createPropertyRow(editorFrame, "Y Offset", -82, -1000, 1000, 1)
    sliderScale, inputScale = createPropertyRow(editorFrame, "Scale (0.2 - 3.0)", -130, 0.2, 3.0, 0.05, function(v)
        return string.format("%.2f", v)
    end)

    local btnResetPos = ns.TextButton(editorFrame, "Reset Base", 136, function()
        local target = ns.targetFrame
        if not target or not ns.IsFrameValid(target) then return end
        local name
        pcall(function() name = target:GetName() end)
        if name then ns.ResetFrameToBase(name, true) end
    end)
    btnResetPos:SetPoint("BOTTOMLEFT", 12, 12)

    local btnResetScale = ns.TextButton(editorFrame, "Reset Scale", 136, function()
        local target = ns.targetFrame
        if not target or not ns.IsFrameValid(target) then return end
        if ns.IsLocked(target) then ns.WarnLocked() return end
        gesture = gesture + 1
        target:SetScale(1.0)
        sliderScale:SetValue(1.0)
        applyTransformsFromUI()
    end)
    btnResetScale:SetPoint("BOTTOMRIGHT", -12, 12)

    refreshUndoButtons()
    return browserFrame
end

function ns.ToggleBrowser()
    if not browserFrame then ns.CreateBrowser() end
    if browserFrame:IsShown() then
        browserFrame:Hide()
    else
        ns.RenderCategoryTree()
        refreshUndoButtons()
        browserFrame:Show()
    end
end
