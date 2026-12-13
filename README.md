<img src="media/logo-400.png" alt="Consumables Check logo: a pixel-art red potion with a green tick" width="128" align="right">

# Consumables Check

A WoW Forever addon. Open the character sheet and a checklist next to it shows the consumables you want
for your current talent spec, how many you carry, and what's missing. Switch spec and the list switches
with you.

Status: early development. Releases so far only set the addon up; the checklist comes next. Get it from
[GitHub releases](https://github.com/itsDaiton/consumables-check/releases) or CurseForge. See
[docs/proposal.md](./docs/proposal.md) for the plan.

## Usage (planned for v0.1)

| Command | What it does |
| --- | --- |
| `/cc` | Turn the panel on or off |
| `/cc add <item> <count>` | Add an item to the active list; shift-click the item or give its ID |
| `/cc remove <item>` | Remove an item from the active list |
| `/cc spec <tree>` | Use another tree's list on this character; `/cc spec auto` goes back to detection |

`/consumablescheck` works wherever `/cc` does.

## Development

You need Git, [Podman](https://podman.io/), and the WoW Forever client. In VS Code, install the
recommended extensions (LuaLS, Ketho's WoW API, StyLua).

```powershell
git clone https://github.com/itsDaiton/consumables-check
cd consumables-check
./scripts/check.ps1
```

`check.ps1` builds a container with Lua 5.1 and the pinned tools, then runs the format check, luacheck
and busted.

To run the addon, link the addon folder into the game (from an elevated PowerShell, or with Developer Mode
on):

```powershell
New-Item -ItemType SymbolicLink -Path "<WoW>\_forever_\Interface\AddOns\ConsumablesCheck" -Target "$PWD\ConsumablesCheck"
```

Then `/reload` in game after each change. Install BugSack and BugGrabber to see Lua errors.

Agents and contributors: read [AGENTS.md](./AGENTS.md).

## License

[MIT](./LICENSE)
