-- Items that fill the same slot, so a list row can accept any of them (CC-76). Pure Lua data.
-- Foods in one group give the same Well Fed buff; elixirs, oils and runes in one group are a best item and
-- its cheaper stand-in. Only one elixir per stat counts on WoW Forever, and only one 2% crit.
-- Item IDs come from item links on WoW Forever guide sites (the "Raid consumables by spec" research).
local _, ns = ...

local Slots = {}
ns.Slots = Slots

Slots.GROUPS = {
    -- Smoked Desert Dumplings, Bear Bruscitti, Steaming Stag Steak
    { name = "Strength food", items = { 20452, 250070, 250071 } },
    { name = "Agility food", items = { 250069, 250072 } }, -- Flank au Poivre, Swiftstrike Steak
    { name = "Spell damage food", items = { 13935, 13933 } }, -- Baked Salmon, Lobster Stew
    -- Dirge's Kickin' Chimaerok Chops, Savory Turtle Stew, Clam Linguine
    { name = "Stamina food", items = { 21023, 250068, 250081 } },
    { name = "Strength elixir", items = { 12451, 9206 } }, -- Juju Power, Elixir of Greater Strength
    -- Juju Might, Winterfall Firewater, Distilled Firewater
    { name = "Attack power elixir", items = { 12460, 12820, 246948 } },
    { name = "Agility elixir", items = { 13452, 9187 } }, -- Elixir of the Mongoose, Elixir of Greater Agility
    { name = "Health and armor elixir", items = { 250329, 250335 } }, -- Elixir of the Phalanx, Greater Fortitude
    { name = "Crit elixir", items = { 250337, 250338, 250348 } }, -- Elixir of the Owl, Sages, Whale
    { name = "Caster oil", items = { 20749, 20750 } }, -- Brilliant Wizard Oil, Wizard Oil
    { name = "Healer oil", items = { 20748, 20747 } }, -- Brilliant Mana Oil, Lesser Mana Oil
    { name = "Rune", items = { 12662, 20520 } }, -- Demonic Rune, Dark Rune
}

-- itemID -> its group's item list, built once from GROUPS.
local byItem = {}
for _, group in ipairs(Slots.GROUPS) do
    for _, itemID in ipairs(group.items) do
        byItem[itemID] = group.items
    end
end

-- The items that fill the same slot as itemID, or nil when it fills a slot alone.
function Slots.groupOf(itemID)
    return byItem[itemID]
end
