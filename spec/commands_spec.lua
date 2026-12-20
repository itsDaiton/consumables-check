-- Tests for Commands.lua: turning what the player types after /ccheck into an action.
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

    it("toggles the panel when /ccheck has nothing after it", function()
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

-- Locale, Inventory and Commands share one ns, as they do in the game.
local function loadAll()
    local ns = {}
    for _, file in ipairs({ "Locale.lua", "Inventory.lua", "Commands.lua" }) do
        addon.load(file, ns)
    end
    return ns
end

local function newDB()
    return { enabled = true, lists = {} }
end

describe("Commands.handle", function()
    local Commands, L

    before_each(function()
        local ns = loadAll()
        Commands, L = ns.Commands, ns.L
    end)

    it("hides a shown panel and says so", function()
        local db = newDB()
        assert.are.equal(L.PANEL_HIDDEN, Commands.handle("", db, "WARRIOR:Fury"))
        assert.is_false(db.enabled)
    end)

    it("adds an item to the active list, starting the list if it is new", function()
        local db = newDB()
        assert.are.equal("item 13446: want 10.", Commands.handle("add 13446 10", db, "WARRIOR:Fury"))
        assert.are.same({ ["WARRIOR:Fury"] = { [POTION] = 10 } }, db.lists)
    end)

    it("names the item with the lookup Core passes in", function()
        local function linkOf(itemID)
            return itemID == POTION and POTION_LINK or nil
        end
        local message = Commands.handle("add 13446 10", newDB(), "WARRIOR:Fury", linkOf)
        assert.are.equal(POTION_LINK .. ": want 10.", message)
    end)

    it("refuses a count out of range and leaves the list alone", function()
        local db = newDB()
        db.lists["WARRIOR:Fury"] = { [POTION] = 10 }
        assert.are.equal(L.BAD_COUNT, Commands.handle("add 13446 5000", db, "WARRIOR:Fury"))
        assert.are.same({ [POTION] = 10 }, db.lists["WARRIOR:Fury"])
    end)

    it("refuses what the parser refuses", function()
        local db = newDB()
        assert.are.equal(L.BAD_COUNT, Commands.handle("add 13446", db, "WARRIOR:Fury"))
        assert.are.equal(L.BAD_ITEM, Commands.handle("add potion 10", db, "WARRIOR:Fury"))
        assert.are.same({}, db.lists)
    end)

    it("removes an item from the active list", function()
        local db = newDB()
        db.lists["WARRIOR:Fury"] = { [POTION] = 10 }
        assert.are.equal("item 13446 removed.", Commands.handle("remove 13446", db, "WARRIOR:Fury"))
        assert.are.same({}, db.lists["WARRIOR:Fury"])
    end)

    it("says so when the item is not on the active list", function()
        local db = newDB()
        assert.are.equal("item 13446 is not on this list.", Commands.handle("remove 13446", db, "WARRIOR:Fury"))
        assert.are.same({}, db.lists)
    end)

    it("prints the help for anything else and changes nothing", function()
        local db = newDB()
        assert.are.equal(L.HELP, Commands.handle("dance", db, "WARRIOR:Fury"))
        assert.are.same(newDB(), db)
    end)
end)
