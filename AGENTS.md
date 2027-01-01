# AGENTS.md

Consumables Check is a WoW Forever addon: a consumables checklist next to the character sheet that
switches lists with the player's talent spec. What it does:
[docs/features.md](./docs/features.md). Why: [docs/philosophy.md](./docs/philosophy.md). How it fits together:
[docs/architecture.md](./docs/architecture.md). Decisions: [docs/adr/](./docs/adr/).

**Roles.** Agents write the code. The developer reviews every PR and is learning Lua and the WoW API
through those reviews, so every PR explains the Lua and WoW concepts it uses (see Pull requests).
Only the developer can run the game: anything that needs the client (probes, in-game checks,
screenshots) is a step you hand to them, with the exact commands to type.

## Commands

Local checks run in a Podman container that holds Lua 5.1, LuaRocks, the dev rockspec's tools and StyLua:

```powershell
./scripts/check.ps1          # format check, lint, tests (builds the image on first run)
./scripts/check.ps1 -Fix     # same, but StyLua rewrites the files first
```

Where the tools are already installed (inside the container, or a Claude Code cloud session, which has no
Podman or PowerShell), run `bash scripts/check.sh` instead; `--fix` formats first.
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
- **Verified in game:** SavedVariables after `/reload` and restart, the `C_Traits` talent read, the dual-spec
  events (the open panel redraws on `ACTIVE_COMBAT_CONFIG_CHANGED`), the item, buff and character-sheet calls
  `Core.lua` makes, `UnitName`, dragging the panel, the `BackdropTemplate`, `UIPanelCloseButton` and
  `UIPanelButtonTemplate` templates, `WowStyle1DropdownTemplate` with `SetDefaultText` and `SetupMenu` (also called again, to refresh its text), `Settings.OpenToCategory`, `MenuUtil.CreateContextMenu` with titles,
  buttons and radios, the minimap button's calls and the addon compartment, `GameTooltip:SetItemByID`,
  `IsShiftKeyDown`, `GetCursorInfo` with `ClearCursor`, `C_PaperDollInfo.GetTemporaryEnchantmentInfo` for
  either hand, `GetInventoryItemID`, a buff's `duration` from `C_UnitAuras.GetBuffDataByIndex`, `WEAPON_ENCHANT_CHANGED`, `C_Secrets.ShouldAurasBeSecret`, `C_Item.GetItemCount` with the bank, and
  `AuctionHouseFrame` with its `SearchBar`'s `SetSearchText` and `StartSearch`. Anything else is unverified: use it only
  in `Core.lua`, guard it with a nil check, and name it in the PR so the developer can check it in game.
- `WOW_PROJECT_ID` is 18, not `WOW_PROJECT_MAINLINE`. Item names arrive late: request them and redraw on
  `ITEM_DATA_LOAD_RESULT`.

## Code layout

Each file's header comment states its responsibility. The saved table's shape is in
[ADR-0002](./docs/adr/0002-lists-keyed-by-class-and-talent-tree.md).

- Every file in `ConsumablesCheck/` starts with `local _, ns = ...` (`addonName` in place of `_` only when
  the file uses it) and shares state through `ns`. Globals are only the ones the game requires:
  `ConsumablesCheckDB`, the `SLASH_` names, and `ConsumablesCheck_OnAddonCompartmentClick`, which the TOC's
  `AddonCompartmentFunc` names.
- **All WoW API calls live in `Core.lua`**, except the frame API (`CreateFrame` and widget methods), which
  `UI.lua`, `ShareWindow.lua` and `MinimapButton.lua` use to draw, and the `Settings` API, which only `Settings.lua` uses. Logic files (`Inventory.lua`, `Slots.lua`, `Presets.lua`, `Buffs.lua`, `Spec.lua`, `Lists.lua`, `Commands.lua`, `Share.lua`) are pure Lua and
  take what they need as arguments, for example a function that counts an item. That keeps them
  testable with busted without stubbing WoW.
- Every string the player sees comes from `ns.L` in `Locale.lua`. English only for now.
- Player-facing descriptions (README, the CurseForge page) describe the addon as it is: what it does
  and how to use it. No status, testing or "tested on" notes; those belong in issues.
- No runtime libraries ([ADR-0001](./docs/adr/0001-no-libraries-in-v0-1.md),
  [ADR-0006](./docs/adr/0006-built-in-settings-api.md)).
- Saved data has a `version` field. A change to its shape needs a migration in `Core.lua` and a test.
- A new `.lua` file must be listed in the TOC, in load order; `spec/toc_spec.lua` fails otherwise.

## Docs

`README.md` and `docs/` are for players and contributors who come in new.

- `README.md` sells the addon: what it is, why you'd want it, how to install it. Details go in `docs/`.
- **Keep them current.** `docs/` describes the addon as it is now. A PR that changes something it describes updates it
  in the same PR: a feature or command in `features.md`, the code's shape or the game's behaviour in
  `architecture.md`, setup or workflow in `development.md`. Check `README.md` too.
- Docs are timeless. No ticket numbers, versions, dates, status, plans or test results, and no mention of ADRs.
- `docs/adr/` records decisions that are hard to reverse. Code comments and this file may point to them.
- Working notes (plans, the in-game checklist and its results, API probe results) stay out of the repo, in the
  developer's private doc. Ask for its link at the start of a session, and update it as you work: new checklist steps
  with each change the player can see, results and API facts when the developer reports them, the plan when it changes.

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
- **The squash commit is the PR title only.** Release-please parses the commit's body too, and a line of a PR
  description that starts with nested brackets, such as `math.min(unpack(items))`, makes it leave the change out
  of the release while the workflow stays green. When merging through the API, pass an empty `commit_message`.
  After a merge, check that the release PR lists the change. If it doesn't, add this to the merged PR's
  description; the next push to `main` picks it up:

  ```text
  BEGIN_COMMIT_OVERRIDE
  feat: CC-<n> summary
  END_COMMIT_OVERRIDE
  ```
- Never merge the release-please PR, and never enable auto-merge on it. Merging it publishes to
  CurseForge; the developer merges it after testing in game.

## Tickets

A GitHub issue is ticket `CC-<issue-number>`. Fill the skeleton in `.github/ISSUE_TEMPLATE.md`. The
issue title is the PR title. `Closes #<n>` in the PR body closes it.

These rules win over what a skill in `.claude/skills/` says:

- The tracker is GitHub Issues on this repo. Nothing needs setting up, so skip any step that asks for
  `/setup-matt-pocock-skills`.
- Every ticket and spec uses the `.github/ISSUE_TEMPLATE.md` skeleton and names the files it touches.
- The repo has no `ready-for-agent`, `ready-for-human`, `needs-triage` or `needs-info` labels: don't apply
  or create them. `needs-grilling` marks a ticket that needs a grilling session before work starts.

## Pull requests

Use the `pr` skill's template: Summary, Evidence, Merge Danger, **Lua and WoW concepts**, and In game.

In "Lua and WoW concepts", list each concept a Lua beginner would stop at, such as varargs `...`, metatables, closures, `ns`, an
event, a frame script, SavedVariables timing. Skip what earlier PRs already explained, unless this PR
uses it differently. For each, say what it is, why this change needs it, and where to read more
(warcraft.wiki.gg or the Lua 5.1 manual). If the PR needs the developer to check something in game, fill
"In game" with the exact steps; otherwise drop it.
