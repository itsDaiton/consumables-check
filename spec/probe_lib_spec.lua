local PROBE_DIR = "tools/probe/ConsumablesCheckProbe/"

local function loadProbeLib()
    local ns = {}
    local chunk = assert(loadfile(PROBE_DIR .. "ProbeLib.lua"))
    chunk("ConsumablesCheckProbe", ns)
    return ns.ProbeLib
end

describe("ProbeLib", function()
    local Lib

    before_each(function()
        Lib = loadProbeLib()
    end)

    describe("resolve", function()
        local root = { C_Item = { GetItemCount = "count" }, CreateFrame = "frame" }

        it("finds a top-level name", function()
            assert.are.equal("frame", Lib.resolve(root, "CreateFrame"))
        end)

        it("finds a dotted name", function()
            assert.are.equal("count", Lib.resolve(root, "C_Item.GetItemCount"))
        end)

        it("returns nil when the namespace is missing", function()
            assert.is_nil(Lib.resolve(root, "C_Traits.GetTreeNodes"))
        end)

        it("returns nil when a part isn't a table", function()
            assert.is_nil(Lib.resolve(root, "CreateFrame.Something"))
        end)
    end)

    describe("plain", function()
        it("keeps strings, numbers and booleans", function()
            assert.are.same({ a = "x", b = 2, c = false }, Lib.plain({ a = "x", b = 2, c = false }))
        end)

        it("replaces functions with their type", function()
            assert.are.same({ fn = "<function>" }, Lib.plain({ fn = print }))
        end)

        it("stops at a cycle instead of looping forever", function()
            local looped = {}
            looped.self = looped
            local copy = Lib.plain(looped)
            local depth = 0
            while type(copy) == "table" do
                copy = copy.self
                depth = depth + 1
            end
            assert.are.equal("<table>", copy)
            assert.is_true(depth <= 8)
        end)
    end)

    describe("call", function()
        it("marks a missing function", function()
            assert.are.same({ missing = true }, Lib.call(nil))
        end)

        it("catches an error", function()
            local result = Lib.call(function()
                error("boom", 0)
            end)
            assert.is_false(result.ok)
            assert.are.equal("boom", result.error)
        end)

        it("keeps every return value, including nil in the middle", function()
            local result = Lib.call(function(a)
                return a, nil, "third"
            end, "first")
            assert.is_true(result.ok)
            assert.are.equal(3, result.count)
            assert.are.equal("first", result.values[1])
            assert.is_nil(result.values[2])
            assert.are.equal("third", result.values[3])
        end)

        it("counts no return values as zero", function()
            assert.are.equal(0, Lib.call(function() end).count)
        end)
    end)

    describe("first", function()
        it("returns the first value, even false", function()
            assert.is_false(Lib.first(Lib.call(function()
                return false
            end)))
        end)

        it("returns nil for a failed call", function()
            assert.is_nil(Lib.first(Lib.call(nil)))
        end)
    end)

    describe("pointsByGroup", function()
        it("adds up ranks per subtree, with no subtree as 'none'", function()
            local totals = Lib.pointsByGroup({
                { subTreeID = 10, ranksPurchased = 3 },
                { subTreeID = 10, ranksPurchased = 2 },
                { subTreeID = 11, ranksPurchased = 1 },
                { ranksPurchased = 4 },
                { subTreeID = 11 },
            })
            assert.are.same({ [10] = 5, [11] = 1, none = 4 }, totals)
        end)
    end)
end)

describe("ConsumablesCheckProbe.toc", function()
    it("lists only files that exist", function()
        for line in io.lines(PROBE_DIR .. "ConsumablesCheckProbe.toc") do
            if line ~= "" and not line:match("^#") then
                local file = io.open(PROBE_DIR .. line, "r")
                assert.is_not_nil(file, line .. " is in the probe TOC but not on disk")
                file:close()
            end
        end
    end)
end)
