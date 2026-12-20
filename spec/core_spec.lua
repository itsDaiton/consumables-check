local addon = require("spec.helpers.addon")

local POTION = 13446
local MONGOOSE = 13452

-- Core.lua touches these globals. Fake only those, and put the originals back.
local FAKED = {
    "CreateFrame",
    "print",
    "ConsumablesCheckDB",
    "CharacterFrame",
    "C_Item",
    "UnitClass",
    "SlashCmdList",
    "SLASH_CONSUMABLESCHECK1",
    "SLASH_CONSUMABLESCHECK2",
}

-- game.items[itemID] = { count, name, icon }; an item without a name hasn't loaded yet.
local function withFakeGame(run)
    local saved = {}
    for _, name in ipairs(FAKED) do
        saved[name] = _G[name]
    end
    local frame = {}
    frame.RegisterEvent = function() end
    frame.UnregisterEvent = function() end
    function frame:SetScript(_, handler)
        self.onEvent = handler
    end
    local printed = {}
    local game = { items = {}, requested = {}, sheetShown = false }

    _G.CreateFrame = function()
        return frame
    end
    _G.print = function(message)
        printed[#printed + 1] = message
    end
    _G.SlashCmdList = {}
    _G.UnitClass = function()
        return "Warrior", "WARRIOR", 1
    end
    _G.CharacterFrame = {
        HookScript = function(_, script, handler)
            game[script] = handler
        end,
        IsShown = function()
            return game.sheetShown
        end,
    }
    _G.C_Item = {
        GetItemCount = function(itemID)
            return game.items[itemID] and game.items[itemID].count or 0
        end,
        GetItemNameByID = function(itemID)
            return game.items[itemID] and game.items[itemID].name
        end,
        GetItemIconByID = function(itemID)
            return game.items[itemID] and game.items[itemID].icon or 134400
        end,
        RequestLoadItemDataByID = function(itemID)
            game.requested[#game.requested + 1] = itemID
        end,
    }

    local ok, err = pcall(run, frame, printed, game)
    for _, name in ipairs(FAKED) do
        _G[name] = saved[name]
    end
    if not ok then
        error(err, 0)
    end
end

local function loadCore()
    local ns = {}
    for _, fileName in ipairs(addon.tocFiles()) do
        addon.load(fileName, ns)
    end
    return ns
end

-- Logs in with the given saved data and records what the panel is asked to draw.
local function logIn(frame, saved)
    _G.ConsumablesCheckDB = saved
    local ns = loadCore()
    local drawn = {}
    ns.UI.render = function(model)
        drawn[#drawn + 1] = model
    end
    ns.UI.hide = function()
        drawn[#drawn + 1] = "hidden"
    end
    frame:onEvent("ADDON_LOADED", addon.NAME)
    return ns, drawn
end

describe("Core", function()
    describe("InitDB", function()
        it("creates the defaults when nothing is saved", function()
            withFakeGame(function()
                local ns = loadCore()
                local db = ns.InitDB(nil)
                assert.are.same({ version = 1, enabled = true, lists = {}, overrides = {} }, db)
            end)
        end)

        it("keeps saved values and fills in missing keys", function()
            withFakeGame(function()
                local ns = loadCore()
                local saved = { version = 1, enabled = false, lists = { ["WARRIOR:Fury"] = { [13446] = 10 } } }
                local db = ns.InitDB(saved)
                assert.is_false(db.enabled)
                assert.are.equal(10, db.lists["WARRIOR:Fury"][13446])
                assert.are.same({}, db.overrides)
            end)
        end)
    end)

    describe("on ADDON_LOADED", function()
        it("sets up the saved table and says it loaded", function()
            withFakeGame(function(frame, printed)
                _G.ConsumablesCheckDB = nil
                local ns = loadCore()
                frame:onEvent("ADDON_LOADED", addon.NAME)
                assert.are.equal(ns.db, _G.ConsumablesCheckDB)
                assert.are.equal(1, ns.db.version)
                assert.are.equal("Consumables Check dev loaded.", printed[1])
            end)
        end)

        it("ignores other addons loading", function()
            withFakeGame(function(frame, printed)
                _G.ConsumablesCheckDB = nil
                local ns = loadCore()
                frame:onEvent("ADDON_LOADED", "SomeOtherAddon")
                assert.is_nil(ns.db)
                assert.are.equal(0, #printed)
            end)
        end)
    end)

    describe("the panel", function()
        it("draws the class's General list when the character sheet opens", function()
            withFakeGame(function(frame, _, game)
                game.items[POTION] = { count = 3, name = "Major Healing Potion", icon = 134834 }
                local _, drawn = logIn(frame, { version = 1, lists = { ["WARRIOR:General"] = { [POTION] = 10 } } })
                game.OnShow()
                assert.are.equal(1, #drawn)
                assert.are.equal("General · no main tree yet", drawn[1].subtitle)
                local potion = { icon = 134834, name = "Major Healing Potion", loaded = true, count = "3/10" }
                potion.stocked = false
                assert.are.same({ potion }, drawn[1].lines)
            end)
        end)

        it("stays hidden while the addon is turned off", function()
            withFakeGame(function(frame, _, game)
                local _, drawn = logIn(frame, { version = 1, enabled = false })
                game.OnShow()
                assert.are.same({ "hidden" }, drawn)
            end)
        end)

        it("asks for an item's name it doesn't have and redraws when it arrives", function()
            withFakeGame(function(frame, _, game)
                game.items[MONGOOSE] = { count = 2 }
                local _, drawn = logIn(frame, { version = 1, lists = { ["WARRIOR:General"] = { [MONGOOSE] = 5 } } })
                game.sheetShown = true
                game.OnShow()
                assert.are.same({ MONGOOSE }, game.requested)
                assert.are.equal("item 13452", drawn[1].lines[1].name)

                game.items[MONGOOSE].name = "Elixir of the Mongoose"
                frame:onEvent("ITEM_DATA_LOAD_RESULT", MONGOOSE, true)
                assert.are.equal(2, #drawn)
                assert.are.equal("Elixir of the Mongoose", drawn[2].lines[1].name)
            end)
        end)

        it("redraws when the bags change while the sheet is open, and only then", function()
            withFakeGame(function(frame, _, game)
                game.items[POTION] = { count = 3, name = "Major Healing Potion", icon = 134834 }
                local _, drawn = logIn(frame, { version = 1, lists = { ["WARRIOR:General"] = { [POTION] = 10 } } })
                frame:onEvent("BAG_UPDATE_DELAYED")
                assert.are.equal(0, #drawn)

                game.sheetShown = true
                game.items[POTION].count = 10
                frame:onEvent("BAG_UPDATE_DELAYED")
                assert.are.equal(1, #drawn)
                assert.are.equal("10/10", drawn[1].lines[1].count)
                assert.is_true(drawn[1].lines[1].stocked)
            end)
        end)

        it("doesn't redraw for an item the game failed to load", function()
            withFakeGame(function(frame, _, game)
                local _, drawn = logIn(frame, { version = 1, lists = { ["WARRIOR:General"] = { [MONGOOSE] = 5 } } })
                game.sheetShown = true
                frame:onEvent("ITEM_DATA_LOAD_RESULT", MONGOOSE, false)
                assert.are.equal(0, #drawn)
            end)
        end)
    end)

    describe("/ccheck", function()
        it("is registered as /ccheck and /consumablescheck", function()
            withFakeGame(function(frame)
                logIn(frame, { version = 1 })
                assert.are.equal("/ccheck", _G.SLASH_CONSUMABLESCHECK1)
                assert.are.equal("/consumablescheck", _G.SLASH_CONSUMABLESCHECK2)
                assert.is_function(_G.SlashCmdList.CONSUMABLESCHECK)
            end)
        end)

        it("adds a shift-clicked item to the General list, says so and redraws the open panel", function()
            withFakeGame(function(frame, printed, game)
                game.items[POTION] = { count = 3, name = "Major Healing Potion", icon = 134834 }
                local ns, drawn = logIn(frame, { version = 1 })
                game.sheetShown = true
                local link = "|cffffffff|Hitem:13446::::::::60:::::|h[Major Healing Potion]|h|r"
                _G.SlashCmdList.CONSUMABLESCHECK("add " .. link .. " 10")
                assert.are.same({ [POTION] = 10 }, ns.db.lists["WARRIOR:General"])
                assert.are.equal("Major Healing Potion: want 10.", printed[#printed])
                assert.are.equal("3/10", drawn[#drawn].lines[1].count)
            end)
        end)

        it("turns the panel off and on, and keeps the choice in saved data", function()
            withFakeGame(function(frame, printed, game)
                local ns, drawn = logIn(frame, { version = 1 })
                game.sheetShown = true
                _G.SlashCmdList.CONSUMABLESCHECK("")
                assert.is_false(ns.db.enabled)
                assert.are.equal("Checklist hidden. Type /ccheck to show it again.", printed[#printed])
                assert.are.equal("hidden", drawn[#drawn])

                _G.SlashCmdList.CONSUMABLESCHECK("")
                assert.is_true(ns.db.enabled)
                assert.are.equal("General · no main tree yet", drawn[#drawn].subtitle)
            end)
        end)

        it("doesn't redraw while the sheet is closed", function()
            withFakeGame(function(frame)
                local _, drawn = logIn(frame, { version = 1 })
                _G.SlashCmdList.CONSUMABLESCHECK("add 13446 10")
                assert.are.equal(0, #drawn)
            end)
        end)
    end)

    describe("saved data", function()
        -- The game writes ConsumablesCheckDB at logout or /reload and hands the same contents back before
        -- ADDON_LOADED (verified in game, docs/forever-api.md). A new log-in with that table is a reload.
        it("keeps a list, an override and the on/off choice made with /ccheck through a reload", function()
            withFakeGame(function(frame)
                logIn(frame, nil)
                _G.SlashCmdList.CONSUMABLESCHECK("add 13446 10")
                _G.SlashCmdList.CONSUMABLESCHECK("")
                local written = _G.ConsumablesCheckDB
                written.overrides["Daiton-Realm"] = "WARRIOR:Fury"

                local ns = logIn(frame, written)
                assert.are.same({ [POTION] = 10 }, ns.db.lists["WARRIOR:General"])
                assert.is_false(ns.db.enabled)
                assert.are.equal("WARRIOR:Fury", ns.db.overrides["Daiton-Realm"])
                assert.are.equal(1, ns.db.version)
            end)
        end)

        it("writes to the table in ConsumablesCheckDB, which is the one the game saves", function()
            withFakeGame(function(frame)
                local ns = logIn(frame, { version = 1, lists = {} })
                _G.SlashCmdList.CONSUMABLESCHECK("add 13446 10")
                assert.are.equal(_G.ConsumablesCheckDB, ns.db)
                assert.are.same({ [POTION] = 10 }, _G.ConsumablesCheckDB.lists["WARRIOR:General"])
            end)
        end)
    end)
end)
