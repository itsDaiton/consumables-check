local addon = require("spec.helpers.addon")

local FLASK, MONGOOSE, DUMPLINGS, BRUSCITTI = 13510, 13452, 20452, 250070

local function loadShare()
    local ns = {}
    addon.load("Locale.lua", ns)
    addon.load("Inventory.lua", ns)
    addon.load("Share.lua", ns)
    return ns.Share
end

describe("Share", function()
    local Share, list

    before_each(function()
        Share = loadShare()
        list = { { items = { FLASK }, want = 2 }, { items = { DUMPLINGS, BRUSCITTI }, want = 12 } }
    end)

    it("writes a list as one short line, with a slot row's items together", function()
        assert.are.equal("CC1:13510x2,20452/250070x12", Share.encode(list))
    end)

    it("reads back what it wrote", function()
        assert.are.same(list, Share.decode(Share.encode(list)))
    end)

    it("ignores spaces and line breaks that a chat program added", function()
        assert.are.same(list, Share.decode("  CC1:13510x2,\n20452/250070 x12 \n"))
    end)

    it("refuses anything that isn't a whole list", function()
        for _, text in ipairs({
            "",
            "hello",
            "CC1:",
            "CC1:13510",
            "CC1:13510x2,",
            "CC1:13510x2,,13452x1",
            "CC1:x2",
            "CC1:0x2",
            "CC1:13510x0",
            "CC1:13510x1001",
            "CC1:20452/x2",
            "CC1:/20452x2",
            "CC1:20452//250070x2",
            "CC1:13510x2,13510x3",
            "CC1:13510/13510x3",
            "CC1:99999999999999999999x3",
            "a CC1:13510x2",
        }) do
            local rows, reason = Share.decode(text)
            assert.is_nil(rows, text)
            assert.are.equal("broken", reason)
        end
    end)

    it("refuses more rows than anyone needs, since each one makes a frame", function()
        local rows = {}
        for i = 1, 101 do
            rows[i] = i .. "x1"
        end
        assert.is_nil(Share.decode("CC1:" .. table.concat(rows, ",")))
        assert.are.equal(100, #Share.decode("CC1:" .. table.concat(rows, ",", 1, 100)))
    end)

    it("tells a list from a newer version apart", function()
        assert.are.same({ nil, "newer" }, { Share.decode("CC2:something else") })
    end)

    it("says what an import would do before doing it", function()
        local text = "CC1:13452x3"
        assert.are.same({ true, "This replaces your list. Rows now: 2, after: 1." }, { Share.preview(text, list) })
        assert.are.same({ true, "This fills your empty list. Rows: 1." }, { Share.preview(text, {}) })
        assert.are.same(
            { false, "That isn't a whole list. Copy all of it and try again." },
            { Share.preview("CC", list) }
        )
        assert.are.same(
            { false, "That list is from a newer version of Consumables Check. Update the addon to import it." },
            { Share.preview("CC2:1", list) }
        )
        assert.are.same({ false, "" }, { Share.preview(" \n", list) })
    end)

    it("replaces only the named list, and only with a good text", function()
        local db = { lists = { ["WARRIOR:Fury"] = list, ["WARRIOR:Arms"] = {} } }
        assert.are.equal(
            "That isn't a whole list. Copy all of it and try again.",
            Share.import("nonsense", db.lists, "WARRIOR:Fury", "Fury")
        )
        assert.are.equal(list, db.lists["WARRIOR:Fury"])
        assert.are.equal("Fury: list imported. Rows: 1.", Share.import("CC1:13452x3", db.lists, "WARRIOR:Fury", "Fury"))
        assert.are.same({ { items = { MONGOOSE }, want = 3 } }, db.lists["WARRIOR:Fury"])
        assert.are.same({}, db.lists["WARRIOR:Arms"])
    end)
end)
