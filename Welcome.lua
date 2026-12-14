local _, InventoryValue = ...

local Welcome = {}
InventoryValue.Welcome = Welcome

local POPUP_NAME = "INVENTORYVALUE_PROFESSION_NOTE"
local SECONDS_AFTER_LOGIN = 5

StaticPopupDialogs[POPUP_NAME] = {
    text = "|cffffd700Inventory Value|r\n\n"
        .. "To keep your profession tools and materials safe from the \"lowest value item\" "
        .. "suggestion, the addon needs to see your recipes.\n\n"
        .. "Please open each of your professions once. After that it remembers them "
        .. "and keeps itself up to date.",
    button1 = OKAY,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
}

-- Shown once per install, and only to a player who has a profession, since
-- the note is about professions. Marked as seen when shown, so it never nags.
function Welcome:ShowIfNeeded()
    local settings = InventoryValue.settings
    if settings.hasSeenProfessionNote then
        return
    end
    if next(InventoryValue.Protection:GetKnownSkillLines()) == nil then
        return
    end

    settings.hasSeenProfessionNote = true
    StaticPopup_Show(POPUP_NAME)
end

InventoryValue:RegisterEvent("PLAYER_LOGIN", function()
    -- Wait a moment so the note does not appear under the loading screen's
    -- other login popups.
    C_Timer.After(SECONDS_AFTER_LOGIN, function()
        Welcome:ShowIfNeeded()
    end)
end)
