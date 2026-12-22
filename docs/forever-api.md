# WoW Forever API

What the addon relies on in the WoW Forever client, checked in game with the development probe
(`tools/probe/`) on build **1.60.1 (71542)**, interface 16001.

"Called" means the function was called in game and its result is described below. "Exists" means only
that the name is a function; what it returns is still unverified.

## Saved data

SavedVariables work. The table is written at logout and at `/reload`, and it is back before the
addon's `ADDON_LOADED` fires, both after `/reload` and after a full restart of the client.

## Talents

Every class has **one** trait tree that holds all three classic talent trees. The game doesn't say
which classic tree a talent belongs to: nodes have no subtree, and there is one "specialization" per
class. `C_SpecializationInfo.GetSpecialization()` always returns 1.

The classic trees are **columns** of the trait tree, told apart by the node's `posX`. For the warrior:

| Column | Tree | `posX` values |
| --- | --- | --- |
| 1 (left) | Arms | 1020, 1620, 2220, 2820 |
| 2 | Fury | 5020, 5620, 6220, 6820 |
| 3 (right) | Protection | 9080, 9680, 10280, 10880 |

Inside a column the x positions are 600 apart; between columns the gap is about 2200. How the addon
turns this into a list key is [ADR-0004](./adr/0004-talent-trees-are-columns.md).

Forever adds its own talents, so a tree's talents are not the Classic ones.

Reading the points, all called:

1. `C_ClassTalents.GetActiveConfigID()`: the active talent group's config. It differs per group and
   per character, so never store it.
2. `C_Traits.GetConfigInfo(configID).treeIDs`: one tree.
3. `C_Traits.GetTreeNodes(treeID)`: the node IDs.
4. `C_Traits.GetNodeInfo(configID, nodeID)`: has `posX`, `posY`, `ranksPurchased`, `maxRanks`;
   `subTreeID` is nil.
5. `C_Traits.GetTreeCurrencyInfo(configID, treeID, false)`: points spent and still free
   (`spent`, `quantity`, `maxQuantity`).

`Core.lua` reads the points this way (`readTalentNodes`) and `Spec.trees` turns the columns into
`{ key, name, points }`. The character key for overrides adds `UnitName("player")`, which the probe
didn't call; it's the game's basic unit function.

Talent names, if needed: `C_Traits.GetEntryInfo` → `C_Traits.GetDefinitionInfo` →
`C_Spell.GetSpellName`, all called.

Dual spec: `GetNumSpecGroups()` returns 2 and `C_SpecializationInfo.GetActiveSpecGroup()` returns 1 or 2.

## Events

Every event the probe tried can be registered except `LEARNED_SPELL_IN_TAB`, which throws.

These fired, in this order:

| When | Events (arguments) |
| --- | --- |
| Log in | `PLAYER_TALENT_UPDATE`, `ACTIVE_TALENT_GROUP_CHANGED` (group, 0), `PLAYER_TALENT_UPDATE`, `TRAIT_CONFIG_LIST_UPDATED`, `PLAYER_LOGIN`, `PLAYER_ENTERING_WORLD` (true, false) |
| `/reload` | `PLAYER_TALENT_UPDATE`, `TRAIT_CONFIG_LIST_UPDATED`, `PLAYER_LOGIN`, `PLAYER_ENTERING_WORLD` (false, true) |
| Dual-spec swap, when the cast ends | `PLAYER_TALENT_UPDATE`, `ACTIVE_TALENT_GROUP_CHANGED` (new group, old group), `PLAYER_SPECIALIZATION_CHANGED` ("player"), `ACTIVE_COMBAT_CONFIG_CHANGED` (new config ID) |

- `ACTIVE_TALENT_GROUP_CHANGED` passes the new group, then the old one; at login the old one is 0. It
  doesn't fire on `/reload`.
- `PLAYER_ENTERING_WORLD` passes `isInitialLogin, isReloadingUi`.
- The talent events at login fire before `PLAYER_LOGIN`, so talents should be readable from
  `PLAYER_LOGIN` on. Not verified: the probe read them later, on command.
- Registered but not seen yet: `TRAIT_CONFIG_UPDATED`, `TRAIT_TREE_CHANGED`, `CHARACTER_POINTS_CHANGED`,
  `PLAYER_LEVEL_UP`. Test them in game before the addon depends on one.
- Bags: `BAG_UPDATE` fires many times per change, `BAG_UPDATE_DELAYED` once per batch. Refresh on
  `BAG_UPDATE_DELAYED`.

## Items

Called with item 159 (Refreshing Spring Water):

| Function | Result |
| --- | --- |
| `C_Item.GetItemCount(itemID)`, `C_Item.GetItemCount(itemID, true)` | a number; only 0 has been seen |
| `C_Item.GetItemNameByID(itemID)` | **nothing until the item's data has loaded**, the name after |
| `C_Item.GetItemIconByID(itemID)` | the icon, at once |
| `C_Item.GetItemInfoInstant(itemID)` | ID, type, subtype, equip slot, icon, class ID, subclass ID, at once |
| `C_Container.GetContainerNumSlots(0)` | the backpack's slot count |

Item names arrive later, from the server: call `C_Item.RequestLoadItemDataByID(itemID)` and redraw on
`ITEM_DATA_LOAD_RESULT` or `GET_ITEM_INFO_RECEIVED`. `ITEM_DATA_LOAD_RESULT` also fires for items other addons
ask for, and at once, inside their call, when the item is already loaded (seen in 0.11.0): redraw only for items
the addon asked for itself, or a redraw can cause the next one until the stack overflows. The icon and `GetItemInfoInstant` don't need to
wait.

## Character sheet

- `CharacterFrame` exists: 338 × 424 before it is first opened, 631 × 484 when open.
- `PaperDollFrame` reports 0 × 0 until the sheet is first opened.
- `CharacterFrame:HookScript("OnShow", fn)` works, and `fn` runs each time the sheet opens.

## Client and player

- `GetBuildInfo()` returns "1.60.1", "71542", the build date, 16001.
- `WOW_PROJECT_ID` is **18**, while `WOW_PROJECT_MAINLINE` is 1. Never test for Mainline that way.
- `UnitClass("player")` and `UnitClassBase("player")` return the class token, such as "WARRIOR".
- `GetNormalizedRealmName()` returns the realm name without spaces, so `Name-Realm` works as a key.

## Buffs and item types

Checked in game with one-line probes for #42:

- `C_UnitAuras` exists, with `GetPlayerAuraBySpellID` and `GetBuffDataByIndex("player", i)`; the latter
  returns a table with `name` and `spellId`.
- `C_Item.GetItemSpell(itemID)` returns the use spell's name and ID, and nothing until the item's data
  has loaded (like `GetItemNameByID`). Flask of the Titans (13510): "Flask of the Titans", 17626. Food
  (8952): "Food", 1131, the eating spell, not the buff.
- `C_Item.GetItemInfoInstant` gives class 0, subclass 3 for a flask: the retail numbering (2 elixir,
  3 flask, 5 food and drink). Elixirs and food follow it too: the addon tags both, and leaves potions and
  sharpening stones alone.
- An elixir's buff has the elixir's use spell ID: Elixir of the Mongoose 17538, Elixir of the Phalanx
  1250920, Greater Strength 11405 (from item 9206).
- Well Fed has a Forever-only spell ID (1248422), so food is matched by the buff's name.

## Minimap

- `Minimap` is 198 × 198, the retail size. `GetMinimapShape` is nil (only square-minimap addons define it),
  so the minimap is round.
- `AddonCompartmentFrame` exists: the retail addon compartment, which the TOC's `AddonCompartmentFunc`
  and `IconTexture` fill. The addon's entry shows with its icon, and clicks reach
  `AddonCompartmentFunc` with the mouse button.
- `Minimap:GetParent()` has no name.
- The minimap button works (0.6.0): `ToggleCharacter("PaperDollFrame")`, `GameTooltip`,
  `GetCursorPosition` with `Minimap:GetCenter()` and `GetEffectiveScale()` for dragging, and the textures
  `Interface\Minimap\MiniMap-TrackingBorder`, `UI-Minimap-Background`, `UI-Minimap-ZoomButton-Highlight`
  and `Interface\Icons\INV_Potion_51`.

## Checked through the addon

The in-game checklist passed on 0.5.0. Besides the probe's calls above, that confirms what the addon
itself uses:

- `UnitName("player")`, for the character key.
- `C_Item.RequestLoadItemDataByID(itemID)` and `ITEM_DATA_LOAD_RESULT`: a name shown as `item <id>`
  fills in by itself.
- `C_Item.GetItemCount(itemID)` above 0, and the count changes on `BAG_UPDATE_DELAYED` while the sheet
  is open.
- `C_AddOns.GetAddOnMetadata`, for the version in the loaded message.
- The `BackdropTemplate` frame template (`BackdropTemplateMixin` exists) and the `UIPanelCloseButton`
  button template.
- A respec inside a talent group redraws the open panel. The addon listens to `PLAYER_TALENT_UPDATE` and
  `TRAIT_CONFIG_UPDATED` for that; which of them fires on a respec is still unknown.
- A dual-spec swap with the sheet open switches the panel to the new tree's list when the cast ends
  (0.9.1, CC-80). The redraw that does it runs on `ACTIVE_COMBAT_CONFIG_CHANGED`, the last event of a
  swap. Redrawing on `ACTIVE_TALENT_GROUP_CHANGED` alone wasn't enough: in 0.9.0 the panel kept the old
  list until the sheet was reopened, because at that event the trait API still reads the old group.

Checklist steps 22-28 passed on 0.9.1, which adds:

- Dragging the panel: `SetMovable`, `StartMoving`, `StopMovingOrSizing`, `SetClampedToScreen` and
  `GetPoint`. The place survives `/reload`.
- `C_Item.GetItemInfo(itemID)`: its second result is the item's link, which works when printed to chat
  (tooltip, shift-click).
- `UNIT_AURA` for "player" fires when a buff starts, and the open panel's "no buff" tag goes away.
- `InCombatLockdown()` is true in a fight, so the buffs aren't read. `PLAYER_REGEN_ENABLED` fires when
  combat ends, and a buff cancelled in the fight gets its tag then.

## Exists, not called yet

`C_Container.GetContainerItemInfo`, `GetItemInfoFromHyperlink`, `ChatEdit_InsertLink`, `hooksecurefunc`, `GetNumSpecializations`,
`GetPrimarySpecialization`, `C_SpecializationInfo.GetSpecIDs`, `C_ClassTalents.GetConfigIDsBySpecID`,
`C_Traits.GetSubTreeInfo`.

## Missing

These are nil on Forever: `GetAddOnMetadata` (use `C_AddOns.GetAddOnMetadata`), `GetSpecialization`,
`GetSpecializationInfo` (the globals), `GetTalentTabInfo`, `GetNumTalentTabs`, `GetActiveTalentGroup`.

## Still open

- Other classes: the three-column layout has been checked on the warrior only.
- The bank count.
- Which event fires on a respec inside a talent group (the panel follows; see above).
