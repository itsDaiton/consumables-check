local addon = require("spec.helpers.addon")

local function loadButton()
    local ns = {}
    addon.load("Locale.lua", ns)
    addon.load("MinimapButton.lua", ns)
    return ns.MinimapButton
end

local function near(expected, actual)
    assert.is_true(math.abs(expected - actual) < 0.001, ("expected %s, got %s"):format(expected, actual))
end

describe("MinimapButton.offset", function()
    local MinimapButton

    before_each(function()
        MinimapButton = loadButton()
    end)

    it("puts 0 degrees to the right of the center and counts counterclockwise", function()
        local x, y = MinimapButton.offset(0, 104)
        near(104, x)
        near(0, y)
        x, y = MinimapButton.offset(90, 104)
        near(0, x)
        near(104, y)
    end)

    it("puts the default 225 degrees at the bottom-left", function()
        local x, y = MinimapButton.offset(225, 104)
        near(-73.539, x)
        near(-73.539, y)
    end)
end)

describe("MinimapButton.angle", function()
    local MinimapButton

    before_each(function()
        MinimapButton = loadButton()
    end)

    it("turns an offset from the center back into degrees from 0 up to 360", function()
        near(90, MinimapButton.angle(0, 50))
        near(180, MinimapButton.angle(-50, 0))
        near(225, MinimapButton.angle(-30, -30))
        near(315, MinimapButton.angle(30, -30))
    end)

    it("round-trips with offset", function()
        local x, y = MinimapButton.offset(137, 104)
        near(137, MinimapButton.angle(x, y))
    end)
end)

describe("MinimapButton.tooltip", function()
    it("adds the list's status under its name, in green or red", function()
        local MinimapButton = loadButton()
        local stocked = MinimapButton.tooltip("Fury · from your talents", { text = "All stocked", stocked = true })
        local missing = MinimapButton.tooltip("Fury · from your talents", { text = "2 missing", stocked = false })
        assert.are.equal("|cff21ff21All stocked|r", stocked[3])
        assert.are.equal("|cffff21212 missing|r", missing[3])
        assert.are.equal("Left-click: open the character sheet", missing[4])
    end)

    it("says how many buffs are missing, in red, and nothing when none are", function()
        local MinimapButton = loadButton()
        local status = { text = "All stocked", stocked = true }
        local lines = MinimapButton.tooltip("Fury · from your talents", status, 2)
        assert.are.equal("|cffff2121Missing buffs: 2|r", lines[4])
        assert.are.equal("Left-click: open the character sheet", lines[5])
        assert.are.equal("Left-click: open the character sheet", MinimapButton.tooltip("Fury", status, 0)[4])
    end)

    it("names the addon and the active list, then what each mouse action does", function()
        local lines = loadButton().tooltip("Fury · from your talents")
        assert.are.same({
            "Consumables Check",
            "Fury · from your talents",
            "Left-click: open the character sheet",
            "Shift + left-click: open the settings",
            "Right-click: turn the checklist on or off",
            "Drag: move this button",
        }, lines)
    end)
end)

-- A stand-in for the frame API that remembers what each widget was given.
local function fakeWidget(fields)
    local widget = fields or {}
    widget.scripts = widget.scripts or {}
    widget.shown = widget.shown or false
    return setmetatable(widget, {
        __index = function(self, method)
            return function(_, ...)
                if method == "Show" then
                    self.shown = true
                elseif method == "Hide" then
                    self.shown = false
                elseif method == "SetShown" then
                    self.shown = ...
                elseif method == "SetPoint" then
                    self.point = { ... }
                elseif method == "SetScript" then
                    local script, handler = ...
                    self.scripts[script] = handler
                elseif method == "RegisterForDrag" then
                    self.dragButton = ...
                elseif method == "CreateTexture" then
                    return fakeWidget()
                end
            end
        end,
    })
end

describe("MinimapButton.create", function()
    local MinimapButton, saved, minimap, tooltip, clicks, cursor

    before_each(function()
        saved = { CreateFrame = _G.CreateFrame, GameTooltip = _G.GameTooltip }
        _G.CreateFrame = function(frameType, name, parent)
            return fakeWidget({ frameType = frameType, name = name, parent = parent })
        end
        tooltip = fakeWidget({ lines = {} })
        tooltip.SetText = function(self, text)
            self.lines = { text }
        end
        tooltip.AddLine = function(self, text)
            self.lines[#self.lines + 1] = text
        end
        _G.GameTooltip = tooltip
        -- A 198 x 198 minimap like Forever's, centered at (1000, 700), at UI scale 1.
        minimap = fakeWidget({
            GetWidth = function()
                return 198
            end,
            GetCenter = function()
                return 1000, 700
            end,
            GetEffectiveScale = function()
                return 1
            end,
        })
        clicks = {}
        cursor = { 1000, 700 }
        MinimapButton = loadButton()
    end)

    after_each(function()
        _G.CreateFrame = saved.CreateFrame
        _G.GameTooltip = saved.GameTooltip
    end)

    local function create(settings)
        return MinimapButton.create(minimap, settings, {
            click = function(button)
                clicks[#clicks + 1] = button
            end,
            subtitle = function()
                return "Fury · from your talents"
            end,
            status = function()
                return { text = "2 missing", stocked = false }
            end,
            missingBuffs = function()
                return 0
            end,
            cursor = function()
                return cursor[1], cursor[2]
            end,
        })
    end

    it("is a button on the minimap, just outside its edge at the saved angle", function()
        local button = create({ angle = 90, hidden = false })
        assert.are.equal("Button", button.frameType)
        assert.are.equal(minimap, button.parent)
        local _, relativeTo, _, x, y = unpack(button.point)
        assert.are.equal(minimap, relativeTo)
        near(0, x)
        near(104, y)
        assert.is_true(button.shown)
    end)

    it("stays hidden when the settings say so", function()
        local button = create({ angle = 225, hidden = true })
        assert.is_false(button.shown)
    end)

    it("passes which mouse button was clicked", function()
        local button = create({ angle = 225, hidden = false })
        button.scripts.OnClick(button, "LeftButton")
        button.scripts.OnClick(button, "RightButton")
        assert.are.same({ "LeftButton", "RightButton" }, clicks)
    end)

    it("shows the tooltip on hover and hides it on leave", function()
        local button = create({ angle = 225, hidden = false })
        button.scripts.OnEnter(button)
        local expected = MinimapButton.tooltip("Fury · from your talents", { text = "2 missing", stocked = false })
        assert.are.same(expected, tooltip.lines)
        assert.is_true(tooltip.shown)
        button.scripts.OnLeave(button)
        assert.is_false(tooltip.shown)
    end)

    it("follows the cursor around the edge while dragged and keeps the angle in the settings", function()
        local settings = { angle = 225, hidden = false }
        local button = create(settings)
        assert.are.equal("LeftButton", button.dragButton)
        button.scripts.OnDragStart(button)
        cursor = { 1000, 900 } -- straight above the center
        button.scripts.OnUpdate(button)
        near(90, settings.angle)
        local _, _, _, x, y = unpack(button.point)
        near(0, x)
        near(104, y)
        button.scripts.OnDragStop(button)
        assert.is_nil(button.scripts.OnUpdate)
    end)

    it("measures the cursor in the minimap's scale", function()
        minimap.GetEffectiveScale = function()
            return 2
        end
        local settings = { angle = 225, hidden = false }
        local button = create(settings)
        button.scripts.OnDragStart(button)
        -- At scale 2 the screen cursor (2000, 1600) is (1000, 800) in the minimap's units: above the center.
        cursor = { 2000, 1600 }
        button.scripts.OnUpdate(button)
        near(90, settings.angle)
    end)
end)

describe("MinimapButton.update", function()
    it("moves the button and shows or hides it", function()
        local MinimapButton = loadButton()
        local minimap = fakeWidget({
            GetWidth = function()
                return 198
            end,
        })
        local button = fakeWidget()
        MinimapButton.update(button, minimap, { angle = 0, hidden = true })
        local _, _, _, x, y = unpack(button.point)
        near(104, x)
        near(0, y)
        assert.is_false(button.shown)
        MinimapButton.update(button, minimap, { angle = 0, hidden = false })
        assert.is_true(button.shown)
    end)
end)
