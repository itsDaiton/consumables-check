local addon = require("spec.helpers.addon")

-- A widget that remembers the last arguments of every call. Like the game's, SetText on the box runs OnTextChanged
-- when the text differs, without the flag that says the player typed.
local function fakeWidget(frameType, template)
    local widget = { frameType = frameType, template = template, scripts = {}, shown = true, enabled = true }
    local methods = {}
    function methods:Show()
        self.shown = true
    end
    function methods:Hide()
        self.shown = false
    end
    function methods:Enable()
        self.enabled = true
    end
    function methods:Disable()
        self.enabled = false
    end
    function methods:SetScript(name, handler)
        self.scripts[name] = handler
    end
    function methods:SetText(text)
        local changed = text ~= (self.text or "")
        self.text, self.selected = text, false
        if changed and self.scripts.OnTextChanged then
            self.scripts.OnTextChanged(self, false)
        end
    end
    function methods:GetText()
        return self.text
    end
    function methods:HighlightText()
        self.selected = true
    end
    function methods:SetFocus()
        self.focused = true
    end
    function methods.CreateFontString()
        return fakeWidget("FontString")
    end
    function methods.CreateTexture()
        return fakeWidget("Texture")
    end
    return setmetatable(widget, {
        __index = function(_, name)
            -- Fields are lower case, methods are not.
            return methods[name] or name:match("^%u") and function() end or nil
        end,
    })
end

describe("ShareWindow", function()
    local ShareWindow, saved, frames, missing

    before_each(function()
        saved = { _G.CreateFrame, _G.UIParent }
        frames, missing = {}, {}
        _G.UIParent = {}
        _G.CreateFrame = function(frameType, _, _, template)
            if missing[template or ""] then
                error("Couldn't find inherited node: " .. template)
            end
            frames[#frames + 1] = fakeWidget(frameType, template)
            return frames[#frames]
        end
        local ns = {}
        for _, name in ipairs({ "Locale.lua", "UI.lua", "ShareWindow.lua" }) do
            addon.load(name, ns)
        end
        ShareWindow = ns.ShareWindow
    end)

    after_each(function()
        _G.CreateFrame, _G.UIParent = unpack(saved, 1, 2)
    end)

    local function window()
        return frames[1]
    end

    -- The player types or pastes: the box has the new text, and the game says so.
    local function type_(text)
        local box = window().box
        box.text, box.selected = text, false
        box.scripts.OnTextChanged(box, true)
    end

    describe("export", function()
        before_each(function()
            ShareWindow.export("Fury", "CC1:13510x2")
        end)

        it("shows the text selected, ready for Ctrl+C", function()
            assert.are.equal("Export: Fury", window().title.text)
            assert.are.equal("Press Ctrl+C to copy the list, then paste it wherever you like.", window().help.text)
            assert.are.equal("CC1:13510x2", window().box.text)
            assert.is_true(window().box.selected and window().box.focused and window().shown)
            assert.is_false(window().import.shown)
        end)

        it("puts the text back when a key changes it", function()
            type_("oops")
            assert.are.equal("CC1:13510x2", window().box.text)
            assert.is_true(window().box.selected)
        end)

        it("closes with Escape and with the X, and does nothing on Enter", function()
            window().box.scripts.OnEnterPressed(window().box)
            assert.is_true(window().shown)
            window().box.scripts.OnEscapePressed(window().box)
            assert.is_false(window().shown)
            ShareWindow.export("Fury", "CC1:13510x2")
            assert.is_true(window().shown)
            for _, frame in ipairs(frames) do
                if frame.template == "UIPanelCloseButton" then
                    frame.scripts.OnClick(frame)
                end
            end
            assert.is_false(window().shown)
        end)
    end)

    describe("import", function()
        local imported

        before_each(function()
            imported = {}
            ShareWindow.import("Fury", function(text)
                return text == "good", "about " .. text
            end, function(text)
                imported[#imported + 1] = text
            end)
        end)

        it("asks for a text, with nothing to import yet", function()
            assert.are.equal("Import into: Fury", window().title.text)
            assert.are.equal("Paste a list here with Ctrl+V.", window().help.text)
            assert.are.equal("", window().box.text)
            assert.is_true(window().import.shown)
            assert.is_false(window().import.enabled)
        end)

        it("says what a text would do, and only lets a good one through", function()
            type_("bad")
            assert.are.equal("about bad", window().message.text)
            assert.is_false(window().import.enabled)
            window().box.scripts.OnEnterPressed(window().box)
            assert.are.same({}, imported)

            type_("good")
            assert.are.equal("about good", window().message.text)
            assert.is_true(window().import.enabled)
            window().import.scripts.OnClick(window().import)
            assert.are.same({ "good" }, imported)
            assert.is_false(window().shown)
        end)

        it("reuses the window, without anything left from the last time", function()
            type_("good")
            local count = #frames
            ShareWindow.export("Arms", "CC1:1x1")
            assert.are.equal("", window().message.text)
            assert.is_false(window().import.shown)
            assert.are.equal(count, #frames)
        end)
    end)

    it("works without the game's text box template", function()
        missing.InputBoxTemplate = true
        ShareWindow.export("Fury", "CC1:13510x2")
        assert.are.equal("CC1:13510x2", window().box.text)
    end)
end)
