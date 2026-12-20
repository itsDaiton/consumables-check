-- Every string the player sees. English only for now; a translation would be one more file.
local _, ns = ...

ns.L = {
    ADDON_TITLE = "Consumables Check",
    LOADED = "%s loaded.",
    SUBTITLE = "%s · %s",
    GENERAL = "General",
    HOW_AUTO = "from your talents",
    HOW_MANUAL = "chosen with /ccheck spec",
    HOW_FALLBACK = "no main tree yet",
    EMPTY_LIST = "Nothing on this list yet.\nAdd items with /ccheck add <item> <count>",
    PANEL_SHOWN = "Checklist shown.",
    PANEL_HIDDEN = "Checklist hidden. Type /ccheck to show it again.",
    ITEM_ID = "item %d",
    ADDED = "%s: want %d.",
    REMOVED = "%s removed.",
    NOT_ON_LIST = "%s is not on this list.",
    BAD_ITEM = "That isn't an item. Shift-click one into chat, or type its item ID.",
    BAD_COUNT = "The count must be a whole number from 1 to 1000.",
    HELP = table.concat({
        "Consumables Check commands:",
        "  /ccheck - show or hide the checklist",
        "  /ccheck add <item> <count> - want <count> of an item; shift-click the item or type its ID",
        "  /ccheck remove <item> - take an item off the list",
    }, "\n"),
}
