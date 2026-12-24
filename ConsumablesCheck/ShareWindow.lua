-- The small window with a text box to copy a list from, or to paste one into. An addon can't reach the clipboard,
-- so the player presses Ctrl+C or Ctrl+V in the box. Core.lua says what the texts mean.
local _, ns = ...
local L = ns.L

local ShareWindow = {}
ns.ShareWindow = ShareWindow

local WIDTH, HEIGHT = 460, 136
local PADDING = 12
local BUTTON_WIDTH = 80

local window
-- What the window is open for: { text } to export it, or { preview(text), import(text) } to import.
local current

local function setEnabled(button, enabled)
    if enabled then
        button:Enable()
    else
        button:Disable()
    end
end

-- The text changed: by the player when byPlayer is true, else by SetText. An exported text can't be edited, so it
-- comes back, selected. A pasted one gets a preview of what importing it does.
local function textChanged(box, byPlayer)
    if current.text then
        if byPlayer then
            box:SetText(current.text)
            box:HighlightText()
        end
        return
    end
    local ok, message = current.preview(box:GetText())
    window.message:SetText(message)
    setEnabled(window.import, ok)
end

-- Checks the text again: Enter gets here too, with any text in the box.
local function import()
    if current.import and current.preview(window.box:GetText()) then
        window:Hide()
        current.import(window.box:GetText())
    end
end

local function newLine(font, y)
    local text = window:CreateFontString(nil, "ARTWORK", font)
    text:SetPoint("TOPLEFT", PADDING, y)
    return text
end

local function create()
    window = ns.UI.newBox("ConsumablesCheckShareWindow", UIParent)
    window:SetSize(WIDTH, HEIGHT)
    window:SetPoint("CENTER")
    window:SetFrameStrata("DIALOG") -- above the panel and the auction house
    window:EnableMouse(true)

    window.title = newLine("GameFontNormalLarge", -PADDING)
    window.help = newLine("GameFontHighlight", -38)
    window.message = newLine("GameFontHighlight", -84)

    local ok, box = pcall(CreateFrame, "EditBox", nil, window, "InputBoxTemplate")
    if not ok then
        box = CreateFrame("EditBox", nil, window)
        box:SetFontObject("ChatFontNormal")
    end
    window.box = box
    box:SetSize(WIDTH - 2 * PADDING - 8, 20)
    box:SetPoint("TOPLEFT", PADDING + 6, -58)
    box:SetAutoFocus(false)
    box:SetScript("OnTextChanged", textChanged)
    box:SetScript("OnEnterPressed", import)
    box:SetScript("OnEscapePressed", function()
        window:Hide()
    end)

    window.import = ns.UI.textButton(window, L.IMPORT, BUTTON_WIDTH, import)
    window.import:SetPoint("BOTTOMRIGHT", -PADDING, PADDING)
    ns.UI.addCloseButton(window, function()
        window:Hide()
    end)
end

local function open(what, title, help)
    if not window then
        create()
    end
    current = what
    window.title:SetText(title)
    window.help:SetText(help)
    window.message:SetText("")
    window.box:SetText(what.text or "")
    if what.text then
        window.import:Hide()
    else
        window.import:Show()
        window.import:Disable()
    end
    window:Show()
    window.box:SetFocus()
    window.box:HighlightText()
end

-- Shows text, selected and ready to copy.
function ShareWindow.export(listName, text)
    open({ text = text }, L.EXPORT_TITLE:format(listName), L.EXPORT_HELP)
end

-- Asks for a text. preview(text) returns whether it can be imported and what to tell the player about it;
-- import(text) runs once the player confirms, only with a text preview accepts.
function ShareWindow.import(listName, preview, onImport)
    open({ preview = preview, import = onImport }, L.IMPORT_TITLE:format(listName), L.IMPORT_HELP)
end
