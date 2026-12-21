# ADR-0005: Presets are hand-kept data in the addon

- **Status:** Accepted
- **Date:** 2026-12-21
- **Deciders:** @itsDaiton

## Context

CC-37 offers each spec a ready-made list of raid consumables. The list has to come from somewhere. The
ticket named two options: a weekly GitHub Action that scrapes guide sites into a generated `Presets.lua`,
or reading another addon's data as an optional dependency.

Scraping guide sites may break their terms, and it breaks whenever a page changes. A dependency breaks
[ADR-0001](./0001-no-libraries-in-v0-1.md). WoW Forever also has its own rules (one elixir per stat, only
one 2% crit counts, flasks last 2 hours), so Classic lists don't fit.

## Decision

1. **Presets are data in `ConsumablesCheck/Presets.lua`, kept by hand.** They come from reading five WoW
   Forever guide sites: Warcraft Tavern, wowforever.be, hardcorehelper, raiddex and wowtbc.gg. A change is a
   reviewed PR, like any other code.
2. **One preset per talent tree**, keyed `CLASS:Tree` like the lists. Each entry is a slot:
   `{ best = itemID, budget = itemID, want = n }`. Counts cover a 3-hour raid night, without a wipe reserve.
3. **Two tiers.** `/ccheck preset` adds the best items; `/ccheck preset budget` swaps in each slot's cheaper
   item and leaves the flask out.
4. **Merge only, on request.** A preset only adds rows for slots the list doesn't cover yet, with either
   tier's item or another item of the slot's group. It never changes a count. Nothing is added without the
   command; an empty list's hint names it.
5. **What a preset leaves out:** items that share a potion's count, zone-only items (the Natural flasks,
   Onyxia protection potions), carry-one buffs such as the Blasted Lands ones, and side items like extra
   food. Where the sites split, the majority wins: Protection Paladin follows the Stamina build and
   Retribution the spell-power build. Feral gets the items bears and cats share plus the bear items.

## Consequences

- No network job, no scraping, and no library. Presets age with the game, so a patch that changes
  consumables needs a PR.
- Four item IDs came from one site only (Elixir of Brute Force, Dirge's Kickin' Chimaerok Chops, Poached
  Sunscale Salmon, Brilliant Mana Oil); the in-game checklist checks that they show the right item.
