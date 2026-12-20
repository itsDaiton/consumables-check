# In-game checklist

Run this in the WoW Forever client before merging a release PR. Tests use fakes for the WoW API; this
list checks what they can't.

1. Link the addon: `ConsumablesCheck/` from the repo into `_forever_/Interface/AddOns/`.
2. Start the game with BugSack and BugGrabber enabled.
3. On the character select screen, the AddOns list shows "Consumables Check" without "out of date".
4. Log in. The chat shows "Consumables Check dev loaded." and BugSack shows no errors.
5. `/reload`. The message appears again, still without errors.
6. Log out and in. `/dump ConsumablesCheckDB` shows `version = 1` and the data you had before.

7. Press C. A panel titled "Consumables Check" sits to the right of the character sheet, with
   "General · no main tree yet" under the title and the hint "Nothing on this list yet." Press C again: the
   panel closes with the sheet.
8. Close the sheet and add three items to the General list. Each command answers in chat, for example
   "Refreshing Spring Water: want 5.":

   ```text
   /ccheck add 159 5
   /ccheck add 117 20
   ```

   Then shift-click any item from your bags into the chat line after `/ccheck add ` and type ` 3`. Press C:
   three rows, each with an icon, a name and `have/want`. Red rows (missing) come before green (stocked).
   A name may show as `item 117` for a moment, then fill in.
9. With the sheet open, buy or drop one of those items. Its count changes without closing the sheet.
10. With the sheet open, `/ccheck remove 117`: chat says "Tough Jerky removed." and its row goes away.
11. `/ccheck add 159 0` and `/ccheck add 159`: chat explains the count, and nothing changes. `/ccheck hello`
    prints the help.
12. `/ccheck`: chat says "Checklist hidden. Type /ccheck to show it again." and the open panel disappears.
    `/reload`, press C: still hidden. `/consumablescheck` shows it again.
13. Lists survive: with items on the list from step 8, `/reload` and press C: the same rows. Log out and back
    in: the same rows. Quit the game completely, start it again, log in and press C: the same rows, and
    `/dump ConsumablesCheckDB.lists` shows them under your class's `:General` key.

Later milestones add steps here as features land: a dual-spec swap.
