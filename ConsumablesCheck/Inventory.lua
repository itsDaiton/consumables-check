-- Checklist state: what a wanted list looks like against what you carry. Pure Lua: the caller passes in
-- a function that counts an item, so this file never touches the WoW API.
local _, ns = ...

local Inventory = {}
ns.Inventory = Inventory

-- The most a list can want of a row.
Inventory.MAX_WANT = 1000

local function isWholeNumber(value, min, max)
    return type(value) == "number" and value == math.floor(value) and value >= min and value <= max
end

-- A list is an array of rows, { items = { itemID, ... }, want = n } (saved data version 4). A row with more
-- than one item is a slot: any of its items counts toward the wanted number.

-- The row that holds itemID, and its index.
local function rowWith(list, itemID)
    for index, row in ipairs(list) do
        for _, id in ipairs(row.items) do
            if id == itemID then
                return row, index
            end
        end
    end
end

-- The row holding any item of group (a list of item IDs).
local function rowWithAny(list, group)
    for _, id in ipairs(group) do
        local row = rowWith(list, id)
        if row then
            return row
        end
    end
end

-- Sets how many of an item the list wants. An item already on the list changes its row's count. An item
-- whose slot group (groupOf(itemID), optional) is already on the list joins that row and sets its count.
-- Anything else starts a row of its own. Returns true, or false and the reason: "item" or "count".
function Inventory.setWant(list, itemID, count, groupOf)
    if not isWholeNumber(itemID, 1, math.huge) then
        return false, "item"
    end
    if not isWholeNumber(count, 1, Inventory.MAX_WANT) then
        return false, "count"
    end
    local row = rowWith(list, itemID)
    if not row then
        local group = groupOf and groupOf(itemID)
        row = group and rowWithAny(list, group)
        if row then
            row.items[#row.items + 1] = itemID
        end
    end
    if row then
        row.want = count
    else
        list[#list + 1] = { items = { itemID }, want = count }
    end
    return true
end

-- Adds an item without touching a count that is already set. Returns "present" when the item is on the list,
-- "joined" and the row when it joins the row of its slot group (groupOf(itemID)), or "added" when it starts a
-- row of its own, wanting want.
function Inventory.addItem(list, itemID, want, groupOf)
    if rowWith(list, itemID) then
        return "present"
    end
    local group = groupOf(itemID)
    local row = group and rowWithAny(list, group)
    if row then
        row.items[#row.items + 1] = itemID
        return "joined", row
    end
    list[#list + 1] = { items = { itemID }, want = want }
    return "added"
end

-- Changes the wanted count of itemID's row by step (negative to lower it), keeping it between 1 and MAX_WANT.
function Inventory.changeWant(list, itemID, step)
    local row = rowWith(list, itemID)
    if row then
        row.want = math.max(1, math.min(Inventory.MAX_WANT, row.want + step))
    end
end

-- Takes the row holding itemID off the list, whichever of its items was named. Returns the row, or nil.
function Inventory.remove(list, itemID)
    local row, index = rowWith(list, itemID)
    if row then
        table.remove(list, index)
    end
    return row
end

-- Saved data version 3 kept a list as { [itemID] = wanted count }: one row per item, ordered by item ID.
function Inventory.fromMap(map)
    local rows = {}
    for itemID, want in pairs(map) do
        rows[#rows + 1] = { items = { itemID }, want = want }
    end
    table.sort(rows, function(a, b)
        return a.items[1] < b.items[1]
    end)
    return rows
end

-- Missing rows first, so the eye lands on what to buy; then by first item ID, so the order never jumps.
local function missingFirst(a, b)
    if a.stocked ~= b.stocked then
        return not a.stocked
    end
    return a.items[1] < b.items[1]
end

-- list: rows as above. countItem(itemID) returns how many you carry. Each checked row has have (the sum
-- over its items), itemID (the item you carry most of, else its first), items, want and stocked.
-- countBank(itemID), optional, returns how many are in your bank: the row's bank is their sum. They don't help in
-- a raid, so they don't count as carried. The row's buy is what is still short with the bank emptied.
-- Returns the rows and a summary { total, stocked, missing }.
function Inventory.check(list, countItem, countBank)
    local rows = {}
    local summary = { total = 0, stocked = 0, missing = 0 }
    for _, entry in ipairs(list) do
        local have, shown, most = 0, entry.items[1], 0
        local bank = countBank and 0
        for _, itemID in ipairs(entry.items) do
            local count = countItem(itemID)
            have = have + count
            if countBank then
                bank = bank + countBank(itemID)
            end
            if count > most then
                shown, most = itemID, count
            end
        end
        local stocked = have >= entry.want
        rows[#rows + 1] = {
            itemID = shown,
            items = entry.items,
            want = entry.want,
            have = have,
            stocked = stocked,
            bank = bank,
            buy = bank and math.max(0, entry.want - have - bank),
        }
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
