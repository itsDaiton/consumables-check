-- luacheck: https://luacheck.readthedocs.io/en/stable/config.html
std = "lua51"
max_line_length = 120
exclude_files = { ".luarocks/", ".release/", ".claude/", "lua_modules/" }

-- Globals the addon owns. The game reads and writes them by name.
globals = {
    "ConsumablesCheckDB",
    "SLASH_CONSUMABLESCHECK1",
    "SLASH_CONSUMABLESCHECK2",
    "SlashCmdList",
}

-- WoW API the addon reads. Add each new API here when Core.lua starts using it.
read_globals = {
    "C_AddOns",
    "CreateFrame",
    "GetAddOnMetadata",
}

files["spec/"] = {
    std = "+busted",
    -- Tests swap these globals for fakes and restore them.
    globals = { "CreateFrame", "print", "ConsumablesCheckDB" },
}
