-- Options.lua: settings page with a live preview, and the addon compartment entry.
-- One canvas page on every client: choices are rows of buttons, and sample items at the top show
-- the current look (the native vertical layout has no room for a preview).
local _, ns = ...

local Marks = ns.Marks
local TITLE = "BindMark"

-- { key, label, tooltip, { { value, text }, ... } }
local CHOICES = {
    { "icon", "Corner icon", "The small mark in the top-right corner of each item.",
        { { "sparkle", "Sparkle" }, { "shard", "Soul shard" }, { "lock", "Lock" }, { "dot", "Dot" },
            { "none", "None" } } },
    { "edge", "Edge", "How the item's edge shows its colour.",
        { { "glow", "Soft glow" }, { "pulse", "Pulsing glow" }, { "line", "Thin line" }, { "none", "None" } } },
    { "trading", "Soulbound at mail, AH, trade", "What soulbound items look like while the mailbox, "
        .. "Auction House or trade window is open: the places they can't go. Vendors are left alone.",
        { { "red", "Red wash" }, { "fade", "Fade" }, { "both", "Red + fade" }, { "off", "Nothing" } } },
}

-- { key, label, tooltip }; keys with show = true live in settings.show.
local CHECKS = {
    { "fadeAlways", "Fade soulbound items everywhere", "Dim soulbound items all the time, so the ones you can "
        .. "trade or sell stand out." },
}
local SHOW = {
    { "soulbound", "Soulbound" }, { "boe", "Bind on Equip" }, { "bou", "Bind on Use" }, { "account", "Account-bound" },
}

-- Sample items for the preview: { state, icon, label, at a trading window }.
local SAMPLES = {
    { "soulbound", "Interface\\Icons\\INV_Sword_04", "Soulbound" },
    { "boe", "Interface\\Icons\\INV_Chest_Chain_05", "Bind on Equip" },
    { "account", "Interface\\Icons\\INV_Misc_Bag_08", "Account" },
    { nil, "Interface\\Icons\\INV_Misc_Gem_Pearl_04", "Tradeable" },
    { "soulbound", "Interface\\Icons\\INV_Helmet_03", "Soulbound\nat the mailbox", true },
}

local category, panel
local controls = { choices = {}, checks = {} }
local preview = {}
local openAfterCombat = false

local function Tooltip(frame, title, text)
    frame:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(title)
        GameTooltip:AddLine(text, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    frame:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

local function UpdatePreview()
    local settings = ns.Settings()
    for _, sample in ipairs(preview) do
        local effects = sample.state == "soulbound" and ns.SoulboundEffects(sample.trading) or nil
        Marks.Apply(sample.button, sample.state, settings, effects, 1)
    end
end

-- Puts every control in step with the saved settings (after /bm, the compartment or a click).
function ns.UpdateControls()
    if not panel then return end
    local settings = ns.Settings()
    for key, buttons in pairs(controls.choices) do
        for value, button in pairs(buttons) do
            if settings[key] == value then button:LockHighlight() else button:UnlockHighlight() end
        end
    end
    for key, box in pairs(controls.checks) do
        local value
        if box.show then value = settings.show[key] else value = settings[key] end
        box:SetChecked(value and true or false)
    end
    UpdatePreview()
end

local function Checkbox(parent, key, label, tooltip, show)
    local box = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    box:SetSize(26, 26)
    box.show = show
    local text = parent:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    text:SetPoint("LEFT", box, "RIGHT", 4, 0)
    text:SetText(label)
    box:SetScript("OnClick", function(self)
        ns.SetSetting(key, self:GetChecked() and true or false, show)
    end)
    if tooltip then Tooltip(box, label, tooltip) end
    controls.checks[key] = box
    return box
end

local function SampleButton(parent, sample)
    local button = CreateFrame("Frame", nil, parent)
    button:SetSize(37, 37)
    local back = button:CreateTexture(nil, "BACKGROUND")
    back:SetAllPoints(button)
    back:SetColorTexture(0, 0, 0, 0.6)
    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("TOPLEFT", button, "TOPLEFT", 1, -1)
    icon:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -1, 1)
    icon:SetTexture(sample[2])
    icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    local label = parent:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    label:SetPoint("TOP", button, "BOTTOM", 0, -4)
    label:SetText(sample[3])
    preview[#preview + 1] = { button = button, state = sample[1], trading = sample[4] }
    return button
end

local function Build()
    panel = CreateFrame("Frame")
    panel.name = TITLE
    panel:Hide()
    panel:SetScript("OnShow", ns.UpdateControls)

    local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText(TITLE)
    local description = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    description:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -8)
    description:SetText("Which items in your bags are soulbound, and which you can still trade or sell.")

    local enabled = Checkbox(panel, "enabled", "Enable BindMark", "Turn off to remove every mark.")
    enabled:SetPoint("TOPLEFT", description, "BOTTOMLEFT", -2, -12)

    -- Preview: sample items drawn with the real marks.
    local previous
    for index, sample in ipairs(SAMPLES) do
        local button = SampleButton(panel, sample)
        if index == 1 then
            button:SetPoint("TOPLEFT", enabled, "BOTTOMLEFT", 30, -18)
        else
            button:SetPoint("LEFT", previous, "RIGHT", 70, 0)
        end
        previous = button
    end

    local anchor = preview[1].button
    local offsetY = -52
    for _, choice in ipairs(CHOICES) do
        local key = choice[1]
        local label = panel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
        label:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", anchor == preview[1].button and -28 or 0, offsetY)
        label:SetWidth(190)
        label:SetJustifyH("LEFT")
        label:SetText(choice[2])
        controls.choices[key] = {}
        local last
        for _, value in ipairs(choice[4]) do
            local button = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
            button:SetSize(96, 22)
            if last then
                button:SetPoint("LEFT", last, "RIGHT", 4, 0)
            else
                button:SetPoint("LEFT", label, "LEFT", 196, 0)
            end
            button:SetText(value[2])
            button:SetScript("OnClick", function() ns.SetSetting(key, value[1]) end)
            Tooltip(button, choice[2], choice[3])
            controls.choices[key][value[1]] = button
            last = button
        end
        anchor, offsetY = label, -18
    end

    for _, check in ipairs(CHECKS) do
        local box = Checkbox(panel, check[1], check[2], check[3])
        box:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", -2, -14)
        anchor = box
    end

    local marksLabel = panel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    marksLabel:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 2, -16)
    marksLabel:SetText("Mark these items")
    previous = nil
    for _, show in ipairs(SHOW) do
        local box = Checkbox(panel, show[1], show[2], nil, true)
        if previous then
            box:SetPoint("LEFT", previous, "RIGHT", 130, 0)
        else
            box:SetPoint("TOPLEFT", marksLabel, "BOTTOMLEFT", -2, -6)
        end
        previous = box
    end

    local help = panel:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    help:SetPoint("TOPLEFT", controls.checks.soulbound, "BOTTOMLEFT", 2, -18)
    help:SetText("Works with Bagnon and Blizzard's bags. /bm opens this page; /bm help lists the commands.")
end

-- Called on ADDON_LOADED, after the saved settings are loaded.
function ns.CreateSettings()
    if category or type(Settings) ~= "table" or not Settings.RegisterCanvasLayoutCategory
        or not Settings.RegisterAddOnCategory then
        return
    end
    Build()
    category = Settings.RegisterCanvasLayoutCategory(panel, TITLE)
    Settings.RegisterAddOnCategory(category)
    ns.UpdateControls()
end

-- The settings panel is protected UI, so it opens after combat.
function ns.OpenSettings()
    if not category or not Settings.OpenToCategory then
        ns.Print("no settings page in this client; /bm help lists the commands")
    elseif InCombatLockdown() then
        openAfterCombat = true
        ns.Print("settings will open when combat ends")
    else
        Settings.OpenToCategory(category:GetID())
    end
end

function ns.AfterCombat()
    if openAfterCombat then
        openAfterCombat = false
        ns.OpenSettings()
    end
end

-- Addon compartment (the minimap addon menu), named in the TOC. Clients without it ignore those fields.
function BindMark_OnAddonCompartmentClick(_, mouseButton)
    if mouseButton == "RightButton" then
        ns.SetSetting("enabled", not ns.Settings().enabled)
        ns.Print(ns.Settings().enabled and "on" or "off")
    else
        ns.OpenSettings()
    end
end

function BindMark_OnAddonCompartmentEnter(_, button)
    GameTooltip:SetOwner(button, "ANCHOR_LEFT")
    GameTooltip:SetText(TITLE)
    GameTooltip:AddLine(ns.Settings().enabled and "On" or "Off", 1, 1, 1)
    GameTooltip:AddLine("Left-click: settings", 0.7, 0.7, 0.7)
    GameTooltip:AddLine("Right-click: turn on or off", 0.7, 0.7, 0.7)
    GameTooltip:Show()
end

function BindMark_OnAddonCompartmentLeave()
    GameTooltip:Hide()
end
