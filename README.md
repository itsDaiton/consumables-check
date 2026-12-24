<div align="center">
  <img src="media/icon-144.png" alt="Consumables Check logo: a pixel-art red potion with a green tick" width="144" height="144">
  <h1>Consumables Check</h1>
  <p><strong>Never show up to a raid without your flask again.</strong></p>
  <p>A consumables checklist for WoW Forever that sits next to your character sheet and follows your talent spec.</p>
  <a href="https://github.com/itsDaiton/consumables-check/releases/latest"><img alt="Latest release" src="https://img.shields.io/github/v/release/itsDaiton/consumables-check"></a>
  <a href="https://github.com/itsDaiton/consumables-check/actions/workflows/ci.yml"><img alt="CI" src="https://img.shields.io/github/actions/workflow/status/itsDaiton/consumables-check/ci.yml?branch=main&label=CI"></a>
  <img alt="WoW Forever 1.60" src="https://img.shields.io/badge/WoW%20Forever-1.60-C69B6D">
  <a href="LICENSE"><img alt="License: MIT" src="https://img.shields.io/github/license/itsDaiton/consumables-check"></a>
</div>

Press **C** and you know what to farm, what to buy and what to drink before the pull:

```text
Consumables Check
Fury                       2 consumables missing

Flask of the Titans        buff missing      0/2
Elixir of the Mongoose                       1/3
Mighty Rage Potion                         10/10
Smoked Desert Dumplings    buff missing    12/12
```

Swap from Fury to Protection and the list swaps with you.

## Why you'll like it

- **It follows your spec.** Every talent tree has its own list. Dual spec or respec, the right one shows up by
  itself. Checking your off-spec takes two clicks.
- **It fills itself.** Pick a preset and it adds your spec's usual raid consumables, in a best or a budget version.
- **It knows what counts.** Foods with the same buff share a row, and so do an elixir and its cheaper stand-in.
- **It helps you shop.** It opens next to the auction house too, says how many to buy, and searches for an item when
  you Shift-click its row.
- **It looks in your bank.** Short on something? The row says how many you could fetch.
- **It checks your buffs too.** A flask in your bags doesn't help if you forgot to drink it, and neither
  does a sharpening stone that isn't on your weapon.
- **You can share it.** Copy a list as a short text and send it to a guildmate, who pastes it in.
- **You edit it with the mouse.** Drag items in from your bags, change the counts, remove what you don't need.
- **It stays out of the way.** It opens and closes with your character sheet and the auction house. No pop-ups, no sounds.

## Get started

1. Install it from [CurseForge](https://www.curseforge.com/wow/addons/consumables-check), or unzip the
   [latest release](https://github.com/itsDaiton/consumables-check/releases/latest) into
   `World of Warcraft\_forever_\Interface\AddOns\`.
2. In game, press **C** and pick a **Preset** to fill the list for your spec.

Everything else it can do is in the [feature guide](docs/features.md).

## Run it and contribute

You need Git and [Podman](https://podman.io/). This runs the format check, the linter and the tests:

```powershell
git clone https://github.com/itsDaiton/consumables-check
cd consumables-check
./scripts/check.ps1
```

Bug reports, ideas and pull requests are welcome: open an
[issue](https://github.com/itsDaiton/consumables-check/issues), or read the
[development guide](docs/development.md) to try your changes in game. For a Lua error, paste what
[BugSack](https://www.curseforge.com/wow/addons/bugsack) shows.

## Learn more

| | |
| --- | --- |
| [Features](docs/features.md) | Everything the addon does, and every command |
| [Philosophy](docs/philosophy.md) | What it is for, and what it will never do |
| [Architecture](docs/architecture.md) | How the code fits together, and how WoW Forever behaves |
| [Development](docs/development.md) | Setup, testing in game, pull requests and releases |

## License

[MIT](LICENSE)
