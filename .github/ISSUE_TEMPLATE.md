<!--
Consumables Check ticket: the single template for every issue. Humans: keep the `## headings` and fill
each one. Agents (/to-tickets, /triage, by hand): fill THIS skeleton, whatever a skill's own template says.

A ticket is written before implementation, for an agent that has no other context:
  • Present or imperative tense. Don't cite an ADR as already decided if it comes from the same session.
  • Detailed enough to implement cold: name the files, the seams to test, the WoW API involved and
    whether it is verified in game (AGENTS.md → WoW Forever facts). No code snippets or line numbers.
  • Title: `type: summary`. Once the issue has a number, edit it to `type: CC-<n> summary`
    (feat or fix; `!` for a breaking change). It becomes the PR title.
  • Milestone: one of the six on GitHub.
-->

## Change type

`feat` <!-- one of: feat | fix | feat! | fix! -->

## Summary

<!-- 2–5 sentences: what is true once this ships that isn't today. -->

## Background and problem

<!-- Why this is needed, the current state, constraints and earlier decisions. Present tense. -->

## Scope

| File | What changes |
| --- | --- |
|  |  |

## Acceptance criteria

- [ ]
- [ ]
- [ ] busted tests cover the logic at its seam
- [ ] In-game steps added to docs/in-game-checklist.md, if the player can see the change

## Technical approach and notes

<!-- Files to add or change, the pattern to follow, which WoW events and API calls, and the traps. -->

## Testing

<!-- What busted tests cover, what is faked, and what only the in-game checklist can check. -->

## Depends on

- None <!-- or one bullet per blocker: `- #NN: what it provides` -->

## Out of scope

<!-- Omit if there is nothing to say. -->
