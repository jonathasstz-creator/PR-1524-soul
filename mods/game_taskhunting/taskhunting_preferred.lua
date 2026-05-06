-- ─────────────────────────────────────────────────────────────────────────────
-- game_taskhunting / taskhunting_preferred.lua
-- Preferred List window — creature selection, assign, unlock additional slots
-- ─────────────────────────────────────────────────────────────────────────────

local preferredListWindow = nil
local selectedPreferredItem = nil
local selectedRaceId = nil
-- raceId is stored as phantom label text on each list item (widget userdata keys are unreliable in sandboxed modules)

local SLOT_UNLOCK_COSTS = { [1]=300, [2]=600, [3]=900, [4]=1200 }

local OPT_PREFERRED_UNLOCK  = 12
local OPT_PREFERRED_CLEAR   = 13
local OPT_UNWANTED_CLEAR    = 14
local OPT_PREFERRED_ASSIGN  = 15
local OPT_UNWANTED_ASSIGN   = 16

-- Forward declarations (module-local)
local setCreatureInPanel
local getPanelForSlot

-- ─────────────────────────────────────────────────────────────────────────────
-- Creature panel helpers
-- ─────────────────────────────────────────────────────────────────────────────

setCreatureInPanel = function(panel, raceId)
    panel:destroyChildren()
    if not raceId or raceId == 0 then return end
    local c = g_ui.createWidget('UICreature', panel)
    c:fill('parent')
    c:setCreatureSize(56)
    if g_things and g_things.getRaceData then
        local raceData = g_things.getRaceData(raceId)
        if raceData and raceData.outfit then
            c:setOutfit(raceData.outfit)
            c:setDirection(2)
            c:getCreature():setStaticWalking(1000)
        end
    end
end

getPanelForSlot = function(slotIndex, isUnwanted)
    if not preferredListWindow then return nil end
    if slotIndex == 0 then
        local id = isUnwanted and 'unwantedCreaturePanel' or 'preferredCreaturePanel'
        return preferredListWindow:recursiveGetChildById(id)
    end
    -- additional slots 1-4
    local slot = preferredListWindow:recursiveGetChildById('additionalSlot' .. slotIndex)
    if not slot then return nil end
    local id = isUnwanted and 'unwPanel' or 'prefPanel'
    return slot:getChildById(id)
end

-- ─────────────────────────────────────────────────────────────────────────────
-- Selection
-- ─────────────────────────────────────────────────────────────────────────────

local function getRaceIdFromItem(item)
    local label = item:getChildById('raceIdData')
    if not label then return nil end
    local v = tonumber(label:getText())
    return v
end

function selectPreferredItem(item)
    local raceId = getRaceIdFromItem(item)
    if selectedPreferredItem and selectedPreferredItem ~= item then
        local isOdd = (selectedPreferredItem:getId() == 'odd')
        selectedPreferredItem:setBackgroundColor(isOdd and '#414141' or '#484848')
    end
    selectedPreferredItem = item
    selectedRaceId = raceId
    item:setBackgroundColor('#585858')
end

-- ─────────────────────────────────────────────────────────────────────────────
-- Assign
-- ─────────────────────────────────────────────────────────────────────────────

function assignPreferred(slotIndex)
    if not selectedPreferredItem or not selectedRaceId then return end
    local panel = getPanelForSlot(slotIndex, false)
    if panel then setCreatureInPanel(panel, selectedRaceId) end
    taskSendAction(OPT_PREFERRED_ASSIGN, slotIndex, selectedRaceId)
end

function assignUnwanted(slotIndex)
    if not selectedPreferredItem or not selectedRaceId then return end
    local panel = getPanelForSlot(slotIndex, true)
    if panel then setCreatureInPanel(panel, selectedRaceId) end
    taskSendAction(OPT_UNWANTED_ASSIGN, slotIndex, selectedRaceId)
end

-- ─────────────────────────────────────────────────────────────────────────────
-- Unlock additional slot
-- ─────────────────────────────────────────────────────────────────────────────

function unlockPreferredSlot(slotIndex)
    taskSendAction(OPT_PREFERRED_UNLOCK, slotIndex)
end

-- ─────────────────────────────────────────────────────────────────────────────
-- Build unlocked slot UI (replaces locked content with assign panels)
-- ─────────────────────────────────────────────────────────────────────────────

local function buildUnlockedSlot(slot, slotIndex)
    if slot:getChildById('prefPanel') then return end  -- already built
    slot:destroyChildren()

    local prefPanel = g_ui.createWidget('UIWidget', slot)
    prefPanel:setId('prefPanel')
    prefPanel:setSize({width=64, height=64})
    prefPanel:setImageSource('/images/ui/1pixel-down-frame')
    prefPanel:setImageBorder(3)
    prefPanel:addAnchor(AnchorTop, 'parent', AnchorTop)
    prefPanel:addAnchor(AnchorLeft, 'parent', AnchorLeft)
    prefPanel:setMarginTop(0)
    prefPanel:setMarginLeft(11)

    local prefBtn = g_ui.createWidget('Button', slot)
    prefBtn:setId('prefAssignBtn')
    prefBtn:setText(tr('Assign'))
    prefBtn:setWidth(43)
    prefBtn:setHeight(20)
    prefBtn:addAnchor(AnchorVerticalCenter, 'prefPanel', AnchorVerticalCenter)
    prefBtn:addAnchor(AnchorLeft, 'prefPanel', AnchorRight)
    prefBtn:setMarginLeft(10)
    prefBtn.onClick = function() assignPreferred(slotIndex) end

    local unwPanel = g_ui.createWidget('UIWidget', slot)
    unwPanel:setId('unwPanel')
    unwPanel:setSize({width=64, height=64})
    unwPanel:setImageSource('/images/ui/1pixel-down-frame')
    unwPanel:setImageBorder(3)
    unwPanel:addAnchor(AnchorTop, 'prefPanel', AnchorTop)
    unwPanel:addAnchor(AnchorLeft, 'prefAssignBtn', AnchorRight)
    unwPanel:setMarginLeft(20)

    local unwBtn = g_ui.createWidget('Button', slot)
    unwBtn:setId('unwAssignBtn')
    unwBtn:setText(tr('Assign'))
    unwBtn:setWidth(43)
    unwBtn:setHeight(20)
    unwBtn:addAnchor(AnchorVerticalCenter, 'unwPanel', AnchorVerticalCenter)
    unwBtn:addAnchor(AnchorLeft, 'unwPanel', AnchorRight)
    unwBtn:setMarginLeft(10)
    unwBtn.onClick = function() assignUnwanted(slotIndex) end
end

-- ─────────────────────────────────────────────────────────────────────────────
-- Update additional slots (called after server data arrives)
-- ─────────────────────────────────────────────────────────────────────────────

function updateAdditionalSlots()
    if not preferredListWindow then return end
    if not cachedPreferredLists then return end

    -- Slot 0 = base row (always unlocked)
    local baseSlot = cachedPreferredLists[1]
    if baseSlot then
        local prefPanel = preferredListWindow:recursiveGetChildById('preferredCreaturePanel')
        local unwPanel  = preferredListWindow:recursiveGetChildById('unwantedCreaturePanel')
        if prefPanel then setCreatureInPanel(prefPanel, baseSlot.preferredRaceId) end
        if unwPanel  then setCreatureInPanel(unwPanel,  baseSlot.unwantedRaceId)  end
    end

    -- Additional slots 1-4
    for i = 1, 4 do
        local slot = preferredListWindow:recursiveGetChildById('additionalSlot' .. i)
        if not slot then goto continue end

        local slotData = cachedPreferredLists[i + 1]
        local isUnlocked = slotData and (slotData.activedList == 1)

        if isUnlocked then
            buildUnlockedSlot(slot, i)
            -- Restore creatures
            local prefPanel = slot:getChildById('prefPanel')
            local unwPanel  = slot:getChildById('unwPanel')
            if prefPanel and slotData.preferredRaceId ~= 0 then
                setCreatureInPanel(prefPanel, slotData.preferredRaceId)
            end
            if unwPanel and slotData.unwantedRaceId ~= 0 then
                setCreatureInPanel(unwPanel, slotData.unwantedRaceId)
            end
        else
            -- Locked: show cost + unlock button
            local cost = SLOT_UNLOCK_COSTS[i] or 0
            local unlockBtn = slot:getChildById('unlockBtn')
            if unlockBtn then
                unlockBtn:setEnabled(true)
            end
            -- Update cost label in infoPanel
            local infoPanel = slot:getChildById('infoPanel')
            if infoPanel then
                local costLabel = infoPanel:getChildById('costLabel')
                if not costLabel then
                    costLabel = g_ui.createWidget('UILabel', infoPanel)
                    costLabel:setId('costLabel')
                    costLabel:setFont('Verdana Bold-11px')
                    costLabel:setColor('#dfdfdf')
                    costLabel:setTextAutoResize(true)
                    costLabel:addAnchor(AnchorVerticalCenter, 'parent', AnchorVerticalCenter)
                    costLabel:addAnchor(AnchorRight, 'slotIcon', AnchorLeft)
                    costLabel:setMarginRight(3)
                end
                costLabel:setText(tostring(cost))
            end
        end

        ::continue::
    end
end

-- ─────────────────────────────────────────────────────────────────────────────
-- Populate creature list
-- ─────────────────────────────────────────────────────────────────────────────

function populatePreferredList()
    if not preferredListWindow then return end
    local list = preferredListWindow:recursiveGetChildById('creaturesList')
    if not list then return end
    -- Only rebuild if the list is empty (first open or after window destroy)
    if #list:getChildren() > 0 then return end
    list:destroyChildren()

    local races = {}
    if g_things and g_things.getRacesByName then
        races = g_things.getRacesByName('')
    end

    -- Filter bosses, sort alphabetically
    local filtered = {}
    for _, race in ipairs(races) do
        if not race.boss then
            filtered[#filtered + 1] = race
        end
    end
    table.sort(filtered, function(a, b)
        return (a.name or '') < (b.name or '')
    end)

    for idx, race in ipairs(filtered) do
        local item = g_ui.createWidget('PreferredListItem', list)
        local isOdd = (idx % 2 == 1)
        item:setId(isOdd and 'odd' or 'even')
        item:setBackgroundColor(isOdd and '#414141' or '#484848')

        -- Store raceId as hidden label text (widget userdata keys are unreliable in sandboxed modules)
        local dataLabel = g_ui.createWidget('UILabel', item)
        dataLabel:setId('raceIdData')
        dataLabel:setText(tostring(race.raceId or 0))
        dataLabel:setVisible(false)
        dataLabel:setPhantom(true)

        local creatureSlot = item:getChildById('creatureSlot')
        if creatureSlot then
            local c = g_ui.createWidget('UICreature', creatureSlot)
            c:fill('parent')
            c:setCreatureSize(36)
            c:setPhantom(true)
            if race.outfit then
                c:setOutfit(race.outfit)
                c:setDirection(2)
                c:getCreature():setStaticWalking(1000)
            end
        end

        local nameLabel = item:getChildById('creatureName')
        if nameLabel then
            nameLabel:setText(race.name or '')
        end
    end
end

-- ─────────────────────────────────────────────────────────────────────────────
-- Filter list by text
-- ─────────────────────────────────────────────────────────────────────────────

function filterPreferredList(text)
    if not preferredListWindow then return end
    local list = preferredListWindow:recursiveGetChildById('creaturesList')
    if not list then return end

    local filter = text:lower()
    local visibleIndex = 0
    for _, item in ipairs(list:getChildren()) do
        local nameLabel = item:getChildById('creatureName')
        local name = nameLabel and nameLabel:getText():lower() or ''
        local visible = (filter == '' or name:find(filter, 1, true) ~= nil)
        item:setVisible(visible)
        if visible then
            visibleIndex = visibleIndex + 1
            local isOdd = (visibleIndex % 2 == 1)
            item:setId(isOdd and 'odd' or 'even')
            item:setBackgroundColor(isOdd and '#414141' or '#484848')
        end
    end
end

-- ─────────────────────────────────────────────────────────────────────────────
-- Wire base row assign buttons
-- ─────────────────────────────────────────────────────────────────────────────

local function wirePreferredListButtons()
    if not preferredListWindow then return end
    local prefBtn = preferredListWindow:recursiveGetChildById('preferredAssignBtn')
    if prefBtn then
        prefBtn.onClick = function() assignPreferred(0) end
    end
    local unwBtn = preferredListWindow:recursiveGetChildById('unwantedAssignBtn')
    if unwBtn then
        unwBtn.onClick = function() assignUnwanted(0) end
    end
end

-- ─────────────────────────────────────────────────────────────────────────────
-- Open / close
-- ─────────────────────────────────────────────────────────────────────────────

function openPreferredList()
    if preferredListWindow then
        preferredListWindow:show()
        preferredListWindow:raise()
        preferredListWindow:focus()
        populatePreferredList()
        updateAdditionalSlots()
        return
    end
    preferredListWindow = g_ui.createWidget('PreferredListWindow', rootWidget)
    wirePreferredListButtons()
    populatePreferredList()
    updateAdditionalSlots()
end

function closePreferredList()
    if preferredListWindow then
        preferredListWindow:hide()
    end
    selectedPreferredItem = nil
    selectedRaceId = nil
    -- Do NOT clear widgetRaceId here — the list widgets persist in the hidden window
    -- and would lose their raceId mapping if we cleared it
end
