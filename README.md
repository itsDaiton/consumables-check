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

## Install

**CurseForge app:** open the [project page](https://www.curseforge.com/wow/addons/consumables-check) and
click **Install**. Updates then arrive through the app.

**Manual:**

1. Download `ConsumablesCheck-<version>.zip` from the
   [latest release](https://github.com/itsDaiton/consumables-check/releases/latest). Not "Source code".
2. Extract it into `World of Warcraft\_forever_\Interface\AddOns\`, so you end up with
   `...\_forever_\Interface\AddOns\ConsumablesCheck\ConsumablesCheck.toc`.
3. Start the game. On the character screen, open **AddOns** and check that Consumables Check is enabled.

## Usage

Press **C**. The checklist opens to the right of your character sheet: each item with how many you carry
and how many you want, red while you're short and green once you have enough. The top right says
**All stocked** in green when you have everything, or how many items are missing in red. Flasks, elixirs
and food whose buff isn't on you get a red **no buff** tag, so you see what to drink or eat before a pull.

| Command | What it does |
| --- | --- |
| `/ccheck preset` | Add your spec's usual raid consumables to an empty or partial list; `/ccheck preset budget` adds the cheaper ones, without a flask |
| `/ccheck add <item> <count>` | Want `<count>` of an item on your current spec's list: shift-click the item into chat, or type its ID |
| `/ccheck remove <item>` | Take an item off the list |
| `/ccheck spec <tree>` | Use another tree's list on this character, for example `/ccheck spec prot`; `/ccheck spec auto` goes back |
| `/ccheck` | Turn the panel off or on |
| `/ccheck list` | Print the active list in chat, missing items first, with clickable item links |
| `/ccheck minimap` | Hide or show the minimap button |
| `/ccheck dock` | Put a moved checklist back next to the character sheet |

`/consumablescheck` works wherever `/ccheck` does.

**Items that fill the same slot:** foods that give the same Well Fed buff, and an elixir or oil with its
cheaper stand-in (Juju Power or Elixir of Greater Strength, for example), share one row. Adding the second
one joins the first one's row; the row counts both and shows the one you carry most of.

**Adding items:** drag an item from your bags onto the checklist. It starts with your spec's usual count for
that item, or 5.

**Editing the list:** click **Edit** at the top of the checklist. Every row then has **-** and **+** to change
how many you want (hold Shift for steps of five) and an **x** to take it off the list. Click **Done** when
you're finished.

**Tooltips:** hover a row to see the item's tooltip. When other items count for the row too, the tooltip
lists them with how many of each you carry.

**Moving the checklist:** drag it by its title to place it anywhere on the screen; it still opens and
closes with the character sheet, and stays where you put it. `/ccheck dock` puts it back next to the sheet.

**Minimap button:** left-click opens the character sheet with the checklist, right-click turns the panel
off or on, and dragging moves the button around the minimap. Its tooltip names the active list. The same
clicks work on the addon's entry in the addon list at the minimap.

**Which list you see:** each talent tree has its own list, shared by all your characters of that class
(Fury warriors share one, Protection warriors another). The tree with the most points picks the list, and
a dual-spec swap switches it. Before you spend points, or when two trees tie, you see the class's General
list. Lists are saved between sessions.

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
