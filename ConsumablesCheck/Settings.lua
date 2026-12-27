-- The addon's page in the game's options, under AddOns. It uses the game's own settings API and nothing else
-- (ADR-0006); what a setting does is up to Core.lua, which passes it in.
local _, ns = ...
local L = ns.L

local SettingsPage = {}
ns.SettingsPage = SettingsPage

-- The page as the game knows it, once create has registered it.
local page

-- A checkbox. default: its value when the player resets the page. A proxy setting keeps no value of its own: the
-- game calls get to draw the checkbox and set when the player clicks it, so the value has one home, the addon's
-- saved data.
local function addCheckbox(category, variable, name, tooltip, default, get, set)
    local setting = Settings.RegisterProxySetting(category, variable, "boolean", name, default, get, set)
    Settings.CreateCheckbox(category, setting, tooltip)
end

-- handlers: { isShown(), setShown(on) for the checklist, isMinimapShown(), setMinimapShown(on),
-- isSeparate(), setSeparate(on) for this character's own lists, dock() }.
function SettingsPage.create(handlers)
    if not (Settings and Settings.RegisterProxySetting and CreateSettingsButtonInitializer) then
        return
    end
    local category, layout = Settings.RegisterVerticalLayoutCategory(L.ADDON_TITLE)
    addCheckbox(
        category,
        "CONSUMABLESCHECK_SHOWN",
        L.SETTING_SHOWN,
        L.SETTING_SHOWN_TIP,
        true,
        handlers.isShown,
        handlers.setShown
    )
    addCheckbox(
        category,
        "CONSUMABLESCHECK_MINIMAP",
        L.SETTING_MINIMAP,
        L.SETTING_MINIMAP_TIP,
        true,
        handlers.isMinimapShown,
        handlers.setMinimapShown
    )
    addCheckbox(
        category,
        "CONSUMABLESCHECK_SEPARATE",
        L.SETTING_SEPARATE,
        L.SETTING_SEPARATE_TIP,
        false,
        handlers.isSeparate,
        handlers.setSeparate
    )
    -- The last argument lets the options' search find the button.
    layout:AddInitializer(
        CreateSettingsButtonInitializer(L.SETTING_DOCK, L.SETTING_DOCK_BUTTON, handlers.dock, L.SETTING_DOCK_TIP, true)
    )
    Settings.RegisterAddOnCategory(category)
    page = category
end

-- Opens the options on the addon's page. Returns whether it could.
function SettingsPage.open()
    if not (page and Settings.OpenToCategory) then
        return false
    end
    Settings.OpenToCategory(page:GetID())
    return true
end
