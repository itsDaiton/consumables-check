local addon = require("spec.helpers.addon")

local FLASK = 13510
local POTION = 13446
local SCROLL = 10307
-- Strength food: three foods that give the same Well Fed buff (one slot group, Slots.lua).
local DUMPLINGS, BRUSCITTI, STAG_STEAK = 20452, 250070, 250071

local function loadInventory()
    return addon.load("Inventory.lua", {}).Inventory
end

-- A bag holding the given counts; anything else counts as zero.
local function bagWith(counts)
    return function(itemID)
        return counts[itemID] or 0
    end
end

-- The slot group of the three Strength foods; every other item has none.
local function groupOf(itemID)
    if itemID == DUMPLINGS or itemID == BRUSCITTI or itemID == STAG_STEAK then
        return { DUMPLINGS, BRUSCITTI, STAG_STEAK }
    end
end

describe("Inventory.check", function()
    local Inventory

    before_each(function()
        Inventory = loadInventory()
    end)

    it("shows how many you have against how many you want", function()
        local rows = Inventory.check({ { items = { POTION }, want = 10 } }, bagWith({ [POTION] = 4 }))
        assert.are.same({ { itemID = POTION, items = { POTION }, want = 10, have = 4, stocked = false } }, rows)
    end)

    it("counts an item as stocked when you have at least as many as you want", function()
        local rows = Inventory.check({ { items = { POTION }, want = 10 } }, bagWith({ [POTION] = 12 }))
        assert.is_true(rows[1].stocked)
    end)

    it("adds up every item of a slot row, and shows the one you carry most of", function()
        local list = { { items = { DUMPLINGS, BRUSCITTI, STAG_STEAK }, want = 12 } }
        local rows = Inventory.check(list, bagWith({ [DUMPLINGS] = 8, [BRUSCITTI] = 6 }))
        assert.are.equal(14, rows[1].have)
        assert.is_true(rows[1].stocked)
        assert.are.equal(DUMPLINGS, rows[1].itemID)

        rows = Inventory.check(list, bagWith({ [DUMPLINGS] = 2, [STAG_STEAK] = 5 }))
        assert.are.equal(STAG_STEAK, rows[1].itemID)
        assert.are.equal(7, rows[1].have)
    end)

    it("adds up what the bank holds of a row's items, without counting it as carried", function()
        local list = { { items = { DUMPLINGS, BRUSCITTI }, want = 12 } }
        local bank = bagWith({ [DUMPLINGS] = 20, [BRUSCITTI] = 4 })
        local rows, summary = Inventory.check(list, bagWith({ [BRUSCITTI] = 3 }), bank)
        assert.are.equal(24, rows[1].bank)
        assert.are.equal(3, rows[1].have)
        assert.are.equal(BRUSCITTI, rows[1].itemID) -- still the one you carry
        assert.is_false(rows[1].stocked)
        assert.are.equal(1, summary.missing)
    end)

    it("says how many to buy once the bags and the bank are taken off", function()
        local list = { { items = { POTION }, want = 10 } }
        local function buy(bags, bank)
            return Inventory.check(list, bagWith({ [POTION] = bags }), bagWith({ [POTION] = bank }))[1].buy
        end
        assert.are.equal(2, buy(3, 5))
        assert.are.equal(0, buy(3, 7))
        assert.are.equal(0, buy(3, 20))
        assert.are.equal(0, buy(12, 0))
    end)

    it("shows a slot row's first item when you carry none of them", function()
        local list = { { items = { BRUSCITTI, DUMPLINGS }, want = 12 } }
        local rows = Inventory.check(list, bagWith({}))
        assert.are.equal(BRUSCITTI, rows[1].itemID)
        assert.are.equal(0, rows[1].have)
    end)

    it("puts missing rows first, then orders by first item ID", function()
        local list = {
            { items = { SCROLL }, want = 2 },
            { items = { FLASK }, want = 1 },
            { items = { POTION }, want = 5 },
        }
        local rows = Inventory.check(list, bagWith({ [FLASK] = 1, [POTION] = 1 }))
        local order = {}
        for i, row in ipairs(rows) do
            order[i] = row.itemID
        end
        assert.are.same({ SCROLL, POTION, FLASK }, order)
    end)

    it("summarises how many rows are stocked and missing", function()
        local list = {
            { items = { SCROLL }, want = 2 },
            { items = { FLASK }, want = 1 },
            { items = { POTION }, want = 5 },
        }
        local _, summary = Inventory.check(list, bagWith({ [FLASK] = 1 }))
        assert.are.same({ total = 3, stocked = 1, missing = 2 }, summary)
    end)

    it("handles an empty list", function()
        local rows, summary = Inventory.check({}, bagWith({}))
        assert.are.same({}, rows)
        assert.are.same({ total = 0, stocked = 0, missing = 0 }, summary)
    end)
end)

describe("Inventory.setWant", function()
    local Inventory

    before_each(function()
        Inventory = loadInventory()
    end)

    it("adds an item as a row of its own", function()
        local list = {}
        assert.is_true(Inventory.setWant(list, POTION, 10, groupOf))
        assert.are.same({ { items = { POTION }, want = 10 } }, list)
    end)

    it("changes the count of the row that holds the item", function()
        local list = { { items = { POTION }, want = 10 } }
        Inventory.setWant(list, POTION, 5, groupOf)
        assert.are.same({ { items = { POTION }, want = 5 } }, list)
    end)

    it("joins an item to the row holding another item of its slot group, with the new count", function()
        local list = { { items = { DUMPLINGS }, want = 12 } }
        assert.is_true(Inventory.setWant(list, BRUSCITTI, 10, groupOf))
        assert.are.same({ { items = { DUMPLINGS, BRUSCITTI }, want = 10 } }, list)
    end)

    it("keeps items without a group in separate rows", function()
        local list = { { items = { POTION }, want = 10 } }
        Inventory.setWant(list, FLASK, 1, groupOf)
        assert.are.same({ { items = { POTION }, want = 10 }, { items = { FLASK }, want = 1 } }, list)
    end)

    it("works without a group lookup", function()
        local list = { { items = { DUMPLINGS }, want = 12 } }
        Inventory.setWant(list, BRUSCITTI, 10)
        assert.are.equal(2, #list)
    end)

    it("accepts 1 and 1000", function()
        local list = {}
        assert.is_true(Inventory.setWant(list, POTION, 1))
        assert.is_true(Inventory.setWant(list, FLASK, 1000))
    end)

    it("refuses a count that isn't a whole number from 1 to 1000, and leaves the list alone", function()
        for _, bad in ipairs({ 0, -3, 1001, 2.5, "10" }) do
            local list = { { items = { POTION }, want = 10 } }
            local ok, reason = Inventory.setWant(list, POTION, bad)
            assert.is_false(ok)
            assert.are.equal("count", reason)
            assert.are.same({ { items = { POTION }, want = 10 } }, list)
        end
    end)

    it("refuses something that isn't an item ID", function()
        for _, bad in ipairs({ 0, -1, 1.5, "13446" }) do
            local list = {}
            local ok, reason = Inventory.setWant(list, bad, 10)
            assert.is_false(ok)
            assert.are.equal("item", reason)
            assert.are.same({}, list)
        end
    end)

    it("refuses a missing item or count", function()
        assert.are.same({ false, "item" }, { Inventory.setWant({}, nil, 10) })
        assert.are.same({ false, "count" }, { Inventory.setWant({}, POTION, nil) })
    end)
end)

describe("Inventory.addItem", function()
    local Inventory

    before_each(function()
        Inventory = loadInventory()
    end)

    it("starts a new row with the given count", function()
        local list = { { items = { FLASK }, want = 1 } }
        assert.are.equal("added", (Inventory.addItem(list, POTION, 10, groupOf)))
        assert.are.same({ { items = { FLASK }, want = 1 }, { items = { POTION }, want = 10 } }, list)
    end)

    it("joins the row of its slot, which keeps its count", function()
        local list = { { items = { DUMPLINGS }, want = 12 } }
        local result, row = Inventory.addItem(list, BRUSCITTI, 5, groupOf)
        assert.are.equal("joined", result)
        assert.are.equal(list[1], row)
        assert.are.same({ { items = { DUMPLINGS, BRUSCITTI }, want = 12 } }, list)
    end)

    it("changes nothing when the item is already on the list", function()
        local list = { { items = { DUMPLINGS, BRUSCITTI }, want = 12 } }
        assert.are.equal("present", (Inventory.addItem(list, BRUSCITTI, 5, groupOf)))
        assert.are.same({ { items = { DUMPLINGS, BRUSCITTI }, want = 12 } }, list)
    end)
end)

describe("Inventory.changeWant", function()
    local Inventory

    before_each(function()
        Inventory = loadInventory()
    end)

    it("steps the wanted count of the item's row up or down, whichever of its items is named", function()
        local list = { { items = { POTION }, want = 10 }, { items = { DUMPLINGS, BRUSCITTI }, want = 12 } }
        Inventory.changeWant(list, POTION, -1)
        Inventory.changeWant(list, BRUSCITTI, 5)
        assert.are.same({ { items = { POTION }, want = 9 }, { items = { DUMPLINGS, BRUSCITTI }, want = 17 } }, list)
    end)

    it("stays between 1 and 1000", function()
        local list = { { items = { POTION }, want = 3 }, { items = { FLASK }, want = 998 } }
        Inventory.changeWant(list, POTION, -5)
        Inventory.changeWant(list, FLASK, 5)
        assert.are.equal(1, list[1].want)
        assert.are.equal(1000, list[2].want)
    end)

    it("does nothing for an item that isn't on the list", function()
        local list = { { items = { FLASK }, want = 1 } }
        Inventory.changeWant(list, POTION, 1)
        assert.are.same({ { items = { FLASK }, want = 1 } }, list)
    end)
end)

describe("Inventory.remove", function()
    local Inventory

    before_each(function()
        Inventory = loadInventory()
    end)

    it("takes the item's row off the list and returns it", function()
        local list = { { items = { POTION }, want = 10 }, { items = { FLASK }, want = 1 } }
        assert.are.same({ items = { POTION }, want = 10 }, Inventory.remove(list, POTION))
        assert.are.same({ { items = { FLASK }, want = 1 } }, list)
    end)

    it("takes a whole slot row off, whichever of its items is named", function()
        local list = { { items = { DUMPLINGS, BRUSCITTI }, want = 12 } }
        assert.are.same({ items = { DUMPLINGS, BRUSCITTI }, want = 12 }, Inventory.remove(list, BRUSCITTI))
        assert.are.same({}, list)
    end)

    it("returns nil when the item isn't on the list", function()
        local list = { { items = { FLASK }, want = 1 } }
        assert.is_nil(Inventory.remove(list, POTION))
        assert.are.same({ { items = { FLASK }, want = 1 } }, list)
    end)
end)

describe("Inventory.fromMap", function()
    it("turns a version 3 list into one-item rows ordered by item ID, without merging anything", function()
        local Inventory = loadInventory()
        local rows = Inventory.fromMap({ [POTION] = 10, [DUMPLINGS] = 12, [BRUSCITTI] = 6 })
        assert.are.same({
            { items = { POTION }, want = 10 },
            { items = { DUMPLINGS }, want = 12 },
            { items = { BRUSCITTI }, want = 6 },
        }, rows)
    end)
end)
