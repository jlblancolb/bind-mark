-- Marks.lua: draws BindMark's own corner icon, edge (line or glow), trading wash and fade on an item button.
-- Only adds textures of its own; never touches Blizzard's or Bagnon's regions.
local _, ns = ...

local Marks = {}
ns.Marks = Marks

-- Our marks by button, kept here: nothing is ever written into a button's own table (Blizzard's and
-- Bagnon's item buttons are secure templates; values an addon writes there can taint the game's code).
local marks = setmetatable({}, { __mode = "k" })
function Marks.Of(button) return marks[button] end

-- Colour of each state.
Marks.COLORS = {
    soulbound = { 0.68, 0.42, 1.00 }, -- violet "soul"
    boe = { 1.00, 0.80, 0.10 },
    account = { 0.25, 0.75, 1.00 },
}
Marks.COLORS.bou = Marks.COLORS.boe

-- Picture icons (lock and shard styles). Atlases are tried in order, then the file.
local PICTURES = {
    lock = { atlases = { "AdventureMapIcon-Lock", "Forge-Lock" }, file = "Interface\\LFGFrame\\UI-LFG-ICON-LOCK" },
    coin = { atlases = { "coin-gold" }, file = "Interface\\MoneyFrame\\UI-GoldIcon" },
    bnet = { atlases = { "warbands-icon" }, file = "Interface\\FriendsFrame\\Battlenet-Battleneticon" },
    shard = { atlases = {}, file = "Interface\\Icons\\INV_Misc_Gem_Amethyst_02", crop = 0.08 },
}

-- Corner icon styles. picture: per-state picture (untinted); file: one texture tinted with the state colour.
Marks.ICONS = {
    lock = { size = 0.42, picture = { soulbound = "lock", boe = "coin", bou = "coin", account = "bnet" } },
    shard = { size = 0.40, picture = { soulbound = "shard", boe = "coin", bou = "coin", account = "bnet" } },
    sparkle = { size = 0.55, file = "Interface\\Cooldown\\star4", blend = "ADD", offset = 4 },
    dot = { size = 0.26, file = "Interface\\CHARACTERFRAME\\TempPortraitAlphaMask", offset = -3 },
    none = {},
}
Marks.EDGES = { line = true, glow = true, pulse = true, none = true }

Marks.GLOW_FILE = "Interface\\Buttons\\UI-ActionButton-Border"
Marks.GLOW_SCALE = 1.72 -- the glow ring sits on the button edge at this size (as on action buttons); we show the inside
Marks.FADE_ALPHA = 0.35
Marks.WASH = { 0.95, 0.10, 0.10, 0.45 } -- trading: soulbound can't go here
Marks.BORDER = 2

local function HasAtlas(name)
    return C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(name) ~= nil
end

local function SetIcon(texture, style, state)
    texture:SetTexCoord(0, 1, 0, 1)
    texture:SetBlendMode(style.blend or "BLEND")
    if style.picture then
        texture:SetVertexColor(1, 1, 1)
        local picture = PICTURES[style.picture[state]]
        for _, atlas in ipairs(picture.atlases) do
            if HasAtlas(atlas) then
                texture:SetAtlas(atlas)
                return
            end
        end
        texture:SetTexture(picture.file)
        if picture.crop then
            texture:SetTexCoord(picture.crop, 1 - picture.crop, picture.crop, 1 - picture.crop)
        end
    else
        texture:SetTexture(style.file)
        local color = Marks.COLORS[state]
        texture:SetVertexColor(color[1], color[2], color[3])
    end
end

-- Everything is a texture on the button itself, never a frame: item buttons are protected (Bagnon uses
-- Blizzard's secure item template), and creating or anchoring frames on them in combat is blocked.
-- Textures can be added and changed at any time, as Bagnon does with its own overlays.
local function Create(button)
    local mark = { edges = {} }

    -- Trading wash over the item icon, under the glow, line and corner icon.
    local wash = button:CreateTexture(nil, "OVERLAY", nil, 3)
    wash:SetAllPoints(button)
    wash:SetColorTexture(Marks.WASH[1], Marks.WASH[2], Marks.WASH[3], Marks.WASH[4])
    wash:Hide()
    mark.wash = wash

    -- Glow: only the inner part of the glow texture, cropped to the button, so it shines inward and
    -- never spills onto neighbouring slots.
    local glow = button:CreateTexture(nil, "OVERLAY", nil, 4)
    glow:SetAllPoints(button)
    glow:SetTexture(Marks.GLOW_FILE)
    local crop = 0.5 - 0.5 / Marks.GLOW_SCALE
    glow:SetTexCoord(crop, 1 - crop, crop, 1 - crop)
    glow:SetBlendMode("ADD")
    glow:Hide()
    mark.glow = glow
    if glow.CreateAnimationGroup then
        local pulse = glow:CreateAnimationGroup()
        pulse:SetLooping("BOUNCE")
        local fade = pulse:CreateAnimation("Alpha")
        fade:SetFromAlpha(1)
        fade:SetToAlpha(0.3)
        fade:SetDuration(1.2)
        if fade.SetSmoothing then fade:SetSmoothing("IN_OUT") end
        mark.pulse = pulse
    end

    local size = Marks.BORDER
    local points = {
        { "TOPLEFT", "TOPRIGHT", nil, size },
        { "BOTTOMLEFT", "BOTTOMRIGHT", nil, size },
        { "TOPLEFT", "BOTTOMLEFT", size, nil },
        { "TOPRIGHT", "BOTTOMRIGHT", size, nil },
    }
    for index, point in ipairs(points) do
        local edge = button:CreateTexture(nil, "OVERLAY", nil, 5)
        edge:SetPoint(point[1], button, point[1])
        edge:SetPoint(point[2], button, point[2])
        if point[3] then edge:SetWidth(point[3]) else edge:SetHeight(point[4]) end
        mark.edges[index] = edge
    end

    mark.icon = button:CreateTexture(nil, "OVERLAY", nil, 7)
    marks[button] = mark
    return mark
end

local function SetPulse(mark, on)
    if not mark.pulse then return end
    if on and not mark.pulse:IsPlaying() then
        mark.pulse:Play()
    elseif not on and mark.pulse:IsPlaying() then
        mark.pulse:Stop()
    end
end

local function HideMarks(mark)
    mark.icon:Hide()
    mark.glow:Hide()
    SetPulse(mark, false)
    for _, edge in ipairs(mark.edges) do edge:Hide() end
    mark.state, mark.look = nil, nil
end

-- Shows or hides the trading wash and the fade. Only touches alpha when fading now or undoing our own
-- fade; the base alpha belongs to the bag addon (Bagnon's search fade).
local function SetEffects(button, mark, fadeNow, washNow, baseAlpha)
    mark.wash:SetShown(washNow or false)
    baseAlpha = baseAlpha or 1
    if fadeNow or mark.faded then
        button:SetAlpha(baseAlpha * (fadeNow and Marks.FADE_ALPHA or 1))
    end
    mark.faded, mark.baseAlpha = fadeNow, baseAlpha
end

-- Applies state (or nil) to button.
-- settings: { enabled, icon = style, edge = "line"|"glow"|"pulse"|"none", show = { soulbound = true, ... } }.
-- effects: { fade = bool, wash = bool } for this button (soulbound at a trading window, or always fading).
-- baseAlpha: the alpha the button had before us (Bagnon sets it for its search), default 1.
function Marks.Apply(button, state, settings, effects, baseAlpha)
    effects = effects or {}
    local mark = marks[button]
    local wanted = settings.enabled and state and settings.show[state] and Marks.COLORS[state]
    local fadeNow = settings.enabled and effects.fade and true or nil
    local washNow = settings.enabled and effects.wash and true or nil
    if not mark then
        if not wanted and not fadeNow and not washNow then return end
        mark = Create(button)
    end

    if wanted then
        local iconStyle = Marks.ICONS[settings.icon] or Marks.ICONS.none
        local look = state .. ":" .. tostring(settings.icon)
        if mark.look ~= look then
            if iconStyle.size then SetIcon(mark.icon, iconStyle, state) end
            local offset = iconStyle.offset or 1
            mark.icon:ClearAllPoints()
            mark.icon:SetPoint("TOPRIGHT", button, "TOPRIGHT", offset, offset)
            local color = Marks.COLORS[state]
            for _, edge in ipairs(mark.edges) do edge:SetColorTexture(color[1], color[2], color[3], 0.95) end
            mark.glow:SetVertexColor(color[1], color[2], color[3])
            mark.state, mark.look = state, look
        end
        local width = button:GetWidth() or 37
        if iconStyle.size then
            local iconSize = math.floor(width * iconStyle.size + 0.5)
            mark.icon:SetSize(iconSize, iconSize)
        end
        mark.icon:SetShown(iconStyle.size ~= nil)
        for _, edge in ipairs(mark.edges) do edge:SetShown(settings.edge == "line") end
        mark.glow:SetShown(settings.edge == "glow" or settings.edge == "pulse")
        SetPulse(mark, settings.edge == "pulse")
    else
        HideMarks(mark)
    end

    mark.soulbound = state == "soulbound"
    SetEffects(button, mark, fadeNow, washNow, baseAlpha)
end

-- Updates only the wash and fade of a button already marked, without asking the bag addon again:
-- for buttons that are hidden now (bags close with the mailbox) and would otherwise keep a stale wash.
function Marks.UpdateEffects(button, settings, effects)
    local mark = marks[button]
    if not mark then return end
    effects = mark.soulbound and effects or {}
    SetEffects(button, mark, settings.enabled and effects.fade and true or nil,
        settings.enabled and effects.wash and true or nil, mark.baseAlpha)
end
