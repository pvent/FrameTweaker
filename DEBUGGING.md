# Gathering BugSack / BugGrabber Debug Data

This guide explains how to collect the full Lua error logs (stack traces + locals) from your `WTF` folder and share them on the `debugging` branch so all reported BugSack errors can be investigated and fixed.

## Errors Covered

Based on `Screenshot 2026-12-24 065416.png`:
1. `FrameTweaker\FrameTweaker.lua:44` — `Frame PaperDollFrame is not movable or resizable` *(fixed on `fix/restore-reset-and-combat-safety`)*
2. `BloodyRare\BloodyRare-1.6.lua:38` — `bad argument #1 to 'strlower' (string expected, got nil)`
3. `Details\Libs\LibOpenRaid\LibOpenRaid.lua:227` — `attempt to index local 'data' (a nil value)`
4. `DataStore\libs\AceSerializer-3.0\AceSerializer-3.0-5.lua:247` — `bad argument #1 to 'gsub' (string expected, got nil)`
5. `FrameTweaker\FrameTweaker.lua:44` — `Frame GuildBankFrame is not movable or resizable` *(fixed on `fix/restore-reset-and-combat-safety`)*
6. `Prat-3.0-3.9.1-6-f65d85e\modules\PlayerNames.lua:1366` — `attempt to index local 'Name' (a nil value)`

---

## Step 1: Flush SavedVariables to Disk

In WoW, run `/reload` (or log out / exit the game). WoW only writes SavedVariables to disk on reload or logout.

## Step 2: Locate the Files

From your WoW client folder (e.g., `...\_classic_\` or `...\_anniversary_\`):

### Required (`WTF`)
- `WTF\Account\<YOUR_ACCOUNT>\SavedVariables\!BugGrabber.lua`
  - Note the leading `!`. `BugGrabber` stores the full error database (`BugGrabberDB`) including stack traces and `Locals`. (`BugSack.lua` only stores UI settings.)

### Optional (Addon Source Files)
Including these lets us see the exact lines around each error immediately:
- `Interface\AddOns\BloodyRare\BloodyRare-1.6.lua` *(or the `.lua` file inside `BloodyRare\`)*
- `Interface\AddOns\Details\Libs\LibOpenRaid\LibOpenRaid.lua`
- `Interface\AddOns\Prat-3.0-3.9.1-6-f65d85e\modules\PlayerNames.lua` *(or whichever `Prat-3.0*` folder is installed)*

*(No need to grab `DataStore` files yet — `!BugGrabber.lua` will show which addon is actually calling `AceSerializer-3.0`.)*

> **Privacy note:** This repository is public. `!BugGrabber.lua` does not contain account credentials, but because error #6 occurs inside `Prat-3.0\modules\PlayerNames.lua`, its `Locals` dump may contain a chat line or player name. Review or redact anything personal before pushing.

---

## Step 3: Copy, Commit, and Push to `debugging`

Run the following in PowerShell from the repository root (update `$wow` and `$account` to match your system):

```powershell
git checkout debugging
git pull origin debugging

New-Item -ItemType Directory -Force -Path debug | Out-Null

$wow = "C:\Program Files (x86)\World of Warcraft\_classic_"
$account = "YOUR_ACCOUNT_NAME"

# Required: full BugGrabber error log
Copy-Item "$wow\WTF\Account\$account\SavedVariables\!BugGrabber.lua" "debug\"

# Optional: addon source files for the non-FrameTweaker errors
Copy-Item "$wow\Interface\AddOns\BloodyRare\BloodyRare-1.6.lua" "debug\" -ErrorAction SilentlyContinue
Copy-Item "$wow\Interface\AddOns\Details\Libs\LibOpenRaid\LibOpenRaid.lua" "debug\" -ErrorAction SilentlyContinue
Copy-Item "$wow\Interface\AddOns\Prat-3.0*\modules\PlayerNames.lua" "debug\" -ErrorAction SilentlyContinue

git add debug/
git commit -m "Add BugGrabber logs and addon sources for debugging"
git push origin debugging
```
