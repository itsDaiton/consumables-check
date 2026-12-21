# AGENTS.md

Consumables Check is a WoW Forever addon: a consumables checklist next to the character sheet that
switches lists with the player's talent spec. What and why: [docs/proposal.md](./docs/proposal.md).
Decisions: [docs/adr/](./docs/adr/).

**Roles.** Agents write the code. The developer reviews every PR and is learning Lua and the WoW API
through those reviews, so every PR explains the Lua and WoW concepts it uses (see Pull requests).
Only the developer can run the game: anything that needs the client (probes, the in-game checklist,
screenshots) is a step you hand to them, with the exact commands to type.

## Commands

Local checks run in a Podman container that holds Lua 5.1, LuaRocks, the dev rockspec's tools and StyLua:

```powershell
./scripts/check.ps1          # format check, lint, tests (builds the image on first run)
./scripts/check.ps1 -Fix     # same, but StyLua rewrites the files first
```

Inside the container or in CI, `scripts/check.sh` runs `stylua --check .`, `luacheck .` and `busted`.
Run the checks after every change; zero luacheck warnings are tolerated. Don't add `-- luacheck: ignore`
unless unavoidable, and say why in the same line.

The dev tools are pinned in `consumables-check-dev-1.rockspec` (`test_dependencies`). Dependabot can't
update them; bump them by hand.

## WoW Forever facts

- WoW Forever is game type `camelot` in the **Mainline** (retail) family: use the retail API
  (`C_Container`, `C_Item`, `C_AddOns`, mixins), not Classic functions. Lua is 5.1.
- The TOC is `ConsumablesCheck/ConsumablesCheck.toc`, with `## Interface: 16001` and
  `## AllowLoadGameType: camelot`. One TOC only; never add `_Mainline` or `_Classic` variants.
- Talents: each class has **one** trait tree, and the three classic trees are its columns, told apart
  by the nodes' `posX` ([ADR-0004](./docs/adr/0004-talent-trees-are-columns.md)). The game never names
  a tree. Dual spec uses talent groups 1 and 2.
- **Verified in game** (build 71542): what [docs/forever-api.md](./docs/forever-api.md) lists as
  *called* or *checked through the addon*: SavedVariables after `/reload` and restart, the `C_Traits`
  talent read, the dual-spec events (the open panel redraws on `ACTIVE_COMBAT_CONFIG_CHANGED`), the
  item, buff and character-sheet calls, `UnitName`, dragging the panel, the `BackdropTemplate` and
  `UIPanelCloseButton` templates, and the minimap button's calls and the addon compartment. Anything else
  is unverified: use it only in `Core.lua`, guard it with a nil check, and name it in the PR so the
  developer can check it in game.
- `WOW_PROJECT_ID` is 18, not `WOW_PROJECT_MAINLINE`. Item names arrive late: request them and redraw on
  `ITEM_DATA_LOAD_RESULT`.

## Code layout

| File | Responsibility |
| --- | --- |
| `Locale.lua` | The `L` table with every player-visible string |
| `Core.lua` | Events, initialization, saved variables; the only file that reads game data |
| `Inventory.lua` | Item counts and checklist state; pure Lua |
| `Slots.lua` | Groups of items that fill the same slot; pure Lua data |
| `Presets.lua` | Each spec's ready-made list ([ADR-0005](./docs/adr/0005-presets-are-hand-kept-data.md)) and adding one; pure Lua |
| `Buffs.lua` | Which consumables leave a buff and whether it's on; pure Lua |
| `Spec.lua` | Resolves the active list key from talent points and the manual override; pure Lua |
| `UI.lua` | Panel and rows |
| `MinimapButton.lua` | The minimap button: position math (pure) and the button |
| `Commands.lua` | Slash command parsing |

Files that don't exist yet arrive with their milestone. The saved table's shape is in
[ADR-0002](./docs/adr/0002-lists-keyed-by-class-and-talent-tree.md).

- Every file in `ConsumablesCheck/` starts with `local addonName, ns = ...` and shares state through
  `ns`. Globals are only the ones the game requires: `ConsumablesCheckDB`, the `SLASH_` names, and
  `ConsumablesCheck_OnAddonCompartmentClick`, which the TOC's `AddonCompartmentFunc` names.
- **All WoW API calls live in `Core.lua`**, except the frame API (`CreateFrame` and widget methods), which
  `UI.lua` and `MinimapButton.lua` use to draw. Logic files (`Inventory.lua`, `Slots.lua`, `Presets.lua`, `Buffs.lua`, `Spec.lua`) are pure Lua and
  take what they need as arguments, for example a function that counts an item. That keeps them
  testable with busted without stubbing WoW.
- Every string the player sees comes from `ns.L` in `Locale.lua`. English only for now.
- Player-facing descriptions (README, the CurseForge page) describe the addon as it is: what it does
  and how to use it. No status, testing or "tested on" notes; those belong in issues and docs/.
- No runtime libraries ([ADR-0001](./docs/adr/0001-no-libraries-in-v0-1.md)).
- Saved data has a `version` field. A change to its shape needs a migration in `Core.lua` and a test.
- A new `.lua` file must be listed in the TOC, in load order; `spec/toc_spec.lua` fails otherwise.

## Tests

busted, in `spec/<name>_spec.lua`. Load addon files with `spec/helpers/addon.lua`, which passes the
`addonName, ns` varargs the game would. Test the logic files directly; for `Core.lua`, fake only the
few globals it touches and restore them after each test. Follow `.claude/skills/tdd/SKILL.md`.

## Git

- Never commit to `main`. One logical change per branch, then a PR against `main`.
- Branch: `type/<slug>`, or `type/cc-<n>-<slug>` for a ticket.
- **Only `feat` and `fix` (and `feat!`/`fix!`).** release-please ignores every other type, so the work
  would merge and never release. `feat` is a new feature or capability, even before the player can see
  it (new logic, a module, a command, panel work); it raises the minor version. `fix` is for bugs,
  tooling, CI, docs and refactors; it raises the patch version. `!` is a breaking change, such as saved
  data that can't be migrated.
- No scope: there is one package.
- Squash-merge is the only merge method, so **the PR title is the commit release-please parses**:
  `feat: CC-<n> summary`, or `fix: summary` for ad-hoc work. Under 72 characters, and no `<` or `>`.
  The PR Title workflow checks it.
- Never merge the release-please PR, and never enable auto-merge on it. Merging it publishes to
  CurseForge; the developer merges it after the [in-game checklist](./docs/in-game-checklist.md).

## Tickets

A GitHub issue is ticket `CC-<issue-number>`. Fill the skeleton in `.github/ISSUE_TEMPLATE.md`. The
issue title is the PR title. `Closes #<n>` in the PR body closes it. Milestones on GitHub match the
milestones in the proposal.

## Pull requests

Use the `pr` skill's template: Summary, Evidence, Merge Danger, **Lua and WoW concepts**, and In game.

In "Lua and WoW concepts", list each concept a Lua beginner would stop at, such as varargs `...`, metatables, closures, `ns`, an
event, a frame script, SavedVariables timing. Skip what earlier PRs already explained, unless this PR
uses it differently. For each, say what it is, why this change needs it, and where to read more
(warcraft.wiki.gg or the Lua 5.1 manual). If the PR needs the developer to check something in game, fill
"In game" with the exact steps; otherwise drop it.
