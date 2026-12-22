# Development

## Setup

You need Git, [Podman](https://podman.io/) and the WoW Forever client. In VS Code, install the recommended
extensions: a Lua language server, the WoW API and StyLua.

```powershell
git clone https://github.com/itsDaiton/consumables-check
cd consumables-check
./scripts/check.ps1
```

`check.ps1` builds a container with Lua 5.1 and the tools, then runs the format check, luacheck and the tests.
`./scripts/check.ps1 -Fix` formats the files first. If the tools are installed on your machine, run
`bash scripts/check.sh` instead.

## Try it in game

Link the addon folder into the game, from an elevated PowerShell or with Developer Mode on:

```powershell
New-Item -ItemType SymbolicLink -Path "<WoW>\_forever_\Interface\AddOns\ConsumablesCheck" -Target "$PWD\ConsumablesCheck"
```

Type `/reload` after each change. Install [BugSack](https://www.curseforge.com/wow/addons/bugsack) to see Lua errors.

## Tests

Tests are in `spec/` and run with busted, outside the game. The logic files are tested directly. For `Core.lua` and
the drawing code, the tests replace the few game functions they use with fakes.

A fake only proves what we believe about the game, so try anything the player can see in the client as well.

## Common changes

- **A preset:** edit the spec's entry in `Presets.lua`. Each line is one slot with its best item, an optional budget
  item and a count.
- **Items that share a row:** add them to a group in `Slots.lua`.
- **A text:** change it in `Locale.lua`.
- **A new file:** list it in the TOC, or the game won't load it.

## Pull requests

Work on a branch and open a pull request against `main`. Its title becomes the changelog line and starts with `feat:`
for something new or `fix:` for everything else. Say what you checked in game. The code conventions are in
[AGENTS.md](../AGENTS.md).

## Releases

Merged changes collect in a release pull request with the next version and the changelog. Merging it tags the
version, builds the zip, and uploads it to GitHub and CurseForge.
