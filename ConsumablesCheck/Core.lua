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

-- The active list's key and how it was chosen. Until spec switching (#25) lands, that is the class's
-- General list.
local function activeList()
    local _, classFile = UnitClass("player")
    return ns.Spec.listKey(classFile, {}, nil)
end

-- Draws the active list next to the character sheet.
function ns.Refresh()
    if not ns.db.enabled then
        ns.UI.hide()
        return
    end
    local key, how = activeList()
    local rows = ns.Inventory.check(ns.db.lists[key] or {}, countItem)
    local model = ns.UI.model({ listName = L.GENERAL, how = how, rows = rows, item = itemInfo })
    ns.UI.render(model, CharacterFrame)
end

local function onLoaded()
    ConsumablesCheckDB = ns.InitDB(ConsumablesCheckDB)
    ns.db = ConsumablesCheckDB
    CharacterFrame:HookScript("OnShow", ns.Refresh)
    print(L.LOADED:format(L.ADDON_TITLE .. " " .. getVersion()))
end

-- Bags changed, or an item's name arrived (success is false for an item that doesn't exist: no redraw,
-- so a bad item ID can't loop). The panel only shows with the sheet, so a closed sheet needs nothing.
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
    local key = activeList()
    print(ns.Commands.handle(text, ns.db, key, C_Item.GetItemNameByID))
    if CharacterFrame:IsShown() then
        ns.Refresh()
    end
end

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:RegisterEvent("BAG_UPDATE_DELAYED")
eventFrame:RegisterEvent("ITEM_DATA_LOAD_RESULT")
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
