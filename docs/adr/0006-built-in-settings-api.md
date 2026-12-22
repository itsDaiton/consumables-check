# ADR-0006: The options page uses the game's settings API

- **Status:** Accepted
- **Date:** 2026-12-22
- **Deciders:** @itsDaiton

## Context

ADR-0001 kept runtime libraries out and said to look again when the addon gets a settings window, since
AceConfig could save work there. Lists are edited on the panel, so the page only needs two checkboxes and a
button.

## Decision

The page is built with the game's own `Settings` API. The addon still uses no runtime libraries.

## Consequences

- The page looks like the game's own options and needs about 40 lines.
- The API belongs to the game, so a patch can change it. `Settings.lua` does nothing when the API is missing,
  and every setting also has a slash command.
- Profiles or nested pages would be more work than with AceConfig. Look again if the page ever needs them.
