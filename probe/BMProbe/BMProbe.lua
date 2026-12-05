-- BindMark probe: a throwaway addon that records what the game tells addons about
-- bind status (bags, bank, equipped) and how Bagnon's item buttons are built.
-- /bmp        scan bags (and the bank, if open) and Bagnon, then /reload to write BMProbeDB
-- /bmp icons  show candidate corner icons in a small window, for a screenshot

local isSecret = issecretvalue or function() return false end

local function Show(value)
    if isSecret(value) then return "SECRET" end
    if value == nil then return "nil" end
    return tostring(value)
end

local function Print(message)
    DEFAULT_CHAT_FRAME:AddMessage("|cff66ccffBMProbe|r " .. message)
end

local function Pack(...)
    return { n = select("#", ...), ... }
end

-- Calls func through pcall and returns every value as text (or an error).
local function Try(func, ...)
    if type(func) ~= "function" then return { "(missing API)" } end
    local results = Pack(pcall(func, ...))
    if not results[1] then return { "ERROR " .. Show(results[2]) } end
    local out = {}
    for index = 2, results.n do out[#out + 1] = Show(results[index]) end
    return out
end

-- Table fields as text, one level deep.
local function Flat(value)
    if type(value) ~= "table" then return Show(value) end
    local out = {}
    for key, field in pairs(value) do
        if type(field) ~= "table" and type(field) ~= "function" then
            out[#out + 1] = tostring(key) .. "=" .. Show(field)
        end
    end
    table.sort(out)
    return table.concat(out, " ")
end

-- Keys of a table split into functions and values (for Bagnon classes and buttons).
local function Keys(value)
    local functions, fields = {}, {}
    if type(value) ~= "table" then return { type = type(value) } end
    for key, field in pairs(value) do
        if type(field) == "function" then
            functions[#functions + 1] = tostring(key)
        else
            fields[#fields + 1] = tostring(key) .. "=" .. (type(field) == "table" and "table" or Show(field))
        end
    end
    table.sort(functions)
    table.sort(fields)
    return { functions = table.concat(functions, " "), fields = table.concat(fields, " ") }
end

local function Constants()
    local names = {
        "ITEM_SOULBOUND", "ITEM_BIND_ON_PICKUP", "ITEM_BIND_ON_EQUIP", "ITEM_BIND_ON_USE", "ITEM_BIND_QUEST",
        "ITEM_BIND_TO_ACCOUNT", "ITEM_BIND_TO_BNETACCOUNT", "ITEM_ACCOUNTBOUND", "ITEM_BNETACCOUNTBOUND",
        "ITEM_ACCOUNTBOUND_UNTIL_EQUIP", "ITEM_BIND_TO_ACCOUNT_UNTIL_EQUIP", "ITEM_CONJURED",
    }
    local out = {}
    for _, name in ipairs(names) do out[name] = Show(_G[name]) end
    out.ItemBind = Enum and Flat(Enum.ItemBind) or "nil"
    local lineTypes = Enum and Enum.TooltipDataLineType
    out.TooltipDataLineType = lineTypes and Flat(lineTypes) or "nil"
    return out
end

-- Tooltip lines from the data API; only the first 8 (binding is always near the top).
local function TooltipLines(getter, ...)
    if type(getter) ~= "function" then return { source = "missing" } end
    local ok, data = pcall(getter, ...)
    if not ok or type(data) ~= "table" then return { source = "error " .. Show(data) } end
    local lines = { source = "C_TooltipInfo" }
    for index, line in ipairs(data.lines or {}) do
        if index > 8 then break end
        lines[#lines + 1] = { left = Show(line.leftText), type = Show(line.type), fields = Flat(line) }
    end
    return lines
end

local function ItemRecord(link)
    local record = {}
    if not link or isSecret(link) then return record end
    local getInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    local info = Try(getInfo, link)
    record.name = info[1]
    record.bindType = info[14]
    record.equipLoc = info[9]
    record.classID = info[12]
    return record
end

local function ScanBagSlot(bag, slot)
    local info = C_Container.GetContainerItemInfo(bag, slot)
    if not info then return nil end
    local record = ItemRecord(info.hyperlink)
    record.where = bag .. ":" .. slot
    record.link = Show(info.hyperlink)
    record.containerInfo = Flat(info)
    if ItemLocation and C_Item and C_Item.IsBound then
        local okLoc, location = pcall(ItemLocation.CreateFromBagAndSlot, ItemLocation, bag, slot)
        record.IsBound = okLoc and Try(C_Item.IsBound, location)[1] or "no ItemLocation"
        if C_Item.IsBoundToAccountUntilEquip and okLoc then
            record.IsBoundToAccountUntilEquip = Try(C_Item.IsBoundToAccountUntilEquip, location)[1]
        end
    end
    record.tooltip = TooltipLines(C_TooltipInfo and C_TooltipInfo.GetBagItem, bag, slot)
    return record
end

local function ScanBags(db)
    db.bags = {}
    local counts = {}
    for bag = -3, 20 do
        local okSlots, slots = pcall(C_Container.GetContainerNumSlots, bag)
        if okSlots and type(slots) == "number" and slots > 0 then
            counts[#counts + 1] = bag .. "=" .. slots
            for slot = 1, slots do
                local ok, record = pcall(ScanBagSlot, bag, slot)
                if not ok then
                    db.bags[#db.bags + 1] = { where = bag .. ":" .. slot, error = Show(record) }
                elseif record then
                    db.bags[#db.bags + 1] = record
                end
            end
        end
    end
    db.bagSlots = table.concat(counts, " ")
end

local function ScanEquipped(db)
    db.equipped = {}
    for slot = 1, 19 do
        local link = GetInventoryItemLink("player", slot)
        if link then
            local record = ItemRecord(link)
            record.slot = slot
            if ItemLocation and C_Item and C_Item.IsBound then
                local okLoc, location = pcall(ItemLocation.CreateFromEquipmentSlot, ItemLocation, slot)
                record.IsBound = okLoc and Try(C_Item.IsBound, location)[1] or "no ItemLocation"
            end
            record.tooltip = TooltipLines(C_TooltipInfo and C_TooltipInfo.GetInventoryItem, "player", slot)
            db.equipped[#db.equipped + 1] = record
        end
    end
end

-- Class chain of a Poncho object: each metatable's own function names.
local function ClassChain(object)
    local chain = {}
    local meta = getmetatable(object)
    local depth = 0
    while type(meta) == "table" and depth < 8 do
        local index = rawget(meta, "__index")
        if type(index) ~= "table" then break end
        local keys = Keys(index)
        chain[#chain + 1] = keys.functions
        meta = getmetatable(index)
        depth = depth + 1
    end
    return chain
end

local function ScanBagnon(db)
    local bagnon = _G.Bagnon
    local out = { present = type(bagnon) == "table" }
    db.bagnon = out
    if not out.present then return end
    out.top = Keys(bagnon)
    out.Item = Keys(bagnon.Item)
    out.ContainerItem = Keys(bagnon.ContainerItem)
    out.ItemUpdateBorder = type(bagnon.Item) == "table" and type(rawget(bagnon.Item, "UpdateBorder"))
    out.Frames = Keys(bagnon.Frames)

    -- Sample buttons: walk every frame, keep up to 5 whose metatable chain is a Bagnon item class.
    out.samples = {}
    local isItemClass = {}
    if type(bagnon.Item) == "table" then isItemClass[bagnon.Item] = true end
    if type(bagnon.ContainerItem) == "table" then isItemClass[bagnon.ContainerItem] = true end
    local frame = EnumerateFrames()
    local walked = 0
    while frame and walked < 20000 do
        walked = walked + 1
        local okForbidden, forbidden = pcall(frame.IsForbidden, frame)
        if not (okForbidden and forbidden) then
            local meta = getmetatable(frame)
            if meta and isItemClass[meta] or (meta and isItemClass[rawget(meta, "__index") or false]) then
                out.buttonCount = (out.buttonCount or 0) + 1
                if #out.samples < 5 and frame.info and frame.info.itemID then
                    out.samples[#out.samples + 1] = {
                        name = Show(frame:GetName()),
                        bag = Show(frame.bag), id = Show(frame:GetID()),
                        shown = Show(frame:IsShown()),
                        info = Flat(frame.info),
                        fields = Keys(frame).fields,
                        chain = ClassChain(frame),
                        size = Show(frame:GetWidth()) .. "x" .. Show(frame:GetHeight()),
                    }
                end
            end
        end
        frame = EnumerateFrames(frame)
    end
    out.walked = walked
end

local function ScanBlizzard(db)
    local names = {
        "ContainerFrameCombinedBags", "ContainerFrame1", "ContainerFrame_Update",
        "ContainerFrameUtil_EnumerateContainerFrames",
        "ContainerFrameItemButtonMixin", "ContainerFrameMixin", "BankFrame", "BankPanel", "BankFrameItemButton_Update",
        "LootFrame", "LootButton1", "LootFrame_UpdateButton", "MerchantFrame", "PaperDollItemSlotButton_Update",
        "SetItemButtonQuality", "Syndicator", "Baganator", "AdiBags", "ArkInventory",
    }
    local out = {}
    for _, name in ipairs(names) do out[name] = type(_G[name]) end
    db.blizzard = out
    if type(ContainerFrameCombinedBags) == "table" then
        db.combinedBags = Keys(ContainerFrameCombinedBags).functions
    end
end

local function Scan()
    BMProbeDB = {}
    local db = BMProbeDB
    db.when = date("%Y-%m-%d %H:%M:%S")
    db.build = Try(GetBuildInfo)
    db.project = Show(WOW_PROJECT_ID)
    db.locale = Show(GetLocale())
    db.constants = Constants()
    local steps = { ScanBags, ScanEquipped, ScanBagnon, ScanBlizzard }
    for _, step in ipairs(steps) do
        local ok, err = pcall(step, db)
        if not ok then
            db.errors = db.errors or {}
            db.errors[#db.errors + 1] = Show(err)
        end
    end
    local bagnon = db.bagnon or {}
    Print(string.format("%d bag items, %d equipped, Bagnon %s (%s buttons). /reload to save.",
        #(db.bags or {}), #(db.equipped or {}), bagnon.present and "found" or "missing", Show(bagnon.buttonCount)))
    if db.errors then Print("errors: " .. table.concat(db.errors, " | ")) end
end

-- Candidate corner icons: atlas names first (checked), file paths second.
local ICONS = {
    { "atlas", "AdventureMapIcon-Lock" }, { "atlas", "Forge-Lock" }, { "atlas", "Professions-Icon-Lock" },
    { "atlas", "communities-icon-lock" }, { "atlas", "warbands-icon" }, { "atlas", "Auctioneer" },
    { "atlas", "coin-gold" }, { "atlas", "bags-icon-addslots" },
    { "file", "Interface\\LFGFrame\\UI-LFG-ICON-LOCK" }, { "file", "Interface\\PetBattles\\PetBattle-LockIcon" },
    { "file", "Interface\\Buttons\\LockButton-Locked-Up" }, { "file", "Interface\\MoneyFrame\\UI-GoldIcon" },
    { "file", "Interface\\Icons\\INV_Misc_Coin_01" }, { "file", "Interface\\FriendsFrame\\Battlenet-Battleneticon" },
    { "file", "Interface\\COMMON\\Indicator-Green" }, { "file", "Interface\\Minimap\\Tracking\\Auctioneer" },
}

local iconFrame
local function ShowIcons()
    if iconFrame then iconFrame:SetShown(not iconFrame:IsShown()) return end
    iconFrame = CreateFrame("Frame", "BMProbeIcons", UIParent, "BackdropTemplate")
    iconFrame:SetSize(4 * 150 + 20, 4 * 50 + 40)
    iconFrame:SetPoint("CENTER")
    iconFrame:SetFrameStrata("DIALOG")
    if iconFrame.SetBackdrop then
        iconFrame:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8",
            edgeSize = 1 })
        iconFrame:SetBackdropColor(0, 0, 0, 0.85)
        iconFrame:SetBackdropBorderColor(1, 1, 1, 0.3)
    end
    iconFrame:EnableMouse(true)
    iconFrame:SetMovable(true)
    iconFrame:RegisterForDrag("LeftButton")
    iconFrame:SetScript("OnDragStart", iconFrame.StartMoving)
    iconFrame:SetScript("OnDragStop", iconFrame.StopMovingOrSizing)
    iconFrame:SetScript("OnMouseUp", function(self, button) if button == "RightButton" then self:Hide() end end)
    local title = iconFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("TOP", 0, -8)
    title:SetText("BindMark icon candidates (right-click to close)")
    BMProbeDB = BMProbeDB or {}
    BMProbeDB.icons = {}
    for index, icon in ipairs(ICONS) do
        local column, row = (index - 1) % 4, math.floor((index - 1) / 4)
        local texture = iconFrame:CreateTexture(nil, "ARTWORK")
        texture:SetSize(24, 24)
        texture:SetPoint("TOPLEFT", 12 + column * 150, -30 - row * 50)
        local ok
        if icon[1] == "atlas" then
            ok = C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(icon[2]) ~= nil
            if ok then texture:SetAtlas(icon[2]) end
        else
            ok = texture:SetTexture(icon[2])
            ok = ok ~= false
        end
        local label = iconFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        label:SetPoint("LEFT", texture, "RIGHT", 4, 0)
        label:SetWidth(118)
        label:SetJustifyH("LEFT")
        label:SetText(index .. ". " .. icon[2]:gsub("^.*\\", "") .. (ok and "" or " |cffff4040(missing)|r"))
        BMProbeDB.icons[index] = icon[2] .. " = " .. Show(ok)
    end
    iconFrame:Show()
end

SLASH_BMPROBE1 = "/bmp"
SlashCmdList.BMPROBE = function(message)
    if message and message:lower():match("icons") then
        ShowIcons()
    else
        Scan()
    end
end
