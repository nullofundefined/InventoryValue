local _, InventoryValue = ...

local Valuation = {}
InventoryValue.Valuation = Valuation

if type(Enum) ~= "table" or type(Enum.BagIndex) ~= "table"
    or type(Enum.BagIndex.ReagentBag) ~= "number" then
    error("InventoryValue: this client does not define Enum.BagIndex.ReagentBag")
end

Valuation.REAGENT_BAG_ID = Enum.BagIndex.ReagentBag

-- The bank is made of the character bank tabs the client lists. A tab the
-- player does not have holds no slots.
local BANK_TAB_COUNT = 9
local BANK_BAG_IDS = {}
for tabNumber = 1, BANK_TAB_COUNT do
    local bankBagId = Enum.BagIndex["CharacterBankTab_" .. tabNumber]
    if type(bankBagId) ~= "number" then
        error("InventoryValue: this client does not define Enum.BagIndex.CharacterBankTab_" .. tabNumber)
    end
    BANK_BAG_IDS[tabNumber] = bankBagId
end

-- An item is worth listing at the auction house when it can get at least this
-- many times the vendor price.
local CLEARLY_MORE_FACTOR = 2

-- Backpack plus the four equipped bag slots. The reagent bag has its own total.
local INVENTORY_BAG_IDS = { 0, 1, 2, 3, 4 }
local REAGENT_BAG_IDS = { Valuation.REAGENT_BAG_ID }
local ALL_BAG_IDS = { 0, 1, 2, 3, 4, Valuation.REAGENT_BAG_ID }

-- The quality number the client gives grey items.
local POOR_QUALITY = 0

-- Reads every item in the given bags and adds up what a vendor would pay.
-- Each entry in `items` also carries its `bagId` and `slotIndex`.
-- Returns {
--   totalCopper        = number,
--   items              = { { name, link, count, unitCopper, stackCopper }, ... }
--                        sorted most valuable stack first,
--   unknownLinks       = item links whose data has not loaded yet,
--   noVendorValueCount = number of stacks a vendor would not buy,
--   rows               = one entry per stack, in bag order, with what was decided
--                        and why (`quality` is the item quality number;
--                        `vendorStatus` is "counted", "no vendor price",
--                        "left out" or "loading"; `auctionStatus` is nil, "counted",
--                        "soulbound", "no price" or "left out"; plus the prices
--                        and `exclusionReason`),
--   marks              = { { bagId, slotIndex, icon }, ... }: the slots to mark
--                        at a vendor, `icon` being "vendor" or "auction",
--   auctionSourceName  = name of the addon the auction prices come from, or nil,
--   auctionCopper      = what the auction house would give, or nil when auction
--                        prices are off or the chosen source is not installed,
--   auctionUnpricedCount = stacks that could be auctioned but have no price,
--   excludedCount      = number of stacks left out of the total by Exclusions
--                        (consumables, profession tools, equipment set items, ignored items),
-- }
local function addMark(scan, bagId, slotIndex, icon)
    scan.marks[#scan.marks + 1] = { bagId = bagId, slotIndex = slotIndex, icon = icon }
end

local function scanBagList(bagIds)
    local scan = {
        totalCopper = 0,
        items = {},
        rows = {},
        marks = {},
        unknownLinks = {},
        noVendorValueCount = 0,
        excludedCount = 0,
        auctionUnpricedCount = 0,
    }
    local auctionSource = InventoryValue.AuctionPrices:GetActiveSource()
    if auctionSource ~= nil then
        scan.auctionCopper = 0
        scan.auctionSourceName = auctionSource.name
    end

    for _, bagId in ipairs(bagIds) do
        local slotCount = InventoryValue.Container:GetNumSlots(bagId)
        for slotIndex = 1, slotCount do
            local bagItem = InventoryValue.Container:GetItem(bagId, slotIndex)
            if bagItem ~= nil then
                local row = {
                    link = bagItem.link, bagId = bagId, slotIndex = slotIndex, count = bagItem.count,
                }
                scan.rows[#scan.rows + 1] = row
                local name, _, quality, _, _, _, _, _, _, _, sellPrice, classID, subclassID = C_Item.GetItemInfo(bagItem.link)
                if name == nil then
                    row.vendorStatus = "loading"
                    scan.unknownLinks[#scan.unknownLinks + 1] = bagItem.link
                else
                    -- Items a vendor will not buy have a price of zero.
                    local unitCopper = sellPrice or 0
                    local exclusionReason = InventoryValue.Exclusions:GetExclusionReason(bagItem.itemId, classID,
                        subclassID, InventoryValue.Container:IsInEquipmentSet(bagId, slotIndex))
                    row.name = name
                    row.quality = quality
                    row.vendorUnitCopper = unitCopper
                    row.exclusionReason = exclusionReason

                    local auctionUnitCopper = nil
                    if auctionSource ~= nil then
                        if exclusionReason ~= nil then
                            row.auctionStatus = "left out"
                        elseif InventoryValue.Container:IsBound(bagId, slotIndex) then
                            row.isBound = true
                            row.auctionStatus = "soulbound"
                        else
                            row.isBound = false
                            auctionUnitCopper = auctionSource.getUnitPrice(bagItem.link)
                            if auctionUnitCopper == nil then
                                row.auctionStatus = "no price"
                                scan.auctionUnpricedCount = scan.auctionUnpricedCount + 1
                            else
                                row.auctionStatus = "counted"
                                row.auctionUnitCopper = auctionUnitCopper
                                scan.auctionCopper = scan.auctionCopper + auctionUnitCopper * bagItem.count
                            end
                        end
                    end

                    if unitCopper == 0 then
                        row.vendorStatus = "no vendor price"
                        scan.noVendorValueCount = scan.noVendorValueCount + 1
                    elseif exclusionReason ~= nil then
                        row.vendorStatus = "left out"
                        scan.excludedCount = scan.excludedCount + 1
                    else
                        row.vendorStatus = "counted"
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
                        local isWorthListing = auctionUnitCopper ~= nil
                            and auctionUnitCopper >= CLEARLY_MORE_FACTOR * unitCopper
                        addMark(scan, bagId, slotIndex, isWorthListing and "auction" or "vendor")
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

-- The whole bank. The client has its contents while the bank is open.
function Valuation:ScanBank()
    return scanBagList(BANK_BAG_IDS)
end

-- The grey stacks in every bag that a vendor buys and that no exclusion keeps:
-- the same rule that counts a stack toward the vendor total. Stacks whose data
-- has not loaded yet are not listed. Each entry has `bagId`, `slotIndex`,
-- `count` and `stackCopper`.
function Valuation:ListSellableGreyStacks()
    local greyStacks = {}
    for _, row in ipairs(scanBagList(ALL_BAG_IDS).rows) do
        if row.vendorStatus == "counted" and row.quality == POOR_QUALITY then
            greyStacks[#greyStacks + 1] = {
                bagId = row.bagId,
                slotIndex = row.slotIndex,
                count = row.count,
                stackCopper = row.vendorUnitCopper * row.count,
            }
        end
    end
    return greyStacks
end
