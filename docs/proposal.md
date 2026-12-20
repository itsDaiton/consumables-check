# Consumables Check

A consumables checklist for WoW Forever. It sits next to the character sheet and changes with your talent
spec.

## The idea

Open your character sheet and see, at a glance, which consumables you carry for your current spec and
which are missing. Switch from Fury to Protection and the list switches with you.

## Why

- **To learn** Lua and the WoW addon API, by reviewing every change.
- **To use** before raids, and to share with the guild.

Other consumables addons exist for Forever. This one stays small, and its list follows your spec
without any setup.

## First playable version

Tracked in [Epic: first playable version](https://github.com/itsDaiton/consumables-check/issues/22).
The 0.1.x releases set up the project and contain no checklist yet.

- A checklist next to the character sheet: each item shows how many you have and how many you want,
  in green or red
- One list per class and spec, picked automatically from your talents, and you can pick a different one
- Add and remove items with a slash command, `/ccheck`
- Your lists are remembered between sessions

## Later

Each group is an epic on GitHub: [list overview](https://github.com/itsDaiton/consumables-check/issues/28),
[panel and settings](https://github.com/itsDaiton/consumables-check/issues/31),
[presets and sharing](https://github.com/itsDaiton/consumables-check/issues/36) and
[ideas](https://github.com/itsDaiton/consumables-check/issues/39).

- A list of everything, and an "all stocked" signal
- A movable panel and a settings window
- Ready-made lists for each spec, kept up to date
- Maybe: bank counts, buff reminders, a shopping list

## Not planned

- Using items for you
- Combat advice
- Retail or Classic Era

## Milestones

The same six milestones are on [GitHub](https://github.com/itsDaiton/consumables-check/milestones).

1. Repository set up, and the empty addon loads in game
2. Check in game which talent and spec functions Forever has
3. The logic for counting items and finding your spec
4. The panel
5. Commands and switching specs
6. First release on CurseForge

How it is built: [AGENTS.md](../AGENTS.md) and the decisions in [adr/](./adr/).
