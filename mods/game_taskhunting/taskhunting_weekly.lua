-- ─────────────────────────────────────────────────────────────────────────────
-- game_taskhunting / taskhunting_weekly.lua
-- Weekly board UI
-- ─────────────────────────────────────────────────────────────────────────────

local OPT_WEEKLY_DELIVER           = 8
local OPT_WEEKLY_SELECT_DIFFICULTY = 9

local function truncateText(text, maxChars)
    if #text > maxChars then
        return text:sub(1, maxChars - 3) .. '...'
    end
    return text
end

function populateWeeklyTasks()
    if not taskBoardWindow or not cachedWeeklyData then return end
    local data = cachedWeeklyData

    local hasExpansion = (data.hasWeeklyTaskExpansion == 1)

    local unlockBtn = taskBoardWindow:recursiveGetChildById('unlockPermanentlyBtn')
    if unlockBtn then unlockBtn:setVisible(not hasExpansion) end
    local unlockBtnDelivery = taskBoardWindow:recursiveGetChildById('unlockPermanentlyBtnDelivery')
    if unlockBtnDelivery then unlockBtnDelivery:setVisible(not hasExpansion) end

    -- Difficulty selection overlay
    local diffWindow = taskBoardWindow:getChildById('difficultySelectWindow')
    if diffWindow then
        local needsSelection = (data.weeklyProgressFinished == 1)
        setDifficultyWindowVisible(needsSelection)

        if needsSelection then
            local maxKill     = hasExpansion and 9 or 6
            local maxDelivery = hasExpansion and 9 or 6
            local anyDone = ((data.anyCreatureCurrentKills or 0) >= (data.anyCreatureTotalKills or 1) and (data.anyCreatureTotalKills or 0) > 0) and 1 or 0
            local completedKill     = (data.completedKillTasks or 0) + anyDone
            local completedDelivery = data.completedDeliveryTasks or 0

            local killLbl = diffWindow:getChildById('weeklyKillTasksLabel')
            if killLbl then
                killLbl:setText('You have completed ' .. completedKill .. ' / ' .. maxKill .. ' kill tasks.')
            end

            local delivLbl = diffWindow:getChildById('weeklyDeliveryTasksLabel')
            if delivLbl then
                delivLbl:setText('You have completed ' .. completedDelivery .. ' / ' .. maxDelivery .. ' delivery tasks.')
            end

            local totalLbl = diffWindow:getChildById('weeklyTotalEarnedLabel')
            if totalLbl then
                totalLbl:setText('Total earned: ' .. (data.rewardHuntingTasksPoints or 0) .. ' and ' .. (data.rewardSoulseals or 0))
            end
        end
    end

    -- Weekly difficulty combo
    local weeklyDiffCombo = taskBoardWindow:recursiveGetChildById('weeklyDifficultyComboBox')
    if weeklyDiffCombo then
        weeklyDiffCombo.onOptionChange = function(widget, text)
            local map = { beginner=0, adept=1, expert=2, master=3 }
            local diff = map[text:lower()] or 0
            taskSendAction(OPT_WEEKLY_SELECT_DIFFICULTY, diff)
        end
    end

    -- Kill tasks
    local killTaskPanel = taskBoardWindow:recursiveGetChildById('killTaskPanel')
    if killTaskPanel then
        killTaskPanel:destroyChildren()

        local anyWidget = g_ui.createWidget('WeeklyKillTask', killTaskPanel)
        if anyWidget then
            local nameLabel = anyWidget:getChildById('monsterName')
            if nameLabel then nameLabel:setText(truncateText('Any Creature', 18)) end
            local cur = anyWidget:getChildById('killCurrent')
            if cur then cur:setText(tostring(data.anyCreatureCurrentKills or 0)) end
            local tot = anyWidget:getChildById('killTotal')
            if tot then tot:setText(tostring(data.anyCreatureTotalKills or 0)) end
            local anyImg = anyWidget:getChildById('anyCreatureImg')
            if anyImg then anyImg:setVisible(true) end
        end

        for _, task in ipairs(data.killTasks or {}) do
            local widget = g_ui.createWidget('WeeklyKillTask', killTaskPanel)
            if widget then
                local nameLabel = widget:getChildById('monsterName')
                if nameLabel then
                    local fullName = getCreatureNameByRaceId(task.raceId) or ('Race #' .. task.raceId)
                    local truncated = truncateText(fullName, 18)
                    nameLabel:setText(truncated)
                    if truncated ~= fullName then nameLabel:setTooltip(fullName) end
                end
                local cur = widget:getChildById('killCurrent')
                if cur then cur:setText(tostring(task.currentKills)) end
                local tot = widget:getChildById('killTotal')
                if tot then tot:setText(tostring(task.totalKills)) end
                local icon = widget:getChildById('creatureIcon')
                if icon then setCreatureByRaceId(icon, task.raceId) end
            end
        end
    end

    -- Delivery tasks
    local delivPanel = taskBoardWindow:recursiveGetChildById('deliveryTaskPanel')
    if delivPanel then
        delivPanel:destroyChildren()
        for _, task in ipairs(data.deliveryTasks or {}) do
            local widget = g_ui.createWidget('WeeklyDeliveryTask', delivPanel)
            if widget then
                local nameLabel = widget:getChildById('monsterName')
                if nameLabel then
                    local itemName = task.itemId and g_things.getThingType(task.itemId, ThingCategoryItem) and
                                     g_things.getThingType(task.itemId, ThingCategoryItem):getName() or ('Item #' .. (task.itemId or 0))
                    local truncated = truncateText(itemName, 18)
                    nameLabel:setText(truncated)
                    if truncated ~= itemName then nameLabel:setTooltip(itemName) end
                end
                local iconWidget = widget:getChildById('itemIcon')
                local itemWidget = iconWidget and iconWidget:getChildById('itemDisplay')
                if itemWidget and task.itemId then itemWidget:setItemId(task.itemId) end

                local isDelivered = (task.delivered == 1)
                local available   = task.availableOrCollected or 0
                local total       = task.totalItems or 0
                local current     = isDelivered and total or available
                local hasEnough   = available >= total and total > 0

                local cur = widget:getChildById('killCurrent')
                if cur then
                    cur:setText(tostring(current))
                    cur:setColor((isDelivered or hasEnough) and '#00ff00' or '#d13b3b')
                end
                local tot = widget:getChildById('killTotal')
                if tot then tot:setText(tostring(total)) end

                local delivBtn = widget:getChildById('deliverBtn')
                if delivBtn then
                    local canDeliver = not isDelivered and hasEnough
                    delivBtn:setEnabled(canDeliver)
                    local idx = task.index
                    delivBtn.onClick = function()
                        taskSendAction(OPT_WEEKLY_DELIVER, idx)
                    end
                end
            end
        end
    end

    -- Progress bar
    local infoPanel = taskBoardWindow:recursiveGetChildById('weeklyProgressInfoPanel')
    if infoPanel then
        local maxKill     = hasExpansion and 9 or 6
        local maxDelivery = hasExpansion and 9 or 6
        local totalTasks  = maxKill + maxDelivery
        local anyDone = ((data.anyCreatureCurrentKills or 0) >= (data.anyCreatureTotalKills or 1) and (data.anyCreatureTotalKills or 0) > 0) and 1 or 0
        local completedKill     = (data.completedKillTasks or 0) + anyDone
        local completedDelivery = data.completedDeliveryTasks or 0
        local completedTotal    = completedKill + completedDelivery

        local bar = infoPanel:getChildById('weeklyProgressBar')
        if bar then
            local panelWidth = infoPanel:getWidth() - 2
            -- Segment breakpoints in pixels matching separator positions (4/8/12/16/18 tasks)
            local segPx   = { 0, 126, 255, 384, 513, panelWidth }
            local segTask = { 0,   4,   8,  12,  16,  totalTasks }
            local barWidth = 0
            if totalTasks > 0 then
                local t = math.min(completedTotal, totalTasks)
                for i = 1, #segTask - 1 do
                    if t <= segTask[i + 1] then
                        local frac = (t - segTask[i]) / (segTask[i + 1] - segTask[i])
                        barWidth = segPx[i] + math.floor(frac * (segPx[i + 1] - segPx[i]))
                        break
                    end
                end
            end
            bar:setWidth(math.max(0, barWidth))
            if completedTotal >= totalTasks then
                bar:setImageSource('/game_cyclopedia/images/bestiary/fill')
            else
                bar:setImageSource('/game_cyclopedia/images/bestiary/progressbar-orange-small')
            end
        end
    end

    -- Reward labels
    local rewardHTP = taskBoardWindow:recursiveGetChildById('weeklyRewardHTP')
    if rewardHTP then rewardHTP:setText(tostring(data.rewardHuntingTasksPoints or 0)) end
    local rewardSeals = taskBoardWindow:recursiveGetChildById('weeklyRewardSeals')
    if rewardSeals then rewardSeals:setText(tostring(data.rewardSoulseals or 0)) end

    -- Days remaining
    local daysLabel = taskBoardWindow:recursiveGetChildById('weeklyDaysRemainingLabel')
    if daysLabel then
        local resetTs = data.resetTimestamp or 0
        local now = os.time()
        local secsRemaining = resetTs - now
        local days = secsRemaining > 0 and math.ceil(secsRemaining / 86400) or 0
        daysLabel:setText(days .. ' day(s) remaining')
    end

    -- XP reward label
    local xpLabel = taskBoardWindow:recursiveGetChildById('weeklyXpRewardLabel')
    if xpLabel then
        local killXp  = data.killTaskRewardExp or 0
        local delivXp = data.deliveryTaskRewardExp or 0
        local function formatCommas(n)
            local s = tostring(math.floor(n))
            return s:reverse():gsub('(%d%d%d)', '%1,'):reverse():gsub('^,', '')
        end
        xpLabel:setText('Each kill task will reward you with ' .. formatCommas(killXp) ..
            ' XP and each delivery task will reward you with ' .. formatCommas(delivXp) .. ' XP.')
    end
end
