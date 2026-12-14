local _, InventoryValue = ...

local Valuation = {}
InventoryValue.Valuation = Valuation

if type(Enum) ~= "table" or type(Enum.BagIndex) ~= "table"
    or type(Enum.BagIndex.ReagentBag) ~= "number" then
    error("InventoryValue: this client does not define Enum.BagIndex.ReagentBag")
end

-- Backpack, the four equipped bag slots, and the reagent bag slot.
local INVENTORY_BAG_IDS = { 0, 1, 2, 3, 4, Enum.BagIndex.ReagentBag }

-- Items the vendor will not buy never appear in `items`, so they are never
-- suggested: a value of zero often means a quest item, not junk. On a tie the
-- earlier slot wins, which keeps the suggestion stable between refreshes.
local function findLowestValueItem(items)
    local lowestItem = nil
    for _, item in ipairs(items) do
        if lowestItem == nil
            or item.stackCopper < lowestItem.stackCopper
            or (item.stackCopper == lowestItem.stackCopper
                and (item.bagId < lowestItem.bagId
                    or (item.bagId == lowestItem.bagId and item.slotIndex < lowestItem.slotIndex))) then
            lowestItem = item
        end
    end
    return lowestItem
end

-- Reads every item in the player's bags and adds up what a vendor would pay.
-- Returns {
--   totalCopper        = number,
--   items              = { { name, link, count, unitCopper, stackCopper }, ... }
--                        sorted most valuable stack first,
--   unknownLinks       = item links whose data has not loaded yet,
--   noVendorValueCount = number of stacks a vendor would not buy,
--   totalSlotCount     = number of slots across all bags,
--   emptySlotCount     = number of slots with nothing in them,
--   isFull             = true when there are slots and none of them is empty,
--   removalCandidate   = when the bags are full, the sellable stack with the
--                        lowest stack value (the cheapest one to give up to
--                        make space); nil otherwise or when nothing is sellable,
-- }
-- Each entry in `items` also carries its `bagId` and `slotIndex`.
function Valuation:ScanBags()
    local scan = {
        totalCopper = 0,
        items = {},
        unknownLinks = {},
        noVendorValueCount = 0,
        totalSlotCount = 0,
        emptySlotCount = 0,
        isFull = false,
        removalCandidate = nil,
    }

    for _, bagId in ipairs(INVENTORY_BAG_IDS) do
        local slotCount = InventoryValue.Container:GetNumSlots(bagId)
        scan.totalSlotCount = scan.totalSlotCount + slotCount
        for slotIndex = 1, slotCount do
            local bagItem = InventoryValue.Container:GetItem(bagId, slotIndex)
            if bagItem == nil then
                scan.emptySlotCount = scan.emptySlotCount + 1
            else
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

    scan.isFull = scan.totalSlotCount > 0 and scan.emptySlotCount == 0
    if scan.isFull then
        scan.removalCandidate = findLowestValueItem(scan.items)
    end

    return scan
end
