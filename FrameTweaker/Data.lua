-- SavedVariables, profiles, defaults and UI frame categories for FrameTweaker.
local _, ns = ...

ns.VERSION = "2.0.0"

ns.DEFAULTS = {
    snapToGrid = false,
    gridSize = 8,
    showGrid = false,
    minimap = true,
    minimapAngle = 215,
}

ns.ADDON_FRAMES = {
    ["Blizzard_TalentUI"] = {
        ["PlayerTalentFrame"] = true,
    },
}

ns.CATEGORIES = {
    { name = "Action Bars", frames = { "MainMenuBar", "MultiBarBottomLeft", "MultiBarBottomRight", "MultiBarRight", "MultiBarLeft" } },
    { name = "Achievements & Collection", frames = { "AchievementFrame", "PVPFrame" } },
    { name = "Character & Inventory", frames = { "CharacterFrame", "PaperDollFrame", "SpellBookFrame", "TalentFrame", "PlayerTalentFrame", "ContainerFrame1" } },
    { name = "Chat & Dialogs", frames = { "ChatFrame1", "GossipFrame", "MerchantFrame" } },
    { name = "Minimap & World", frames = { "MinimapCluster", "Minimap", "WorldMapFrame" } },
    { name = "Professions & Crafting", frames = { "TradeSkillFrame", "CraftFrame" } },
    { name = "Quests & Objectives", frames = { "QuestFrame", "QuestLogFrame", "QuestLogDetailFrame", "WatchFrame" } },
    { name = "Unit Frames", frames = { "PlayerFrame", "TargetFrame", "FocusFrame", "PartyMemberFrame1", "PetFrame" } },
}

function ns.Say(text)
    DEFAULT_CHAT_FRAME:AddMessage("|cff4fc3f7FrameTweaker|r " .. text)
end

local function copyFrameEntry(entry)
    if type(entry) ~= "table" then return nil end
    return {
        point = entry.point or "CENTER",
        relativeTo = entry.relativeTo or "UIParent",
        relativePoint = entry.relativePoint or entry.point or "CENTER",
        x = tonumber(entry.x) or 0,
        y = tonumber(entry.y) or 0,
        scale = (tonumber(entry.scale) and tonumber(entry.scale) > 0) and tonumber(entry.scale) or 1.0,
    }
end
ns.CopyFrameEntry = copyFrameEntry

function ns.CharKey()
    local name = UnitName("player") or "Unknown"
    local realm = GetRealmName() or "Realm"
    return name .. "-" .. realm
end

function ns.InitDB()
    FrameTweakerDB = type(FrameTweakerDB) == "table" and FrameTweakerDB or {}

    -- Migrate v1 flat table { [frameName] = { point, x, y, scale } } into profiles.Default
    if type(FrameTweakerDB.profiles) ~= "table" then
        local migrated = {}
        for k, v in pairs(FrameTweakerDB) do
            if type(k) == "string" and type(v) == "table" and (v.point or v.x or v.y or v.scale) then
                migrated[k] = copyFrameEntry(v)
                FrameTweakerDB[k] = nil
            end
        end
        FrameTweakerDB.profiles = {
            Default = { frames = migrated },
        }
    end

    if type(FrameTweakerDB.profiles.Default) ~= "table" then
        FrameTweakerDB.profiles.Default = { frames = {} }
    end
    for _, prof in pairs(FrameTweakerDB.profiles) do
        if type(prof.frames) ~= "table" then prof.frames = {} end
    end

    FrameTweakerDB.chars = type(FrameTweakerDB.chars) == "table" and FrameTweakerDB.chars or {}
    FrameTweakerDB.settings = type(FrameTweakerDB.settings) == "table" and FrameTweakerDB.settings or {}
    FrameTweakerDB.pos = type(FrameTweakerDB.pos) == "table" and FrameTweakerDB.pos or {}

    for k, v in pairs(ns.DEFAULTS) do
        if FrameTweakerDB.settings[k] == nil then
            FrameTweakerDB.settings[k] = v
        end
    end

    local ck = ns.CharKey()
    local pname = FrameTweakerDB.chars[ck]
    if not pname or not FrameTweakerDB.profiles[pname] then
        pname = "Default"
        FrameTweakerDB.chars[ck] = pname
    end

    ns.db = FrameTweakerDB
    ns.set = FrameTweakerDB.settings
    ns.pos = FrameTweakerDB.pos
    ns.activeProfile = pname
end

function ns.GetFrames()
    if not ns.db or not ns.db.profiles then return {} end
    local prof = ns.db.profiles[ns.activeProfile] or ns.db.profiles.Default
    return prof.frames
end

function ns.ProfileNames()
    local names = {}
    if ns.db and ns.db.profiles then
        for name in pairs(ns.db.profiles) do
            names[#names + 1] = name
        end
    end
    table.sort(names)
    return names
end

function ns.SetProfile(name)
    if not ns.db or not ns.db.profiles[name] then return false end
    local oldFrames = ns.GetFrames()
    ns.activeProfile = name
    ns.db.chars[ns.CharKey()] = name
    local newFrames = ns.GetFrames()

    -- Restore frames that were modified in the old profile but not in the new one
    for frameName in pairs(oldFrames) do
        if not newFrames[frameName] and ns.RestoreFrameDefaultVisual then
            ns.RestoreFrameDefaultVisual(frameName)
        end
    end
    if ns.ApplyAllSavedPositions then ns.ApplyAllSavedPositions() end
    if ns.ClearUndoHistory then ns.ClearUndoHistory() end
    if ns.RenderCategoryTree then ns.RenderCategoryTree() end
    return true
end

function ns.CreateProfile(name, copyCurrent)
    name = (name or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if name == "" or not ns.db or ns.db.profiles[name] then return false end
    local frames = {}
    if copyCurrent then
        for frameName, entry in pairs(ns.GetFrames()) do
            frames[frameName] = copyFrameEntry(entry)
        end
    end
    ns.db.profiles[name] = { frames = frames }
    ns.SetProfile(name)
    return true
end

function ns.DeleteProfile(name)
    if not ns.db or name == "Default" or not ns.db.profiles[name] then return false end
    if ns.activeProfile == name then
        ns.SetProfile("Default")
    end
    ns.db.profiles[name] = nil
    for ck, pname in pairs(ns.db.chars) do
        if pname == name then ns.db.chars[ck] = "Default" end
    end
    return true
end
