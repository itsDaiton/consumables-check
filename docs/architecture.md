# Architecture

How the addon is put together, and how WoW Forever behaves where the addon depends on it.

## The pieces

Everything the game loads is in `ConsumablesCheck/`. One file talks to the game, a few files draw, and the rest is
plain Lua that can be tested without the game.

```mermaid
flowchart LR
  game([WoW Forever]) -->|events, item counts,<br/>talents, buffs| core[Core.lua]
  core --> logic["Logic<br/>Spec · Lists · Inventory<br/>Slots · Presets · Buffs · Commands<br/>Share"]
  logic --> core
  core -->|a model of the panel| ui["Drawing<br/>UI · ShareWindow<br/>MinimapButton · Settings"]
  ui -->|clicks and drops| core
  core <--> saved[(ConsumablesCheckDB)]
```

| File | Responsibility |
| --- | --- |
| `Core.lua` | Events, saved data, and every call to the game's API |
| `Spec.lua` | Which list is active for a character |
| `Lists.lua` | Whose lists a character uses: the shared ones or its own |
| `Inventory.lua` | The rows of a list, and how they compare to what you carry |
| `Slots.lua` | Which items fill the same slot |
| `Presets.lua` | The ready-made list for each spec |
| `Buffs.lua` | Which items leave a buff or go on a weapon, and whether it's on |
| `Commands.lua` | What `/ccheck` and dropped items do |
| `Share.lua` | Writing a list as text, and reading one |
| `UI.lua` | The panel: a pure function that builds a model, and the code that draws it |
| `ShareWindow.lua` | The window to copy a list from or paste one into |
| `MinimapButton.lua` | The button on the minimap |
| `Settings.lua` | The page in the game's options |
| `Locale.lua` | Every text the player sees |

The files share one table, `ns`, which the game passes to each of them. The TOC lists them in load order.

## A redraw

1. An event arrives: the sheet opened, the bags, buffs or weapons changed, talents changed, or an item finished loading.
2. `Core.lua` reads the talents, and `Spec.lua` turns them into the active list's key. `Lists.lua` says
   whether that key is looked up in the shared lists or the character's own.
3. `Inventory.lua` compares that list with your bags.
4. `UI.model` turns the result into texts and flags, and `UI.render` draws them.

Nothing is drawn while the character sheet is closed.

## Saved data

One account-wide table, `ConsumablesCheckDB`:

```lua
ConsumablesCheckDB = {
  version = 6,
  enabled = true,                                  -- the panel, on or off
  lists = {
    ["WARRIOR:Fury"] = {                           -- class and talent tree
      { items = { 13446 }, want = 10 },
      { items = { 20452, 250070 }, want = 12 },    -- either item counts
    },
  },
  overrides = { ["Name-Realm"] = "WARRIOR:Protection" }, -- set with /ccheck spec
  minimap = { angle = 225, hidden = false },
  panel = { point = "TOPLEFT", relativePoint = "BOTTOMLEFT", x = 812, y = 640 }, -- nil when docked
  lasting = { [8410] = true },                     -- items seen to leave a lasting buff
  characters = {                                   -- characters that have had their own lists
    ["Name-Realm"] = { separate = true, lists = {} }, -- lists as above; separate = false goes back to the shared ones
  },
}
```

`version` says which shape the table has. `ns.InitDB` brings an older table up to date when the addon loads.

## How WoW Forever behaves

Forever uses the retail API (`C_Item`, `C_Traits`, `C_UnitAuras`) and Lua 5.1, with a few surprises.

**Talents.** Each class has one trait tree that holds all three classic trees as columns, side by side. The game
never names them. `Spec.lua` groups the talents by their horizontal position (`posX`), cuts them at the two
widest gaps, and names the three columns from its own table.

**Dual spec.** A swap fires several events. The new talents can only be read from the last one,
`ACTIVE_COMBAT_CONFIG_CHANGED`.

**Clipboard.** Addons can't reach it, so sharing goes through a text box where the player presses Ctrl+C or Ctrl+V.

**Item data arrives late.** An item's name and use spell are missing until the game has loaded the item. The addon
asks for it and redraws on `ITEM_DATA_LOAD_RESULT`. That event also fires for items other addons ask for, sometimes
at once, so the addon only reacts to items it asked for itself.

**Buffs.** An elixir's or flask's buff has the same spell ID as the item's use spell. Well Fed is matched by name.
Juju Power and Juju Might work like elixirs, but the game files them as quest items, so `Buffs.lua` names them.
For any other item on the list, `Core.lua` compares the use spell with your buffs each time it draws the panel. When
one matches and lasts ten minutes or more, the item is saved in `lasting` and tracked from then on. The game only says
how long a buff lasts once it's on you.

**Hidden buffs.** The game hides buffs from addons in combat, in a boss encounter and in a PvP match, and reading one
then is an error. An encounter can go on while you're out of combat, for example when you're dead, so `Core.lua` also
asks `C_Secrets.ShouldAurasBeSecret`. The last reading stands until `PLAYER_REGEN_ENABLED` or
`ADDON_RESTRICTION_STATE_CHANGED`.

**Weapons.** A stone, oil or poison goes on the weapon, not on you. `C_PaperDollInfo.GetTemporaryEnchantmentInfo` says
which enchant a hand has, but not which item it came from, so any of them counts. The game files these items as
"Other" consumables, so `Buffs.lua` lists them. `WEAPON_ENCHANT_CHANGED` fires when one is applied. Weapons are read
together with the buffs.

**Bags.** `BAG_UPDATE_DELAYED` fires once per batch of changes, `BAG_UPDATE` many times.

**Bank.** `C_Item.GetItemCount(itemID, true)` counts the bags and the bank together, so `Core.lua` takes the bags off.
Bank items never count as carried.
