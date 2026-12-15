local _, InventoryValue = ...

-- When a vendor window opens, sells the grey items the vendor total counts: the
-- same rule as the total, so equipment set items, ignored items, always-ignored
-- items and profession tools stay. The player can turn this off. It sells once
-- for each time the window opens, and tells the player what it sold.
local AutoSell = {}
InventoryValue.AutoSell = AutoSell

function AutoSell:SellGreyItems()
    local soldItemCount = 0
    local soldCopper = 0
    for _, greyStack in ipairs(InventoryValue.Valuation:ListSellableGreyStacks()) do
        InventoryValue.Container:Sell(greyStack.bagId, greyStack.slotIndex)
        soldItemCount = soldItemCount + greyStack.count
        soldCopper = soldCopper + greyStack.stackCopper
    end

    if soldItemCount > 0 then
        print(string.format("|cffffd700InventoryValue:|r Sold %d grey items for %s.",
            soldItemCount, InventoryValue.Money:FormatShort(soldCopper)))
    end
end

InventoryValue:RegisterEvent("MERCHANT_SHOW", function()
    if InventoryValue.settings.autoSellGrey then
        AutoSell:SellGreyItems()
    end
end)
