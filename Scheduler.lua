local _, InventoryValue = ...

local Scheduler = {}
InventoryValue.Scheduler = Scheduler

-- Wraps a task so that any number of requests made before the next frame turn
-- into a single run. Bag events arrive once per bag, so without this a single
-- loot or sale would rescan the bags several times.
function Scheduler:CreateCoalescedTask(task)
    if type(task) ~= "function" then
        error("InventoryValue: scheduled task must be a function", 2)
    end

    local isPending = false
    return function()
        if isPending then
            return
        end
        isPending = true
        C_Timer.After(0, function()
            isPending = false
            task()
        end)
    end
end
