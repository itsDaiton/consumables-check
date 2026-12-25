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

    it(
        "tracks sharpening stones, weightstones, oils and poisons on the weapon, and nothing else of their type",
        function()
            assert.are.equal("weapon", Buffs.kind(0, 8, 18262)) -- Elemental Sharpening Stone
            assert.are.equal("weapon", Buffs.kind(0, 8, 3239)) -- Rough Weightstone
            assert.are.equal("weapon", Buffs.kind(0, 8, 20748)) -- Brilliant Mana Oil
            assert.are.equal("weapon", Buffs.kind(0, 8, 2892)) -- Deadly Poison
            assert.is_nil(Buffs.kind(0, 8, 20520)) -- Dark Rune
        end
    )

    it("tracks a learned item by its spell, unless the game's type already says how", function()
        local learned = { [8410] = true, [20452] = true, [20748] = true }
        assert.are.equal("spell", Buffs.kind(0, 8, 8410, learned)) -- R.O.I.D.S.
        assert.are.equal("wellfed", Buffs.kind(0, 5, 20452, learned)) -- Smoked Desert Dumplings
        assert.are.equal("weapon", Buffs.kind(0, 8, 20748, learned)) -- Brilliant Mana Oil
        assert.is_nil(Buffs.kind(0, 8, 8411, learned))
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

    describe("for a weapon item", function()
        local WEAPON, ARMOR = 2, 4 -- item classes
        local function active(...)
            return Buffs.active("weapon", nil, Buffs.collect({}, { ... }))
        end

        it("is on once every equipped weapon has something on it", function()
            assert.is_true(active({ classID = WEAPON, enchanted = true }))
            assert.is_false(active({ classID = WEAPON, enchanted = false }))
            assert.is_true(active({ classID = WEAPON, enchanted = true }, { classID = WEAPON, enchanted = true }))
            assert.is_false(active({ classID = WEAPON, enchanted = true }, { classID = WEAPON, enchanted = false }))
            assert.is_false(active({ classID = WEAPON, enchanted = false }, { classID = WEAPON, enchanted = true }))
        end)

        it("ignores a shield or held item, and can't tell without a weapon", function()
            assert.is_true(active({ classID = WEAPON, enchanted = true }, { classID = ARMOR, enchanted = false }))
            assert.is_nil(active({ classID = ARMOR, enchanted = false }))
            assert.is_nil(active())
        end)

        it("can't tell when the game doesn't say what is on your weapons", function()
            assert.is_nil(Buffs.active("weapon", nil, Buffs.collect({})))
        end)
    end)

    it("calls a buff lasting from ten minutes on", function()
        local lasting = Buffs.collect({
            { name = "Rage of Ages", spellID = 10667, duration = 3600 },
            { name = "Juju Ember", spellID = 16326, duration = 600 },
            { name = "Almost", spellID = 1, duration = 599 },
            { name = "Fire Protection", spellID = 17543, duration = 120 },
            { name = "Until cancelled", spellID = 2, duration = 0 },
            { name = "No duration", spellID = 3 },
        }).lasting
        assert.are.same({ [10667] = true, [16326] = true }, lasting)
    end)

    it("can't tell before the item's spell has loaded, or for an untracked item", function()
        assert.is_nil(Buffs.active("spell", nil, auras))
        assert.is_nil(Buffs.active(nil, nil, auras))
    end)
end)
