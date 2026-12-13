local addon = require("spec.helpers.addon")

describe("ConsumablesCheck.toc", function()
    it("targets WoW Forever only", function()
        assert.are.equal("16001", addon.tocField("Interface"))
        assert.are.equal("camelot", addon.tocField("AllowLoadGameType"))
    end)

    it("saves the database variable Core.lua uses", function()
        assert.are.equal("ConsumablesCheckDB", addon.tocField("SavedVariables"))
    end)

    it("lists only files that exist", function()
        for _, fileName in ipairs(addon.tocFiles()) do
            local file = io.open(addon.DIR .. fileName, "r")
            assert.is_not_nil(file, fileName .. " is in the TOC but not on disk")
            file:close()
        end
    end)

    it("lists every .lua file in the addon folder, so none is silently skipped by the game", function()
        local listed = {}
        for _, fileName in ipairs(addon.tocFiles()) do
            listed[fileName] = true
        end
        -- penlight comes with busted
        for _, path in ipairs(require("pl.dir").getfiles(addon.DIR, "*.lua")) do
            local fileName = path:match("[^/\\]+$")
            assert.is_true(listed[fileName] == true, fileName .. " is on disk but not in the TOC")
        end
    end)

    it("loads Locale.lua first, because the other files read ns.L", function()
        assert.are.equal("Locale.lua", addon.tocFiles()[1])
    end)
end)
