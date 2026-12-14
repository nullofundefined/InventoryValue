local _, InventoryValue = ...

-- While a vendor window is open, shows which bag items count toward the total,
-- by putting a green border on their slots. Those are the items the player
-- could sell: the ones in the scan's `items` list.
local VendorGlow = {}
InventoryValue.VendorGlow = VendorGlow

local isVendorOpen = false

-- Draws or clears the borders to match the scan, the vendor state and the setting.
function VendorGlow:Update(scan)
    if isVendorOpen and InventoryValue.settings.vendorGlow then
        InventoryValue.Highlight:Apply(scan.items)
    else
        InventoryValue.Highlight:Clear()
    end
end

function VendorGlow:SetEnabled(isEnabled)
    InventoryValue.settings.vendorGlow = isEnabled
    InventoryValue.UI:Refresh()
end

-- `onBagFrameShown` redraws the borders when a bag window opens.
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
