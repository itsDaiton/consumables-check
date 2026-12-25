-- Which consumables leave a buff on you or go on your weapons, and whether it's on. Pure Lua: Core.lua reads the
-- item types, use spells, your buffs and your weapons from the game and passes them in.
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

-- Items that go on a weapon. The game files them as "Other" consumables (0, 8), a type that can also hold
-- items that don't, so their class can't tell. One missing here gets no tag.
local ON_WEAPON = {}
for _, itemID in ipairs({
    -- Sharpening stones: Rough, Coarse, Heavy, Solid, Dense, Elemental, Consecrated
    2862,
    2863,
    2871,
    7964,
    12404,
    18262,
    23122,
    -- Weightstones: Rough, Coarse, Heavy, Solid, Dense
    3239,
    3240,
    3241,
    7965,
    12643,
    -- Shadow Oil, Frost Oil
    3824,
    3829,
    -- Wizard oils: Minor, Lesser, Wizard Oil, Brilliant, Blessed
    20744,
    20746,
    20750,
    20749,
    23123,
    -- Mana oils: Minor, Lesser, Brilliant
    20745,
    20747,
    20748,
    -- Instant Poison, all ranks
    6947,
    6949,
    6950,
    8926,
    8927,
    8928,
    -- Deadly Poison, all ranks
    2892,
    2893,
    8984,
    8985,
    20844,
    -- Crippling Poison, both ranks
    3775,
    3776,
    -- Mind-numbing Poison, all ranks
    5237,
    6951,
    9186,
    -- Wound Poison, all ranks
    10918,
    10920,
    10921,
    10922,
}) do
    ON_WEAPON[itemID] = true
end

-- A buff this long, in seconds, is one to keep up. Shorter ones, such as a protection potion's two minutes, are
-- for a single fight.
local LASTING = 10 * 60

-- Item class of a weapon. A shield or a held off-hand item is another class.
local WEAPON = 2

-- "spell", "wellfed", "weapon", or nil for an item whose buff isn't tracked (potions, bandages, anything
-- else). learned, optional: { [itemID] = true } for items seen to leave a lasting buff with their use spell's ID.
function Buffs.kind(classID, subclassID, itemID, learned)
    if ON_WEAPON[itemID] then
        return "weapon"
    end
    if LIKE_ELIXIRS[itemID] then
        return "spell"
    end
    local kind = classID == CONSUMABLE and KINDS[subclassID]
    return kind or (learned and learned[itemID] and "spell") or nil
end

-- Whether every weapon you hold has an oil, stone or poison on it; nil when you hold none.
local function allEnchanted(held)
    local all
    for _, item in ipairs(held) do
        if item.classID == WEAPON then
            all = item.enchanted and all ~= false
        end
    end
    return all
end

-- Turns your buffs, { name, spellID, duration } each, into sets to look them up by spell ID and by name, and a
-- set of the lasting ones' spell IDs. duration: how long the whole buff lasts, in seconds; 0 when it never ends.
-- held, optional: what is in your main and off hand, { classID, enchanted } each.
function Buffs.collect(buffs, held)
    local auras = { spellIDs = {}, names = {}, lasting = {}, weapons = allEnchanted(held or {}) }
    for _, buff in ipairs(buffs) do
        auras.spellIDs[buff.spellID] = true
        auras.names[buff.name] = true
        if (buff.duration or 0) >= LASTING then
            auras.lasting[buff.spellID] = true
        end
    end
    return auras
end

-- Whether an item's buff is on you: true, false, or nil when it can't be told (an untracked item, a flask
-- whose use spell the game hasn't loaded yet, or a stone while you hold no weapon). For a weapon item, any
-- oil, stone or poison counts: the game tells which enchant is on, not which item it came from. spellID: the
-- item's use spell, for kind "spell".
function Buffs.active(kind, spellID, auras)
    if kind == "wellfed" then
        return auras.names[L.WELL_FED] == true
    end
    if kind == "weapon" then
        return auras.weapons
    end
    if kind == "spell" and spellID then
        return auras.spellIDs[spellID] == true
    end
    return nil
end
