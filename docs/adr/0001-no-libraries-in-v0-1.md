# ADR-0001: No runtime libraries in v0.1

- **Status:** Accepted
- **Date:** 2026-12-13
- **Deciders:** @itsDaiton

## Context

Most WoW addons embed Ace3: AceDB for profiles and per-character data, AceConsole for slash commands,
AceConfig for settings windows. Ace3 would cover much of the v0.2–v0.4 roadmap.

The project's main goal is learning Lua and the WoW API, and Ace3 hides exactly that API. Embedded
libraries come in through `.pkgmeta` externals that the packager fetches at build time, and Dependabot
has no ecosystem that can update them.

## Decision

v0.1 uses no runtime libraries: plain frames, `SLASH_` globals and a plain SavedVariables table. The
`.pkgmeta` has no externals.

## Consequences

- More code to write and review for slash commands and saved data, and every line of it teaches the API.
- The decision is revisited at v0.3 (the settings window), when it's clear what AceConfig would save.
- Adding a library later is a two-way door: one external in `.pkgmeta` and one line in the TOC.
