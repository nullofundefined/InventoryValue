-- Unit tests for the InventoryValue addon. Runs under plain Lua 5.1+ with no
-- game client:
--   lua tests/run.lua        (from the InventoryValue folder)
-- Loads the addon files in the order InventoryValue.toc lists them against
-- stubbed game APIs, so a wrong load order fails here too.

local ADDON_FOLDER = "."

-- ---------------------------------------------------------------------------
-- Game API stubs
-- ---------------------------------------------------------------------------

local registeredFrameEvents = {}
local capturedEventScript = nil
local createdFrames = {}
local createdFontStrings = {}
local chatLines = {}

local function createStubFrame(frameName)
    local stubFrame = { name = frameName, hidden = false }

    function stubFrame:GetName()
        return self.name
    end
    function stubFrame:RegisterEvent(eventName)
        registeredFrameEvents[eventName] = true
    end
    function stubFrame:SetScript(scriptName, handler)
        if scriptName == "OnEvent" then
            capturedEventScript = handler
        end
    end
    function stubFrame:CreateFontString()
        local fontString = {}
        function fontString:SetPoint() end
        function fontString:SetJustifyH() end
        function fontString:SetText(text)
            self.text = text
        end
        createdFontStrings[#createdFontStrings + 1] = fontString
        return fontString
    end
    function stubFrame:GetChildren()
        return
    end
    function stubFrame:SetPoint() end
    function stubFrame:HookScript() end
    -- Plain stub windows are closed; tests that need an open bag window replace it.
    function stubFrame:IsShown() return false end
    function stubFrame:GetFrameLevel()
        return 1
    end
    function stubFrame:SetFrameLevel() end
    function stubFrame:SetWidth() end
    function stubFrame:SetHeight() end
    function stubFrame:Show()
        self.hidden = false
    end
    function stubFrame:Hide()
        self.hidden = true
    end

    createdFrames[#createdFrames + 1] = stubFrame
    return stubFrame
end

function CreateFrame()
    return createStubFrame(nil)
end

local itemDatabase = {}

local TRADE_GOODS_CLASS_ID = 7
local TRADE_GOODS_SUBCLASS_ID = 5

local function defineItem(itemLink, name, sellPrice, classID, subclassID)
    itemDatabase[itemLink] = {
        name = name,
        sellPrice = sellPrice,
        classID = classID or TRADE_GOODS_CLASS_ID,
        subclassID = subclassID or TRADE_GOODS_SUBCLASS_ID,
    }
end

function GetItemInfo(itemLink)
    local item = itemDatabase[itemLink]
    if item == nil then
        return nil
    end
    return item.name, itemLink, 2, 1, 1, "Trade Goods", "", 20, "", "", item.sellPrice,
        item.classID, item.subclassID
end

function print(message)
    chatLines[#chatLines + 1] = tostring(message)
end

local bags = {}

local function createBag(bagId, slotCount)
    bags[bagId] = { slotCount = slotCount, slots = {} }
end

local function putItem(bagId, slotIndex, itemLink, count)
    local bag = assert(bags[bagId], "bag " .. bagId .. " does not exist")
    bag.slots[slotIndex] = { link = itemLink, count = count }
end

local function getBagSlot(bagId, slotIndex)
    local bag = bags[bagId]
    if bag == nil then
        return nil
    end
    return bag.slots[slotIndex]
end

C_Container = {
    GetContainerNumSlots = function(bagId)
        local bag = bags[bagId]
        if bag == nil then
            return 0
        end
        return bag.slotCount
    end,
    GetContainerItemLink = function(bagId, slotIndex)
        local slot = getBagSlot(bagId, slotIndex)
        return slot and slot.link
    end,
    GetContainerItemInfo = function(bagId, slotIndex)
        local slot = getBagSlot(bagId, slotIndex)
        if slot == nil then
            return nil
        end
        return { hyperlink = slot.link, stackCount = slot.count }
    end,
}

SlashCmdList = {}

NUM_CONTAINER_FRAMES = 7

Enum = { ItemClass = { Consumable = 0 } }

local consumableSubclassNames = {
    [0] = "Explosives", [1] = "Potions", [2] = "Elixirs", [3] = "Flasks", [4] = "Scrolls",
    [5] = "Food & Drink", [6] = "Permanent", [7] = "Bandages", [8] = "Other",
}

function GetItemSubClassInfo(classID, subclassID)
    if classID == 0 then
        return consumableSubclassNames[subclassID]
    end
    return nil
end



-- Timers do not run on their own; tests flush them to model the next frame.
local pendingTimerCallbacks = {}

C_Timer = {
    After = function(_, callback)
        pendingTimerCallbacks[#pendingTimerCallbacks + 1] = callback
    end,
}

local function flushTimers()
    local callbacksToRun = pendingTimerCallbacks
    pendingTimerCallbacks = {}
    for _, callback in ipairs(callbacksToRun) do
        callback()
    end
    return #callbacksToRun
end

-- ---------------------------------------------------------------------------
-- Test harness
-- ---------------------------------------------------------------------------

local passedCount = 0
local failedNames = {}

local function check(testName, testFunction)
    local succeeded, errorMessage = pcall(testFunction)
    if succeeded then
        passedCount = passedCount + 1
    else
        failedNames[#failedNames + 1] = testName .. ": " .. tostring(errorMessage)
    end
end

local function expectEqual(actual, expected, description)
    if actual ~= expected then
        error(string.format("%s: expected %s, got %s",
            description or "value", tostring(expected), tostring(actual)), 2)
    end
end

local function expectError(functionToRun, expectedFragment)
    local succeeded, errorMessage = pcall(functionToRun)
    if succeeded then
        error("expected an error containing '" .. expectedFragment .. "' but none was raised", 2)
    end
    if not tostring(errorMessage):find(expectedFragment, 1, true) then
        error("error '" .. tostring(errorMessage) .. "' does not contain '" .. expectedFragment .. "'", 2)
    end
end

-- ---------------------------------------------------------------------------
-- Load the addon in TOC order
-- ---------------------------------------------------------------------------

local InventoryValue = {}

-- A host may provide ReadAddonFile (tests/run.js does under fengari); plain Lua
-- falls back to io.open.
local function readAddonFile(relativePath)
    if ReadAddonFile ~= nil then
        return ReadAddonFile(relativePath)
    end
    local file = assert(io.open(relativePath, "r"))
    local contents = file:read("*a")
    file:close()
    return contents
end

local loadString = loadstring or load

local function loadAddon()
    local tocContents = readAddonFile(ADDON_FOLDER .. "/InventoryValue.toc")
    for line in tocContents:gmatch("[^\r\n]+") do
        line = line:gsub("%s+$", "")
        if line ~= "" and not line:match("^#") then
            local chunk = assert(loadString(readAddonFile(ADDON_FOLDER .. "/" .. line), "@" .. line))
            chunk("InventoryValue", InventoryValue)
        end
    end
end

loadAddon()

local function fireEvent(eventName, ...)
    assert(capturedEventScript ~= nil, "the addon did not set an OnEvent script")
    capturedEventScript(nil, eventName, ...)
end

-- ---------------------------------------------------------------------------
-- Fixtures
-- ---------------------------------------------------------------------------

local LINEN_CLOTH_LINK = "|cffffffff|Hitem:2589::::::::|h[Linen Cloth]|h|r"
local SWORD_LINK = "|cff9d9d9d|Hitem:4567::::::::|h[Worn Sword]|h|r"
local JUNK_LINK = "|cff9d9d9d|Hitem:7890::::::::|h[Broken Shell]|h|r"
local UNKNOWN_LINK = "|cffffffff|Hitem:9999::::::::|h[Mystery Item]|h|r"
local SILVER_ITEM_LINK = "|cffffffff|Hitem:1111::::::::|h[Silver Trinket]|h|r"

defineItem(LINEN_CLOTH_LINK, "Linen Cloth", 1)
defineItem(SWORD_LINK, "Worn Sword", 50000)
defineItem(JUNK_LINK, "Broken Shell", 0)
defineItem(SILVER_ITEM_LINK, "Silver Trinket", 100)

createBag(0, 16)
putItem(0, 1, LINEN_CLOTH_LINK, 20)
putItem(0, 2, JUNK_LINK, 3)
putItem(0, 3, UNKNOWN_LINK, 1)
createBag(1, 16)
putItem(1, 1, SWORD_LINK, 1)

-- ---------------------------------------------------------------------------
-- Tests
-- ---------------------------------------------------------------------------

check("addon registers its events", function()
    expectEqual(registeredFrameEvents["ADDON_LOADED"], true, "ADDON_LOADED")
    expectEqual(registeredFrameEvents["PLAYER_LOGIN"], true, "PLAYER_LOGIN")
    expectEqual(registeredFrameEvents["BAG_UPDATE"], true, "BAG_UPDATE")
end)

check("money splits into gold, silver and copper", function()
    local gold, silver, copper = InventoryValue.Money:ToParts(1234567)
    expectEqual(gold, 123, "gold")
    expectEqual(silver, 45, "silver")
    expectEqual(copper, 67, "copper")
end)

check("money rejects negative amounts", function()
    expectError(function()
        InventoryValue.Money:ToParts(-1)
    end, "non-negative")
end)

check("format short drops zero denominations", function()
    expectEqual(InventoryValue.Money:FormatShort(0), "0c", "zero")
    expectEqual(InventoryValue.Money:FormatShort(500), "5s", "silver only")
    expectEqual(InventoryValue.Money:FormatShort(10000), "1g", "gold only")
    expectEqual(InventoryValue.Money:FormatShort(50020), "5g 20c", "gold and copper")
end)

check("format number groups thousands", function()
    expectEqual(InventoryValue.Money:FormatNumber(1234567), "1,234,567", "large number")
    expectEqual(InventoryValue.Money:FormatNumber(999), "999", "small number")
end)

check("settings get defaults on addon load", function()
    fireEvent("ADDON_LOADED", "InventoryValue")
    expectEqual(InventoryValue.settings.showLabel, true, "showLabel default")
end)

check("bag scan adds up vendor prices per stack", function()
    local scan = InventoryValue.Valuation:ScanBags()
    expectEqual(scan.totalCopper, 50020, "total copper")
    expectEqual(#scan.items, 2, "sellable stacks")
    expectEqual(scan.items[1].name, "Worn Sword", "most valuable stack first")
    expectEqual(scan.items[2].stackCopper, 20, "stack price is unit price times count")
end)

local POTION_LINK = "|cffffffff|Hitem:929::::::::|h[Healing Potion]|h|r"
local SCROLL_LINK = "|cffffffff|Hitem:1180::::::::|h[Scroll of Stamina]|h|r"
local UNLISTED_CONSUMABLE_LINK = "|cffffffff|Hitem:8888::::::::|h[New Kind of Consumable]|h|r"
defineItem(POTION_LINK, "Healing Potion", 50, 0, 1)
defineItem(SCROLL_LINK, "Scroll of Stamina", 30, 0, 4)
defineItem(UNLISTED_CONSUMABLE_LINK, "New Kind of Consumable", 7, 0, 99)

local function scanBagWith(items)
    local savedBags = {}
    for bagId, bag in pairs(bags) do
        savedBags[bagId] = bag
        bags[bagId] = nil
    end
    createBag(0, #items)
    for slotIndex, stack in ipairs(items) do
        putItem(0, slotIndex, stack[1], stack[2])
    end
    local scan = InventoryValue.Valuation:ScanBags()
    bags[0] = nil
    for bagId, bag in pairs(savedBags) do
        bags[bagId] = bag
    end
    return scan
end

check("consumables are left out of the total by default", function()
    local scan = scanBagWith({ { SWORD_LINK, 1 }, { POTION_LINK, 5 }, { SCROLL_LINK, 2 } })
    expectEqual(scan.totalCopper, 50000, "total")
    expectEqual(#scan.items, 1, "counted stacks")
    expectEqual(scan.excludedCount, 2, "excluded stacks")
end)

check("a consumable subclass can be counted and un-counted", function()
    InventoryValue.Exclusions:SetSubclassCounted(1, true)
    local countedScan = scanBagWith({ { POTION_LINK, 5 }, { SCROLL_LINK, 2 } })
    InventoryValue.Exclusions:SetSubclassCounted(1, false)
    local uncountedScan = scanBagWith({ { POTION_LINK, 5 }, { SCROLL_LINK, 2 } })
    expectEqual(countedScan.totalCopper, 250, "total with potions counted")
    expectEqual(countedScan.excludedCount, 1, "scroll still excluded")
    expectEqual(uncountedScan.totalCopper, 0, "total with potions uncounted")
end)

check("a consumable subclass the list does not know is excluded", function()
    local scan = scanBagWith({ { UNLISTED_CONSUMABLE_LINK, 1 } })
    expectEqual(scan.totalCopper, 0, "total")
    expectEqual(scan.excludedCount, 1, "excluded stacks")
end)

check("subclass names come from C_Item when the client has no global lookup", function()
    local globalLookup = GetItemSubClassInfo
    GetItemSubClassInfo = nil
    C_Item = { GetItemSubClassInfo = globalLookup }
    local subclasses = InventoryValue.Exclusions:GetConsumableSubclasses()
    C_Item = nil
    GetItemSubClassInfo = globalLookup
    expectEqual(#subclasses, 7, "listed subclasses")
end)

check("subclass lookup fails loudly when the client has none", function()
    local globalLookup = GetItemSubClassInfo
    GetItemSubClassInfo = nil
    local succeeded = pcall(function() InventoryValue.Exclusions:GetConsumableSubclasses() end)
    GetItemSubClassInfo = globalLookup
    expectEqual(succeeded, false, "lookup succeeded")
end)

local SLEEPING_BAG_LINK = "|cffffffff|Hitem:211527::::::::|h[Cozy Sleeping Bag]|h|r"
local MINING_PICK_LINK = "|cffffffff|Hitem:2901::::::::|h[Mining Pick]|h|r"
defineItem(SLEEPING_BAG_LINK, "Cozy Sleeping Bag", 17)
defineItem(MINING_PICK_LINK, "Mining Pick", 5)

check("the Cozy Sleeping Bag is always left out", function()
    local scan = scanBagWith({ { SLEEPING_BAG_LINK, 1 }, { SWORD_LINK, 1 } })
    InventoryValue.Exclusions:SetProfessionToolsCounted(true)
    local scanWithToolsCounted = scanBagWith({ { SLEEPING_BAG_LINK, 1 } })
    InventoryValue.Exclusions:SetProfessionToolsCounted(false)
    expectEqual(scan.totalCopper, 50000, "total")
    expectEqual(scan.excludedCount, 1, "excluded stacks")
    expectEqual(scanWithToolsCounted.totalCopper, 0, "total when tools are counted")
end)

check("profession tools are left out unless the player counts them", function()
    local ignoredScan = scanBagWith({ { MINING_PICK_LINK, 1 }, { SWORD_LINK, 1 } })
    InventoryValue.Exclusions:SetProfessionToolsCounted(true)
    local countedScan = scanBagWith({ { MINING_PICK_LINK, 1 }, { SWORD_LINK, 1 } })
    InventoryValue.Exclusions:SetProfessionToolsCounted(false)
    expectEqual(ignoredScan.totalCopper, 50000, "total with tools ignored")
    expectEqual(ignoredScan.excludedCount, 1, "excluded stacks")
    expectEqual(countedScan.totalCopper, 50005, "total with tools counted")
end)

check("every listed tool is left out by default", function()
    for _, toolId in ipairs({ 2901, 5956, 6219, 10498, 7005, 6256, 6365, 6367 }) do
        expectEqual(InventoryValue.Exclusions:IsExcluded(toolId, 2, 1), true, "tool " .. toolId)
    end
end)

check("an item without an item ID is judged by its type only", function()
    expectEqual(InventoryValue.Exclusions:IsExcluded(nil, 2, 1), false, "no ID, weapon")
    expectEqual(InventoryValue.Exclusions:IsExcluded(nil, 0, 1), true, "no ID, potion")
end)

local IGNORED_LINK = "|cffffffff|Hitem:4242::::::::|h[Odd Trinket]|h|r"
defineItem(IGNORED_LINK, "Odd Trinket", 900)

check("an ignored item is left out of the total until it is removed", function()
    InventoryValue.Exclusions:AddIgnoredItem(4242)
    InventoryValue.Exclusions:AddIgnoredItem(4242)
    local ignoredScan = scanBagWith({ { IGNORED_LINK, 1 }, { SWORD_LINK, 1 } })
    local ignoredIds = InventoryValue.Exclusions:GetIgnoredItemIds()
    InventoryValue.Exclusions:RemoveIgnoredItem(4242)
    local restoredScan = scanBagWith({ { IGNORED_LINK, 1 }, { SWORD_LINK, 1 } })
    expectEqual(ignoredScan.totalCopper, 50000, "total while ignored")
    expectEqual(ignoredScan.excludedCount, 1, "excluded stacks")
    expectEqual(#ignoredIds, 1, "adding twice keeps one entry")
    expectEqual(restoredScan.totalCopper, 50900, "total after removing")
end)

check("ignored item IDs come back lowest first and live in the settings", function()
    InventoryValue.Exclusions:AddIgnoredItem(30)
    InventoryValue.Exclusions:AddIgnoredItem(10)
    InventoryValue.Exclusions:AddIgnoredItem(20)
    local ignoredIds = InventoryValue.Exclusions:GetIgnoredItemIds()
    local isSaved = InventoryValue.settings.ignoredItemIds[20]
    for _, itemId in ipairs({ 10, 20, 30 }) do
        InventoryValue.Exclusions:RemoveIgnoredItem(itemId)
    end
    expectEqual(table.concat(ignoredIds, ","), "10,20,30", "order")
    expectEqual(isSaved, true, "stored in the settings table")
end)

check("an item ID is read from links, item strings and numbers only", function()
    expectEqual(InventoryValue.Exclusions:ParseItemId(IGNORED_LINK), 4242, "link")
    expectEqual(InventoryValue.Exclusions:ParseItemId("item:4242"), 4242, "item string")
    expectEqual(InventoryValue.Exclusions:ParseItemId(" 4242 "), 4242, "number")
    expectEqual(InventoryValue.Exclusions:ParseItemId("mining pick"), nil, "text")
    expectEqual(InventoryValue.Exclusions:ParseItemId(""), nil, "empty")
    expectEqual(InventoryValue.Exclusions:ParseItemId(nil), nil, "nil")
end)

check("an ignored item needs a number as ID", function()
    expectError(function()
        InventoryValue.Exclusions:AddIgnoredItem("4242")
    end, "number")
end)

check("items that are not consumables are never excluded", function()
    expectEqual(InventoryValue.Exclusions:IsExcluded(1234, 2, 1), false, "weapon")
    expectEqual(InventoryValue.Exclusions:IsExcluded(1235, 7, 5), false, "trade goods")
end)

check("the options list leaves out Permanent and Other", function()
    local subclasses = InventoryValue.Exclusions:GetConsumableSubclasses()
    expectEqual(#subclasses, 7, "listed subclasses")
    expectEqual(subclasses[2].name, "Potions", "second entry name")
    expectEqual(subclasses[2].id, 1, "second entry id")
    for _, subclass in ipairs(subclasses) do
        expectEqual(subclass.name ~= "Permanent" and subclass.name ~= "Other", true, "offered " .. subclass.name)
    end
end)

check("the options window lists categories and saves the choices", function()
    local checkButtons = {}
    local originalCreateFrame = CreateFrame
    local function createLooseFrame(frameType)
        local frame = { frameType = frameType, scripts = {}, checked = false }
        function frame:SetScript(scriptName, handler) self.scripts[scriptName] = handler end
        function frame:SetChecked(isChecked) self.checked = isChecked end
        function frame:GetChecked() return self.checked end
        function frame:Show() self.shown = true end
        return setmetatable(frame, { __index = function()
            return function() return createLooseFrame("Region") end
        end })
    end
    CreateFrame = function(frameType)
        local frame = createLooseFrame(frameType)
        if frameType == "CheckButton" then
            checkButtons[#checkButtons + 1] = frame
        end
        return frame
    end
    UIParent = {}
    UISpecialFrames = {}

    InventoryValue.Options:Open()
    CreateFrame = originalCreateFrame

    expectEqual(#checkButtons, 9, "two toggles plus one checkbox per category")
    expectEqual(checkButtons[1].checked, true, "vendor highlight starts ticked")
    expectEqual(checkButtons[2].checked, false, "profession tools start unticked")
    expectEqual(checkButtons[4].checked, false, "potions start unticked")

    checkButtons[4]:SetChecked(true)
    checkButtons[4].scripts["OnClick"](checkButtons[4])
    local isCountedAfterTick = InventoryValue.Exclusions:IsSubclassCounted(1)
    checkButtons[4]:SetChecked(false)
    checkButtons[4].scripts["OnClick"](checkButtons[4])

    checkButtons[2]:SetChecked(true)
    checkButtons[2].scripts["OnClick"](checkButtons[2])
    local areToolsCountedAfterTick = InventoryValue.Exclusions:AreProfessionToolsCounted()
    checkButtons[2]:SetChecked(false)
    checkButtons[2].scripts["OnClick"](checkButtons[2])
    expectEqual(areToolsCountedAfterTick, true, "ticking counts tools")
    expectEqual(InventoryValue.Exclusions:AreProfessionToolsCounted(), false, "unticking ignores tools")

    checkButtons[1]:SetChecked(false)
    checkButtons[1].scripts["OnClick"](checkButtons[1])
    local isVendorGlowOffAfterUntick = InventoryValue.settings.vendorGlow
    checkButtons[1]:SetChecked(true)
    checkButtons[1].scripts["OnClick"](checkButtons[1])
    expectEqual(isVendorGlowOffAfterUntick, false, "unticking turns the vendor highlight off")
    expectEqual(InventoryValue.settings.vendorGlow, true, "ticking turns it on again")

    expectEqual(isCountedAfterTick, true, "ticked category counts")
    expectEqual(InventoryValue.Exclusions:IsSubclassCounted(1), false, "unticked category is left out")
end)

check("bag scan reports items without vendor value", function()
    local scan = InventoryValue.Valuation:ScanBags()
    expectEqual(scan.noVendorValueCount, 1, "no vendor value stacks")
end)

check("bag scan reports items whose data is not loaded", function()
    local scan = InventoryValue.Valuation:ScanBags()
    expectEqual(#scan.unknownLinks, 1, "unknown links")
    expectEqual(scan.unknownLinks[1], UNKNOWN_LINK, "unknown link")
end)

check("bag money display gets a value label", function()
    ContainerFrameCombinedBags = createStubFrame("ContainerFrameCombinedBags")
    ContainerFrameCombinedBagsMoneyFrame = createStubFrame("ContainerFrameCombinedBagsMoneyFrame")
    ContainerFrame1 = createStubFrame("ContainerFrame1")
    ContainerFrame1MoneyFrame = createStubFrame("ContainerFrame1MoneyFrame")

    fireEvent("PLAYER_LOGIN")

    expectEqual(#createdFontStrings, 2, "one label per bag window")
    local expectedText = InventoryValue.Money:FormatWithIcons(50020)
    for _, fontString in ipairs(createdFontStrings) do
        expectEqual(fontString.text, expectedText, "label text")
    end
end)

check("label follows bag changes", function()
    putItem(0, 4, SILVER_ITEM_LINK, 1)
    fireEvent("BAG_UPDATE", 0)
    flushTimers()

    local expectedText = InventoryValue.Money:FormatWithIcons(50120)
    for _, fontString in ipairs(createdFontStrings) do
        expectEqual(fontString.text, expectedText, "label text after bag update")
    end
end)

local function createStubItemButton(bagId, slotIndex)
    local itemButton = { edges = {} }
    function itemButton:GetBagID() return bagId end
    function itemButton:GetID() return slotIndex end
    function itemButton:CreateTexture()
        local edge = { shown = false }
        function edge:SetColorTexture(red, green, blue)
            self.red, self.green, self.blue = red, green, blue
        end
        function edge:SetPoint() end
        function edge:SetHeight() end
        function edge:SetWidth() end
        function edge:Show() self.shown = true end
        function edge:Hide() self.shown = false end
        itemButton.edges[#itemButton.edges + 1] = edge
        return edge
    end
    function itemButton:HasBorder()
        return #self.edges > 0 and self.edges[1].shown
    end
    return itemButton
end

-- Replaces the combined bag window with one that lists a button for every slot
-- of bags 0 and 1. Returns the buttons by "bag:slot" and a restore function.
local function installStubBagWindow()
    local buttonsBySlot = {}
    local buttonList = {}
    for bagId = 0, 1 do
        for slotIndex = 1, 16 do
            local itemButton = createStubItemButton(bagId, slotIndex)
            buttonsBySlot[bagId .. ":" .. slotIndex] = itemButton
            buttonList[#buttonList + 1] = itemButton
        end
    end

    local bagWindow = createStubFrame("ContainerFrameCombinedBags")
    function bagWindow:IsShown() return true end
    function bagWindow:EnumerateValidItems()
        local position = 0
        return function()
            position = position + 1
            return position <= #buttonList and position or nil, buttonList[position]
        end
    end

    local originalWindow = ContainerFrameCombinedBags
    ContainerFrameCombinedBags = bagWindow
    return buttonsBySlot, function() ContainerFrameCombinedBags = originalWindow end
end

local function countBorders(buttonsBySlot)
    local borderCount = 0
    for _, itemButton in pairs(buttonsBySlot) do
        if itemButton:HasBorder() then
            borderCount = borderCount + 1
        end
    end
    return borderCount
end

check("no slot is highlighted until a vendor opens", function()
    local buttonsBySlot, restoreWindow = installStubBagWindow()
    InventoryValue.UI:Refresh()
    local borderCount = countBorders(buttonsBySlot)
    restoreWindow()
    expectEqual(borderCount, 0, "borders without a vendor")
end)

check("a vendor window borders exactly the items that count", function()
    local buttonsBySlot, restoreWindow = installStubBagWindow()
    putItem(0, 7, POTION_LINK, 3)
    fireEvent("MERCHANT_SHOW")

    local scan = InventoryValue.Valuation:ScanBags()
    local borderCount = countBorders(buttonsBySlot)
    local counted = {}
    for _, item in ipairs(scan.items) do
        counted[item.bagId .. ":" .. item.slotIndex] = true
    end
    local mismatches = {}
    for slotKey, itemButton in pairs(buttonsBySlot) do
        if itemButton:HasBorder() ~= (counted[slotKey] == true) then
            mismatches[#mismatches + 1] = slotKey
        end
    end
    local greenEdge = buttonsBySlot["0:1"].edges[1]
    bags[0].slots[7] = nil
    restoreWindow()

    expectEqual(#mismatches, 0, "slots with a wrong border: " .. table.concat(mismatches, ","))
    expectEqual(borderCount, #scan.items, "number of borders")
    expectEqual(borderCount > 0, true, "at least one counted item")
    expectEqual(greenEdge.green > greenEdge.red and greenEdge.green > greenEdge.blue, true, "border is green")
end)

check("the vendor highlight can be turned off and on", function()
    local buttonsBySlot, restoreWindow = installStubBagWindow()
    SlashCmdList["INVENTORYVALUE"]("vendorglow")
    local bordersWhileOff = countBorders(buttonsBySlot)
    local settingWhileOff = InventoryValue.settings.vendorGlow
    SlashCmdList["INVENTORYVALUE"]("vendorglow")
    local bordersWhileOn = countBorders(buttonsBySlot)
    restoreWindow()

    expectEqual(settingWhileOff, false, "setting while off")
    expectEqual(bordersWhileOff, 0, "borders while off")
    expectEqual(bordersWhileOn > 0, true, "borders while on")
end)

check("closing the vendor window clears the borders", function()
    local buttonsBySlot, restoreWindow = installStubBagWindow()
    fireEvent("MERCHANT_SHOW")
    local bordersWhileOpen = countBorders(buttonsBySlot)
    fireEvent("MERCHANT_CLOSED")
    local bordersAfterClose = countBorders(buttonsBySlot)
    restoreWindow()

    expectEqual(bordersWhileOpen > 0, true, "borders while open")
    expectEqual(bordersAfterClose, 0, "borders after close")
end)

check("bag events in the same frame cause one refresh", function()
    fireEvent("BAG_UPDATE", 0)
    fireEvent("BAG_UPDATE", 1)
    fireEvent("BAG_UPDATE", 2)
    expectEqual(flushTimers(), 1, "scheduled refreshes")
end)

check("label updates when late item data arrives", function()
    local lateLink = "|cffffffff|Hitem:9999|h[Late Item]|h|r"
    putItem(0, 5, lateLink, 1)
    fireEvent("BAG_UPDATE", 0)
    flushTimers()
    local textBeforeLoad = createdFontStrings[1].text

    defineItem(lateLink, "Late Item", 7)
    fireEvent("GET_ITEM_INFO_RECEIVED", 9999, true)
    flushTimers()

    local expectedText = InventoryValue.Money:FormatWithIcons(50127)
    expectEqual(textBeforeLoad, InventoryValue.Money:FormatWithIcons(50120), "text before load")
    expectEqual(createdFontStrings[1].text, expectedText, "text after load")
end)

check("slash command is registered with the client", function()
    expectEqual(SLASH_INVENTORYVALUE1, "/iv", "slash alias")
end)

check("slash command prints the bag total", function()
    chatLines = {}
    SlashCmdList["INVENTORYVALUE"]("")
    local foundTotal = false
    for _, line in ipairs(chatLines) do
        if line:find("bag vendor value", 1, true) then
            foundTotal = true
        end
    end
    expectEqual(foundTotal, true, "total line printed")
end)

check("hide command hides the label", function()
    SlashCmdList["INVENTORYVALUE"]("hide")
    expectEqual(InventoryValue.settings.showLabel, false, "setting")

    local checkedButtons = 0
    for _, frame in ipairs(createdFrames) do
        if frame.label ~= nil then
            expectEqual(frame.hidden, true, "button hidden")
            checkedButtons = checkedButtons + 1
        end
    end
    expectEqual(checkedButtons, 2, "checked buttons")
end)

-- ---------------------------------------------------------------------------
-- Summary
-- ---------------------------------------------------------------------------

if #failedNames > 0 then
    io.write(string.format("%d passed, %d failed\n", passedCount, #failedNames))
    for _, failure in ipairs(failedNames) do
        io.write("FAIL " .. failure .. "\n")
    end
    error("InventoryValue: tests failed", 0)
end
io.write(string.format("%d tests passed\n", passedCount))
