local addonName, InventoryValue = ...

-- Decides which items the player needs and must never be suggested for removal:
--   1. items the player protected by hand,
--   2. tools of a profession the player has (ProfessionTools.lua),
--   3. reagents of recipes the player knows, remembered from the last time the
--      profession window was open (the client only exposes recipes then).
local Protection = {}
InventoryValue.Protection = Protection

-- GetProfessions returns the two main professions, archaeology, fishing and
-- cooking, in that order, with nil for the ones the player does not have.
local PROFESSION_SLOT_COUNT = 5

local SKILL_LINE_INDEX_IN_PROFESSION_INFO = 7

local function requireFunction(functionValue, functionName)
    if type(functionValue) ~= "function" then
        error("InventoryValue: this client does not provide " .. functionName)
    end
end

local function getCharacterKey()
    return UnitName("player") .. "-" .. GetRealmName()
end

-- "|cff...|Hitem:2901::::|h[Mining Pick]|h|r" or "item:2901" or "2901" -> 2901
function Protection:ParseItemId(itemText)
    if type(itemText) ~= "string" then
        return nil
    end
    local itemId = itemText:match("item:(%d+)") or itemText:match("^%s*(%d+)%s*$")
    if itemId == nil then
        return nil
    end
    return tonumber(itemId)
end

-- Returns a set { [skillLineId] = true } of the professions the player has.
function Protection:GetKnownSkillLines()
    requireFunction(GetProfessions, "GetProfessions")
    requireFunction(GetProfessionInfo, "GetProfessionInfo")

    local knownSkillLines = {}
    local professionIndexes = { GetProfessions() }
    for slot = 1, PROFESSION_SLOT_COUNT do
        local professionIndex = professionIndexes[slot]
        if professionIndex ~= nil then
            local professionInfo = { GetProfessionInfo(professionIndex) }
            local skillLineId = professionInfo[SKILL_LINE_INDEX_IN_PROFESSION_INFO]
            if skillLineId ~= nil then
                knownSkillLines[skillLineId] = true
            end
        end
    end
    return knownSkillLines
end

local function isCachedReagent(itemId)
    local reagentsBySkillLine = InventoryValueDB.reagentCache[getCharacterKey()]
    if reagentsBySkillLine == nil then
        return false
    end
    for _, reagentItemIds in pairs(reagentsBySkillLine) do
        if reagentItemIds[itemId] then
            return true
        end
    end
    return false
end

-- Pass a snapshot from GetKnownSkillLines so a whole bag scan asks the client
-- about professions once, not once per item.
function Protection:IsProtected(itemId, knownSkillLines)
    if InventoryValueDB.protectedItems[itemId] then
        return true
    end
    local toolSkillLine = InventoryValue.ProfessionTools.SKILL_LINE_BY_ITEM_ID[itemId]
    if toolSkillLine ~= nil and knownSkillLines[toolSkillLine] then
        return true
    end
    return isCachedReagent(itemId)
end

function Protection:SetManuallyProtected(itemId, isProtected)
    if isProtected then
        InventoryValueDB.protectedItems[itemId] = true
    else
        InventoryValueDB.protectedItems[itemId] = nil
    end
end

function Protection:GetManuallyProtectedItemIds()
    local itemIds = {}
    for itemId in pairs(InventoryValueDB.protectedItems) do
        itemIds[#itemIds + 1] = itemId
    end
    table.sort(itemIds)
    return itemIds
end

-- Number of remembered reagents per profession, for the diagnostic command.
function Protection:GetCachedReagentCounts()
    local counts = {}
    local reagentsBySkillLine = InventoryValueDB.reagentCache[getCharacterKey()] or {}
    for skillLineId, reagentItemIds in pairs(reagentsBySkillLine) do
        local reagentCount = 0
        for _ in pairs(reagentItemIds) do
            reagentCount = reagentCount + 1
        end
        counts[skillLineId] = reagentCount
    end
    return counts
end

-- Reads the reagents of every recipe the player knows in the open profession
-- window and remembers them for that profession.
function Protection:CacheOpenProfession()
    requireFunction(C_TradeSkillUI and C_TradeSkillUI.GetBaseProfessionInfo,
        "C_TradeSkillUI.GetBaseProfessionInfo")
    requireFunction(C_TradeSkillUI.GetAllRecipeIDs, "C_TradeSkillUI.GetAllRecipeIDs")
    requireFunction(C_TradeSkillUI.GetRecipeInfo, "C_TradeSkillUI.GetRecipeInfo")
    requireFunction(C_TradeSkillUI.GetRecipeSchematic, "C_TradeSkillUI.GetRecipeSchematic")

    local professionInfo = C_TradeSkillUI.GetBaseProfessionInfo()
    local skillLineId = professionInfo and professionInfo.professionID
    if skillLineId == nil or skillLineId == 0 then
        return
    end

    local reagentItemIds = {}
    for _, recipeId in ipairs(C_TradeSkillUI.GetAllRecipeIDs()) do
        local recipeInfo = C_TradeSkillUI.GetRecipeInfo(recipeId)
        if recipeInfo ~= nil and recipeInfo.learned then
            local schematic = C_TradeSkillUI.GetRecipeSchematic(recipeId, false)
            for _, reagentSlot in ipairs(schematic.reagentSlotSchematics) do
                for _, reagent in ipairs(reagentSlot.reagents) do
                    reagentItemIds[reagent.itemID] = true
                end
            end
        end
    end

    -- The recipe list can be empty while the window is still loading; the
    -- client sends another update when it is ready.
    if next(reagentItemIds) == nil then
        return
    end

    local characterKey = getCharacterKey()
    if InventoryValueDB.reagentCache[characterKey] == nil then
        InventoryValueDB.reagentCache[characterKey] = {}
    end
    InventoryValueDB.reagentCache[characterKey][skillLineId] = reagentItemIds
end

InventoryValue:RegisterEvent("ADDON_LOADED", function(loadedAddonName)
    if loadedAddonName ~= addonName then
        return
    end
    if InventoryValueDB.protectedItems == nil then
        InventoryValueDB.protectedItems = {}
    end
    if InventoryValueDB.reagentCache == nil then
        InventoryValueDB.reagentCache = {}
    end
end)

InventoryValue:RegisterEvent("TRADE_SKILL_LIST_UPDATE", function()
    Protection:CacheOpenProfession()
end)
