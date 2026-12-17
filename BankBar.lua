local _, InventoryValue = ...

-- The whole bank's value, left of the money bar of the bank window. It also
-- keeps the one record of whether the bank is open: the client gives the bank
-- contents to addons for that time only.
local BankBar = {}
InventoryValue.BankBar = BankBar

local BAR_WIDTH = 330
local BAR_HEIGHT = 14
-- Space between the text and the money bar.
local MONEY_BAR_GAP = 8
local TOOLTIP_TITLE = "Bank vendor value"

local isBankOpen = false
local valueButton = nil
local lastScan = nil

local function createValueButton(bankPanel, moneyFrame)
    local button = CreateFrame("Button", nil, bankPanel)
    button:SetWidth(BAR_WIDTH)
    button:SetHeight(BAR_HEIGHT)
    button:SetPoint("RIGHT", moneyFrame, "LEFT", -MONEY_BAR_GAP, 0)
    button:SetFrameLevel(moneyFrame:GetFrameLevel() + 1)

    local label = button:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    label:SetPoint("RIGHT", button, "RIGHT", 0, 0)
    label:SetJustifyH("RIGHT")
    button.bankLabel = label

    button:SetScript("OnEnter", function(self)
        InventoryValue.UI:ShowTooltip(self, TOOLTIP_TITLE, lastScan)
    end)
    button:SetScript("OnClick", function()
        InventoryValue.Options:Open()
    end)
    button:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    return button
end

-- The bank frames exist for sure once the bank has opened.
local function createOnBankWindow()
    if BankPanel == nil or BankPanel.MoneyFrame == nil then
        print("InventoryValue: could not find the bank money bar to attach to.")
        return
    end
    valueButton = createValueButton(BankPanel, BankPanel.MoneyFrame)
end

function BankBar:IsBankOpen()
    return isBankOpen
end

function BankBar:Update(scan)
    lastScan = scan
    if valueButton == nil then
        return
    end

    local labelText = InventoryValue.Money:FormatWithIcons(scan.totalCopper)
    if scan.auctionCopper ~= nil then
        labelText = labelText .. "   " .. InventoryValue.UI:FormatAuctionTotal(scan.auctionCopper)
    end
    valueButton.bankLabel:SetText(labelText)

    if InventoryValue.settings.showLabel then
        valueButton:Show()
    else
        valueButton:Hide()
    end
end

InventoryValue:RegisterEvent("BANKFRAME_OPENED", function()
    isBankOpen = true
    if valueButton == nil then
        createOnBankWindow()
    end
    InventoryValue.UI:Refresh()
end)

InventoryValue:RegisterEvent("BANKFRAME_CLOSED", function()
    isBankOpen = false
end)
