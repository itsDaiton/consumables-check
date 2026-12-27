-- Tests for Settings.lua: what the options page registers with the game, through a fake Settings API.
local addon = require("spec.helpers.addon")

local FAKED = { "Settings", "CreateSettingsButtonInitializer" }

describe("SettingsPage.create", function()
    local saved, page, calls, SettingsPage

    before_each(function()
        saved = {}
        for _, name in ipairs(FAKED) do
            saved[name] = _G[name]
        end
        page = { checkboxes = {}, buttons = {} }
        calls = {}
        local category = {
            GetID = function()
                return 42
            end,
        }
        _G.Settings = {
            RegisterVerticalLayoutCategory = function(name)
                page.name = name
                return category,
                    {
                        AddInitializer = function(_, button)
                            page.buttons[#page.buttons + 1] = button
                        end,
                    }
            end,
            RegisterProxySetting = function(_, variable, kind, name, default, get, set)
                return { variable = variable, kind = kind, name = name, default = default, get = get, set = set }
            end,
            CreateCheckbox = function(_, setting, tooltip)
                setting.tooltip = tooltip
                page.checkboxes[#page.checkboxes + 1] = setting
            end,
            RegisterAddOnCategory = function(registered)
                page.registered = registered == category
            end,
            OpenToCategory = function(id)
                page.opened = id
            end,
        }
        _G.CreateSettingsButtonInitializer = function(name, text, onClick, tooltip, inSearch)
            return { name = name, text = text, click = onClick, tooltip = tooltip, inSearch = inSearch }
        end
        local ns = {}
        addon.load("Locale.lua", ns)
        SettingsPage = addon.load("Settings.lua", ns).SettingsPage
    end)

    after_each(function()
        for _, name in ipairs(FAKED) do
            _G[name] = saved[name]
        end
    end)

    local function create()
        SettingsPage.create({
            isShown = function()
                return "shown?"
            end,
            setShown = function(on)
                calls[#calls + 1] = { "shown", on }
            end,
            isMinimapShown = function()
                return "minimap?"
            end,
            setMinimapShown = function(on)
                calls[#calls + 1] = { "minimap", on }
            end,
            isSeparate = function()
                return "separate?"
            end,
            setSeparate = function(on)
                calls[#calls + 1] = { "separate", on }
            end,
            dock = function()
                calls[#calls + 1] = { "dock" }
            end,
        })
    end

    it(
        "registers a page named after the addon with three checkboxes, all but the separate lists on by default",
        function()
            create()
            assert.are.equal("Consumables Check", page.name)
            assert.is_true(page.registered)
            local names, defaults = {}, {}
            for i, setting in ipairs(page.checkboxes) do
                names[i], defaults[i] = setting.name, setting.default
                assert.are.equal("boolean", setting.kind)
            end
            assert.are.same(
                { "Show the checklist", "Show the minimap button", "Separate lists for this character" },
                names
            )
            assert.are.same({ true, true, false }, defaults)
            assert.are_not.equal(page.checkboxes[1].variable, page.checkboxes[2].variable)
            assert.are_not.equal(page.checkboxes[2].variable, page.checkboxes[3].variable)
        end
    )

    it("reads and changes what each checkbox stands for", function()
        create()
        assert.are.equal("shown?", page.checkboxes[1].get())
        assert.are.equal("minimap?", page.checkboxes[2].get())
        page.checkboxes[1].set(false)
        page.checkboxes[2].set(true)
        assert.are.equal("separate?", page.checkboxes[3].get())
        page.checkboxes[3].set(true)
        assert.are.same({ { "shown", false }, { "minimap", true }, { "separate", true } }, calls)
    end)

    it("has a button that docks the checklist", function()
        create()
        assert.are.equal(1, #page.buttons)
        assert.are.equal("Put it back", page.buttons[1].text)
        page.buttons[1].click()
        assert.are.same({ { "dock" } }, calls)
    end)

    it("does nothing when the game has no settings API", function()
        _G.Settings = nil
        create()
        assert.is_nil(page.name)
        assert.is_false(SettingsPage.open())
    end)

    it("opens its page by the page's ID, and says that it did", function()
        create()
        assert.is_true(SettingsPage.open())
        assert.are.equal(42, page.opened)
    end)

    it("has no page to open when the settings API lacks what the page needs", function()
        _G.Settings.RegisterProxySetting = nil
        create()
        assert.is_false(SettingsPage.open())
        assert.is_nil(page.opened)
    end)

    it("says that it didn't when the game can't open a page", function()
        create()
        _G.Settings.OpenToCategory = nil
        assert.is_false(SettingsPage.open())
    end)
end)
