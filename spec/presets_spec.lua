-- Tests for Presets.lua: each spec's ready-made list, and adding one to a list.
local addon = require("spec.helpers.addon")

local function loadAll()
    local ns = {}
    for _, file in ipairs({ "Locale.lua", "Slots.lua", "Spec.lua", "Presets.lua" }) do
        addon.load(file, ns)
    end
    return ns
end

local FLASKS = { [13510] = true, [13511] = true, [13512] = true } -- Titans, Distilled Wisdom, Supreme Power

describe("Presets.LISTS", function()
    local ns

    before_each(function()
        ns = loadAll()
    end)

    it("has a preset for every talent tree of every class", function()
        local count = 0
        for classFile, keys in pairs(ns.Spec.TREE_KEYS) do
            for _, key in ipairs(keys) do
                assert.is_table(ns.Presets.LISTS[classFile .. ":" .. key], classFile .. ":" .. key)
                count = count + 1
            end
        end
        assert.are.equal(27, count)
    end)

    it("holds exactly one flask per preset, which the budget tier leaves out", function()
        for key, preset in pairs(ns.Presets.LISTS) do
            local flasks = 0
            for _, entry in ipairs(preset) do
                if FLASKS[entry.best] then
                    flasks = flasks + 1
                    assert.is_false(entry.budget, key)
                end
            end
            assert.are.equal(1, flasks, key)
        end
    end)

    it("never puts one item in two rows of a preset, counting slot groups", function()
        for key, preset in pairs(ns.Presets.LISTS) do
            local seen = {}
            for _, entry in ipairs(preset) do
                for _, id in ipairs(ns.Presets.slot(entry, ns.Slots.groupOf)) do
                    assert.is_nil(seen[id], key .. " has " .. id .. " twice")
                    seen[id] = true
                end
            end
        end
    end)

    it("wants a whole number of each item, from 1 to 1000", function()
        for key, preset in pairs(ns.Presets.LISTS) do
            for _, entry in ipairs(preset) do
                assert.is_true(entry.want >= 1 and entry.want <= 1000 and entry.want % 1 == 0, key)
            end
        end
    end)
end)

describe("Presets.add", function()
    local ns, fury

    before_each(function()
        ns = loadAll()
        fury = ns.Presets.LISTS["WARRIOR:Fury"]
    end)

    it("fills an empty list with the best tier, each row a slot with the best item first", function()
        local list = {}
        assert.are.same({ 7, 0, 0, 0 }, { ns.Presets.add(list, fury, "best", ns.Slots.groupOf) })
        assert.are.same({
            { items = { 13510 }, want = 2 }, -- Flask of the Titans
            { items = { 13452, 9187 }, want = 3 }, -- Elixir of the Mongoose, or Greater Agility
            { items = { 12451, 9206 }, want = 3 }, -- Juju Power, or Elixir of Greater Strength
            { items = { 12460, 12820, 246948 }, want = 6 }, -- Juju Might, or either Firewater
            { items = { 20452, 250070, 250071 }, want = 12 }, -- Smoked Desert Dumplings, or another Strength food
            { items = { 18262 }, want = 6 }, -- Elemental Sharpening Stone
            { items = { 13442 }, want = 10 }, -- Mighty Rage Potion
        }, list)
    end)

    it("puts the cheaper item first in the budget tier and leaves the flask out", function()
        local list = {}
        assert.are.same({ 6, 0, 0, 0 }, { ns.Presets.add(list, fury, "budget", ns.Slots.groupOf) })
        assert.are.same({
            { items = { 9187, 13452 }, want = 3 },
            { items = { 9206, 12451 }, want = 3 },
            { items = { 12820, 12460, 246948 }, want = 6 },
            { items = { 20452, 250070, 250071 }, want = 12 },
            { items = { 18262 }, want = 6 },
            { items = { 13442 }, want = 10 },
        }, list)
    end)

    it("skips a slot the list already covers with either tier's item, and keeps its count", function()
        local list = { { items = { 9206 }, want = 1 }, { items = { 250070 }, want = 4 } } -- Greater Strength, Bruscitti
        assert.are.same({ 5, 2, 0, 0 }, { ns.Presets.add(list, fury, "best", ns.Slots.groupOf) })
        assert.are.same({ items = { 9206 }, want = 1 }, list[1])
        assert.are.same({ items = { 250070 }, want = 4 }, list[2])
        assert.are.equal(7, #list)
    end)

    it("swaps best for budget: the cheaper items lead, the counts stay and the flask goes", function()
        local list = {}
        ns.Presets.add(list, fury, "best", ns.Slots.groupOf)
        list[2].want = 20 -- the Mongoose row
        assert.are.same({ 0, 3, 3, 1 }, { ns.Presets.add(list, fury, "budget", ns.Slots.groupOf) })
        assert.are.same({
            { items = { 9187, 13452 }, want = 20 },
            { items = { 9206, 12451 }, want = 3 },
            { items = { 12820, 12460, 246948 }, want = 6 },
            { items = { 20452, 250070, 250071 }, want = 12 },
            { items = { 18262 }, want = 6 },
            { items = { 13442 }, want = 10 },
        }, list)
    end)

    it("swaps budget for best and brings the flask back", function()
        local list = {}
        ns.Presets.add(list, fury, "budget", ns.Slots.groupOf)
        assert.are.same({ 1, 3, 3, 0 }, { ns.Presets.add(list, fury, "best", ns.Slots.groupOf) })
        assert.are.same({ 13452, 9187 }, list[1].items)
        assert.are.same({ items = { 13510 }, want = 2 }, list[7])
    end)

    it("changes nothing when the tier is already on the list", function()
        local list = {}
        ns.Presets.add(list, fury, "budget", ns.Slots.groupOf)
        assert.are.same({ 0, 6, 0, 0 }, { ns.Presets.add(list, fury, "budget", ns.Slots.groupOf) })
    end)

    it("leaves the player's own rows alone when swapping", function()
        local list = {
            { items = { 13446 }, want = 10 }, -- Major Healing Potion, not in the preset
            { items = { 13452 }, want = 3 }, -- the best elixir alone, so not the preset's row
            { items = { 246948, 12820, 12460 }, want = 6 }, -- led by a third item the player chose
        }
        ns.Presets.add(list, fury, "budget", ns.Slots.groupOf)
        assert.are.same({ 13446 }, list[1].items)
        assert.are.same({ 13452 }, list[2].items)
        assert.are.same({ 246948, 12820, 12460 }, list[3].items)
    end)
end)

describe("Presets.has", function()
    local FLASK, MONGOOSE, AGILITY = 13510, 13452, 9187
    local PRESET = { { best = FLASK, budget = false, want = 2 }, { best = MONGOOSE, budget = AGILITY, want = 3 } }
    local ns

    before_each(function()
        ns = loadAll()
    end)

    -- Whether list has the best and the budget tier.
    local function tiers(list)
        local function has(tier)
            return ns.Presets.has(list, PRESET, tier, ns.Slots.groupOf)
        end
        return { best = has("best"), budget = has("budget") }
    end

    local function filled(tier)
        local list = {}
        ns.Presets.add(list, PRESET, tier, ns.Slots.groupOf)
        return list
    end

    it("tells which tier is on the list, and leaves the list as it is", function()
        local best = filled("best")
        assert.are.same({ best = true, budget = false }, tiers(best))
        assert.are.same(filled("best"), best)
        assert.are.same({ best = false, budget = true }, tiers(filled("budget")))
    end)

    it("doesn't mind changed counts and the player's own rows", function()
        local list = filled("best")
        list[2].want = 20
        table.insert(list, 1, { items = { 9240 }, want = 1 })
        assert.are.same({ best = true, budget = false }, tiers(list))
    end)

    it("finds neither once a row is removed, nor on an empty list", function()
        local noFlask, noElixir = filled("best"), filled("best")
        table.remove(noFlask, 1)
        table.remove(noElixir, 2)
        for _, list in ipairs({ noFlask, noElixir, {} }) do
            assert.are.same({ best = false, budget = false }, tiers(list))
        end
    end)

    it("finds neither when the budget tier's list has the flask, which picking Budget would remove", function()
        local list = filled("budget")
        list[#list + 1] = { items = { FLASK }, want = 2 }
        assert.are.same({ best = false, budget = false }, tiers(list))
    end)

    it("tells every spec's two tiers apart", function()
        for key, preset in pairs(ns.Presets.LISTS) do
            for _, tier in ipairs({ "best", "budget" }) do
                local list = {}
                ns.Presets.add(list, preset, tier, ns.Slots.groupOf)
                assert.are.equal(tier == "best", ns.Presets.has(list, preset, "best", ns.Slots.groupOf), key)
                assert.are.equal(tier == "budget", ns.Presets.has(list, preset, "budget", ns.Slots.groupOf), key)
            end
        end
    end)
end)

describe("Presets.uses", function()
    it("knows the items of every spec's preset, and no others", function()
        local ns = loadAll()
        assert.is_true(ns.Presets.uses(13603, ns.Slots.groupOf)) -- Major Spellstone
        assert.is_true(ns.Presets.uses(9187, ns.Slots.groupOf)) -- a budget item
        assert.is_false(ns.Presets.uses(11815, ns.Slots.groupOf)) -- Hand of Justice, a trinket
    end)
end)

describe("Presets.wantFor", function()
    local ns, fury

    before_each(function()
        ns = loadAll()
        fury = ns.Presets.LISTS["WARRIOR:Fury"]
    end)

    it("gives the count of the preset's slot, for any item that fills it", function()
        assert.are.equal(10, ns.Presets.wantFor(fury, 13442, ns.Slots.groupOf)) -- Mighty Rage Potion
        assert.are.equal(3, ns.Presets.wantFor(fury, 9187, ns.Slots.groupOf)) -- the budget agility elixir
        assert.are.equal(12, ns.Presets.wantFor(fury, 250071, ns.Slots.groupOf)) -- another Strength food
    end)

    it("gives nil for an item the preset has no slot for", function()
        assert.is_nil(ns.Presets.wantFor(fury, 13446, ns.Slots.groupOf)) -- Major Healing Potion
    end)
end)
