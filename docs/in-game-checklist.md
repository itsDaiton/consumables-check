# In-game checklist

Run this in the WoW Forever client before merging a release PR. Tests use fakes for the WoW API; this
list checks what they can't.

1. Link the addon: `ConsumablesCheck/` from the repo into `_forever_/Interface/AddOns/`.
2. Start the game with BugSack and BugGrabber enabled.
3. On the character select screen, the AddOns list shows "Consumables Check" without "out of date".
4. Log in. The chat shows "Consumables Check dev loaded." and BugSack shows no errors.
5. `/reload`. The message appears again, still without errors.
6. Log out and in. `/dump ConsumablesCheckDB` shows `version = 4` and the data you had before.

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
14. Spec: press C. The subtitle names your main tree, for example "Fury · from your talents", and the rows
    are that tree's list (step 8 added items to General, so a new character with spent points starts empty).
    `/ccheck add 159 5` adds to this tree's list.
15. With the sheet open, switch to your other talent group. When the cast ends, the subtitle and rows change
    to the other tree's list without closing the sheet, and the minimap tooltip names the new tree. Switch
    back: the first list returns, again without closing the sheet.
16. `/ccheck spec prot` (or the start of any of your trees): "Using the Protection list on this
    character…", subtitle "Protection · chosen with /ccheck spec". `/ccheck spec x`: chat lists your trees.
    `/reload`: still Protection. `/ccheck spec auto`: back to "from your talents".
17. If you can respec (or spend a free point) so another tree takes the lead, the panel follows. This is the
    one step the probe couldn't test: note whether it updated without reopening the sheet.
18. The X: press C. The panel has an X in its top-right corner that doesn't cover the title or subtitle. Click
    it: the panel closes, the sheet stays open. Buy or drop an item: the panel stays closed. Press C twice:
    the panel is back. Click the X, then `/ccheck` twice (off, on): the panel is back.
19. Minimap button: a potion icon in a gold ring sits on the minimap's bottom-left edge. Hover it: the
    tooltip says "Consumables Check", the active list, and what left-click, right-click and drag do.
    Left-click: the character sheet opens with the panel; left-click again closes it. Right-click: chat says
    "Checklist hidden…"; right-click again shows it.
20. Drag the button around the minimap: it follows the edge. `/reload`: it's where you left it.
    `/ccheck minimap`: it disappears and chat says how to get it back. `/reload`: still hidden.
    `/ccheck minimap` again: it's back. `/dump ConsumablesCheckDB.version` shows 4.
21. Addon compartment: click the addon list button at the minimap. "Consumables Check" is listed with the
    potion icon. Left-click it: the character sheet opens. Right-click it: the panel turns off (or on).
22. Moving: press C and drag the panel by its title to the middle of the screen. Dragging from an item row
    does nothing. The X still closes it. Press C twice: the panel opens where you left it, not next to the
    sheet. Try to drag it off the screen's edge: it stops at the edge.
23. `/reload`, press C: still where you left it. `/ccheck dock`: chat says "Checklist docked next to the
    character sheet." and the open panel jumps back next to the sheet. `/dump ConsumablesCheckDB.version`
    shows 4.
24. `/ccheck list` with a few items on the active list, some short and some stocked: chat shows the subtitle
    and "N of M stocked", then one line per item, missing first, counts in red or green. Hover an item: its
    tooltip shows. Shift-click it into the chat box: the link goes in. Turn the panel off with `/ccheck`:
    `/ccheck list` still works. Switch to a tree with an empty list: chat says "nothing on this list yet".
25. Status: with two items short, the panel's title line shows a red "2 missing" at the right, clear of the
    X, and the minimap tooltip shows the same under the list name. Buy or loot until everything is stocked:
    the open panel turns to a green "All stocked" without reopening, and `/ccheck list` starts with "all
    stocked". On a tree with an empty list there's no status.
26. Buffs: put a flask or elixir, a food and a potion on the list. Without their buffs, the flask (or
    elixir) and the food rows show a red "no buff", the potion row doesn't, and the minimap tooltip says
    "Missing buffs: 2". Drink the flask with the sheet open: its tag goes away. Eat until Well Fed: the food
    tag goes away. Enter combat and cancel a buff (or let it run out): its row gets no tag during the fight, and
    "no buff" when combat ends.
27. Slots: `/ccheck add` Smoked Desert Dumplings (20452) with 12, then Bear Bruscitti (250070) with 12. Chat
    confirms both, and the panel has **one** row, counting both foods. With some of each in your
    bags, the row shows the one you carry more of. `/ccheck list` names both. `/ccheck remove 250070`:
    chat says it was removed with Smoked Desert Dumplings, and the row is gone. `/dump
    ConsumablesCheckDB.version` shows 4, and lists from before still show the same rows.
28. Presets: switch to a tree with an empty list. The panel says "Type /ccheck preset to start." Type
    `/ccheck preset`: chat says "Best preset: N added, 0 already on your list." and the panel fills, flask
    included. Every row shows a real item name and icon. Type `/ccheck preset budget`: chat says every slot is
    already on your list. `/ccheck remove` the flask and one elixir, then `/ccheck preset budget`: only the
    elixir's row comes back, with no flask. It shows the elixir you carry most of, else the cheaper one. `/ccheck spec prot`, then `/ccheck preset`: the rows
    include Elixir of Brute Force (13453) and Dirge's Kickin' Chimaerok Chops (21023) under those names.
    `/ccheck spec auto` goes back.
29. Width: `/ccheck spec prot`, `/ccheck preset`, press C. Every name shows in full next to its "no buff" tag
    and count, none ends in "...". The docked panel doesn't cover the character sheet or its tabs, and fits on
    the screen. `/ccheck spec auto` goes back.
30. Tooltips: hover a potion's row: the game's tooltip for it shows to the right of the panel, with nothing
    added. Hover the food row: under the item's tooltip it says "Also counts for this row:" with the other foods
    and how many you carry, 0 included. No row has a grey "+N". Move off the panel: the tooltip goes away. Hover
    a row and press C: the tooltip goes away with the sheet. Drag the panel to the right edge of the screen: the
    tooltip opens to the left. Dragging by the title still works. With Auctionator on, hover every row, the ones
    you carry none of too, and hold Shift over a piece of gear: BugSack shows no "C stack overflow".
31. Editing: with a few items on the list, press C and click "Edit" at the top right of the panel. Each row
    shows -, the wanted number, + and x instead of the count and the "no buff" tag, and the button says "Done".
    Click + and -: the number changes by 1, with Shift held by 5, and never goes below 1. Lower a red row until
    you have enough: the row stays where it is. Click x: the row goes and chat says which item was removed.
    Click "Done": the counts are back and missing items are first. Click "Edit" and press C twice: the panel
    opens without the controls. Dragging the panel by its title still works, and a list with nothing on it has
    no "Edit".
32. Dragging: open your bags and press C. Drag an item that isn't on the list onto a row, the title or the empty
    part of the panel: it goes back to its bag, the panel gets a row for it, and chat says how many you want: the
    preset's count if your spec's preset has it, else 5. Click an item in your bags and click the panel: the same.
    Drag it in again: chat says it's already on this list and its count stays. Drag in a food that fills the same
    slot as one on the list: chat says it now counts for that row. While editing, "Drag an item here to add it."
    shows under the rows. Dragging the panel by its title still works.
