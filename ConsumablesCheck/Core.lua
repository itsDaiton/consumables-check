-- Events, saved variables, and the only place that calls the WoW API.
local addonName, ns = ...
local L = ns.L

local DB_VERSION = 1

local function newDefaults()
    return {
        version = DB_VERSION,
        enabled = true,
        lists = {},
        overrides = {},
    }
end

-- Fills in anything missing from the saved table and keeps everything already there.
function ns.InitDB(saved)
    local db = type(saved) == "table" and saved or {}
    for key, value in pairs(newDefaults()) do
        if db[key] == nil then
            db[key] = value
        end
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

-- What the panel needs to know about an item. A name the client hasn't loaded yet comes back nil:
-- ask for it, and ITEM_DATA_LOAD_RESULT redraws the panel when it arrives.
local function itemInfo(itemID)
    local name = C_Item.GetItemNameByID(itemID)
    if not name then
        C_Item.RequestLoadItemDataByID(itemID)
    end
    return name, C_Item.GetItemIconByID(itemID)
end

local function countItem(itemID)
    return C_Item.GetItemCount(itemID) or 0
end

-- The active talent group's talents as { posX, ranks }, through the trait API (verified in game:
-- docs/forever-api.md). Empty when it can't be read, which makes the list fall back to General.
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

-- The active list's key and how it was chosen: "auto", "manual" or "fallback" (ADR-0002).
local function activeList(spec)
    return ns.Spec.listKey(spec.classFile, spec.trees or {}, ns.db.overrides[spec.character])
end

-- What the panel's subtitle calls a list: its tree's name, or General.
local function listName(key)
    local treeKey = key:match(":(.+)$")
    return L.TREES[treeKey] or L.GENERAL
end

-- Draws the active list next to the character sheet.
function ns.Refresh()
    if not ns.db.enabled then
        ns.UI.hide()
        return
    end
    local key, how = activeList(readSpec())
    local rows = ns.Inventory.check(ns.db.lists[key] or {}, countItem)
    local model = ns.UI.model({ listName = listName(key), how = how, rows = rows, item = itemInfo })
    ns.UI.render(model, CharacterFrame)
end

local function onLoaded()
    ConsumablesCheckDB = ns.InitDB(ConsumablesCheckDB)
    ns.db = ConsumablesCheckDB
    CharacterFrame:HookScript("OnShow", function()
        ns.UI.sheetOpened()
        ns.Refresh()
    end)
    print(L.LOADED:format(L.ADDON_TITLE .. " " .. getVersion()))
end

-- Bags changed, talents changed (a dual-spec swap or a respec), or an item's name arrived (success is
-- false for an item that doesn't exist: no redraw, so a bad item ID can't loop). The panel only shows
-- with the sheet, so a closed sheet needs nothing.
local function onGameChange(event, ...)
    if not ns.db or not CharacterFrame:IsShown() then
        return
    end
    if event == "ITEM_DATA_LOAD_RESULT" then
        local _, success = ...
        if not success then
            return
        end
    end
    ns.Refresh()
end

-- /ccheck and /consumablescheck. The game finds the handler by name: SLASH_<NAME>1, 2, ... list the
-- commands, and SlashCmdList.<NAME> runs with the text typed after them.
SLASH_CONSUMABLESCHECK1 = "/ccheck"
SLASH_CONSUMABLESCHECK2 = "/consumablescheck"
SlashCmdList.CONSUMABLESCHECK = function(text)
    if not ns.db then
        return
    end
    local spec = readSpec()
    local key = activeList(spec)
    print(ns.Commands.handle(text, ns.db, key, C_Item.GetItemNameByID, spec))
    if CharacterFrame:IsShown() then
        ns.Refresh()
    end
end

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:RegisterEvent("BAG_UPDATE_DELAYED")
eventFrame:RegisterEvent("ITEM_DATA_LOAD_RESULT")
-- A dual-spec swap fires ACTIVE_TALENT_GROUP_CHANGED (seen in game). PLAYER_TALENT_UPDATE and
-- TRAIT_CONFIG_UPDATED are for a respec inside a group: they register on Forever, but a respec isn't
-- tested in game yet.
eventFrame:RegisterEvent("ACTIVE_TALENT_GROUP_CHANGED")
eventFrame:RegisterEvent("PLAYER_TALENT_UPDATE")
eventFrame:RegisterEvent("TRAIT_CONFIG_UPDATED")
eventFrame:SetScript("OnEvent", function(self, event, ...)
    if event == "ADDON_LOADED" then
        if ... == addonName then
            self:UnregisterEvent("ADDON_LOADED")
            onLoaded()
        end
        return
    end
    onGameChange(event, ...)
end)
