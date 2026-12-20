<div align="center">
  <img src="media/icon-144.png" alt="Consumables Check logo: a pixel-art red potion with a green tick" width="144" height="144">
  <h1>Consumables Check</h1>
  <p>A consumables checklist next to your character sheet that follows your talent spec. For WoW Forever.</p>
  <a href="https://github.com/itsDaiton/consumables-check/releases/latest"><img alt="Latest release" src="https://img.shields.io/github/v/release/itsDaiton/consumables-check"></a>
  <a href="https://github.com/itsDaiton/consumables-check/actions/workflows/ci.yml"><img alt="CI" src="https://img.shields.io/github/actions/workflow/status/itsDaiton/consumables-check/ci.yml?branch=main&label=CI"></a>
  <img alt="WoW Forever 1.60" src="https://img.shields.io/badge/WoW%20Forever-1.60-C69B6D">
  <a href="LICENSE"><img alt="License: MIT" src="https://img.shields.io/github/license/itsDaiton/consumables-check"></a>
</div>

## What it does

Open your character sheet and see, at a glance, which potions, flasks and food you carry for your current
spec, and which are missing. Switch from Fury to Protection and the list switches with you.

> **Status: early development.** Current releases only set the addon up and print a message when it loads.
> The checklist panel and the commands below are being built now.

## Install

**CurseForge app:** coming soon. The project is waiting for CurseForge's review.

**Manual:**

1. Download `ConsumablesCheck-<version>.zip` from the
   [latest release](https://github.com/itsDaiton/consumables-check/releases/latest). Not "Source code".
2. Extract it into `World of Warcraft\_forever_\Interface\AddOns\`, so you end up with
   `...\_forever_\Interface\AddOns\ConsumablesCheck\ConsumablesCheck.toc`.
3. Start the game. On the character screen, open **AddOns** and check that Consumables Check is enabled.

## Usage (planned)

These commands arrive with the first full version:

| Command | What it does |
| --- | --- |
| `/ccheck` | Turn the panel on or off |
| `/ccheck add <item> <count>` | Add an item to your current spec's list: shift-click the item, or give its ID |
| `/ccheck remove <item>` | Remove an item from the list |
| `/ccheck spec <tree>` | Use another tree's list on this character; `/ccheck spec auto` goes back to automatic |

`/consumablescheck` works wherever `/ccheck` does.

## Bugs and ideas

Open an [issue](https://github.com/itsDaiton/consumables-check/issues). For a Lua error, install
[BugSack](https://www.curseforge.com/wow/addons/bugsack) and paste the error it shows.

---

## Development

The plan is in [docs/proposal.md](docs/proposal.md), decisions are in [docs/adr/](docs/adr/), and
conventions for agents and contributors are in [AGENTS.md](AGENTS.md).

You need Git, [Podman](https://podman.io/) and the WoW Forever client. In VS Code, install the
recommended extensions (LuaLS, Ketho's WoW API, StyLua).

```powershell
git clone https://github.com/itsDaiton/consumables-check
cd consumables-check
./scripts/check.ps1
```

`check.ps1` builds a container with Lua 5.1 and the pinned tools, then runs the format check, luacheck and
busted.

To try your changes in game, link the addon folder into the game (from an elevated PowerShell, or with
Developer Mode on), then `/reload` after each change:

```powershell
New-Item -ItemType SymbolicLink -Path "<WoW>\_forever_\Interface\AddOns\ConsumablesCheck" -Target "$PWD\ConsumablesCheck"
```

Releases are automatic: merging the release PR tags a version, and the Package workflow uploads the zip to
GitHub and CurseForge ([ADR-0003](docs/adr/0003-release-flow.md)).

## License

[MIT](LICENSE)
