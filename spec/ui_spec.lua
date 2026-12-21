local addon = require("spec.helpers.addon")

local POTION = 13446
local MONGOOSE = 13452

local function loadUI()
    local ns = {}
    addon.load("Locale.lua", ns)
    addon.load("UI.lua", ns)
    return ns.UI
end

-- Item data as the game would give it; an item missing here hasn't loaded yet.
local function itemsKnown(known)
    return function(itemID)
        local item = known[itemID]
        if item then
            return item.name, item.icon
        end
        return nil, 134400
    end
end

describe("UI.model", function()
    local UI

    before_each(function()
        UI = loadUI()
    end)

    it("names the list and says it is the fallback before any tree leads", function()
        local model = UI.model({ listName = "General", how = "fallback", rows = {}, item = itemsKnown({}) })
        assert.are.equal("Consumables Check", model.title)
        assert.are.equal("General · no main tree yet", model.subtitle)
    end)

    it("says whether the list came from talents or from /ccheck spec", function()
        local auto = UI.model({ listName = "Fury", how = "auto", rows = {}, item = itemsKnown({}) })
        local manual = UI.model({ listName = "Protection", how = "manual", rows = {}, item = itemsKnown({}) })
        assert.are.equal("Fury · from your talents", auto.subtitle)
        assert.are.equal("Protection · chosen with /ccheck spec", manual.subtitle)
    end)

    it("shows a hint and no lines for an empty list", function()
        local model = UI.model({ listName = "General", how = "fallback", rows = {}, item = itemsKnown({}) })
        assert.are.equal("Nothing on this list yet.\nAdd items with /ccheck add <item> <count>", model.empty)
        assert.are.same({}, model.lines)
    end)

    it("offers the preset in the hint when the list's spec has one", function()
        local model = UI.model({ listName = "Fury", how = "auto", rows = {}, item = itemsKnown({}), hasPreset = true })
        assert.are.equal("Nothing on this list yet.\nType /ccheck preset to start.", model.empty)
    end)

    it("turns each row into a line with icon, name and have/want, in the rows' order", function()
        local rows = {
            { itemID = POTION, want = 10, have = 3, stocked = false },
            { itemID = MONGOOSE, want = 5, have = 6, stocked = true },
        }
        local item = itemsKnown({
            [POTION] = { name = "Major Healing Potion", icon = 134834 },
            [MONGOOSE] = { name = "Elixir of the Mongoose", icon = 134812 },
        })
        local model = UI.model({ listName = "General", how = "fallback", rows = rows, item = item })
        assert.is_nil(model.empty)
        assert.are.same({
            {
                icon = 134834,
                name = "Major Healing Potion",
                loaded = true,
                count = "3/10",
                stocked = false,
                noBuff = false,
                more = 0,
            },
            {
                icon = 134812,
                name = "Elixir of the Mongoose",
                loaded = true,
                count = "6/5",
                stocked = true,
                noBuff = false,
                more = 0,
            },
        }, model.lines)
    end)

    it("says how many are missing, or that all are stocked, and nothing for an empty list", function()
        local item = itemsKnown({})
        local short = { { itemID = POTION, want = 10, have = 3, stocked = false } }
        local mixed = {
            { itemID = POTION, want = 10, have = 3, stocked = false },
            { itemID = MONGOOSE, want = 5, have = 0, stocked = false },
            { itemID = 159, want = 5, have = 5, stocked = true },
        }
        local full = { { itemID = MONGOOSE, want = 5, have = 6, stocked = true } }
        local function status(rows)
            return UI.model({ listName = "Fury", how = "auto", rows = rows, item = item }).status
        end
        assert.are.same({ text = "1 missing", stocked = false }, status(short))
        assert.are.same({ text = "2 missing", stocked = false }, status(mixed))
        assert.are.same({ text = "All stocked", stocked = true }, status(full))
        assert.is_nil(status({}))
    end)

    it("marks lines whose buff isn't on you and counts them, leaving untracked items alone", function()
        local rows = {
            { itemID = POTION, want = 10, have = 3, stocked = false },
            { itemID = MONGOOSE, want = 5, have = 6, stocked = true, buff = false },
            { itemID = 13510, want = 1, have = 1, stocked = true, buff = true },
            { itemID = 8952, want = 20, have = 20, stocked = true, buff = false },
        }
        local model = UI.model({ listName = "Fury", how = "auto", rows = rows, item = itemsKnown({}) })
        assert.is_false(model.lines[1].noBuff)
        assert.is_true(model.lines[2].noBuff)
        assert.is_false(model.lines[3].noBuff)
        assert.are.equal(2, model.missingBuffs)
        assert.are.same({ text = "1 missing", stocked = false }, model.status) -- buffs don't count as missing
    end)

    it("counts the other items of a slot row", function()
        local rows = { { itemID = 20452, items = { 20452, 250070, 250071 }, want = 12, have = 14, stocked = true } }
        local model = UI.model({ listName = "Fury", how = "auto", rows = rows, item = itemsKnown({}) })
        assert.are.equal(2, model.lines[1].more)
    end)

    it("shows the item ID until the game has loaded the item's name", function()
        local rows = { { itemID = MONGOOSE, want = 5, have = 2, stocked = false } }
        local model = UI.model({ listName = "General", how = "fallback", rows = rows, item = itemsKnown({}) })
        assert.are.equal("item 13452", model.lines[1].name)
        assert.is_false(model.lines[1].loaded)
        assert.are.equal(134400, model.lines[1].icon)
    end)
end)

-- A stand-in for the frame API: every widget accepts any method and remembers what it was given.
local function fakeWidget()
    local widget = { shown = false, children = {}, scripts = {} }
    return setmetatable(widget, {
        __index = function(self, method)
            return function(_, ...)
                if method == "Show" then
                    self.shown = true
                elseif method == "Hide" then
                    self.shown = false
                elseif method == "SetText" then
                    self.text = ...
                elseif method == "SetTextColor" then
                    self.color = { ... }
                elseif method == "SetHeight" then
                    self.height = ...
                elseif method == "SetWidth" then
                    self.width = ...
                elseif method == "SetSize" then
                    self.width, self.height = ...
                elseif method == "SetPoint" then
                    self.point = { ... }
                    local points = rawget(self, "points") or {}
                    points[(...)] = { ... }
                    self.points = points
                elseif method == "SetBackdrop" then
                    self.backdrop = ...
                elseif method == "ClearAllPoints" then
                    self.point = nil
                elseif method == "SetMovable" then
                    self.movable = ...
                elseif method == "SetClampedToScreen" then
                    self.clamped = ...
                elseif method == "RegisterForDrag" then
                    self.dragButton = ...
                elseif method == "StartMoving" then
                    self.moving = true
                elseif method == "StopMovingOrSizing" then
                    self.moving = false
                elseif method == "SetScript" then
                    local script, handler = ...
                    self.scripts[script] = handler
                elseif method == "CreateTexture" or method == "CreateFontString" then
                    return fakeWidget()
                end
            end
        end,
    })
end

describe("UI.render", function()
    local UI, savedCreateFrame, savedBackdrop, frames, missingTemplates

    before_each(function()
        savedCreateFrame = _G.CreateFrame
        savedBackdrop = _G.BackdropTemplateMixin
        frames = {}
        missingTemplates = {}
        -- Like the game, CreateFrame throws for a template it doesn't have.
        _G.CreateFrame = function(frameType, _, _, template)
            if template and missingTemplates[template] then
                error("Couldn't find inherited node: " .. template)
            end
            local frame = fakeWidget()
            frame.frameType = frameType
            frame.template = template
            frames[#frames + 1] = frame
            return frame
        end
        UI = loadUI()
    end)

    -- The panel is the first frame made; rows are the plain frames after it, except the header (the one that
    -- takes drags); buttons are separate.
    local function panel()
        return frames[1]
    end

    local function closeButton()
        for _, frame in ipairs(frames) do
            if frame.frameType == "Button" then
                return frame
            end
        end
    end

    local function rows()
        local found = {}
        for i = 2, #frames do
            if frames[i].frameType == "Frame" and not rawget(frames[i], "dragButton") then
                found[#found + 1] = frames[i]
            end
        end
        return found
    end

    after_each(function()
        _G.CreateFrame = savedCreateFrame
        _G.BackdropTemplateMixin = savedBackdrop
    end)

    local function line(name, count, stocked)
        return { icon = 134400, name = name, loaded = true, count = count, stocked = stocked }
    end

    it("sizes the panel to its rows and hides rows left over from a longer list", function()
        UI.render({ title = "T", subtitle = "S", lines = { line("A", "0/1", false), line("B", "2/2", true) } }, {})
        local firstRow, secondRow = rows()[1], rows()[2]
        assert.are.equal(100, panel().height) -- 10 + 40 header + 2 rows of 20 + 10
        assert.are.equal("A", firstRow.name.text)
        assert.is_true(secondRow.shown)

        UI.render({ title = "T", subtitle = "S", lines = { line("C", "5/5", true) } }, {})
        assert.are.equal(2, #rows()) -- rows are reused, not made again
        assert.are.equal("C", firstRow.name.text)
        assert.is_false(secondRow.shown)
        assert.are.equal(80, panel().height)
    end)

    it("is wide enough for the longest preset name next to the no buff tag and the count", function()
        UI.render(
            { title = "T", subtitle = "S", lines = { line("Dirge's Kickin' Chimaerok Chops", "12/12", true) } },
            {}
        )
        assert.are.equal(320, panel().width)
        assert.are.equal(300, rows()[1].width) -- 10 px of padding on each side
    end)

    it("tags a row whose buff isn't on you with a red no buff, and clears it once the buff is on", function()
        local noBuff = line("Elixir of the Mongoose", "6/5", true)
        noBuff.noBuff = true
        UI.render({ title = "T", subtitle = "S", lines = { noBuff } }, {})
        local row = rows()[1]
        assert.are.equal("no buff", row.buffTag.text)
        assert.are.same({ 1, 0.13, 0.13 }, row.buffTag.color)

        noBuff.noBuff = false
        UI.render({ title = "T", subtitle = "S", lines = { noBuff } }, {})
        assert.are.equal("", row.buffTag.text)
    end)

    it("adds a grey +N after the name of a slot row", function()
        local slot = line("Smoked Desert Dumplings", "14/12", true)
        slot.more = 2
        UI.render({ title = "T", subtitle = "S", lines = { slot } }, {})
        assert.are.equal("Smoked Desert Dumplings |cff9e9e9e+2|r", rows()[1].name.text)

        slot.more = 0
        UI.render({ title = "T", subtitle = "S", lines = { slot } }, {})
        assert.are.equal("Smoked Desert Dumplings", rows()[1].name.text)
    end)

    it("shows the empty-list hint instead of rows", function()
        UI.render({ title = "T", subtitle = "S", lines = {}, empty = "Nothing here" }, {})
        assert.are.equal("Nothing here", panel().empty.text)
        assert.is_true(panel().empty.shown)
        assert.are.equal(100, panel().height) -- 10 + 40 header + 40 hint + 10
    end)

    it("sits 56 px right of the sheet, clear of the tab column Forever puts on its right edge", function()
        local sheet = {}
        UI.render({ title = "T", subtitle = "S", lines = {} }, sheet)
        assert.are.same({ "TOPLEFT", sheet, "TOPRIGHT", 56, 0 }, frames[1].point)
    end)

    it("shows the status at the right of the title line, green or red, clear of the X", function()
        UI.render({ title = "T", subtitle = "S", lines = {}, status = { text = "2 missing", stocked = false } }, {})
        local status = panel().status
        assert.are.equal("2 missing", status.text)
        assert.are.same({ 1, 0.13, 0.13 }, status.color)
        assert.is_true(status.shown)
        local anchor, _, _, x = unpack(status.point)
        assert.are.equal("TOPRIGHT", anchor)
        assert.is_true(x <= -28)

        UI.render({ title = "T", subtitle = "S", lines = {}, status = { text = "All stocked", stocked = true } }, {})
        assert.are.equal("All stocked", status.text)
        assert.are.same({ 0.13, 1, 0.13 }, status.color)

        UI.render({ title = "T", subtitle = "S", lines = {}, empty = "Nothing here" }, {})
        assert.is_false(status.shown)
    end)

    it("gets a tooltip border when the game has the backdrop template", function()
        _G.BackdropTemplateMixin = {}
        UI.render({ title = "T", subtitle = "S", lines = {} }, {})
        assert.are.equal("BackdropTemplate", frames[1].template)
        assert.are.equal("Interface\\Tooltips\\UI-Tooltip-Border", frames[1].backdrop.edgeFile)
    end)

    it("stays a plain dark box when the game has no backdrop template", function()
        _G.BackdropTemplateMixin = nil
        UI.render({ title = "T", subtitle = "S", lines = {} }, {})
        assert.is_nil(rawget(frames[1], "template"))
        assert.is_nil(rawget(frames[1], "backdrop"))
    end)

    describe("moving", function()
        local MODEL = { title = "T", subtitle = "S", lines = {} }

        local function header()
            for i = 2, #frames do
                if rawget(frames[i], "dragButton") then
                    return frames[i]
                end
            end
        end

        it("is movable, clamped to the screen, and dragged by its header with the left button", function()
            UI.render(MODEL, {})
            assert.is_true(panel().movable)
            assert.is_true(panel().clamped)
            assert.are.equal("LeftButton", header().dragButton)
        end)

        it("leaves the X out of the header, so a click on the X still closes the panel", function()
            UI.render(MODEL, {})
            local _, _, _, right = unpack(header().points.TOPRIGHT)
            assert.is_true(right <= -24)
        end)

        it("moves with the cursor while the header is dragged and reports where it was dropped", function()
            local moved = {}
            UI.render(MODEL, {}, {
                moved = function(position)
                    moved[#moved + 1] = position
                end,
            })
            header().scripts.OnDragStart(header())
            assert.is_true(panel().moving)
            panel().GetPoint = function()
                return "TOPLEFT", nil, "BOTTOMLEFT", 812, 640
            end
            header().scripts.OnDragStop(header())
            assert.is_false(panel().moving)
            assert.are.same({ { point = "TOPLEFT", relativePoint = "BOTTOMLEFT", x = 812, y = 640 } }, moved)
        end)

        it("sits on the screen where it was dropped", function()
            local screen = {}
            _G.UIParent = screen
            local position = { point = "TOPLEFT", relativePoint = "BOTTOMLEFT", x = 812, y = 640 }
            UI.render(MODEL, {}, { position = position })
            _G.UIParent = nil
            assert.are.same({ "TOPLEFT", screen, "BOTTOMLEFT", 812, 640 }, panel().point)
        end)

        it("docks next to the sheet again when the position is cleared", function()
            local sheet = {}
            UI.render(MODEL, sheet, { position = { point = "CENTER", relativePoint = "CENTER", x = 0, y = 0 } })
            UI.render(MODEL, sheet, {})
            assert.are.same({ "TOPLEFT", sheet, "TOPRIGHT", 56, 0 }, panel().point)
        end)

        it("isn't put back in place by a redraw while it is being dragged", function()
            UI.render(MODEL, {})
            header().scripts.OnDragStart(header())
            panel().point = "under the cursor"
            UI.render(MODEL, {})
            assert.are.equal("under the cursor", panel().point)
        end)
    end)

    describe("the X", function()
        local MODEL = { title = "T", subtitle = "S", lines = {} }

        it("is the game's close button in the panel's top-right corner", function()
            UI.render(MODEL, {})
            local button = closeButton()
            assert.are.equal("UIPanelCloseButton", button.template)
            assert.are.same({ "TOPRIGHT", panel(), "TOPRIGHT", 0, 0 }, button.point)
        end)

        it("hides the panel and keeps it hidden through redraws while the sheet stays open", function()
            UI.render(MODEL, {})
            closeButton().scripts.OnClick(closeButton())
            assert.is_false(panel().shown)

            UI.render({ title = "T", subtitle = "S2", lines = {} }, {})
            assert.is_false(panel().shown)
            assert.are.equal("S2", panel().subtitle.text) -- still kept up to date
        end)

        it("shows the panel again once the sheet opens again", function()
            UI.render(MODEL, {})
            closeButton().scripts.OnClick(closeButton())
            UI.sheetOpened()
            UI.render(MODEL, {})
            assert.is_true(panel().shown)
        end)

        it("comes back when /ccheck turns the panel off and on again", function()
            UI.render(MODEL, {})
            closeButton().scripts.OnClick(closeButton())
            UI.hide() -- /ccheck: off
            UI.render(MODEL, {}) -- /ccheck: on
            assert.is_true(panel().shown)
        end)

        it("is left out, and the panel still works, when the game has no close button template", function()
            missingTemplates.UIPanelCloseButton = true
            UI.render(MODEL, {})
            assert.is_nil(closeButton())
            assert.is_true(panel().shown)
        end)
    end)
end)
