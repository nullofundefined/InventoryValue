local _, InventoryValue = ...

-- While a vendor window is open, marks the bag slots the scans ask for: a green
-- glow and a gold coin on items the vendor total counts, and the auction symbol
-- on items worth much more at the auction house. The glow and the icon each
-- have their own setting.
local VendorGlow = {}
InventoryValue.VendorGlow = VendorGlow

local isVendorOpen = false

-- Draws or clears the marks to match the scans, the vendor state and the settings.
function VendorGlow:Update(marks)
    if isVendorOpen then
        InventoryValue.Highlight:Apply(marks,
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
