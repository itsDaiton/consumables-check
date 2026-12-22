-- The button on the minimap's edge. The math is pure Lua; create and update use the frame API, like UI.lua.
-- What a click does is Core.lua's business: it passes the handlers in.
local _, ns = ...
local L = ns.L

local MinimapButton = {}
ns.MinimapButton = MinimapButton

-- How far outside the minimap's edge the button's center sits, so the ring overlaps the edge.
local EDGE = 5
local SIZE = 31
-- A potion icon the game ships. The TOC's IconTexture names the same one for the addon list and compartment.
MinimapButton.ICON = "Interface\\Icons\\INV_Potion_51"

-- The button's offset from the minimap's center for an angle in degrees: 0 is to the right, 90 straight up.
function MinimapButton.offset(angle, radius)
    local radians = math.rad(angle)
    return math.cos(radians) * radius, math.sin(radians) * radius
end

-- The angle of an offset from the center, in degrees from 0 up to 360. math.atan2 gives -180 to 180.
function MinimapButton.angle(dx, dy)
    return math.deg(math.atan2(dy, dx)) % 360
end

-- The tooltip's lines: the addon, the active list's subtitle, its status in green or red (from UI.model;
-- nil for an empty list), how many buffs are missing (if any), then what each mouse action does.
function MinimapButton.tooltip(subtitle, status, missingBuffs)
    local lines = { L.ADDON_TITLE, subtitle }
    if status then
        lines[#lines + 1] = (status.stocked and "|cff21ff21" or "|cffff2121") .. status.text .. "|r"
    end
    if missingBuffs and missingBuffs > 0 then
        lines[#lines + 1] = "|cffff2121" .. L.MISSING_BUFFS:format(missingBuffs) .. "|r"
    end
    lines[#lines + 1] = L.MINIMAP_LEFT
    lines[#lines + 1] = L.MINIMAP_SHIFT
    lines[#lines + 1] = L.MINIMAP_RIGHT
    lines[#lines + 1] = L.MINIMAP_DRAG
    return lines
end

-- Puts the button at settings.angle and shows it unless settings.hidden.
function MinimapButton.update(button, minimap, settings)
    local x, y = MinimapButton.offset(settings.angle, minimap:GetWidth() / 2 + EDGE)
    button:ClearAllPoints()
    button:SetPoint("CENTER", minimap, "CENTER", x, y)
    button:SetShown(not settings.hidden)
end

-- The textures every round minimap button uses: a dark disc, the icon, and the gold ring over them.
local function addTextures(button)
    local background = button:CreateTexture(nil, "BACKGROUND")
    background:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    background:SetSize(20, 20)
    background:SetPoint("TOPLEFT", 7, -5)

    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetTexture(MinimapButton.ICON)
    icon:SetSize(17, 17)
    icon:SetPoint("TOPLEFT", 7, -6)

    local border = button:CreateTexture(nil, "OVERLAY")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    border:SetSize(53, 53)
    border:SetPoint("TOPLEFT")

    button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
end

-- Makes the button. settings: the saved { angle, hidden }, changed in place when the button is dragged.
-- handlers.click(mouseButton), handlers.subtitle(), handlers.status() and handlers.missingBuffs() for the tooltip, and
-- handlers.cursor() for the cursor's screen position (GetCursorPosition in the game).
function MinimapButton.create(minimap, settings, handlers)
    local button = CreateFrame("Button", "ConsumablesCheckMinimapButton", minimap)
    button:SetSize(SIZE, SIZE)
    button:SetFrameStrata("MEDIUM")
    button:SetFrameLevel(8)
    addTextures(button)
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    button:RegisterForDrag("LeftButton")

    button:SetScript("OnClick", function(_, mouseButton)
        handlers.click(mouseButton)
    end)

    button:SetScript("OnEnter", function(self)
        local lines = MinimapButton.tooltip(handlers.subtitle(), handlers.status(), handlers.missingBuffs())
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText(lines[1])
        for i = 2, #lines do
            GameTooltip:AddLine(lines[i], 1, 1, 1)
        end
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    -- While dragged, every frame: the cursor's angle from the minimap's center becomes the button's.
    -- The cursor comes in screen pixels; dividing by the minimap's scale puts it in the minimap's units.
    local function follow()
        local centerX, centerY = minimap:GetCenter()
        local scale = minimap:GetEffectiveScale()
        local cursorX, cursorY = handlers.cursor()
        settings.angle = MinimapButton.angle(cursorX / scale - centerX, cursorY / scale - centerY)
        MinimapButton.update(button, minimap, settings)
    end
    button:SetScript("OnDragStart", function(self)
        self:SetScript("OnUpdate", follow)
    end)
    button:SetScript("OnDragStop", function(self)
        self:SetScript("OnUpdate", nil)
    end)

    MinimapButton.update(button, minimap, settings)
    return button
end
