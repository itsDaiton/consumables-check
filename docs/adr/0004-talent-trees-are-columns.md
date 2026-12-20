# ADR-0004: The three talent trees are columns of one trait tree

- **Status:** Accepted
- **Date:** 2026-12-20
- **Deciders:** @itsDaiton

## Context

[ADR-0002](./0002-lists-keyed-by-class-and-talent-tree.md) keys lists `CLASS:Tree` and makes the spec
the tree with the most points. It assumed that the game names the trees, as Classic's
`GetTalentTabInfo` did.

The CC-3 probe ([forever-api.md](../forever-api.md)) shows that it doesn't. Forever puts all three
classic trees in one trait tree. Nodes have no subtree, there is one specialization per class, and
`GetTalentTabInfo` is gone. The classic trees are only visible as three columns of nodes, by `posX`:
600 apart inside a column, about 2200 between columns.

## Decision

1. **A classic tree is a column.** `Core.lua` collects every node's `posX` and `ranksPurchased`. Pure
   code in `Spec.lua` sorts the distinct `posX` values and cuts them at the two widest gaps, which gives
   three columns, numbered 1 to 3 from left to right. A column's points are the ranks bought in it.
2. **Keys and names come from the addon, not the game.** `Spec.lua` holds a table from class token to
   its three tree keys in column order, for example `WARRIOR = { "Arms", "Fury", "Protection" }`. The key
   stays the English tree name, so ADR-0002's keys (`WARRIOR:Fury`) don't change. The name the player
   reads comes from `ns.L`.
3. If a class doesn't split into exactly three columns, or its class token isn't in the table, the
   active list is the class's General list, as on a tie.

## Consequences

- No saved-data change: keys stay `CLASS:Tree`.
- Cutting at the widest gaps doesn't depend on exact coordinates, so it survives a layout change that
  keeps three columns.
- The layout is seen on the warrior only. Each other class should be checked in game (`/ccprobe start`)
  before its row in the table counts as verified.
- If Forever reorders a class's columns, its row in the table must change with it.
