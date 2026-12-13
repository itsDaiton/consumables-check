# Consumables Check: project proposal

A consumables checklist for WoW Forever. It sits next to the character sheet and switches lists when you
change talent spec.

## Summary

Open the character sheet (C) and a panel next to it shows the consumables you want for your current spec,
how many you carry, and which are missing. When you switch dual spec, or respec into another tree, the
list switches with you. `/cc` turns the panel on and off.

## Motivation

- **Primary goal:** learn Lua and the WoW addon API. An agent writes the code; the developer reviews every
  pull request, and each PR explains the Lua and WoW concepts it uses.
- **Secondary goal:** a tool used before raids and shared with the guild through CurseForge.

Similar addons exist: Forever Consumables, Raid Prep Check, xeR's Forever Raid Prep, Class Consumable
Reminder, Conzooms, Gorloc Consumables, prepped. Consumables Check stands apart by switching the list with
your spec automatically. It stays small and readable.

## Scope

### MVP (v0.1)

- Panel to the right of the character sheet, shown only while the sheet is open
- Header: active list and how it was chosen, for example "Warrior · Fury (auto)" or "(manual)"
- Rows: icon, name, `have/want`, green or red
- Empty list: a one-line hint, `/cc add [item] count`
- Bag scan that updates when the bags change
- Spec detection: the talent tree with the most points; a "General" list below level 10 or on a tie
- Lists switch on a dual-spec swap or a respec
- `/cc` (alias `/consumablescheck`) turns the panel on or off
- `/cc add <item link or ID> <count>` and `/cc remove <item>` edit the active list
- `/cc spec <tree>` sets a manual spec for this character; `/cc spec auto` clears it
- Lists, overrides and on/off state saved between sessions

### Later

| Version | Features |
| --- | --- |
| v0.2 | `/cc list`, "all stocked" indicator |
| v0.3 | Draggable panel, settings window, drag-and-drop to add items, list picker |
| v0.4 | Presets per spec from versioned data (weekly BiS-consumables job, or Gorloc Consumables' API), export and import as a string |
| Maybe | Bank counts, per-character list contents, missing-buff reminder, shopping list, more languages |

### Non-goals

- Using items automatically
- Combat decision support
- Support for Retail or Classic Era clients

## Design

| File | Responsibility |
| --- | --- |
| `Locale.lua` | The `L` table with every string the addon shows (English only) |
| `Core.lua` | Events, initialization, saved variables; the only file that calls the WoW API |
| `Inventory.lua` | Item counts and checklist state; pure Lua, gets its counting function injected |
| `Spec.lua` | Resolves the active list key from talent points and the manual override; pure Lua |
| `UI.lua` | Panel and rows |
| `Commands.lua` | Slash command parsing |

Files share state through the addon namespace table (`local addonName, ns = ...`), never through globals.
Logic files take their WoW inputs as arguments, so busted tests run them without WoW stubs.

No libraries in v0.1 ([ADR-0001](./adr/0001-no-libraries-in-v0-1.md)).

### Saved data

Lists belong to a class and talent tree, account-wide, so all your Fury warriors share one list
([ADR-0002](./adr/0002-lists-keyed-by-class-and-talent-tree.md)). A character override only chooses which
list is active.

```lua
ConsumablesCheckDB = {
  version = 1,                                     -- for future migrations
  enabled = true,
  lists = {
    ["WARRIOR:Fury"] = { [13446] = 10 },           -- itemID -> wanted count
  },
  overrides = { ["Name-Realm"] = "WARRIOR:Prot" }, -- manual spec choice
}
```

## Repository

```text
consumables-check/
├── ConsumablesCheck/           # the addon folder the game loads
│   ├── ConsumablesCheck.toc
│   └── *.lua
├── spec/                       # busted tests
├── docs/                       # proposal, ADRs, in-game checklist
├── scripts/                    # local check scripts (Podman)
├── .claude/skills/             # agent skills, pinned in skills-lock.json
├── .github/                    # workflows, Dependabot, templates
├── consumables-check-dev-1.rockspec
├── Containerfile
├── .pkgmeta
├── AGENTS.md
└── README.md
```

## Tooling and workflow

- **Lua 5.1**, one TOC: `## Interface: 16001`, `## AllowLoadGameType: camelot`
- **Format:** StyLua. **Lint:** luacheck. **Editor:** LuaLS with Ketho's WoW API annotations.
- **Tests:** busted. Tools are pinned in a dev rockspec that CI and the local container both use.
- **Local checks:** a Podman container runs format, lint and tests (`scripts/check.ps1`).
- **CI:** GitHub Actions runs lint, tests and the PR-title check on every pull request.
- **Git:** `main` is protected; squash-merge only; `feat` and `fix` commits only; the PR title is the
  squash commit.
- **Releases:** release-please opens a release PR; the developer merges it by hand after the in-game
  checklist; the same workflow runs the BigWigs packager, which uploads to GitHub releases and CurseForge
  ([ADR-0003](./adr/0003-release-flow.md)).
- **Dependabot:** GitHub Actions only.
- **Local development:** link `ConsumablesCheck/` into `_forever_/Interface/AddOns/`, `/reload`, read
  errors in BugSack.

## Milestones

| # | Milestone | Done when |
| --- | --- | --- |
| 1 | Repository setup | CI passes; the empty addon loads in game |
| 2 | In-game API probe | The developer has run the `/dump` script; the results are written down |
| 3 | Inventory and spec logic | Tests cover counting, status and spec resolution |
| 4 | Panel | The checklist shows next to the character sheet |
| 5 | Commands, persistence, spec switching | Lists survive a relog and a dual-spec swap |
| 6 | First release | CurseForge project exists, `CF_API_KEY` is set, `v0.1.0` is published |

Milestone 2 comes before 3 because the spec logic depends on which talent APIs and events Forever has.

## Risks

| Risk | Mitigation |
| --- | --- |
| A patch changes the API | All WoW calls live in `Core.lua`; re-run the probe after patches |
| Spec detection guesses wrong | Manual `/cc spec` override per character |
| Forever's talent API differs from what we expect | Milestone 2 checks it before any spec code is written |
| Anchoring to the character sheet clashes with UI addons | Draggable mode (v0.3) |
| Tests pass with fakes but the game behaves differently | [In-game checklist](./in-game-checklist.md) before each release |
| Scope grows | Nothing from "Later" before v0.1.0 ships |

## Decided

- **Name:** Consumables Check, slash `/cc` plus `/consumablescheck`, tickets `CC-<n>`
- **Repository:** public, MIT
- **Distribution:** GitHub releases and CurseForge, uploaded from the pipeline
- **Versions:** plain `0.x.y` tags, full releases on CurseForge
