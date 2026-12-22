local addon = require("spec.helpers.addon")

local function loadBuffs()
    local ns = {}
    addon.load("Locale.lua", ns)
    addon.load("Buffs.lua", ns)
    return ns.Buffs
end

-- Spell IDs seen in game on Forever (the probe for #42).
local FLASK_OF_THE_TITANS = 17626
local ELIXIR_OF_THE_MONGOOSE = 17538

describe("Buffs.kind", function()
    local Buffs

    before_each(function()
        Buffs = loadBuffs()
    end)

    it("tracks flasks and elixirs by their spell, and food and drink by Well Fed", function()
        assert.are.equal("spell", Buffs.kind(0, 3)) -- flask
        assert.are.equal("spell", Buffs.kind(0, 2)) -- elixir
        assert.are.equal("wellfed", Buffs.kind(0, 5)) -- food and drink
    end)

    it("tracks the Jujus by their spell, though the game files them as quest items", function()
        assert.are.equal("spell", Buffs.kind(12, 0, 12451)) -- Juju Power
        assert.are.equal("spell", Buffs.kind(12, 0, 12460)) -- Juju Might
        assert.is_nil(Buffs.kind(12, 0, 12450)) -- any other quest item
    end)

    it("doesn't track potions, bandages or anything that isn't a consumable", function()
        assert.is_nil(Buffs.kind(0, 1)) -- potion
        assert.is_nil(Buffs.kind(0, 7)) -- bandage
        assert.is_nil(Buffs.kind(4, 3)) -- armor
        assert.is_nil(Buffs.kind(nil, nil)) -- item the game doesn't know
    end)
end)

describe("Buffs.collect and Buffs.active", function()
    local Buffs, auras

    before_each(function()
        Buffs = loadBuffs()
        -- The buffs from the probe: Well Fed has a Forever-only spell ID, so food matches it by name.
        auras = Buffs.collect({
            { name = "Well Fed", spellID = 1248422 },
            { name = "Elixir of the Mongoose", spellID = ELIXIR_OF_THE_MONGOOSE },
        })
    end)

    it("finds a flask or elixir by its use spell", function()
        assert.is_true(Buffs.active("spell", ELIXIR_OF_THE_MONGOOSE, auras))
        assert.is_false(Buffs.active("spell", FLASK_OF_THE_TITANS, auras))
    end)

    it("counts food as active while any Well Fed buff is on", function()
        assert.is_true(Buffs.active("wellfed", nil, auras))
        assert.is_false(Buffs.active("wellfed", nil, Buffs.collect({})))
    end)

    it("can't tell before the item's spell has loaded, or for an untracked item", function()
        assert.is_nil(Buffs.active("spell", nil, auras))
        assert.is_nil(Buffs.active(nil, nil, auras))
    end)
end)
