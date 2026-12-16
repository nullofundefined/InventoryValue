local _, InventoryValue = ...

-- While a vendor window is open, marks the bag slots the scans ask for with a
-- small icon: the vendor icon on items the vendor total counts, and the auction
-- symbol on those items when they are worth much more at the auction house.
-- Items the vendor will not buy get no mark. The player can turn the
-- marks off.
local VendorMarks = {}
InventoryValue.VendorMarks = VendorMarks

local isVendorOpen = false

-- Draws or clears the marks to match the scans, the vendor state and the setting.
function VendorMarks:Update(marks)
    if isVendorOpen and InventoryValue.settings.vendorMarks then
        InventoryValue.Highlight:Apply(marks)
    else
        InventoryValue.Highlight:Clear()
    end
end

function VendorMarks:SetEnabled(isEnabled)
    InventoryValue.settings.vendorMarks = isEnabled
    InventoryValue.UI:Refresh()
end

-- `onBagFrameShown` redraws the marks when a bag window opens.
function VendorMarks:Initialize(onBagFrameShown)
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
