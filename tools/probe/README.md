# In-game API probe

`ConsumablesCheckProbe` is a development-only addon for ticket CC-3. It records which talent, spec, item
and character-sheet APIs and events the WoW Forever client has, and whether SavedVariables load. It is
never released: `.pkgmeta` leaves `tools/` out of the zip.

It saves no character name, realm name or account name.

## Run it

Use a character that has spent talent points, ideally level 40+ with dual spec. The saved-data test
comes first: if the game doesn't load saved data, a restart would wipe the snapshots.

1. Link it into the game (elevated PowerShell, or Developer Mode on):

   ```powershell
   New-Item -ItemType SymbolicLink -Path "<WoW>\_forever_\Interface\AddOns\ConsumablesCheckProbe" -Target "E:\Coding\Lua\consumables-check\tools\probe\ConsumablesCheckProbe"
   ```

2. Log in. Chat shows `CC probe run 1, saved data did NOT come back` (normal the first time).
3. `/reload`. Note what chat says: `run 2, saved data came back` is what we hope for.
4. Log out normally (not "Exit Now"), exit the game completely, start it again and log in with the same
   character. Note what chat says: `run 3, saved data came back`, or `run 1 ... did NOT come back`.
5. Type `/ccprobe start`. Chat shows the spec group, the spec and the points per tree.
6. Press C to open the character sheet, then type `/ccprobe sheet`.
7. If you have dual spec: switch to your other spec, wait for the cast to finish, then `/ccprobe swapped`.
   Switch back and `/ccprobe back`.
8. If you can, spend one unspent talent point (or refund one), then `/ccprobe talent`.
9. Log out normally, so the game writes the file.

## Send the result

Attach this file to [issue #3](https://github.com/itsDaiton/consumables-check/issues/3), and write
what chat said in steps 3 and 4:

```text
<WoW>\_forever_\WTF\Account\<ACCOUNT>\SavedVariables\ConsumablesCheckProbe.lua
```
