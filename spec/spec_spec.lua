-- Tests for Spec.lua: which list is active for a character.
local addon = require("spec.helpers.addon")

local function loadSpec()
    return addon.load("Spec.lua", {}).Spec
end

-- A warrior's three trees. key is the stable token Core.lua will pick; name is what the player reads.
local function warrior(arms, fury, prot)
    return {
        { key = "Arms", name = "Arms", points = arms },
        { key = "Fury", name = "Fury", points = fury },
        { key = "Protection", name = "Protection", points = prot },
    }
end

describe("Spec.primaryTree", function()
    local Spec

    before_each(function()
        Spec = loadSpec()
    end)

    it("is the tree with the most points", function()
        assert.are.equal("Fury", Spec.primaryTree(warrior(5, 31, 0)).key)
    end)

    it("has none before any points are spent", function()
        assert.is_nil(Spec.primaryTree(warrior(0, 0, 0)))
    end)

    it("has none when two trees share the most points", function()
        assert.is_nil(Spec.primaryTree(warrior(10, 10, 3)))
    end)

    it("still picks a clear leader when the other two tie", function()
        assert.are.equal("Protection", Spec.primaryTree(warrior(4, 4, 20)).key)
    end)

    it("has none when there are no trees", function()
        assert.is_nil(Spec.primaryTree({}))
    end)
end)

describe("Spec.listKey", function()
    local Spec

    before_each(function()
        Spec = loadSpec()
    end)

    it("uses the primary tree, chosen automatically", function()
        local key, source = Spec.listKey("WARRIOR", warrior(5, 31, 0), nil)
        assert.are.equal("WARRIOR:Fury", key)
        assert.are.equal("auto", source)
    end)

    it("falls back to the class's General list when there's no primary tree", function()
        local key, source = Spec.listKey("WARRIOR", warrior(0, 0, 0), nil)
        assert.are.equal("WARRIOR:General", key)
        assert.are.equal("fallback", source)
    end)

    it("falls back on a tie too", function()
        assert.are.equal("WARRIOR:General", (Spec.listKey("WARRIOR", warrior(10, 10, 0), nil)))
    end)

    it("prefers the character's manual choice over the talents", function()
        local key, source = Spec.listKey("WARRIOR", warrior(5, 31, 0), "WARRIOR:Protection")
        assert.are.equal("WARRIOR:Protection", key)
        assert.are.equal("manual", source)
    end)
end)

describe("Spec.findTree", function()
    local Spec

    before_each(function()
        Spec = loadSpec()
    end)

    -- A druid's trees, two of which start with the same letters.
    local druid = {
        { key = "Balance", name = "Balance", points = 0 },
        { key = "Feral", name = "Feral Combat", points = 0 },
        { key = "Restoration", name = "Restoration", points = 0 },
    }

    it("finds a tree by its full name, ignoring case", function()
        assert.are.equal("Restoration", Spec.findTree(druid, "RESTORATION").key)
    end)

    it("finds a tree by the start of its name", function()
        assert.are.equal("Fury", Spec.findTree(warrior(0, 0, 0), "fur").key)
        assert.are.equal("Protection", Spec.findTree(warrior(0, 0, 0), "prot").key)
        assert.are.equal("Feral", Spec.findTree(druid, "feral").key)
    end)

    it("ignores spaces around what was typed", function()
        assert.are.equal("Balance", Spec.findTree(druid, "  bal ").key)
    end)

    it("refuses a start that fits more than one tree", function()
        local trees = {
            { key = "Fire", name = "Fire", points = 0 },
            { key = "Frost", name = "Frost", points = 0 },
        }
        local tree, reason = Spec.findTree(trees, "f")
        assert.is_nil(tree)
        assert.are.equal("ambiguous", reason)
    end)

    it("says when nothing fits", function()
        local tree, reason = Spec.findTree(druid, "holy")
        assert.is_nil(tree)
        assert.are.equal("none", reason)
    end)

    it("says nothing fits for empty input", function()
        assert.are.same({ nil, "none" }, { Spec.findTree(druid, "   ") })
    end)
end)

describe("Spec.characterKey", function()
    it("joins name and realm the way saved overrides are keyed", function()
        assert.are.equal("Thrall-Silvermoon", loadSpec().characterKey("Thrall", "Silvermoon"))
    end)
end)
