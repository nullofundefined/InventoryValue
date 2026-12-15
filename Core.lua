local addonName, InventoryValue = ...

InventoryValue.name = addonName

-- Other addons from the same author (the dev tools) reach this addon through
-- this one global.
InventoryValueAddon = InventoryValue

-- Event bus: modules register handlers by event name, so any number of modules
-- can react to the same event without knowing about each other.
local eventFrame = CreateFrame("Frame")
local eventHandlers = {}

function InventoryValue:RegisterEvent(eventName, handler)
    if type(eventName) ~= "string" or eventName == "" then
        error("InventoryValue: event name must be a non-empty string", 2)
    end
    if type(handler) ~= "function" then
        error("InventoryValue: event handler must be a function", 2)
    end
    if eventHandlers[eventName] == nil then
        eventHandlers[eventName] = {}
        eventFrame:RegisterEvent(eventName)
    end
    table.insert(eventHandlers[eventName], handler)
end

eventFrame:SetScript("OnEvent", function(_, eventName, ...)
    local handlers = eventHandlers[eventName]
    if handlers == nil then
        return
    end
    for _, handler in ipairs(handlers) do
        handler(...)
    end
end)

local DEFAULT_SETTINGS = {
    showLabel = true,
    vendorMarks = true,
    autoSellGrey = true,
    countProfessionTools = false,
    useAuctionPrices = false,
}

InventoryValue.settings = nil

-- Called once the client has loaded our saved variables.
local function initializeSettings()
    if InventoryValueDB == nil then
        InventoryValueDB = {}
    end
    if type(InventoryValueDB) ~= "table" then
        error("InventoryValue: saved variables are not a table")
    end
    if InventoryValueDB.settings == nil then
        InventoryValueDB.settings = {}
    end

    -- Data kept by earlier versions that had profession protection.
    InventoryValueDB.protectedItems = nil
    InventoryValueDB.knownRecipeReagents = nil
    InventoryValueDB.reagentCache = nil

    local settings = InventoryValueDB.settings
    settings.highlightLowestValue = nil
    -- Settings of the green glow and the coin, now one setting for the marks.
    settings.vendorGlow = nil
    settings.vendorCoin = nil
    settings.hasSeenProfessionNote = nil
    for settingName, defaultValue in pairs(DEFAULT_SETTINGS) do
        if settings[settingName] == nil then
            settings[settingName] = defaultValue
        end
    end
    InventoryValue.settings = settings
end

InventoryValue:RegisterEvent("ADDON_LOADED", function(loadedAddonName)
    if loadedAddonName ~= addonName then
        return
    end
    initializeSettings()
end)
