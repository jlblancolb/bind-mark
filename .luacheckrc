std = "lua51"
max_line_length = 120
exclude_files = { "probe/data" }

local wow = {
    "C_Container", "C_Item", "C_Texture", "C_Timer", "C_TooltipInfo", "CreateFrame", "DEFAULT_CHAT_FRAME", "Enum",
    "GetItemInfo", "hooksecurefunc", "issecretvalue", "wipe",
    "ITEM_SOULBOUND", "ITEM_BIND_ON_PICKUP", "ITEM_BIND_QUEST", "ITEM_BIND_ON_EQUIP", "ITEM_BIND_ON_USE",
    "ITEM_ACCOUNTBOUND", "ITEM_BNETACCOUNTBOUND", "ITEM_BIND_TO_ACCOUNT", "ITEM_BIND_TO_BNETACCOUNT",
    "ITEM_ACCOUNTBOUND_UNTIL_EQUIP", "ITEM_BIND_TO_ACCOUNT_UNTIL_EQUIP",
}

files["Bind.lua"] = { read_globals = wow }
files["Marks.lua"] = { read_globals = wow }
files["BindMark.lua"] = {
    globals = { "BindMarkDB", "SLASH_BINDMARK1", "SLASH_BINDMARK2", "SlashCmdList" },
    read_globals = { "ContainerFrameUtil_EnumerateContainerFrames", "ContainerFrame_Update", "InCombatLockdown",
        "date", "debugstack", unpack(wow) },
}
files["Options.lua"] = {
    globals = { "BindMark_OnAddonCompartmentClick", "BindMark_OnAddonCompartmentEnter",
        "BindMark_OnAddonCompartmentLeave" },
    read_globals = { "GameTooltip", "InCombatLockdown", "Settings", unpack(wow) },
}
files["probe"] = {
    globals = { "BMProbeDB", "SLASH_BMPROBE1", "SlashCmdList" },
    read_globals = { "C_Container", "C_Item", "C_Texture", "C_TooltipInfo", "ContainerFrameCombinedBags",
        "CreateFrame", "DEFAULT_CHAT_FRAME", "Enum", "EnumerateFrames", "GetBuildInfo", "GetInventoryItemLink",
        "GetItemInfo", "GetLocale", "issecretvalue", "ItemLocation", "UIParent", "WOW_PROJECT_ID", "date" },
}

-- Tests install WoW API mocks as globals and read them back.
files["tests"] = { allow_defined_top = true, max_line_length = 140, ignore = { "11", "12", "13", "143", "211", "212", "213", "431", "432" } }
