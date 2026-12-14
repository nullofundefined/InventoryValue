local addonName, InventoryValue = ...

-- Decides which items are left out of the bag total. Today that is the
-- consumable item class (potions, elixirs, flasks, food and so on): the player
-- keeps them to use, not to sell. The player chooses which consumable
-- categories (item subclasses) DO count; by default none do.
local Exclusions = {}
InventoryValue.Exclusions = Exclusions

if type(Enum) ~= "table" or type(Enum.ItemClass) ~= "table"
    or type(Enum.ItemClass.Consumable) ~= "number" then
    error("InventoryValue: this client does not define Enum.ItemClass.Consumable")
end

local CONSUMABLE_CLASS_ID = Enum.ItemClass.Consumable

-- The consumable subclasses the options window offers, in display order (as
-- the client numbers them: 0 explosives, 1 potions, 2 elixirs, 3 flasks,
-- 4 scrolls, 5 food and drink, 7 bandages). "Permanent" (6) and "Other" (8) are
-- not offered because their names say too little about what they hold. They
-- stay left out of the total, like any subclass that is not ticked.
local OFFERED_SUBCLASS_IDS = { 0, 1, 2, 3, 4, 5, 7 }

-- True when an item of this class and subclass is left out of the total. A
-- consumable subclass the options list does not know is excluded too, so
-- "all consumables are excluded" holds for any subclass the client adds.
function Exclusions:IsExcluded(classID, subclassID)
    if classID ~= CONSUMABLE_CLASS_ID then
        return false
    end
    return not self:IsSubclassCounted(subclassID)
end

function Exclusions:IsSubclassCounted(subclassID)
    return InventoryValue.settings.countedConsumableSubclasses[subclassID] == true
end

function Exclusions:SetSubclassCounted(subclassID, isCounted)
    local countedSubclasses = InventoryValue.settings.countedConsumableSubclasses
    if isCounted then
        countedSubclasses[subclassID] = true
    else
        countedSubclasses[subclassID] = nil
    end
end

-- The categories the options window lists, as { { id = number, name = string }, ... }.
-- A subclass the client has no name for is not offered.
function Exclusions:GetConsumableSubclasses()
    -- Current clients keep this lookup in C_Item; older ones have a global.
    local getSubclassName = C_Item and C_Item.GetItemSubClassInfo or GetItemSubClassInfo
    if type(getSubclassName) ~= "function" then
        error("InventoryValue: this client provides neither C_Item.GetItemSubClassInfo nor GetItemSubClassInfo")
    end

    local subclasses = {}
    for _, subclassID in ipairs(OFFERED_SUBCLASS_IDS) do
        local subclassName = getSubclassName(CONSUMABLE_CLASS_ID, subclassID)
        if subclassName ~= nil then
            subclasses[#subclasses + 1] = { id = subclassID, name = subclassName }
        end
    end
    return subclasses
end

InventoryValue:RegisterEvent("ADDON_LOADED", function(loadedAddonName)
    if loadedAddonName ~= addonName then
        return
    end
    -- Core has already created the settings table (it is listed first in the .toc).
    if InventoryValue.settings.countedConsumableSubclasses == nil then
        InventoryValue.settings.countedConsumableSubclasses = {}
    end
end)
