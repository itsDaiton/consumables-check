local addon = require("spec.helpers.addon")

local function loadSlots()
    return addon.load("Slots.lua", {}).Slots
end

describe("Slots.groupOf", function()
    local Slots

    before_each(function()
        Slots = loadSlots()
    end)

    it("finds the foods that give the same Well Fed buff", function()
        assert.are.same({ 20452, 250070, 250071 }, Slots.groupOf(250070)) -- Strength food
        assert.are.same({ 13935, 13933 }, Slots.groupOf(13933)) -- spell damage food
        assert.are.same({ 21023, 250068, 250081 }, Slots.groupOf(250068)) -- Stamina food, Dirge's Chops first
    end)

    it("pairs best and budget items for one slot", function()
        assert.are.same({ 12451, 9206 }, Slots.groupOf(9206)) -- Juju Power, Elixir of Greater Strength
        assert.are.same({ 250329, 250335 }, Slots.groupOf(250329)) -- Phalanx, Greater Fortitude
        assert.are.same({ 20749, 20750 }, Slots.groupOf(20750)) -- Brilliant Wizard Oil, Wizard Oil
    end)

    it("keeps the crit elixirs together, because only one 2% crit counts", function()
        assert.are.same({ 250337, 250338, 250348 }, Slots.groupOf(250348))
    end)

    it("leaves Elixir of the Grizzly out, since it is both Strength and crit", function()
        assert.is_nil(Slots.groupOf(250351))
    end)

    it("has no group for an item that fills a slot alone", function()
        assert.is_nil(Slots.groupOf(13446)) -- Major Healing Potion
        assert.is_nil(Slots.groupOf(13510)) -- Flask of the Titans
    end)

    it("ships twelve groups, and no item is in two of them", function()
        assert.are.equal(12, #Slots.GROUPS)
        local seen = {}
        for _, group in ipairs(Slots.GROUPS) do
            for _, itemID in ipairs(group.items) do
                assert.is_nil(seen[itemID], ("item %d is in two groups"):format(itemID))
                seen[itemID] = true
            end
        end
    end)
end)
