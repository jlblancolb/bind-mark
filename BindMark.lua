-- BindMark.lua: settings, bag hooks (Bagnon, Blizzard bags), events and /bm.
local addonName, ns = ...

local Bind, Marks = ns.Bind, ns.Marks
local isSecret = issecretvalue or function() return false end

local DEFAULTS = {
    enabled = true,
    icon = "sparkle", -- corner icon: lock, shard, sparkle, dot, none
    edge = "glow", -- line, glow, pulse, none
    trading = "red", -- soulbound at the Auction House, trade and mail: red, fade, both, off
    fadeAlways = false, -- fade soulbound everywhere, so tradeable items stand out
    show = { soulbound = true, boe = true, bou = true, account = true },
}
ns.DEFAULTS = DEFAULTS

local settings -- BindMarkDB once loaded
local trading = {} -- open windows where soulbound items can't go: auction, trade, mail
local buttons = setmetatable({}, { __mode = "k" }) -- every button we decorated → refresh function

local function Print(message)
    DEFAULT_CHAT_FRAME:AddMessage("|cffd9b84aBindMark|r " .. message)
end
ns.Print = Print

function ns.Settings() return settings end

-- Copies missing defaults into saved settings (one level of nesting is enough).
local TRADING_NAMES = { red = "red wash", fade = "fade", both = "red wash + fade", off = "nothing" }

function ns.LoadSettings(saved)
    saved = type(saved) == "table" and saved or {}
    -- Settings from 0.1 (booleans icons/borders, fade never|trading|always).
    if saved.icons == false and saved.icon == nil then saved.icon = "none" end
    if saved.borders == false and saved.edge == nil then saved.edge = "none" end
    if saved.fade == "always" and saved.fadeAlways == nil then saved.fadeAlways = true end
    if saved.fade == "never" and saved.trading == nil then saved.trading = "off" end
    saved.icons, saved.borders, saved.fade = nil, nil, nil
    for key, value in pairs(DEFAULTS) do
        if type(value) == "table" then
            saved[key] = type(saved[key]) == "table" and saved[key] or {}
            for subKey, subValue in pairs(value) do
                if saved[key][subKey] == nil then saved[key][subKey] = subValue end
            end
        elseif saved[key] == nil then
            saved[key] = value
        end
    end
    if not Marks.ICONS[saved.icon] then saved.icon = DEFAULTS.icon end
    if not Marks.EDGES[saved.edge] then saved.edge = DEFAULTS.edge end
    if not TRADING_NAMES[saved.trading] then saved.trading = DEFAULTS.trading end
    settings = saved
    return saved
end

-- What happens to soulbound items right now: { fade = bool, wash = bool }.
-- atTrading: as if a trading window were open (the settings preview).
function ns.SoulboundEffects(atTrading)
    local open = atTrading or next(trading) ~= nil
    local mode = settings.trading
    return {
        fade = settings.fadeAlways or (open and (mode == "fade" or mode == "both")),
        wash = open and (mode == "red" or mode == "both"),
    }
end

local retryQueued = false
local function QueueRetry()
    if retryQueued or not C_Timer then return end
    retryQueued = true
    C_Timer.After(0.5, function()
        retryQueued = false
        ns.RefreshAll()
    end)
end

-- Classifies and marks one button. baseAlpha: the alpha the bag addon just set (Bagnon), or nil.
function ns.Decorate(button, item, baseAlpha)
    if not settings then return end
    local state, pending = nil, false
    if item then state, pending = Bind.Classify(item) end
    if pending then QueueRetry() end
    Marks.Apply(button, state, settings, state == "soulbound" and ns.SoulboundEffects() or nil, baseAlpha)
end

-- Bagnon ------------------------------------------------------------------------------------------

local function BagnonItem(button)
    local info = button.info
    if type(info) ~= "table" or not info.itemID or not info.hyperlink then return nil end
    local cached = type(button.IsCached) == "function" and button:IsCached()
    if cached then return { link = info.hyperlink } end -- offline view: bind status unknown
    return { link = info.hyperlink, isBound = info.isBound, bag = button.bag, slot = button:GetID() }
end

-- Redraws only our marks from Bagnon's last item info, without running Bagnon's code: running another
-- addon's update from our own code (a timer, an event) taints whatever it writes on the secure item
-- button, and the game then blocks using that item and blames BindMark.
local function RefreshBagnonButton(button)
    local mark = Marks.Of(button)
    ns.Decorate(button, BagnonItem(button), mark and mark.baseAlpha or button:GetAlpha())
end

local function UpdateBagnonButton(button)
    buttons[button] = RefreshBagnonButton
    ns.Decorate(button, BagnonItem(button), button:GetAlpha())
end

local bagnonHooked = false
function ns.HookBagnon()
    local bagnon = _G.Bagnon
    if bagnonHooked or type(bagnon) ~= "table" or type(bagnon.Item) ~= "table" then return false end
    if type(rawget(bagnon.Item, "UpdateBorder")) ~= "function" then return false end
    hooksecurefunc(bagnon.Item, "UpdateBorder", UpdateBagnonButton)
    bagnonHooked = true
    return true
end

-- Blizzard bags -----------------------------------------------------------------------------------

local function BlizzardItem(bag, slot)
    if not (C_Container and C_Container.GetContainerItemInfo) then return nil end
    local info = C_Container.GetContainerItemInfo(bag, slot)
    if type(info) ~= "table" or not info.hyperlink then return nil end
    return { link = info.hyperlink, isBound = info.isBound, bag = bag, slot = slot }
end

local function UpdateBlizzardButton(button, bag, slot)
    buttons[button] = function() UpdateBlizzardButton(button, bag, slot) end
    ns.Decorate(button, BlizzardItem(bag, slot), nil)
end

-- Mainline: each container frame (and the combined bag) has UpdateItems and EnumerateValidItems.
local function UpdateMainlineFrame(frame)
    if type(frame.EnumerateValidItems) ~= "function" then return end
    for _, button in frame:EnumerateValidItems() do
        local ok, bag = false, nil
        if type(button.GetBagID) == "function" then ok, bag = pcall(button.GetBagID, button) end
        bag = ok and type(bag) == "number" and bag or nil
        local slot = button:GetID()
        if bag and slot and not isSecret(bag) then UpdateBlizzardButton(button, bag, slot) end
    end
end

local hookedFrames = {}
local function HookMainlineFrame(frame)
    if hookedFrames[frame] or type(frame) ~= "table" or type(frame.UpdateItems) ~= "function" then return end
    hookedFrames[frame] = true
    hooksecurefunc(frame, "UpdateItems", UpdateMainlineFrame)
end

-- Classic: one global update function for every container frame.
local function UpdateClassicFrame(frame)
    local name = frame:GetName()
    local bag = frame:GetID()
    if not name then return end
    for index = 1, frame.size or 0 do
        local button = _G[name .. "Item" .. index]
        if button then UpdateBlizzardButton(button, bag, button:GetID()) end
    end
end

-- Mainline bag frames are read straight from their list, never through a Blizzard helper: calling the
-- game's code from ours can leave what it stores tainted (the bank's setup was blocked that way).
function ns.HookBlizzard()
    local list = type(_G.ContainerFrameContainer) == "table" and _G.ContainerFrameContainer.ContainerFrames
    if type(list) == "table" then
        for _, container in ipairs(list) do HookMainlineFrame(container) end
        HookMainlineFrame(_G.ContainerFrameCombinedBags)
        return "mainline"
    elseif type(ContainerFrame_Update) == "function" then
        hooksecurefunc("ContainerFrame_Update", UpdateClassicFrame)
        return "classic"
    end
    return nil
end

-- Refresh -----------------------------------------------------------------------------------------

function ns.RefreshAll()
    for button, refresh in pairs(buttons) do
        if button:IsVisible() then
            pcall(refresh, button)
        elseif settings then
            Marks.UpdateEffects(button, settings, ns.SoulboundEffects()) -- bags closed with the mailbox
        end
    end
end

-- Events ------------------------------------------------------------------------------------------

-- A trading window counts as open from its SHOW until any of three signals says it closed: its CLOSED
-- event, the interaction manager's HIDE (newer clients may skip the old CLOSED events), or its frame hiding.
local TRADING_EVENTS = {
    AUCTION_HOUSE_SHOW = { "auction", true }, AUCTION_HOUSE_CLOSED = { "auction", nil },
    TRADE_SHOW = { "trade", true }, TRADE_CLOSED = { "trade", nil },
    MAIL_SHOW = { "mail", true }, MAIL_CLOSED = { "mail", nil },
}
local TRADING_FRAMES = { MailFrame = "mail", TradeFrame = "trade", AuctionFrame = "auction",
    AuctionHouseFrame = "auction" }

local function SetTrading(key, open)
    open = open or nil
    if trading[key] == open then return end
    local wasOpen = next(trading) ~= nil
    trading[key] = open
    if (next(trading) ~= nil) ~= wasOpen then ns.RefreshAll() end
end
ns.SetTrading = SetTrading

-- Enum.PlayerInteractionType value → trading key, where the client has it.
local INTERACTIONS = {}
do
    local types = Enum and Enum.PlayerInteractionType
    if types then
        for name, key in pairs({ MailInfo = "mail", Auctioneer = "auction", TradePartner = "trade" }) do
            if types[name] then INTERACTIONS[types[name]] = key end
        end
    end
end

local hookedTradingFrames = {}
function ns.HookTradingFrames()
    for name, key in pairs(TRADING_FRAMES) do
        local frame = _G[name]
        if type(frame) == "table" and not hookedTradingFrames[name] and type(frame.HookScript) == "function" then
            hookedTradingFrames[name] = true
            frame:HookScript("OnHide", function() SetTrading(key, nil) end)
        end
    end
end

local events = CreateFrame("Frame")
ns.eventFrame = events
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("GET_ITEM_INFO_RECEIVED")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
pcall(events.RegisterEvent, events, "ADDON_ACTION_BLOCKED")
pcall(events.RegisterEvent, events, "ADDON_ACTION_FORBIDDEN")
for event in pairs(TRADING_EVENTS) do pcall(events.RegisterEvent, events, event) end
pcall(events.RegisterEvent, events, "PLAYER_INTERACTION_MANAGER_FRAME_SHOW")
pcall(events.RegisterEvent, events, "PLAYER_INTERACTION_MANAGER_FRAME_HIDE")

-- The event fires inside the blocked call, so the call stack names the code that made it; the game itself
-- only says "UNKNOWN()" for a function with no global name. Keeps the lines that matter: ours, and the
-- game's line that made the call.
local function BlockedStack()
    if type(debugstack) ~= "function" then return nil end
    local lines = {}
    for line in debugstack(3, 30, 0):gmatch("[^\n]+") do
        if not line:find("RecordBlocked") and not line:find("BlockedStack") then
            lines[#lines + 1] = line:gsub("^%s+", ""):gsub("Interface[/\\]AddOns[/\\]", "")
        end
        if #lines >= 16 then break end
    end
    return #lines > 0 and table.concat(lines, " | ") or nil
end

-- Keeps the last few actions the game blocked and blamed on BindMark, for /bm status and bug reports.
function ns.RecordBlocked(event, action)
    if not settings then return end
    settings.blocked = type(settings.blocked) == "table" and settings.blocked or {}
    local list = settings.blocked
    local open = {}
    for key in pairs(trading) do open[#open + 1] = key end
    table.insert(list, 1, string.format("%s %s %s%s%s", date and date("%Y-%m-%d %H:%M:%S") or "?",
        event == "ADDON_ACTION_FORBIDDEN" and "forbidden" or "blocked", tostring(action),
        InCombatLockdown and InCombatLockdown() and " in combat" or "",
        #open > 0 and (" at " .. table.concat(open, ", ")) or ""))
    local stack = BlockedStack()
    if stack then list[1] = list[1] .. " :: " .. stack end
    while #list > 10 do table.remove(list) end
end

events:SetScript("OnEvent", function(_, event, arg1, ...)
    if event == "ADDON_LOADED" then
        if arg1 == addonName then
            BindMarkDB = ns.LoadSettings(BindMarkDB)
            -- Options.lua is missing until a full restart after the update that added it.
            if ns.CreateSettings then ns.CreateSettings() end
        end
        ns.HookBagnon() -- Bagnon may load before or after us
        ns.HookTradingFrames() -- the auction house UI loads on demand
    elseif event == "PLAYER_LOGIN" then
        ns.HookBagnon()
        ns.HookBlizzard()
        ns.HookTradingFrames()
    elseif event == "GET_ITEM_INFO_RECEIVED" then
        QueueRetry()
    elseif event == "PLAYER_REGEN_ENABLED" then
        if ns.AfterCombat then ns.AfterCombat() end
    elseif event == "ADDON_ACTION_BLOCKED" or event == "ADDON_ACTION_FORBIDDEN" then
        if arg1 == addonName then ns.RecordBlocked(event, (...)) end
    elseif TRADING_EVENTS[event] then
        SetTrading(TRADING_EVENTS[event][1], TRADING_EVENTS[event][2])
    elseif event == "PLAYER_INTERACTION_MANAGER_FRAME_SHOW" or event == "PLAYER_INTERACTION_MANAGER_FRAME_HIDE" then
        if INTERACTIONS[arg1] then SetTrading(INTERACTIONS[arg1], event == "PLAYER_INTERACTION_MANAGER_FRAME_SHOW") end
    end
end)

-- Slash -------------------------------------------------------------------------------------------

local STATE_NAMES = { soulbound = "soulbound", boe = "Bind on Equip", bou = "Bind on Use", account = "account" }
local ICON_LIST = "lock|shard|sparkle|dot|none"
local EDGE_LIST = "line|glow|pulse|none"

local function OnOff(value) return value and "|cff40ff40on|r" or "|cffff4040off|r" end

local function Status()
    Print(string.format("%s · icon %s · edge %s · soulbound at AH/mail/trade: %s · always fade %s",
        OnOff(settings.enabled), settings.icon, settings.edge, TRADING_NAMES[settings.trading],
        OnOff(settings.fadeAlways)))
    local marks = {}
    for _, key in ipairs({ "soulbound", "boe", "bou", "account" }) do
        marks[#marks + 1] = STATE_NAMES[key] .. " " .. OnOff(settings.show[key])
    end
    Print("marks: " .. table.concat(marks, ", "))
    local open = {}
    for key in pairs(trading) do open[#open + 1] = key end
    table.sort(open)
    Print("open trading windows: " .. (#open > 0 and table.concat(open, ", ") or "none"))
    if type(settings.blocked) == "table" and settings.blocked[1] then
        Print("|cffff8040last blocked action:|r " .. settings.blocked[1] .. " (" .. #settings.blocked .. " recorded)")
    end
end
ns.Status = Status

local function Help()
    Print("|cffaaaaaa/bm settings · status · on|off · icon " .. ICON_LIST .. " · edge " .. EDGE_LIST
        .. " · trading red|fade|both|off · fade · soulbound|boe|bou|account|r")
end

-- Every change goes through here: settings page, compartment and /bm. show: key lives in settings.show.
function ns.SetSetting(key, value, show)
    if show then settings.show[key] = value else settings[key] = value end
    ns.RefreshAll()
    if ns.UpdateControls then ns.UpdateControls() end
end

local function OpenSettings()
    if ns.OpenSettings then
        ns.OpenSettings()
    else
        Print("the settings page arrives after a full game restart (WoW only loads new addon files at startup)")
    end
end

function ns.Command(message)
    local command, argument = (message or ""):lower():match("^%s*(%S*)%s*(%S*)")
    if command == "" or command == "settings" or command == "options" or command == "config" then
        OpenSettings()
        return
    elseif command == "help" then
        Help()
        return
    elseif command == "status" then
        Status()
        return
    elseif command == "on" or command == "off" then
        settings.enabled = command == "on"
    elseif command == "toggle" then
        settings.enabled = not settings.enabled
    elseif command == "icon" or command == "edge" or command == "trading" then
        local valid = (command == "icon" and Marks.ICONS) or (command == "edge" and Marks.EDGES) or TRADING_NAMES
        if not valid[argument] then
            local list = (command == "icon" and ICON_LIST) or (command == "edge" and EDGE_LIST) or "red|fade|both|off"
            Print(command .. ": " .. list)
            return
        end
        settings[command] = argument
    elseif command == "fade" then
        settings.fadeAlways = not settings.fadeAlways
    elseif settings.show[command] ~= nil then
        settings.show[command] = not settings.show[command]
    else
        Print("unknown command: " .. command)
        Help()
        return
    end
    ns.RefreshAll()
    if ns.UpdateControls then ns.UpdateControls() end
    Status()
end

SLASH_BINDMARK1 = "/bm"
SLASH_BINDMARK2 = "/bindmark"
SlashCmdList.BINDMARK = ns.Command
