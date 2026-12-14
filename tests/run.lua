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

local function defineItem(itemLink, name, sellPrice)
    itemDatabase[itemLink] = { name = name, sellPrice = sellPrice }
end

function GetItemInfo(itemLink)
    local item = itemDatabase[itemLink]
    if item == nil then
        return nil
    end
    return item.name, itemLink, 2, 1, 1, "Trade Goods", "", 20, "", "", item.sellPrice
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

NUM_CONTAINER_FRAMES = 13

StaticPopupDialogs = {}
OKAY = "Okay"
local shownPopups = {}
function StaticPopup_Show(popupName)
    shownPopups[#shownPopups + 1] = popupName
end

function UnitName() return "Tester" end
function GetRealmName() return "Forever" end

-- Profession stubs. GetProfessions returns slot indexes, GetProfessionInfo
-- returns the skill line as its 7th value, like the real client.
local playerSkillLines = {}

function GetProfessions()
    local indexes = {}
    for index = 1, #playerSkillLines do
        indexes[index] = index
    end
    return indexes[1], indexes[2], nil, indexes[3], nil
end

function GetProfessionInfo(index)
    return "Profession", "", 1, 300, 0, 0, playerSkillLines[index]
end

-- Recipes the client lists, by recipe id; `knownRecipeIds` are the ones the
-- player has learned (IsPlayerSpell is how the addon tells them apart).
local listedRecipes = {}
local knownRecipeIds = {}

function IsPlayerSpell(spellId)
    return knownRecipeIds[spellId] == true
end

C_TradeSkillUI = {
    GetAllRecipeIDs = function()
        local recipeIds = {}
        for recipeId in pairs(listedRecipes) do
            recipeIds[#recipeIds + 1] = recipeId
        end
        table.sort(recipeIds)
        return recipeIds
    end,
    GetRecipeSchematic = function(recipeId)
        local reagents = {}
        for _, itemId in ipairs(listedRecipes[recipeId]) do
            reagents[#reagents + 1] = { itemID = itemId }
        end
        return { reagentSlotSchematics = { { reagents = reagents } } }
    end,
}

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

-- Runs `body` against a temporary set of bags, then restores the shared ones.
-- `layout` maps bagId -> { slotCount = n, items = { [slotIndex] = { link, count } } }.
local function withBags(layout, body)
    local savedBags = {}
    for bagId, bag in pairs(bags) do
        savedBags[bagId] = bag
    end
    for bagId in pairs(savedBags) do
        bags[bagId] = nil
    end
    for bagId, bagLayout in pairs(layout) do
        createBag(bagId, bagLayout.slotCount)
        for slotIndex, stack in pairs(bagLayout.items) do
            putItem(bagId, slotIndex, stack[1], stack[2])
        end
    end

    local succeeded, errorMessage = pcall(body)

    for bagId in pairs(bags) do
        bags[bagId] = nil
    end
    for bagId, bag in pairs(savedBags) do
        bags[bagId] = bag
    end
    if not succeeded then
        error(errorMessage, 0)
    end
end

check("full bags suggest the lowest value stack", function()
    withBags({ [0] = { slotCount = 4, items = {
        [1] = { SWORD_LINK, 1 },
        [2] = { LINEN_CLOTH_LINK, 20 },
        [3] = { JUNK_LINK, 3 },
        [4] = { SILVER_ITEM_LINK, 1 },
    } } }, function()
        local scan = InventoryValue.Valuation:ScanBags()
        expectEqual(scan.isFull, true, "isFull")
        expectEqual(scan.removalCandidate.name, "Linen Cloth", "candidate name")
        expectEqual(scan.removalCandidate.bagId, 0, "candidate bag")
        expectEqual(scan.removalCandidate.slotIndex, 2, "candidate slot")
    end)
end)

check("bags with an empty slot suggest nothing", function()
    withBags({ [0] = { slotCount = 3, items = {
        [1] = { SWORD_LINK, 1 },
        [2] = { LINEN_CLOTH_LINK, 20 },
    } } }, function()
        local scan = InventoryValue.Valuation:ScanBags()
        expectEqual(scan.isFull, false, "isFull")
        expectEqual(scan.removalCandidate, nil, "candidate")
    end)
end)

check("items without vendor value are never suggested", function()
    withBags({ [0] = { slotCount = 2, items = {
        [1] = { JUNK_LINK, 1 },
        [2] = { SWORD_LINK, 1 },
    } } }, function()
        local scan = InventoryValue.Valuation:ScanBags()
        expectEqual(scan.isFull, true, "isFull")
        expectEqual(scan.removalCandidate.name, "Worn Sword", "candidate name")
    end)
end)

check("full bags with nothing sellable suggest nothing", function()
    withBags({ [0] = { slotCount = 1, items = { [1] = { JUNK_LINK, 1 } } } }, function()
        local scan = InventoryValue.Valuation:ScanBags()
        expectEqual(scan.isFull, true, "isFull")
        expectEqual(scan.removalCandidate, nil, "candidate")
    end)
end)

check("equal value stacks suggest the earlier slot", function()
    withBags({ [0] = { slotCount = 2, items = {
        [1] = { SILVER_ITEM_LINK, 1 },
        [2] = { SILVER_ITEM_LINK, 1 },
    } } }, function()
        local scan = InventoryValue.Valuation:ScanBags()
        expectEqual(scan.removalCandidate.slotIndex, 1, "candidate slot")
    end)
end)

local function createStubItemButton(bagId, slotIndex)
    local itemButton = { glowShown = false }
    function itemButton:GetBagID() return bagId end
    function itemButton:GetID() return slotIndex end
    function itemButton:GetWidth() return 37 end
    function itemButton:GetHeight() return 37 end
    function itemButton:CreateTexture()
        local glow = {}
        function glow:SetTexture() end
        function glow:SetBlendMode() end
        function glow:SetVertexColor() end
        function glow:SetPoint() end
        function glow:SetSize() end
        function glow:Show() itemButton.glowShown = true end
        function glow:Hide() itemButton.glowShown = false end
        function glow:CreateAnimationGroup()
            local group = {}
            function group:SetLooping() end
            function group:Play() end
            function group:Stop() end
            function group:CreateAnimation()
                local animation = {}
                function animation:SetFromAlpha() end
                function animation:SetToAlpha() end
                function animation:SetDuration() end
                return animation
            end
            return group
        end
        return glow
    end
    return itemButton
end

check("highlight glows only the suggested slot and clears afterwards", function()
    local targetButton = createStubItemButton(0, 2)
    local otherButton = createStubItemButton(0, 1)
    local bagFrame = createStubFrame("ContainerFrameCombinedBags")
    function bagFrame:IsShown() return true end
    function bagFrame:EnumerateValidItems()
        local buttons = { otherButton, targetButton }
        local position = 0
        return function()
            position = position + 1
            return position <= #buttons and position or nil, buttons[position]
        end
    end
    local savedFrame = ContainerFrameCombinedBags
    ContainerFrameCombinedBags = bagFrame

    InventoryValue.Highlight:Apply({ bagId = 0, slotIndex = 2 })
    local glowedAfterApply = { target = targetButton.glowShown, other = otherButton.glowShown }
    InventoryValue.Highlight:Apply(nil)
    local glowedAfterClear = targetButton.glowShown

    ContainerFrameCombinedBags = savedFrame
    expectEqual(glowedAfterApply.target, true, "suggested slot glows")
    expectEqual(glowedAfterApply.other, false, "other slot does not glow")
    expectEqual(glowedAfterClear, false, "glow cleared")
end)

local MINING_PICK_LINK = "|cffffffff|Hitem:2901::::::::|h[Mining Pick]|h|r"
local TIN_ORE_LINK = "|cffffffff|Hitem:2771::::::::|h[Tin Ore]|h|r"
defineItem(MINING_PICK_LINK, "Mining Pick", 5)
defineItem(TIN_ORE_LINK, "Tin Ore", 3)

local function singleBag(items)
    local bagItems = {}
    for slotIndex, stack in ipairs(items) do
        bagItems[slotIndex] = stack
    end
    return { [0] = { slotCount = #items, items = bagItems } }
end

check("item ids are read from links and plain numbers", function()
    expectEqual(InventoryValue.Protection:ParseItemId(MINING_PICK_LINK), 2901, "from link")
    expectEqual(InventoryValue.Protection:ParseItemId("item:2901"), 2901, "from item string")
    expectEqual(InventoryValue.Protection:ParseItemId(" 2901 "), 2901, "from number")
    expectEqual(InventoryValue.Protection:ParseItemId("pick"), nil, "from text")
end)

check("a profession tool is protected only for a player with that profession", function()
    withBags(singleBag({ { MINING_PICK_LINK, 1 }, { SILVER_ITEM_LINK, 1 } }), function()
        playerSkillLines = {}
        local withoutProfession = InventoryValue.Valuation:ScanBags()
        expectEqual(withoutProfession.removalCandidate.name, "Mining Pick", "unprotected candidate")

        playerSkillLines = { 186 }
        local withProfession = InventoryValue.Valuation:ScanBags()
        playerSkillLines = {}
        expectEqual(withProfession.protectedCount, 1, "protected count")
        expectEqual(withProfession.removalCandidate.name, "Silver Trinket", "candidate skips the pick")
        expectEqual(withProfession.totalCopper, 105, "protected items still count toward the total")
    end)
end)

check("reagents of known recipes are protected without opening a profession", function()
    listedRecipes = { [10] = { 2771 }, [11] = { 1111 } }
    knownRecipeIds = { [10] = true }
    fireEvent("SKILL_LINES_CHANGED")
    flushTimers()

    withBags(singleBag({ { TIN_ORE_LINK, 5 }, { SILVER_ITEM_LINK, 1 } }), function()
        local scan = InventoryValue.Valuation:ScanBags()
        expectEqual(scan.protectedCount, 1, "only the known recipe's reagent is protected")
        expectEqual(scan.removalCandidate.name, "Silver Trinket", "candidate")
    end)
    expectEqual(InventoryValue.Protection:GetRememberedReagentCount(), 1, "remembered reagents")
end)

check("a later read with fewer recipes keeps remembered reagents", function()
    listedRecipes = {}
    knownRecipeIds = {}
    fireEvent("TRADE_SKILL_LIST_UPDATE")
    flushTimers()
    expectEqual(InventoryValue.Protection:GetRememberedReagentCount(), 1, "remembered reagents")
end)

check("learning a recipe adds its reagents", function()
    listedRecipes = { [10] = { 2771 }, [12] = { 3333 } }
    knownRecipeIds = { [10] = true, [12] = true }
    fireEvent("NEW_RECIPE_LEARNED", 12)
    flushTimers()
    expectEqual(InventoryValue.Protection:GetRememberedReagentCount(), 2, "remembered reagents")
end)

check("a learned recipe is read even when the client does not list it", function()
    listedRecipes = { [20] = { 4444 } }
    knownRecipeIds = {}
    local before = InventoryValue.Protection:GetRememberedReagentCount()
    -- Recipe 20 is in the schematic data but not in the (empty) listing.
    C_TradeSkillUI.GetAllRecipeIDs = function() return {} end
    fireEvent("NEW_RECIPE_LEARNED", 20)
    flushTimers()
    expectEqual(InventoryValue.Protection:GetRememberedReagentCount(), before + 1, "remembered reagents")
end)

check("a learned recipe the client has no data for is skipped", function()
    local before = InventoryValue.Protection:GetRememberedReagentCount()
    local originalSchematic = C_TradeSkillUI.GetRecipeSchematic
    C_TradeSkillUI.GetRecipeSchematic = function() return nil end
    fireEvent("NEW_RECIPE_LEARNED", 21)
    flushTimers()
    C_TradeSkillUI.GetRecipeSchematic = originalSchematic
    expectEqual(InventoryValue.Protection:GetRememberedReagentCount(), before, "remembered reagents")
end)

check("protect and unprotect commands change what is suggested", function()
    withBags(singleBag({ { LINEN_CLOTH_LINK, 1 }, { SILVER_ITEM_LINK, 1 } }), function()
        SlashCmdList["INVENTORYVALUE"]("protect " .. LINEN_CLOTH_LINK)
        local protectedScan = InventoryValue.Valuation:ScanBags()
        expectEqual(protectedScan.removalCandidate.name, "Silver Trinket", "candidate while protected")

        SlashCmdList["INVENTORYVALUE"]("unprotect 2589")
        local unprotectedScan = InventoryValue.Valuation:ScanBags()
        expectEqual(unprotectedScan.removalCandidate.name, "Linen Cloth", "candidate after unprotect")
    end)
end)

check("everything protected means nothing is suggested", function()
    withBags(singleBag({ { MINING_PICK_LINK, 1 } }), function()
        playerSkillLines = { 186 }
        local scan = InventoryValue.Valuation:ScanBags()
        playerSkillLines = {}
        expectEqual(scan.isFull, true, "isFull")
        expectEqual(scan.removalCandidate, nil, "candidate")
    end)
end)

check("the profession note is shown once to a player with professions", function()
    InventoryValue.settings.hasSeenProfessionNote = false
    shownPopups = {}

    playerSkillLines = {}
    InventoryValue.Welcome:ShowIfNeeded()
    expectEqual(#shownPopups, 0, "popups without professions")

    playerSkillLines = { 186 }
    InventoryValue.Welcome:ShowIfNeeded()
    InventoryValue.Welcome:ShowIfNeeded()
    playerSkillLines = {}
    expectEqual(#shownPopups, 1, "popups with a profession")
    expectEqual(shownPopups[1], "INVENTORYVALUE_PROFESSION_NOTE", "popup name")
    expectEqual(InventoryValue.settings.hasSeenProfessionNote, true, "seen flag")
    expectEqual(StaticPopupDialogs["INVENTORYVALUE_PROFESSION_NOTE"].button1, "Okay", "button text")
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
