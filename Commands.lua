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

    if scan.protectedCount > 0 then
        printLine(string.format("%d stacks are protected and never suggested.", scan.protectedCount))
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

local function requireItemId(argument, commandName)
    local itemId = InventoryValue.Protection:ParseItemId(argument)
    if itemId == nil then
        printLine("usage: /iv " .. commandName .. " <item link or item id>  (shift-click an item to paste its link)")
    end
    return itemId
end

local function describeItem(itemId)
    local itemName = GetItemInfo(itemId)
    return string.format("%s (%d)", itemName or "unknown item", itemId)
end

local function protectItem(argument)
    local itemId = requireItemId(argument, "protect")
    if itemId == nil then
        return
    end
    InventoryValue.Protection:SetManuallyProtected(itemId, true)
    InventoryValue.UI:Refresh()
    printLine("protected " .. describeItem(itemId))
end

local function unprotectItem(argument)
    local itemId = requireItemId(argument, "unprotect")
    if itemId == nil then
        return
    end
    InventoryValue.Protection:SetManuallyProtected(itemId, false)
    InventoryValue.UI:Refresh()
    printLine("no longer protected by hand: " .. describeItem(itemId))
end

local function listProtectedItems()
    local itemIds = InventoryValue.Protection:GetManuallyProtectedItemIds()
    if #itemIds == 0 then
        printLine("no items protected by hand.")
        return
    end
    printLine("protected by hand:")
    for _, itemId in ipairs(itemIds) do
        printLine("  " .. describeItem(itemId))
    end
end

-- Shows what the addon detected, to check the client's profession data.
local function printProfessions()
    local knownSkillLines = InventoryValue.Protection:GetKnownSkillLines()
    local skillLineIds = {}
    for skillLineId in pairs(knownSkillLines) do
        skillLineIds[#skillLineIds + 1] = skillLineId
    end
    table.sort(skillLineIds)
    if #skillLineIds == 0 then
        printLine("no professions detected.")
    else
        printLine("profession ids: " .. table.concat(skillLineIds, ", "))
    end

    local knownRecipeCount = InventoryValue.Protection:RememberKnownRecipeReagents()
    printLine(string.format("%d known recipes read, %d reagents protected.",
        knownRecipeCount, InventoryValue.Protection:GetRememberedReagentCount()))
    InventoryValue.UI:Refresh()
end

local subcommands = {
    highlight = toggleHighlight,
    protect = protectItem,
    unprotect = unprotectItem,
    protected = listProtectedItems,
    professions = printProfessions,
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

local USAGE = "usage: /iv [show | hide | refresh | highlight | protect <item> | unprotect <item> | protected | professions]"

SLASH_INVENTORYVALUE1 = "/iv"
SlashCmdList["INVENTORYVALUE"] = function(input)
    local subcommandName, argument = input:match("^%s*(%S*)%s*(.-)%s*$")
    if subcommandName == "" then
        printSummary()
        return
    end
    local subcommand = subcommands[string.lower(subcommandName)]
    if subcommand == nil then
        printLine(USAGE)
        return
    end
    subcommand(argument)
end
