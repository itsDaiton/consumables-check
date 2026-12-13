local addon = require("spec.helpers.addon")

local FLASK = 13510
local POTION = 13446
local SCROLL = 10307

local function loadInventory()
    return addon.load("Inventory.lua", {}).Inventory
end

-- A bag holding the given counts; anything else counts as zero.
local function bagWith(counts)
    return function(itemID)
        return counts[itemID] or 0
    end
end

describe("Inventory.check", function()
    local Inventory

    before_each(function()
        Inventory = loadInventory()
    end)

    it("shows how many you have against how many you want", function()
        local rows = Inventory.check({ [POTION] = 10 }, bagWith({ [POTION] = 4 }))
        assert.are.same({ { itemID = POTION, want = 10, have = 4, stocked = false } }, rows)
    end)

    it("counts an item as stocked when you have at least as many as you want", function()
        local rows = Inventory.check({ [POTION] = 10 }, bagWith({ [POTION] = 12 }))
        assert.is_true(rows[1].stocked)
    end)

    it("puts missing items first, then orders by item ID", function()
        local list = { [SCROLL] = 2, [FLASK] = 1, [POTION] = 5 }
        local rows = Inventory.check(list, bagWith({ [FLASK] = 1, [POTION] = 1 }))
        local order = {}
        for i, row in ipairs(rows) do
            order[i] = row.itemID
        end
        assert.are.same({ SCROLL, POTION, FLASK }, order)
    end)

    it("summarises how many items are stocked and missing", function()
        local list = { [SCROLL] = 2, [FLASK] = 1, [POTION] = 5 }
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

    it("adds an item with the wanted count", function()
        local list = {}
        assert.is_true(Inventory.setWant(list, POTION, 10))
        assert.are.same({ [POTION] = 10 }, list)
    end)

    it("changes the count of an item already on the list", function()
        local list = { [POTION] = 10 }
        Inventory.setWant(list, POTION, 5)
        assert.are.equal(5, list[POTION])
    end)

    it("accepts 1 and 1000", function()
        local list = {}
        assert.is_true(Inventory.setWant(list, POTION, 1))
        assert.is_true(Inventory.setWant(list, FLASK, 1000))
    end)

    it("refuses a count that isn't a whole number from 1 to 1000, and leaves the list alone", function()
        for _, bad in ipairs({ 0, -3, 1001, 2.5, "10" }) do
            local list = { [POTION] = 10 }
            local ok, reason = Inventory.setWant(list, POTION, bad)
            assert.is_false(ok)
            assert.are.equal("count", reason)
            assert.are.same({ [POTION] = 10 }, list)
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

describe("Inventory.remove", function()
    local Inventory

    before_each(function()
        Inventory = loadInventory()
    end)

    it("takes an item off the list and says it was there", function()
        local list = { [POTION] = 10, [FLASK] = 1 }
        assert.is_true(Inventory.remove(list, POTION))
        assert.are.same({ [FLASK] = 1 }, list)
    end)

    it("says when the item wasn't on the list", function()
        local list = { [FLASK] = 1 }
        assert.is_false(Inventory.remove(list, POTION))
        assert.are.same({ [FLASK] = 1 }, list)
    end)
end)
