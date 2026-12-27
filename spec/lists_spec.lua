-- Tests for Lists.lua: which lists a character uses, and what turning its own on and off does.
local addon = require("spec.helpers.addon")

describe("Lists", function()
    local Lists, db
    local MAIN, ALT = "Main-Realm", "Alt-Realm"

    before_each(function()
        Lists = addon.load("Lists.lua", {}).Lists
        db = { characters = {}, lists = { ["WARRIOR:Fury"] = { { items = { 13446, 3928 }, want = 10 } } } }
    end)

    it("gives every character the shared lists until it has its own", function()
        assert.are.equal(db.lists, Lists.of(db, MAIN))
        assert.is_false(Lists.isSeparate(db, MAIN))
    end)

    it("starts a character's own lists as a copy, for that character only", function()
        Lists.setSeparate(db, ALT, true)
        assert.is_true(Lists.isSeparate(db, ALT))
        assert.is_false(Lists.isSeparate(db, MAIN))
        assert.are.equal(db.lists, Lists.of(db, MAIN))
        assert.are.same({ ["WARRIOR:Fury"] = { { items = { 13446, 3928 }, want = 10 } } }, Lists.of(db, ALT))
    end)

    it("keeps the copy apart from the shared lists, down to a row's items", function()
        Lists.setSeparate(db, ALT, true)
        local row = Lists.of(db, ALT)["WARRIOR:Fury"][1]
        row.want = 3
        row.items[2] = nil
        Lists.of(db, ALT)["WARRIOR:Arms"] = {}
        assert.are.same({ ["WARRIOR:Fury"] = { { items = { 13446, 3928 }, want = 10 } } }, db.lists)
    end)

    it("shows the shared lists when turned off, and the character's own unchanged when turned on again", function()
        Lists.setSeparate(db, ALT, true)
        Lists.of(db, ALT)["WARRIOR:Fury"][1].want = 3
        Lists.setSeparate(db, ALT, false)
        assert.are.equal(db.lists, Lists.of(db, ALT))
        assert.is_false(Lists.isSeparate(db, ALT))
        db.lists["WARRIOR:Fury"][1].want = 20
        Lists.setSeparate(db, ALT, true)
        assert.are.equal(3, Lists.of(db, ALT)["WARRIOR:Fury"][1].want)
    end)

    it("saves nothing when a character that never had its own turns them off", function()
        Lists.setSeparate(db, ALT, false)
        assert.are.same({}, db.characters)
    end)

    it("uses the shared lists while the game can't name the character", function()
        Lists.setSeparate(db, nil, true)
        assert.is_false(Lists.isSeparate(db, nil))
        assert.are.equal(db.lists, Lists.of(db, nil))
    end)
end)
