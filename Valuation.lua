local _, InventoryValue = ...

local Valuation = {}
InventoryValue.Valuation = Valuation

if type(Enum) ~= "table" or type(Enum.BagIndex) ~= "table"
    or type(Enum.BagIndex.ReagentBag) ~= "number" then
    error("InventoryValue: this client does not define Enum.BagIndex.ReagentBag")
end

-- Backpack, the four equipped bag slots, and the reagent bag slot.
local INVENTORY_BAG_IDS = { 0, 1, 2, 3, 4, Enum.BagIndex.ReagentBag }

-- Reads every item in the player's bags and adds up what a vendor would pay.
-- Returns {
--   totalCopper        = number,
--   items              = { { name, link, count, unitCopper, stackCopper }, ... }
--                        sorted most valuable stack first,
--   unknownLinks       = item links whose data has not loaded yet,
--   noVendorValueCount = number of stacks a vendor would not buy,
-- }
function Valuation:ScanBags()
    local scan = {
        totalCopper = 0,
        items = {},
        unknownLinks = {},
        noVendorValueCount = 0,
    }

    for _, bagId in ipairs(INVENTORY_BAG_IDS) do
        local slotCount = InventoryValue.Container:GetNumSlots(bagId)
        for slotIndex = 1, slotCount do
            local bagItem = InventoryValue.Container:GetItem(bagId, slotIndex)
            if bagItem ~= nil then
                local name, _, _, _, _, _, _, _, _, _, sellPrice = GetItemInfo(bagItem.link)
                if name == nil then
                    scan.unknownLinks[#scan.unknownLinks + 1] = bagItem.link
                else
                    -- Items a vendor will not buy have a price of zero.
                    local unitCopper = sellPrice or 0
                    if unitCopper > 0 then
                        local stackCopper = unitCopper * bagItem.count
                        scan.totalCopper = scan.totalCopper + stackCopper
                        scan.items[#scan.items + 1] = {
                            name = name,
                            link = bagItem.link,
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
