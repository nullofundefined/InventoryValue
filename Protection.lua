local addonName, InventoryValue = ...

-- Decides which items the player needs and must never be suggested for removal:
--   1. items the player protected by hand,
--   2. tools of a profession the player has (ProfessionTools.lua),
--   3. reagents of recipes the player knows. They are read from the client's
--      recipe data (no profession window needed) and remembered per character,
--      so a reagent stays protected even if a later read returns fewer recipes.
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

local function isRememberedReagent(itemId)
    local rememberedReagents = InventoryValueDB.knownRecipeReagents[getCharacterKey()]
    return rememberedReagents ~= nil and rememberedReagents[itemId] == true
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
    return isRememberedReagent(itemId)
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

-- Number of reagents remembered for this character, for the diagnostic command.
function Protection:GetRememberedReagentCount()
    local reagentCount = 0
    for _ in pairs(InventoryValueDB.knownRecipeReagents[getCharacterKey()] or {}) do
        reagentCount = reagentCount + 1
    end
    return reagentCount
end

local function getRememberedReagents()
    local characterKey = getCharacterKey()
    if InventoryValueDB.knownRecipeReagents[characterKey] == nil then
        InventoryValueDB.knownRecipeReagents[characterKey] = {}
    end
    return InventoryValueDB.knownRecipeReagents[characterKey]
end

local function rememberRecipeReagents(rememberedReagents, recipeId)
    local schematic = C_TradeSkillUI.GetRecipeSchematic(recipeId, false)
    -- The client has no recipe data for a profession it has not loaded.
    if schematic == nil then
        return
    end
    for _, reagentSlot in ipairs(schematic.reagentSlotSchematics) do
        for _, reagent in ipairs(reagentSlot.reagents) do
            rememberedReagents[reagent.itemID] = true
        end
    end
end

-- Remembers the reagents of one recipe the player just learned. Unlike the
-- full read, this does not depend on the recipe's profession being loaded.
function Protection:RememberLearnedRecipeReagents(recipeId)
    requireFunction(C_TradeSkillUI and C_TradeSkillUI.GetRecipeSchematic,
        "C_TradeSkillUI.GetRecipeSchematic")
    rememberRecipeReagents(getRememberedReagents(), recipeId)
end

-- Adds the reagents of every recipe the client lists that the player knows.
-- Reagents are only ever added: the client may list just some professions'
-- recipes at a given moment, and that must not make earlier ones unprotected.
-- Returns how many known recipes were read, for the diagnostic command.
function Protection:RememberKnownRecipeReagents()
    requireFunction(IsPlayerSpell, "IsPlayerSpell")
    requireFunction(C_TradeSkillUI and C_TradeSkillUI.GetAllRecipeIDs,
        "C_TradeSkillUI.GetAllRecipeIDs")
    requireFunction(C_TradeSkillUI.GetRecipeSchematic, "C_TradeSkillUI.GetRecipeSchematic")

    local rememberedReagents = getRememberedReagents()

    local knownRecipeCount = 0
    for _, recipeId in ipairs(C_TradeSkillUI.GetAllRecipeIDs()) do
        if IsPlayerSpell(recipeId) then
            knownRecipeCount = knownRecipeCount + 1
            rememberRecipeReagents(rememberedReagents, recipeId)
        end
    end
    self.lastKnownRecipeCount = knownRecipeCount
    return knownRecipeCount
end

InventoryValue:RegisterEvent("ADDON_LOADED", function(loadedAddonName)
    if loadedAddonName ~= addonName then
        return
    end
    if InventoryValueDB.protectedItems == nil then
        InventoryValueDB.protectedItems = {}
    end
    if InventoryValueDB.knownRecipeReagents == nil then
        InventoryValueDB.knownRecipeReagents = {}
    end
    -- Replaced by knownRecipeReagents, which is not split by profession.
    InventoryValueDB.reagentCache = nil
end)

-- The recipe list can be incomplete right after login, and it changes when a
-- profession window opens or a recipe is learned. Each event asks for a read,
-- and the reads in one frame are merged.
local requestReagentRead = InventoryValue.Scheduler:CreateCoalescedTask(function()
    Protection:RememberKnownRecipeReagents()
end)

InventoryValue:RegisterEvent("PLAYER_LOGIN", requestReagentRead)
InventoryValue:RegisterEvent("TRADE_SKILL_LIST_UPDATE", requestReagentRead)
InventoryValue:RegisterEvent("NEW_RECIPE_LEARNED", function(recipeId)
    Protection:RememberLearnedRecipeReagents(recipeId)
    requestReagentRead()
end)
InventoryValue:RegisterEvent("SKILL_LINES_CHANGED", requestReagentRead)
