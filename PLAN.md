# BindMark plan

Goal: make bind status visible at a glance on WoW Forever: a corner icon and a coloured border on soulbound, Bind on Equip/Use and account-bound items, plus an option to fade soulbound items so the tradeable ones stand out.

Decided 2026-12-04: both directions (mark soulbound, and fade soulbound so tradeable items stand out), icon + border, name BindMark. Same workflow as RecipeScout (probe → MVP → settings → release).

Why the other addon ("Forever Soulbound" or similar) likely failed: the maintainer uses Bagnon (BagBrother 12.1.16) + Syndicator, which replace Blizzard's bag frames, so marks drawn on Blizzard bags never show.

Bagnon facts (read from the installed source, 2026-12-04):
- Bagnon includes BagBrother's core in its own namespace: `_G.Bagnon` is the addon table, classes are `Bagnon.Item`, `Bagnon.ContainerItem`. Item buttons are frames with the class as metatable, so `hooksecurefunc(Bagnon.Item, "UpdateBorder", fn)` reaches every button (bags, bank, offline views)
- `Item:UpdateBorder()` runs on every update, lock and search change; it sets the button alpha (search fade) and `IconBorder`, so our hook runs after it and multiplies alpha
- `button.info.isBound` comes from `C_Container.GetContainerItemInfo`; offline (cached) items have no `isBound`, only `hyperlink`
- Syndicator decides BoE/account by tooltip lines (`ITEM_BIND_ON_EQUIP`, `ITEM_ACCOUNTBOUND`...); we use `bindType` (14th return of `GetItemInfo`) first and keep tooltips as a fallback

## Status and next session (updated 2026-12-05, later)

Looks, red wash and the settings page are built and confirmed in-game. Next: default look, then release (section 5). The probe run is no longer needed: the settings page showed which textures render.

Older notes:

Probe and MVP are built, tested with mocks and installed; nothing has run in-game yet. Next session starts with the maintainer's in-game test:
1. Full game restart (new addons, `/reload` isn't enough), then `/console scriptErrors 1`
2. A few BoE and soulbound items in the bags, open Bagnon: marks show? any Lua errors?
3. `/bmp` (scan), then `/bmp icons` and screenshot the 16-icon window (some may say "(missing)")
4. Visit the Auction House or a mailbox: soulbound items should fade
5. `/reload` so `BMProbeDB` is written, then the agent reads `WTF/Account/<account>/SavedVariables/BMProbe.lua` (copy it to `probe/data/`) and the screenshot

Then: fix what the in-game check finds, pick the default icons (section 4), build the settings page, then repo + release.

Unverified guesses to check against the probe data:
- Icons: atlases `AdventureMapIcon-Lock`, `Forge-Lock`, `coin-gold`, `warbands-icon` may not exist on Forever; the addon falls back to files `Interface\LFGFrame\UI-LFG-ICON-LOCK`, `Interface\MoneyFrame\UI-GoldIcon`, `Interface\FriendsFrame\Battlenet-Battleneticon`
- `bindType` values on Forever match `Enum.ItemBind` (1 BoP, 2 BoE, 3 BoU, 4 quest, 7/8/9 account)
- Blizzard Mainline bags: `ContainerFrameUtil_EnumerateContainerFrames`, frame `UpdateItems` and `EnumerateValidItems`, button `GetBagID` exist on Forever (probe records `combinedBags` functions)
- TOC icon `Interface\Icons\INV_Misc_Bag_08` renders in the addon list

Files: `Bind.lua` (state from `isBound` + `bindType`, tooltip fallback), `Marks.lua` (icon, 4-edge border on an own child frame, fade alpha 0.35), `BindMark.lua` (settings `BindMarkDB`, Bagnon + Blizzard hooks, trading events, `/bm`, `/bindmark`), `probe/BMProbe`, `tests/` (`scripts/test.sh`, fengari), `scripts/install.sh [--probe]`. Not a git repo yet; nothing committed.

Colours: soulbound violet (0.68, 0.42, 1.00), was red, BoE/BoU gold (1.00, 0.80, 0.10), account blue (0.25, 0.75, 1.00). Icon top-right; size per style (sparkle 55%, lock 42%, shard 40%, dot 26% of button width). Trading wash red (0.95, 0.10, 0.10, 0.45).

## 1. Probe

- [x] **Probe addon:** `probe/BMProbe`, `/bmp` saves every bag/bank slot's container info, `C_Item.IsBound`, `bindType`, binding tooltip lines, the bind constants and `Enum.ItemBind`, and Bagnon's classes and a sample button to `BMProbeDB`; `/bmp icons` shows candidate corner icons for a screenshot (2026-12-04)
- [ ] **Run on Forever:** bags open in Bagnon, a few BoE and soulbound items, `/bmp`, `/bmp icons` + screenshot, `/reload` (maintainer)
- [ ] **Read the results:** confirm `isBound` and `bindType` values, which icons render, Bagnon class names

## 2. MVP

- [x] **Skeleton:** TOC `## Interface: 11509, 16001`, `.luacheckrc`, `.pkgmeta`, `scripts/test.sh`, `scripts/install.sh`, `scripts/package.py`, README, CHANGELOG (2026-12-04)
- [x] **Classify (`Bind.lua`):** soulbound / account / BoE / BoU / none from `isBound` + `bindType`, tooltip-data fallback, secret-value guards; offline items marked only when the item type decides it (BoP, account) (2026-12-04)
- [x] **Marks (`Marks.lua`):** corner icon + 2 px coloured border per state, fade soulbound (never / trading / always), own textures only (2026-12-04)
  Decision: "trading" = Auction House, trade window and mailbox, not vendors: soulbound items can still be sold to a vendor, so fading them there would hide what you want to sell. Default: trading
- [x] **Bagnon adapter:** hook `Bagnon.Item.UpdateBorder`, also when Bagnon loads after us; Bagnon_Bank is load-on-demand and uses the same classes (2026-12-04)
- [x] **Blizzard bags adapter:** Mainline container frames (`UpdateItems`) and Classic `ContainerFrame_Update` (2026-12-04)
- [x] **Slash:** `/bm` status, `/bm on|off`, `/bm fade never|trading|always`, `/bm icons|borders`, `/bm soulbound|boe|account` toggles (2026-12-04)
- [x] **Tests:** `tests/bind.lua` (states, offline, unloaded items, secrets), `tests/marks.lua` (Bagnon hook, fade with Bagnon's search alpha, toggles, retry, Blizzard Mainline bags), all pass under fengari; probe smoke-tested with mocks. luacheck not installed locally, runs in CI later (2026-12-04)
- [x] **Installed:** `scripts/install.sh --probe` copied BindMark and BMProbe to the Forever AddOns folder (2026-12-04)
- [x] **In-game check on Forever:** maintainer tested, works fine in Bagnon (2026-12-05). Probe data (`/bmp` + `/reload`) still not saved
- [x] **Soulbound look:** lock felt too restrictive; built `/bm icon lock|shard|sparkle|dot|none` and `/bm edge line|glow|pulse|none` (glow = `UI-ActionButton-Border` additive, clipped to the button). Defaults: sparkle + glow; soulbound is now violet (0.68, 0.42, 1.00). Tests pass, installed (2026-12-05)
- [x] **Red wash at trading windows:** `/bm trading red|fade|both|off` (default red) at mailbox, AH and trade; `/bm fade` toggles fading everywhere; 0.1 settings migrate (2026-12-05)
- [ ] **Try the looks in-game:** from the settings page; check each icon and edge (any blank icon = texture missing on Forever), red wash at the mailbox; pick defaults (maintainer)

## 3. More places

- [ ] **Blizzard bank** (Forever's bank panel; only matters without Bagnon)
- [ ] **Loot window:** BoP vs BoE marker before looting
- [ ] **Merchant buyback:** decide if buyback rows need marks
- [ ] **Character panel:** skipped; equipped items are always bound, so marks there add nothing

- [x] **Item locking: dropped (2026-12-06):** maintainer uses Polestar, whose QoL "keep" mark (Ctrl+Alt-click) already covers it: never sold/deleted by Polestar, warns in chat at a merchant. Polestar draws its lock bottom-left in Blizzard bags, Baganator, BagSmith (top-right in EllesmereUI), not in Bagnon; BindMark's icon is top-right, so no overlap

## 4. Settings

- [x] **Options page:** `Options.lua`, one canvas page on every client (native vertical layout has no room for a preview): live preview of 5 sample items, button rows for icon / edge / trading look, checkboxes for enable, fade everywhere, the four kinds; addon compartment (left settings, right on/off); `/bm` opens it, `/bm status|help`. `tests/options.lua` passes, installed (2026-12-05)
- [x] **Check the page in-game:** maintainer: "works very well" (2026-12-05)
- [ ] **Colour pickers:** not built yet; add if wanted
- [ ] **Icon choice:** pick defaults after trying the looks in-game (replaces the probe screenshot)

## 5. Release

- [x] **Fix: red wash stayed after closing the mailbox:** bags close with the mailbox, and hidden buttons weren't refreshed; now their wash/fade update directly (`Marks.UpdateEffects`), test added (2026-12-05)
- [x] **Lint:** first CI run found one long line in the probe; fixed (2026-12-05)
- [x] **GitHub:** public repo https://github.com/jlblancolb/bind-mark, CI from RecipeScout (luacheck + tests + ZIP, attaches ZIP to releases tagged `v<version>`). gh's active account is the work one; use `GH_TOKEN=$(gh auth token -u jlblancolb)` (2026-12-05)
- [x] **Fix 2: wash still stayed (maintainer, 2026-12-05):** likely Forever doesn't fire `MAIL_CLOSED`; now also closed by `PLAYER_INTERACTION_MANAGER_FRAME_HIDE` (MailInfo/Auctioneer/TradePartner) and `OnHide` of MailFrame/TradeFrame/AuctionFrame/AuctionHouseFrame; `/bm status` lists open trading windows (2026-12-05)
- [x] **Fix 3: "BindMark has been blocked" using a scroll in combat (maintainer screenshot, 2026-12-05):** Bagnon's item buttons are protected; marks were frames anchored to them, created when Bagnon redrew a slot in combat. Marks are now textures on the button only (glow cropped by tex coords instead of a clipping frame, pulse animation on the texture); test asserts no frames are created (2026-12-05)
- [x] **Confirm in-game:** scroll in combat works (maintainer, 2026-12-06)
- [x] **Fix 4: warning sometimes while levelling professions (maintainer, 2026-12-06):** refreshes (new item info, trading windows, settings) called Bagnon's `UpdateBorder` from our own code, so Bagnon's writes on the secure button carried BindMark taint. Refresh now redraws only our marks from `button.info`; test asserts Bagnon's update isn't run. `ADDON_ACTION_BLOCKED/FORBIDDEN` blamed on BindMark are kept (last 10) in `BindMarkDB.blocked`, shown in `/bm status` (2026-12-06)
- [x] **Still blocked after fix 4 (maintainer, 2026-12-09):** `BindMarkDB.blocked` has 4 × "forbidden UNKNOWN()" (12-07 ×3 while levelling professions, 12-09 pulling The Baron), none in combat or at a trading window. Per Polestar's notes (Core/Init.lua), Forever names the blocked function UNKNOWN() when the caller is an anonymous function: our own code is likely on the stack. Now each record keeps the call stack (`debugstack` inside the event, which fires inside the blocked call) (2026-12-09)
- [x] **Read the stack (2026-12-09):** "forbidden PurchaseBankTab()": opening the bank, Blizzard's BankFrame OnShow → SelectDefaultTab → SetTab → PurchaseFirstSlot → PurchaseBankTab ran tainted by BindMark (Camelot/BankFrame.lua:204). BindMark never touches the bank frame directly
- [x] **Fix 5 (2026-12-09), matching Polestar's proven pattern:** bag frames read from `ContainerFrameContainer.ContainerFrames` instead of calling `ContainerFrameUtil_EnumerateContainerFrames()` from our code; marks kept in a weak side table (`Marks.Of`), nothing written into button tables (test asserts it); `GetBagID` via pcall; stack record keeps 16 lines so the caller of a Show is visible
- [ ] **Confirm at the bank and over a few sessions** (maintainer); if a block comes back, read the stack again
  Polestar practices to consider (from its source): write nothing into Blizzard/button tables (keep marks in a weak side table), make frames with no parent then SetParent (gamepad UI hooks CreateFrame), slash commands taint with the gamepad UI
- [ ] **Confirm the mailbox fix in-game** (maintainer; if it still stays, `/bm status` after closing shows which window BindMark thinks is open), then tag `v0.1.0` and publish the GitHub release
- [x] **GitHub issue forms:** bug report and feature request, same layout in all four addons (2026-12-11)
- [ ] **Logo and description:** `media/icon.svg` → 512/400 px PNGs (a few candidates to pick from), `media/curseforge-description.md`
- [ ] **Screenshots:** settings page with the preview, Bagnon bags with marks, bags at the mailbox with the red wash (maintainer takes them, agent crops)
- [ ] **CurseForge project:** create it, then add the GitHub webhook to `curseforge.com/api/projects/<id>/package` with the same account API token as the other addons (maintainer)
  Lesson from RecipeScout: set up the webhook before pushing the first tag; then tag `v0.1.0` once, so CurseForge doesn't package an earlier tag as well
