local _, InventoryValue = ...

local Valuation = {}
InventoryValue.Valuation = Valuation

if type(Enum) ~= "table" or type(Enum.BagIndex) ~= "table"
    or type(Enum.BagIndex.ReagentBag) ~= "number" then
    error("InventoryValue: this client does not define Enum.BagIndex.ReagentBag")
end

Valuation.REAGENT_BAG_ID = Enum.BagIndex.ReagentBag

-- Backpack plus the four equipped bag slots. The reagent bag has its own total.
local INVENTORY_BAG_IDS = { 0, 1, 2, 3, 4 }
local REAGENT_BAG_IDS = { Valuation.REAGENT_BAG_ID }

-- Reads every item in the given bags and adds up what a vendor would pay.
-- Each entry in `items` also carries its `bagId` and `slotIndex`.
-- Returns {
--   totalCopper        = number,
--   items              = { { name, link, count, unitCopper, stackCopper }, ... }
--                        sorted most valuable stack first,
--   unknownLinks       = item links whose data has not loaded yet,
--   noVendorValueCount = number of stacks a vendor would not buy,
--   excludedCount      = number of stacks left out of the total by Exclusions
--                        (consumables, profession tools, equipment set items, ignored items),
-- }
local function scanBagList(bagIds)
    local scan = {
        totalCopper = 0,
        items = {},
        unknownLinks = {},
        noVendorValueCount = 0,
        excludedCount = 0,
    }

    for _, bagId in ipairs(bagIds) do
        local slotCount = InventoryValue.Container:GetNumSlots(bagId)
        for slotIndex = 1, slotCount do
            local bagItem = InventoryValue.Container:GetItem(bagId, slotIndex)
            if bagItem ~= nil then
                local name, _, _, _, _, _, _, _, _, _, sellPrice, classID, subclassID = C_Item.GetItemInfo(bagItem.link)
                if name == nil then
                    scan.unknownLinks[#scan.unknownLinks + 1] = bagItem.link
                else
                    -- Items a vendor will not buy have a price of zero.
                    local unitCopper = sellPrice or 0
                    local isInEquipmentSet = InventoryValue.Container:IsInEquipmentSet(bagId, slotIndex)
                    if unitCopper > 0 and InventoryValue.Exclusions:IsExcluded(
                        bagItem.itemId, classID, subclassID, isInEquipmentSet) then
                        scan.excludedCount = scan.excludedCount + 1
                    elseif unitCopper > 0 then
                        local stackCopper = unitCopper * bagItem.count
                        scan.totalCopper = scan.totalCopper + stackCopper
                        scan.items[#scan.items + 1] = {
                            name = name,
                            link = bagItem.link,
                            bagId = bagId,
                            slotIndex = slotIndex,
                            count = bagItem.count,
                            unitCopper = unitCopper,
                            stackCopper = stackCopper,
                        }
                    else
                        scan.noVendorValueCount = scan.noVendorValueCount + 1
                    end
                end
            end
        end
    end

    table.sort(scan.items, function(firstItem, secondItem)
        return firstItem.stackCopper > secondItem.stackCopper
    end)

    return scan
end

-- The backpack and the four equipped bags.
function Valuation:ScanBags()
    return scanBagList(INVENTORY_BAG_IDS)
end

function Valuation:ScanReagentBag()
    return scanBagList(REAGENT_BAG_IDS)
end
