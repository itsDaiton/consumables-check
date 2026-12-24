-- The checklist panel. UI.model turns a checked list into what the panel shows; it is pure Lua, so busted
-- tests it. The drawing functions below it use only the frame API.
local _, ns = ...
local L = ns.L

local UI = {}
ns.UI = UI

-- What a list is called, given how it was chosen (view.how, below). Only a list chosen with /ccheck spec is
-- marked, since it may not match your talents.
function UI.listLabel(name, how)
    if how == "manual" then
        return L.YOUR_CHOICE:format(name)
    end
    return name
end

-- How the list stands: { text = "All stocked" or "N consumables missing", stocked }, or nil for an empty list.
local function status(rows)
    if #rows == 0 then
        return nil
    end
    local missing = 0
    for _, row in ipairs(rows) do
        if not row.stocked then
            missing = missing + 1
        end
    end
    if missing == 0 then
        return { text = L.ALL_STOCKED, stocked = true }
    end
    return { text = missing == 1 and L.MISSING_ONE or L.MISSING:format(missing), stocked = false }
end

-- How many of an item are in the bank, or nil for none.
local function inBank(view, itemID)
    local count = view.bank and view.bank(itemID) or 0
    return count > 0 and count or nil
end

-- The items of a slot row besides the one it shows, for its tooltip.
local function otherItems(row, view)
    local others = {}
    for _, itemID in ipairs(row.items or {}) do
        if itemID ~= row.itemID then
            local name = view.item(itemID)
            others[#others + 1] = {
                name = name or L.ITEM_ID:format(itemID),
                count = view.count(itemID),
                bank = inBank(view, itemID),
            }
        end
    end
    return others
end

-- view: { listName, how ("auto", "manual", "fallback" or "picked"), rows (from Inventory.check),
-- item(itemID) -> name, icon, count(itemID) -> how many you carry (needed for slot rows),
-- bank(itemID), optional -> how many are in your bank,
-- atAuctionHouse, optional: true makes the short lines say how many to buy, and the tooltips how to search,
-- hasPreset (whether the list's spec has a preset, which the panel then offers in a dropdown) }
-- A row's buff field, if Core.lua set it: false when the item's buff isn't on you (the line gets noBuff and
-- counts in missingBuffs), true when it is, nil when it isn't tracked. onWeapon: the buff goes on your weapon.
-- Each line's key is its row's first item: it stays the same when the row shows another of its items.
-- Each line's others: the items that fill the same slot as the shown one, { name, count, bank } each.
-- Each line's bank: how many of the shown item are in the bank; inBank: how many of all the row's items, when the
-- row is short; buy: how many to buy, at the auction house. All, and an other's bank, are nil for none.
function UI.model(view)
    local model = {
        title = L.ADDON_TITLE,
        subtitle = UI.listLabel(view.listName, view.how),
        status = status(view.rows),
        missingBuffs = 0,
        hasPreset = view.hasPreset == true,
        canSearch = view.atAuctionHouse or nil,
        lines = {},
    }
    if #view.rows == 0 then
        model.empty = view.hasPreset and L.EMPTY_LIST_PRESET or L.EMPTY_LIST
    end
    for i, row in ipairs(view.rows) do
        local name, icon = view.item(row.itemID)
        model.lines[i] = {
            itemID = row.itemID,
            -- The lowest item ID: a preset swap changes which item comes first, but the row stays the same.
            key = row.items and math.min(unpack(row.items)) or row.itemID,
            want = row.want,
            icon = icon,
            name = name or L.ITEM_ID:format(row.itemID),
            loaded = name ~= nil,
            count = row.have .. "/" .. row.want,
            stocked = row.stocked,
            noBuff = row.buff == false,
            onWeapon = row.onWeapon,
            others = otherItems(row, view),
            bank = inBank(view, row.itemID),
            buy = view.atAuctionHouse and (row.buy or 0) > 0 and row.buy or nil,
            inBank = not row.stocked and (row.bank or 0) > 0 and row.bank or nil,
        }
        if row.buff == false then
            model.missingBuffs = model.missingBuffs + 1
        end
    end
    return model
end

-- Drawing. Sizes match the mockups in the #23 PR and its follow-up. The panel is parented to the character
-- sheet, so the game shows and hides it with the sheet. Where it sits is separate: docked next to the sheet,
-- or, once dragged by its header, anchored to the screen (UIParent) where it was dropped.
-- Fits the longest preset name (Dirge's Kickin' Chimaerok Chops, about 200 px) next to the tag, the bank and the count.
local PANEL_WIDTH = 455
local PADDING = 10
-- The header is two lines: the title with the buttons, then the list's name with the status.
local HEADER_HEIGHT = 54
-- The middle of the second line, from the panel's top.
local SUBTITLE_Y = -45
-- The list dropdown. Fits "Beast Mastery (your choice)" and leaves room for the status.
local PICKER_WIDTH = 205
local ROW_HEIGHT = 24
local ICON_SIZE = 20
local COUNT_WIDTH = 55
local EMPTY_HEIGHT = 48
-- The line at the bottom with the drop hint, Export and Import.
local FOOTER_HEIGHT = 28
local SHARE_BUTTON_WIDTH = 70
-- The edit controls: each button, and the wanted number between - and + (up to four digits).
local BUTTON_WIDTH = 24
local BUTTON_HEIGHT = 22
-- Keeps the x apart from +, so a click meant for + doesn't remove the row.
local REMOVE_GAP = 6
local WANT_WIDTH = 36
-- With less room than this right of a row, its tooltip opens to the left. Item tooltips are narrower.
local TOOLTIP_ROOM = 320
-- Forever puts a column of tab buttons, about 50 px wide, on the sheet's right edge; start past it.
local SHEET_GAP = 56

-- The game's tooltip look: a dark background and a grey border.
local BACKDROP = {
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true,
    tileSize = 16,
    edgeSize = 16,
    insets = { left = 4, right = 4, top = 4, bottom = 4 },
}

local GREEN = { 0.13, 1, 0.13 }
local RED = { 1, 0.13, 0.13 }
local YELLOW = { 1, 0.82, 0 }
local WHITE = { 1, 1, 1 }
local GREY = { 0.62, 0.62, 0.62 }

local panel
local rowFrames = {}
-- The window the panel is in: the character sheet or the auction house.
local currentParent
-- The latest layout from UI.render (see there). The drag handlers and the row buttons read it.
local currentLayout = {}
-- True while the header is being dragged, so a redraw doesn't put the panel back under the cursor.
local dragging = false
-- The row under the cursor, or nil. A redraw while it is set redraws its tooltip too.
local hoveredRow
-- How much of the header's right end is left to the X, Edit, Preset and <, so they still take clicks.
local CLOSE_BUTTON_WIDTH = 28
local EDIT_BUTTON_WIDTH = 56
local PRESET_BUTTON_WIDTH = 62

-- The latest model from UI.render, which the Edit button draws again.
local currentModel
-- While the list is being edited: { subtitle (the list's), places (line key -> place), count }; else nil.
-- The places keep the rows where they were when editing started, so none jumps away from the cursor.
local editing

-- The game's standard X. UIPanelCloseButton works on Forever (0.5.0), but CreateFrame throws for a
-- template the game doesn't have, so the panel goes without an X rather than breaking.
function UI.addCloseButton(frame, onClick)
    local ok, button = pcall(CreateFrame, "Button", nil, frame, "UIPanelCloseButton")
    if not ok then
        return
    end
    button:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, 0)
    button:SetScript("OnClick", onClick)
end

-- Docked (no position): next to its window, past the sheet's tab column unless gap says otherwise. Moved: where it
-- was dropped on the screen.
local function place(frame, parent, position, gap)
    frame:ClearAllPoints()
    if position then
        frame:SetPoint(position.point, UIParent, position.relativePoint, position.x, position.y)
    else
        frame:SetPoint("TOPLEFT", parent, "TOPRIGHT", gap or SHEET_GAP, 0)
    end
end

-- Lets a frame take an item from the cursor. Letting go of a drag fires OnReceiveDrag; clicking with an item
-- on the cursor fires OnMouseUp. Every frame that takes the mouse needs this, since it covers the one below.
local function drop()
    if currentLayout.drop then
        currentLayout.drop()
    end
end

-- A click on a row. The caller drops the item on the cursor, if there is one.
local function clickRow(row, mouseButton)
    if currentLayout.click then
        currentLayout.click(row.line.itemID, mouseButton)
    else
        drop()
    end
end

local function takesDrops(frame)
    frame:EnableMouse(true)
    frame:SetScript("OnReceiveDrag", drop)
    frame:SetScript("OnMouseUp", drop)
end

-- An invisible strip over the title and subtitle that takes drags. Rows don't, so dragging from a row does
-- nothing. StartMoving lets the cursor carry the panel; StopMovingOrSizing drops it, and the game then
-- anchors it to the screen, which GetPoint reports.
local function addHeader(frame)
    local header = CreateFrame("Frame", nil, frame)
    header:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
    local buttons = CLOSE_BUTTON_WIDTH + EDIT_BUTTON_WIDTH + PRESET_BUTTON_WIDTH + BUTTON_WIDTH
    header:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -buttons, 0)
    header:SetHeight(PADDING + HEADER_HEIGHT)
    takesDrops(header)
    header:RegisterForDrag("LeftButton")
    header:SetScript("OnDragStart", function()
        dragging = true
        frame:StartMoving()
    end)
    header:SetScript("OnDragStop", function()
        frame:StopMovingOrSizing()
        dragging = false
        local point, _, relativePoint, x, y = frame:GetPoint(1)
        if currentLayout.moved then
            currentLayout.moved({ point = point, relativePoint = relativePoint, x = x, y = y })
        end
    end)
    return header
end

local function setShown(widget, shown)
    if shown then
        widget:Show()
    else
        widget:Hide()
    end
end

-- The game's dropdown with the class's lists, on the line under the title, or false when the game lacks
-- its template. Its parent is the header, since a child gets the clicks before its parent; the panel is then
-- dragged by the title line.
local function addPicker(header, frame)
    local ok, picker = pcall(CreateFrame, "DropdownButton", nil, header, "WowStyle1DropdownTemplate")
    if not ok then
        return false
    end
    picker:SetPoint("LEFT", frame, "TOPLEFT", PADDING, SUBTITLE_Y)
    picker:SetWidth(PICKER_WIDTH)
    picker:SetScript("OnReceiveDrag", drop)
    return picker
end

local function fillPicker(_, menu)
    currentLayout.lists(menu)
end

-- What the dropdown was last set up for. The dropdown takes its text from its menu, so it needs a new menu when
-- another list shows. Not on every redraw: that could close it while the player has it open.
local pickerShows

-- The line under the title names the list: in the dropdown, or as plain text without one.
local function drawListName(name)
    local picker = currentLayout.lists and panel.picker
    panel.subtitle:SetText(name)
    setShown(panel.subtitle, not picker)
    if panel.picker then
        setShown(panel.picker, picker)
    end
    if picker and pickerShows ~= name then
        pickerShows = name
        picker:SetDefaultText(name)
        picker:SetupMenu(fillPicker)
    end
end

-- What a button looks like if the game lacks its template: a dark box with a thin grey border, whose text
-- turns white under the cursor.
local function flatButton(parent)
    local button = CreateFrame("Button", nil, parent)
    local border = button:CreateTexture(nil, "BACKGROUND")
    border:SetAllPoints()
    border:SetColorTexture(0.45, 0.45, 0.45, 1)
    local inside = button:CreateTexture(nil, "BORDER")
    inside:SetPoint("TOPLEFT", 1, -1)
    inside:SetPoint("BOTTOMRIGHT", -1, 1)
    inside:SetColorTexture(0.12, 0.12, 0.12, 1)
    button:SetNormalFontObject("GameFontNormal")
    button:SetHighlightFontObject("GameFontHighlight")
    return button
end

-- A button drawn by one of the game's templates, or a flat one. The template's own scripts draw the hover and
-- the press, so only OnClick is replaced; for the game's X that also stops it from hiding its parent.
local function newButton(parent, template, width, height, onClick)
    local ok, button = pcall(CreateFrame, "Button", nil, parent, template)
    if not ok then
        button = flatButton(parent)
    end
    button:SetSize(width, height)
    button:SetScript("OnClick", onClick)
    button:SetScript("OnReceiveDrag", drop) -- no OnMouseUp: a click is the button's own
    return button, ok
end

local function textButton(parent, label, width, onClick)
    local button = newButton(parent, "UIPanelButtonTemplate", width, BUTTON_HEIGHT, onClick)
    button:SetText(label)
    return button
end

UI.textButton = textButton

-- The game's red X, which has no text of its own.
local function removeButton(parent, onClick)
    local button, hasTemplate = newButton(parent, "UIPanelCloseButton", BUTTON_WIDTH, BUTTON_WIDTH, onClick)
    if not hasTemplate then
        button:SetText("x")
    end
    return button
end

-- The lines in the order to draw them: as given, or while editing in the places they had when it started,
-- with new lines at the end. Returns a new array, so the model keeps its own order for Done.
local function inOrder(lines)
    if not editing then
        return lines
    end
    local ordered = {}
    for i, line in ipairs(lines) do
        if not editing.places[line.key] then
            editing.count = editing.count + 1
            editing.places[line.key] = editing.count
        end
        ordered[i] = line
    end
    table.sort(ordered, function(a, b)
        return editing.places[a.key] < editing.places[b.key]
    end)
    return ordered
end

-- Defined below UI.render's helpers; the Edit button draws the current model again.
local draw

local function toggleEditing()
    if editing then
        editing = nil
    else
        editing = { subtitle = currentModel.subtitle, places = {}, count = 0 }
    end
    draw(currentModel)
end

-- The button that docks a moved panel. Its tooltip also has to go when the button does: it hides under the
-- cursor when clicked. Only then, since hiding the tooltip would take away one that belongs to something else.
local function dockButton(parent)
    local hovered = false
    local button = textButton(parent, "<", BUTTON_WIDTH, function()
        currentLayout.dock()
    end)
    button:SetScript("OnEnter", function(self)
        hovered = true
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(L.DOCK_TIP)
        GameTooltip:Show()
    end)
    local function leave()
        if hovered then
            hovered = false
            GameTooltip:Hide()
        end
    end
    button:SetScript("OnLeave", leave)
    button:SetScript("OnHide", leave)
    return button
end

-- Lines up the title line's buttons from the X to the left, leaving no gap for a hidden one.
local function arrangeButtons(canEdit, canFill, moved)
    local right = CLOSE_BUTTON_WIDTH
    local buttons = {
        { panel.edit, EDIT_BUTTON_WIDTH, canEdit },
        { panel.preset, PRESET_BUTTON_WIDTH, canFill },
        { panel.dock, BUTTON_WIDTH, moved },
    }
    for _, entry in ipairs(buttons) do
        local button, width, shown = unpack(entry, 1, 3)
        button:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -right, -6)
        setShown(button, shown)
        if shown then
            right = right + width
        end
    end
end

-- Grey text for everything that isn't the title or a row.
local function greyText(frame)
    local text = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    text:SetTextColor(unpack(GREY))
    return text
end

-- A frame with the game's tooltip look.
function UI.newBox(name, parent)
    -- BackdropTemplate works on Forever (0.5.0); still use it only if the game has it, else a plain box.
    local hasBackdrop = BackdropTemplateMixin ~= nil
    local frame = CreateFrame("Frame", name, parent, hasBackdrop and "BackdropTemplate" or nil)
    if hasBackdrop then
        frame:SetBackdrop(BACKDROP)
        frame:SetBackdropColor(0.04, 0.04, 0.04, 0.92)
        frame:SetBackdropBorderColor(0.6, 0.6, 0.6, 1)
    else
        local background = frame:CreateTexture(nil, "BACKGROUND")
        background:SetAllPoints()
        background:SetColorTexture(0, 0, 0, 0.82)
    end
    return frame
end

local function createPanel(parent)
    local frame = UI.newBox("ConsumablesCheckPanel", parent)
    frame:SetWidth(PANEL_WIDTH)
    takesDrops(frame)
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)
    -- The game would also remember a dragged frame's spot in its own layout file; the saved data does that.
    if frame.SetDontSavePosition then
        frame:SetDontSavePosition(true)
    end

    frame.title = frame:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    frame.title:SetPoint("TOPLEFT", PADDING, -PADDING)

    -- The line under the title: whose list this is on the left, how it stands on the right.
    frame.subtitle = greyText(frame)
    frame.subtitle:SetPoint("LEFT", frame, "TOPLEFT", PADDING, SUBTITLE_Y)
    frame.status = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    frame.status:SetPoint("RIGHT", frame, "TOPRIGHT", -PADDING, SUBTITLE_Y)
    frame.status:SetJustifyH("RIGHT")

    frame.empty = greyText(frame)
    frame.empty:SetPoint("TOPLEFT", PADDING, -(PADDING + HEADER_HEIGHT))
    frame.empty:SetWidth(PANEL_WIDTH - 2 * PADDING)
    frame.empty:SetJustifyH("LEFT")

    -- Under the rows while editing. An empty list can't be edited, but it can be filled, so it has Import too.
    frame.hint = greyText(frame)
    frame.hint:SetPoint("BOTTOMLEFT", PADDING, PADDING + 5)
    frame.hint:SetText(L.DROP_HINT)
    frame.import = textButton(frame, L.IMPORT, SHARE_BUTTON_WIDTH, function()
        currentLayout.import()
    end)
    frame.import:SetPoint("BOTTOMRIGHT", -PADDING, PADDING)
    frame.export = textButton(frame, L.EXPORT, SHARE_BUTTON_WIDTH, function()
        currentLayout.export()
    end)
    frame.export:SetPoint("RIGHT", frame.import, "LEFT")

    frame.picker = addPicker(addHeader(frame), frame)
    frame.edit = textButton(frame, L.EDIT, EDIT_BUTTON_WIDTH, toggleEditing)
    frame.preset = textButton(frame, L.PRESET, PRESET_BUTTON_WIDTH, function(self)
        currentLayout.preset(self)
    end)
    frame.dock = dockButton(frame)
    UI.addCloseButton(frame, function()
        currentLayout.close()
    end)
    return frame
end

-- The game's own tooltip for the row's item, then the other items a slot row accepts. SetOwner empties the
-- tooltip, so calling this again redraws it.
local function showTooltip(row)
    local line = row.line
    local right, screenRight = row:GetRight(), UIParent:GetRight()
    local onLeft = right and screenRight and screenRight - right < TOOLTIP_ROOM
    GameTooltip:SetOwner(row, onLeft and "ANCHOR_LEFT" or "ANCHOR_RIGHT")
    if GameTooltip.SetItemByID then
        GameTooltip:SetItemByID(line.itemID)
    else
        GameTooltip:SetText(line.name)
    end
    if line.bank then
        GameTooltip:AddLine(L.IN_YOUR_BANK:format(line.bank), unpack(YELLOW))
    end
    if #line.others > 0 then
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(L.ALSO_COUNTS)
        for _, other in ipairs(line.others) do
            local text = other.bank and L.ITEM_COUNT_BANK:format(other.name, other.count, other.bank)
                or L.ITEM_COUNT:format(other.name, other.count)
            GameTooltip:AddLine(text, 1, 1, 1)
        end
    end
    if currentModel.canSearch then
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(L.SEARCH_TIP, unpack(GREEN))
    end
    GameTooltip:Show()
end

-- Only the hovered row may hide the tooltip: by then it can belong to something else.
local function hideTooltip(row)
    if hoveredRow == row then
        hoveredRow = nil
        GameTooltip:Hide()
    end
end

-- A row's edit controls, right-aligned where the count is: minus, the wanted number, plus, x. The buttons
-- report the item of the line the row shows at the time of the click.
local function addControls(row)
    local controls = CreateFrame("Frame", nil, row)
    controls:SetSize(3 * BUTTON_WIDTH + WANT_WIDTH + REMOVE_GAP, ROW_HEIGHT)
    controls:SetPoint("RIGHT")

    controls.remove = removeButton(controls, function()
        currentLayout.remove(row.line.itemID)
    end)
    controls.remove:SetPoint("RIGHT")
    controls.plus = textButton(controls, "+", BUTTON_WIDTH, function()
        currentLayout.change(row.line.itemID, 1)
    end)
    controls.plus:SetPoint("RIGHT", controls.remove, "LEFT", -REMOVE_GAP, 0)
    controls.want = controls:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    controls.want:SetWidth(WANT_WIDTH)
    controls.want:SetJustifyH("CENTER")
    controls.want:SetPoint("RIGHT", controls.plus, "LEFT")
    controls.minus = textButton(controls, "-", BUTTON_WIDTH, function()
        currentLayout.change(row.line.itemID, -1)
    end)
    controls.minus:SetPoint("RIGHT", controls.want, "LEFT")
    return controls
end

-- Rows are made once and reused, so a redraw never creates frames the game can't free.
local function getRow(index)
    if rowFrames[index] then
        return rowFrames[index]
    end
    local row = CreateFrame("Frame", nil, panel)
    row:SetSize(PANEL_WIDTH - 2 * PADDING, ROW_HEIGHT)
    row:SetPoint("TOPLEFT", PADDING, -(PADDING + HEADER_HEIGHT + (index - 1) * ROW_HEIGHT))

    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(ICON_SIZE, ICON_SIZE)
    row.icon:SetPoint("LEFT")

    row.count = row:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    row.count:SetPoint("RIGHT")
    row.count:SetWidth(COUNT_WIDTH)
    row.count:SetJustifyH("RIGHT")

    -- Empty unless the row is short and there is something to fetch or to buy.
    row.bankTag = row:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    row.bankTag:SetPoint("RIGHT", row.count, "LEFT", -4, 0)
    row.bankTag:SetTextColor(unpack(YELLOW))

    -- Empty unless the item's buff isn't on you; empty text has no width, so the name then reaches past it.
    row.buffTag = row:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    row.buffTag:SetPoint("RIGHT", row.bankTag, "LEFT", -4, 0)
    row.buffTag:SetTextColor(unpack(RED))

    row.name = row:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    row.name:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
    row.name:SetJustifyH("LEFT")
    row.name:SetWordWrap(false)

    row.controls = addControls(row)

    takesDrops(row)
    row:SetScript("OnMouseUp", clickRow)
    row:SetScript("OnEnter", function(self)
        hoveredRow = self
        showTooltip(self)
    end)
    row:SetScript("OnLeave", hideTooltip)
    -- A row can go away under the cursor: its item is removed, or the sheet closes.
    row:SetScript("OnHide", hideTooltip)

    rowFrames[index] = row
    return row
end

-- Puts a line on its row. While editing, the controls take the place of the count and the tags, and
-- the name reaches up to them.
local function drawLine(row, line)
    row.line = line
    row.icon:SetTexture(line.icon)
    row.name:SetText(line.name)
    row.name:SetTextColor(unpack(line.loaded and WHITE or GREY))
    row.name:SetPoint("RIGHT", editing and row.controls or row.buffTag, "LEFT", -4, 0)
    row.count:SetText(line.count)
    row.count:SetTextColor(unpack(line.stocked and GREEN or RED))
    row.buffTag:SetText(line.noBuff and (line.onWeapon and L.NOT_ON_WEAPON or L.BUFF_MISSING) or "")
    row.bankTag:SetText(line.buy and L.BUY:format(line.buy) or line.inBank and L.IN_BANK:format(line.inBank) or "")
    row.controls.want:SetText(tostring(line.want))
    setShown(row.count, not editing)
    setShown(row.buffTag, not editing)
    setShown(row.bankTag, not editing)
    setShown(row.controls, editing)
    row:Show()
end

-- Shows a model from UI.model with parent (the character sheet or the auction house). layout, optional, is where the
-- panel goes and what its controls call:
--   gap                         the space between parent and the docked panel, nil for the sheet's
--   click(itemID, mouseButton)  a click on a row, maybe with an item on the cursor
--   position                    where it was dropped, nil when docked
--   moved(position), dock()     a drag ended; a click on <
--   close()                     a click on the panel's X: turn it off
--   export(), import()          a click on those buttons
--   change(itemID, direction)   a click on - or +: -1 or 1
--   remove(itemID)              a click on a row's X
--   drop()                      an item may have been dropped on the panel
--   preset(owner)               a click on Preset: open its menu
--   lists(menu)                 fills the list dropdown's menu; nil for a plain name instead
function UI.render(model, parent, layout)
    panel = panel or createPanel(parent)
    if parent ~= currentParent then
        panel:SetParent(parent)
        currentParent = parent
    end
    currentLayout = layout or {}
    if not dragging then
        place(panel, parent, currentLayout.position, currentLayout.gap)
    end
    -- Another list shows, or nothing is left to edit: that ends the editing.
    if editing and (editing.subtitle ~= model.subtitle or #model.lines == 0) then
        editing = nil
    end
    draw(model)
end

function draw(model)
    currentModel = model
    panel.title:SetText(model.title)
    drawListName(model.subtitle)
    if model.status then
        panel.status:SetText(model.status.text)
        panel.status:SetTextColor(unpack(model.status.stocked and GREEN or RED))
        panel.status:Show()
    else
        panel.status:Hide()
    end

    panel.edit:SetText(editing and L.DONE or L.EDIT)
    arrangeButtons(#model.lines > 0, model.hasPreset, currentLayout.position ~= nil)
    for index, line in ipairs(inOrder(model.lines)) do
        drawLine(getRow(index), line)
    end
    for index = #model.lines + 1, #rowFrames do
        rowFrames[index]:Hide()
    end

    if hoveredRow then
        showTooltip(hoveredRow)
    end

    local hasFooter = editing or #model.lines == 0
    setShown(panel.hint, editing)
    setShown(panel.export, editing)
    setShown(panel.import, hasFooter)
    local bodyHeight = #model.lines * ROW_HEIGHT
    if model.empty then
        panel.empty:SetText(model.empty)
        panel.empty:Show()
        bodyHeight = EMPTY_HEIGHT
    else
        panel.empty:Hide()
    end
    local footerHeight = hasFooter and FOOTER_HEIGHT or 0
    panel:SetHeight(2 * PADDING + HEADER_HEIGHT + bodyHeight + footerHeight)
    panel:Show()
end

-- The character sheet or the auction house opened: editing starts over.
function UI.sheetOpened()
    editing = nil
end

-- The panel is turned off.
function UI.hide()
    editing = nil
    if panel then
        panel:Hide()
    end
end
