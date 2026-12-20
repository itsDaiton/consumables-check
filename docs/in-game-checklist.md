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
8. Put three items on your class's General list (until `/cc add` works), then press C twice:

   ```text
   /run local k = select(2, UnitClass("player")) .. ":General" ConsumablesCheckDB.lists[k] = { [159] = 5, [117] = 20, [118] = 3 }
   ```

   Three rows appear: each has an icon, a name and `have/want`. Red rows (missing) come before green
   (stocked). A name may show as `item 117` for a moment, then fill in.
9. With the sheet open, buy or drop one of those items. Its count changes without closing the sheet.
10. `/run ConsumablesCheckDB.enabled = false`, then press C twice: no panel. `/run ConsumablesCheckDB.enabled = true`
    brings it back on the next open.

Later milestones add steps here as features land: `/cc` commands, a dual-spec swap.
