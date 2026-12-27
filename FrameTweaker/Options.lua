-- Tabbed options window (General + Profiles) in the CrusaderRaidTools style.
local _, ns = ...

local optFrame
local tabButtons = {}
local tabPanels = {}
local refreshProfilesList

local function selectTab(index)
    for i, panel in ipairs(tabPanels) do
        panel:SetShown(i == index)
        local b = tabButtons[i]
        if i == index then
            b.normalColor = { 0.18, 0.30, 0.40, 1 }
        else
            b.normalColor = { 0.12, 0.14, 0.18, 1 }
        end
        b.bg:SetVertexColor(unpack(b.normalColor))
    end
    if index == 2 and refreshProfilesList then refreshProfilesList() end
end

local function buildGeneralTab(parent)
    local y = -12
    local snapToggle = ns.Toggle(parent, "Snap to grid when moving frames",
        function() return ns.set.snapToGrid end,
        function(v)
            ns.set.snapToGrid = v
            ns.UpdateGridOverlay(false)
        end)
    snapToggle:SetPoint("TOPLEFT", 12, y)
    y = y - 30

    local gridToggle = ns.Toggle(parent, "Always show alignment grid",
        function() return ns.set.showGrid end,
        function(v)
            ns.set.showGrid = v
            ns.UpdateGridOverlay(false)
        end)
    gridToggle:SetPoint("TOPLEFT", 12, y)
    y = y - 36

    local gridSlider = ns.Slider(parent, "Grid size (px)", 260, 4, 64, 4,
        function(v) return tostring(math.floor(v + 0.5)) .. " px" end,
        function(v)
            ns.set.gridSize = math.floor(v / 4 + 0.5) * 4
            if ns.set.showGrid then ns.UpdateGridOverlay(false) end
        end)
    gridSlider:SetPoint("TOPLEFT", 12, y)
    gridSlider.slider:SetValue(ns.set.gridSize or 8)
    y = y - 50

    local minimapToggle = ns.Toggle(parent, "Show minimap button",
        function() return ns.set.minimap end,
        function(v)
            ns.set.minimap = v
            if ns.RefreshMinimapButton then ns.RefreshMinimapButton() end
        end)
    minimapToggle:SetPoint("TOPLEFT", 12, y)
end

local function buildProfilesTab(parent)
    local activeLabel = ns.Text(parent, 12)
    activeLabel:SetPoint("TOPLEFT", 12, -12)

    local nameBox = ns.EditBox(parent, 160, 20)
    nameBox:SetPoint("TOPLEFT", 12, -38)
    local ph = ns.Text(nameBox, 11)
    ph:SetPoint("LEFT", 6, 0)
    ph:SetTextColor(0.5, 0.54, 0.6)
    ph:SetText("New profile name...")
    nameBox:SetScript("OnTextChanged", function(self) ph:SetShown(self:GetText() == "") end)
    nameBox:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)

    local copyBtn = ns.TextButton(parent, "Copy", 52, function()
        if ns.CreateProfile(nameBox:GetText(), true) then
            nameBox:SetText("")
            refreshProfilesList()
        end
    end)
    copyBtn:SetPoint("LEFT", nameBox, "RIGHT", 6, 0)

    local blankBtn = ns.TextButton(parent, "Blank", 52, function()
        if ns.CreateProfile(nameBox:GetText(), false) then
            nameBox:SetText("")
            refreshProfilesList()
        end
    end)
    blankBtn:SetPoint("LEFT", copyBtn, "RIGHT", 4, 0)

    local listHolder = CreateFrame("Frame", nil, parent)
    listHolder:SetPoint("TOPLEFT", 12, -68)
    listHolder:SetPoint("BOTTOMRIGHT", -12, 42)
    local rowPool = {}

    refreshProfilesList = function()
        activeLabel:SetText("Active profile: |cff4fc3f7" .. (ns.activeProfile or "Default") .. "|r")
        for _, r in ipairs(rowPool) do r:Hide() end

        local names = ns.ProfileNames()
        for i, pname in ipairs(names) do
            local row = rowPool[i]
            if not row then
                row = CreateFrame("Frame", nil, listHolder)
                row:SetSize(276, 22)
                row.useBtn = ns.TextButton(row, "", 216, nil)
                row.useBtn:SetPoint("LEFT", 0, 0)
                row.useBtn.text:SetJustifyH("LEFT")
                row.useBtn.text:ClearAllPoints()
                row.useBtn.text:SetPoint("LEFT", 8, 0)
                row.delBtn = ns.TextButton(row, "Del", 52, nil)
                row.delBtn:SetPoint("RIGHT", 0, 0)
                rowPool[i] = row
            end

            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 0, -(i - 1) * 24)
            local isCurrent = (pname == ns.activeProfile)
            local count = 0
            for _ in pairs(ns.db.profiles[pname].frames) do count = count + 1 end
            row.useBtn.text:SetText((isCurrent and "|cff4fc3f7* " or "") .. pname .. "|r |cff7c8694(" .. count .. ")|r")
            row.useBtn.normalColor = isCurrent and { 0.16, 0.25, 0.34, 1 } or { 0.12, 0.14, 0.18, 1 }
            row.useBtn.bg:SetVertexColor(unpack(row.useBtn.normalColor))
            row.useBtn:SetScript("OnClick", function()
                ns.SetProfile(pname)
                refreshProfilesList()
            end)

            row.delBtn:SetShown(pname ~= "Default")
            row.delBtn:SetScript("OnClick", function()
                ns.DeleteProfile(pname)
                refreshProfilesList()
            end)
            row:Show()
        end
    end

    -- Two-click confirm for Reset All Frames
    local confirmReset = false
    local resetAllBtn = ns.TextButton(parent, "Reset all frames in profile", 200, nil)
    resetAllBtn:SetPoint("BOTTOMLEFT", 12, 12)
    resetAllBtn:SetScript("OnClick", function(self)
        if not confirmReset then
            confirmReset = true
            self.text:SetText("Click again to confirm reset")
            C_Timer.After(4, function()
                confirmReset = false
                if self.text then self.text:SetText("Reset all frames in profile") end
            end)
        else
            confirmReset = false
            self.text:SetText("Reset all frames in profile")
            ns.ResetAllFrames()
            refreshProfilesList()
        end
    end)
end

function ns.ToggleOptions()
    if not optFrame then
        optFrame = ns.Window("FrameTweakerOptions", "FrameTweaker Options", 308, 300)

        local tabBar = CreateFrame("Frame", nil, optFrame)
        tabBar:SetPoint("TOPLEFT", 10, -32)
        tabBar:SetPoint("TOPRIGHT", -10, -32)
        tabBar:SetHeight(22)

        local titles = { "General", "Profiles" }
        for i, title in ipairs(titles) do
            local b = ns.TextButton(tabBar, title, 86, function() selectTab(i) end)
            b:SetPoint("LEFT", (i - 1) * 90, 0)
            tabButtons[i] = b

            local p = CreateFrame("Frame", nil, optFrame)
            p:SetPoint("TOPLEFT", 0, -56)
            p:SetPoint("BOTTOMRIGHT", 0, 0)
            p:Hide()
            tabPanels[i] = p
        end

        buildGeneralTab(tabPanels[1])
        buildProfilesTab(tabPanels[2])
        selectTab(1)
    end

    if optFrame:IsShown() then
        optFrame:Hide()
    else
        if refreshProfilesList then refreshProfilesList() end
        optFrame:Show()
    end
end
