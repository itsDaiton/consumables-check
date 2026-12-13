# ADR-0003: release-please with the BigWigs packager, merged by hand

- **Status:** Accepted
- **Date:** 2026-12-13
- **Deciders:** @itsDaiton

## Context

The addon is published on GitHub releases and CurseForge, where guild members install and update it
through the CurseForge app. nebula-chat uses release-please (Conventional Commits, `feat` and `fix` only)
and auto-merges its release PR. The BigWigs packager builds WoW addon zips, supports WoW Forever since
v2.6.0, and uploads to CurseForge, Wago, WoWInterface and GitHub releases.

## Decision

- **release-please** (`release-type: simple`) reads the squash commits on `main`, keeps a release PR
  open with the next version and `CHANGELOG.md`, and on merge creates the `vX.Y.Z` tag and GitHub
  release.
- **The release PR is merged by hand**, after the [in-game checklist](../in-game-checklist.md). It is never
  auto-merged: every merge of it publishes to players.
- **The packager runs in its own workflow, `Package`, on the `v*` tag push.** It reads
  `## Interface: 16001`, tags the file for WoW Forever, uploads to CurseForge with `CF_API_TOKEN`, and
  attaches the zip to the GitHub release release-please made. `Package` can also be run by hand for an
  existing tag.
  - *Changed 2026-12-13:* the packager first ran inside the Release workflow, gated on
    `release_created`. On a branch push whose commit is already tagged, the packager stops with
    "Found future tag … not packaging", because it expects a tag-triggered run to follow. `v0.1.0` was
    released with no zip that way.
- **The `## X-Curse-Project-ID` line in the TOC switches CurseForge uploads on.** The packager uploads
  only when that line and the `CF_API_TOKEN` secret both exist. The token can be set early; the line is
  added when releases should start reaching players. (`CF_API_TOKEN` is the packager's current name;
  `CF_API_KEY` is deprecated.)
- **Tags are plain semver** (`v0.1.0`, `v0.4.7`), so every release is a full release on CurseForge.
- **The first release is `0.1.0`**, set by `initial-version` in `release-please-config.json`. Without it,
  release-please ignores the manifest's `0.0.0` (no `v0.0.0` tag exists) and proposes `1.0.0`.
- **release-please runs with `RELEASE_PLEASE_PAT`**, a fine-grained token on this repository (Contents,
  Pull requests and Issues: read and write). Anything done with the default `GITHUB_TOKEN` starts no
  other workflow: the release PR would get no CI, which protected `main` requires, and the tag push
  would not start `Package`.

## Consequences

- A release needs two actions from the developer: merge the release PR, and before the first release,
  create the CurseForge project and the secrets.
- Only `feat` and `fix` commits produce a release; any other type merges and never ships.
- When `RELEASE_PLEASE_PAT` expires, releases stop: renew it before its expiry date.
- A failed upload is retried with Actions → Package → Run workflow, giving the tag.
