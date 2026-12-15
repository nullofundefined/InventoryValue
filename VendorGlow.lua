local _, InventoryValue = ...

-- While a vendor window is open, shows which bag items count toward the total,
-- by putting a green glow and a gold coin on their slots. Those are the items
-- the player could sell: the ones in the scans' `items` lists. The glow and the
-- coin each have their own setting.
local VendorGlow = {}
InventoryValue.VendorGlow = VendorGlow

local isVendorOpen = false

-- Draws or clears the marks to match the items, the vendor state and the settings.
function VendorGlow:Update(countedItems)
    if isVendorOpen then
        InventoryValue.Highlight:Apply(countedItems,
            InventoryValue.settings.vendorGlow, InventoryValue.settings.vendorCoin)
    else
        InventoryValue.Highlight:Clear()
    end
end

function VendorGlow:SetEnabled(isEnabled)
    InventoryValue.settings.vendorGlow = isEnabled
    InventoryValue.UI:Refresh()
end

function VendorGlow:SetCoinEnabled(isEnabled)
    InventoryValue.settings.vendorCoin = isEnabled
    InventoryValue.UI:Refresh()
end

-- `onBagFrameShown` redraws the marks when a bag window opens.
function VendorGlow:Initialize(onBagFrameShown)
    InventoryValue.Highlight:Initialize(onBagFrameShown)
end

InventoryValue:RegisterEvent("MERCHANT_SHOW", function()
    isVendorOpen = true
    InventoryValue.UI:Refresh()
end)

InventoryValue:RegisterEvent("MERCHANT_CLOSED", function()
    isVendorOpen = false
    InventoryValue.Highlight:Clear()
end)
