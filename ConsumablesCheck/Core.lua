-- Events, saved variables, and the only place that calls the WoW API.
local addonName, ns = ...
local L = ns.L

local DB_VERSION = 5

local function newDefaults()
    return {
        version = DB_VERSION,
        enabled = true,
        lists = {},
        overrides = {},
        -- Version 2: the minimap button. Angle in degrees, 0 to the right and counterclockwise.
        minimap = { angle = 225, hidden = false },
        -- Version 3: panel, where the panel was dragged to ({ point, relativePoint, x, y }). It has no
        -- default: nil means docked next to the character sheet.
        -- Version 5: the items seen to leave a lasting buff ({ [itemID] = true }).
        lasting = {},
    }
end

-- Fills in anything missing from the saved table and keeps everything already there. That is also the
-- whole migration up to version 3: version 2 only added minimap, and version 3's panel starts out nil
-- (docked). Version 4 reshapes the lists, below. Version 5 only added lasting.
function ns.InitDB(saved)
    local db = type(saved) == "table" and saved or {}
    for key, value in pairs(newDefaults()) do
        if db[key] == nil then
            db[key] = value
        end
    end
    -- Version 4: each list became an array of rows (CC-76). Older lists were { [itemID] = count }.
    if db.version < 4 then
        for key, list in pairs(db.lists) do
            db.lists[key] = ns.Inventory.fromMap(list)
        end
    end
    if db.version < DB_VERSION then
        db.version = DB_VERSION
    end
    return db
end

local function getVersion()
    local getMetadata = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
    local version = getMetadata and getMetadata(addonName, "Version")
    -- Running from the repo, the packager hasn't replaced the token yet.
    if not version or version:sub(1, 1) == "@" then
        return "dev"
    end
    return version
end

-- Items this addon asked the game to load: "waiting" until ITEM_DATA_LOAD_RESULT answers, then "loaded".
-- ITEM_DATA_LOAD_RESULT fires for every addon's requests, and can fire at once, inside the call that asked.
-- So only a "waiting" item redraws the panel, and a "loaded" one is never asked for again: either would let a
-- redraw cause the next one.
local requests = {}

local function requestItem(itemID)
    if not requests[itemID] then
        requests[itemID] = "waiting" -- first, since the answer can come during the call
        C_Item.RequestLoadItemDataByID(itemID)
    end
end

-- Notes the game's answer and returns whether the panel should redraw. An item that failed to load (a bad item
-- ID, for example) redraws nothing, and the next redraw asks for it again.
local function itemArrived(itemID, success)
    if requests[itemID] ~= "waiting" then
        return false
    end
    requests[itemID] = success and "loaded" or nil
    return success
end

-- What the panel needs to know about an item. A name the client hasn't loaded yet comes back nil:
-- ask for it, and ITEM_DATA_LOAD_RESULT redraws the panel when it arrives.
local function itemInfo(itemID)
    local name = C_Item.GetItemNameByID(itemID)
    if not name then
        requestItem(itemID)
    end
    return name, C_Item.GetItemIconByID(itemID)
end

-- An item's clickable link for chat, or nil while the client hasn't loaded the item (then ask for it).
-- C_Item.GetItemInfo's second result is the link.
local function itemLink(itemID)
    local link = C_Item.GetItemInfo and select(2, C_Item.GetItemInfo(itemID))
    if not link then
        requestItem(itemID)
    end
    return link
end

local function countItem(itemID)
    return C_Item.GetItemCount(itemID) or 0
end

-- How many are in your bank. The game remembers the bank, so this works away from it. The second argument
-- adds the bank to the count, so the bags are taken off again.
local function countBank(itemID)
    return (C_Item.GetItemCount(itemID, true) or 0) - countItem(itemID)
end

-- The active talent group's talents as { posX, ranks }, through the trait API (verified in game:
-- docs/architecture.md). Empty when it can't be read, which makes the list fall back to General.
local function readTalentNodes()
    local nodes = {}
    if not (C_ClassTalents and C_Traits) then
        return nodes
    end
    local configID = C_ClassTalents.GetActiveConfigID()
    local config = configID and C_Traits.GetConfigInfo(configID)
    local treeID = config and config.treeIDs and config.treeIDs[1]
    if not treeID then
        return nodes
    end
    for _, nodeID in ipairs(C_Traits.GetTreeNodes(treeID) or {}) do
        local info = C_Traits.GetNodeInfo(configID, nodeID)
        if info and info.posX then
            nodes[#nodes + 1] = { posX = info.posX, ranks = info.ranksPurchased or 0 }
        end
    end
    return nodes
end

-- What the spec rules need about this character: { classFile, character ("Name-Realm"), trees }.
local function readSpec()
    local _, classFile = UnitClass("player")
    return {
        classFile = classFile,
        character = ns.Spec.characterKey(UnitName("player"), GetNormalizedRealmName()),
        trees = ns.Spec.trees(classFile, readTalentNodes()),
    }
end

-- The key of the character's own list and how it was chosen: "auto", "manual" or "fallback" (ADR-0002).
local function ownList(spec)
    return ns.Spec.listKey(spec.classFile, spec.trees or {}, ns.db.overrides[spec.character])
end

-- The key of the list picked on the panel, or nil for the character's own. Not saved: it lasts until the
-- sheet closes, /ccheck spec chooses a list or the spec is swapped.
local picked

-- The list that is shown and edited: the picked one, else the character's own. Returns what ownList does,
-- with "picked" as the reason for a picked one.
local function activeList(spec)
    if picked then
        return picked, "picked"
    end
    return ownList(spec)
end

-- What the panel's subtitle calls a list: its tree's name, or General.
local function listName(key)
    local treeKey = key:match(":(.+)$")
    return L.TREES[treeKey] or L.GENERAL
end

-- The auction house's window. The game makes it the first time you open the auction house.
local function auctionHouseShown()
    return AuctionHouseFrame ~= nil and AuctionHouseFrame:IsShown()
end

-- The window the panel sits next to, or nil while neither is open. The sheet wins: its right side is free.
local function openWindow()
    if CharacterFrame:IsShown() then
        return CharacterFrame
    end
    return auctionHouseShown() and AuctionHouseFrame or nil
end

-- What the panel shows for the active list: its subtitle, status and rows (UI.model).
-- Your buffs as last read (Buffs.collect), or nil before the first reading. Read only out of combat, where
-- the game allows it; in combat the last reading stands until PLAYER_REGEN_ENABLED.
local auras

-- The main hand's and off hand's inventory slots.
local HANDS = { 16, 17 }

-- What you hold in each hand, { classID, enchanted } each, or nil when the game can't say.
local function readHands()
    if not (GetInventoryItemID and C_PaperDollInfo and C_PaperDollInfo.GetTemporaryEnchantmentInfo) then
        return nil
    end
    local held = {}
    for _, slot in ipairs(HANDS) do
        local itemID = GetInventoryItemID("player", slot)
        if itemID then
            local enchant = C_PaperDollInfo.GetTemporaryEnchantmentInfo(slot)
            held[#held + 1] = {
                classID = select(6, C_Item.GetItemInfoInstant(itemID)),
                enchanted = enchant ~= nil and (enchant.enchantID or 0) ~= 0,
            }
        end
    end
    return held
end

local function readAuras()
    if (InCombatLockdown and InCombatLockdown()) or not (C_UnitAuras and C_UnitAuras.GetBuffDataByIndex) then
        return
    end
    local buffs = {}
    for index = 1, 40 do
        local aura = C_UnitAuras.GetBuffDataByIndex("player", index)
        if not aura then
            break
        end
        buffs[#buffs + 1] = { name = aura.name, spellID = aura.spellId, duration = aura.duration }
    end
    auras = ns.Buffs.collect(buffs, readHands())
end

-- Whether an item's buff is on you: true, false, or nil (not tracked, buffs not read yet, or the item's use
-- spell not loaded yet; then ask for it, and ITEM_DATA_LOAD_RESULT redraws). Also returns the item's kind.
-- Learns on the way: an item that isn't tracked but whose lasting buff is on you is tracked from now on.
local function buffOf(itemID)
    if not auras then
        return nil
    end
    local _, _, _, _, _, classID, subclassID = C_Item.GetItemInfoInstant(itemID)
    local kind = ns.Buffs.kind(classID, subclassID, itemID, ns.db.lasting)
    local spellID
    if (kind == "spell" or not kind) and C_Item.GetItemSpell then
        spellID = select(2, C_Item.GetItemSpell(itemID))
        if not spellID then
            requestItem(itemID)
        elseif not kind and auras.lasting[spellID] then
            ns.db.lasting[itemID] = true
            kind = "spell"
        end
    end
    return ns.Buffs.active(kind, spellID, auras), kind
end

-- A row's buff: on (true) when any of its items' buff is on, missing (false) when it is tracked and none is
-- on, nil when none of its items is tracked. Second, whether the missing one goes on your weapon.
local function rowBuff(items)
    local buff, onWeapon
    for _, itemID in ipairs(items) do
        local active, kind = buffOf(itemID)
        if active then
            return true
        elseif active == false then
            buff, onWeapon = false, kind == "weapon"
        end
    end
    return buff, onWeapon
end

local function activeModel()
    local key, how = activeList(readSpec())
    local rows = ns.Inventory.check(ns.db.lists[key] or {}, countItem, countBank)
    for _, row in ipairs(rows) do
        row.buff, row.onWeapon = rowBuff(row.items)
    end
    return ns.UI.model({
        listName = listName(key),
        how = how,
        rows = rows,
        item = itemInfo,
        count = countItem,
        bank = countBank,
        atAuctionHouse = auctionHouseShown(),
        hasPreset = MenuUtil ~= nil and ns.Presets.LISTS[key] ~= nil,
    })
end

-- The active list as the panel's subtitle names it, for example "Fury". Without rows, so
-- it doesn't ask the game to load item data it won't show.
local function subtitle()
    local key, how = activeList(readSpec())
    return ns.UI.model({ listName = listName(key), how = how, rows = {}, item = itemInfo }).subtitle
end

-- Defined below; the panel's x runs the same command as typing it.
local runCommand

-- How far one click on the panel's - or + goes with Shift held.
local SHIFT_STEP = 5

-- A click on a row's - or +: direction is -1 or 1.
local function changeWant(itemID, direction)
    local shift = IsShiftKeyDown and IsShiftKeyDown()
    local list = ns.db.lists[activeList(readSpec())]
    if list then
        ns.Inventory.changeWant(list, itemID, direction * (shift and SHIFT_STEP or 1))
        ns.Refresh()
    end
end

-- Something was dropped on the panel, or the panel was clicked: add the item on the cursor, if there is one.
-- ClearCursor puts the item back in its bag.
local function dropItem()
    if not (GetCursorInfo and ClearCursor) then
        return false
    end
    local kind, itemID = GetCursorInfo()
    if kind ~= "item" then
        return false
    end
    ClearCursor()
    local classID = select(6, C_Item.GetItemInfoInstant(itemID))
    local stackSize = C_Item.GetItemInfo and select(8, C_Item.GetItemInfo(itemID))
    local listKey = activeList(readSpec())
    print(ns.Commands.drop(itemID, ns.db, listKey, C_Item.GetItemNameByID, classID, stackSize))
    ns.Refresh()
    return true
end

-- Searches the auction house for an item by name, as typing it in the search bar would.
local function searchFor(itemID)
    local name = C_Item.GetItemNameByID(itemID)
    local bar = AuctionHouseFrame.SearchBar
    if not (name and bar and bar.SetSearchText and bar.StartSearch) then
        return
    end
    if not bar:IsVisible() then
        print(L.SEARCH_BUY_TAB)
        return
    end
    bar:SetSearchText(name)
    bar:StartSearch()
end

-- A click on a row: takes the item on the cursor, or searches for the row's item with Shift + left-click.
local function clickRow(itemID, mouseButton)
    if dropItem() or mouseButton ~= "LeftButton" or not auctionHouseShown() then
        return
    end
    if IsShiftKeyDown and IsShiftKeyDown() then
        searchFor(itemID)
    end
end

-- Fills the panel's list dropdown with the class's lists.
local function fillLists(menu)
    local spec = readSpec()
    local own, how = ownList(spec)
    for _, key in ipairs(ns.Spec.lists(spec.classFile)) do
        menu:CreateRadio(ns.UI.listLabel(listName(key), key == own and how), function()
            return (picked or own) == key
        end, function()
            picked = key ~= own and key or nil
            ns.Refresh()
        end)
    end
end

local TIERS = { "best", "budget" }

-- A click on the Preset button: a menu at the cursor with the preset's tiers, and a dot at the one the list has.
local function pickPreset(owner)
    local key = activeList(readSpec())
    MenuUtil.CreateContextMenu(owner, function(_, menu)
        menu:CreateTitle(L.PRESET_TITLE)
        for _, tier in ipairs(TIERS) do
            menu:CreateRadio(L.PRESET_TIERS[tier], function()
                return ns.Presets.has(ns.db.lists[key] or {}, ns.Presets.LISTS[key], tier, ns.Slots.groupOf)
            end, function()
                runCommand("preset " .. tier)
            end)
        end
    end)
end

-- A click on Export: shows the list as text, to copy.
local function exportList()
    local key = activeList(readSpec())
    ns.ShareWindow.export(listName(key), ns.Share.encode(ns.db.lists[key] or {}))
end

-- A click on Import: asks for a text and puts its list in place of the one that shows now, even if another one
-- shows by the time the player confirms.
local function importList()
    local key = activeList(readSpec())
    ns.ShareWindow.import(listName(key), function(text)
        return ns.Share.preview(text, ns.db.lists[key] or {})
    end, function(text)
        print(ns.Share.import(text, ns.db, key, listName(key)))
        if openWindow() then
            ns.Refresh()
        end
    end)
end

-- The auction house has no tabs on its right side, so the panel can sit close to it.
local AUCTION_HOUSE_GAP = 8

-- Draws the active list next to the open window, if there is one.
function ns.Refresh()
    if not ns.db.enabled then
        ns.UI.hide()
        return
    end
    local window = openWindow() or CharacterFrame
    ns.UI.render(activeModel(), window, {
        gap = window ~= CharacterFrame and AUCTION_HOUSE_GAP or nil,
        position = ns.db.panel,
        moved = function(position)
            ns.db.panel = position
            ns.Refresh() -- shows the dock button
        end,
        dock = function()
            runCommand("dock")
        end,
        close = function()
            runCommand("") -- it is on, so this turns it off
        end,
        export = exportList,
        import = importList,
        change = changeWant,
        drop = dropItem,
        click = clickRow,
        lists = fillLists,
        preset = pickPreset,
        remove = function(itemID)
            runCommand("remove " .. itemID)
        end,
    })
end

-- Carries out what was typed after /ccheck, prints the answer and redraws what it changed.
function runCommand(text)
    local spec = readSpec()
    local action = ns.Commands.parse(text)
    if action and action.action == "spec" then
        picked = nil
    end
    local key = activeList(spec)
    if action and action.action == "list" then
        local rows, summary = ns.Inventory.check(ns.db.lists[key] or {}, countItem)
        print(ns.Commands.listText(subtitle(), rows, summary, itemLink, ns.Presets.LISTS[key] ~= nil))
        return
    end
    print(ns.Commands.handle(text, ns.db, key, C_Item.GetItemNameByID, spec))
    if ns.minimapButton then
        ns.MinimapButton.update(ns.minimapButton, Minimap, ns.db.minimap)
    end
    if openWindow() then
        ns.Refresh()
    end
end

-- A click on the minimap button or the addon compartment entry: left opens the character sheet, which
-- shows the panel; Shift with left opens the settings page, or the sheet when there is no page to open;
-- right turns the panel off or on, like /ccheck.
local function onClick(mouseButton)
    if mouseButton == "RightButton" then
        runCommand("")
        return
    end
    if IsShiftKeyDown and IsShiftKeyDown() and ns.SettingsPage.open() then
        return
    end
    if ToggleCharacter then
        ToggleCharacter("PaperDollFrame")
    end
end

-- What the options page reads and changes. Changes run the same commands as typing them. Two of those flip
-- their setting, so they only run when the value differs.
local settingsHandlers = {
    isShown = function()
        return ns.db.enabled
    end,
    setShown = function(on)
        if on ~= ns.db.enabled then
            runCommand("")
        end
    end,
    isMinimapShown = function()
        return not ns.db.minimap.hidden
    end,
    setMinimapShown = function(on)
        if on == ns.db.minimap.hidden then
            runCommand("minimap")
        end
    end,
    dock = function()
        runCommand("dock")
    end,
}

-- Shows the panel with a window, and hides it with it: the panel is its child. When the other window is still open,
-- the panel moves there.
local function followWindow(window)
    window:HookScript("OnShow", function()
        ns.UI.sheetOpened()
        readAuras()
        ns.Refresh()
    end)
    window:HookScript("OnHide", function()
        if openWindow() then
            ns.Refresh()
        else
            picked = nil
        end
    end)
end

-- Follows the auction house's window once the game has made it.
local followsAuctionHouse = false
local function followAuctionHouse()
    if AuctionHouseFrame and not followsAuctionHouse then
        followsAuctionHouse = true
        followWindow(AuctionHouseFrame)
    end
end

local function onLoaded()
    ConsumablesCheckDB = ns.InitDB(ConsumablesCheckDB)
    ns.db = ConsumablesCheckDB
    readAuras()
    followWindow(CharacterFrame)
    followAuctionHouse()
    if Minimap then
        ns.minimapButton = ns.MinimapButton.create(Minimap, ns.db.minimap, {
            click = onClick,
            subtitle = subtitle,
            status = function()
                return activeModel().status
            end,
            missingBuffs = function()
                return activeModel().missingBuffs
            end,
            cursor = GetCursorPosition,
        })
    end
    ns.SettingsPage.create(settingsHandlers)
    print(L.LOADED:format(L.ADDON_TITLE .. " " .. getVersion()))
end

-- The TOC's AddonCompartmentFunc names this global: the game calls it when the addon's entry in the
-- compartment (the addon list at the minimap) is clicked, with the addon's name and the mouse button.
function ConsumablesCheck_OnAddonCompartmentClick(_, mouseButton)
    if ns.db then
        onClick(mouseButton)
    end
end

-- The events that call for reading your buffs and weapons again.
local AURA_EVENTS = {
    UNIT_AURA = true,
    UNIT_INVENTORY_CHANGED = true,
    WEAPON_ENCHANT_CHANGED = true,
    PLAYER_REGEN_ENABLED = true,
}

-- Bags changed, talents changed (a dual-spec swap or a respec), or an item the addon asked for arrived. The
-- panel only shows with the sheet or the auction house, so with both closed there is nothing to redraw.
local function onGameChange(event, ...)
    if not ns.db then
        return
    end
    -- Your buffs, your equipment or what is on your weapons changed, or combat ended (what changed in combat
    -- wasn't read). The UNIT_ events fire for other units too: skip those.
    if AURA_EVENTS[event] then
        if event:sub(1, 5) == "UNIT_" and ... ~= "player" then
            return
        end
        readAuras()
    end
    if event == "ACTIVE_COMBAT_CONFIG_CHANGED" then
        picked = nil
    end
    if event == "ITEM_DATA_LOAD_RESULT" and not itemArrived(...) then
        return
    end
    if openWindow() then
        ns.Refresh()
    end
end

-- /ccheck and /consumablescheck. The game finds the handler by name: SLASH_<NAME>1, 2, ... list the
-- commands, and SlashCmdList.<NAME> runs with the text typed after them.
SLASH_CONSUMABLESCHECK1 = "/ccheck"
SLASH_CONSUMABLESCHECK2 = "/consumablescheck"
SlashCmdList.CONSUMABLESCHECK = function(text)
    if ns.db then
        runCommand(text)
    end
end

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:RegisterEvent("BAG_UPDATE_DELAYED")
eventFrame:RegisterEvent("ITEM_DATA_LOAD_RESULT")
-- A dual-spec swap fires ACTIVE_TALENT_GROUP_CHANGED and, last, ACTIVE_COMBAT_CONFIG_CHANGED (both seen in
-- game). Only by the last one does the trait API read the new group's talents: redrawing on it is what
-- switches an open panel to the new list (verified in game, CC-80). PLAYER_TALENT_UPDATE and TRAIT_CONFIG_UPDATED are
-- for a respec inside a group: the panel follows a respec in game, but which of the two fires is unknown.
eventFrame:RegisterEvent("ACTIVE_TALENT_GROUP_CHANGED")
eventFrame:RegisterEvent("ACTIVE_COMBAT_CONFIG_CHANGED")
eventFrame:RegisterEvent("PLAYER_TALENT_UPDATE")
eventFrame:RegisterEvent("TRAIT_CONFIG_UPDATED")
eventFrame:RegisterEvent("UNIT_AURA")
eventFrame:RegisterEvent("UNIT_INVENTORY_CHANGED")
-- Fires without arguments when an oil, stone or poison is applied (seen in game).
eventFrame:RegisterEvent("WEAPON_ENCHANT_CHANGED")
eventFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
eventFrame:SetScript("OnEvent", function(self, event, ...)
    if event == "ADDON_LOADED" then
        -- The game loads its auction house as an addon of its own, long after this one.
        if ... == addonName then
            onLoaded()
        elseif ns.db then
            followAuctionHouse()
        end
        if followsAuctionHouse then
            self:UnregisterEvent("ADDON_LOADED")
        end
        return
    end
    onGameChange(event, ...)
end)
