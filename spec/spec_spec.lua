-- Tests for Spec.lua: which list is active for a character.
local addon = require("spec.helpers.addon")

local function loadSpec()
    local ns = {}
    addon.load("Locale.lua", ns)
    return addon.load("Spec.lua", ns).Spec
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

describe("Spec.lists", function()
    local Spec = loadSpec()

    it("gives a class's list keys: its trees left to right, then General", function()
        assert.are.same(
            { "WARRIOR:Arms", "WARRIOR:Fury", "WARRIOR:Protection", "WARRIOR:General" },
            Spec.lists("WARRIOR")
        )
    end)

    it("gives only General for a class it doesn't know", function()
        assert.are.same({ "MONK:General" }, Spec.lists("MONK"))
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

-- Talent nodes as Core.lua reads them: the node's x position and the ranks bought. The warrior's columns
-- and spacing are from the game (docs/architecture.md).
local function node(posX, ranks)
    return { posX = posX, ranks = ranks }
end

describe("Spec.columnPoints", function()
    local Spec

    before_each(function()
        Spec = loadSpec()
    end)

    it("adds up the ranks in each of the three columns, left to right", function()
        local nodes = {
            node(1620, 5), -- Arms
            node(2220, 3),
            node(6220, 5), -- Fury
            node(5020, 2),
            node(9680, 1), -- Protection
            node(10880, 3),
            node(10280, 0),
        }
        assert.are.same({ 8, 7, 4 }, Spec.columnPoints(nodes))
    end)

    it("splits the warrior's real layout, where the gap between columns is about 2200 and inside one 600", function()
        local xs = { 1020, 1620, 2220, 2820, 5020, 5620, 6220, 6820, 9080, 9680, 10280, 10880 }
        local nodes = {}
        for i, x in ipairs(xs) do
            -- 1 rank in each Arms node, 2 in each Fury node, 3 in each Protection node
            nodes[i] = node(x, math.ceil(i / 4))
        end
        nodes[#nodes + 1] = node(9680, 5) -- a second node in a column adds to it
        assert.are.same({ 4, 8, 17 }, Spec.columnPoints(nodes))
    end)

    it("finds no columns in a tree with fewer than three x positions", function()
        assert.is_nil(Spec.columnPoints({}))
        assert.is_nil(Spec.columnPoints({ node(1020, 5), node(5020, 3) }))
    end)
end)

describe("Spec.trees", function()
    local Spec

    before_each(function()
        Spec = loadSpec()
    end)

    local warriorNodes = { node(1620, 5), node(2220, 12), node(6220, 31), node(5020, 3), node(9680, 0) }

    it("names a warrior's columns Arms, Fury and Protection, with their points", function()
        assert.are.same({
            { key = "Arms", name = "Arms", points = 17 },
            { key = "Fury", name = "Fury", points = 34 },
            { key = "Protection", name = "Protection", points = 0 },
        }, Spec.trees("WARRIOR", warriorNodes))
    end)

    it("keeps keys without spaces and shows the full name", function()
        local trees = Spec.trees("DRUID", warriorNodes)
        assert.are.equal("Feral", trees[2].key)
        assert.are.equal("Feral Combat", trees[2].name)
        assert.are.equal("BeastMastery", Spec.trees("HUNTER", warriorNodes)[1].key)
    end)

    it("has no trees for a class it doesn't know or a tree without three columns", function()
        assert.is_nil(Spec.trees("DEMONHUNTER", warriorNodes))
        assert.is_nil(Spec.trees("WARRIOR", {}))
    end)
end)
