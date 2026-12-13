local addon = require("spec.helpers.addon")

-- Core.lua touches three globals at load time. Fake only those, and put the originals back.
local function withFakeGame(run)
    local saved = { CreateFrame = CreateFrame, print = print, ConsumablesCheckDB = ConsumablesCheckDB }
    local frame = {}
    frame.RegisterEvent = function() end
    frame.UnregisterEvent = function() end
    function frame:SetScript(_, handler)
        self.onEvent = handler
    end
    local printed = {}

    _G.CreateFrame = function()
        return frame
    end
    _G.print = function(message)
        printed[#printed + 1] = message
    end

    local ok, err = pcall(run, frame, printed)
    for name, value in pairs(saved) do
        _G[name] = value
    end
    if not ok then
        error(err, 0)
    end
end

local function loadCore()
    local ns = {}
    addon.load("Locale.lua", ns)
    addon.load("Core.lua", ns)
    return ns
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
end)
