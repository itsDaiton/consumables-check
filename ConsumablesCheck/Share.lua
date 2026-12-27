-- Lists as text, to share them: writing one, reading one and importing it. Pure Lua.
local _, ns = ...
local L = ns.L

local Share = {}
ns.Share = Share

-- The text: "CC", the format's version, ":", then the rows separated by commas. A row is its items separated by
-- slashes, "x" and the wanted number: CC1:13510x2,20452/250070x12.
local VERSION = 1
-- The panel makes a frame for every row, and the game never frees one.
local MAX_ROWS = 100
-- Longer numbers aren't item IDs, and tonumber would round them.
local MAX_DIGITS = 9

function Share.encode(list)
    local rows = {}
    for i, row in ipairs(list) do
        rows[i] = table.concat(row.items, "/") .. "x" .. row.want
    end
    return "CC" .. VERSION .. ":" .. table.concat(rows, ",")
end

-- Splits text at each separator. Unlike a plain gmatch, it keeps empty parts, so a stray separator is noticed.
local function split(text, separator)
    local parts = {}
    for part in (text .. separator):gmatch("(.-)" .. separator) do
        parts[#parts + 1] = part
    end
    return parts
end

-- A whole number from 1 to max, or nil.
local function number(text, max)
    local value = #text <= MAX_DIGITS and text:match("^%d+$") and tonumber(text)
    return value and value >= 1 and value <= max and value or nil
end

-- One row, or nil. seen: the items of the rows before it; an item can only be on a list once.
local function readRow(text, seen)
    local items, want = text:match("^([%d/]+)x(%d+)$")
    want = want and number(want, ns.Inventory.MAX_WANT)
    if not want then
        return nil
    end
    local row = { items = {}, want = want }
    for i, part in ipairs(split(items, "/")) do
        local itemID = number(part, math.huge)
        if not itemID or seen[itemID] then
            return nil
        end
        seen[itemID] = true
        row.items[i] = itemID
    end
    return row
end

-- The list a text holds, or nil and the reason: "broken", or "newer" for a format this version doesn't know.
function Share.decode(text)
    local version, body = text:gsub("%s", ""):match("^CC(%d+):(.*)$")
    if not version then
        return nil, "broken"
    end
    if tonumber(version) > VERSION then
        return nil, "newer"
    end
    local parts = split(body, ",")
    if #parts > MAX_ROWS then
        return nil, "broken"
    end
    local list, seen = {}, {}
    for i, part in ipairs(parts) do
        list[i] = readRow(part, seen)
        if not list[i] then
            return nil, "broken"
        end
    end
    return list
end

local REFUSALS = { broken = "IMPORT_BROKEN", newer = "IMPORT_NEWER" }

-- Whether text can be imported over list, and what to tell the player about it. Nothing for an empty text.
function Share.preview(text, list)
    if text:match("^%s*$") then
        return false, ""
    end
    local new, reason = Share.decode(text)
    if not new then
        return false, L[REFUSALS[reason]]
    end
    if #list == 0 then
        return true, L.IMPORT_FILLS:format(#new)
    end
    return true, L.IMPORT_REPLACES:format(#list, #new)
end

-- Replaces the list under listKey in lists (Lists.of) with the one text holds. Returns what to say in chat; a
-- text that can't be read changes nothing.
function Share.import(text, lists, listKey, listName)
    local new, reason = Share.decode(text)
    if not new then
        return L[REFUSALS[reason]]
    end
    lists[listKey] = new
    return L.IMPORTED:format(listName, #new)
end
