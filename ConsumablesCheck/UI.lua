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

-- view: { listName, how ("auto", "manual" or "fallback"), rows (from Inventory.check), item(itemID) -> name, icon }
function UI.model(view)
    local model = {
        title = L.ADDON_TITLE,
        subtitle = L.SUBTITLE:format(view.listName, HOW_TEXT[view.how]),
        lines = {},
    }
    if #view.rows == 0 then
        model.empty = L.EMPTY_LIST
    end
    for i, row in ipairs(view.rows) do
        local name, icon = view.item(row.itemID)
        model.lines[i] = {
            icon = icon,
            name = name or L.ITEM_ID:format(row.itemID),
            loaded = name ~= nil,
            count = row.have .. "/" .. row.want,
            stocked = row.stocked,
        }
    end
    return model
end

-- Drawing. Sizes match the mockups in the #23 PR and its follow-up. The panel is parented to the character
-- sheet, so the game shows and hides it with the sheet.
local PANEL_WIDTH = 220
local PADDING = 10
local HEADER_HEIGHT = 40
local ROW_HEIGHT = 20
local ICON_SIZE = 16
local COUNT_WIDTH = 50
local EMPTY_HEIGHT = 40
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

local function dismiss()
    dismissed = true
    panel:Hide()
end

-- The game's standard X. UIPanelCloseButton isn't verified on Forever, and CreateFrame throws for a
-- template the game doesn't have, so the panel goes without an X rather than breaking.
local function addCloseButton(frame)
    local ok, button = pcall(CreateFrame, "Button", nil, frame, "UIPanelCloseButton")
    if not ok then
        return
    end
    button:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, 0)
    button:SetScript("OnClick", dismiss)
end

local function createPanel(parent)
    -- BackdropTemplate isn't verified on Forever: use it only if the game has it, else a plain dark box.
    local hasBackdrop = BackdropTemplateMixin ~= nil
    local frame = CreateFrame("Frame", "ConsumablesCheckPanel", parent, hasBackdrop and "BackdropTemplate" or nil)
    frame:SetWidth(PANEL_WIDTH)
    frame:SetPoint("TOPLEFT", parent, "TOPRIGHT", SHEET_GAP, 0)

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

    frame.subtitle = frame:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    frame.subtitle:SetPoint("TOPLEFT", frame.title, "BOTTOMLEFT", 0, -2)

    frame.empty = frame:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    frame.empty:SetPoint("TOPLEFT", PADDING, -(PADDING + HEADER_HEIGHT))
    frame.empty:SetWidth(PANEL_WIDTH - 2 * PADDING)
    frame.empty:SetJustifyH("LEFT")

    addCloseButton(frame)
    return frame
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

    row.name = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    row.name:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
    row.name:SetPoint("RIGHT", row.count, "LEFT", -4, 0)
    row.name:SetJustifyH("LEFT")
    row.name:SetWordWrap(false)

    rowFrames[index] = row
    return row
end

-- Shows a model from UI.model next to parent (the character sheet). A panel closed with the X stays hidden,
-- but its contents are still kept up to date.
function UI.render(model, parent)
    panel = panel or createPanel(parent)
    panel.title:SetText(model.title)
    panel.subtitle:SetText(model.subtitle)

    for index, line in ipairs(model.lines) do
        local row = getRow(index)
        row.icon:SetTexture(line.icon)
        row.name:SetText(line.name)
        row.name:SetTextColor(unpack(line.loaded and WHITE or GREY))
        row.count:SetText(line.count)
        row.count:SetTextColor(unpack(line.stocked and GREEN or RED))
        row:Show()
    end
    for index = #model.lines + 1, #rowFrames do
        rowFrames[index]:Hide()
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
