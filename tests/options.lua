-- Settings page: built on ADDON_LOADED, buttons and checkboxes change settings, preview and controls follow.
local M = dofile("tests/support/mocks.lua")
M.Install()
local Equal = M.Equal

local opened, combat = nil, false
_G.Settings = {
    RegisterCanvasLayoutCategory = function(frame, name)
        return { frame = frame, name = name, GetID = function() return 42 end }
    end,
    RegisterAddOnCategory = function(category) M.category = category end,
    OpenToCategory = function(id) opened = id end,
}
_G.InCombatLockdown = function() return combat end
_G.GameTooltip = { SetOwner = function() end, SetText = function() end, AddLine = function() end,
    Show = function() end, Hide = function() end }

-- Record every frame created so the test can find the page's controls.
local frames = {}
_G.CreateFrame = function(kind, _, _, template)
    local frame = M.Frame()
    frame.kind, frame.template = kind, template
    frames[#frames + 1] = frame
    return frame
end

local ns = M.Load({ "Bind.lua", "Marks.lua", "BindMark.lua", "Options.lua" })
local Marks = ns.Marks
local OnEvent = ns.eventFrame.scripts.OnEvent
OnEvent(nil, "ADDON_LOADED", "BindMark")
Equal(M.category.name, "BindMark", "page registered")

local function Button(text)
    for _, frame in ipairs(frames) do
        if frame.template == "UIPanelButtonTemplate" and frame.text == text then return frame end
    end
end
local checks = {}
for _, frame in ipairs(frames) do
    if frame.template == "UICheckButtonTemplate" then checks[#checks + 1] = frame end
end
Equal(#checks, 6, "enable, fade everywhere, four kinds")

-- Defaults highlighted; the preview draws real marks.
Equal(Button("Sparkle").highlight, true, "sparkle selected")
Equal(Button("Lock").highlight, false, "lock not selected")
Equal(Button("Soft glow").highlight, true, "glow selected")
Equal(Button("Red wash").highlight, true, "red wash selected")
Equal(checks[1].checked, true, "enabled checked")
Equal(checks[2].checked, false, "fade everywhere unchecked")
Equal(checks[3].checked, true, "soulbound checked")

-- Preview samples: frames whose BindMark was created by Marks.Apply.
local samples = {}
for _, frame in ipairs(frames) do
    if Marks.Of(frame) then samples[#samples + 1] = frame end
end
Equal(#samples, 4, "four marked samples (the tradeable one stays plain)")
Equal(Marks.Of(samples[1]).state, "soulbound", "soulbound sample")
Equal(Marks.Of(samples[1]).wash.shown, false, "plain soulbound: no wash")
Equal(Marks.Of(samples[4]).wash.shown, true, "mailbox sample washed")

-- Clicking a choice changes the setting and the preview.
Button("Lock"):Click()
Equal(BindMarkDB.icon, "lock", "icon set from page")
Equal(Button("Lock").highlight, true, "lock highlighted")
Equal(Button("Sparkle").highlight, false, "sparkle unhighlighted")
Equal(Marks.Of(samples[1]).icon.file, "Interface\\LFGFrame\\UI-LFG-ICON-LOCK", "preview follows")
Button("Pulsing glow"):Click()
Equal(Marks.Of(samples[1]).pulse.playing, true, "preview pulses")
Button("Fade"):Click()
Equal(samples[4].alpha, 0.35, "mailbox sample faded")
Equal(Marks.Of(samples[4]).wash.shown, false, "fade only: no wash")
Equal(samples[1].alpha, 1, "plain sample not faded")

-- Checkboxes: top-level and settings.show keys.
checks[2].checked = true
checks[2]:Click()
Equal(BindMarkDB.fadeAlways, true, "fade everywhere from page")
Equal(samples[1].alpha, 0.35, "preview fades everywhere")
checks[3].checked = false
checks[3]:Click()
Equal(BindMarkDB.show.soulbound, false, "soulbound marks off from page")
Equal(BindMarkDB.fadeAlways, true, "top-level untouched")

-- /bm changes show on the page.
ns.Command("icon dot")
Equal(Button("Dot").highlight, true, "slash updates page")
ns.Command("soulbound")
Equal(checks[3].checked, true, "slash updates checkbox")

-- /bm opens the page; in combat it waits.
ns.Command("")
Equal(opened, 42, "opened")
opened, combat = nil, true
ns.Command("settings")
Equal(opened, nil, "not in combat")
combat = false
OnEvent(nil, "PLAYER_REGEN_ENABLED")
Equal(opened, 42, "opened after combat")

-- Compartment: left opens, right toggles.
opened = nil
BindMark_OnAddonCompartmentClick(nil, "LeftButton")
Equal(opened, 42, "compartment opens")
BindMark_OnAddonCompartmentClick(nil, "RightButton")
Equal(BindMarkDB.enabled, false, "compartment turns off")
Equal(checks[1].checked, false, "page follows")
Equal(Marks.Of(samples[1]).icon.shown, false, "preview off too")

print("options: ok")
