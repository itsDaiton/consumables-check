-- Slash command parsing: turns what the player types after /ccheck into an action table. Pure Lua: Core.lua
-- carries the action out, so this file never touches the WoW API.
local _, ns = ...

local L = ns.L

local Commands = {}
ns.Commands = Commands

-- An item is a shift-clicked link (|Hitem:13446:...|h[Name]|h) or a bare item ID.
local function itemID(text)
    return tonumber(text:match("|Hitem:(%d+)") or text)
end

-- Returns { action = "toggle" | "help" }, { action = "add", itemID, count }, { action = "remove", itemID },
-- or nil and the reason: "item" or "count". Whether the numbers are in range is Inventory.setWant's job.
function Commands.parse(text)
    text = text:match("^%s*(.-)%s*$")
    if text == "" then
        return { action = "toggle" }
    end
    local command, rest = text:match("^(%S+)%s*(.-)$")
    command = command:lower()
    if command == "add" then
        -- The count is the last word; everything before it is the item, since a link's name has spaces.
        local item, count = rest:match("^(.-)%s+(%S+)$")
        count = tonumber(count)
        if not count then
            return nil, "count"
        end
        local id = itemID(item)
        if not id then
            return nil, "item"
        end
        return { action = "add", itemID = id, count = count }
    end
    if command == "remove" then
        local id = itemID(rest)
        if not id then
            return nil, "item"
        end
        return { action = "remove", itemID = id }
    end
    return { action = "help" }
end

-- The Locale key for each reason parse and Inventory.setWant give.
local REFUSALS = { item = "BAD_ITEM", count = "BAD_COUNT" }

-- Carries out what the player typed after /ccheck and returns the line to print in chat.
-- db: the saved table. listKey: the active list, for example "WARRIOR:Fury" (from Spec.listKey).
-- itemLink(itemID), optional: the item's link for the message; without it the message names the ID.
-- A refused command changes nothing, and an empty list is only saved once something is added to it.
function Commands.handle(text, db, listKey, itemLink)
    local action, reason = Commands.parse(text)
    if not action then
        return L[REFUSALS[reason]]
    end
    if action.action == "toggle" then
        db.enabled = not db.enabled
        return db.enabled and L.PANEL_SHOWN or L.PANEL_HIDDEN
    end
    if action.action == "help" then
        return L.HELP
    end
    local item = (itemLink and itemLink(action.itemID)) or L.ITEM_ID:format(action.itemID)
    if action.action == "add" then
        local list = db.lists[listKey] or {}
        local ok, refused = ns.Inventory.setWant(list, action.itemID, action.count)
        if not ok then
            return L[REFUSALS[refused]]
        end
        db.lists[listKey] = list
        return L.ADDED:format(item, action.count)
    end
    if action.action == "remove" then
        local list = db.lists[listKey]
        if list and ns.Inventory.remove(list, action.itemID) then
            return L.REMOVED:format(item)
        end
        return L.NOT_ON_LIST:format(item)
    end
end
