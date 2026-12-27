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

-- Returns { action = "toggle" | "list" | "minimap" | "dock" | "help" }, { action = "add", itemID, count },
-- { action = "remove", itemID }, { action = "spec", tree = text } or { action = "spec", auto = true },
-- { action = "preset", tier = "best" | "budget" }, or nil and the reason: "item", "count", "tree" or "tier".
-- Whether the numbers are in range is Inventory.setWant's job.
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
    if command == "spec" then
        if rest == "" then
            return nil, "tree"
        end
        if rest:lower() == "auto" then
            return { action = "spec", auto = true }
        end
        return { action = "spec", tree = rest }
    end
    if command == "preset" then
        local tier = rest == "" and "best" or rest:lower()
        if tier ~= "best" and tier ~= "budget" then
            return nil, "tier"
        end
        return { action = "preset", tier = tier }
    end
    if command == "minimap" then
        return { action = "minimap" }
    end
    if command == "list" then
        return { action = "list" }
    end
    if command == "dock" then
        return { action = "dock" }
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
local REFUSALS = { item = "BAD_ITEM", count = "BAD_COUNT", tree = "SPEC_WHICH", tier = "PRESET_WHICH" }

local function treeNames(trees)
    local names = {}
    for i, tree in ipairs(trees) do
        names[i] = tree.name
    end
    return table.concat(names, ", ")
end

-- /ccheck spec: sets or clears this character's override. spec: { classFile, character, trees }.
local function chooseSpec(action, db, spec)
    if action.auto then
        db.overrides[spec.character] = nil
        return L.SPEC_AUTO
    end
    if not spec.trees then
        return L.SPEC_NO_TREES
    end
    local tree, refused = ns.Spec.findTree(spec.trees, action.tree)
    if not tree then
        local message = refused == "ambiguous" and L.SPEC_AMBIGUOUS or L.SPEC_UNKNOWN
        return message:format(action.tree, treeNames(spec.trees))
    end
    db.overrides[spec.character] = spec.classFile .. ":" .. tree.key
    return L.SPEC_SET:format(tree.name)
end

-- /ccheck preset: puts the active list's preset on it (Presets.add) and says what changed.
local function addPreset(tier, lists, listKey)
    local preset = ns.Presets.LISTS[listKey]
    if not preset then
        return L.PRESET_NONE
    end
    local list = lists[listKey] or {}
    local added, skipped, swapped, removed = ns.Presets.add(list, preset, tier, ns.Slots.groupOf)
    local name = L.PRESET_TIERS[tier]
    if added + swapped + removed == 0 then
        return L.PRESET_NOTHING:format(name)
    end
    lists[listKey] = list
    local counts = { { L.PRESET_ADDED, added }, { L.PRESET_SWAPPED, swapped }, { L.PRESET_REMOVED, removed } }
    local changes = {}
    for _, change in ipairs(counts) do
        if change[2] > 0 then
            changes[#changes + 1] = change[1]:format(change[2])
        end
    end
    changes[#changes + 1] = L.PRESET_KEPT:format(skipped)
    return L.PRESET_DONE:format(name, table.concat(changes, ", "))
end

-- Colour codes for chat: |cffRRGGBB starts a colour and |r ends it. The same red and green as the panel.
local RED = "|cffff2121"
local GREEN = "|cff21ff21"

-- The names of items for a chat message: each item's link, or its ID while the game has no link.
local function names(itemIDs, itemLink, separator)
    local out = {}
    for i, id in ipairs(itemIDs) do
        out[i] = (itemLink and itemLink(id)) or L.ITEM_ID:format(id)
    end
    return table.concat(out, separator)
end

-- A row's items other than the one it shows.
local function others(row)
    local out = {}
    for _, id in ipairs(row.items or {}) do
        if id ~= row.itemID then
            out[#out + 1] = id
        end
    end
    return out
end

-- /ccheck list: the active list as one chat message, a line per item. subtitle: what the panel's subtitle
-- says, for example "Fury". rows and summary: from Inventory.check, missing first.
-- itemLink(itemID): the item's clickable link, or nil while the game hasn't loaded it. hasPreset: whether
-- the list's spec has a preset, which an empty list then offers.
function Commands.listText(subtitle, rows, summary, itemLink, hasPreset)
    if #rows == 0 then
        return (hasPreset and L.LIST_EMPTY_PRESET or L.LIST_EMPTY):format(subtitle)
    end
    local header = summary.missing == 0 and L.LIST_ALL_STOCKED:format(subtitle)
        or L.LIST_HEADER:format(subtitle, summary.stocked, summary.total)
    local lines = { header }
    for _, row in ipairs(rows) do
        local item = itemLink(row.itemID) or L.ITEM_ID:format(row.itemID)
        local colour = row.stocked and GREEN or RED
        local line = ("  %s %s %d/%d|r"):format(item, colour, row.have, row.want)
        local more = others(row)
        if #more > 0 then
            line = line .. L.LIST_ALSO:format(names(more, itemLink, L.OR))
        end
        lines[#lines + 1] = line
    end
    return table.concat(lines, "\n")
end

-- Carries out what the player typed after /ccheck and returns the line to print in chat.
-- db: the saved table. listKey: the active list, for example "WARRIOR:Fury" (from Spec.listKey).
-- itemLink(itemID), optional: the item's link for the message; without it the message names the ID.
-- spec: { classFile, character ("Name-Realm"), trees (from Spec.trees, or nil) }. The character says whose lists
-- to change (Lists.of), the shared ones without it; /ccheck spec needs all three.
-- A refused command changes nothing, and an empty list is only saved once something is added to it.
-- /ccheck list needs item counts, so Core.lua answers it with listText instead.
function Commands.handle(text, db, listKey, itemLink, spec)
    local action, reason = Commands.parse(text)
    if not action then
        return L[REFUSALS[reason]]
    end
    if action.action == "toggle" then
        db.enabled = not db.enabled
        return db.enabled and L.PANEL_SHOWN or L.PANEL_HIDDEN
    end
    if action.action == "minimap" then
        db.minimap.hidden = not db.minimap.hidden
        return db.minimap.hidden and L.MINIMAP_HIDDEN or L.MINIMAP_SHOWN
    end
    if action.action == "dock" then
        db.panel = nil
        return L.DOCKED
    end
    if action.action == "help" then
        return L.HELP
    end
    if action.action == "spec" then
        return chooseSpec(action, db, spec)
    end
    local lists = ns.Lists.of(db, spec and spec.character)
    if action.action == "preset" then
        return addPreset(action.tier, lists, listKey)
    end
    local item = (itemLink and itemLink(action.itemID)) or L.ITEM_ID:format(action.itemID)
    if action.action == "add" then
        local list = lists[listKey] or {}
        local ok, refused = ns.Inventory.setWant(list, action.itemID, action.count, ns.Slots.groupOf)
        if not ok then
            return L[REFUSALS[refused]]
        end
        lists[listKey] = list
        return L.ADDED:format(item, action.count)
    end
    if action.action == "remove" then
        local list = lists[listKey]
        local row = list and ns.Inventory.remove(list, action.itemID)
        if row then
            local rest = others({ itemID = action.itemID, items = row.items })
            if #rest > 0 then
                return L.REMOVED_WITH:format(item, names(rest, itemLink, L.AND))
            end
            return L.REMOVED:format(item)
        end
        return L.NOT_ON_LIST:format(item)
    end
end

-- How many a dropped item starts with when the list's preset doesn't have it.
local DROP_WANT = 5

-- Item classes that hold nothing you use up.
local NOT_CONSUMABLE = {
    [1] = true, -- bags
    [2] = true, -- weapons
    [4] = true, -- armor, trinkets included
    [9] = true, -- recipes
    [11] = true, -- quivers
    [13] = true, -- keys
}
-- Quest (12) and miscellaneous (15) hold both: Juju Ember and Arcane Powder, but also quest tools, mounts and
-- the Hearthstone. What you use up stacks, except a soul shard.
local MIXED = { [12] = true, [15] = true }
local SOUL_SHARD = 6265

-- stackSize is nil while the game hasn't loaded the item; then it gets the benefit of the doubt.
local function isConsumable(id, classID, stackSize)
    if ns.Presets.uses(id, ns.Slots.groupOf) or id == SOUL_SHARD then
        return true
    end
    return not (NOT_CONSUMABLE[classID] or MIXED[classID] and stackSize == 1)
end

-- An item dropped on the panel: adds it to the list and returns what to say in chat. lists: the character's
-- lists (Lists.of). itemLink as for handle.
-- classID, stackSize: the item's class and how many fit in one bag slot. What isn't a consumable is refused,
-- except what a preset uses: the game files a warlock's spellstone and firestone as armor.
function Commands.drop(id, lists, listKey, itemLink, classID, stackSize)
    if not isConsumable(id, classID, stackSize) then
        return L.NOT_CONSUMABLE:format(names({ id }, itemLink))
    end
    local list = lists[listKey] or {}
    local preset = ns.Presets.LISTS[listKey]
    local want = preset and ns.Presets.wantFor(preset, id, ns.Slots.groupOf) or DROP_WANT
    local result, row = ns.Inventory.addItem(list, id, want, ns.Slots.groupOf)
    lists[listKey] = list
    local item = names({ id }, itemLink)
    if result == "present" then
        return L.ALREADY_ON_LIST:format(item)
    elseif result == "joined" then
        return L.JOINED:format(item, names({ row.items[1] }, itemLink))
    end
    return L.ADDED:format(item, want)
end
