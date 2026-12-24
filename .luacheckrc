-- luacheck: https://luacheck.readthedocs.io/en/stable/config.html
std = "lua51"
max_line_length = 120
exclude_files = { ".luarocks/", ".release/", ".claude/", "lua_modules/" }

-- Globals the addon owns. The game reads and writes them by name.
globals = {
    "ConsumablesCheck_OnAddonCompartmentClick",
    "ConsumablesCheckDB",
    "SLASH_CONSUMABLESCHECK1",
    "SLASH_CONSUMABLESCHECK2",
    "SlashCmdList",
}

-- WoW API the addon reads. Add each new API here when Core.lua starts using it.
read_globals = {
    "AuctionHouseFrame",
    "BackdropTemplateMixin",
    "C_AddOns",
    "C_ClassTalents",
    "C_Item",
    "C_PaperDollInfo",
    "C_Traits",
    "C_UnitAuras",
    "CharacterFrame",
    "ClearCursor",
    "CreateFrame",
    "CreateSettingsButtonInitializer",
    "GameTooltip",
    "GetAddOnMetadata",
    "GetCursorInfo",
    "GetCursorPosition",
    "GetInventoryItemID",
    "GetNormalizedRealmName",
    "InCombatLockdown",
    "IsShiftKeyDown",
    "MenuUtil",
    "Minimap",
    "Settings",
    "ToggleCharacter",
    "UIParent",
    "UnitClass",
    "UnitName",
}

-- The dev-only probe looks up every other WoW name through _G, so it needs only these.
files["tools/probe/"] = {
    globals = { "ConsumablesCheckProbeDB", "SLASH_CCPROBE1", "SlashCmdList" },
    read_globals = { "CreateFrame" },
}

files["spec/"] = {
    std = "+busted",
    -- Tests swap these globals for fakes and restore them.
    globals = { "CreateFrame", "print", "ConsumablesCheckDB", "CharacterFrame", "C_Item", "UnitClass", "BackdropTemplateMixin", "C_ClassTalents", "C_Traits",
        "UnitName", "GetNormalizedRealmName", "Minimap", "ToggleCharacter", "GameTooltip",
        "ConsumablesCheck_OnAddonCompartmentClick", "UIParent",
        "C_UnitAuras", "C_PaperDollInfo", "AuctionHouseFrame", "GetInventoryItemID", "InCombatLockdown", "IsShiftKeyDown", "GetCursorInfo", "ClearCursor", "MenuUtil",
        "Settings", "CreateSettingsButtonInitializer" },
}
