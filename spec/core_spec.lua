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
    "C_ClassTalents",
    "C_Traits",
    "UnitName",
    "GetNormalizedRealmName",
    "SLASH_CONSUMABLESCHECK1",
    "SLASH_CONSUMABLESCHECK2",
    "Minimap",
    "ToggleCharacter",
    "ConsumablesCheck_OnAddonCompartmentClick",
    "C_UnitAuras",
    "C_PaperDollInfo",
    "AuctionHouseFrame",
    "GetInventoryItemID",
    "InCombatLockdown",
    "IsShiftKeyDown",
    "GetCursorInfo",
    "ClearCursor",
    "MenuUtil",
}

-- game.items[itemID] = { count, name, icon }; an item without a name hasn't loaded yet.
local function withFakeGame(run)
    local saved = {}
    for _, name in ipairs(FAKED) do
        saved[name] = _G[name]
    end
    local frame = {}
    frame.registered = {}
    function frame:RegisterEvent(event)
        self.registered[event] = true
    end
    frame.UnregisterEvent = function() end
    function frame:SetScript(_, handler)
        self.onEvent = handler
    end
    local printed = {}
    -- game.talents: the active talent group's nodes, { posX, ranks } each, as the trait API reports them.
    -- game.buffs: { name, spellID } each; game.inCombat. game.items[itemID] may also hold
    -- class and subclass (the item's type) and spell (its use spell ID, nil until loaded).
    local game = { items = {}, requested = {}, sheetShown = false, talents = {}, buffs = {}, inCombat = false }

    _G.CreateFrame = function()
        return frame
    end
    _G.print = function(message)
        printed[#printed + 1] = message
    end
    _G.SlashCmdList = {}
    _G.UnitName = function()
        return "Daiton"
    end
    _G.GetNormalizedRealmName = function()
        return "Realm"
    end
    _G.C_ClassTalents = {
        GetActiveConfigID = function()
            return 9001
        end,
    }
    _G.C_Traits = {
        GetConfigInfo = function(configID)
            return configID == 9001 and { treeIDs = { 1117 } } or nil
        end,
        GetTreeNodes = function(treeID)
            local ids = {}
            for i = 1, treeID == 1117 and #game.talents or 0 do
                ids[i] = i
            end
            return ids
        end,
        GetNodeInfo = function(_, nodeID)
            local talent = game.talents[nodeID]
            return { posX = talent.posX, ranksPurchased = talent.ranks }
        end,
    }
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
        GetItemCount = function(itemID, includeBank)
            local item = game.items[itemID] or {}
            return (item.count or 0) + (includeBank and item.bank or 0)
        end,
        GetItemNameByID = function(itemID)
            return game.items[itemID] and game.items[itemID].name
        end,
        GetItemIconByID = function(itemID)
            return game.items[itemID] and game.items[itemID].icon or 134400
        end,
        GetItemInfo = function(itemID)
            local item = game.items[itemID]
            if item and item.name then
                local link = ("|cffffffff|Hitem:%d|h[%s]|h|r"):format(itemID, item.name)
                return item.name, link, nil, nil, nil, nil, nil, item.stack
            end
        end,
        GetItemInfoInstant = function(itemID)
            local item = game.items[itemID] or {}
            return itemID, nil, nil, nil, 134400, item.class, item.subclass
        end,
        GetItemSpell = function(itemID)
            local item = game.items[itemID]
            if item and item.spell then
                return "Spell " .. item.spell, item.spell
            end
        end,
        RequestLoadItemDataByID = function(itemID)
            game.requested[#game.requested + 1] = itemID
        end,
    }

    _G.C_UnitAuras = {
        GetBuffDataByIndex = function(_, index)
            local buff = game.buffs[index]
            return buff and { name = buff.name, spellId = buff.spellID, duration = buff.duration }
        end,
    }
    -- game.equipped and game.enchants: by inventory slot (16 main hand, 17 off hand), the item and enchant IDs.
    game.equipped, game.enchants = {}, {}
    _G.GetInventoryItemID = function(unit, slot)
        return unit == "player" and game.equipped[slot] or nil
    end
    _G.C_PaperDollInfo = {
        GetTemporaryEnchantmentInfo = function(slot)
            local enchantID = game.enchants[slot]
            return enchantID and { enchantID = enchantID, hasExpirationTime = true, remainingTimeMs = 1784968 }
        end,
    }
    _G.InCombatLockdown = function()
        return game.inCombat
    end
    _G.IsShiftKeyDown = function()
        return game.shift
    end
    -- game.cursor: what is on the cursor, for example { "item", 13446, link }.
    _G.GetCursorInfo = function()
        return unpack(game.cursor or {})
    end
    _G.ClearCursor = function()
        game.cursor = nil
    end

    -- Opening a menu fills game.menu: { title, entries = { text, isSelected, select } each }.
    -- Fills the panel's dropdown as the game does when it opens, and returns its entries.
    function game.fillLists(drawn)
        local entries = {}
        drawn.layout.lists({
            CreateRadio = function(_, text, isSelected, select)
                entries[#entries + 1] = { text = text, isSelected = isSelected, select = select }
            end,
        })
        return entries
    end
    _G.MenuUtil = {
        CreateContextMenu = function(owner, fill)
            local menu = { owner = owner, entries = {} }
            fill(owner, {
                CreateTitle = function(_, text)
                    menu.title = text
                end,
                CreateButton = function(_, text, select)
                    menu.entries[#menu.entries + 1] = { text = text, select = select }
                end,
                CreateRadio = function(_, text, isSelected, select)
                    menu.entries[#menu.entries + 1] = { text = text, isSelected = isSelected, select = select }
                end,
            })
            game.menu = menu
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
    ns.UI.render = function(model, parent, layout)
        drawn[#drawn + 1] = model
        drawn.parent = parent
        drawn.layout = layout
    end
    ns.UI.hide = function()
        drawn[#drawn + 1] = "hidden"
    end
    -- The minimap button: what it was made with, and each update since.
    ns.MinimapButton.create = function(minimap, settings, handlers)
        drawn.button = { minimap = minimap, settings = settings, handlers = handlers, updates = 0 }
        return drawn.button
    end
    ns.MinimapButton.update = function(button)
        button.updates = button.updates + 1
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
                assert.are.same({
                    version = 5,
                    enabled = true,
                    lists = {},
                    overrides = {},
                    lasting = {},
                    minimap = { angle = 225, hidden = false },
                }, db)
            end)
        end)

        it("moves version 3 lists to rows of one item each, merging nothing", function()
            withFakeGame(function()
                local ns = loadCore()
                local saved = {
                    version = 3,
                    lists = { ["WARRIOR:Fury"] = { [12451] = 3, [9206] = 2 }, ["WARRIOR:Arms"] = {} },
                }
                local db = ns.InitDB(saved)
                assert.are.equal(5, db.version)
                -- Juju Power and Elixir of Greater Strength share a slot, but stay two rows until the next add.
                assert.are.same(
                    { { items = { 9206 }, want = 2 }, { items = { 12451 }, want = 3 } },
                    db.lists["WARRIOR:Fury"]
                )
                assert.are.same({}, db.lists["WARRIOR:Arms"])
            end)
        end)

        it("leaves version 4 lists as they are", function()
            withFakeGame(function()
                local ns = loadCore()
                local rows = { { items = { 20452, 250070 }, want = 12 } }
                local db = ns.InitDB({ version = 4, lists = { ["WARRIOR:Fury"] = rows } })
                assert.are.equal(rows, db.lists["WARRIOR:Fury"])
            end)
        end)

        it("moves version 4 data to version 5, which has learned no buffs yet", function()
            withFakeGame(function()
                local ns = loadCore()
                local rows = { { items = { 20452 }, want = 12 } }
                local db = ns.InitDB({ version = 4, lists = { ["WARRIOR:Fury"] = rows } })
                assert.are.equal(5, db.version)
                assert.are.same({}, db.lasting)
                assert.are.equal(rows, db.lists["WARRIOR:Fury"])
            end)
        end)

        it("keeps what it has learned", function()
            withFakeGame(function()
                local db = loadCore().InitDB({ version = 5, lists = {}, lasting = { [8410] = true } })
                assert.are.same({ [8410] = true }, db.lasting)
            end)
        end)

        it("moves version 2 data to version 3, which leaves the panel docked", function()
            withFakeGame(function()
                local ns = loadCore()
                local minimap = { angle = 90, hidden = true }
                local saved = { version = 2, enabled = false, lists = {}, overrides = {}, minimap = minimap }
                local db = ns.InitDB(saved)
                assert.are.equal(5, db.version)
                assert.is_nil(db.panel)
                assert.are.equal(minimap, db.minimap)
                assert.is_false(db.enabled)
            end)
        end)

        it("moves version 1 data to version 2 by adding the minimap button's settings", function()
            withFakeGame(function()
                local ns = loadCore()
                local saved = { version = 1, enabled = true, lists = { ["WARRIOR:Fury"] = { [13446] = 10 } } }
                local db = ns.InitDB(saved)
                assert.are.equal(5, db.version)
                assert.are.same({ angle = 225, hidden = false }, db.minimap)
                assert.are.same({ { items = { 13446 }, want = 10 } }, db.lists["WARRIOR:Fury"])
            end)
        end)

        it("keeps saved values and fills in missing keys", function()
            withFakeGame(function()
                local ns = loadCore()
                local saved = { version = 1, enabled = false, lists = { ["WARRIOR:Fury"] = { [13446] = 10 } } }
                local db = ns.InitDB(saved)
                assert.is_false(db.enabled)
                assert.are.same({ { items = { 13446 }, want = 10 } }, db.lists["WARRIOR:Fury"])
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
                assert.are.equal(5, ns.db.version)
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
                assert.are.equal("General", drawn[1].subtitle)
                local potion = { icon = 134834, name = "Major Healing Potion", loaded = true, count = "3/10" }
                potion.stocked = false
                potion.noBuff = false -- a potion's buff isn't tracked
                potion.itemID = POTION
                potion.key = POTION
                potion.want = 10
                potion.others = {}
                assert.are.same({ potion }, drawn[1].lines)
            end)
        end)

        it("shows what your bank holds of a short row, and still counts the row as missing", function()
            withFakeGame(function(frame, _, game)
                game.items[POTION] = { count = 3, bank = 7, name = "Major Healing Potion", icon = 134834 }
                local _, drawn = logIn(frame, { version = 1, lists = { ["WARRIOR:General"] = { [POTION] = 10 } } })
                game.OnShow()
                local potion = drawn[1].lines[1]
                assert.are.equal("3/10", potion.count)
                assert.are.equal(7, potion.inBank)
                assert.are.equal(7, potion.bank)
                assert.is_false(potion.stocked)
            end)
        end)

        it("tells the panel the sheet opened before drawing, so editing starts over", function()
            withFakeGame(function(frame, _, game)
                local ns, drawn = logIn(frame, { version = 1 })
                ns.UI.sheetOpened = function()
                    drawn[#drawn + 1] = "sheet opened"
                end
                game.OnShow()
                assert.are.equal("sheet opened", drawn[1])
                assert.are.equal("General", drawn[2].subtitle)
            end)
        end)

        it("doesn't tell the panel the sheet opened when only the bags change", function()
            withFakeGame(function(frame, _, game)
                local ns, drawn = logIn(frame, { version = 1 })
                ns.UI.sheetOpened = function()
                    drawn[#drawn + 1] = "sheet opened"
                end
                game.sheetShown = true
                frame:onEvent("BAG_UPDATE_DELAYED")
                assert.are.equal(1, #drawn)
                assert.are.equal("General", drawn[1].subtitle)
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

        it("doesn't redraw for an item the game failed to load, and asks for it again next time", function()
            withFakeGame(function(frame, _, game)
                local _, drawn = logIn(frame, { version = 1, lists = { ["WARRIOR:General"] = { [MONGOOSE] = 5 } } })
                game.sheetShown = true
                game.OnShow()
                frame:onEvent("ITEM_DATA_LOAD_RESULT", MONGOOSE, false)
                assert.are.equal(1, #drawn)
                frame:onEvent("BAG_UPDATE_DELAYED")
                assert.are.same({ MONGOOSE, MONGOOSE }, game.requested)
            end)
        end)

        -- BugSack, 0.11.0: the redraw showed the hovered row's tooltip, another addon asked for the item from
        -- inside it, and the game reported it loaded at once, which redrew the panel until the stack was full.
        it("ignores items other addons load, even during its own redraw", function()
            withFakeGame(function(frame, _, game)
                game.items[POTION] = { count = 3, name = "Major Healing Potion", spell = 17534 }
                local ns, drawn = logIn(frame, { version = 1, lists = { ["WARRIOR:General"] = { [POTION] = 10 } } })
                game.sheetShown = true
                local draws = 0
                ns.UI.render = function()
                    draws = draws + 1
                    if draws < 10 then
                        frame:onEvent("ITEM_DATA_LOAD_RESULT", POTION, true)
                    end
                end
                game.OnShow()
                assert.are.equal(1, draws)
                assert.are.equal(0, #drawn)
            end)
        end)

        it("asks once for an item whose use spell stays unknown after it loads", function()
            withFakeGame(function(frame, _, game)
                game.items[MONGOOSE] = { count = 2, name = "Elixir of the Mongoose", class = 0, subclass = 2 }
                local _, drawn = logIn(frame, { version = 1, lists = { ["WARRIOR:General"] = { [MONGOOSE] = 5 } } })
                game.sheetShown = true
                game.OnShow()
                frame:onEvent("ITEM_DATA_LOAD_RESULT", MONGOOSE, true)
                frame:onEvent("ITEM_DATA_LOAD_RESULT", MONGOOSE, true)
                assert.are.same({ MONGOOSE }, game.requested)
                assert.are.equal(2, #drawn)
            end)
        end)

        it("doesn't ask again for an item that loaded while the sheet was closed", function()
            withFakeGame(function(frame, _, game)
                game.items[MONGOOSE] = { count = 2, name = "Elixir of the Mongoose", class = 0, subclass = 2 }
                logIn(frame, { version = 1, lists = { ["WARRIOR:General"] = { [MONGOOSE] = 5 } } })
                game.OnShow()
                frame:onEvent("ITEM_DATA_LOAD_RESULT", MONGOOSE, true)
                game.sheetShown = true
                game.OnShow()
                assert.are.same({ MONGOOSE }, game.requested)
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
                assert.are.same({ { items = { POTION }, want = 10 } }, ns.db.lists["WARRIOR:General"])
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
                assert.are.equal(
                    "Checklist hidden. Right-click the minimap button or type /ccheck to show it again.",
                    printed[#printed]
                )
                assert.are.equal("hidden", drawn[#drawn])

                _G.SlashCmdList.CONSUMABLESCHECK("")
                assert.is_true(ns.db.enabled)
                assert.are.equal("General", drawn[#drawn].subtitle)
            end)
        end)

        it("prints the active list with links and counts, even while the panel is turned off", function()
            withFakeGame(function(frame, printed, game)
                game.items[POTION] = { count = 3, name = "Major Healing Potion" }
                logIn(frame, { version = 3, enabled = false, lists = { ["WARRIOR:General"] = { [POTION] = 10 } } })
                _G.SlashCmdList.CONSUMABLESCHECK("list")
                assert.are.equal(
                    "General: 0 of 1 stocked\n"
                        .. "  |cffffffff|Hitem:13446|h[Major Healing Potion]|h|r |cffff2121 3/10|r",
                    printed[#printed]
                )
            end)
        end)

        it("asks for the data of an item it can't link yet and names it by ID", function()
            withFakeGame(function(frame, printed, game)
                logIn(frame, { version = 3, lists = { ["WARRIOR:General"] = { [MONGOOSE] = 5 } } })
                _G.SlashCmdList.CONSUMABLESCHECK("list")
                assert.are.equal("General: 0 of 1 stocked\n  item 13452 |cffff2121 0/5|r", printed[#printed])
                assert.are.same({ MONGOOSE }, game.requested)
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
        -- ADDON_LOADED (verified in game, docs/architecture.md). A new log-in with that table is a reload.
        it("keeps a list, an override and the on/off choice made with /ccheck through a reload", function()
            withFakeGame(function(frame)
                logIn(frame, nil)
                _G.SlashCmdList.CONSUMABLESCHECK("add 13446 10")
                _G.SlashCmdList.CONSUMABLESCHECK("")
                local written = _G.ConsumablesCheckDB
                written.overrides["Daiton-Realm"] = "WARRIOR:Fury"

                local ns = logIn(frame, written)
                assert.are.same({ { items = { POTION }, want = 10 } }, ns.db.lists["WARRIOR:General"])
                assert.is_false(ns.db.enabled)
                assert.are.equal("WARRIOR:Fury", ns.db.overrides["Daiton-Realm"])
                assert.are.equal(5, ns.db.version)
            end)
        end)

        it("writes to the table in ConsumablesCheckDB, which is the one the game saves", function()
            withFakeGame(function(frame)
                local ns = logIn(frame, { version = 1, lists = {} })
                _G.SlashCmdList.CONSUMABLESCHECK("add 13446 10")
                assert.are.equal(_G.ConsumablesCheckDB, ns.db)
                assert.are.same({ { items = { POTION }, want = 10 } }, _G.ConsumablesCheckDB.lists["WARRIOR:General"])
            end)
        end)
    end)

    describe("sharing", function()
        -- Records what the share window is asked to show.
        local function withShareWindow(test)
            withFakeGame(function(frame, printed, game)
                game.sheetShown = true
                local list = { { items = { POTION }, want = 10 }, { items = { MONGOOSE }, want = 3 } }
                local ns, drawn = logIn(frame, { version = 4, lists = { ["WARRIOR:General"] = list } })
                local shown = {}
                ns.ShareWindow.export = function(...)
                    shown.export = { ... }
                end
                ns.ShareWindow.import = function(name, preview, import)
                    shown.name, shown.preview, shown.import = name, preview, import
                end
                game.OnShow()
                test(drawn, shown, { printed = printed, game = game, ns = ns })
            end)
        end

        it("exports the list that shows", function()
            withShareWindow(function(drawn, shown)
                drawn.layout.export()
                assert.are.same({ "General", "CC1:13446x10,13452x3" }, shown.export)
            end)
        end)

        it("previews an import, then replaces the list and redraws", function()
            withShareWindow(function(drawn, shown, with)
                drawn.layout.import()
                assert.are.equal("General", shown.name)
                local ok, message = shown.preview("CC1:13452x5")
                assert.is_true(ok)
                assert.are.equal("This replaces your list. Rows now: 2, after: 1.", message)
                assert.are.equal(2, #with.ns.db.lists["WARRIOR:General"])

                shown.import("CC1:13452x5")
                assert.are.same({ { items = { MONGOOSE }, want = 5 } }, with.ns.db.lists["WARRIOR:General"])
                assert.are.equal("0/5", drawn[#drawn].lines[1].count)
                assert.are.equal("General: list imported. Rows: 1.", with.printed[#with.printed])
            end)
        end)

        it("imports into the list it was opened for, and draws nothing once the sheet is closed", function()
            withShareWindow(function(drawn, shown, with)
                drawn.layout.import()
                with.game.talents =
                    { { posX = 1020, ranks = 0 }, { posX = 5020, ranks = 31 }, { posX = 9080, ranks = 0 } } -- Fury
                with.game.sheetShown = false
                local before = #drawn
                shown.import("CC1:13452x5")
                assert.are.equal(1, #with.ns.db.lists["WARRIOR:General"])
                assert.is_nil(with.ns.db.lists["WARRIOR:Fury"])
                assert.are.equal(before, #drawn)
            end)
        end)
    end)

    describe("at the auction house", function()
        -- Like the game, which makes the window the first time it is needed and says so with ADDON_LOADED.
        -- auctionHouse: { shown, tabShown (whether the search bar is), searched }.
        local function loadAuctionHouse(frame)
            local auctionHouse = { tabShown = true, searched = {} }
            _G.AuctionHouseFrame = {
                IsShown = function()
                    return auctionHouse.shown
                end,
                HookScript = function(_, script, handler)
                    assert(not auctionHouse[script], "hooked twice")
                    auctionHouse[script] = handler
                end,
                SearchBar = {
                    IsVisible = function()
                        return auctionHouse.shown and auctionHouse.tabShown
                    end,
                    SetSearchText = function(_, text)
                        auctionHouse.text = text
                    end,
                    StartSearch = function()
                        auctionHouse.searched[#auctionHouse.searched + 1] = auctionHouse.text or "nothing"
                    end,
                },
            }
            function auctionHouse.show(shown)
                auctionHouse.shown = shown
                auctionHouse[shown and "OnShow" or "OnHide"]()
            end
            if frame then
                frame:onEvent("ADDON_LOADED", "Blizzard_AuctionHouseUI")
            end
            return auctionHouse
        end

        local function withAuctionHouse(test)
            withFakeGame(function(frame, printed, game)
                game.items[POTION] = { count = 3, bank = 5, name = "Major Healing Potion", icon = 134834 }
                local saved = { version = 4, lists = { ["WARRIOR:General"] = { { items = { POTION }, want = 10 } } } }
                local ns, drawn = logIn(frame, saved)
                local auctionHouse = loadAuctionHouse(frame)
                frame:onEvent("ADDON_LOADED", "SomeOtherAddon")
                test(auctionHouse, drawn, { frame = frame, printed = printed, game = game, ns = ns })
            end)
        end

        it("opens next to it and says how many to buy", function()
            withAuctionHouse(function(auctionHouse, drawn)
                auctionHouse.show(true)
                assert.are.equal(1, #drawn)
                assert.are.equal(_G.AuctionHouseFrame, drawn.parent)
                assert.are.equal(8, drawn.layout.gap)
                assert.are.equal(2, drawn[1].lines[1].buy)
                assert.is_true(drawn[1].canSearch)
            end)
        end)

        it("finds a window that another addon had the game load first", function()
            withFakeGame(function(frame)
                local auctionHouse = loadAuctionHouse()
                local _, drawn = logIn(frame, { version = 4 })
                auctionHouse.show(true)
                assert.are.equal(1, #drawn)
            end)
        end)

        it("stays away when the checklist is turned off", function()
            withAuctionHouse(function(auctionHouse, drawn, with)
                with.ns.db.enabled = false
                auctionHouse.show(true)
                assert.are.same({ "hidden" }, { drawn[1] })
            end)
        end)

        it("redraws there when the bags change or a command changes the list", function()
            withAuctionHouse(function(auctionHouse, drawn, with)
                auctionHouse.show(true)
                with.game.items[POTION].count = 5
                with.frame:onEvent("BAG_UPDATE_DELAYED")
                assert.are.equal("5/10", drawn[#drawn].lines[1].count)
                drawn.layout.change(POTION, 1)
                assert.are.equal("5/11", drawn[#drawn].lines[1].count)
                _G.SlashCmdList.CONSUMABLESCHECK("remove " .. POTION)
                assert.are.same({}, drawn[#drawn].lines)
            end)
        end)

        it("prefers the character sheet while both are open, and goes back when it closes", function()
            withAuctionHouse(function(auctionHouse, drawn, with)
                auctionHouse.show(true)
                with.game.sheetShown = true
                with.game.OnShow()
                assert.are.equal(_G.CharacterFrame, drawn.parent)
                assert.is_nil(drawn.layout.gap)
                assert.are.equal(2, drawn[#drawn].lines[1].buy) -- still buying

                with.game.sheetShown = false
                with.game.OnHide()
                assert.are.equal(_G.AuctionHouseFrame, drawn.parent)
            end)
        end)

        it("stops saying how many to buy when it closes with the sheet still open", function()
            withAuctionHouse(function(auctionHouse, drawn, with)
                auctionHouse.show(true)
                with.game.sheetShown = true
                auctionHouse.show(false)
                assert.are.equal(_G.CharacterFrame, drawn.parent)
                assert.is_nil(drawn[#drawn].lines[1].buy)
                assert.is_nil(drawn[#drawn].canSearch)
            end)
        end)

        it("draws nothing when it closes on its own", function()
            withAuctionHouse(function(auctionHouse, drawn)
                auctionHouse.show(true)
                auctionHouse.show(false)
                assert.are.equal(1, #drawn)
            end)
        end)

        it("searches for a row's item on Shift + left-click only", function()
            withAuctionHouse(function(auctionHouse, drawn, with)
                auctionHouse.show(true)
                drawn.layout.click(POTION, "LeftButton")
                with.game.shift = true
                drawn.layout.click(POTION, "RightButton")
                assert.are.same({}, auctionHouse.searched)
                drawn.layout.click(POTION, "LeftButton")
                assert.are.same({ "Major Healing Potion" }, auctionHouse.searched)
            end)
        end)

        it("says to open the Buy tab when the search bar isn't there", function()
            withAuctionHouse(function(auctionHouse, drawn, with)
                auctionHouse.show(true)
                auctionHouse.tabShown = false
                with.game.shift = true
                drawn.layout.click(POTION, "LeftButton")
                assert.are.same({}, auctionHouse.searched)
                assert.are.equal("Open the auction house's Buy tab to search.", with.printed[#with.printed])
            end)
        end)

        it("doesn't search away from it, or for an item whose name hasn't loaded", function()
            withAuctionHouse(function(auctionHouse, drawn, with)
                auctionHouse.show(true)
                with.game.shift = true
                with.game.items[POTION].name = nil
                drawn.layout.click(POTION, "LeftButton")
                with.game.items[POTION].name = "Major Healing Potion"
                auctionHouse.shown = false
                local lines = #with.printed
                drawn.layout.click(POTION, "LeftButton")
                assert.are.same({}, auctionHouse.searched)
                assert.are.equal(lines, #with.printed)
            end)
        end)

        it("drops the item on the cursor instead of searching", function()
            withAuctionHouse(function(auctionHouse, drawn, with)
                auctionHouse.show(true)
                with.game.shift = true
                with.game.items[MONGOOSE] = { count = 1, name = "Elixir of the Mongoose", class = 0, subclass = 2 }
                with.game.cursor = { "item", MONGOOSE }
                drawn.layout.click(POTION, "LeftButton")
                assert.are.same({}, auctionHouse.searched)
                assert.are.equal(2, #drawn[#drawn].lines)
            end)
        end)
    end)

    describe("buffs", function()
        local FLASK, FOOD = 13510, 8952
        local function buffList()
            return { version = 3, lists = { ["WARRIOR:General"] = { [FLASK] = 1, [FOOD] = 20, [POTION] = 5 } } }
        end
        local function stockUp(game)
            game.items[FLASK] = { count = 1, name = "Flask of the Titans", class = 0, subclass = 3, spell = 17626 }
            game.items[FOOD] = { count = 20, name = "Roasted Quail", class = 0, subclass = 5, spell = 1131 }
            game.items[POTION] = { count = 5, name = "Major Healing Potion", class = 0, subclass = 1, spell = 17534 }
            game.sheetShown = true
        end
        local function noBuff(drawn, name)
            for _, line in ipairs(drawn[#drawn].lines) do
                if line.name == name then
                    return line.noBuff
                end
            end
        end

        it("tags a flask and food whose buffs aren't on you, but never a potion", function()
            withFakeGame(function(frame, _, game)
                stockUp(game)
                local _, drawn = logIn(frame, buffList())
                game.OnShow()
                assert.is_true(noBuff(drawn, "Flask of the Titans"))
                assert.is_true(noBuff(drawn, "Roasted Quail"))
                assert.is_false(noBuff(drawn, "Major Healing Potion"))
                assert.are.equal(2, drawn[#drawn].missingBuffs)
            end)
        end)

        it("clears the tags when the flask's spell and Well Fed are on you", function()
            withFakeGame(function(frame, _, game)
                stockUp(game)
                game.buffs =
                    { { name = "Flask of the Titans", spellID = 17626 }, { name = "Well Fed", spellID = 1248422 } }
                local _, drawn = logIn(frame, buffList())
                game.OnShow()
                assert.is_false(noBuff(drawn, "Flask of the Titans"))
                assert.is_false(noBuff(drawn, "Roasted Quail"))
                assert.are.equal(0, drawn[#drawn].missingBuffs)
            end)
        end)

        it("re-reads your buffs when they change and redraws the open panel, ignoring other units", function()
            withFakeGame(function(frame, _, game)
                stockUp(game)
                local _, drawn = logIn(frame, buffList())
                game.OnShow()
                game.buffs = { { name = "Flask of the Titans", spellID = 17626 } }
                local before = #drawn
                frame:onEvent("UNIT_AURA", "target")
                assert.are.equal(before, #drawn)
                frame:onEvent("UNIT_AURA", "player")
                assert.is_false(noBuff(drawn, "Flask of the Titans"))
            end)
        end)

        it("keeps the last reading in combat and catches up when combat ends", function()
            withFakeGame(function(frame, _, game)
                stockUp(game)
                game.buffs = { { name = "Flask of the Titans", spellID = 17626 } }
                local _, drawn = logIn(frame, buffList())
                game.OnShow()
                game.inCombat = true
                game.buffs = {}
                frame:onEvent("UNIT_AURA", "player")
                assert.is_false(noBuff(drawn, "Flask of the Titans"))

                game.inCombat = false
                frame:onEvent("PLAYER_REGEN_ENABLED")
                assert.is_true(noBuff(drawn, "Flask of the Titans"))
            end)
        end)

        it("doesn't tag a flask whose spell hasn't loaded yet, and asks for it", function()
            withFakeGame(function(frame, _, game)
                stockUp(game)
                game.items[FLASK].spell = nil
                local _, drawn = logIn(frame, buffList())
                game.OnShow()
                assert.is_false(noBuff(drawn, "Flask of the Titans"))
                assert.is_true(#game.requested > 0 and game.requested[#game.requested] == FLASK)
            end)
        end)

        it("counts a slot row's buff as on when any of its items' buff is on", function()
            withFakeGame(function(frame, _, game)
                game.items[13452] =
                    { count = 2, name = "Elixir of the Mongoose", class = 0, subclass = 2, spell = 17538 }
                game.items[9187] =
                    { count = 2, name = "Elixir of Greater Agility", class = 0, subclass = 2, spell = 11334 }
                game.buffs = { { name = "Greater Agility", spellID = 11334 } }
                game.sheetShown = true
                local _, drawn = logIn(
                    frame,
                    { version = 4, lists = { ["WARRIOR:General"] = { { items = { 13452, 9187 }, want = 3 } } } }
                )
                game.OnShow()
                assert.is_false(drawn[#drawn].lines[1].noBuff)
                assert.are.same({ { name = "Elixir of Greater Agility", count = 2 } }, drawn[#drawn].lines[1].others)
            end)
        end)

        it("sees Juju Power's own buff, which the game files as a quest item", function()
            withFakeGame(function(frame, _, game)
                local JUJU_POWER, GREATER_STRENGTH = 12451, 9206
                game.items[JUJU_POWER] = { count = 3, name = "Juju Power", class = 12, subclass = 0, spell = 16323 }
                game.items[GREATER_STRENGTH] =
                    { count = 0, name = "Elixir of Greater Strength", class = 0, subclass = 2, spell = 11405 }
                game.sheetShown = true
                local row = { items = { JUJU_POWER, GREATER_STRENGTH }, want = 3 }
                local _, drawn = logIn(frame, { version = 4, lists = { ["WARRIOR:General"] = { row } } })
                game.OnShow()
                assert.is_true(drawn[#drawn].lines[1].noBuff)

                game.buffs = { { name = "Juju Power", spellID = 16323 } }
                frame:onEvent("UNIT_AURA", "player")
                assert.is_false(drawn[#drawn].lines[1].noBuff)
            end)
        end)

        describe("learned from use", function()
            local ROIDS = 8410
            -- Logs in with R.O.I.D.S. on the list and opens the sheet.
            local function withRoids(test, prepare)
                withFakeGame(function(frame, _, game)
                    game.items[ROIDS] = { count = 5, name = "R.O.I.D.S.", class = 0, subclass = 8, spell = 10667 }
                    game.sheetShown = true
                    if prepare then
                        prepare(game)
                    end
                    local row = { items = { ROIDS }, want = 5 }
                    local ns, drawn = logIn(frame, { version = 4, lists = { ["WARRIOR:General"] = { row } } })
                    game.OnShow()
                    test(frame, game, drawn, ns)
                end)
            end
            local function buff(duration)
                return { { name = "Rage of Ages", spellID = 10667, duration = duration } }
            end

            it("tags an item once its lasting buff has been on you, and saves that", function()
                withRoids(function(frame, game, drawn, ns)
                    assert.is_false(drawn[#drawn].lines[1].noBuff)

                    game.buffs = buff(3600)
                    frame:onEvent("UNIT_AURA", "player")
                    assert.is_false(drawn[#drawn].lines[1].noBuff)
                    assert.are.same({ [ROIDS] = true }, ns.db.lasting)

                    game.buffs = {}
                    frame:onEvent("UNIT_AURA", "player")
                    assert.is_true(drawn[#drawn].lines[1].noBuff)
                end)
            end)

            it("counts the buff for a shared row in the same redraw that learns it", function()
                withRoids(function(frame, game, drawn, ns)
                    game.items[MONGOOSE] =
                        { count = 0, name = "Elixir of the Mongoose", class = 0, subclass = 2, spell = 17538 }
                    ns.db.lists["WARRIOR:General"][1].items = { MONGOOSE, ROIDS }
                    game.buffs = buff(3600)
                    frame:onEvent("UNIT_AURA", "player")
                    assert.is_false(drawn[#drawn].lines[1].noBuff)
                end)
            end)

            it("doesn't learn a short buff", function()
                withRoids(function(frame, game, drawn, ns)
                    game.buffs = buff(120)
                    frame:onEvent("UNIT_AURA", "player")
                    game.buffs = {}
                    frame:onEvent("UNIT_AURA", "player")
                    assert.is_false(drawn[#drawn].lines[1].noBuff)
                    assert.are.same({}, ns.db.lasting)
                end)
            end)

            it("doesn't save the items it knows anyway", function()
                withRoids(function(_, _, _, ns)
                    assert.are.same({}, ns.db.lasting)
                end, function(game)
                    game.items[ROIDS].subclass = 2 -- an elixir
                    game.buffs = buff(3600)
                end)
            end)

            it("asks for an item whose spell hasn't loaded, and learns when it arrives", function()
                withRoids(function(frame, game, _, ns)
                    assert.are.same({ ROIDS }, game.requested)
                    assert.are.same({}, ns.db.lasting)
                    game.items[ROIDS].spell = 10667
                    frame:onEvent("ITEM_DATA_LOAD_RESULT", ROIDS, true)
                    assert.are.same({ [ROIDS] = true }, ns.db.lasting)
                end, function(game)
                    game.items[ROIDS].spell = nil
                    game.buffs = buff(3600)
                end)
            end)
        end)

        describe("on your weapons", function()
            local STONE, SWORD, DAGGER, SHIELD = 18262, 19019, 18816, 17066
            -- Logs in with a stone on the list and a sword in the main hand, and opens the sheet.
            local function withStone(test, prepare)
                withFakeGame(function(frame, _, game)
                    game.items[STONE] = { count = 6, name = "Elemental Sharpening Stone", class = 0, subclass = 8 }
                    game.items[SWORD] = { class = 2, subclass = 7 }
                    game.items[DAGGER] = { class = 2, subclass = 15 }
                    game.items[SHIELD] = { class = 4, subclass = 6 }
                    game.equipped[16] = SWORD
                    game.sheetShown = true
                    if prepare then
                        prepare(game)
                    end
                    local row = { items = { STONE }, want = 6 }
                    local _, drawn = logIn(frame, { version = 4, lists = { ["WARRIOR:General"] = { row } } })
                    game.OnShow()
                    test(frame, game, drawn)
                end)
            end

            it("tags a stone until one is on the weapon, also with the sheet open", function()
                withStone(function(frame, game, drawn)
                    assert.is_true(drawn[#drawn].lines[1].noBuff)
                    assert.is_true(drawn[#drawn].lines[1].onWeapon)
                    assert.are.equal(1, drawn[#drawn].missingBuffs)

                    game.enchants[16] = 1643 -- a Rough Sharpening Stone's: any enchant will do
                    frame:onEvent("WEAPON_ENCHANT_CHANGED")
                    assert.is_false(drawn[#drawn].lines[1].noBuff)
                    assert.are.equal(0, drawn[#drawn].missingBuffs)
                end)
            end)

            it("wants one on the off hand too when it holds a weapon, but not on a shield", function()
                withStone(function(frame, game, drawn)
                    game.enchants[16] = 1643
                    game.equipped[17] = DAGGER
                    frame:onEvent("UNIT_INVENTORY_CHANGED", "player")
                    assert.is_true(drawn[#drawn].lines[1].noBuff)

                    game.equipped[17] = SHIELD
                    local before = #drawn
                    frame:onEvent("UNIT_INVENTORY_CHANGED", "party1")
                    assert.are.equal(before, #drawn)
                    frame:onEvent("UNIT_INVENTORY_CHANGED", "player")
                    assert.is_false(drawn[#drawn].lines[1].noBuff)
                end)
            end)

            it("takes an enchant with ID 0 as nothing on the weapon", function()
                withStone(function(_, _, drawn)
                    assert.is_true(drawn[#drawn].lines[1].noBuff)
                end, function(game)
                    game.enchants[16] = 0
                end)
            end)

            it("listens for the events that say your weapons changed", function()
                withStone(function(frame)
                    assert.is_true(frame.registered.WEAPON_ENCHANT_CHANGED)
                    assert.is_true(frame.registered.UNIT_INVENTORY_CHANGED)
                end)
            end)

            it("shows no tag when the game can't say what is on your weapons", function()
                withStone(function(_, _, drawn)
                    assert.is_false(drawn[#drawn].lines[1].noBuff)
                end, function()
                    _G.C_PaperDollInfo = nil
                end)
            end)
        end)

        it("tells the minimap tooltip how many buffs are missing", function()
            withFakeGame(function(frame, _, game)
                _G.Minimap = {}
                stockUp(game)
                local _, drawn = logIn(frame, buffList())
                assert.are.equal(2, drawn.button.handlers.missingBuffs())
            end)
        end)
    end)

    describe("editing on the panel", function()
        local function twoRows()
            return {
                version = 4,
                lists = {
                    ["WARRIOR:General"] = { { items = { POTION }, want = 10 }, { items = { MONGOOSE }, want = 3 } },
                },
            }
        end

        it("changes the wanted count by one, or by five with Shift, and redraws", function()
            withFakeGame(function(frame, _, game)
                local ns, drawn = logIn(frame, twoRows())
                game.sheetShown = true
                game.OnShow()
                local list = ns.db.lists["WARRIOR:General"]
                drawn.layout.change(POTION, 1)
                assert.are.equal(11, list[1].want)
                assert.are.equal("0/11", drawn[#drawn].lines[1].count)
                game.shift = true
                drawn.layout.change(POTION, -1)
                assert.are.equal(6, list[1].want)
            end)
        end)

        it("steps by one when the game has no IsShiftKeyDown", function()
            withFakeGame(function(frame, _, game)
                _G.IsShiftKeyDown = nil
                local ns, drawn = logIn(frame, twoRows())
                game.OnShow()
                drawn.layout.change(MONGOOSE, 1)
                assert.are.equal(4, ns.db.lists["WARRIOR:General"][2].want)
            end)
        end)

        it("removes a row, says so in chat, and redraws", function()
            withFakeGame(function(frame, printed, game)
                game.items[POTION] = { count = 0, name = "Major Healing Potion" }
                local ns, drawn = logIn(frame, twoRows())
                game.sheetShown = true
                game.OnShow()
                drawn.layout.remove(POTION)
                assert.are.same({ { items = { MONGOOSE }, want = 3 } }, ns.db.lists["WARRIOR:General"])
                assert.are.equal("Major Healing Potion removed.", printed[#printed])
                assert.are.equal(1, #drawn[#drawn].lines)
            end)
        end)
    end)

    it("adds the preset picked on the panel, as /ccheck preset does, and redraws", function()
        withFakeGame(function(frame, printed, game)
            game.talents = { { posX = 1020, ranks = 0 }, { posX = 5020, ranks = 31 }, { posX = 9080, ranks = 0 } }
            game.sheetShown = true
            local ns, drawn = logIn(frame, { version = 4 })
            game.OnShow()
            assert.is_true(drawn[#drawn].hasPreset)
            drawn.layout.preset("the button")
            assert.are.equal("the button", game.menu.owner)
            assert.are.equal("Fill the list with", game.menu.title)
            local best, budget = game.menu.entries[1], game.menu.entries[2]
            assert.are.same({ "Best", "Budget" }, { best.text, budget.text })
            assert.are.same({ false, false }, { best.isSelected(), budget.isSelected() })
            budget.select()
            assert.are.same({ false, true }, { best.isSelected(), budget.isSelected() })
            assert.are.equal(6, #ns.db.lists["WARRIOR:Fury"])
            assert.are.equal("Budget preset: 6 added, 0 already on your list.", printed[#printed])
            assert.are.equal(6, #drawn[#drawn].lines)
            best.select()
            assert.are.equal(7, #ns.db.lists["WARRIOR:Fury"]) -- the flask is back
            assert.are.same({ true, false }, { best.isSelected(), budget.isSelected() })
        end)
    end)

    it("offers no preset on the panel when the game has no menus", function()
        withFakeGame(function(frame, _, game)
            _G.MenuUtil = nil
            game.talents = { { posX = 1020, ranks = 0 }, { posX = 5020, ranks = 31 }, { posX = 9080, ranks = 0 } }
            game.sheetShown = true
            local _, drawn = logIn(frame, { version = 4 })
            game.OnShow()
            assert.is_false(drawn[#drawn].hasPreset)
        end)
    end)

    it("stays off after a click on the panel's X, also when the sheet opens again, until it is turned on", function()
        withFakeGame(function(frame, printed, game)
            _G.Minimap = {}
            game.sheetShown = true
            local ns, drawn = logIn(frame, { version = 4 })
            game.OnShow()
            drawn.layout.close()
            assert.is_false(ns.db.enabled) -- saved, so it lasts through a restart too
            assert.are.equal("hidden", drawn[#drawn])
            assert.are.equal(
                "Checklist hidden. Right-click the minimap button or type /ccheck to show it again.",
                printed[#printed]
            )
            game.OnShow()
            assert.are.equal("hidden", drawn[#drawn])
            drawn.button.handlers.click("RightButton")
            assert.is_table(drawn[#drawn])
        end)
    end)

    it("offers to dock right after a drag, and docks as /ccheck dock does", function()
        withFakeGame(function(frame, printed, game)
            game.sheetShown = true
            local ns, drawn = logIn(frame, { version = 4 })
            game.OnShow()
            assert.is_nil(drawn.layout.position)
            local position = { point = "CENTER", relativePoint = "CENTER", x = 5, y = 7 }
            drawn.layout.moved(position)
            assert.are.equal(position, drawn.layout.position) -- redrawn with it, so the button shows
            drawn.layout.dock()
            assert.is_nil(ns.db.panel)
            assert.is_nil(drawn.layout.position)
            assert.are.equal("Checklist docked next to the character sheet.", printed[#printed])
        end)
    end)

    describe("the settings page", function()
        -- Logs in with the page's handlers recorded.
        local function open(frame, game, saved)
            local handlers
            local ns = loadCore()
            ns.UI.render = function() end
            ns.UI.hide = function() end
            ns.SettingsPage.create = function(given)
                handlers = given
            end
            _G.ConsumablesCheckDB = saved
            game.sheetShown = true
            frame:onEvent("ADDON_LOADED", addon.NAME)
            return ns, handlers
        end

        it("shows and hides the checklist and the minimap button, as the commands do", function()
            withFakeGame(function(frame, printed, game)
                local ns, handlers = open(frame, game, { version = 4 })
                assert.is_true(handlers.isShown())
                handlers.setShown(false)
                assert.is_false(ns.db.enabled)
                assert.is_false(handlers.isShown())
                assert.are.equal(
                    "Checklist hidden. Right-click the minimap button or type /ccheck to show it again.",
                    printed[#printed]
                )

                assert.is_true(handlers.isMinimapShown())
                handlers.setMinimapShown(false)
                assert.is_true(ns.db.minimap.hidden)
                assert.is_false(handlers.isMinimapShown())
            end)
        end)

        it("follows the commands, and leaves a setting that already has the value", function()
            withFakeGame(function(frame, printed, game)
                local ns, handlers = open(frame, game, { version = 4 })
                _G.SlashCmdList.CONSUMABLESCHECK("")
                assert.is_false(handlers.isShown())
                local before = #printed
                handlers.setShown(false)
                handlers.setMinimapShown(true)
                assert.is_false(ns.db.enabled)
                assert.is_false(ns.db.minimap.hidden)
                assert.are.equal(before, #printed)
            end)
        end)

        it("puts a moved checklist back", function()
            withFakeGame(function(frame, _, game)
                local ns, handlers = open(frame, game, { version = 4, panel = { point = "CENTER", x = 0, y = 0 } })
                handlers.dock()
                assert.is_nil(ns.db.panel)
            end)
        end)
    end)

    describe("picking another list on the panel", function()
        local FURY = { { posX = 1020, ranks = 0 }, { posX = 5020, ranks = 31 }, { posX = 9080, ranks = 0 } }

        -- Opens the sheet as a Fury warrior and picks an entry of the menu.
        local function open(frame, game)
            game.talents = FURY
            game.sheetShown = true
            local ns, drawn = logIn(frame, { version = 4 })
            game.OnShow()
            return ns, drawn
        end

        local function pick(drawn, game, index)
            game.fillLists(drawn)[index].select()
        end

        it("offers the class's lists, with your own named and the shown one selected", function()
            withFakeGame(function(frame, _, game)
                local _, drawn = open(frame, game)
                local entries = game.fillLists(drawn)
                local texts, selected = {}, {}
                for i, entry in ipairs(entries) do
                    texts[i], selected[i] = entry.text, entry.isSelected()
                end
                assert.are.same({ "Arms", "Fury", "Protection", "General" }, texts)
                assert.are.same({ false, true, false, false }, selected)
            end)
        end)

        it("shows the picked list and works on it, without saving the choice", function()
            withFakeGame(function(frame, _, game)
                local ns, drawn = open(frame, game)
                pick(drawn, game, 3)
                assert.are.equal("Protection", drawn[#drawn].subtitle)
                local entries = game.fillLists(drawn)
                assert.is_false(entries[2].isSelected())
                assert.is_true(entries[3].isSelected())
                _G.SlashCmdList.CONSUMABLESCHECK("add 13446 10")
                assert.are.same({ { items = { 13446 }, want = 10 } }, ns.db.lists["WARRIOR:Protection"])
                assert.is_nil(ns.db.lists["WARRIOR:Fury"])
                assert.are.same({}, ns.db.overrides)
            end)
        end)

        it("goes back to your own list by picking it", function()
            withFakeGame(function(frame, _, game)
                local _, drawn = open(frame, game)
                pick(drawn, game, 3)
                pick(drawn, game, 2)
                assert.are.equal("Fury", drawn[#drawn].subtitle)
            end)
        end)

        it("goes back to your own list when the sheet closes, also in the minimap tooltip", function()
            withFakeGame(function(frame, _, game)
                _G.Minimap = {}
                local _, drawn = open(frame, game)
                pick(drawn, game, 3)
                game.sheetShown = false
                game.OnHide()
                assert.are.equal("Fury", drawn.button.handlers.subtitle())
                game.OnShow()
                assert.are.equal("Fury", drawn[#drawn].subtitle)
            end)
        end)

        it("gives way to /ccheck spec and to a dual-spec swap", function()
            withFakeGame(function(frame, _, game)
                local _, drawn = open(frame, game)
                pick(drawn, game, 3)
                _G.SlashCmdList.CONSUMABLESCHECK("spec arms")
                assert.are.equal("Arms (your choice)", drawn[#drawn].subtitle)
                pick(drawn, game, 3)
                frame:onEvent("BAG_UPDATE_DELAYED")
                assert.are.equal("Protection", drawn[#drawn].subtitle)
                frame:onEvent("ACTIVE_COMBAT_CONFIG_CHANGED", 9001)
                assert.are.equal("Arms (your choice)", drawn[#drawn].subtitle)
            end)
        end)

        it("marks a list chosen with /ccheck spec as your choice, and no other", function()
            withFakeGame(function(frame, _, game)
                local _, drawn = open(frame, game)
                _G.SlashCmdList.CONSUMABLESCHECK("spec arms")
                local entries = game.fillLists(drawn)
                assert.are.equal("Arms (your choice)", entries[1].text)
                assert.are.equal("Fury", entries[2].text)
            end)
        end)
    end)

    describe("dropping an item on the panel", function()
        local FURY_TALENTS = { { posX = 1020, ranks = 0 }, { posX = 5020, ranks = 31 }, { posX = 9080, ranks = 0 } }
        local BRUTE_FORCE, RAGE_POTION = 13453, 13442

        local function open(frame, game, lists)
            game.sheetShown = true
            local ns, drawn = logIn(frame, { version = 4, lists = lists or {} })
            game.OnShow()
            return ns, drawn
        end

        it("adds it with 5 when no preset has it, clears the cursor, says so and redraws", function()
            withFakeGame(function(frame, printed, game)
                game.items[POTION] = { count = 2, name = "Major Healing Potion" }
                local ns, drawn = open(frame, game)
                game.cursor = { "item", POTION, "link" }
                drawn.layout.drop()
                assert.are.same({ { items = { POTION }, want = 5 } }, ns.db.lists["WARRIOR:General"])
                assert.is_nil(game.cursor)
                assert.are.equal("Major Healing Potion: want 5.", printed[#printed])
                assert.are.equal("2/5", drawn[#drawn].lines[1].count)
            end)
        end)

        it("starts with the count the spec's preset has for the item's slot", function()
            withFakeGame(function(frame, _, game)
                game.talents = FURY_TALENTS
                local ns, drawn = open(frame, game)
                game.cursor = { "item", RAGE_POTION }
                drawn.layout.drop()
                game.cursor = { "item", BRUTE_FORCE } -- not in the Fury preset
                drawn.layout.drop()
                assert.are.same(
                    { { items = { RAGE_POTION }, want = 10 }, { items = { BRUTE_FORCE }, want = 5 } },
                    ns.db.lists["WARRIOR:Fury"]
                )
            end)
        end)

        it("joins the row of its slot and names it, or says the item is already there", function()
            withFakeGame(function(frame, printed, game)
                game.items[20452] = { name = "Smoked Desert Dumplings" }
                game.items[250070] = { name = "Bear Bruscitti" }
                local ns, drawn = open(frame, game, { ["WARRIOR:General"] = { { items = { 20452 }, want = 8 } } })
                game.cursor = { "item", 250070 }
                drawn.layout.drop()
                assert.are.same({ { items = { 20452, 250070 }, want = 8 } }, ns.db.lists["WARRIOR:General"])
                assert.are.equal("Bear Bruscitti now counts for the Smoked Desert Dumplings row.", printed[#printed])

                game.cursor = { "item", 250070 }
                drawn.layout.drop()
                assert.are.same({ { items = { 20452, 250070 }, want = 8 } }, ns.db.lists["WARRIOR:General"])
                assert.are.equal("Bear Bruscitti is already on this list.", printed[#printed])
            end)
        end)

        it("refuses weapons and armor, trinkets included, and says why", function()
            withFakeGame(function(frame, printed, game)
                local TRINKET, SWORD = 11815, 19019
                game.items[TRINKET] = { name = "Hand of Justice", class = 4, subclass = 0 }
                game.items[SWORD] = { name = "Thunderfury", class = 2, subclass = 7 }
                local ns, drawn = open(frame, game)
                for id, name in pairs({ [TRINKET] = "Hand of Justice", [SWORD] = "Thunderfury" }) do
                    game.cursor = { "item", id }
                    drawn.layout.drop()
                    assert.is_nil(ns.db.lists["WARRIOR:General"])
                    assert.is_nil(game.cursor) -- the item is back in its bag
                    assert.are.equal(name .. " isn't a consumable, so it wasn't added.", printed[#printed])
                end
            end)
        end)

        -- Class and stack size of each. The bag, recipe, quiver and key stand for their class.
        -- Classes 12 (quest) and 15 (miscellaneous) hold both kinds.
        local FILED = {
            { 9240, "Mallet of Zul'Farrak", 12, 1, false },
            { 6948, "Hearthstone", 15, 1, false },
            { 4500, "Traveler's Backpack", 1, 1, false },
            { 13494, "Recipe: Greater Fire Protection Potion", 9, 1, false },
            { 18714, "Ancient Sinew Wrapped Lamina", 11, 1, false },
            { 12382, "Key to the City", 13, 1, false },
            { 12455, "Juju Ember", 12, 20, true },
            { 13180, "Stratholme Holy Water", 12, 50, true },
            { 17020, "Arcane Powder", 15, 20, true },
            { 6265, "Soul Shard", 15, 1, true },
            { 17030, "Ankh", 5, 5, true },
            { 18042, "Thorium Headed Arrow", 6, 200, true },
            { 20520, "Dark Rune", 7, 20, true },
            { 9421, "Major Healthstone", 0, 1, true },
            { 12450, "Juju Flurry, before the game has loaded it", 12, nil, true },
        }
        for _, filed in ipairs(FILED) do
            local id, name, class, stack, taken = unpack(filed, 1, 5)
            it((taken and "takes " or "refuses ") .. name, function()
                withFakeGame(function(frame, printed, game)
                    game.items[id] = { name = name, class = class, stack = stack }
                    local ns, drawn = open(frame, game)
                    game.cursor = { "item", id }
                    drawn.layout.drop()
                    assert.are.equal(taken, ns.db.lists["WARRIOR:General"] ~= nil)
                    local said = taken and ": want 5." or " isn't a consumable, so it wasn't added."
                    assert.are.equal(name .. said, printed[#printed])
                end)
            end)
        end

        it("still takes a warlock's spellstone, which the game files as armor", function()
            withFakeGame(function(frame, _, game)
                local SPELLSTONE = 13603
                game.items[SPELLSTONE] = { name = "Major Spellstone", class = 4, subclass = 0 }
                local ns, drawn = open(frame, game)
                game.cursor = { "item", SPELLSTONE }
                drawn.layout.drop()
                assert.are.same({ { items = { SPELLSTONE }, want = 5 } }, ns.db.lists["WARRIOR:General"])
            end)
        end)

        it("leaves gear that is typed in to the player", function()
            withFakeGame(function(frame, _, game)
                game.items[11815] = { name = "Hand of Justice", class = 4, subclass = 0 }
                local ns = open(frame, game)
                _G.SlashCmdList.CONSUMABLESCHECK("add 11815 1")
                assert.are.same({ { items = { 11815 }, want = 1 } }, ns.db.lists["WARRIOR:General"])
            end)
        end)

        it("leaves anything but an item on the cursor, and does nothing with an empty one", function()
            withFakeGame(function(frame, printed, game)
                local ns, drawn = open(frame, game)
                local before = #printed
                drawn.layout.drop()
                game.cursor = { "spell", 1 }
                drawn.layout.drop()
                assert.are.same({ "spell", 1 }, game.cursor)
                assert.is_nil(ns.db.lists["WARRIOR:General"])
                assert.are.equal(before, #printed)
            end)
        end)

        it("does nothing when the game has no GetCursorInfo", function()
            withFakeGame(function(frame, _, game)
                _G.GetCursorInfo = nil
                local ns, drawn = open(frame, game)
                drawn.layout.drop()
                assert.is_nil(ns.db.lists["WARRIOR:General"])
            end)
        end)
    end)

    describe("the panel's position", function()
        it("draws the panel where it was dropped, and keeps a new drop in saved data", function()
            withFakeGame(function(frame, _, game)
                local spot = { point = "TOPLEFT", relativePoint = "BOTTOMLEFT", x = 812, y = 640 }
                local ns, drawn = logIn(frame, { version = 3, panel = spot })
                game.OnShow()
                assert.are.equal(spot, drawn.layout.position)

                local newSpot = { point = "CENTER", relativePoint = "CENTER", x = 0, y = 0 }
                drawn.layout.moved(newSpot)
                assert.are.equal(newSpot, ns.db.panel)
            end)
        end)

        it("docks the open panel again with /ccheck dock", function()
            withFakeGame(function(frame, printed, game)
                local ns, drawn = logIn(frame, { version = 3, panel = { point = "CENTER", x = 0, y = 0 } })
                game.sheetShown = true
                _G.SlashCmdList.CONSUMABLESCHECK("dock")
                assert.is_nil(ns.db.panel)
                assert.are.equal("Checklist docked next to the character sheet.", printed[#printed])
                assert.is_nil(drawn.layout.position)
            end)
        end)
    end)

    describe("the minimap button", function()
        it("is made on the minimap with the saved settings", function()
            withFakeGame(function(frame)
                _G.Minimap = { name = "Minimap" }
                local ns, drawn = logIn(frame, { version = 2, minimap = { angle = 90, hidden = false } })
                assert.are.equal(_G.Minimap, drawn.button.minimap)
                assert.are.equal(ns.db.minimap, drawn.button.settings)
            end)
        end)

        it("isn't made when the game has no minimap", function()
            withFakeGame(function(frame)
                local _, drawn = logIn(frame, { version = 2 })
                assert.is_nil(drawn.button)
            end)
        end)

        it("opens the character sheet on a left-click", function()
            withFakeGame(function(frame)
                _G.Minimap = {}
                local opened = {}
                _G.ToggleCharacter = function(tab)
                    opened[#opened + 1] = tab
                end
                local _, drawn = logIn(frame, { version = 2 })
                drawn.button.handlers.click("LeftButton")
                assert.are.same({ "PaperDollFrame" }, opened)
            end)
        end)

        describe("with Shift held", function()
            -- Logs in with a settings page that opens or not. Returns ns, the button and what clicks opened.
            local function setUp(frame, game, canOpen)
                _G.Minimap = {}
                local opened = {}
                _G.ToggleCharacter = function()
                    opened[#opened + 1] = "sheet"
                end
                local ns, drawn = logIn(frame, { version = 4 })
                ns.SettingsPage.open = function()
                    opened[#opened + 1] = canOpen and "settings" or nil
                    return canOpen
                end
                game.shift = true
                return ns, drawn.button.handlers, opened
            end

            it("opens the settings page on a left-click, from the addon compartment too", function()
                withFakeGame(function(frame, _, game)
                    local _, button, opened = setUp(frame, game, true)
                    button.click("LeftButton")
                    _G.ConsumablesCheck_OnAddonCompartmentClick(addon.NAME, "LeftButton")
                    assert.are.same({ "settings", "settings" }, opened)
                end)
            end)

            it("opens the character sheet when there is no settings page to open", function()
                withFakeGame(function(frame, _, game)
                    local _, button, opened = setUp(frame, game, false)
                    button.click("LeftButton")
                    assert.are.same({ "sheet" }, opened)
                end)
            end)

            it("leaves the right-click alone", function()
                withFakeGame(function(frame, _, game)
                    local ns, button, opened = setUp(frame, game, true)
                    button.click("RightButton")
                    assert.is_false(ns.db.enabled)
                    assert.are.same({}, opened)
                end)
            end)

            it("still opens the character sheet when the game has no IsShiftKeyDown", function()
                withFakeGame(function(frame, _, game)
                    local _, button, opened = setUp(frame, game, true)
                    _G.IsShiftKeyDown = nil
                    button.click("LeftButton")
                    assert.are.same({ "sheet" }, opened)
                end)
            end)
        end)

        it("turns the panel off and on with a right-click, like /ccheck", function()
            withFakeGame(function(frame, printed, game)
                _G.Minimap = {}
                local ns, drawn = logIn(frame, { version = 2 })
                game.sheetShown = true
                drawn.button.handlers.click("RightButton")
                assert.is_false(ns.db.enabled)
                assert.are.equal(
                    "Checklist hidden. Right-click the minimap button or type /ccheck to show it again.",
                    printed[#printed]
                )
                assert.are.equal("hidden", drawn[#drawn])
            end)
        end)

        it("names the active list and its status for the tooltip", function()
            withFakeGame(function(frame, _, game)
                _G.Minimap = {}
                game.items[POTION] = { count = 3, name = "Major Healing Potion" }
                local _, drawn = logIn(frame, { version = 3, lists = { ["WARRIOR:General"] = { [POTION] = 10 } } })
                assert.are.equal("General", drawn.button.handlers.subtitle())
                assert.are.same({ text = "1 consumable missing", stocked = false }, drawn.button.handlers.status())
            end)
        end)

        it("is updated after /ccheck minimap", function()
            withFakeGame(function(frame)
                _G.Minimap = {}
                local ns, drawn = logIn(frame, { version = 2 })
                _G.SlashCmdList.CONSUMABLESCHECK("minimap")
                assert.is_true(ns.db.minimap.hidden)
                assert.are.equal(1, drawn.button.updates)
            end)
        end)

        it("gives the addon compartment the same clicks", function()
            withFakeGame(function(frame)
                local opened = {}
                _G.ToggleCharacter = function(tab)
                    opened[#opened + 1] = tab
                end
                local ns = logIn(frame, { version = 2 })
                _G.ConsumablesCheck_OnAddonCompartmentClick(addon.NAME, "LeftButton")
                _G.ConsumablesCheck_OnAddonCompartmentClick(addon.NAME, "RightButton")
                assert.are.same({ "PaperDollFrame" }, opened)
                assert.is_false(ns.db.enabled)
            end)
        end)
    end)

    describe("spec switching", function()
        -- A warrior build: 17 points in Arms, 34 in Fury, 0 in Protection, on the real column positions.
        local FURY = { { posX = 1620, ranks = 17 }, { posX = 6220, ranks = 34 }, { posX = 9680, ranks = 0 } }
        local PROTECTION = { { posX = 1620, ranks = 4 }, { posX = 6220, ranks = 15 }, { posX = 9680, ranks = 32 } }

        local function savedLists()
            return {
                version = 1,
                lists = { ["WARRIOR:Fury"] = { [POTION] = 10 }, ["WARRIOR:Protection"] = { [MONGOOSE] = 5 } },
            }
        end

        it("draws the list of the tree with the most points", function()
            withFakeGame(function(frame, _, game)
                game.talents = FURY
                local _, drawn = logIn(frame, savedLists())
                game.OnShow()
                assert.are.equal("Fury", drawn[1].subtitle)
                assert.are.equal("item 13446", drawn[1].lines[1].name)
            end)
        end)

        it("switches the open panel to the new tree's list after a dual-spec swap", function()
            withFakeGame(function(frame, _, game)
                game.talents = FURY
                local _, drawn = logIn(frame, savedLists())
                game.sheetShown = true
                game.OnShow()

                game.talents = PROTECTION
                frame:onEvent("ACTIVE_TALENT_GROUP_CHANGED", 2, 1)
                assert.are.equal("Protection", drawn[#drawn].subtitle)
                assert.are.equal("item 13452", drawn[#drawn].lines[1].name)
            end)
        end)

        it("switches the open panel on the last event of a swap, once the new talents can be read", function()
            withFakeGame(function(frame, _, game)
                game.talents = FURY
                local _, drawn = logIn(frame, savedLists())
                game.sheetShown = true
                game.OnShow()

                -- In game the earlier swap events fire while the trait API still reads the old group.
                frame:onEvent("PLAYER_TALENT_UPDATE")
                frame:onEvent("ACTIVE_TALENT_GROUP_CHANGED", 2, 1)
                assert.are.equal("Fury", drawn[#drawn].subtitle)

                game.talents = PROTECTION
                assert.is_true(frame.registered.ACTIVE_COMBAT_CONFIG_CHANGED)
                frame:onEvent("ACTIVE_COMBAT_CONFIG_CHANGED", 2)
                assert.are.equal("Protection", drawn[#drawn].subtitle)
            end)
        end)

        it("uses the tree picked with /ccheck spec on this character until /ccheck spec auto", function()
            withFakeGame(function(frame, printed, game)
                game.talents = FURY
                local ns, drawn = logIn(frame, savedLists())
                game.sheetShown = true

                _G.SlashCmdList.CONSUMABLESCHECK("spec prot")
                assert.are.equal("WARRIOR:Protection", ns.db.overrides["Daiton-Realm"])
                assert.are.equal("Protection (your choice)", drawn[#drawn].subtitle)
                assert.are.equal(
                    "Using the Protection list on this character. /ccheck spec auto goes back.",
                    printed[#printed]
                )

                _G.SlashCmdList.CONSUMABLESCHECK("spec auto")
                assert.is_nil(ns.db.overrides["Daiton-Realm"])
                assert.are.equal("Fury", drawn[#drawn].subtitle)
            end)
        end)

        it("adds to the list of the current tree", function()
            withFakeGame(function(frame, _, game)
                game.talents = PROTECTION
                local ns = logIn(frame, savedLists())
                _G.SlashCmdList.CONSUMABLESCHECK("add 159 5")
                assert.are.same(
                    { { items = { MONGOOSE }, want = 5 }, { items = { 159 }, want = 5 } },
                    ns.db.lists["WARRIOR:Protection"]
                )
            end)
        end)

        it("falls back to General when the talents can't be read", function()
            withFakeGame(function(frame, _, game)
                _G.C_ClassTalents = nil
                local _, drawn = logIn(frame, savedLists())
                game.OnShow()
                assert.are.equal("General", drawn[1].subtitle)
            end)
        end)
    end)
end)
