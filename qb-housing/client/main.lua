-- ============================================================
--  qb-housing · client/main.lua
-- ============================================================
local QBCore      = exports['qb-core']:GetCoreObject()
local insideHouse = nil   -- property key of the house we're inside
local shellOffset = nil   -- vector3 offset used for this instance

-- ─── Utilities ──────────────────────────────────────────────

local function notify(msg, ntype)
    lib.notify({ title = 'Housing', description = msg, type = ntype or 'inform' })
end

local function isOwner(property)
    local houses = QBCore.Functions.TriggerCallback('qb-housing:server:getMyHouses', function() end)
    -- synchronous wrapper via while-wait pattern used in callbacks below
end

-- ─── Shell / Instance helpers ───────────────────────────────

local function getShellSpawn(property)
    local cfg   = Config.Properties[property]
    local shell = Config.Shells[cfg.shell]
    -- Each property gets a unique vertical slot to prevent overlap
    local idx   = 0
    for k, _ in pairs(Config.Properties) do
        if k == property then break end
        idx = idx + 1
    end
    return vector4(
        shell.offset.x + (idx * 30),
        shell.offset.y,
        shell.offset.z,
        cfg.spawn.w
    )
end

-- ─── Enter House ────────────────────────────────────────────

local function enterHouse(property)
    QBCore.Functions.TriggerCallback('qb-housing:server:hasAccess', function(hasAccess)
        if not hasAccess then
            return notify('You do not have access to this property.', 'error')
        end

        local cfg    = Config.Properties[property]
        local spawn  = getShellSpawn(property)

        -- Load furniture before teleporting
        QBCore.Functions.TriggerCallback('qb-housing:server:getFurniture', function(furnitureData)
            insideHouse = property
            shellOffset = vector3(spawn.x, spawn.y, spawn.z)

            -- Fade out → teleport → fade in
            DoScreenFadeOut(500)
            Wait(600)
            local ped = PlayerPedId()
            SetEntityCoords(ped, spawn.x, spawn.y, spawn.z, false, false, false, false)
            SetEntityHeading(ped, spawn.w)
            DoScreenFadeIn(500)

            -- Spawn saved furniture
            TriggerEvent('qb-housing:client:loadFurniture', furnitureData)

            notify(('Welcome to %s'):format(cfg.label), 'success')
        end, property)
    end, property)
end

-- ─── Exit House ─────────────────────────────────────────────

local function exitHouse()
    if not insideHouse then return end
    local cfg = Config.Properties[insideHouse]

    -- Save furniture, clear props, teleport out
    TriggerEvent('qb-housing:client:saveFurnitureLocally', function(data)
        TriggerServerEvent('qb-housing:server:saveFurniture', insideHouse, data)
    end)

    TriggerEvent('qb-housing:client:clearFurniture')

    DoScreenFadeOut(500)
    Wait(600)
    local ped    = PlayerPedId()
    local enter  = cfg.enter.coords
    SetEntityCoords(ped, enter.x, enter.y, enter.z, false, false, false, false)
    SetEntityHeading(ped, enter.w)
    DoScreenFadeIn(500)

    insideHouse = nil
    shellOffset = nil
    notify('You left the property.', 'inform')
end

-- ─── Buy Menu ───────────────────────────────────────────────

local function openBuyMenu(property)
    local cfg = Config.Properties[property]
    lib.alertDialog({
        header  = ('Purchase %s'):format(cfg.label),
        content = ('Price: **$%s**\nShell size: **%s**\n\nAre you sure you want to buy this property?')
                    :format(QBCore.Shared.SeparateInt(cfg.price), cfg.shell),
        centered = true,
        cancel   = true,
    }):next(function(result)
        if result == 'confirm' then
            QBCore.Functions.TriggerCallback('qb-housing:server:buyHouse', function(success, msg)
                notify(msg, success and 'success' or 'error')
            end, property)
        end
    end)
end

-- ─── Sell Menu ──────────────────────────────────────────────

local function openSellMenu(property)
    local cfg    = Config.Properties[property]
    local refund = math.floor(cfg.price * 0.5)
    lib.alertDialog({
        header  = ('Sell %s'):format(cfg.label),
        content = ('You will receive **$%s** (50 %% of purchase price).\n\nAll furniture will be lost!'):format(
                    QBCore.Shared.SeparateInt(refund)),
        centered = true,
        cancel   = true,
    }):next(function(result)
        if result == 'confirm' then
            QBCore.Functions.TriggerCallback('qb-housing:server:sellHouse', function(success, msg)
                notify(msg, success and 'success' or 'error')
            end, property)
        end
    end)
end

-- ─── Keys Menu ──────────────────────────────────────────────

local function openKeysMenu(property)
    QBCore.Functions.TriggerCallback('qb-housing:server:getKeys', function(keys)
        local options = {
            {
                title    = 'Give Key to Nearby Player',
                icon     = 'key',
                onSelect = function()
                    local players = QBCore.Functions.GetPlayersFromCoords(GetEntityCoords(PlayerPedId()), 5.0)
                    if #players == 0 then
                        return notify('No players nearby.', 'error')
                    end
                    local choices = {}
                    for _, pid in ipairs(players) do
                        if pid ~= PlayerId() then
                            choices[#choices + 1] = {
                                title = GetPlayerName(pid),
                                value = GetPlayerServerId(pid),
                            }
                        end
                    end
                    if #choices == 0 then return notify('No other players nearby.', 'error') end
                    local picked = lib.inputDialog('Give Key', {
                        { type = 'select', label = 'Select Player', options = choices },
                    })
                    if picked and picked[1] then
                        TriggerServerEvent('qb-housing:server:giveKey', property, tonumber(picked[1]))
                    end
                end,
            },
        }

        if #keys > 0 then
            options[#options + 1] = {
                title    = 'Remove a Key',
                icon     = 'ban',
                onSelect = function()
                    local keyChoices = {}
                    for _, cid in ipairs(keys) do
                        keyChoices[#keyChoices + 1] = { title = cid, value = cid }
                    end
                    local picked = lib.inputDialog('Remove Key', {
                        { type = 'select', label = 'Select CitizenID', options = keyChoices },
                    })
                    if picked and picked[1] then
                        TriggerServerEvent('qb-housing:server:removeKey', property, picked[1])
                    end
                end,
            }
        end

        lib.registerContext({ id = 'housing_keys', title = 'Key Management', options = options })
        lib.showContext('housing_keys')
    end, property)
end

-- ─── Outside Property Interaction ───────────────────────────

local function buildOutsideMenu(property, isOwned, isOwnedByMe)
    local cfg     = Config.Properties[property]
    local options = {}

    if isOwned and (isOwnedByMe or true) then
        -- Anyone with access can enter
        options[#options + 1] = {
            title    = 'Enter Property',
            icon     = 'door-open',
            onSelect = function() enterHouse(property) end,
        }
    end

    if not isOwned then
        options[#options + 1] = {
            title    = ('Buy — $%s'):format(QBCore.Shared.SeparateInt(cfg.price)),
            icon     = 'house',
            onSelect = function() openBuyMenu(property) end,
        }
    end

    if isOwnedByMe then
        options[#options + 1] = {
            title    = 'Manage Keys',
            icon     = 'key',
            onSelect = function() openKeysMenu(property) end,
        }
        options[#options + 1] = {
            title    = 'Sell Property',
            icon     = 'sign-hanging',
            onSelect = function() openSellMenu(property) end,
        }
    end

    if #options == 0 then
        return notify('This property is privately owned.', 'error')
    end

    lib.registerContext({ id = 'housing_outside', title = cfg.label, options = options })
    lib.showContext('housing_outside')
end

-- ─── Inside Property Interaction ────────────────────────────

local function buildInsideMenu()
    local options = {
        {
            title    = 'Exit Property',
            icon     = 'door-closed',
            onSelect = exitHouse,
        },
        {
            title    = 'Manage Furniture',
            icon     = 'couch',
            onSelect = function() TriggerEvent('qb-housing:client:openFurnitureMenu') end,
        },
        {
            title    = 'Manage Keys',
            icon     = 'key',
            onSelect = function() openKeysMenu(insideHouse) end,
        },
    }
    lib.registerContext({ id = 'housing_inside', title = 'My Property', options = options })
    lib.showContext('housing_inside')
end

-- ─── Main Loop — Zone Detection ─────────────────────────────

CreateThread(function()
    while true do
        local sleep = 1000
        local ped   = PlayerPedId()
        local pos   = GetEntityCoords(ped)

        -- Inside check — show exit blip UI
        if insideHouse then
            sleep = 500
            -- Check for exit zone (small box near spawn origin)
            local spawnCoords = getShellSpawn(insideHouse)
            local spawnVec    = vector3(spawnCoords.x, spawnCoords.y, spawnCoords.z)
            if #(pos - spawnVec) < 3.0 then
                lib.showTextUI('[E] Property Menu', { position = 'left-center', icon = 'house' })
                if IsControlJustReleased(0, 38) then -- E key
                    lib.hideTextUI()
                    buildInsideMenu()
                end
            else
                lib.hideTextUI()
            end
        else
            -- Outside — scan properties
            local nearest = nil
            local nearDist = Config.DrawDistance

            for key, cfg in pairs(Config.Properties) do
                local marker = cfg.enter.marker
                local dist   = #(pos - marker)
                if dist < nearDist then
                    nearDist = dist
                    nearest  = key
                end
            end

            if nearest then
                sleep = 0
                local cfg = Config.Properties[nearest]
                DrawMarker(1,
                    cfg.enter.marker.x, cfg.enter.marker.y, cfg.enter.marker.z,
                    0, 0, 0, 0, 0, 0,
                    0.5, 0.5, 0.5,
                    100, 200, 255, 180,
                    false, true, 2, false, nil, nil, false
                )

                if nearDist < Config.EnterDistance then
                    lib.showTextUI('[E] Interact with Property', { position = 'left-center', icon = 'house' })
                    if IsControlJustReleased(0, 38) then
                        lib.hideTextUI()
                        QBCore.Functions.TriggerCallback('qb-housing:server:getMyHouses', function(myHouses)
                            local isOwnedByMe = false
                            for _, row in ipairs(myHouses) do
                                if row.property == nearest then isOwnedByMe = true break end
                            end
                            QBCore.Functions.TriggerCallback('qb-housing:server:hasAccess', function(hasAccess)
                                buildOutsideMenu(nearest, hasAccess or isOwnedByMe, isOwnedByMe)
                            end, nearest)
                        end)
                    end
                else
                    lib.hideTextUI()
                end
            else
                lib.hideTextUI()
            end
        end

        Wait(sleep)
    end
end)

-- ─── Cleanup on resource stop ───────────────────────────────
AddEventHandler('onResourceStop', function(res)
    if res == GetCurrentResourceName() then
        lib.hideTextUI()
        if insideHouse then
            TriggerEvent('qb-housing:client:clearFurniture')
        end
    end
end)
