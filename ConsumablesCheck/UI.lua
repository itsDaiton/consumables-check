-- The checklist panel. UI.model turns a checked list into what the panel shows; it is pure Lua, so busted
-- tests it. The drawing functions below it use only the frame API.
local _, ns = ...
local L = ns.L

local UI = {}
ns.UI = UI

local HOW_TEXT = {
    auto = L.HOW_AUTO,
    manual = L.HOW_MANUAL,
    fallback = L.HOW_FALLBACK,
}

-- How the list stands: { text = "All stocked" or "N missing", stocked }, or nil for an empty list.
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
    return { text = L.MISSING:format(missing), stocked = false }
end

-- The items of a slot row besides the one it shows, for its tooltip.
local function otherItems(row, view)
    local others = {}
    for _, itemID in ipairs(row.items or {}) do
        if itemID ~= row.itemID then
            local name = view.item(itemID)
            others[#others + 1] = { name = name or L.ITEM_ID:format(itemID), count = view.count(itemID) }
        end
    end
    return others
end

-- view: { listName, how ("auto", "manual" or "fallback"), rows (from Inventory.check), item(itemID) -> name, icon,
-- count(itemID) -> how many you carry (needed for slot rows), hasPreset (whether the list's spec has a preset,
-- which an empty list then offers) }
-- A row's buff field, if Core.lua set it: false when the item's buff isn't on you (the line gets noBuff and
-- counts in missingBuffs), true when it is, nil when it isn't tracked.
-- Each line's others: the items that fill the same slot as the shown one, { name, count } each.
function UI.model(view)
    local model = {
        title = L.ADDON_TITLE,
        subtitle = L.SUBTITLE:format(view.listName, HOW_TEXT[view.how]),
        status = status(view.rows),
        missingBuffs = 0,
        lines = {},
    }
    if #view.rows == 0 then
        model.empty = view.hasPreset and L.EMPTY_LIST_PRESET or L.EMPTY_LIST
    end
    for i, row in ipairs(view.rows) do
        local name, icon = view.item(row.itemID)
        model.lines[i] = {
            itemID = row.itemID,
            icon = icon,
            name = name or L.ITEM_ID:format(row.itemID),
            loaded = name ~= nil,
            count = row.have .. "/" .. row.want,
            stocked = row.stocked,
            noBuff = row.buff == false,
            others = otherItems(row, view),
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
-- Fits the longest preset name (Dirge's Kickin' Chimaerok Chops, about 165 px) next to the tag and the count.
local PANEL_WIDTH = 320
local PADDING = 10
local HEADER_HEIGHT = 40
local ROW_HEIGHT = 20
local ICON_SIZE = 16
local COUNT_WIDTH = 50
local EMPTY_HEIGHT = 40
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
local WHITE = { 1, 1, 1 }
local GREY = { 0.62, 0.62, 0.62 }

local panel
local rowFrames = {}
-- Set by the X; the panel then stays hidden until the character sheet opens again (UI.sheetOpened).
local dismissed = false
-- The latest layout from UI.render: { position, moved(position) }. The drag handlers read it.
local currentLayout = {}
-- True while the header is being dragged, so a redraw doesn't put the panel back under the cursor.
local dragging = false
-- The row under the cursor, or nil. A redraw while it is set redraws its tooltip too.
local hoveredRow
-- How much of the header's right end is left to the X, so the X still takes clicks.
local CLOSE_BUTTON_WIDTH = 28

local function dismiss()
    dismissed = true
    panel:Hide()
end

-- The game's standard X. UIPanelCloseButton works on Forever (0.5.0), but CreateFrame throws for a
-- template the game doesn't have, so the panel goes without an X rather than breaking.
local function addCloseButton(frame)
    local ok, button = pcall(CreateFrame, "Button", nil, frame, "UIPanelCloseButton")
    if not ok then
        return
    end
    button:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, 0)
    button:SetScript("OnClick", dismiss)
end

-- Docked (no position): next to the sheet, past its tab column. Moved: where it was dropped on the screen.
local function place(frame, parent, position)
    frame:ClearAllPoints()
    if position then
        frame:SetPoint(position.point, UIParent, position.relativePoint, position.x, position.y)
    else
        frame:SetPoint("TOPLEFT", parent, "TOPRIGHT", SHEET_GAP, 0)
    end
end

-- An invisible strip over the title and subtitle that takes drags. Rows don't, so dragging from a row does
-- nothing. StartMoving lets the cursor carry the panel; StopMovingOrSizing drops it, and the game then
-- anchors it to the screen, which GetPoint reports.
local function addHeader(frame)
    local header = CreateFrame("Frame", nil, frame)
    header:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
    header:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -CLOSE_BUTTON_WIDTH, 0)
    header:SetHeight(PADDING + HEADER_HEIGHT)
    header:EnableMouse(true)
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
end

local function createPanel(parent)
    -- BackdropTemplate works on Forever (0.5.0); still use it only if the game has it, else a plain box.
    local hasBackdrop = BackdropTemplateMixin ~= nil
    local frame = CreateFrame("Frame", "ConsumablesCheckPanel", parent, hasBackdrop and "BackdropTemplate" or nil)
    frame:SetWidth(PANEL_WIDTH)
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)
    -- The game would also remember a dragged frame's spot in its own layout file; the saved data does that.
    if frame.SetDontSavePosition then
        frame:SetDontSavePosition(true)
    end

    if hasBackdrop then
        frame:SetBackdrop(BACKDROP)
        frame:SetBackdropColor(0.04, 0.04, 0.04, 0.92)
        frame:SetBackdropBorderColor(0.6, 0.6, 0.6, 1)
    else
        local background = frame:CreateTexture(nil, "BACKGROUND")
        background:SetAllPoints()
        background:SetColorTexture(0, 0, 0, 0.82)
    end

    frame.title = frame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    frame.title:SetPoint("TOPLEFT", PADDING, -PADDING)

    -- The status sits at the right of the title line, left of the X.
    frame.status = frame:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    frame.status:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -CLOSE_BUTTON_WIDTH, -PADDING)
    frame.status:SetJustifyH("RIGHT")

    frame.subtitle = frame:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    frame.subtitle:SetPoint("TOPLEFT", frame.title, "BOTTOMLEFT", 0, -2)

    frame.empty = frame:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    frame.empty:SetPoint("TOPLEFT", PADDING, -(PADDING + HEADER_HEIGHT))
    frame.empty:SetWidth(PANEL_WIDTH - 2 * PADDING)
    frame.empty:SetJustifyH("LEFT")

    addHeader(frame)
    addCloseButton(frame)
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
    if #line.others > 0 then
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(L.ALSO_COUNTS)
        for _, other in ipairs(line.others) do
            GameTooltip:AddLine(L.ITEM_COUNT:format(other.name, other.count), 1, 1, 1)
        end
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

    row.count = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    row.count:SetPoint("RIGHT")
    row.count:SetWidth(COUNT_WIDTH)
    row.count:SetJustifyH("RIGHT")

    -- Empty unless the item's buff isn't on you; empty text has no width, so the name then reaches the count.
    row.buffTag = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    row.buffTag:SetPoint("RIGHT", row.count, "LEFT", -4, 0)
    row.buffTag:SetTextColor(unpack(RED))

    row.name = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    row.name:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
    row.name:SetPoint("RIGHT", row.buffTag, "LEFT", -4, 0)
    row.name:SetJustifyH("LEFT")
    row.name:SetWordWrap(false)

    row:EnableMouse(true)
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

-- Shows a model from UI.model with parent (the character sheet). A panel closed with the X stays hidden,
-- but its contents are still kept up to date. layout, optional: { position (where it was dropped, nil when
-- docked), moved(position) (called when a drag ends) }.
function UI.render(model, parent, layout)
    panel = panel or createPanel(parent)
    currentLayout = layout or {}
    if not dragging then
        place(panel, parent, currentLayout.position)
    end
    panel.title:SetText(model.title)
    panel.subtitle:SetText(model.subtitle)
    if model.status then
        panel.status:SetText(model.status.text)
        panel.status:SetTextColor(unpack(model.status.stocked and GREEN or RED))
        panel.status:Show()
    else
        panel.status:Hide()
    end

    for index, line in ipairs(model.lines) do
        local row = getRow(index)
        row.icon:SetTexture(line.icon)
        row.line = line
        row.name:SetText(line.name)
        row.name:SetTextColor(unpack(line.loaded and WHITE or GREY))
        row.count:SetText(line.count)
        row.count:SetTextColor(unpack(line.stocked and GREEN or RED))
        row.buffTag:SetText(line.noBuff and L.NO_BUFF or "")
        row:Show()
    end
    for index = #model.lines + 1, #rowFrames do
        rowFrames[index]:Hide()
    end

    if hoveredRow then
        showTooltip(hoveredRow)
    end

    local bodyHeight = #model.lines * ROW_HEIGHT
    if model.empty then
        panel.empty:SetText(model.empty)
        panel.empty:Show()
        bodyHeight = EMPTY_HEIGHT
    else
        panel.empty:Hide()
    end
    panel:SetHeight(2 * PADDING + HEADER_HEIGHT + bodyHeight)
    if not dismissed then
        panel:Show()
    end
end

-- The character sheet opened: a panel closed with the X comes back.
function UI.sheetOpened()
    dismissed = false
end

-- The panel is turned off (/ccheck). That ends a dismissal by the X, so turning it on shows it again.
function UI.hide()
    dismissed = false
    if panel then
        panel:Hide()
    end
end
