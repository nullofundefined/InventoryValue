local _, InventoryValue = ...

local function printLine(message)
    print("|cffffd700InventoryValue:|r " .. message)
end

local function printSummary()
    local scan = InventoryValue.Valuation:ScanBags()
    printLine("bag vendor value: " .. InventoryValue.Money:FormatShort(scan.totalCopper))
    printLine(string.format("%d sellable stacks, %d stacks without vendor value.",
        #scan.items, scan.noVendorValueCount))
    if scan.auctionCopper ~= nil then
        printLine(string.format("auction value (%s): %s",
            scan.auctionSourceName, InventoryValue.Money:FormatShort(scan.auctionCopper)))
    end
    if #scan.unknownLinks > 0 then
        printLine(string.format("%d items have not loaded yet; the total updates when they do.",
            #scan.unknownLinks))
    end

    if scan.excludedCount > 0 then
        printLine(string.format("%d stacks are left out of the total. /iv options changes that.",
            scan.excludedCount))
    end

    local topCount = math.min(5, #scan.items)
    for index = 1, topCount do
        local item = scan.items[index]
        printLine(string.format("  %dx %s - %s",
            item.count, item.name, InventoryValue.Money:FormatShort(item.stackCopper)))
    end
end

local function setLabelVisible(isVisible)
    InventoryValue.settings.showLabel = isVisible
    InventoryValue.UI:SetLabelVisible(isVisible)
    if isVisible then
        printLine("label shown.")
    else
        printLine("label hidden. Use /iv show to bring it back.")
    end
end

local function toggleVendorGlow()
    local isEnabled = not InventoryValue.settings.vendorGlow
    InventoryValue.VendorGlow:SetEnabled(isEnabled)
    if isEnabled then
        printLine("vendor highlight on.")
    else
        printLine("vendor highlight off.")
    end
end

local Commands = {}
InventoryValue.Commands = Commands

local subcommands = {
    vendorglow = toggleVendorGlow,
    value = printSummary,
    refresh = function()
        InventoryValue.UI:Refresh()
        printLine("refreshed.")
    end,
    options = function()
        InventoryValue.Options:Open()
    end,
    show = function()
        setLabelVisible(true)
    end,
    hide = function()
        setLabelVisible(false)
    end,
}

-- Lets another addon add a subcommand. It does not appear in the usage text.
-- The handler gets the text after the subcommand's name.
function Commands:Register(subcommandName, handler)
    subcommands[subcommandName] = handler
end

local USAGE = "usage: /iv [show | hide | refresh | options | vendorglow]"

SLASH_INVENTORYVALUE1 = "/iv"
SlashCmdList["INVENTORYVALUE"] = function(input)
    local subcommandName, remainingText = input:match("^%s*(%S*)%s*(.*)$")
    if subcommandName == "" then
        printSummary()
        return
    end
    local subcommand = subcommands[string.lower(subcommandName)]
    if subcommand == nil then
        printLine(USAGE)
        return
    end
    subcommand(remainingText)
end
