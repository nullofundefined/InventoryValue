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
    function stubFrame:GetID() return 0 end
    function stubFrame:CreateTexture()
        local texture = {}
        function texture:SetAtlas(atlasName, useAtlasSize)
            self.atlasName, self.useAtlasSize = atlasName, useAtlasSize
        end
        function texture:SetSize(width, height) self.width, self.height = width, height end
        function texture:SetPoint() end
        self.textures = self.textures or {}
        self.textures[#self.textures + 1] = texture
        return texture
    end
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

function CreateFrame(_, _, parentFrame)
    local childFrame = createStubFrame(nil)
    childFrame.parentFrame = parentFrame
    return childFrame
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

-- The client has no global GetItemInfo, only C_Item.GetItemInfo.
C_Item = {}

function C_Item.GetItemInfo(itemLink)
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

local function putItem(bagId, slotIndex, itemLink, count, isBound)
    local bag = assert(bags[bagId], "bag " .. bagId .. " does not exist")
    bag.slots[slotIndex] = { link = itemLink, count = count, isBound = isBound == true }
end

local function getBagSlot(bagId, slotIndex)
    local bag = bags[bagId]
    if bag == nil then
        return nil
    end
    return bag.slots[slotIndex]
end

-- Slots whose item belongs to an equipment set, keyed "bagId:slotIndex".
local slotsInEquipmentSet = {}

C_Container = {
    GetContainerItemEquipmentSetInfo = function(bagId, slotIndex)
        if slotsInEquipmentSet[bagId .. ":" .. slotIndex] then
            return true, "Tank, Ret"
        end
        return false, ""
    end,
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
        return { hyperlink = slot.link, stackCount = slot.count, isBound = slot.isBound }
    end,
}

SlashCmdList = {}

NUM_CONTAINER_FRAMES = 7

-- What the player holds on the mouse cursor: { "item", itemId, itemLink } or nil.
local cursorContents = nil

function GetCursorInfo()
    if cursorContents == nil then
        return nil
    end
    return cursorContents[1], cursorContents[2], cursorContents[3]
end

function ClearCursor()
    cursorContents = nil
end

-- Like the client: runs the hook after the original function. The function is
-- a global, or a method when an object comes first.
function hooksecurefunc(target, functionName, hook)
    if type(target) == "string" then
        target, functionName, hook = _G, target, functionName
    end
    local originalFunction = target[functionName]
    target[functionName] = function(...)
        local results = originalFunction(...)
        hook(...)
        return results
    end
end

function ChatEdit_InsertLink()
    return false
end

Enum = { ItemClass = { Consumable = 0 }, BagIndex = { ReagentBag = 5 } }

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
        putItem(0, slotIndex, stack[1], stack[2], stack[3])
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
    C_Item.GetItemSubClassInfo = globalLookup
    local subclasses = InventoryValue.Exclusions:GetConsumableSubclasses()
    C_Item.GetItemSubClassInfo = nil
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

local CARROT_ON_A_STICK_LINK = "|cff1eff00|Hitem:11122::::::::|h[Carrot on a Stick]|h|r"
defineItem(CARROT_ON_A_STICK_LINK, "Carrot on a Stick", 40)

check("the Carrot on a Stick is always left out", function()
    local scan = scanBagWith({ { CARROT_ON_A_STICK_LINK, 1 }, { SWORD_LINK, 1 } })
    expectEqual(scan.totalCopper, 50000, "total")
    expectEqual(scan.excludedCount, 1, "excluded stacks")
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

local ORE_LINK = "|cffffffff|Hitem:3000::::::::|h[Unsellable Ore]|h|r"
defineItem(ORE_LINK, "Unsellable Ore", 0)

-- Like the two addons, with the unit prices given by item link.
local function installAuctionAddons(tsmPrices, auctionatorPrices)
    TSM_API = {
        ToItemString = function(itemLink) return itemLink end,
        GetCustomPriceValue = function(priceSource, itemString)
            assert(priceSource == "DBMinBuyout", "unexpected TSM price source")
            local price = tsmPrices[itemString]
            if price == nil then
                return nil, "No value was returned"
            end
            return price
        end,
    }
    Auctionator = { API = { v1 = { GetAuctionPriceByItemLink = function(callerId, itemLink)
        assert(callerId == "InventoryValue", "unexpected caller")
        return auctionatorPrices[itemLink]
    end } } }
end

local function removeAuctionAddons()
    TSM_API = nil
    Auctionator = nil
    InventoryValue.settings.useAuctionPrices = false
    InventoryValue.settings.auctionSource = nil
end

-- Widgets the options window created, filled in when the window is first built.
local optionsWidgets = { checkButtons = {}, buttons = {}, editBoxes = {}, fontStrings = {}, frames = {} }

local function createLooseFrame(frameType)
    local frame = { frameType = frameType, scripts = {}, checked = false, text = "", enabled = true }
    function frame:SetScript(scriptName, handler) self.scripts[scriptName] = handler end
    function frame:SetChecked(isChecked) self.checked = isChecked end
    function frame:GetChecked() return self.checked end
    function frame:SetText(text) self.text = text end
    function frame:GetText() return self.text end
    function frame:Insert(text) self.text = self.text .. text end
    function frame:HasFocus() return self.focused == true end
    function frame:ClearFocus() self.focused = false end
    function frame:Enable() self.enabled = true end
    function frame:Disable() self.enabled = false end
    function frame:Show() self.shown = true end
    function frame:Hide() self.shown = false end
    function frame:CreateFontString()
        local fontString = createLooseFrame("FontString")
        optionsWidgets.fontStrings[#optionsWidgets.fontStrings + 1] = fontString
        return fontString
    end
    -- The window template brings a title text of its own.
    if frameType == "Frame" then
        frame.TitleText = createLooseFrame("FontString")
        optionsWidgets.frames[#optionsWidgets.frames + 1] = frame
    end
    return setmetatable(frame, { __index = function()
        return function() return createLooseFrame("Region") end
    end })
end

local function openOptionsWindow()
    local originalCreateFrame = CreateFrame
    CreateFrame = function(frameType)
        local frame = createLooseFrame(frameType)
        if frameType == "CheckButton" then
            optionsWidgets.checkButtons[#optionsWidgets.checkButtons + 1] = frame
        elseif frameType == "Button" then
            optionsWidgets.buttons[#optionsWidgets.buttons + 1] = frame
        elseif frameType == "EditBox" then
            optionsWidgets.editBoxes[#optionsWidgets.editBoxes + 1] = frame
        end
        return frame
    end
    UIParent = {}
    UISpecialFrames = {}
    InventoryValue.Options:Open()
    CreateFrame = originalCreateFrame
end

local function findButtons(buttonText)
    local matches = {}
    for _, button in ipairs(optionsWidgets.buttons) do
        if button.text == buttonText then
            matches[#matches + 1] = button
        end
    end
    return matches
end

local function hasFontStringWithText(text)
    for _, fontString in ipairs(optionsWidgets.fontStrings) do
        if fontString.text == text and fontString.shown ~= false then
            return true
        end
    end
    return false
end

local function countShown(frames)
    local shownCount = 0
    for _, frame in ipairs(frames) do
        if frame.shown == true then
            shownCount = shownCount + 1
        end
    end
    return shownCount
end

check("the options window lists categories and saves the choices", function()
    installAuctionAddons({}, {})
    openOptionsWindow()
    local checkButtons = optionsWidgets.checkButtons

    expectEqual(#checkButtons, 13, "toggles, two auction sources and one checkbox per category")
    expectEqual(checkButtons[4].checked, false, "auction prices start unticked")
    checkButtons[4]:SetChecked(true)
    checkButtons[4].scripts["OnClick"](checkButtons[4])
    expectEqual(InventoryValue.settings.useAuctionPrices, true, "ticking turns auction prices on")
    expectEqual(checkButtons[5].checked, true, "TSM is selected first")
    checkButtons[6]:SetChecked(true)
    checkButtons[6].scripts["OnClick"](checkButtons[6])
    expectEqual(InventoryValue.settings.auctionSource, "auctionator", "chosen source")
    expectEqual(checkButtons[5].checked, false, "only one source is ticked")
    checkButtons[4]:SetChecked(false)
    checkButtons[4].scripts["OnClick"](checkButtons[4])
    expectEqual(InventoryValue.settings.useAuctionPrices, false, "unticking turns auction prices off")
    removeAuctionAddons()
    expectEqual(checkButtons[1].checked, true, "vendor highlight starts ticked")
    expectEqual(checkButtons[2].checked, true, "vendor coin starts ticked")
    expectEqual(checkButtons[3].checked, false, "profession tools start unticked")
    expectEqual(checkButtons[8].checked, false, "potions start unticked")

    checkButtons[8]:SetChecked(true)
    checkButtons[8].scripts["OnClick"](checkButtons[8])
    local isCountedAfterTick = InventoryValue.Exclusions:IsSubclassCounted(1)
    checkButtons[8]:SetChecked(false)
    checkButtons[8].scripts["OnClick"](checkButtons[8])

    checkButtons[3]:SetChecked(true)
    checkButtons[3].scripts["OnClick"](checkButtons[3])
    local areToolsCountedAfterTick = InventoryValue.Exclusions:AreProfessionToolsCounted()
    checkButtons[3]:SetChecked(false)
    checkButtons[3].scripts["OnClick"](checkButtons[3])

    checkButtons[2]:SetChecked(false)
    checkButtons[2].scripts["OnClick"](checkButtons[2])
    local isCoinOffAfterUntick = InventoryValue.settings.vendorCoin
    checkButtons[2]:SetChecked(true)
    checkButtons[2].scripts["OnClick"](checkButtons[2])
    expectEqual(isCoinOffAfterUntick, false, "unticking turns the vendor coin off")
    expectEqual(InventoryValue.settings.vendorCoin, true, "ticking turns it on again")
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

local function clearIgnoredItems()
    for _, itemId in ipairs(InventoryValue.Exclusions:GetIgnoredItemIds()) do
        InventoryValue.Exclusions:RemoveIgnoredItem(itemId)
    end
    InventoryValue.IgnoreList:Refresh()
end

check("dropping an item on the box ignores it and returns it to its slot", function()
    local dropBox = findButtons("Drop an item here to ignore it")[1]
    cursorContents = { "item", 4242, IGNORED_LINK }
    dropBox.scripts["OnReceiveDrag"]()
    local ignoredIds = InventoryValue.Exclusions:GetIgnoredItemIds()
    local cursorAfterDrop = cursorContents
    clearIgnoredItems()
    expectEqual(#ignoredIds, 1, "ignored items")
    expectEqual(ignoredIds[1], 4242, "ignored item")
    expectEqual(cursorAfterDrop, nil, "cursor is cleared")
end)

check("clicking the box with an item on the cursor ignores it too", function()
    local dropBox = findButtons("Drop an item here to ignore it")[1]
    cursorContents = { "item", 4242, IGNORED_LINK }
    dropBox.scripts["OnClick"]()
    local ignoredIds = InventoryValue.Exclusions:GetIgnoredItemIds()
    clearIgnoredItems()
    expectEqual(#ignoredIds, 1, "ignored items")
end)

check("dropping something that is not an item does nothing", function()
    local dropBox = findButtons("Drop an item here to ignore it")[1]
    cursorContents = { "spell", 133 }
    dropBox.scripts["OnReceiveDrag"]()
    local ignoredIds = InventoryValue.Exclusions:GetIgnoredItemIds()
    local cursorAfterDrop = cursorContents
    cursorContents = nil
    expectEqual(#ignoredIds, 0, "ignored items")
    expectEqual(cursorAfterDrop ~= nil, true, "cursor is left alone")
end)

check("the text box ignores a typed item ID or a pasted link", function()
    local editBox = optionsWidgets.editBoxes[1]
    editBox:SetText("4242")
    editBox.scripts["OnEnterPressed"](editBox)
    local afterId = InventoryValue.Exclusions:GetIgnoredItemIds()
    local textAfterEnter = editBox:GetText()
    clearIgnoredItems()

    editBox:SetText(IGNORED_LINK)
    findButtons("Add")[1].scripts["OnClick"]()
    local afterLink = InventoryValue.Exclusions:GetIgnoredItemIds()
    clearIgnoredItems()

    expectEqual(afterId[1], 4242, "item from typed ID")
    expectEqual(textAfterEnter, "", "text box is emptied")
    expectEqual(afterLink[1], 4242, "item from link")
end)

check("the text box rejects text that is not an item", function()
    local editBox = optionsWidgets.editBoxes[1]
    chatLines = {}
    editBox:SetText("mining pick")
    editBox.scripts["OnEnterPressed"](editBox)
    local ignoredIds = InventoryValue.Exclusions:GetIgnoredItemIds()
    expectEqual(#ignoredIds, 0, "ignored items")
    expectEqual(#chatLines, 1, "one message")
    expectEqual(editBox:GetText(), "mining pick", "text is kept for the player to fix")
end)

check("a shift-clicked link goes into the text box only while it has focus", function()
    local editBox = optionsWidgets.editBoxes[1]
    editBox:SetText("")
    editBox.focused = false
    ChatEdit_InsertLink(IGNORED_LINK)
    local textWithoutFocus = editBox:GetText()
    editBox.focused = true
    ChatEdit_InsertLink(IGNORED_LINK)
    local textWithFocus = editBox:GetText()
    editBox.focused = false
    editBox:SetText("")
    expectEqual(textWithoutFocus, "", "text without focus")
    expectEqual(textWithFocus, IGNORED_LINK, "text with focus")
end)

check("the list shows names, loads late names, and removes items", function()
    InventoryValue.Exclusions:AddIgnoredItem(4242)
    InventoryValue.IgnoreList:Refresh()
    local showedPlaceholder = hasFontStringWithText("Item 4242")
    local removeButtons = findButtons("Remove")
    local visibleBeforeRemove = countShown(removeButtons)

    itemDatabase[4242] = { name = "Odd Trinket", sellPrice = 900, classID = 7, subclassID = 5 }
    fireEvent("GET_ITEM_INFO_RECEIVED", 4242)
    local showedName = hasFontStringWithText("Odd Trinket")
    itemDatabase[4242] = nil

    local rowToRemove
    for _, button in ipairs(removeButtons) do
        if button.shown == true then
            rowToRemove = button
        end
    end
    rowToRemove.scripts["OnClick"](rowToRemove)
    local visibleAfterRemove = countShown(removeButtons)
    local ignoredIds = InventoryValue.Exclusions:GetIgnoredItemIds()
    clearIgnoredItems()

    expectEqual(showedPlaceholder, true, "placeholder before the item loads")
    expectEqual(visibleBeforeRemove, 1, "rows before remove")
    expectEqual(showedName, true, "name after the item loads")
    expectEqual(visibleAfterRemove, 0, "rows after remove")
    expectEqual(#ignoredIds, 0, "ignored items after remove")
end)

check("the list shows 6 items per page and pages forward and back", function()
    for itemId = 101, 107 do
        InventoryValue.Exclusions:AddIgnoredItem(itemId)
    end
    InventoryValue.IgnoreList:Refresh()
    local removeButtons = findButtons("Remove")
    local nextButton = findButtons("Next")[1]
    local previousButton = findButtons("Previous")[1]

    local firstPageRows = countShown(removeButtons)
    local firstPagePreviousEnabled = previousButton.enabled
    local firstPageNextEnabled = nextButton.enabled
    local firstPageLabel = hasFontStringWithText("Page 1 of 2")

    nextButton.scripts["OnClick"]()
    local secondPageRows = countShown(removeButtons)
    local secondPageLabel = hasFontStringWithText("Page 2 of 2")
    local secondPageNextEnabled = nextButton.enabled

    previousButton.scripts["OnClick"]()
    local backOnFirstPage = hasFontStringWithText("Page 1 of 2")
    clearIgnoredItems()

    expectEqual(firstPageRows, 6, "rows on page 1")
    expectEqual(firstPagePreviousEnabled, false, "Previous on page 1")
    expectEqual(firstPageNextEnabled, true, "Next on page 1")
    expectEqual(firstPageLabel, true, "page 1 label")
    expectEqual(secondPageRows, 1, "rows on page 2")
    expectEqual(secondPageLabel, true, "page 2 label")
    expectEqual(secondPageNextEnabled, false, "Next on page 2")
    expectEqual(backOnFirstPage, true, "back on page 1")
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
    local itemButton = { textures = {} }
    function itemButton:GetBagID() return bagId end
    function itemButton:GetID() return slotIndex end
    function itemButton:CreateTexture()
        local texture = { shown = false, points = {} }
        function texture:SetColorTexture(red, green, blue)
            self.red, self.green, self.blue = red, green, blue
        end
        function texture:SetTexture(texturePath) self.texturePath = texturePath end
        function texture:SetSize() end
        function texture:SetPoint(point, relativeTo, relativePoint, offsetX, offsetY)
            self.points[#self.points + 1] = { point, relativePoint, offsetX, offsetY }
        end
        function texture:Show() self.shown = true end
        function texture:Hide() self.shown = false end
        itemButton.textures[#itemButton.textures + 1] = texture
        return texture
    end
    -- A glow is drawn from color strips; a coin is a picture.
    function itemButton:HasBorder()
        for _, texture in ipairs(self.textures) do
            if texture.red ~= nil and texture.shown then
                return true
            end
        end
        return false
    end
    function itemButton:GetShownCoin()
        for _, texture in ipairs(self.textures) do
            if texture.texturePath ~= nil and texture.shown then
                return texture
            end
        end
        return nil
    end
    function itemButton:HasCoin()
        return self:GetShownCoin() ~= nil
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

local function countCoins(buttonsBySlot)
    local coinCount = 0
    for _, itemButton in pairs(buttonsBySlot) do
        if itemButton:HasCoin() then
            coinCount = coinCount + 1
        end
    end
    return coinCount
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
    local greenEdge = buttonsBySlot["0:1"].textures[1]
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

check("a vendor window puts a gold coin on the top right of exactly the items that count", function()
    local buttonsBySlot, restoreWindow = installStubBagWindow()
    fireEvent("MERCHANT_SHOW")

    local scan = InventoryValue.Valuation:ScanBags()
    local coinCount = countCoins(buttonsBySlot)
    local counted = {}
    for _, item in ipairs(scan.items) do
        counted[item.bagId .. ":" .. item.slotIndex] = true
    end
    local mismatches = {}
    for slotKey, itemButton in pairs(buttonsBySlot) do
        if itemButton:HasCoin() ~= (counted[slotKey] == true) then
            mismatches[#mismatches + 1] = slotKey
        end
    end
    local firstCountedItem = scan.items[1]
    local coin = buttonsBySlot[firstCountedItem.bagId .. ":" .. firstCountedItem.slotIndex]:GetShownCoin()
    fireEvent("MERCHANT_CLOSED")
    restoreWindow()

    expectEqual(#mismatches, 0, "slots with a wrong coin: " .. table.concat(mismatches, ","))
    expectEqual(coinCount, #scan.items, "number of coins")
    expectEqual(coinCount > 0, true, "at least one counted item")
    expectEqual(coin.texturePath, "Interface\\MoneyFrame\\UI-GoldIcon", "coin picture")
    expectEqual(coin.points[1][1], "TOPRIGHT", "coin corner")
    expectEqual(coin.points[1][2], "TOPRIGHT", "coin anchored to the slot corner")
end)

check("the glow and the coin can each be turned off", function()
    local buttonsBySlot, restoreWindow = installStubBagWindow()
    fireEvent("MERCHANT_SHOW")

    InventoryValue.VendorGlow:SetCoinEnabled(false)
    local glowOnly = { borders = countBorders(buttonsBySlot), coins = countCoins(buttonsBySlot) }

    InventoryValue.VendorGlow:SetEnabled(false)
    InventoryValue.VendorGlow:SetCoinEnabled(true)
    local coinOnly = { borders = countBorders(buttonsBySlot), coins = countCoins(buttonsBySlot) }

    InventoryValue.VendorGlow:SetCoinEnabled(false)
    local neither = { borders = countBorders(buttonsBySlot), coins = countCoins(buttonsBySlot) }

    InventoryValue.VendorGlow:SetEnabled(true)
    InventoryValue.VendorGlow:SetCoinEnabled(true)
    local both = { borders = countBorders(buttonsBySlot), coins = countCoins(buttonsBySlot) }
    fireEvent("MERCHANT_CLOSED")
    restoreWindow()

    expectEqual(glowOnly.borders > 0 and glowOnly.coins == 0, true, "glow only")
    expectEqual(coinOnly.borders == 0 and coinOnly.coins > 0, true, "coin only")
    expectEqual(neither.borders == 0 and neither.coins == 0, true, "neither")
    expectEqual(both.borders > 0 and both.coins == both.borders, true, "both")
end)

check("closing the vendor window clears the borders", function()
    local buttonsBySlot, restoreWindow = installStubBagWindow()
    fireEvent("MERCHANT_SHOW")
    local bordersWhileOpen = countBorders(buttonsBySlot)
    local coinsWhileOpen = countCoins(buttonsBySlot)
    fireEvent("MERCHANT_CLOSED")
    local bordersAfterClose = countBorders(buttonsBySlot)
    local coinsAfterClose = countCoins(buttonsBySlot)
    restoreWindow()

    expectEqual(bordersWhileOpen > 0, true, "borders while open")
    expectEqual(coinsWhileOpen > 0, true, "coins while open")
    expectEqual(bordersAfterClose, 0, "borders after close")
    expectEqual(coinsAfterClose, 0, "coins after close")
end)

check("bag events in the same frame cause one refresh", function()
    fireEvent("BAG_UPDATE", 0)
    fireEvent("BAG_UPDATE", 1)
    fireEvent("BAG_UPDATE", 2)
    expectEqual(flushTimers(), 1, "scheduled refreshes")
end)

check("an item in an equipment set is left out, the same item outside a set counts", function()
    slotsInEquipmentSet["0:1"] = true
    local scan = scanBagWith({ { SWORD_LINK, 1 }, { SWORD_LINK, 1 } })
    slotsInEquipmentSet["0:1"] = nil

    expectEqual(#scan.items, 1, "counted stacks")
    expectEqual(scan.items[1].slotIndex, 2, "counted slot")
    expectEqual(scan.totalCopper, scan.items[1].stackCopper, "total")
    expectEqual(scan.excludedCount, 1, "excluded stacks")
end)

check("an equipment set item gets no glow and no coin at a vendor", function()
    local buttonsBySlot, restoreWindow = installStubBagWindow()
    local setItem = InventoryValue.Valuation:ScanBags().items[1]
    local slotKey = setItem.bagId .. ":" .. setItem.slotIndex

    slotsInEquipmentSet[slotKey] = true
    fireEvent("MERCHANT_SHOW")
    local hasBorder = buttonsBySlot[slotKey]:HasBorder()
    local hasCoin = buttonsBySlot[slotKey]:HasCoin()
    fireEvent("MERCHANT_CLOSED")
    slotsInEquipmentSet[slotKey] = nil
    restoreWindow()

    expectEqual(hasBorder, false, "glow on the set item")
    expectEqual(hasCoin, false, "coin on the set item")
end)

check("changing an equipment set updates the label", function()
    local scanBefore = InventoryValue.Valuation:ScanBags()
    local setItem = scanBefore.items[1]
    local slotKey = setItem.bagId .. ":" .. setItem.slotIndex

    slotsInEquipmentSet[slotKey] = true
    fireEvent("EQUIPMENT_SETS_CHANGED")
    flushTimers()
    local textInSet = createdFontStrings[1].text
    slotsInEquipmentSet[slotKey] = nil
    fireEvent("EQUIPMENT_SETS_CHANGED")
    flushTimers()

    local totalWithout = scanBefore.totalCopper - setItem.stackCopper
    expectEqual(textInSet, InventoryValue.Money:FormatWithIcons(totalWithout), "text with the item in a set")
    expectEqual(createdFontStrings[1].text, InventoryValue.Money:FormatWithIcons(scanBefore.totalCopper), "text after removal")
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

-- ---------------------------------------------------------------------------
-- Reagent bag
-- ---------------------------------------------------------------------------

createBag(5, 4)
putItem(5, 1, SWORD_LINK, 1)
putItem(5, 2, POTION_LINK, 2)

local reagentButtons = { createStubItemButton(5, 1), createStubItemButton(5, 2) }
local reagentWindowBagId = 5

local reagentWindow = createStubFrame("ContainerFrame6")
function reagentWindow:GetID() return reagentWindowBagId end
function reagentWindow:IsShown() return true end
function reagentWindow:EnumerateValidItems()
    local position = 0
    return function()
        position = position + 1
        return position <= #reagentButtons and position or nil, reagentButtons[position]
    end
end

-- The client's own layout, as measured in game: slots hang from the bottom
-- right corner of the window.
local CLIENT_HEIGHT = 140
local CLIENT_SLOT_OFFSETS = { 9, 51 }

local function addPosition(itemButton)
    function itemButton:GetPoint()
        -- A button the client has not placed yet has no anchor at all.
        if self.offsetY == nil then
            return
        end
        return "BOTTOMRIGHT", reagentWindow, "BOTTOMRIGHT", -7, self.offsetY
    end
    function itemButton:SetPoint(_, _, _, _, offsetY)
        self.offsetY = offsetY
    end
end
for _, itemButton in ipairs(reagentButtons) do
    addPosition(itemButton)
end

reagentWindow.height = CLIENT_HEIGHT
function reagentWindow:GetHeight() return self.height end
function reagentWindow:SetHeight(height) self.height = height end
function reagentWindow:UpdateFrameSize() self.height = CLIENT_HEIGHT end
function reagentWindow:UpdateItemLayout()
    for buttonIndex, itemButton in ipairs(reagentButtons) do
        itemButton.offsetY = CLIENT_SLOT_OFFSETS[buttonIndex]
    end
end
reagentWindow:UpdateItemLayout()

local function findReagentBar()
    for _, frame in ipairs(createdFrames) do
        if frame.parentFrame == reagentWindow then
            return frame
        end
    end
    return nil
end

check("reagent bag items have their own total, with the same exclusions", function()
    local mainScan = InventoryValue.Valuation:ScanBags()
    local reagentScan = InventoryValue.Valuation:ScanReagentBag()
    for _, item in ipairs(mainScan.items) do
        expectEqual(item.bagId ~= 5, true, "reagent item in the main total")
    end
    expectEqual(reagentScan.totalCopper, 50000, "reagent total")
    expectEqual(reagentScan.excludedCount, 1, "excluded reagent stacks")
end)

check("the reagent bag window gets a bar with its own value", function()
    ContainerFrame6 = reagentWindow
    fireEvent("BAG_UPDATE", 5)
    flushTimers()

    local bar = findReagentBar()
    expectEqual(bar ~= nil, true, "bar created")
    expectEqual(bar.hidden, false, "bar shown")
    expectEqual(bar.label.text, InventoryValue.Money:FormatWithIcons(50000), "bar text")
    expectEqual(bar.textures[1].atlasName, "common-coinbox-left", "left art")
end)

check("the bar art has the size the money bar uses", function()
    for _, texture in ipairs(findReagentBar().textures) do
        expectEqual(texture.useAtlasSize, nil, texture.atlasName .. " default size")
    end
    for _, capIndex in ipairs({ 1, 2 }) do
        local capArt = findReagentBar().textures[capIndex]
        expectEqual(capArt.width, 8, capArt.atlasName .. " width")
        expectEqual(capArt.height, 17, capArt.atlasName .. " height")
    end
end)

check("the bar is hidden when its window shows another bag", function()
    reagentWindowBagId = 2
    InventoryValue.UI:Refresh()
    local isHidden = findReagentBar().hidden
    reagentWindowBagId = 5
    InventoryValue.UI:Refresh()

    expectEqual(isHidden, true, "hidden for another bag")
    expectEqual(findReagentBar().hidden, false, "shown again")
end)

check("a vendor window marks the counted items in the reagent bag", function()
    fireEvent("MERCHANT_SHOW")
    local countedHasCoin, countedHasBorder = reagentButtons[1]:HasCoin(), reagentButtons[1]:HasBorder()
    local excludedHasCoin = reagentButtons[2]:HasCoin()
    fireEvent("MERCHANT_CLOSED")

    expectEqual(countedHasCoin, true, "coin on the counted item")
    expectEqual(countedHasBorder, true, "glow on the counted item")
    expectEqual(excludedHasCoin, false, "coin on the potion")
end)

local function expectLayout(height, firstOffset, secondOffset, description)
    expectEqual(reagentWindow.height, height, description .. ": window height")
    expectEqual(reagentButtons[1].offsetY, firstOffset, description .. ": first slot")
    expectEqual(reagentButtons[2].offsetY, secondOffset, description .. ": second slot")
end

check("the reagent window grows and lifts its slots, only once", function()
    InventoryValue.UI:Refresh()
    InventoryValue.UI:Refresh()
    expectLayout(160, 29, 71, "after two refreshes")
end)

check("the room stays when the client lays the window out again", function()
    reagentWindow:UpdateFrameSize()
    reagentWindow:UpdateItemLayout()
    expectLayout(160, 29, 71, "after a client layout")
    reagentWindow:UpdateItemLayout()
    expectLayout(160, 29, 71, "after the slots alone")
end)

check("the client may resize the window before it places the slots", function()
    for _, itemButton in ipairs(reagentButtons) do
        itemButton.offsetY = nil
    end
    reagentWindow:UpdateFrameSize()
    reagentWindow:UpdateItemLayout()
    expectLayout(160, 29, 71, "after the slots were placed")
end)

check("a closed reagent window is left alone", function()
    function reagentWindow:IsShown() return false end
    for _, itemButton in ipairs(reagentButtons) do
        itemButton.offsetY = nil
    end
    local succeeded = pcall(function() InventoryValue.UI:Refresh() end)
    function reagentWindow:IsShown() return true end
    reagentWindow:UpdateItemLayout()

    expectEqual(succeeded, true, "refresh with the window closed")
    expectLayout(160, 29, 71, "after reopening")
end)

check("a window that shows another bag or has its label hidden keeps the client layout", function()
    reagentWindowBagId = 2
    InventoryValue.UI:Refresh()
    expectLayout(140, 9, 51, "another bag")
    reagentWindowBagId = 5
    InventoryValue.UI:Refresh()

    InventoryValue.settings.showLabel = false
    InventoryValue.UI:Refresh()
    expectLayout(140, 9, 51, "label hidden")
    InventoryValue.settings.showLabel = true
    InventoryValue.UI:Refresh()
    expectLayout(160, 29, 71, "label shown")
end)

-- ---------------------------------------------------------------------------
-- Auction prices
-- ---------------------------------------------------------------------------

check("without the option there is no auction total", function()
    installAuctionAddons({ [SWORD_LINK] = 90000 }, {})
    local scan = scanBagWith({ { SWORD_LINK, 1 } })
    removeAuctionAddons()
    expectEqual(scan.auctionCopper, nil, "auction total")
end)

check("the auction total counts what can be auctioned and respects the exclusions", function()
    installAuctionAddons(
        { [SWORD_LINK] = 90000, [ORE_LINK] = 700, [POTION_LINK] = 500 }, {})
    InventoryValue.AuctionPrices:SetEnabled(true)
    InventoryValue.Exclusions:AddIgnoredItem(2589)
    slotsInEquipmentSet["0:5"] = true
    local scan = scanBagWith({
        { SWORD_LINK, 1 },
        { ORE_LINK, 3 },
        { POTION_LINK, 2 },
        { SWORD_LINK, 1, true },
        { SWORD_LINK, 1 },
        { LINEN_CLOTH_LINK, 1 },
        { SILVER_ITEM_LINK, 1 },
    })
    slotsInEquipmentSet["0:5"] = nil
    InventoryValue.Exclusions:RemoveIgnoredItem(2589)
    removeAuctionAddons()

    expectEqual(scan.auctionCopper, 90000 + 3 * 700, "auction total")
    expectEqual(scan.auctionUnpricedCount, 1, "stacks without a price")
    expectEqual(scan.totalCopper, 50000 + 50000 + 100, "vendor total is unchanged")
end)

check("TSM is selected first, and the player can choose Auctionator", function()
    installAuctionAddons({ [SWORD_LINK] = 90000 }, { [SWORD_LINK] = 80000 })
    InventoryValue.AuctionPrices:SetEnabled(true)
    local tsmScan = scanBagWith({ { SWORD_LINK, 1 } })
    InventoryValue.AuctionPrices:SelectSource("auctionator")
    local auctionatorScan = scanBagWith({ { SWORD_LINK, 1 } })
    removeAuctionAddons()

    expectEqual(tsmScan.auctionCopper, 90000, "TSM total")
    expectEqual(auctionatorScan.auctionCopper, 80000, "Auctionator total")
end)

check("only installed sources are offered, and a missing one is not replaced", function()
    installAuctionAddons({}, { [SWORD_LINK] = 80000 })
    TSM_API = nil
    local sources = InventoryValue.AuctionPrices:GetInstalledSources()
    InventoryValue.settings.useAuctionPrices = true
    InventoryValue.settings.auctionSource = "tsm"
    local scan = scanBagWith({ { SWORD_LINK, 1 } })
    removeAuctionAddons()

    expectEqual(#sources, 1, "installed sources")
    expectEqual(sources[1].id, "auctionator", "installed source")
    expectEqual(scan.auctionCopper, nil, "auction total")
end)

local AUCTION_ICON = "Interface\\Minimap\\Tracking\\Auctioneer"
local COIN_ICON = "Interface\\MoneyFrame\\UI-GoldIcon"

check("at a vendor, items worth twice as much at auction get the auction icon", function()
    local buttonsBySlot, restoreWindow = installStubBagWindow()
    local savedBag = bags[0]
    createBag(0, 4)
    putItem(0, 1, SWORD_LINK, 1)
    putItem(0, 2, SILVER_ITEM_LINK, 1)
    putItem(0, 3, ORE_LINK, 1)
    putItem(0, 4, LINEN_CLOTH_LINK, 1)
    installAuctionAddons(
        { [SWORD_LINK] = 100000, [SILVER_ITEM_LINK] = 199, [ORE_LINK] = 700 }, {})
    InventoryValue.AuctionPrices:SetEnabled(true)
    fireEvent("MERCHANT_SHOW")

    local seen = {}
    for slotIndex = 1, 4 do
        local itemButton = buttonsBySlot["0:" .. slotIndex]
        local icon = itemButton:GetShownCoin()
        seen[slotIndex] = { icon = icon and icon.texturePath, hasBorder = itemButton:HasBorder() }
    end
    fireEvent("MERCHANT_CLOSED")
    removeAuctionAddons()
    bags[0] = savedBag
    restoreWindow()

    expectEqual(seen[1].icon, AUCTION_ICON, "twice the vendor price")
    expectEqual(seen[2].icon, COIN_ICON, "less than twice")
    expectEqual(seen[3].icon, AUCTION_ICON, "no vendor price")
    expectEqual(seen[3].hasBorder, false, "no glow without a vendor price")
    expectEqual(seen[4].icon, COIN_ICON, "no auction price")
    expectEqual(seen[1].hasBorder, true, "glow stays with the auction icon")
end)

check("both bars and /iv show the auction total when the option is on", function()
    installAuctionAddons({ [SWORD_LINK] = 90000 }, {})
    InventoryValue.AuctionPrices:SetEnabled(true)
    InventoryValue.UI:Refresh()
    local mainScan = InventoryValue.Valuation:ScanBags()
    local reagentScan = InventoryValue.Valuation:ScanReagentBag()
    local mainText = createdFontStrings[1].text
    local reagentBar = findReagentBar()
    local reagentText = reagentBar.auctionLabel.text
    local firstLine = #chatLines + 1
    SlashCmdList["INVENTORYVALUE"]("")
    local foundAuctionLine = false
    for index = firstLine, #chatLines do
        if chatLines[index]:find("auction value (TradeSkillMaster)", 1, true) then
            foundAuctionLine = true
        end
    end
    removeAuctionAddons()
    InventoryValue.UI:Refresh()

    local money = InventoryValue.Money
    expectEqual(mainText, money:FormatWithIcons(mainScan.totalCopper) .. "   |T" .. AUCTION_ICON
        .. ":12:12:0:0|t " .. money:FormatWithIcons(mainScan.auctionCopper), "main bar")
    expectEqual(reagentText, "|T" .. AUCTION_ICON .. ":12:12:0:0|t "
        .. money:FormatWithIcons(reagentScan.auctionCopper), "reagent bar")
    expectEqual(foundAuctionLine, true, "chat line")
    expectEqual(createdFontStrings[1].text, money:FormatWithIcons(mainScan.totalCopper), "main bar when off")
    expectEqual(reagentBar.auctionLabel.text, "", "reagent bar when off")
end)

-- ---------------------------------------------------------------------------
-- Reasons, rows and the dev math window (the separate InventoryValueDebug addon)
-- ---------------------------------------------------------------------------

check("the addon table is shared with dev addons", function()
    expectEqual(InventoryValueAddon, InventoryValue, "global addon table")
end)

check("every exclusion has a reason", function()
    local exclusions = InventoryValue.Exclusions
    InventoryValue.Exclusions:AddIgnoredItem(4242)
    local reasons = {
        set = exclusions:GetExclusionReason(1, 7, 0, true),
        always = exclusions:GetExclusionReason(211527, 7, 0, false),
        tool = exclusions:GetExclusionReason(2901, 7, 0, false),
        ignored = exclusions:GetExclusionReason(4242, 7, 0, false),
        consumable = exclusions:GetExclusionReason(1, 0, 1, false),
        none = exclusions:GetExclusionReason(1, 7, 0, false),
    }
    InventoryValue.Exclusions:RemoveIgnoredItem(4242)

    expectEqual(reasons.set, "in an equipment set", "set")
    expectEqual(reasons.always, "always ignored", "always ignored")
    expectEqual(reasons.tool, "profession tool", "tool")
    expectEqual(reasons.ignored, "on your ignore list", "ignored")
    expectEqual(reasons.consumable, "consumable category not counted", "consumable")
    expectEqual(reasons.none, nil, "nothing to exclude")
end)

check("a scan keeps one row per stack with what was decided and why", function()
    installAuctionAddons({ [SWORD_LINK] = 100000, [ORE_LINK] = 700, [POTION_LINK] = 500 }, {})
    InventoryValue.AuctionPrices:SetEnabled(true)
    local scan = scanBagWith({
        { SWORD_LINK, 2 },
        { POTION_LINK, 3 },
        { ORE_LINK, 1 },
        { SWORD_LINK, 1, true },
        { UNKNOWN_LINK, 1 },
    })
    removeAuctionAddons()
    local rows = scan.rows

    expectEqual(#rows, 5, "rows")
    expectEqual(rows[1].vendorStatus, "counted", "sword vendor status")
    expectEqual(rows[1].auctionStatus, "counted", "sword auction status")
    expectEqual(rows[1].auctionUnitCopper, 100000, "sword auction price")
    expectEqual(rows[1].count, 2, "sword count")
    expectEqual(rows[2].vendorStatus, "left out", "potion vendor status")
    expectEqual(rows[2].auctionStatus, "left out", "potion auction status")
    expectEqual(rows[2].exclusionReason, "consumable category not counted", "potion reason")
    expectEqual(rows[3].vendorStatus, "no vendor price", "ore vendor status")
    expectEqual(rows[3].auctionStatus, "counted", "ore auction status")
    expectEqual(rows[4].auctionStatus, "soulbound", "bound sword auction status")
    expectEqual(rows[4].isBound, true, "bound flag")
    expectEqual(rows[5].vendorStatus, "loading", "unknown item")
    expectEqual(rows[5].bagId, 0, "row bag")
    expectEqual(rows[5].slotIndex, 5, "row slot")
end)

check("without auction prices the rows have no auction status", function()
    local scan = scanBagWith({ { SWORD_LINK, 1 } })
    expectEqual(scan.rows[1].auctionStatus, nil, "auction status")
end)

check("a dev addon can add a slash subcommand", function()
    local receivedInput = nil
    InventoryValue.Commands:Register("probe", function(input) receivedInput = input end)
    SlashCmdList["INVENTORYVALUE"]("probe extra words")
    expectEqual(receivedInput, "extra words", "text after the subcommand")
end)

check("/iv debug prints the usage while the dev addon is not loaded", function()
    local firstLine = #chatLines + 1
    SlashCmdList["INVENTORYVALUE"]("debug")
    expectEqual(chatLines[firstLine]:find("usage", 1, true) ~= nil, true, "usage line")
end)

local devNamespace = nil

check("the dev addon loads against the shared addon table", function()
    local tocContents = readAddonFile("../InventoryValueDebug/InventoryValueDebug.toc")
    devNamespace = {}
    for line in tocContents:gmatch("[^\r\n]+") do
        line = line:gsub("%s+$", "")
        if line ~= "" and not line:match("^#") then
            local chunk = assert(loadString(readAddonFile("../InventoryValueDebug/" .. line), "@" .. line))
            chunk("InventoryValueDebug", devNamespace)
        end
    end
    expectEqual(devNamespace.MathWindow ~= nil, true, "math window module")
end)

check("the counted rows of one table are listed largest first and added up", function()
    local listCountedRows = devNamespace.MathWindow.ListCountedRows
    local rows = {
        { bagId = 0, slotIndex = 1, name = "Linen Cloth", count = 20, vendorUnitCopper = 5, vendorStatus = "counted" },
        { bagId = 0, slotIndex = 2, name = "Healing Potion", count = 3, vendorUnitCopper = 300, vendorStatus = "left out" },
        { bagId = 0, slotIndex = 3, name = "A Sword With A Very Long Name", count = 1, vendorUnitCopper = 50000, vendorStatus = "counted" },
        { bagId = 0, slotIndex = 4, link = "item:9999", count = 1, vendorStatus = "loading" },
        { bagId = 0, slotIndex = 5, name = "Ore", count = 1, vendorUnitCopper = 0, vendorStatus = "no vendor price" },
    }
    local listing = listCountedRows(rows, "vendorStatus", "vendorUnitCopper")

    expectEqual(#listing.entries, 2, "counted rows")
    expectEqual(listing.entries[1].itemText, "A Sword With ... x1", "long names are cut")
    expectEqual(listing.entries[1].valueText, "5g", "largest first")
    expectEqual(listing.entries[2].itemText, "Linen Cloth x20", "second entry")
    expectEqual(listing.entries[2].valueText, "1s", "stack value")
    expectEqual(listing.totalCopper, 50100, "total of the listed rows")
end)

check("a total that differs from the bag bar is called out", function()
    local formatTotal = devNamespace.MathWindow.FormatTotal
    expectEqual(formatTotal(50100, 50100), "Total: 5g 1s", "matching total")
    expectEqual(formatTotal(50100, 40000), "Total: 5g 1s (the bag bar shows 4g)", "different total")
end)

check("/iv debug opens a window with a table for each total, paged together", function()
    local savedBag = bags[0]
    createBag(0, 17)
    for slotIndex = 1, 17 do
        putItem(0, slotIndex, SWORD_LINK, 1)
    end
    local buttonsBefore = #optionsWidgets.buttons

    local originalCreateFrame = CreateFrame
    CreateFrame = function(frameType)
        local frame = createLooseFrame(frameType)
        if frameType == "Button" then
            optionsWidgets.buttons[#optionsWidgets.buttons + 1] = frame
        end
        return frame
    end
    UIParent = {}
    UISpecialFrames = {}
    SlashCmdList["INVENTORYVALUE"]("debug")
    CreateFrame = originalCreateFrame

    local nextButton, previousButton
    for index = buttonsBefore + 1, #optionsWidgets.buttons do
        local button = optionsWidgets.buttons[index]
        if button.text == "Next" then nextButton = button end
        if button.text == "Previous" then previousButton = button end
    end
    local function shownLines(lines)
        local shownCount = 0
        for _, line in ipairs(lines) do
            if line.shown ~= false and line.text ~= "" then
                shownCount = shownCount + 1
            end
        end
        return shownCount
    end

    local tables = devNamespace.MathWindow.tables
    local scan = InventoryValue.Valuation:ScanBags()
    local reagentScan = InventoryValue.Valuation:ScanReagentBag()
    local money = InventoryValue.Money
    local firstEntry = scan.items[1]
    local firstPage = {
        lines = shownLines(tables.bag.vendor.itemLines),
        firstItemText = tables.bag.vendor.itemLines[1].text,
        firstValueText = tables.bag.vendor.valueLines[1].text,
    }
    local totalText = tables.bag.vendor.totalLine.text
    local reagentTotalText = tables.reagent.vendor.totalLine.text
    local auctionNote = tables.bag.auction.itemLines[1].text
    local auctionTotalText = tables.bag.auction.totalLine.text
    local titles = { tables.bag.title.text, tables.reagent.title.text }
    local pageOneText = tables.pageText.text

    nextButton.scripts["OnClick"](nextButton)
    local secondPageLines = shownLines(tables.bag.vendor.itemLines)
    local pageTwoText = tables.pageText.text
    previousButton.scripts["OnClick"](previousButton)
    local backOnFirstPage = shownLines(tables.bag.vendor.itemLines)
    bags[0] = savedBag

    expectEqual(titles[1], "BAG", "left panel title")
    expectEqual(titles[2], "REAGENT", "right panel title")
    expectEqual(firstPage.lines, 15, "rows on the first page")
    expectEqual(firstPage.firstItemText, firstEntry.name .. " x" .. firstEntry.count, "largest item first")
    expectEqual(firstPage.firstValueText, money:FormatShort(firstEntry.stackCopper), "its value")
    expectEqual(totalText, "Total: " .. money:FormatShort(scan.totalCopper), "bag vendor total")
    expectEqual(reagentTotalText, "Total: " .. money:FormatShort(reagentScan.totalCopper), "reagent vendor total")
    expectEqual(auctionNote, "Auction prices are off", "auction table note")
    expectEqual(auctionTotalText, "Total: -", "auction total when off")
    expectEqual(pageOneText, "Page 1 of 2", "first page number")
    expectEqual(secondPageLines, #scan.items - 15, "rows on the second page")
    expectEqual(pageTwoText, "Page 2 of 2", "second page number")
    expectEqual(backOnFirstPage, 15, "back on the first page")
end)

check("the auction table lists what counts at auction", function()
    installAuctionAddons({ [SWORD_LINK] = 90000 }, {})
    InventoryValue.AuctionPrices:SetEnabled(true)
    devNamespace.MathWindow:Refresh()
    local tables = devNamespace.MathWindow.tables
    local scan = InventoryValue.Valuation:ScanBags()
    local firstText = tables.bag.auction.itemLines[1].text
    local totalText = tables.bag.auction.totalLine.text
    local valueText = tables.bag.auction.valueLines[1].text
    removeAuctionAddons()

    expectEqual(firstText:find(" x%d+$") ~= nil, true, "an item line")
    expectEqual(valueText, InventoryValue.Money:FormatShort(90000 * tonumber(firstText:match(" x(%d+)$"))), "stack value")
    expectEqual(totalText, "Total: " .. InventoryValue.Money:FormatShort(scan.auctionCopper), "auction total")
end)

check("both windows use the title text of the window template", function()
    local titles = {}
    for _, frame in ipairs(optionsWidgets.frames) do
        titles[frame.TitleText.text] = true
    end
    expectEqual(titles["Inventory Value"], true, "options window title")
    expectEqual(titles["Inventory Value - the math"], true, "math window title")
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
    expectEqual(checkedButtons, 3, "checked buttons")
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
