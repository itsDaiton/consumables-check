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

    it("picks a tree by the start of its name, any case", function()
        assert.are.same({ action = "spec", tree = "Prot" }, Commands.parse("spec Prot"))
        assert.are.same({ action = "spec", tree = "beast mastery" }, Commands.parse("SPEC beast mastery"))
    end)

    it("goes back to automatic with spec auto", function()
        assert.are.same({ action = "spec", auto = true }, Commands.parse("spec AUTO"))
    end)

    it("asks which tree when spec has nothing after it", function()
        local action, reason = Commands.parse("spec")
        assert.is_nil(action)
        assert.are.equal("tree", reason)
    end)

    it("adds the best preset when /ccheck preset names no tier", function()
        assert.are.same({ action = "preset", tier = "best" }, Commands.parse("preset"))
    end)

    it("adds the budget preset, in any case", function()
        assert.are.same({ action = "preset", tier = "budget" }, Commands.parse("preset Budget"))
        assert.are.same({ action = "preset", tier = "best" }, Commands.parse("preset best"))
    end)

    it("refuses a preset tier it doesn't know", function()
        assert.are.same({ nil, "tier" }, { Commands.parse("preset cheap") })
    end)
end)

-- Locale, Inventory and Commands share one ns, as they do in the game.
local function loadAll()
    local ns = {}
    for _, file in ipairs({
        "Locale.lua",
        "Inventory.lua",
        "Slots.lua",
        "Spec.lua",
        "Lists.lua",
        "Presets.lua",
        "Commands.lua",
    }) do
        addon.load(file, ns)
    end
    return ns
end

local function newDB()
    return { enabled = true, lists = {}, characters = {}, overrides = {}, minimap = { angle = 225, hidden = false } }
end

-- What Core.lua knows about the character for /ccheck spec.
local function warriorSpec(trees)
    return {
        classFile = "WARRIOR",
        character = "Daiton-Realm",
        trees = trees or {
            { key = "Arms", name = "Arms", points = 17 },
            { key = "Fury", name = "Fury", points = 34 },
            { key = "Protection", name = "Protection", points = 0 },
        },
    }
end

describe("Commands.handle", function()
    local Commands, L

    before_each(function()
        local ns = loadAll()
        Commands, L = ns.Commands, ns.L
    end)

    it("adds the spec's best preset to the active list and counts what it added", function()
        local db = newDB()
        assert.are.equal("Best preset: 7 added, 0 already on your list.", Commands.handle("preset", db, "WARRIOR:Fury"))
        assert.are.equal(7, #db.lists["WARRIOR:Fury"])
        assert.are.same({ items = { 13510 }, want = 2 }, db.lists["WARRIOR:Fury"][1]) -- Flask of the Titans
    end)

    it("adds the budget preset around what the list already has", function()
        local db = newDB()
        Commands.handle("add 12451 1", db, "WARRIOR:Fury") -- Juju Power
        assert.are.equal(
            "Budget preset: 5 added, 1 already on your list.",
            Commands.handle("preset budget", db, "WARRIOR:Fury")
        )
        assert.are.same({ items = { 12451 }, want = 1 }, db.lists["WARRIOR:Fury"][1])
        assert.are.equal(6, #db.lists["WARRIOR:Fury"])
    end)

    it("swaps to the other preset and says what changed", function()
        local db = newDB()
        Commands.handle("preset", db, "WARRIOR:Fury")
        assert.are.equal(
            "Budget preset: 3 swapped, 1 removed, 3 already on your list.",
            Commands.handle("preset budget", db, "WARRIOR:Fury")
        )
        assert.are.equal(
            "Best preset: 1 added, 3 swapped, 3 already on your list.",
            Commands.handle("preset", db, "WARRIOR:Fury")
        )
    end)

    it("says so when the list already covers every slot of the preset", function()
        local db = newDB()
        Commands.handle("preset budget", db, "WARRIOR:Fury")
        assert.are.equal(
            "Budget preset: every slot is already on your list.",
            Commands.handle("preset budget", db, "WARRIOR:Fury")
        )
    end)

    it("has no preset for a General list, and saves no empty list", function()
        local db = newDB()
        assert.are.equal(L.PRESET_NONE, Commands.handle("preset", db, "WARRIOR:General"))
        assert.are.same({}, db.lists)
    end)

    it("refuses a preset tier it doesn't know", function()
        assert.are.equal(L.PRESET_WHICH, Commands.handle("preset cheap", newDB(), "WARRIOR:Fury"))
    end)

    it("hides a shown panel and says so", function()
        local db = newDB()
        assert.are.equal(L.PANEL_HIDDEN, Commands.handle("", db, "WARRIOR:Fury"))
        assert.is_false(db.enabled)
    end)

    it("adds an item to the active list, starting the list if it is new", function()
        local db = newDB()
        assert.are.equal("item 13446: want 10.", Commands.handle("add 13446 10", db, "WARRIOR:Fury"))
        assert.are.same({ ["WARRIOR:Fury"] = { { items = { POTION }, want = 10 } } }, db.lists)
    end)

    it("changes only the character's own lists when it has them", function()
        local db = newDB()
        local shared = { items = { POTION }, want = 10 }
        db.lists["WARRIOR:Arms"] = { shared }
        db.characters["Daiton-Realm"] = { separate = true, lists = { ["WARRIOR:Arms"] = {} } }
        local own = db.characters["Daiton-Realm"].lists
        Commands.handle("add 13446 4", db, "WARRIOR:Fury", nil, warriorSpec())
        assert.are.same({ { items = { POTION }, want = 4 } }, own["WARRIOR:Fury"])
        Commands.handle("remove 13446", db, "WARRIOR:Fury", nil, warriorSpec())
        assert.are.same({}, own["WARRIOR:Fury"])
        Commands.handle("preset", db, "WARRIOR:Arms", nil, warriorSpec())
        assert.is_true(#own["WARRIOR:Arms"] > 0)
        assert.are.same({ ["WARRIOR:Arms"] = { { items = { POTION }, want = 10 } } }, db.lists)
    end)

    it("joins an item to the row of another item that fills the same slot", function()
        local db = newDB()
        Commands.handle("add 20452 12", db, "WARRIOR:Fury") -- Smoked Desert Dumplings
        Commands.handle("add 250070 10", db, "WARRIOR:Fury") -- Bear Bruscitti: same Strength food slot
        assert.are.same({ { items = { 20452, 250070 }, want = 10 } }, db.lists["WARRIOR:Fury"])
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
        db.lists["WARRIOR:Fury"] = { { items = { POTION }, want = 10 } }
        assert.are.equal(L.BAD_COUNT, Commands.handle("add 13446 5000", db, "WARRIOR:Fury"))
        assert.are.same({ { items = { POTION }, want = 10 } }, db.lists["WARRIOR:Fury"])
    end)

    it("refuses what the parser refuses", function()
        local db = newDB()
        assert.are.equal(L.BAD_COUNT, Commands.handle("add 13446", db, "WARRIOR:Fury"))
        assert.are.equal(L.BAD_ITEM, Commands.handle("add potion 10", db, "WARRIOR:Fury"))
        assert.are.same({}, db.lists)
    end)

    it("removes an item from the active list", function()
        local db = newDB()
        db.lists["WARRIOR:Fury"] = { { items = { POTION }, want = 10 } }
        assert.are.equal("item 13446 removed.", Commands.handle("remove 13446", db, "WARRIOR:Fury"))
        assert.are.same({}, db.lists["WARRIOR:Fury"])
    end)

    it("removes a whole slot row and names the other items that went with it", function()
        local db = newDB()
        db.lists["WARRIOR:Fury"] = { { items = { 20452, 250070, 250071 }, want = 12 } }
        assert.are.equal(
            "item 250070 removed, with item 20452 and item 250071.",
            Commands.handle("remove 250070", db, "WARRIOR:Fury")
        )
        assert.are.same({}, db.lists["WARRIOR:Fury"])
    end)

    it("says so when the item is not on the active list", function()
        local db = newDB()
        assert.are.equal("item 13446 is not on this list.", Commands.handle("remove 13446", db, "WARRIOR:Fury"))
        assert.are.same({}, db.lists)
    end)

    it("hides the minimap button and shows it again, saying how to get it back", function()
        local db = newDB()
        assert.are.equal(
            "Minimap button hidden. Type /ccheck minimap to show it again.",
            Commands.handle("minimap", db)
        )
        assert.is_true(db.minimap.hidden)
        assert.are.equal("Minimap button shown.", Commands.handle("minimap", db))
        assert.is_false(db.minimap.hidden)
        assert.are.equal(225, db.minimap.angle)
    end)

    it("docks a moved panel next to the character sheet again", function()
        local db = newDB()
        db.panel = { point = "CENTER", relativePoint = "CENTER", x = 10, y = 20 }
        assert.are.equal("Checklist docked next to the character sheet.", Commands.handle("dock", db))
        assert.is_nil(db.panel)
    end)

    it("prints the help for anything else and changes nothing", function()
        local db = newDB()
        assert.are.equal(L.HELP, Commands.handle("dance", db, "WARRIOR:Fury"))
        assert.are.same(newDB(), db)
    end)

    it("sets this character's override to the tree that starts with what was typed", function()
        local db = newDB()
        local message = Commands.handle("spec prot", db, "WARRIOR:Fury", nil, warriorSpec())
        assert.are.equal("WARRIOR:Protection", db.overrides["Daiton-Realm"])
        assert.are.equal("Using the Protection list on this character. /ccheck spec auto goes back.", message)
    end)

    it("clears the override with spec auto", function()
        local db = newDB()
        db.overrides["Daiton-Realm"] = "WARRIOR:Protection"
        local message = Commands.handle("spec auto", db, "WARRIOR:Protection", nil, warriorSpec())
        assert.is_nil(db.overrides["Daiton-Realm"])
        assert.are.equal("Back to automatic: the list follows your talents.", message)
    end)

    it("names the trees when nothing or more than one fits, and changes nothing", function()
        local db = newDB()
        local trees = {
            { key = "Fire", name = "Fire", points = 0 },
            { key = "Frost", name = "Frost", points = 0 },
            { key = "Arcane", name = "Arcane", points = 0 },
        }
        local mage = { classFile = "MAGE", character = "Daiton-Realm", trees = trees }
        assert.are.equal(
            'No tree starts with "holy". Your trees: Fire, Frost, Arcane.',
            Commands.handle("spec holy", db, "MAGE:General", nil, mage)
        )
        assert.are.equal(
            '"f" fits more than one tree: Fire, Frost, Arcane.',
            Commands.handle("spec f", db, "MAGE:General", nil, mage)
        )
        assert.are.same({}, db.overrides)
    end)

    it("says so when the talents can't be read, and changes nothing", function()
        local db = newDB()
        local spec = { classFile = "WARRIOR", character = "Daiton-Realm" }
        assert.are.equal(
            "Your talent trees can't be read yet, so there's no tree to pick.",
            Commands.handle("spec fury", db, "WARRIOR:General", nil, spec)
        )
        assert.are.same({}, db.overrides)
    end)

    it("shows or hides the minimap button with minimap, any case", function()
        assert.are.same({ action = "minimap" }, Commands.parse("minimap"))
        assert.are.same({ action = "minimap" }, Commands.parse("  MiniMap "))
    end)

    it("prints the active list with list, any case", function()
        assert.are.same({ action = "list" }, Commands.parse("list"))
        assert.are.same({ action = "list" }, Commands.parse(" LIST "))
    end)

    it("docks the panel with dock, any case", function()
        assert.are.same({ action = "dock" }, Commands.parse("dock"))
        assert.are.same({ action = "dock" }, Commands.parse(" DOCK "))
    end)

    it("asks which tree when spec has nothing after it", function()
        assert.are.equal(
            "Which tree? For example /ccheck spec fury, or /ccheck spec auto.",
            Commands.handle("spec", newDB(), "WARRIOR:Fury", nil, warriorSpec())
        )
    end)
end)

describe("Commands.listText", function()
    local Commands

    before_each(function()
        Commands = loadAll().Commands
    end)

    local function linkOf(itemID)
        local names = { [POTION] = "Major Healing Potion", [13452] = "Elixir of the Mongoose" }
        return names[itemID] and ("|cffffffff|Hitem:%d|h[%s]|h|r"):format(itemID, names[itemID])
    end

    it("prints a header with the stocked count, then each row with its count in red or green", function()
        local rows = {
            { itemID = 13452, want = 5, have = 0, stocked = false },
            { itemID = POTION, want = 2, have = 2, stocked = true },
        }
        local text = Commands.listText("Fury", rows, { total = 2, stocked = 1, missing = 1 }, linkOf)
        assert.are.equal(
            table.concat({
                "Fury: 1 of 2 stocked",
                "  |cffffffff|Hitem:13452|h[Elixir of the Mongoose]|h|r |cffff2121 0/5|r",
                "  |cffffffff|Hitem:13446|h[Major Healing Potion]|h|r |cff21ff21 2/2|r",
            }, "\n"),
            text
        )
    end)

    it("says all stocked in the header when nothing is missing", function()
        local rows = { { itemID = POTION, want = 2, have = 3, stocked = true } }
        local text = Commands.listText("Fury", rows, { total = 1, stocked = 1, missing = 0 }, linkOf)
        assert.are.equal(
            "Fury: all stocked\n  |cffffffff|Hitem:13446|h[Major Healing Potion]|h|r |cff21ff21 3/2|r",
            text
        )
    end)

    it("names the other items of a slot row after its count", function()
        local rows = { { itemID = 13452, items = { 13452, 9187 }, want = 5, have = 2, stocked = false } }
        local text = Commands.listText("Fury", rows, { total = 1, stocked = 0, missing = 1 }, linkOf)
        assert.are.equal(
            "Fury: 0 of 1 stocked\n"
                .. "  |cffffffff|Hitem:13452|h[Elixir of the Mongoose]|h|r |cffff2121 2/5|r, or item 9187",
            text
        )
    end)

    it("names an item by its ID while the game has no link for it", function()
        local rows = { { itemID = 99999, want = 1, have = 0, stocked = false } }
        local text = Commands.listText("General", rows, { total = 1, stocked = 0, missing = 1 }, linkOf)
        assert.are.equal("General: 0 of 1 stocked\n  item 99999 |cffff2121 0/1|r", text)
    end)

    it("offers the spec's preset when the list is empty and has one", function()
        local text = Commands.listText("Fury", {}, { total = 0, stocked = 0, missing = 0 }, linkOf, true)
        assert.are.equal(
            "Fury: nothing on this list yet. Type /ccheck preset for your spec's usual "
                .. "consumables, or /ccheck add <item> <count>.",
            text
        )
    end)

    it("says how to add items when the list is empty", function()
        local text = Commands.listText("Fury", {}, { total = 0, stocked = 0, missing = 0 }, linkOf)
        assert.are.equal("Fury: nothing on this list yet. Add items with /ccheck add <item> <count>.", text)
    end)
end)
