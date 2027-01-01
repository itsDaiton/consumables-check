# Features

## The checklist

Press **C**. The checklist opens to the right of your character sheet, with one row per item: how many you
carry and how many you want.

- **Red** means you're short, **green** means you have enough. Missing items come first.
- The line under the title sums it up: **All stocked**, or how many consumables are missing.
- **buff missing** in red marks a flask, elixir or food whose buff isn't on you. The game hides
  buffs in combat, boss fights and PvP matches, so the tags catch up afterwards.
- Other items with a buff of ten minutes or more, such as scrolls and the Blasted Lands items, get that tag too, once
  the checklist has seen their buff. Use the item, open the checklist while its buff is on, and it knows from then on,
  for all your characters.
- **not on weapon** in red marks a sharpening stone, weightstone, oil or poison while a weapon you hold has nothing
  on it. Any of them counts, not just the one on your list. With two weapons, both need one.
- **7 in bank** in yellow, on a row you're short on, says how many you could fetch. The row stays red until they're in
  your bags.
- Hover a row for the item's tooltip. If other items count for that row too, the tooltip lists them with how
  many you carry. It also says how many are in your bank.

Click the red **X** in the corner to turn the checklist off. It stays off until you turn it on again: right-click the
minimap button, use the [settings](#settings) or type `/ccheck`.

## One list per spec

Each talent tree has its own list, shared by all your characters of that class, unless a character has
[separate lists](#separate-lists). The tree with the most points picks the list, and a dual-spec swap or a respec
switches it.

Before you spend points, or when two trees tie, you see the class's **General** list.

To look at another list, pick it in the dropdown under the title. You can edit it while it shows, and commands work
on it too. Your own list comes back when you close the character sheet or swap specs.

To keep using another tree's list on one character, type `/ccheck spec prot`. That list is then
marked **(your choice)**; `/ccheck spec auto` goes back.

### Separate lists

An alt may not need everything your main does. Tick **Separate lists for this character** in the [settings](#settings)
while you play it, and it keeps lists of its own, for every talent tree and General. They start as a copy of the
shared ones, and changes on either side stay there.

Untick it to use the shared lists again. The character's own lists are kept, so ticking it later brings them back as
you left them.

## Presets

The **Preset** button adds your spec's usual raid consumables: **Best**, or **Budget** for the cheaper ones
without a flask. A dot in its menu marks the one your list has; changed counts and items you added don't matter. The
General list has no preset.

Pick the other one to swap: its items take over their rows and your counts stay. **Budget** takes the preset's
flask off, **Best** puts it back. Other items you added yourself stay as they are. If you carry some of the item that was swapped
out, the row keeps showing whichever you carry most of, since both count.

`/ccheck preset` and `/ccheck preset budget` do the same from chat.

## Items that share a row

Some items do the same job: foods that give the same Well Fed buff, or an elixir and its cheaper stand-in, such
as Juju Power and Elixir of Greater Strength. They share one row, which counts them all and shows the one you
carry most of. Adding the second item joins the first one's row.

## Editing the list

- **Add:** drag an item from your bags onto the checklist, or click the item and then the checklist. It starts
  with the count from your spec's preset, or 5. Things you don't
  use up, such as gear, bags, recipes, keys and quest tools, aren't added. `/ccheck add` takes any item.
- **Change:** click **Edit**, then **-** and **+**. Hold Shift for steps of five.
- **Remove:** click **Edit**, then the red **X** on the row.

Click **Done** when you're finished. Lists are saved between sessions.

## Sharing a list

Click **Edit**, then **Export**: a window opens with the list as a short text, already selected. Press Ctrl+C and
paste it to a friend. It holds the items and how many you want of each, nothing about you or your character.

To use someone's list, open the list you want to replace, click **Edit**, then **Import**, and paste the text with
Ctrl+V. The window says what will change, and nothing does until you click **Import** there. An empty list has the
**Import** button without clicking **Edit**.

## Placing the checklist

Drag the checklist by its title to put it anywhere on the screen. It still opens and closes with the character
sheet. While it's away from the sheet, a small **<** button in its title line puts it back, like `/ccheck dock`.

## Minimap button

Left-click opens the character sheet, Shift + left-click opens the [settings](#settings), right-click turns the
checklist off or on, and dragging moves the button around the minimap. Its tooltip shows the active list and what's missing. The addon's entry in the game's addon
list at the minimap takes the same clicks.

## Settings

**Options > AddOns > Consumables Check** has checkboxes for the checklist, the minimap button and this character's
[separate lists](#separate-lists), and a button that puts a moved checklist back next to the character sheet.

## Commands

`/consumablescheck` works wherever `/ccheck` does.

| Command | What it does |
| --- | --- |
| `/ccheck` | Turn the checklist off or on |
| `/ccheck preset` | Add your spec's usual consumables; `/ccheck preset budget` for the cheaper ones |
| `/ccheck add <item> <count>` | Want `<count>` of an item: shift-click it into chat, or type its ID |
| `/ccheck remove <item>` | Take an item off the list |
| `/ccheck list` | Print the active list in chat, with clickable item links |
| `/ccheck spec <tree>` | Use another tree's list on this character; `/ccheck spec auto` goes back |
| `/ccheck dock` | Put a moved checklist back next to the character sheet |
| `/ccheck minimap` | Hide or show the minimap button |
