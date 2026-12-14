local _, InventoryValue = ...

local function printLine(message)
    print("|cffffd700InventoryValue:|r " .. message)
end

local function printSummary()
    local scan = InventoryValue.Valuation:ScanBags()
    printLine("bag vendor value: " .. InventoryValue.Money:FormatShort(scan.totalCopper))
    printLine(string.format("%d sellable stacks, %d stacks without vendor value.",
        #scan.items, scan.noVendorValueCount))
    if #scan.unknownLinks > 0 then
        printLine(string.format("%d items have not loaded yet; the total updates when they do.",
            #scan.unknownLinks))
    end

    if scan.removalCandidate ~= nil then
        local candidate = scan.removalCandidate
        printLine(string.format("bags full. lowest value to remove: %dx %s - %s",
            candidate.count, candidate.name, InventoryValue.Money:FormatShort(candidate.stackCopper)))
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

local function toggleHighlight()
    local settings = InventoryValue.settings
    settings.highlightLowestValue = not settings.highlightLowestValue
    InventoryValue.UI:Refresh()
    if settings.highlightLowestValue then
        printLine("lowest-value highlight on.")
    else
        printLine("lowest-value highlight off.")
    end
end

local subcommands = {
    highlight = toggleHighlight,
    value = printSummary,
    refresh = function()
        InventoryValue.UI:Refresh()
        printLine("refreshed.")
    end,
    show = function()
        setLabelVisible(true)
    end,
    hide = function()
        setLabelVisible(false)
    end,
}

local USAGE = "usage: /iv [show | hide | refresh | highlight]"

SLASH_INVENTORYVALUE1 = "/iv"
SlashCmdList["INVENTORYVALUE"] = function(input)
    local subcommandName = input:match("^%s*(%S*)")
    if subcommandName == "" then
        printSummary()
        return
    end
    local subcommand = subcommands[string.lower(subcommandName)]
    if subcommand == nil then
        printLine(USAGE)
        return
    end
    subcommand()
end
