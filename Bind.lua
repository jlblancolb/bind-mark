-- Bind.lua: decides an item's bind state from what the client tells addons.
-- States: "soulbound", "account", "boe" (Bind on Equip), "bou" (Bind on Use), or nil (nothing to mark).
local _, ns = ...

local Bind = {}
ns.Bind = Bind

local isSecret = issecretvalue or function() return false end

-- Enum.ItemBind on Mainline; the same numbers on clients without the enum.
local ItemBind = (Enum and Enum.ItemBind) or {}
local ON_ACQUIRE = ItemBind.OnAcquire or 1
local ON_EQUIP = ItemBind.OnEquip or 2
local ON_USE = ItemBind.OnUse or 3
local QUEST = ItemBind.Quest or 4
local TO_ACCOUNT = ItemBind.ToWoWAccount or 7
local TO_BNET = ItemBind.ToBnetAccount or 8
local TO_BNET_UNTIL_EQUIPPED = ItemBind.ToBnetAccountUntilEquipped or 9

-- bindType per item string (the link without its colour/name), so each item is looked up once.
local bindTypes = {}

local function ItemKey(link)
    return link:match("item:[%-%d:]+") or link
end

-- Returns the item's bindType, or nil while the client hasn't loaded the item yet.
function Bind.GetBindType(link)
    if type(link) ~= "string" or isSecret(link) then return nil end
    local key = ItemKey(link)
    local cached = bindTypes[key]
    if cached ~= nil then return cached end
    local getInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    if not getInfo then return nil end
    local bindType = select(14, getInfo(link))
    if type(bindType) == "number" and not isSecret(bindType) then
        bindTypes[key] = bindType
        return bindType
    end
    return nil
end

function Bind.ClearCache()
    if wipe then wipe(bindTypes) else bindTypes = {} end
end

-- Binding read from tooltip data, for items whose bindType isn't loaded yet.
local function TooltipState(bag, slot)
    if not (C_TooltipInfo and C_TooltipInfo.GetBagItem and bag and slot) then return nil end
    local ok, data = pcall(C_TooltipInfo.GetBagItem, bag, slot)
    if not ok or type(data) ~= "table" or type(data.lines) ~= "table" then return nil end
    local states = {}
    local function Add(text, state) if type(text) == "string" then states[text] = state end end
    Add(ITEM_SOULBOUND, "soulbound")
    Add(ITEM_BIND_ON_PICKUP, "soulbound")
    Add(ITEM_BIND_QUEST, "soulbound")
    Add(ITEM_BIND_ON_EQUIP, "boe")
    Add(ITEM_BIND_ON_USE, "bou")
    Add(ITEM_ACCOUNTBOUND, "account")
    Add(ITEM_BNETACCOUNTBOUND, "account")
    Add(ITEM_BIND_TO_ACCOUNT, "account")
    Add(ITEM_BIND_TO_BNETACCOUNT, "account")
    Add(ITEM_ACCOUNTBOUND_UNTIL_EQUIP, "account")
    Add(ITEM_BIND_TO_ACCOUNT_UNTIL_EQUIP, "account")
    for index, line in ipairs(data.lines) do
        if index > 8 then break end
        local text = line.leftText
        if type(text) == "string" and not isSecret(text) and states[text] then
            return states[text]
        end
    end
    return nil
end

-- item = { link = hyperlink, isBound = true/false/nil (nil: unknown, e.g. Bagnon's offline view),
--          bag = bagID, slot = slotID (optional, for the tooltip fallback) }
-- Returns state, pending. pending is true when the item data isn't loaded yet: try again later.
function Bind.Classify(item)
    local link = item and item.link
    if type(link) ~= "string" or isSecret(link) then return nil, false end
    local isBound = item.isBound
    if isSecret(isBound) then isBound = nil end
    local bindType = Bind.GetBindType(link)

    if bindType == TO_ACCOUNT or bindType == TO_BNET or bindType == TO_BNET_UNTIL_EQUIPPED then
        return "account", false
    end
    if isBound == true then
        return "soulbound", false
    end
    if isBound == false then
        if bindType == ON_EQUIP then return "boe", false end
        if bindType == ON_USE then return "bou", false end
        if bindType == nil then
            local state = TooltipState(item.bag, item.slot)
            if state and state ~= "soulbound" then return state, false end
            return nil, state == nil
        end
        return nil, false
    end
    -- Unknown bind status (offline items): only the item type can tell.
    if bindType == ON_ACQUIRE or bindType == QUEST then return "soulbound", false end
    return nil, bindType == nil
end
