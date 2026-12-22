-- Which consumables leave a buff on you, and whether it's on. Pure Lua: Core.lua reads the item types,
-- use spells and your buffs from the game and passes them in.
local _, ns = ...
local L = ns.L

local Buffs = {}
ns.Buffs = Buffs

-- Item class 0 is a consumable; its subclass says which kind (retail numbering, checked in game for flasks).
local CONSUMABLE = 0
local KINDS = {
    [2] = "spell", -- elixir: its buff is its use spell
    [3] = "spell", -- flask: the same
    [5] = "wellfed", -- food and drink: eating gives "Food", then a Well Fed buff with its own spell
}

-- Items that work like an elixir but that the game files as quest items (class 12), so their class can't tell.
local LIKE_ELIXIRS = {
    [12451] = true, -- Juju Power
    [12460] = true, -- Juju Might
}

-- "spell", "wellfed", or nil for an item whose buff isn't tracked (potions, bandages, anything else).
function Buffs.kind(classID, subclassID, itemID)
    if LIKE_ELIXIRS[itemID] then
        return "spell"
    end
    if classID ~= CONSUMABLE then
        return nil
    end
    return KINDS[subclassID]
end

-- Turns your buffs, { name, spellID } each, into sets to look them up by spell ID and by name.
function Buffs.collect(buffs)
    local auras = { spellIDs = {}, names = {} }
    for _, buff in ipairs(buffs) do
        auras.spellIDs[buff.spellID] = true
        auras.names[buff.name] = true
    end
    return auras
end

-- Whether an item's buff is on you: true, false, or nil when it can't be told (an untracked item, or a
-- flask whose use spell the game hasn't loaded yet). spellID: the item's use spell, for kind "spell".
function Buffs.active(kind, spellID, auras)
    if kind == "wellfed" then
        return auras.names[L.WELL_FED] == true
    end
    if kind == "spell" and spellID then
        return auras.spellIDs[spellID] == true
    end
    return nil
end
