# ADR-0002: Lists are keyed by class and talent tree, account-wide

- **Status:** Accepted; how a tree is found: [ADR-0004](./0004-talent-trees-are-columns.md)
- **Date:** 2026-12-13
- **Deciders:** @itsDaiton

## Context

The first proposal had one list per account, with per-character lists planned for v0.2. Consumables
depend on spec more than on character: a Fury warrior and a Protection warrior want different flasks and
potions. WoW Forever has dual spec (from level 40) through the game's talent groups. Its talents are
trees, as in Classic, so there is no retail `specID`.

Changing the shape of the saved data after release means a migration for every installed user, so the
shape is decided before v0.1.

## Decision

1. **A spec is the primary talent tree**: the tree with the most points. Below level 10, or when two
   trees tie, the active list is the class's "General" list. A talent group (dual-spec slot 1 or 2) is not
   a spec, because a respec inside the same group would keep the old list.
2. **Lists are account-wide and keyed `CLASS:Tree`** (for example `WARRIOR:Fury`). All characters of a
   class share the list for a tree. Future presets (v0.4) use the same keys.
3. **A per-character override only chooses the active list** (`overrides["Name-Realm"] = "WARRIOR:Prot"`),
   set with `/ccheck spec <tree>` and cleared with `/ccheck spec auto`. It never changes a list's contents.
4. **A character can keep its own lists** (`characters["Name-Realm"]`), all of them or none, as a copy with the same
   keys (#41). `lists` stays the shared default, and turning it off keeps the copy.

The saved table:

```lua
ConsumablesCheckDB = {
  version = 6,                                     -- 2 minimap, 3 panel, 4 rows, 5 lasting, 6 characters
  enabled = true,
  lists = {
    ["WARRIOR:Fury"] = {                           -- rows; any item of a row counts (#76)
      { items = { 13446 }, want = 10 },
      { items = { 20452, 250070 }, want = 12 },    -- a slot: either Strength food
    },
  },
  overrides = { ["Name-Realm"] = "WARRIOR:Prot" }, -- manual spec choice
  minimap = { angle = 225, hidden = false },       -- the minimap button, account-wide (#63)
  panel = { point = "TOPLEFT", relativePoint = "BOTTOMLEFT", x = 812, y = 640 },
                                                   -- where the panel was dragged; nil = docked (#32)
  lasting = { [8410] = true },                     -- items seen to leave a lasting buff (#108)
  characters = { ["Name-Realm"] = { separate = true, lists = {} } }, -- a character's own lists (#41)
}
```

## Consequences

- The addon switches lists on a dual-spec swap and on a respec, with no setup.
- Spec detection depends on Forever's talent API. Milestone 2 (an in-game probe) confirms which
  functions and events exist before `Spec.lua` is written.
- Code that reads or changes a list gets it from `Lists.of`, never from `lists` directly.
