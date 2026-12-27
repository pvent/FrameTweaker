# FrameTweaker

Reposition, scale, and inspect Blizzard and addon UI frames on TBC Classic 2.5.3 (`Interface: 20503`), styled to match CrusaderRaidTools.

## Features

- **Frame Browser & Search**: Collapsible categories with a **Modified Frames** section at the top and live search.
- **Mouse-Wheel Frame Inspector**: Hover over any frame and scroll the mouse wheel to cycle through overlapping frames (`1/N`), then left-click to edit.
- **Hierarchy Inspector & Properties Editor**: Walk up the parent chain, drag frames directly with a highlight overlay, or fine-tune X, Y, and Scale with sliders and text boxes.
- **Snap to Grid & Alignment Grid**: Optional snap-to-grid (4–64 px) and screen alignment grid overlay.
- **Undo / Redo**: Step backward or forward through position, scale, and reset changes.
- **Profiles**: Create, copy, switch, and delete layout profiles per character (existing v1 saved positions are migrated automatically into `Default`).
- **Combat Safe**: Guards protected frames during combat lockdown and finishes active drags cleanly when entering combat.

## Slash Commands

- `/ft` or `/frametweaker` — toggle the Frame Browser window
- `/ft inspect` — start the frame inspector
- `/ft options` (or `/ft opt`) — open the General & Profiles options window
- `/ft undo` / `/ft redo` — undo or redo the last frame change
- `/ft reset <FrameName>` — reset a specific frame to its default position and scale

## Install

1. Copy the `FrameTweaker` folder into `World of Warcraft/_classic_/Interface/AddOns/`.
2. Enable **FrameTweaker** at the character-select AddOns screen and reload or log in.
