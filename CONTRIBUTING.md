# Contributing

Bug reports, items marked wrong, compatibility fixes and pull requests are welcome. Discuss large changes in an issue first.

## Reporting a wrong mark

Hover the item, take a screenshot showing the tooltip and the mark, and type `/bm status`. Say which bag addon you use (Bagnon, Blizzard bags, another) and what the mark should be.

## Local setup

1. Fork and clone the repository.
2. Install Lua 5.1 and luacheck for syntax checks, lint and tests (`scripts/test.sh`; it falls back to fengari through npm without Lua 5.1). Python 3 for packaging (`scripts/package.py`).
3. Copy `BindMark.toc`, `Bind.lua`, `Marks.lua`, `BindMark.lua` and `Options.lua` into `Interface/AddOns/BindMark` in the WoW Forever folder (`scripts/install.sh` does this from WSL; set `WOW_ADDONS` for another path). `/reload` after changes; restart the game after adding a file.

## Layout

- `Bind.lua`: decides soulbound / Bind on Equip / Bind on Use / account-bound from container info and `bindType`, with a tooltip fallback.
- `Marks.lua`: the corner icon, edge (line or glow), trading wash and fade on one item button.
- `BindMark.lua`: settings, Bagnon and Blizzard bag hooks, trading-window events, `/bm`.
- `Options.lua`: the settings page with its live preview, and the addon compartment entry.
- `probe/BMProbe`: the throwaway probe used to measure what Forever's API returns. Not shipped.
- `tests/`: Lua tests with mocked WoW APIs.

## Guidelines

- Lua 5.1. Guard client-specific APIs and never compare or parse secret values: check `issecretvalue` first.
- Don't modify Blizzard's or Bagnon's functions or regions; use `hooksecurefunc` and add your own frames.
- The bag addon owns the button's alpha (Bagnon's search fade); only multiply it, and undo only your own fade.
- Never commit account data, SavedVariables you haven't checked, or credentials.
