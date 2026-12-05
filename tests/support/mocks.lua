-- Minimal WoW API mocks for BindMark tests. Returns a table of helpers.
local M = {}
local unpack = unpack or table.unpack

M.items = {}        -- link → bindType (14th GetItemInfo return), nil = not loaded
M.container = {}    -- "bag:slot" → C_Container info
M.tooltips = {}     -- "bag:slot" → tooltip data
M.atlases = {}      -- atlas name → true when the client "has" it
M.printed = {}

local function AnimationGroup()
    local group = { playing = false }
    function group:SetLooping() end
    function group:CreateAnimation()
        local animation = {}
        function animation:SetFromAlpha() end
        function animation:SetToAlpha() end
        function animation:SetDuration() end
        function animation:SetSmoothing() end
        return animation
    end
    function group:Play() self.playing = true end
    function group:Stop() self.playing = false end
    function group:IsPlaying() return self.playing end
    return group
end

local function Texture()
    local t = { shown = true }
    function t:CreateAnimationGroup() return AnimationGroup() end
    function t:SetPoint() end
    function t:ClearAllPoints() end
    function t:SetAllPoints() end
    function t:SetTexCoord(...) self.coords = { ... } end
    function t:SetBlendMode(mode) self.blend = mode end
    function t:SetVertexColor(r, g, b) self.vertex = { r, g, b } end
    function t:SetSize(w, h) self.w, self.h = w, h end
    function t:SetWidth(w) self.w = w end
    function t:SetHeight(h) self.h = h end
    function t:SetAtlas(name) self.atlas, self.file = name, nil end
    function t:SetTexture(file) self.file, self.atlas = file, nil end
    function t:SetColorTexture(r, g, b, a) self.color = { r, g, b, a } end
    function t:Show() self.shown = true end
    function t:Hide() self.shown = false end
    function t:SetShown(shown) self.shown = shown and true or false end
    function t:IsShown() return self.shown end
    function t:SetText(text) self.text = text end
    function t:SetJustifyH() end
    return t
end

function M.Frame(width)
    local f = { alpha = 1, width = width or 37, level = 5, visible = true, scripts = {}, events = {} }
    function f:CreateTexture() local t = Texture(); f.textures = (f.textures or 0) + 1; return t end
    function f:CreateFontString() return Texture() end
    function f:SetPoint() end
    function f:SetSize(w, h) self.width, self.h = w, h end
    function f:Show() self.shown = true end
    function f:Hide() self.shown = false end
    function f:SetText(text) self.text = text end
    function f:LockHighlight() self.highlight = true end
    function f:UnlockHighlight() self.highlight = false end
    function f:SetChecked(checked) self.checked = checked end
    function f:GetChecked() return self.checked end
    function f:Click() self.scripts.OnClick(self, "LeftButton") end
    function f:SetAllPoints() end
    function f:SetClipsChildren(clip) self.clips = clip end
    function f:CreateAnimationGroup() return AnimationGroup() end
    function f:SetFrameLevel(level) self.level = level end
    function f:GetFrameLevel() return self.level end
    function f:SetAlpha(a) self.alpha = a end
    function f:GetAlpha() return self.alpha end
    function f:GetWidth() return self.width end
    function f:IsVisible() return self.visible end
    function f:GetID() return self.id or 0 end
    function f:RegisterEvent(event) self.events[event] = true end
    function f:SetScript(name, fn) self.scripts[name] = fn end
    function f:HookScript(name, fn)
        local old = self.scripts[name]
        self.scripts[name] = function(...) if old then old(...) end fn(...) end
    end
    return f
end

function M.Install()
    _G.issecretvalue = function(value) return type(value) == "table" and value.secret == true end
    _G.Enum = { ItemBind = { None = 0, OnAcquire = 1, OnEquip = 2, OnUse = 3, Quest = 4, ToWoWAccount = 7,
        ToBnetAccount = 8, ToBnetAccountUntilEquipped = 9 },
        PlayerInteractionType = { TradePartner = 1, MailInfo = 17, Auctioneer = 21 } }
    _G.C_Item = {
        GetItemInfo = function(link)
            local bindType = M.items[link]
            if bindType == nil then return nil end
            return "name", link, 2, 10, 10, "Armor", "Cloth", 1, "INVTYPE_FEET", 1, 100, 4, 1, bindType
        end,
    }
    _G.C_Container = {
        GetContainerItemInfo = function(bag, slot) return M.container[bag .. ":" .. slot] end,
    }
    _G.C_TooltipInfo = { GetBagItem = function(bag, slot) return M.tooltips[bag .. ":" .. slot] end }
    _G.C_Texture = { GetAtlasInfo = function(name) return M.atlases[name] and {} or nil end }
    _G.C_Timer = { After = function(_, fn) M.timer = fn end }
    M.framesCreated = 0
    _G.CreateFrame = function() M.framesCreated = M.framesCreated + 1; return M.Frame() end
    _G.hooksecurefunc = function(target, name, hook)
        if type(target) == "string" then target, name, hook = _G, target, name end
        local original = target[name]
        target[name] = function(...)
            local results = { original(...) }
            hook(...)
            return unpack(results)
        end
    end
    _G.DEFAULT_CHAT_FRAME = { AddMessage = function(_, message) M.printed[#M.printed + 1] = message end }
    _G.SlashCmdList = {}
    _G.wipe = function(t) for key in pairs(t) do t[key] = nil end return t end
    _G.ITEM_SOULBOUND = "Soulbound"
    _G.ITEM_BIND_ON_EQUIP = "Binds when equipped"
    _G.ITEM_BIND_ON_USE = "Binds when used"
    _G.ITEM_BIND_ON_PICKUP = "Binds when picked up"
    _G.ITEM_ACCOUNTBOUND = "Account Bound"
end

-- Loads the addon files into a fresh namespace and returns it.
function M.Load(files)
    local ns = {}
    for _, file in ipairs(files) do
        local chunk = assert(loadfile(file))
        chunk("BindMark", ns)
    end
    return ns
end

function M.Equal(actual, expected, label)
    if actual ~= expected then
        error(string.format("%s: expected %s, got %s", label, tostring(expected), tostring(actual)), 2)
    end
end

return M
