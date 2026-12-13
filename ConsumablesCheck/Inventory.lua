-- Checklist state: what a wanted list looks like against what you carry. Pure Lua: the caller passes in
-- a function that counts an item, so this file never touches the WoW API.
local _, ns = ...

local Inventory = {}
ns.Inventory = Inventory

local MAX_WANT = 1000

local function isWholeNumber(value, min, max)
    return type(value) == "number" and value == math.floor(value) and value >= min and value <= max
end

-- Sets how many of an item the list wants. Returns true, or false and the reason: "item" or "count".
function Inventory.setWant(list, itemID, count)
    if not isWholeNumber(itemID, 1, math.huge) then
        return false, "item"
    end
    if not isWholeNumber(count, 1, MAX_WANT) then
        return false, "count"
    end
    list[itemID] = count
    return true
end

-- Takes an item off the list. Returns whether it was there.
function Inventory.remove(list, itemID)
    if list[itemID] == nil then
        return false
    end
    list[itemID] = nil
    return true
end

-- Missing items first, so the eye lands on what to buy; then by item ID, so the order never jumps around.
local function missingFirst(a, b)
    if a.stocked ~= b.stocked then
        return not a.stocked
    end
    return a.itemID < b.itemID
end

-- list: { [itemID] = wanted count }. countItem(itemID) returns how many you carry.
-- Returns the rows and a summary { total, stocked, missing }.
function Inventory.check(list, countItem)
    local rows = {}
    local summary = { total = 0, stocked = 0, missing = 0 }
    for itemID, want in pairs(list) do
        local have = countItem(itemID)
        local stocked = have >= want
        rows[#rows + 1] = { itemID = itemID, want = want, have = have, stocked = stocked }
        summary.total = summary.total + 1
        if stocked then
            summary.stocked = summary.stocked + 1
        else
            summary.missing = summary.missing + 1
        end
    end
    table.sort(rows, missingFirst)
    return rows, summary
end
