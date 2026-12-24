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

    it("names the General list before any tree leads", function()
        local model = UI.model({ listName = "General", how = "fallback", rows = {}, item = itemsKnown({}) })
        assert.are.equal("Consumables Check", model.title)
        assert.are.equal("General", model.subtitle)
    end)

    it("marks only a list chosen with /ccheck spec", function()
        local auto = UI.model({ listName = "Fury", how = "auto", rows = {}, item = itemsKnown({}) })
        local manual = UI.model({ listName = "Protection", how = "manual", rows = {}, item = itemsKnown({}) })
        assert.are.equal("Fury", auto.subtitle)
        assert.are.equal("Protection (your choice)", manual.subtitle)
        local picked = UI.model({ listName = "Arms", how = "picked", rows = {}, item = itemsKnown({}) })
        assert.are.equal("Arms", picked.subtitle)
    end)

    it("shows a hint and no lines for an empty list", function()
        local model = UI.model({ listName = "General", how = "fallback", rows = {}, item = itemsKnown({}) })
        assert.are.equal(
            "Nothing on this list yet.\nDrag an item here, or type /ccheck add <item> <count>",
            model.empty
        )
        assert.are.same({}, model.lines)
    end)

    it("offers the preset in the hint when the list's spec has one", function()
        local model = UI.model({ listName = "Fury", how = "auto", rows = {}, item = itemsKnown({}), hasPreset = true })
        assert.are.equal("Nothing on this list yet.\nPick a preset above, or drag an item here.", model.empty)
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
                itemID = POTION,
                key = POTION,
                want = 10,
                icon = 134834,
                name = "Major Healing Potion",
                loaded = true,
                count = "3/10",
                stocked = false,
                noBuff = false,
                others = {},
            },
            {
                itemID = MONGOOSE,
                key = MONGOOSE,
                want = 5,
                icon = 134812,
                name = "Elixir of the Mongoose",
                loaded = true,
                count = "6/5",
                stocked = true,
                noBuff = false,
                others = {},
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
        assert.are.same({ text = "1 consumable missing", stocked = false }, status(short))
        assert.are.same({ text = "2 consumables missing", stocked = false }, status(mixed))
        assert.are.same({ text = "All stocked", stocked = true }, status(full))
        assert.is_nil(status({}))
    end)

    it("marks lines whose buff isn't on you and counts them, leaving untracked items alone", function()
        local rows = {
            { itemID = POTION, want = 10, have = 3, stocked = false },
            { itemID = MONGOOSE, want = 5, have = 6, stocked = true, buff = false },
            { itemID = 13510, want = 1, have = 1, stocked = true, buff = true },
            { itemID = 18262, want = 6, have = 6, stocked = true, buff = false, onWeapon = true },
        }
        local model = UI.model({ listName = "Fury", how = "auto", rows = rows, item = itemsKnown({}) })
        assert.is_false(model.lines[1].noBuff)
        assert.is_true(model.lines[2].noBuff)
        assert.is_false(model.lines[3].noBuff)
        assert.is_true(model.lines[4].noBuff and model.lines[4].onWeapon)
        assert.are.equal(2, model.missingBuffs)
        -- Buffs don't count as missing.
        assert.are.same({ text = "1 consumable missing", stocked = false }, model.status)
    end)

    it("gives a slot row the same key whichever item leads, so a preset swap doesn't move it", function()
        local function key(items)
            local rows = { { itemID = items[1], items = items, want = 3, have = 0, stocked = false } }
            local model = UI.model({
                listName = "Fury",
                how = "auto",
                rows = rows,
                item = itemsKnown({}),
                count = function()
                    return 0
                end,
            })
            return model.lines[1].key
        end
        assert.are.equal(9187, key({ 13452, 9187 }))
        assert.are.equal(9187, key({ 9187, 13452 }))
    end)

    it("names a slot row's other items with how many you carry of each, 0 included", function()
        local rows = { { itemID = 250070, items = { 20452, 250070, 250071 }, want = 12, have = 14, stocked = true } }
        local item = itemsKnown({
            [20452] = { name = "Smoked Desert Dumplings", icon = 1 },
            [250070] = { name = "Bear Bruscitti", icon = 2 },
        })
        local carried = { [20452] = 0, [250070] = 9, [250071] = 5 }
        local model = UI.model({
            listName = "Fury",
            how = "auto",
            rows = rows,
            item = item,
            count = function(itemID)
                return carried[itemID]
            end,
        })
        assert.are.equal("Bear Bruscitti", model.lines[1].name)
        assert.are.equal(20452, model.lines[1].key) -- not the item it shows
        assert.are.same({
            { name = "Smoked Desert Dumplings", count = 0 },
            { name = "item 250071", count = 5 }, -- its name hasn't loaded yet
        }, model.lines[1].others)
    end)

    it("says how many to buy only at the auction house, and only when the bank doesn't cover it", function()
        local function lineFor(atAuctionHouse, buy)
            local row = { itemID = POTION, want = 10, have = 3, bank = 5, buy = buy, stocked = false }
            local view = { listName = "Fury", how = "auto", rows = { row }, item = itemsKnown({}) }
            view.atAuctionHouse = atAuctionHouse
            return UI.model(view).lines[1]
        end
        assert.are.equal(2, lineFor(true, 2).buy)
        assert.is_nil(lineFor(false, 2).buy)
        assert.is_nil(lineFor(true, 0).buy)
        assert.are.equal(5, lineFor(true, 0).inBank)
    end)

    describe("with items in the bank", function()
        local FOODS = { 20452, 250070 }
        local function lineFor(row, bank)
            return UI.model({
                listName = "Fury",
                how = "auto",
                rows = { row },
                item = itemsKnown({ [20452] = { name = "Smoked Desert Dumplings", icon = 1 } }),
                count = function()
                    return 0
                end,
                bank = function(itemID)
                    return bank[itemID] or 0
                end,
            }).lines[1]
        end

        it("says how many a short row's items have there", function()
            local row = { itemID = 250070, items = FOODS, want = 12, have = 3, bank = 24, stocked = false }
            local result = lineFor(row, { [20452] = 20, [250070] = 4 })
            assert.are.equal(24, result.inBank)
            assert.are.equal(4, result.bank)
            assert.are.same({ { name = "Smoked Desert Dumplings", count = 0, bank = 20 } }, result.others)
            assert.are.equal("3/12", result.count)
        end)

        it("keeps a stocked row clean, but still tells its tooltip", function()
            local row = { itemID = 250070, items = FOODS, want = 2, have = 3, bank = 4, stocked = true }
            local result = lineFor(row, { [250070] = 4 })
            assert.is_nil(result.inBank)
            assert.are.equal(4, result.bank)
            assert.is_nil(result.others[1].bank)
        end)

        it("says nothing when the bank has none", function()
            local row = { itemID = 250070, items = FOODS, want = 12, have = 3, bank = 0, stocked = false }
            local result = lineFor(row, {})
            assert.is_nil(result.inBank)
            assert.is_nil(result.bank)
        end)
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
                elseif method == "SetDefaultText" then
                    self.defaultText = ...
                elseif method == "SetupMenu" then
                    self.fillMenu = ...
                    self.setups = (rawget(self, "setups") or 0) + 1
                elseif method == "SetTextColor" then
                    self.color = { ... }
                elseif method == "SetParent" then
                    self.parent = ...
                elseif method == "SetHeight" then
                    self.height = ...
                elseif method == "EnableMouse" then
                    self.mouse = ...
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
                elseif method == "CreateTexture" then
                    return fakeWidget()
                elseif method == "CreateFontString" then
                    local text = fakeWidget()
                    text.font = select(3, ...)
                    return text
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
            if frame.template == "UIPanelCloseButton" then
                return frame
            end
        end
    end

    local function rows()
        local found = {}
        for i = 2, #frames do
            if frames[i].frameType == "Frame" and rawget(frames[i], "name") then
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
        assert.are.equal(122, panel().height) -- 10 + 54 header + 2 rows of 24 + 10
        assert.are.equal("A", firstRow.name.text)
        assert.is_true(secondRow.shown)

        UI.render({ title = "T", subtitle = "S", lines = { line("C", "5/5", true) } }, {})
        assert.are.equal(2, #rows()) -- rows are reused, not made again
        assert.are.equal("C", firstRow.name.text)
        assert.is_false(secondRow.shown)
        assert.are.equal(98, panel().height)
    end)

    it("is wide enough for the longest preset name next to the tags and the count", function()
        UI.render(
            { title = "T", subtitle = "S", lines = { line("Dirge's Kickin' Chimaerok Chops", "12/12", true) } },
            {}
        )
        assert.are.equal(455, panel().width)
        assert.are.equal(435, rows()[1].width) -- 10 px of padding on each side
    end)

    it("writes the rows in the game's normal font, not the small one", function()
        UI.render({ title = "T", subtitle = "S", lines = { line("A", "0/1", false) } }, {})
        local row = rows()[1]
        for _, text in ipairs({ row.name, row.count, row.buffTag, row.controls.want }) do
            assert.are.equal("GameFontHighlight", text.font)
        end
    end)

    it("tags a row whose buff isn't on you with a red buff missing, and clears it once the buff is on", function()
        local noBuff = line("Elixir of the Mongoose", "6/5", true)
        noBuff.noBuff = true
        UI.render({ title = "T", subtitle = "S", lines = { noBuff } }, {})
        local row = rows()[1]
        assert.are.equal("buff missing", row.buffTag.text)
        assert.are.same({ 1, 0.13, 0.13 }, row.buffTag.color)

        noBuff.onWeapon = true
        UI.render({ title = "T", subtitle = "S", lines = { noBuff } }, {})
        assert.are.equal("not on weapon", row.buffTag.text)

        noBuff.noBuff = false
        UI.render({ title = "T", subtitle = "S", lines = { noBuff } }, {})
        assert.are.equal("", row.buffTag.text)
    end)

    it("says in yellow how many are in the bank, next to the count, but not while editing", function()
        local short = line("Major Healing Potion", "3/10", false)
        short.inBank, short.key, short.want = 7, POTION, 10
        UI.render({ title = "T", subtitle = "S", lines = { short } }, {})
        local row = rows()[1]
        assert.are.equal("7 in bank", row.bankTag.text)
        assert.are.same({ 1, 0.82, 0 }, row.bankTag.color)
        assert.is_true(row.bankTag.shown)
        assert.are.equal(row.count, row.bankTag.points.RIGHT[2])
        assert.are.equal(row.bankTag, row.buffTag.points.RIGHT[2])

        panel().edit.scripts.OnClick(panel().edit)
        assert.is_false(row.bankTag.shown)
        panel().edit.scripts.OnClick(panel().edit)

        short.inBank = nil
        UI.render({ title = "T", subtitle = "S", lines = { short } }, {})
        assert.are.equal("", row.bankTag.text)
    end)

    it("says how many to buy in place of what the bank has", function()
        local short = line("Major Healing Potion", "3/10", false)
        short.inBank, short.buy = 5, 2
        UI.render({ title = "T", subtitle = "S", lines = { short } }, {})
        assert.are.equal("buy 2", rows()[1].bankTag.text)
    end)

    it("moves to the window it is drawn for, and docks at the gap that window needs", function()
        local sheet, auctionHouse = {}, {}
        local model = { title = "T", subtitle = "S", lines = {} }
        UI.render(model, sheet)
        assert.are.same({ "TOPLEFT", sheet, "TOPRIGHT", 56, 0 }, panel().point)
        UI.render(model, auctionHouse, { gap = 8 })
        assert.are.equal(auctionHouse, panel().parent)
        assert.are.same({ "TOPLEFT", auctionHouse, "TOPRIGHT", 8, 0 }, panel().point)
        UI.render(model, sheet, {})
        assert.are.equal(sheet, panel().parent)
    end)

    it("passes a click on a row on with its item, and drops elsewhere", function()
        local clicked, dropped = {}, 0
        local potion = line("Major Healing Potion", "3/10", false)
        potion.itemID = POTION
        UI.render({ title = "T", subtitle = "S", lines = { potion } }, {}, {
            click = function(...)
                clicked[#clicked + 1] = { ... }
            end,
            drop = function()
                dropped = dropped + 1
            end,
        })
        local row = rows()[1]
        row.scripts.OnMouseUp(row, "LeftButton")
        assert.are.same({ { POTION, "LeftButton" } }, clicked)
        row.scripts.OnReceiveDrag(row)
        panel().scripts.OnMouseUp(panel(), "LeftButton")
        assert.are.equal(2, dropped)
    end)

    it("shows only the item's name on a slot row, without a marker for its other items", function()
        local slot = line("Smoked Desert Dumplings", "14/12", true)
        slot.others = { { name = "Bear Bruscitti", count = 2 } }
        UI.render({ title = "T", subtitle = "S", lines = { slot } }, {})
        assert.are.equal("Smoked Desert Dumplings", rows()[1].name.text)
    end)

    describe("hovering a row", function()
        local savedTooltip, savedUIParent, tooltip

        before_each(function()
            savedTooltip, savedUIParent = _G.GameTooltip, _G.UIParent
            tooltip = { shown = false, lines = {} }
            -- Like the game's, SetOwner empties the tooltip and hides it until it has content.
            function tooltip:SetOwner(owner, anchor)
                self.owner, self.anchor, self.itemID, self.lines, self.shown = owner, anchor, nil, {}, false
            end
            function tooltip:SetItemByID(itemID)
                self.itemID, self.shown = itemID, true
            end
            function tooltip:SetText(text)
                self.lines = { text }
            end
            function tooltip:AddLine(text)
                self.lines[#self.lines + 1] = text
            end
            function tooltip:Show()
                self.shown = true
            end
            function tooltip:Hide()
                self.shown = false
            end
            _G.GameTooltip = tooltip
            _G.UIParent = {
                GetRight = function()
                    return 1365
                end,
            }
        end)

        after_each(function()
            _G.GameTooltip, _G.UIParent = savedTooltip, savedUIParent
        end)

        local function itemLine(itemID, name, others)
            local itemRow = line(name, "14/12", true)
            itemRow.itemID, itemRow.others = itemID, others or {}
            return itemRow
        end

        local function render(...)
            UI.render({ title = "T", subtitle = "S", lines = { ... } }, {})
        end

        -- The row's right edge in the docked panel, unless a test moves it.
        local function hover(row, right)
            row.GetRight = function()
                return right or 1000
            end
            row.scripts.OnEnter(row)
        end

        it("shows the game's tooltip for the row's item, and hides it on leaving", function()
            render(itemLine(POTION, "Major Healing Potion"), itemLine(MONGOOSE, "Elixir of the Mongoose"))
            local row = rows()[2]
            hover(row)
            assert.are.equal(row, tooltip.owner)
            assert.are.equal(MONGOOSE, tooltip.itemID)
            assert.are.same({}, tooltip.lines) -- nothing added for a row of one item
            assert.is_true(tooltip.shown)

            row.scripts.OnLeave(row)
            assert.is_false(tooltip.shown)
        end)

        it("lists what else counts for a slot row, with how many you carry", function()
            render(itemLine(20452, "Smoked Desert Dumplings", {
                { name = "Bear Bruscitti", count = 2 },
                { name = "Steaming Stag Steak", count = 0 },
            }))
            hover(rows()[1])
            assert.are.same(
                { " ", "Also counts for this row:", "Bear Bruscitti: 2", "Steaming Stag Steak: 0" },
                tooltip.lines
            )
        end)

        it("adds how many of each item are in the bank", function()
            local row = itemLine(20452, "Smoked Desert Dumplings", {
                { name = "Bear Bruscitti", count = 2, bank = 5 },
                { name = "Steaming Stag Steak", count = 0 },
            })
            row.bank = 20
            render(row)
            hover(rows()[1])
            assert.are.same({
                "20 in your bank",
                " ",
                "Also counts for this row:",
                "Bear Bruscitti: 2 (5 in your bank)",
                "Steaming Stag Steak: 0",
            }, tooltip.lines)
        end)

        it("says that Shift-click searches at the auction house", function()
            UI.render(
                { title = "T", subtitle = "S", lines = { itemLine(POTION, "Major Healing Potion") }, canSearch = true },
                {}
            )
            hover(rows()[1])
            assert.are.same({ " ", "Shift-click to search the auction house" }, tooltip.lines)
        end)

        it("opens to the right, or to the left when the panel is near the screen's right edge", function()
            render(itemLine(POTION, "Major Healing Potion"))
            hover(rows()[1])
            assert.are.equal("ANCHOR_RIGHT", tooltip.anchor)
            hover(rows()[1], 1340)
            assert.are.equal("ANCHOR_LEFT", tooltip.anchor)
        end)

        it("follows a redraw while hovered: new counts, or another item in the row", function()
            render(itemLine(20452, "Smoked Desert Dumplings", { { name = "Bear Bruscitti", count = 2 } }))
            hover(rows()[1])
            render(itemLine(250070, "Bear Bruscitti", { { name = "Smoked Desert Dumplings", count = 1 } }))
            assert.are.equal(250070, tooltip.itemID)
            assert.are.same({ " ", "Also counts for this row:", "Smoked Desert Dumplings: 1" }, tooltip.lines)
        end)

        it("leaves the tooltip alone on a redraw when no row is hovered", function()
            render(itemLine(POTION, "Major Healing Potion"))
            hover(rows()[1])
            rows()[1].scripts.OnLeave(rows()[1])
            tooltip.owner = "something else"
            render(itemLine(POTION, "Major Healing Potion"))
            assert.are.equal("something else", tooltip.owner)
            assert.is_false(tooltip.shown)
        end)

        it("goes away with a hovered row that is hidden, and leaves other tooltips alone", function()
            render(itemLine(POTION, "Major Healing Potion"), itemLine(MONGOOSE, "Elixir of the Mongoose"))
            local first, second = rows()[1], rows()[2]
            hover(second)
            first.scripts.OnHide(first)
            assert.is_true(tooltip.shown)
            second.scripts.OnHide(second)
            assert.is_false(tooltip.shown)
        end)

        it("shows the item's name when the game has no SetItemByID", function()
            tooltip.SetItemByID = nil
            render(itemLine(POTION, "Major Healing Potion"))
            hover(rows()[1])
            assert.are.same({ "Major Healing Potion" }, tooltip.lines)
            assert.is_true(tooltip.shown)
        end)
    end)

    it("shows the empty-list hint instead of rows", function()
        UI.render({ title = "T", subtitle = "S", lines = {}, empty = "Nothing here" }, {})
        assert.are.equal("Nothing here", panel().empty.text)
        assert.is_true(panel().empty.shown)
        assert.are.equal(150, panel().height) -- 10 + 54 header + 48 hint + 28 footer + 10
    end)

    it("sits 56 px right of the sheet, clear of the tab column Forever puts on its right edge", function()
        local sheet = {}
        UI.render({ title = "T", subtitle = "S", lines = {} }, sheet)
        assert.are.same({ "TOPLEFT", sheet, "TOPRIGHT", 56, 0 }, frames[1].point)
    end)

    it("shows the status at the right of the line under the title, green or red, clear of the buttons", function()
        UI.render(
            { title = "T", subtitle = "S", lines = {}, status = { text = "2 consumables missing", stocked = false } },
            {}
        )
        local status = panel().status
        assert.are.equal("2 consumables missing", status.text)
        assert.are.same({ 1, 0.13, 0.13 }, status.color)
        assert.is_true(status.shown)
        assert.are.same({ "RIGHT", panel(), "TOPRIGHT", -10, -45 }, status.point)
        assert.are.same({ "LEFT", panel(), "TOPLEFT", 10, -45 }, panel().subtitle.point) -- the same line
        local _, _, _, _, editTop = unpack(panel().edit.point)
        assert.is_true(editTop - panel().edit.height >= -32)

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

    describe("editing", function()
        local changes, removed

        before_each(function()
            changes, removed = {}, {}
        end)

        local function editLine(key, name, want, stocked)
            local result = line(name, "1/" .. want, stocked)
            result.itemID, result.key, result.want, result.others = key, key, want, {}
            return result
        end

        local function render(subtitle, ...)
            UI.render({ title = "T", subtitle = subtitle, lines = { ... } }, {}, {
                change = function(itemID, step)
                    changes[#changes + 1] = { itemID, step }
                end,
                remove = function(itemID)
                    removed[#removed + 1] = itemID
                end,
            })
        end

        local function click(button)
            button.scripts.OnClick(button)
        end

        local function names()
            local found = {}
            for i, row in ipairs(rows()) do
                found[i] = row.shown and row.name.text or nil
            end
            return found
        end

        it("swaps the count and the tag for the wanted number and its buttons, and back on Done", function()
            local mongoose = editLine(MONGOOSE, "Elixir of the Mongoose", 5, false)
            mongoose.noBuff = true
            render("Fury", mongoose)
            local row, edit = rows()[1], panel().edit
            assert.are.equal("Edit", edit.text)
            assert.is_false(row.controls.shown)
            assert.is_true(row.count.shown)

            click(edit)
            assert.are.equal("Done", edit.text)
            assert.is_true(row.controls.shown)
            assert.are.equal("5", row.controls.want.text)
            assert.is_false(row.count.shown)
            assert.is_false(row.buffTag.shown)

            click(edit)
            assert.are.equal("Edit", edit.text)
            assert.is_false(row.controls.shown)
            assert.is_true(row.count.shown)
            assert.is_true(row.buffTag.shown)
        end)

        it("uses the game's own buttons, with a red X apart from + to remove the row", function()
            render("Fury", editLine(POTION, "Potion", 10, false))
            local controls = rows()[1].controls
            for _, button in ipairs({ panel().edit, controls.minus, controls.plus }) do
                assert.are.equal("UIPanelButtonTemplate", button.template)
            end
            assert.are.equal("-", controls.minus.text)
            assert.are.equal("+", controls.plus.text)
            assert.are.equal("UIPanelCloseButton", controls.remove.template)
            assert.are.same({ "RIGHT", controls.remove, "LEFT", -6, 0 }, controls.plus.point)
            assert.are.equal(3 * 24 + 36 + 6, controls.width)
        end)

        it("draws flat buttons that work the same when the game lacks its templates", function()
            missingTemplates.UIPanelButtonTemplate = true
            missingTemplates.UIPanelCloseButton = true
            render("Fury", editLine(POTION, "Potion", 10, false))
            local edit, controls = panel().edit, rows()[1].controls
            assert.are.equal("Edit", edit.text)
            click(edit)
            assert.are.equal("Done", edit.text)
            assert.are.equal("x", controls.remove.text)
            click(controls.plus)
            click(controls.remove)
            assert.are.same({ { POTION, 1 } }, changes)
            assert.are.same({ POTION }, removed)
        end)

        it("reports a click on minus, plus and x with the row's item", function()
            render("Fury", editLine(POTION, "Potion", 10, false), editLine(MONGOOSE, "Mongoose", 5, false))
            click(panel().edit)
            local controls = rows()[2].controls
            click(controls.minus)
            click(controls.plus)
            click(controls.remove)
            assert.are.same({ { MONGOOSE, -1 }, { MONGOOSE, 1 } }, changes)
            assert.are.same({ MONGOOSE }, removed)
        end)

        it("keeps the rows in place while editing, and sorts them again on Done", function()
            render("Fury", editLine(1, "A", 5, false), editLine(2, "B", 5, false), editLine(3, "C", 5, true))
            click(panel().edit)
            -- A is stocked now, so the checked list puts it last; item 4 is new.
            local sorted = {
                editLine(2, "B", 5, false),
                editLine(4, "D", 5, false),
                editLine(1, "A", 1, true),
                editLine(3, "C", 5, true),
            }
            render("Fury", unpack(sorted))
            assert.are.same({ "A", "B", "C", "D" }, names())
            click(panel().edit)
            assert.are.same({ "B", "D", "A", "C" }, names())
        end)

        it("ends when another list shows, the sheet opens again, or the panel is turned off", function()
            local function editing()
                return rows()[1].controls.shown
            end
            local potion = editLine(POTION, "Potion", 10, false)
            render("Fury", potion)
            click(panel().edit)
            render("Fury", potion)
            assert.is_true(editing())
            render("Protection", potion)
            assert.is_false(editing())

            click(panel().edit)
            UI.sheetOpened()
            render("Protection", potion)
            assert.is_false(editing())

            click(panel().edit)
            UI.hide()
            render("Protection", potion)
            assert.is_false(editing())
        end)

        it("has no Edit button on an empty list, and ends when the last row is removed", function()
            local potion = editLine(POTION, "Potion", 10, false)
            render("Fury", potion)
            assert.is_true(panel().edit.shown)
            click(panel().edit)
            render("Fury")
            assert.is_false(panel().edit.shown)
            render("Fury", potion)
            assert.is_true(panel().edit.shown)
            assert.is_false(rows()[1].controls.shown)
        end)

        it("leaves the Edit button out of the header, so a click on it doesn't start a drag", function()
            render("Fury")
            local header
            for _, frame in ipairs(frames) do
                header = rawget(frame, "dragButton") and frame or header
            end
            local _, _, _, headerRight = unpack(header.points.TOPRIGHT)
            local _, _, _, editRight = unpack(panel().edit.points.TOPRIGHT)
            assert.is_true(headerRight <= editRight - panel().edit.width)
        end)
    end)

    describe("dropping an item", function()
        local drops

        local function render(...)
            UI.render({ title = "T", subtitle = "S", lines = { ... } }, {}, {
                drop = function()
                    drops = drops + 1
                end,
            })
        end

        before_each(function()
            drops = 0
        end)

        it("works anywhere on the panel, by dragging or by clicking with the item on the cursor", function()
            render(line("A", "0/1", false))
            local header
            for _, frame in ipairs(frames) do
                header = rawget(frame, "dragButton") and frame or header
            end
            for _, frame in ipairs({ panel(), header, rows()[1] }) do
                drops = 0
                assert.is_true(frame.mouse)
                frame.scripts.OnReceiveDrag(frame)
                frame.scripts.OnMouseUp(frame)
                assert.are.equal(2, drops)
            end
        end)

        it("also works on the buttons, by dragging", function()
            render(line("A", "0/1", false))
            local controls = rows()[1].controls
            for _, button in ipairs({ panel().edit, controls.minus, controls.plus, controls.remove }) do
                button.scripts.OnReceiveDrag(button)
            end
            assert.are.equal(4, drops)
        end)

        it("is offered in a footer under the rows while editing", function()
            local item = line("A", "0/1", false)
            item.key = 1
            render(item)
            assert.is_false(panel().hint.shown)
            assert.are.equal(98, panel().height)
            panel().edit.scripts.OnClick(panel().edit)
            assert.is_true(panel().hint.shown)
            assert.are.equal("Drag an item here to add it.", panel().hint.text)
            assert.are.equal(126, panel().height) -- and the footer of 28
        end)
    end)

    describe("Export and Import", function()
        local clicked
        local function render(...)
            UI.render({ title = "T", subtitle = "S", lines = { ... } }, {}, {
                export = function()
                    clicked = "export"
                end,
                import = function()
                    clicked = "import"
                end,
            })
        end

        it("show while editing and call the layout", function()
            local item = line("A", "0/1", false)
            item.key = 1
            render(item)
            assert.is_false(panel().export.shown)
            assert.is_false(panel().import.shown)
            panel().edit.scripts.OnClick(panel().edit)
            assert.is_true(panel().export.shown)
            assert.is_true(panel().import.shown)
            panel().export.scripts.OnClick(panel().export)
            assert.are.equal("export", clicked)
            panel().import.scripts.OnClick(panel().import)
            assert.are.equal("import", clicked)
        end)

        it("leave only Import on an empty list, which can't be edited", function()
            render()
            assert.is_false(panel().export.shown)
            assert.is_true(panel().import.shown)
            assert.is_false(panel().hint.shown)
        end)
    end)

    describe("the list picker", function()
        local function render(subtitle, lists)
            UI.render({ title = "T", subtitle = subtitle, lines = {} }, {}, { lists = lists })
        end

        it("is the game's dropdown in place of the plain name, filled by the layout", function()
            local filled
            render("Fury", function(menu)
                filled = menu
            end)
            local picker = panel().picker
            assert.are.equal("DropdownButton", picker.frameType)
            assert.are.equal("WowStyle1DropdownTemplate", picker.template)
            assert.are.equal("Fury", picker.defaultText)
            assert.is_true(picker.shown)
            assert.is_false(panel().subtitle.shown)
            picker.fillMenu(picker, "the menu")
            assert.are.equal("the menu", filled)
        end)

        it("is set up again when another list shows, and only then", function()
            local function lists() end
            render("Fury", lists)
            local picker = panel().picker
            render("Fury", lists) -- a redraw, for example after a bag change
            assert.are.equal(1, picker.setups)
            render("Arms", lists)
            assert.are.equal(2, picker.setups)
            assert.are.equal("Arms", picker.defaultText)
        end)

        it("leaves room for the status, and sits on its line", function()
            render("Fury", function() end)
            local picker = panel().picker
            local _, _, _, left, y = unpack(picker.points.LEFT)
            assert.is_true(left + picker.width <= 455 - 10 - 145) -- "12 consumables missing" is about 145 px
            assert.are.equal(select(5, unpack(panel().status.points.RIGHT)), y)
        end)

        it("takes an item dropped on it", function()
            local drops = 0
            UI.render({ title = "T", subtitle = "S", lines = {} }, {}, {
                lists = function() end,
                drop = function()
                    drops = drops + 1
                end,
            })
            panel().picker.scripts.OnReceiveDrag()
            assert.are.equal(1, drops)
        end)

        it("is the plain name when the game lacks the dropdown", function()
            missingTemplates.WowStyle1DropdownTemplate = true
            render("Fury", function() end)
            assert.is_false(panel().picker)
            assert.are.equal("Fury", panel().subtitle.text)
            assert.is_true(panel().subtitle.shown)
        end)
    end)

    describe("the Preset button", function()
        local openedBy

        local function render(model)
            model.title, model.subtitle = "T", "S"
            UI.render(model, {}, {
                preset = function(owner)
                    openedBy = owner
                end,
            })
        end

        before_each(function()
            openedBy = nil
        end)

        it("is the game's button and opens the menu, in Edit's place on an empty list", function()
            render({ lines = {}, empty = "Nothing here", hasPreset = true })
            local button = panel().preset
            assert.are.equal("UIPanelButtonTemplate", button.template)
            assert.are.equal("Preset", button.text)
            assert.is_true(button.shown)
            assert.are.equal(-28, (select(4, unpack(button.points.TOPRIGHT)))) -- right next to the X
            assert.are.equal(150, panel().height) -- 10 + 54 header + 48 hint + 28 footer + 10
            button.scripts.OnClick(button)
            assert.are.equal(button, openedBy)
        end)

        it("sits left of Edit on a filled list, while editing or not", function()
            local item = line("A", "0/1", false)
            item.key = 1
            render({ lines = { item }, hasPreset = true })
            local edit, button = panel().edit, panel().preset
            assert.is_true(button.shown)
            local _, _, _, right = unpack(button.points.TOPRIGHT)
            local _, _, _, editRight = unpack(edit.points.TOPRIGHT)
            assert.is_true(right <= editRight - edit.width)
            edit.scripts.OnClick(edit)
            assert.is_true(button.shown)
        end)

        it("is left out of the header, so a click on it doesn't start a drag", function()
            render({ lines = {}, hasPreset = true })
            local header
            for _, frame in ipairs(frames) do
                header = rawget(frame, "dragButton") and frame or header
            end
            local _, _, _, headerRight = unpack(header.points.TOPRIGHT)
            assert.is_true(headerRight <= -28 - panel().edit.width - panel().preset.width)
        end)

        it("isn't there for a list without a preset", function()
            render({ lines = {}, empty = "Nothing here", hasPreset = false })
            assert.is_false(panel().preset.shown)
        end)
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

    describe("the dock button", function()
        local MOVED = { point = "CENTER", relativePoint = "CENTER", x = 0, y = 0 }
        local savedTooltip, tooltip, docked

        local function render(model, position)
            model.title, model.subtitle = "T", "S"
            UI.render(model, {}, {
                position = position,
                dock = function()
                    docked = docked + 1
                end,
            })
        end

        local function right(button)
            return (select(4, unpack(button.points.TOPRIGHT)))
        end

        before_each(function()
            savedTooltip, docked = _G.GameTooltip, 0
            tooltip = { shown = false }
            function tooltip:SetOwner(owner)
                self.owner = owner
            end
            function tooltip:SetText(text)
                self.text = text
            end
            function tooltip:Show()
                self.shown = true
            end
            function tooltip:Hide()
                self.shown = false
            end
            _G.GameTooltip = tooltip
        end)

        after_each(function()
            _G.GameTooltip = savedTooltip
        end)

        it("shows only while the panel is moved, and docks it on a click", function()
            render({ lines = {} })
            local button = panel().dock
            assert.is_false(button.shown)
            render({ lines = {} }, MOVED)
            assert.is_true(button.shown)
            assert.are.equal("<", button.text)
            button.scripts.OnClick(button)
            assert.are.equal(1, docked)
            render({ lines = {} })
            assert.is_false(button.shown)
        end)

        it("sits left of the buttons that show, clear of the drag strip", function()
            local item = line("A", "0/1", false)
            item.key = 1
            render({ lines = { item }, hasPreset = true }, MOVED)
            local button = panel().dock
            assert.are.equal(right(panel().preset) - panel().preset.width, right(button))
            local header
            for _, frame in ipairs(frames) do
                header = rawget(frame, "dragButton") and frame or header
            end
            assert.is_true(right(header) <= right(button) - button.width)

            render({ lines = { item } }, MOVED) -- General: no Preset
            assert.are.equal(right(panel().edit) - panel().edit.width, right(button))
            render({ lines = {} }, MOVED) -- nothing to edit either
            assert.are.equal(-28, right(button))
        end)

        it("says what it does under the cursor, and takes the tooltip away when it goes", function()
            render({ lines = {} }, MOVED)
            local button = panel().dock
            button.scripts.OnEnter(button)
            assert.are.equal(button, tooltip.owner)
            assert.are.equal("Put the checklist back next to the character sheet", tooltip.text)
            assert.is_true(tooltip.shown)
            button.scripts.OnLeave(button)
            assert.is_false(tooltip.shown)

            button.scripts.OnEnter(button)
            button.scripts.OnHide(button) -- it goes away under the cursor when clicked
            assert.is_false(tooltip.shown)
            tooltip.shown = true -- someone else's
            button.scripts.OnHide(button)
            assert.is_true(tooltip.shown)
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

        it("asks to turn the panel off", function()
            local closed = 0
            UI.render(MODEL, {}, {
                close = function()
                    closed = closed + 1
                end,
            })
            closeButton().scripts.OnClick(closeButton())
            assert.are.equal(1, closed)
        end)

        it("is left out, and the panel still works, when the game has no close button template", function()
            missingTemplates.UIPanelCloseButton = true
            UI.render(MODEL, {})
            assert.is_nil(closeButton())
            assert.is_true(panel().shown)
        end)
    end)
end)
