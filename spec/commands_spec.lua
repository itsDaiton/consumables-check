-- Tests for Commands.lua: turning what the player types after /cc into an action.
local addon = require("spec.helpers.addon")

local POTION = 13446
local POTION_LINK = "|cffffffff|Hitem:13446::::::::60:::::|h[Major Healing Potion]|h|r"

local function loadCommands()
    return addon.load("Commands.lua", {}).Commands
end

describe("Commands.parse", function()
    local Commands

    before_each(function()
        Commands = loadCommands()
    end)

    it("toggles the panel when /cc has nothing after it", function()
        assert.are.same({ action = "toggle" }, Commands.parse(""))
    end)

    it("adds an item by ID with the count wanted", function()
        assert.are.same({ action = "add", itemID = POTION, count = 10 }, Commands.parse("add 13446 10"))
    end)

    it("adds a shift-clicked item link, name spaces and all", function()
        assert.are.same({ action = "add", itemID = POTION, count = 10 }, Commands.parse("add " .. POTION_LINK .. " 10"))
    end)

    it("removes an item by ID", function()
        assert.are.same({ action = "remove", itemID = POTION }, Commands.parse("remove 13446"))
    end)

    it("removes an item by link", function()
        assert.are.same({ action = "remove", itemID = POTION }, Commands.parse("remove " .. POTION_LINK))
    end)

    it("refuses an add without a count", function()
        assert.are.same({ nil, "count" }, { Commands.parse("add 13446") })
    end)

    it("refuses a count that is not a number", function()
        assert.are.same({ nil, "count" }, { Commands.parse("add 13446 ten") })
    end)

    it("refuses an item that is neither an ID nor a link", function()
        assert.are.same({ nil, "item" }, { Commands.parse("add potion 10") })
    end)

    it("refuses a remove without an item", function()
        assert.are.same({ nil, "item" }, { Commands.parse("remove") })
    end)

    it("shows the help for anything it does not know", function()
        assert.are.same({ action = "help" }, Commands.parse("dance"))
    end)

    it("ignores case and extra spaces", function()
        assert.are.same({ action = "add", itemID = POTION, count = 10 }, Commands.parse("  ADD   13446   10  "))
        assert.are.same({ action = "toggle" }, Commands.parse("   "))
    end)
end)
