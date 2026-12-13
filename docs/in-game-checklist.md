# In-game checklist

Run this in the WoW Forever client before merging a release PR. Tests use fakes for the WoW API; this
list checks what they can't.

1. Link the addon: `ConsumablesCheck/` from the repo into `_forever_/Interface/AddOns/`.
2. Start the game with BugSack and BugGrabber enabled.
3. On the character select screen, the AddOns list shows "Consumables Check" without "out of date".
4. Log in. The chat shows "Consumables Check dev loaded." and BugSack shows no errors.
5. `/reload`. The message appears again, still without errors.
6. Log out and in. `/dump ConsumablesCheckDB` shows `version = 1` and the data you had before.

Later milestones add steps here as features land: the panel, `/cc` commands, a dual-spec swap.
