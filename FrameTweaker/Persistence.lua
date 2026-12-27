-- Frame persistence, combat safety, snap-to-grid, and undo/redo history.
local _, ns = ...

local defaultFramePositions = {}
local needsReapply = false
local undoStack = {}
local redoStack = {}
local MAX_UNDO = 30

function ns.IsLocked(obj)
    return InCombatLockdown() and obj.IsProtected and obj:IsProtected()
end

function ns.WarnLocked()
    ns.Say("That frame cannot be changed in combat.")
end

function ns.IsFrameValid(f)
    if not f or type(f) ~= "table" then return false end
    if f.IsForbidden and f:IsForbidden() then return false end
    if f == UIParent or f == WorldFrame then return false end
    if f == ns.inspectOverlay or f == ns.draggerFrame or f == ns.hoverFrame or f == ns.gridFrame or f == ns.inspectCatcher then
        return false
    end
    return true
end

function ns.IsMainContainer(f)
    if not ns.IsFrameValid(f) then return false end
    local parent
    pcall(function() parent = f:GetParent() end)
    if not parent or parent == UIParent then return true end

    local name
    pcall(function() name = f:GetName() end)
    if name and (name:find("Frame$") or name:find("Window$") or name:find("Panel$")) then
        return true
    end
    return false
end

function ns.ClearUserPlaced(obj)
    if obj.SetUserPlaced and obj.SetMovable then
        obj:SetMovable(true) -- SetUserPlaced errors on frames that are not movable
        obj:SetUserPlaced(false)
    end
end

function ns.Snap(value)
    if not ns.set or not ns.set.snapToGrid then
        return math.floor(value + 0.5)
    end
    local g = math.max(1, tonumber(ns.set.gridSize) or 8)
    return math.floor((value / g) + 0.5) * g
end

function ns.CacheDefaultPosition(frameName)
    local obj = _G[frameName]
    if obj and type(obj) == "table" and obj.GetPoint and not defaultFramePositions[frameName] then
        local points = {}
        for i = 1, obj:GetNumPoints() do
            points[i] = { obj:GetPoint(i) }
        end
        if #points > 0 then
            defaultFramePositions[frameName] = { points = points, scale = obj:GetScale() or 1.0 }
        end
    end
end

-- Anchor relative to UIParent. Frames anchored elsewhere are converted first so they don't jump.
function ns.GetUIParentAnchor(frame)
    local point, relTo, relPoint, x, y = frame:GetPoint(1)
    if point and frame:GetNumPoints() == 1 and (relTo == UIParent or (not relTo and frame:GetParent() == UIParent)) then
        return point, relPoint or point, x or 0, y or 0
    end
    local centerX, centerY = frame:GetCenter()
    if not centerX then
        return point or "CENTER", relPoint or point or "CENTER", x or 0, y or 0
    end
    local ratio = UIParent:GetEffectiveScale() / frame:GetEffectiveScale()
    local uiX, uiY = UIParent:GetCenter()
    return "CENTER", "CENTER", centerX - uiX * ratio, centerY - uiY * ratio
end

function ns.ApplyFramePosition(frameName)
    local frames = ns.GetFrames()
    local settings = frames[frameName]
    if not settings then return end
    local obj = _G[frameName]

    if obj and type(obj) == "table" and obj.SetPoint then
        if obj.__ft_moving or obj.isDragging or obj.isTweakingPosition then return end
        if ns.IsLocked(obj) then
            needsReapply = true
            return
        end
        obj.__ft_moving = true

        ns.CacheDefaultPosition(frameName)
        ns.ClearUserPlaced(obj)

        obj:ClearAllPoints()
        local relTo = _G[settings.relativeTo] or UIParent
        obj:SetPoint(settings.point or "CENTER", relTo, settings.relativePoint or "CENTER", settings.x or 0, settings.y or 0)
        if settings.scale and settings.scale > 0 then
            obj:SetScale(settings.scale)
        end

        obj.__ft_moving = false
    end
end

function ns.HookFramePersistence(frameName)
    local obj = _G[frameName]
    if not obj or type(obj) ~= "table" or obj.__ft_hooked then return end

    ns.CacheDefaultPosition(frameName)

    if obj.SetPoint then
        hooksecurefunc(obj, "SetPoint", function(self)
            if self.__ft_moving or self.isDragging or self.isTweakingPosition then return end
            local settings = ns.GetFrames()[frameName]
            if settings then
                if ns.IsLocked(self) then
                    needsReapply = true
                    return
                end
                self.__ft_moving = true
                self:ClearAllPoints()
                local relTo = _G[settings.relativeTo] or UIParent
                self:SetPoint(settings.point or "CENTER", relTo, settings.relativePoint or "CENTER", settings.x or 0, settings.y or 0)
                if settings.scale and settings.scale > 0 then
                    self:SetScale(settings.scale)
                end
                self.__ft_moving = false
            end
        end)
    end

    if obj.Show then
        hooksecurefunc(obj, "Show", function()
            if obj.__ft_moving or obj.isDragging then return end
            ns.ApplyFramePosition(frameName)
        end)
    end

    obj.__ft_hooked = true
end

function ns.ApplyAllSavedPositions()
    local frames = ns.GetFrames()
    for frameName in pairs(frames) do
        local obj = _G[frameName]
        if obj then
            ns.HookFramePersistence(frameName)
            ns.ApplyFramePosition(frameName)
        end
    end
end

function ns.RestoreFrameDefaultVisual(frameName)
    local obj = _G[frameName]
    if not obj or not ns.IsFrameValid(obj) then return end
    if ns.IsLocked(obj) then
        needsReapply = true
        return
    end
    obj.isTweakingPosition = true
    local def = defaultFramePositions[frameName]
    obj:ClearAllPoints()
    if def then
        for _, p in ipairs(def.points) do
            obj:SetPoint(p[1], p[2] or obj:GetParent() or UIParent, p[3], p[4], p[5])
        end
        obj:SetScale(def.scale or 1.0)
    else
        if obj.IsUserPlaced and obj:IsUserPlaced() then
            ns.ClearUserPlaced(obj)
        end
        if UpdateUIPanelPositions then
            UpdateUIPanelPositions()
        else
            obj:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 16, -116)
        end
        obj:SetScale(1.0)
    end
    obj.isTweakingPosition = nil
end

---------------------------------------------------------------- undo / redo

local function sameEntry(a, b)
    if not a or not b then return a == b end
    return a.point == b.point and a.relativePoint == b.relativePoint and a.x == b.x and a.y == b.y and a.scale == b.scale
end

-- Changes with the same gesture (one slider drag) become a single undo step.
local function pushUndo(frameName, before, after, gesture)
    if sameEntry(before, after) then return end
    local last = undoStack[#undoStack]
    if gesture and last and last.gesture == gesture and last.frameName == frameName then
        last.after = ns.CopyFrameEntry(after)
        return
    end
    undoStack[#undoStack + 1] = {
        frameName = frameName,
        before = ns.CopyFrameEntry(before),
        after = ns.CopyFrameEntry(after),
        gesture = gesture,
    }
    if #undoStack > MAX_UNDO then
        table.remove(undoStack, 1)
    end
    redoStack = {}
    if ns.RefreshUndoButtons then ns.RefreshUndoButtons() end
end

function ns.ClearUndoHistory()
    undoStack = {}
    redoStack = {}
    if ns.RefreshUndoButtons then ns.RefreshUndoButtons() end
end

function ns.CanUndo() return #undoStack > 0 end
function ns.CanRedo() return #redoStack > 0 end

local function applyHistoryState(frameName, entry)
    local frames = ns.GetFrames()
    if entry then
        frames[frameName] = ns.CopyFrameEntry(entry)
        ns.HookFramePersistence(frameName)
        ns.ApplyFramePosition(frameName)
    else
        frames[frameName] = nil
        ns.RestoreFrameDefaultVisual(frameName)
    end
    if ns.RenderCategoryTree then ns.RenderCategoryTree() end
    if ns.targetFrame and ns.targetFrame:GetName() == frameName and ns.SyncUIControls then
        ns.SyncUIControls(true)
    end
end

function ns.Undo()
    if #undoStack == 0 then return false end
    local item = table.remove(undoStack)
    local obj = _G[item.frameName]
    if obj and ns.IsLocked(obj) then
        undoStack[#undoStack + 1] = item
        ns.WarnLocked()
        return false
    end
    redoStack[#redoStack + 1] = item
    applyHistoryState(item.frameName, item.before)
    if ns.RefreshUndoButtons then ns.RefreshUndoButtons() end
    return true
end

function ns.Redo()
    if #redoStack == 0 then return false end
    local item = table.remove(redoStack)
    local obj = _G[item.frameName]
    if obj and ns.IsLocked(obj) then
        redoStack[#redoStack + 1] = item
        ns.WarnLocked()
        return false
    end
    undoStack[#undoStack + 1] = item
    applyHistoryState(item.frameName, item.after)
    if ns.RefreshUndoButtons then ns.RefreshUndoButtons() end
    return true
end

function ns.SaveFrameState(frame, recordUndo, gesture)
    if not frame or not ns.IsFrameValid(frame) then return end
    local frameName
    pcall(function() frameName = frame:GetName() end)
    if not frameName then return end

    if not ns.IsLocked(frame) then
        ns.ClearUserPlaced(frame)
    end

    local point, relativePoint, xOfs, yOfs
    pcall(function() point, relativePoint, xOfs, yOfs = ns.GetUIParentAnchor(frame) end)

    local frames = ns.GetFrames()
    local before = ns.CopyFrameEntry(frames[frameName])
    local after = {
        point = point or "CENTER",
        relativeTo = "UIParent",
        relativePoint = relativePoint or point or "CENTER",
        x = xOfs and ns.Snap(xOfs) or 0,
        y = yOfs and ns.Snap(yOfs) or 0,
        scale = frame:GetScale() or 1.0,
    }
    frames[frameName] = after

    if recordUndo ~= false then
        pushUndo(frameName, before, after, gesture)
    end

    ns.HookFramePersistence(frameName)
    if ns.RenderCategoryTree then ns.RenderCategoryTree() end
end

function ns.ResetFrameToBase(frameName, recordUndo)
    if not frameName then return end
    local obj = _G[frameName]
    if obj and ns.IsFrameValid(obj) and ns.IsLocked(obj) then
        ns.WarnLocked()
        return
    end

    local frames = ns.GetFrames()
    local before = ns.CopyFrameEntry(frames[frameName])
    frames[frameName] = nil
    ns.RestoreFrameDefaultVisual(frameName)

    if recordUndo ~= false and before then
        pushUndo(frameName, before, nil)
    end

    if ns.RenderCategoryTree then ns.RenderCategoryTree() end
    if ns.targetFrame and ns.targetFrame:GetName() == frameName and ns.SyncUIControls then
        ns.SyncUIControls(true)
    end
end

function ns.ResetAllFrames()
    local frames = ns.GetFrames()
    local names = {}
    for frameName in pairs(frames) do names[#names + 1] = frameName end
    for _, frameName in ipairs(names) do
        ns.ResetFrameToBase(frameName, false)
    end
    ns.ClearUndoHistory()
end

---------------------------------------------------------------- hooks & events

local dbFrame = CreateFrame("Frame")
dbFrame:RegisterEvent("ADDON_LOADED")
dbFrame:RegisterEvent("PLAYER_REGEN_ENABLED")

dbFrame:SetScript("OnEvent", function(_, event, loadedAddon)
    if event == "ADDON_LOADED" then
        if ns.ADDON_FRAMES[loadedAddon] and ns.db then
            for frameName in pairs(ns.ADDON_FRAMES[loadedAddon]) do
                ns.HookFramePersistence(frameName)
                ns.ApplyFramePosition(frameName)
            end
        end
    elseif event == "PLAYER_REGEN_ENABLED" and needsReapply then
        needsReapply = false
        ns.ApplyAllSavedPositions()
    end
end)

if ShowUIPanel then
    hooksecurefunc("ShowUIPanel", function(frame)
        if not ns.db then return end
        if frame and frame.GetName and not (frame.IsForbidden and frame:IsForbidden()) then
            local name = frame:GetName()
            if name and ns.GetFrames()[name] then
                ns.HookFramePersistence(name)
                ns.ApplyFramePosition(name)
            end
        end
    end)
end
