-- Development tools only. The addon itself has no LuaRocks dependencies: the game can't load rocks.
-- Install the tools with `luarocks test --prepare consumables-check-dev-1.rockspec`.
rockspec_format = "3.0"
package = "consumables-check"
version = "dev-1"

source = {
    url = "git+https://github.com/itsDaiton/consumables-check.git",
}

description = {
    summary = "WoW Forever addon: a consumables checklist that switches with your talent spec.",
    homepage = "https://github.com/itsDaiton/consumables-check",
    license = "MIT",
}

dependencies = {
    "lua >= 5.1, < 5.2",
}

test_dependencies = {
    "busted == 2.3.0",
    "luacheck == 1.2.0",
}

build = {
    type = "none",
}

test = {
    type = "busted",
}
