local addonName, InventoryValue = ...

-- Auction prices from another addon. This is the only file that knows those
-- addons. The player turns the feature on and chooses the source.
local AuctionPrices = {}
InventoryValue.AuctionPrices = AuctionPrices

local TSM_PRICE_SOURCE = "DBMinBuyout"

-- In order of preference for the first selection. `getUnitPrice` returns copper
-- for one item, or nil when the source has no data for it.
local SOURCES = {
    {
        id = "tsm",
        name = "TradeSkillMaster",
        isInstalled = function()
            return type(TSM_API) == "table"
        end,
        getUnitPrice = function(itemLink)
            local itemString = TSM_API.ToItemString(itemLink)
            if itemString == nil then
                return nil
            end
            -- The second value is TSM's explanation when there is no price.
            local unitCopper = TSM_API.GetCustomPriceValue(TSM_PRICE_SOURCE, itemString)
            return unitCopper
        end,
    },
    {
        id = "auctionator",
        name = "Auctionator",
        isInstalled = function()
            return type(Auctionator) == "table" and type(Auctionator.API) == "table"
                and type(Auctionator.API.v1) == "table"
        end,
        getUnitPrice = function(itemLink)
            return Auctionator.API.v1.GetAuctionPriceByItemLink(addonName, itemLink)
        end,
    },
}

-- The sources the player can choose from, as { { id = string, name = string }, ... }.
function AuctionPrices:GetInstalledSources()
    local installedSources = {}
    for _, source in ipairs(SOURCES) do
        if source.isInstalled() then
            installedSources[#installedSources + 1] = source
        end
    end
    return installedSources
end

function AuctionPrices:IsEnabled()
    return InventoryValue.settings.useAuctionPrices == true
end

function AuctionPrices:SetEnabled(isEnabled)
    InventoryValue.settings.useAuctionPrices = isEnabled
    local firstSource = self:GetInstalledSources()[1]
    if isEnabled and InventoryValue.settings.auctionSource == nil and firstSource ~= nil then
        InventoryValue.settings.auctionSource = firstSource.id
    end
end

function AuctionPrices:SelectSource(sourceId)
    InventoryValue.settings.auctionSource = sourceId
end

-- The chosen source, or nil when the feature is off or that addon is not
-- installed. Another source is never used in its place.
function AuctionPrices:GetActiveSource()
    if not self:IsEnabled() then
        return nil
    end
    for _, source in ipairs(self:GetInstalledSources()) do
        if source.id == InventoryValue.settings.auctionSource then
            return source
        end
    end
    return nil
end
