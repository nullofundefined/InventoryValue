local addonName, InventoryValue = ...

-- Decides which items are left out of the bag total:
--   * consumables (potions, elixirs, flasks, food and so on): the player keeps
--     them to use, not to sell. The player chooses which consumable categories
--     (item subclasses) DO count; by default none do.
--   * profession tools (the IDs below): kept to work with. The player can turn
--     on counting them; by default they are left out.
--   * items that are always ignored (the IDs below), with no setting.
--   * items the player ignores from the options window (one list for the
--     whole account).
--   * items that are in an equipment set: kept to wear, with no setting.
local Exclusions = {}
InventoryValue.Exclusions = Exclusions

if type(Enum) ~= "table" or type(Enum.ItemClass) ~= "table"
    or type(Enum.ItemClass.Consumable) ~= "number" then
    error("InventoryValue: this client does not define Enum.ItemClass.Consumable")
end

local CONSUMABLE_CLASS_ID = Enum.ItemClass.Consumable

-- Item IDs the player confirmed in the game.
local ALWAYS_IGNORED_ITEM_IDS = {
    [11122] = true,  -- Carrot on a Stick
    [211527] = true, -- Cozy Sleeping Bag
}

local PROFESSION_TOOL_ITEM_IDS = {
    [2901] = true,  -- Mining Pick
    [5956] = true,  -- Blacksmith Hammer
    [6219] = true,  -- Arclight Spanner
    [10498] = true, -- Gyromatic Micro-Adjustor
    [7005] = true,  -- Skinning Knife
    [6256] = true,  -- Fishing Pole
    [6365] = true,  -- Strong Fishing Pole
    [6367] = true,  -- Big Iron Fishing Pole
}

-- The consumable subclasses the options window offers, in display order (as
-- the client numbers them: 0 explosives, 1 potions, 2 elixirs, 3 flasks,
-- 4 scrolls, 5 food and drink, 7 bandages). "Permanent" (6) and "Other" (8) are
-- not offered because their names say too little about what they hold. They
-- stay left out of the total, like any subclass that is not ticked.
local OFFERED_SUBCLASS_IDS = { 0, 1, 2, 3, 4, 5, 7 }

-- Why the item is left out of the total, as a short text, or nil when it is
-- not left out. `itemId` may be nil for a link that has no item ID. A consumable
-- subclass the options list does not know is left out too, so "all consumables
-- are excluded" holds for any subclass the client adds.
function Exclusions:GetExclusionReason(itemId, classID, subclassID, isInEquipmentSet)
    if isInEquipmentSet then
        return "in an equipment set"
    end
    if itemId ~= nil then
        if ALWAYS_IGNORED_ITEM_IDS[itemId] then
            return "always ignored"
        end
        if PROFESSION_TOOL_ITEM_IDS[itemId] and not self:AreProfessionToolsCounted() then
            return "profession tool"
        end
        if InventoryValue.settings.ignoredItemIds[itemId] then
            return "on your ignore list"
        end
    end
    if classID == CONSUMABLE_CLASS_ID and not self:IsSubclassCounted(subclassID) then
        return "consumable category not counted"
    end
    return nil
end

-- True when the item is left out of the total.
function Exclusions:IsExcluded(itemId, classID, subclassID, isInEquipmentSet)
    return self:GetExclusionReason(itemId, classID, subclassID, isInEquipmentSet) ~= nil
end

-- Reads an item ID from an item link ("|Hitem:2901::::|h[Mining Pick]|h"), from
-- "item:2901", or from a plain number. Returns nil for anything else.
function Exclusions:ParseItemId(text)
    if type(text) ~= "string" then
        return nil
    end
    local itemIdText = text:match("item:(%d+)") or text:match("^%s*(%d+)%s*$")
    return tonumber(itemIdText)
end

function Exclusions:AddIgnoredItem(itemId)
    if type(itemId) ~= "number" then
        error("InventoryValue: an ignored item needs a number as item ID", 2)
    end
    InventoryValue.settings.ignoredItemIds[itemId] = true
end

function Exclusions:RemoveIgnoredItem(itemId)
    InventoryValue.settings.ignoredItemIds[itemId] = nil
end

-- The ignored item IDs, lowest first.
function Exclusions:GetIgnoredItemIds()
    local itemIds = {}
    for itemId in pairs(InventoryValue.settings.ignoredItemIds) do
        itemIds[#itemIds + 1] = itemId
    end
    table.sort(itemIds)
    return itemIds
end

function Exclusions:AreProfessionToolsCounted()
    return InventoryValue.settings.countProfessionTools == true
end

function Exclusions:SetProfessionToolsCounted(isCounted)
    InventoryValue.settings.countProfessionTools = isCounted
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
    if InventoryValue.settings.ignoredItemIds == nil then
        InventoryValue.settings.ignoredItemIds = {}
    end
end)
