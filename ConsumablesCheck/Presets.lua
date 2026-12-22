-- Each spec's ready-made list (CC-37), and adding one to a list. Pure Lua.
-- An entry is one slot: { best = itemID, budget = itemID, want = n }. No budget means both tiers use the best
-- item; budget = false means the budget tier leaves the slot out (only flasks, which only pay off over a long
-- night). Counts are for a 3-hour raid night without a wipe reserve. The items come from five WoW Forever guide
-- sites (ADR-0005); where they split, the preset follows the majority.
local _, ns = ...

local Presets = {}
ns.Presets = Presets

-- WARRIOR:Arms, WARRIOR:Fury
local WARRIOR_DPS = {
    { best = 13510, budget = false, want = 2 }, -- Flask of the Titans; none in budget
    { best = 13452, budget = 9187, want = 3 }, -- Elixir of the Mongoose; budget Elixir of Greater Agility
    { best = 12451, budget = 9206, want = 3 }, -- Juju Power; budget Elixir of Greater Strength
    { best = 12460, budget = 12820, want = 6 }, -- Juju Might; budget Winterfall Firewater
    { best = 20452, want = 12 }, -- Smoked Desert Dumplings
    { best = 18262, want = 6 }, -- Elemental Sharpening Stone
    { best = 13442, want = 10 }, -- Mighty Rage Potion
}

-- PALADIN:Holy, PRIEST:Discipline, SHAMAN:Restoration
local INT_HEALER = {
    { best = 13511, budget = false, want = 2 }, -- Flask of Distilled Wisdom; none in budget
    { best = 250333, want = 3 }, -- Greater Cleric's Elixir
    { best = 250341, want = 3 }, -- Greater Mageblood Elixir
    { best = 250337, want = 3 }, -- Elixir of the Owl
    { best = 249870, want = 12 }, -- Sage's Tea
    { best = 13444, want = 10 }, -- Major Mana Potion
    { best = 20748, budget = 20747, want = 6 }, -- Brilliant Mana Oil; budget Lesser Mana Oil
    { best = 12662, want = 5 }, -- Demonic Rune
}

-- HUNTER:BeastMastery, HUNTER:Marksmanship
local HUNTER_RANGED = {
    { best = 13510, budget = false, want = 2 }, -- Flask of the Titans; none in budget
    { best = 13452, budget = 9187, want = 3 }, -- Elixir of the Mongoose; budget Elixir of Greater Agility
    { best = 250341, want = 3 }, -- Greater Mageblood Elixir
    { best = 9179, want = 3 }, -- Elixir of Greater Intellect
    { best = 12460, budget = 12820, want = 6 }, -- Juju Might; budget Winterfall Firewater
    { best = 250069, want = 12 }, -- Flank au Poivre
    { best = 250943, want = 10 }, -- Major Frenzy Potion
    { best = 12662, want = 5 }, -- Demonic Rune
}

-- ROGUE:Assassination, ROGUE:Combat, ROGUE:Subtlety
local ROGUE = {
    { best = 13510, budget = false, want = 2 }, -- Flask of the Titans; none in budget
    { best = 13452, budget = 9187, want = 3 }, -- Elixir of the Mongoose; budget Elixir of Greater Agility
    { best = 9206, want = 3 }, -- Elixir of Greater Strength
    { best = 12460, budget = 12820, want = 6 }, -- Juju Might; budget Winterfall Firewater
    { best = 250069, want = 12 }, -- Flank au Poivre
    { best = 8928, want = 6 }, -- Instant Poison VI
    { best = 8985, want = 6 }, -- Deadly Poison IV
    { best = 18262, want = 6 }, -- Elemental Sharpening Stone
    { best = 250943, want = 10 }, -- Major Frenzy Potion
    { best = 7676, want = 5 }, -- Thistle Tea
}

-- PRIEST:Holy, DRUID:Restoration
local SPIRIT_HEALER = {
    { best = 13511, budget = false, want = 2 }, -- Flask of Distilled Wisdom; none in budget
    { best = 250333, want = 3 }, -- Greater Cleric's Elixir
    { best = 250341, want = 3 }, -- Greater Mageblood Elixir
    { best = 250338, want = 3 }, -- Elixir of Sages
    { best = 249870, want = 12 }, -- Sage's Tea
    { best = 13444, want = 10 }, -- Major Mana Potion
    { best = 20748, budget = 20747, want = 6 }, -- Brilliant Mana Oil; budget Lesser Mana Oil
    { best = 12662, want = 5 }, -- Demonic Rune
}

Presets.LISTS = {
    ["WARRIOR:Arms"] = WARRIOR_DPS,
    ["WARRIOR:Fury"] = WARRIOR_DPS,
    ["WARRIOR:Protection"] = {
        { best = 13510, budget = false, want = 2 }, -- Flask of the Titans; none in budget
        { best = 250329, budget = 250335, want = 3 }, -- Elixir of the Phalanx; budget Elixir of Greater Fortitude
        { best = 13452, budget = 9187, want = 3 }, -- Elixir of the Mongoose; budget Elixir of Greater Agility
        { best = 13453, want = 3 }, -- Elixir of Brute Force
        { best = 21023, want = 12 }, -- Dirge's Kickin' Chimaerok Chops
        { best = 13455, want = 5 }, -- Greater Stoneshield Potion
        { best = 18262, want = 6 }, -- Elemental Sharpening Stone
    },
    ["PALADIN:Holy"] = INT_HEALER,
    ["PALADIN:Protection"] = {
        { best = 13510, budget = false, want = 2 }, -- Flask of the Titans; none in budget
        { best = 250329, budget = 250335, want = 3 }, -- Elixir of the Phalanx; budget Elixir of Greater Fortitude
        { best = 13453, want = 3 }, -- Elixir of Brute Force
        { best = 21023, want = 12 }, -- Dirge's Kickin' Chimaerok Chops
        { best = 13455, want = 4 }, -- Greater Stoneshield Potion
        { best = 13444, want = 10 }, -- Major Mana Potion
        { best = 20750, want = 6 }, -- Wizard Oil
    },
    ["PALADIN:Retribution"] = {
        { best = 13512, budget = false, want = 2 }, -- Flask of Supreme Power; none in budget
        { best = 250351, budget = 9206, want = 3 }, -- Elixir of the Grizzly; budget Elixir of Greater Strength
        { best = 246948, want = 6 }, -- Distilled Firewater
        { best = 13454, want = 3 }, -- Greater Arcane Elixir
        { best = 13932, want = 12 }, -- Poached Sunscale Salmon
        { best = 250943, want = 10 }, -- Major Frenzy Potion
        { best = 3824, want = 6 }, -- Shadow Oil
        { best = 12662, want = 5 }, -- Demonic Rune
    },
    ["HUNTER:BeastMastery"] = HUNTER_RANGED,
    ["HUNTER:Marksmanship"] = HUNTER_RANGED,
    ["HUNTER:Survival"] = {
        { best = 13510, budget = false, want = 2 }, -- Flask of the Titans; none in budget
        { best = 13452, budget = 9187, want = 3 }, -- Elixir of the Mongoose; budget Elixir of Greater Agility
        { best = 250341, want = 3 }, -- Greater Mageblood Elixir
        { best = 9179, want = 3 }, -- Elixir of Greater Intellect
        { best = 12460, budget = 12820, want = 6 }, -- Juju Might; budget Winterfall Firewater
        { best = 250069, want = 12 }, -- Flank au Poivre
        { best = 250943, want = 10 }, -- Major Frenzy Potion
        { best = 12662, want = 5 }, -- Demonic Rune
        { best = 9206, want = 3 }, -- Elixir of Greater Strength
        { best = 18262, want = 6 }, -- Elemental Sharpening Stone
    },
    ["ROGUE:Assassination"] = ROGUE,
    ["ROGUE:Combat"] = ROGUE,
    ["ROGUE:Subtlety"] = ROGUE,
    ["PRIEST:Discipline"] = INT_HEALER,
    ["PRIEST:Holy"] = SPIRIT_HEALER,
    ["PRIEST:Shadow"] = {
        { best = 13512, budget = false, want = 2 }, -- Flask of Supreme Power; none in budget
        { best = 9264, want = 3 }, -- Elixir of Shadow Power
        { best = 13454, want = 3 }, -- Greater Arcane Elixir
        { best = 250337, want = 3 }, -- Elixir of the Owl
        { best = 13935, want = 12 }, -- Baked Salmon
        { best = 20749, budget = 20750, want = 6 }, -- Brilliant Wizard Oil; budget Wizard Oil
        { best = 250937, want = 10 }, -- Major Spellblasting Potion
        { best = 12662, want = 5 }, -- Demonic Rune
        { best = 250341, want = 3 }, -- Greater Mageblood Elixir
    },
    ["SHAMAN:Elemental"] = {
        { best = 13512, budget = false, want = 2 }, -- Flask of Supreme Power; none in budget
        { best = 13454, want = 3 }, -- Greater Arcane Elixir
        { best = 250343, want = 3 }, -- Elixir of Nature Power
        { best = 6373, want = 3 }, -- Elixir of Fire Power
        { best = 250337, want = 3 }, -- Elixir of the Owl
        { best = 250341, want = 3 }, -- Greater Mageblood Elixir
        { best = 13935, want = 12 }, -- Baked Salmon
        { best = 13444, want = 10 }, -- Major Mana Potion
        { best = 20749, budget = 20750, want = 6 }, -- Brilliant Wizard Oil; budget Wizard Oil
        { best = 12662, want = 5 }, -- Demonic Rune
    },
    ["SHAMAN:Enhancement"] = {
        { best = 13512, budget = false, want = 2 }, -- Flask of Supreme Power; none in budget
        { best = 13452, budget = 9187, want = 3 }, -- Elixir of the Mongoose; budget Elixir of Greater Agility
        { best = 9206, want = 3 }, -- Elixir of Greater Strength
        { best = 12460, budget = 12820, want = 6 }, -- Juju Might; budget Winterfall Firewater
        { best = 13454, want = 3 }, -- Greater Arcane Elixir
        { best = 250328, want = 3 }, -- Elixir of Cunning
        { best = 250341, want = 3 }, -- Greater Mageblood Elixir
        { best = 250067, want = 12 }, -- Bat Hachee
        { best = 13444, want = 10 }, -- Major Mana Potion
        { best = 3824, want = 6 }, -- Shadow Oil
        { best = 12662, want = 5 }, -- Demonic Rune
    },
    ["SHAMAN:Restoration"] = INT_HEALER,
    ["MAGE:Arcane"] = {
        { best = 13512, budget = false, want = 2 }, -- Flask of Supreme Power; none in budget
        { best = 13454, want = 3 }, -- Greater Arcane Elixir
        { best = 250337, want = 3 }, -- Elixir of the Owl
        { best = 250341, want = 3 }, -- Greater Mageblood Elixir
        { best = 13935, want = 12 }, -- Baked Salmon
        { best = 20749, budget = 20750, want = 6 }, -- Brilliant Wizard Oil; budget Wizard Oil
        { best = 13444, want = 10 }, -- Major Mana Potion
        { best = 277502, want = 6 }, -- Scroll of Imbue Precision
        { best = 12662, want = 5 }, -- Demonic Rune
    },
    ["MAGE:Fire"] = {
        { best = 13512, budget = false, want = 2 }, -- Flask of Supreme Power; none in budget
        { best = 13454, want = 3 }, -- Greater Arcane Elixir
        { best = 250337, want = 3 }, -- Elixir of the Owl
        { best = 6373, want = 3 }, -- Elixir of Fire Power
        { best = 250341, want = 3 }, -- Greater Mageblood Elixir
        { best = 13935, want = 12 }, -- Baked Salmon
        { best = 20749, budget = 20750, want = 6 }, -- Brilliant Wizard Oil; budget Wizard Oil
        { best = 13444, want = 10 }, -- Major Mana Potion
        { best = 277500, want = 6 }, -- Scroll of Imbue Greater Flame
        { best = 12662, want = 5 }, -- Demonic Rune
    },
    ["MAGE:Frost"] = {
        { best = 13512, budget = false, want = 2 }, -- Flask of Supreme Power; none in budget
        { best = 13454, want = 3 }, -- Greater Arcane Elixir
        { best = 250337, want = 3 }, -- Elixir of the Owl
        { best = 17708, want = 3 }, -- Elixir of Frost Power
        { best = 250341, want = 3 }, -- Greater Mageblood Elixir
        { best = 13935, want = 12 }, -- Baked Salmon
        { best = 20749, budget = 20750, want = 6 }, -- Brilliant Wizard Oil; budget Wizard Oil
        { best = 13444, want = 10 }, -- Major Mana Potion
        { best = 277501, want = 6 }, -- Scroll of Imbue Greater Frost
        { best = 12662, want = 5 }, -- Demonic Rune
    },
    ["WARLOCK:Affliction"] = {
        { best = 13512, budget = false, want = 2 }, -- Flask of Supreme Power; none in budget
        { best = 13454, want = 3 }, -- Greater Arcane Elixir
        { best = 9264, want = 3 }, -- Elixir of Shadow Power
        { best = 250337, want = 3 }, -- Elixir of the Owl
        { best = 13935, want = 12 }, -- Baked Salmon
        { best = 20749, budget = 20750, want = 6 }, -- Brilliant Wizard Oil; budget Wizard Oil
        { best = 13603, want = 1 }, -- Major Spellstone
        { best = 13444, want = 10 }, -- Major Mana Potion
        { best = 12662, want = 5 }, -- Demonic Rune
    },
    ["WARLOCK:Demonology"] = {
        { best = 13512, budget = false, want = 2 }, -- Flask of Supreme Power; none in budget
        { best = 13454, want = 3 }, -- Greater Arcane Elixir
        { best = 9264, want = 3 }, -- Elixir of Shadow Power
        { best = 6373, want = 3 }, -- Elixir of Fire Power
        { best = 250337, want = 3 }, -- Elixir of the Owl
        { best = 13935, want = 12 }, -- Baked Salmon
        { best = 20749, budget = 20750, want = 6 }, -- Brilliant Wizard Oil; budget Wizard Oil
        { best = 13603, want = 1 }, -- Major Spellstone
        { best = 13444, want = 10 }, -- Major Mana Potion
        { best = 12662, want = 5 }, -- Demonic Rune
    },
    ["WARLOCK:Destruction"] = {
        { best = 13512, budget = false, want = 2 }, -- Flask of Supreme Power; none in budget
        { best = 13454, want = 3 }, -- Greater Arcane Elixir
        { best = 9264, want = 3 }, -- Elixir of Shadow Power
        { best = 6373, want = 3 }, -- Elixir of Fire Power
        { best = 250337, want = 3 }, -- Elixir of the Owl
        { best = 13935, want = 12 }, -- Baked Salmon
        { best = 20749, budget = 20750, want = 6 }, -- Brilliant Wizard Oil; budget Wizard Oil
        { best = 13701, want = 1 }, -- Major Firestone
        { best = 13444, want = 10 }, -- Major Mana Potion
        { best = 12662, want = 5 }, -- Demonic Rune
    },
    ["DRUID:Balance"] = {
        { best = 13512, budget = false, want = 2 }, -- Flask of Supreme Power; none in budget
        { best = 13454, want = 3 }, -- Greater Arcane Elixir
        { best = 250343, want = 3 }, -- Elixir of Nature Power
        { best = 250337, want = 3 }, -- Elixir of the Owl
        { best = 250341, want = 3 }, -- Greater Mageblood Elixir
        { best = 13935, want = 12 }, -- Baked Salmon
        { best = 13444, want = 10 }, -- Major Mana Potion
        { best = 20749, budget = 20750, want = 6 }, -- Brilliant Wizard Oil; budget Wizard Oil
        { best = 12662, want = 5 }, -- Demonic Rune
    },
    ["DRUID:Feral"] = {
        { best = 13510, budget = false, want = 2 }, -- Flask of the Titans; none in budget
        { best = 13452, budget = 9187, want = 3 }, -- Elixir of the Mongoose; budget Elixir of Greater Agility
        { best = 250329, budget = 250335, want = 3 }, -- Elixir of the Phalanx; budget Elixir of Greater Fortitude
        { best = 12451, budget = 9206, want = 3 }, -- Juju Power; budget Elixir of Greater Strength
        { best = 12460, budget = 12820, want = 6 }, -- Juju Might; budget Winterfall Firewater
        { best = 21023, want = 12 }, -- Dirge's Kickin' Chimaerok Chops
        { best = 13442, want = 10 }, -- Mighty Rage Potion
        { best = 13455, want = 4 }, -- Greater Stoneshield Potion
    },
    ["DRUID:Restoration"] = SPIRIT_HEALER,
}

-- Every item that fills the entry's slot: its best and budget items and their slot groups (groupOf, from
-- Slots), in that order, each once.
function Presets.slot(entry, groupOf)
    local items, seen = {}, {}
    local function put(id)
        if id and not seen[id] then
            seen[id] = true
            items[#items + 1] = id
        end
    end
    local budget = entry.budget or nil
    put(entry.best)
    put(budget)
    for _, id in ipairs(groupOf(entry.best) or {}) do
        put(id)
    end
    for _, id in ipairs(budget and groupOf(budget) or {}) do
        put(id)
    end
    return items
end

-- The place in items of any of ids, or nil.
local function indexOfAny(items, ids)
    for index, have in ipairs(items) do
        for _, id in ipairs(ids) do
            if have == id then
                return index
            end
        end
    end
end

-- The first row of list that holds any of a slot's items, and its place, or nil.
local function rowFor(list, slot)
    for index, row in ipairs(list) do
        if indexOfAny(row.items, slot) then
            return row, index
        end
    end
end

-- Puts item first in a row that the other tier leads. Only a preset's row has both tiers' items, so a row
-- without item, or led by something else, is the player's own and stays. Returns whether it swapped.
local function lead(row, item, other)
    local place = indexOfAny(row.items, { item })
    if not place or row.items[1] ~= other then
        return false
    end
    table.insert(row.items, 1, table.remove(row.items, place))
    return true
end

-- Puts a preset on list. tier: "best" or "budget". A row holds the whole slot, with the tier's item first.
-- A slot the list doesn't cover gets a new row. A row the other tier added is swapped: this tier's item leads
-- and the wanted count stays. The budget tier has no flask, so it removes the best tier's, also when the player
-- added that flask by hand: the rows look the same.
-- Returns how many rows were added, left as they are, swapped and removed.
function Presets.add(list, preset, tier, groupOf)
    local added, skipped, swapped, removed = 0, 0, 0, 0
    for _, entry in ipairs(preset) do
        local item, other = entry.best, entry.budget
        if tier == "budget" and entry.budget ~= nil then
            item, other = entry.budget, entry.best
        end
        local slot = Presets.slot(entry, groupOf)
        local row, index = rowFor(list, slot)
        if not item then
            if row then
                table.remove(list, index)
                removed = removed + 1
            end
        elseif not row then
            local items = { item }
            for _, id in ipairs(slot) do
                if id ~= item then
                    items[#items + 1] = id
                end
            end
            list[#list + 1] = { items = items, want = entry.want }
            added = added + 1
        elseif other and lead(row, item, other) then
            swapped = swapped + 1
        else
            skipped = skipped + 1
        end
    end
    return added, skipped, swapped, removed
end

-- Whether list has a preset's tier: adding it would change nothing. It is tried on a copy of the rows.
function Presets.has(list, preset, tier, groupOf)
    local copy = {}
    for index, row in ipairs(list) do
        copy[index] = { items = { unpack(row.items) }, want = row.want }
    end
    local added, _, swapped, removed = Presets.add(copy, preset, tier, groupOf)
    return added + swapped + removed == 0
end

-- How many the preset wants of the slot itemID fills, or nil when it has no such slot.
function Presets.wantFor(preset, itemID, groupOf)
    for _, entry in ipairs(preset) do
        for _, id in ipairs(Presets.slot(entry, groupOf)) do
            if id == itemID then
                return entry.want
            end
        end
    end
end

-- Whether any spec's preset has a slot for itemID.
function Presets.uses(itemID, groupOf)
    for _, preset in pairs(Presets.LISTS) do
        if Presets.wantFor(preset, itemID, groupOf) then
            return true
        end
    end
    return false
end
