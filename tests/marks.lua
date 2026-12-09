-- Marks, settings, Bagnon hook, fading and /bm tests.
local M = dofile("tests/support/mocks.lua")
M.Install()
local Equal = M.Equal

local function Link(id) return "|cffffffff|Hitem:" .. id .. "::::::::60:::::|h[Item " .. id .. "]|h|r" end
M.items[Link(1)] = 1 -- BoP
M.items[Link(2)] = 2 -- BoE
M.items[Link(4)] = 0 -- nothing
M.items[Link(7)] = 7 -- account
M.atlases["coin-gold"] = true

-- A fake Bagnon: class table with UpdateBorder that sets alpha like the real one (search fade).
local Item = {}
Item.__index = Item
function Item:UpdateBorder()
    self.bagnonUpdates = (self.bagnonUpdates or 0) + 1
    self:SetAlpha(self.searched and 1 or 0.3)
end
function Item:IsCached() return self.cached end
_G.Bagnon = { Item = Item }

local function BagnonButton(link, isBound, cached)
    local button = setmetatable(M.Frame(37), Item)
    button.info = { itemID = 1, hyperlink = link, isBound = isBound }
    button.bag, button.id, button.searched, button.cached = 0, 1, true, cached
    return button
end

local ns = M.Load({ "Bind.lua", "Marks.lua", "BindMark.lua" })
local Marks = ns.Marks
local OnEvent = ns.eventFrame.scripts.OnEvent
OnEvent(nil, "ADDON_LOADED", "BindMark")
Equal(type(BindMarkDB), "table", "saved settings created")
Equal(BindMarkDB.icon, "sparkle", "default icon")
Equal(BindMarkDB.edge, "glow", "default edge")
Equal(BindMarkDB.trading, "red", "default trading")
Equal(BindMarkDB.show.boe, true, "default boe")
OnEvent(nil, "PLAYER_LOGIN")
Equal(ns.HookBagnon(), false, "Bagnon hooked once")

-- Saved settings keep their values and gain new defaults; bad values reset.
local loaded = ns.LoadSettings({ icon = "dot", show = { boe = false }, edge = "wobbly", trading = "maybe" })
Equal(loaded.icon, "dot", "kept icon")
Equal(loaded.show.boe, false, "kept boe")
Equal(loaded.show.soulbound, true, "new default soulbound")
Equal(loaded.edge, "glow", "bad edge reset")
Equal(loaded.trading, "red", "bad trading reset")
-- 0.1 settings migrate.
local old = ns.LoadSettings({ icons = false, borders = false, fade = "always" })
Equal(old.icon, "none", "icons off → icon none")
Equal(old.edge, "none", "borders off → edge none")
Equal(old.fadeAlways, true, "fade always migrated")
Equal(old.fade, nil, "old fade removed")
Equal(ns.LoadSettings({ fade = "never" }).trading, "off", "fade never → trading off")
Equal(ns.LoadSettings({ icons = true, borders = true, fade = "trading" }).icon, "sparkle", "old defaults → new defaults")
BindMarkDB = ns.LoadSettings({})

-- Soulbound in Bagnon, defaults: violet sparkle + glow, no line, no wash or fade outside trading.
-- Marks are textures only: no frames on the (protected) item button, so marking works in combat.
local soulbound = BagnonButton(Link(1), true)
-- Fields the mocks keep for themselves: a texture count, Bagnon's update count.
local MOCK_FIELDS = { textures = true, bagnonUpdates = true }
local function Fields(button)
    local count = 0
    for key in pairs(button) do if not MOCK_FIELDS[key] then count = count + 1 end end
    return count
end
local fieldsBefore = Fields(soulbound)
local framesBefore = M.framesCreated
soulbound:UpdateBorder()
Equal(M.framesCreated, framesBefore, "no frames created on the item button")
Equal(Fields(soulbound), fieldsBefore, "nothing written into the button's table")
local mark = Marks.Of(soulbound)
Equal(mark ~= nil, true, "soulbound marked")
Equal(mark.state, "soulbound", "state")
Equal(mark.icon.shown, true, "icon shown")
Equal(mark.icon.file, "Interface\\Cooldown\\star4", "sparkle file")
Equal(mark.icon.blend, "ADD", "sparkle additive")
Equal(mark.icon.vertex[1], 0.68, "sparkle tinted violet")
Equal(mark.icon.w, 20, "sparkle size from button width")
Equal(mark.glow.shown, true, "glow shown")
Equal(math.floor(mark.glow.coords[1] * 1000 + 0.5), 209, "glow cropped to the button")
Equal(mark.glow.vertex[3], 1.00, "glow violet")
Equal(mark.pulse.playing, false, "glow not pulsing")
Equal(mark.edges[1].shown, false, "no line border")
Equal(mark.wash.shown, false, "no wash")
Equal(soulbound.alpha, 1, "not faded")

-- Icon and edge styles.
ns.Command("icon lock")
Equal(mark.icon.file, "Interface\\LFGFrame\\UI-LFG-ICON-LOCK", "lock file fallback")
Equal(mark.icon.vertex[1], 1, "lock untinted")
Equal(mark.icon.blend, "BLEND", "lock normal blend")
Equal(mark.icon.w, 16, "lock size")
ns.Command("icon shard")
Equal(mark.icon.file, "Interface\\Icons\\INV_Misc_Gem_Amethyst_02", "soul shard")
Equal(mark.icon.coords[1], 0.08, "shard cropped")
ns.Command("icon dot")
Equal(mark.icon.coords[1], 0, "crop reset")
Equal(mark.icon.vertex[2], 0.42, "dot tinted")
ns.Command("icon none")
Equal(mark.icon.shown, false, "no icon")
ns.Command("icon bogus")
Equal(BindMarkDB.icon, "none", "bad icon ignored")
ns.Command("edge line")
Equal(mark.edges[1].shown, true, "line shown")
Equal(mark.edges[1].color[1], 0.68, "line violet")
Equal(mark.glow.shown, false, "glow hidden with line")
ns.Command("edge pulse")
Equal(mark.glow.shown, true, "pulse glows")
Equal(mark.pulse.playing, true, "pulsing")
ns.Command("edge none")
Equal(mark.glow.shown, false, "no glow")
Equal(mark.pulse.playing, false, "pulse stopped")
Equal(mark.edges[1].shown, false, "no line")
ns.Command("icon sparkle")
ns.Command("edge glow")

-- BoE uses the atlas when the client has it (lock and shard styles); sparkle is tinted gold.
local boe = BagnonButton(Link(2), false)
boe:UpdateBorder()
Equal(Marks.Of(boe).state, "boe", "boe state")
Equal(Marks.Of(boe).icon.vertex[2], 0.80, "boe sparkle gold")
ns.Command("icon shard")
Equal(Marks.Of(boe).icon.atlas, "coin-gold", "boe atlas with shard style")
ns.Command("icon sparkle")

-- Nothing to mark: no frames created at all.
local plain = BagnonButton(Link(4), false)
plain:UpdateBorder()
Equal(Marks.Of(plain), nil, "plain item untouched")

-- Account.
local account = BagnonButton(Link(7), true)
account:UpdateBorder()
Equal(Marks.Of(account).state, "account", "account state")

-- Offline Bagnon view: isBound is ignored, BoP still marked, BoE not.
local offlineBoE = BagnonButton(Link(2), false, true)
offlineBoE:UpdateBorder()
Equal(Marks.Of(offlineBoE), nil, "offline BoE unmarked")
local offlineBoP = BagnonButton(Link(1), nil, true)
offlineBoP:UpdateBorder()
Equal(Marks.Of(offlineBoP).state, "soulbound", "offline BoP marked")

-- Item reused for another item: marks follow.
soulbound.info = { itemID = 2, hyperlink = Link(2), isBound = false }
soulbound:UpdateBorder()
Equal(Marks.Of(soulbound).state, "boe", "reused button")
soulbound.info = { }
soulbound:UpdateBorder()
Equal(Marks.Of(soulbound).icon.shown, false, "empty slot hides icon")
Equal(Marks.Of(soulbound).edges[1].shown, false, "empty slot hides border")
soulbound.info = { itemID = 1, hyperlink = Link(1), isBound = true }
soulbound:UpdateBorder()

-- Default trading look: red wash on soulbound at the mailbox, no fade; BoE untouched.
OnEvent(nil, "MAIL_SHOW")
Equal(Marks.Of(soulbound).wash.shown, true, "soulbound washed at mail")
Equal(soulbound.alpha, 1, "red only: no fade")
Equal(Marks.Of(boe).wash.shown, false, "boe not washed")
OnEvent(nil, "MAIL_CLOSED")
Equal(Marks.Of(soulbound).wash.shown, false, "wash gone after mail")
-- No MAIL_CLOSED (newer clients): the interaction manager's HIDE closes it, or MailFrame hiding.
OnEvent(nil, "MAIL_SHOW")
Equal(Marks.Of(soulbound).wash.shown, true, "washed at mail")
OnEvent(nil, "PLAYER_INTERACTION_MANAGER_FRAME_HIDE", 17)
Equal(Marks.Of(soulbound).wash.shown, false, "interaction HIDE closes mail")
OnEvent(nil, "PLAYER_INTERACTION_MANAGER_FRAME_SHOW", 21)
Equal(Marks.Of(soulbound).wash.shown, true, "interaction SHOW opens the auction house")
OnEvent(nil, "PLAYER_INTERACTION_MANAGER_FRAME_HIDE", 5)
Equal(Marks.Of(soulbound).wash.shown, true, "other interactions ignored")
OnEvent(nil, "PLAYER_INTERACTION_MANAGER_FRAME_HIDE", 21)
Equal(Marks.Of(soulbound).wash.shown, false, "auction closed")
_G.MailFrame = M.Frame()
ns.HookTradingFrames()
ns.HookTradingFrames()
OnEvent(nil, "MAIL_SHOW")
MailFrame.scripts.OnHide(MailFrame)
Equal(Marks.Of(soulbound).wash.shown, false, "MailFrame hiding closes mail")
ns.Command("status")
Equal(M.printed[#M.printed], "|cffd9b84aBindMark|r open trading windows: none", "status lists open windows")

-- Bags close together with the mailbox: hidden buttons lose the wash (and fade) too.
ns.Command("trading both")
OnEvent(nil, "MAIL_SHOW")
Equal(soulbound.alpha, 0.35, "faded at mail")
soulbound.visible, boe.visible = false, false
OnEvent(nil, "MAIL_CLOSED")
Equal(Marks.Of(soulbound).wash.shown, false, "hidden button: wash gone after mail")
Equal(soulbound.alpha, 1, "hidden button: fade undone")
Equal(Marks.Of(boe).wash.shown, false, "hidden boe untouched")
soulbound.visible, boe.visible = true, true
ns.Command("trading red")
-- Wash works with soulbound marks hidden too.
ns.Command("soulbound")
OnEvent(nil, "TRADE_SHOW")
Equal(Marks.Of(soulbound).wash.shown, true, "washed with marks off")
Equal(Marks.Of(soulbound).icon.shown, false, "marks still off")
OnEvent(nil, "TRADE_CLOSED")
ns.Command("soulbound")
ns.Command("trading both")
OnEvent(nil, "AUCTION_HOUSE_SHOW")
Equal(Marks.Of(soulbound).wash.shown, true, "both: wash")
Equal(soulbound.alpha, 0.35, "both: fade")
OnEvent(nil, "AUCTION_HOUSE_CLOSED")
ns.Command("trading off")
OnEvent(nil, "MAIL_SHOW")
Equal(Marks.Of(soulbound).wash.shown, false, "off: no wash")
Equal(soulbound.alpha, 1, "off: no fade")
OnEvent(nil, "MAIL_CLOSED")
ns.Command("trading bogus")
Equal(BindMarkDB.trading, "off", "bad trading ignored")

-- Fading at the Auction House: soulbound fades (on top of Bagnon's alpha), BoE doesn't; closing restores.
ns.Command("trading fade")
OnEvent(nil, "AUCTION_HOUSE_SHOW")
Equal(soulbound.alpha, 0.35, "soulbound faded at AH")
Equal(boe.alpha, 1, "boe not faded")
OnEvent(nil, "MAIL_SHOW")
OnEvent(nil, "AUCTION_HOUSE_CLOSED")
Equal(soulbound.alpha, 0.35, "still faded while mail open")
OnEvent(nil, "MAIL_CLOSED")
Equal(soulbound.alpha, 1, "restored")
soulbound.searched = false
soulbound:UpdateBorder()
Equal(soulbound.alpha, 0.3, "Bagnon search fade kept")
local bagnonUpdates = soulbound.bagnonUpdates
OnEvent(nil, "TRADE_SHOW")
Equal(soulbound.alpha, 0.3 * 0.35, "search and soulbound fade multiply")
Equal(soulbound.bagnonUpdates, bagnonUpdates, "refresh never runs Bagnon's own update (taint)")
OnEvent(nil, "TRADE_CLOSED")
soulbound.searched = true
soulbound:UpdateBorder()

-- Hidden buttons aren't redrawn by the bag addon, but their fade still follows.
soulbound.visible = false
ns.Command("fade")
Equal(soulbound.alpha, 0.35, "hidden button: fade follows")
soulbound.visible = true
ns.RefreshAll()
Equal(soulbound.alpha, 0.35, "fade always")
Equal(BindMarkDB.fadeAlways, true, "fade toggled on")
ns.Command("fade")
Equal(soulbound.alpha, 1, "fade off")

-- Toggles.
ns.Command("soulbound")
Equal(Marks.Of(soulbound).icon.shown, false, "soulbound marks off")
Equal(Marks.Of(boe).icon.shown, true, "boe still on")
ns.Command("soulbound")
ns.Command("fade")
ns.Command("off")
Equal(Marks.Of(soulbound).icon.shown, false, "off hides marks")
Equal(soulbound.alpha, 1, "off undoes fade")
ns.Command("on")
Equal(Marks.Of(soulbound).icon.shown, true, "on again")
Equal(soulbound.alpha, 0.35, "fade again")
ns.Command("help")
Equal(M.printed[#M.printed]:find("/bm settings") ~= nil, true, "help lists commands")
ns.Command("")
Equal(M.printed[#M.printed]:find("full game restart") ~= nil, true, "no Options.lua: restart hint")

-- Unloaded item queues one retry; GET_ITEM_INFO_RECEIVED refreshes.
ns.Command("fade")
local later = BagnonButton(Link(99), false)
later:UpdateBorder()
Equal(Marks.Of(later), nil, "unloaded: nothing yet")
Equal(type(M.timer), "function", "retry queued")
M.items[Link(99)] = 2
local timer = M.timer
M.timer = nil
timer()
Equal(Marks.Of(later).state, "boe", "marked after load")

-- Blizzard Mainline bags: hook each container frame's UpdateItems.
local itemButton = M.Frame(37)
itemButton.id = 3
function itemButton:GetBagID() return 1 end
local container = M.Frame(200)
function container:UpdateItems() end
function container:EnumerateValidItems()
    local done = false
    return function() if not done then done = true return 1, itemButton end end
end
_G.ContainerFrameContainer = { ContainerFrames = { container } }
Equal(ns.HookBlizzard(), "mainline", "mainline hook")
M.container["1:3"] = { hyperlink = Link(1), isBound = true }
container:UpdateItems()
Equal(Marks.Of(itemButton).state, "soulbound", "blizzard soulbound")
ns.Command("fade")
Equal(itemButton.alpha, 0.35, "blizzard faded")
ns.Command("fade")
Equal(itemButton.alpha, 1, "blizzard restored")
ns.Command("trading red")
OnEvent(nil, "MAIL_SHOW")
Equal(Marks.Of(itemButton).wash.shown, true, "blizzard washed at mail")
OnEvent(nil, "MAIL_CLOSED")

-- Blocked actions blamed on BindMark are recorded, others ignored; /bm status shows the last one.
_G.InCombatLockdown = function() return true end
OnEvent(nil, "ADDON_ACTION_BLOCKED", "OtherAddon", "CastSpell")
Equal(BindMarkDB.blocked, nil, "other addons ignored")
OnEvent(nil, "ADDON_ACTION_FORBIDDEN", "BindMark", "UseContainerItem()")
Equal(BindMarkDB.blocked[1]:find("forbidden UseContainerItem%(%) in combat") ~= nil, true, "recorded")
-- With debugstack, the call stack is kept (minus our own recorder lines and the AddOns prefix).
_G.debugstack = function()
    return "Interface/AddOns/BindMark/BindMark.lua:300: in function 'RecordBlocked'\n"
        .. "    Interface/AddOns/BindMark/Marks.lua:150: in function 'Apply'\n"
        .. "    Interface/AddOns/BindMark/BindMark.lua:70: in function 'Decorate'\n"
end
OnEvent(nil, "ADDON_ACTION_FORBIDDEN", "BindMark", "UNKNOWN()")
Equal(BindMarkDB.blocked[1]:find(":: BindMark/Marks.lua:150: in function 'Apply' | BindMark/BindMark.lua:70", 1, true) ~= nil,
    true, "stack recorded")
_G.debugstack = nil
for _ = 1, 12 do OnEvent(nil, "ADDON_ACTION_BLOCKED", "BindMark", "x") end
Equal(#BindMarkDB.blocked, 10, "keeps the last ten")
ns.Command("status")
Equal(M.printed[#M.printed]:find("last blocked action") ~= nil, true, "status shows it")

print("marks: ok")
