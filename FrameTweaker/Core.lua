-- Addon bootstrap and slash commands for FrameTweaker.
local addonName, ns = ...

local loader = CreateFrame("Frame")
loader:RegisterEvent("ADDON_LOADED")
loader:RegisterEvent("PLAYER_LOGIN")

loader:SetScript("OnEvent", function(_, event, arg1)
    if event == "ADDON_LOADED" and arg1 == addonName then
        ns.InitDB()
        ns.CreateMinimapButton()
    elseif event == "PLAYER_LOGIN" then
        if not ns.db then ns.InitDB() end
        ns.ApplyAllSavedPositions()
        ns.UpdateGridOverlay(false)
        ns.Say("v" .. ns.VERSION .. " loaded. Type /ft to open.")
    end
end)

SLASH_FRAMETWEAKER1 = "/ft"
SLASH_FRAMETWEAKER2 = "/frametweaker"
SlashCmdList["FRAMETWEAKER"] = function(msg)
    local cmd, arg = (msg or ""):match("^%s*(%S*)%s*(.-)%s*$")
    cmd = cmd:lower()
    if cmd == "inspect" then
        ns.StartInspecting()
    elseif cmd == "options" or cmd == "opt" then
        ns.ToggleOptions()
    elseif cmd == "undo" then
        if not ns.Undo() then ns.Say("Nothing to undo.") end
    elseif cmd == "redo" then
        if not ns.Redo() then ns.Say("Nothing to redo.") end
    elseif cmd == "reset" and arg ~= "" then
        ns.ResetFrameToBase(arg, true)
    else
        ns.ToggleBrowser()
    end
end
