-- ============================================================
--  qb-housing · client/furniture.lua
-- ============================================================
local QBCore        = exports['qb-core']:GetCoreObject()
local placedProps   = {}   -- { handle, model, offsetX, offsetY, offsetZ, heading }
local previewProp   = nil
local isPlacing     = false

-- ─── Helpers ────────────────────────────────────────────────

local function notify(msg, ntype)
    lib.notify({ title = 'Furniture', description = msg, type = ntype or 'inform' })
end

local function loadModel(model)
    local hash = GetHashKey(model)
    if not IsModelValid(hash) then return nil end
    RequestModel(hash)
    local t = 0
    while not HasModelLoaded(hash) do
        Wait(50)
        t = t + 50
        if t > 5000 then return nil end
    end
    return hash
end

-- ─── Spawn a furniture prop (permanent, no physics) ─────────

local function spawnProp(model, x, y, z, heading)
    local hash = loadModel(model)
    if not hash then return nil end
    local obj = CreateObjectNoOffset(hash, x, y, z, false, false, false)
    SetEntityHeading(obj, heading)
    FreezeEntityPosition(obj, true)
    SetEntityCollision(obj, true, true)
    SetModelAsNoLongerNeeded(hash)
    return obj
end

-- ─── Load saved furniture into the world ────────────────────

AddEventHandler('qb-housing:client:loadFurniture', function(furnitureData)
    -- Clear any existing props first
    TriggerEvent('qb-housing:client:clearFurniture')
    for _, f in ipairs(furnitureData) do
        local handle = spawnProp(f.model, f.x, f.y, f.z, f.heading)
        if handle then
            placedProps[#placedProps + 1] = {
                handle  = handle,
                model   = f.model,
                x = f.x, y = f.y, z = f.z,
                heading = f.heading,
            }
        end
    end
end)

-- ─── Clear all furniture ────────────────────────────────────

AddEventHandler('qb-housing:client:clearFurniture', function()
    for _, p in ipairs(placedProps) do
        if DoesEntityExist(p.handle) then
            DeleteObject(p.handle)
        end
    end
    placedProps = {}
end)

-- ─── Collect current furniture state for saving ─────────────

AddEventHandler('qb-housing:client:saveFurnitureLocally', function(cb)
    local data = {}
    for _, p in ipairs(placedProps) do
        data[#data + 1] = {
            model   = p.model,
            x       = p.x,
            y       = p.y,
            z       = p.z,
            heading = p.heading,
        }
    end
    if cb then cb(data) end
end)

-- ─── Placement Mode ─────────────────────────────────────────

local function cancelPlacement()
    isPlacing = false
    if previewProp and DoesEntityExist(previewProp) then
        DeleteObject(previewProp)
    end
    previewProp = nil
    lib.hideTextUI()
end

local function startPlacement(item)
    isPlacing = true
    local hash = loadModel(item.model)
    if not hash then
        notify('Failed to load model: ' .. item.model, 'error')
        isPlacing = false
        return
    end

    -- Create a semi-transparent preview prop
    previewProp = CreateObjectNoOffset(hash, 0, 0, 0, false, false, false)
    SetEntityAlpha(previewProp, 150, false)
    FreezeEntityPosition(previewProp, true)
    SetEntityCollision(previewProp, false, false)

    lib.showTextUI(
        '[LMB] Place  [R] Rotate  [Z/X] Height  [BACKSPACE] Cancel',
        { position = 'left-center', icon = 'couch' }
    )

    local rotY    = 0.0
    local heightAdj = 0.0

    CreateThread(function()
        while isPlacing do
            Wait(0)
            local ped    = PlayerPedId()
            local cam    = GetGameplayCamCoord()
            local fwd    = GetEntityForwardVector(GetGameplayCam())
            -- Raycast from camera forward 5 m
            local target = vector3(cam.x + fwd.x * 5, cam.y + fwd.y * 5, cam.z + fwd.z * 5)
            local ray    = StartShapeTestRay(cam.x, cam.y, cam.z, target.x, target.y, target.z, -1, previewProp, 0)
            local _, hit, hitCoords, _, _ = GetShapeTestResult(ray)

            local px = hitCoords.x ~= 0.0 and hitCoords.x or target.x
            local py = hitCoords.y ~= 0.0 and hitCoords.y or target.y
            local pz = (hitCoords.z ~= 0.0 and hitCoords.z or target.z) + heightAdj

            SetEntityCoordsNoOffset(previewProp, px, py, pz, false, false, false)
            SetEntityHeading(previewProp, rotY)

            -- Rotate
            if IsControlPressed(0, 71) then -- R
                rotY = (rotY + 2.0) % 360.0
                Wait(16)
            end
            -- Height up / down
            if IsControlPressed(0, 173) then -- Z
                heightAdj = heightAdj + 0.02
                Wait(16)
            end
            if IsControlPressed(0, 174) then -- X
                heightAdj = heightAdj - 0.02
                Wait(16)
            end
            -- Cancel
            if IsControlJustReleased(0, 177) then -- Backspace
                cancelPlacement()
                return
            end
            -- Place
            if IsControlJustReleased(0, 24) then -- LMB
                -- Finalise
                SetEntityAlpha(previewProp, 255, false)
                SetEntityCollision(previewProp, true, true)
                FreezeEntityPosition(previewProp, true)

                placedProps[#placedProps + 1] = {
                    handle  = previewProp,
                    model   = item.model,
                    x = px, y = py, z = pz,
                    heading = rotY,
                }
                previewProp = nil
                isPlacing   = false
                lib.hideTextUI()
                notify(item.label .. ' placed!', 'success')
                return
            end
        end
    end)
end

-- ─── Furniture Menu ─────────────────────────────────────────

AddEventHandler('qb-housing:client:openFurnitureMenu', function()
    if isPlacing then return notify('Already in placement mode.', 'error') end

    local options = {}

    -- Catalogue
    for _, item in ipairs(Config.Furniture) do
        local it = item  -- capture
        options[#options + 1] = {
            title    = it.label,
            description = ('$%s'):format(QBCore.Shared.SeparateInt(it.price)),
            icon     = 'box',
            onSelect = function()
                lib.hideTextUI()
                startPlacement(it)
            end,
        }
    end

    -- Remove last placed prop
    options[#options + 1] = {
        title    = 'Remove Last Placed',
        icon     = 'trash',
        onSelect = function()
            if #placedProps == 0 then
                return notify('No furniture to remove.', 'error')
            end
            local last = table.remove(placedProps)
            if DoesEntityExist(last.handle) then
                DeleteObject(last.handle)
            end
            notify('Last item removed.', 'success')
        end,
    }

    -- Save
    options[#options + 1] = {
        title    = 'Save Furniture',
        icon     = 'floppy-disk',
        onSelect = function()
            TriggerEvent('qb-housing:client:saveFurnitureLocally', function(data)
                -- Get current house from main script
                TriggerEvent('qb-housing:client:getCurrentHouse', function(property)
                    if not property then return notify('Not inside a property.', 'error') end
                    TriggerServerEvent('qb-housing:server:saveFurniture', property, data)
                    notify('Furniture saved!', 'success')
                end)
            end)
        end,
    }

    lib.registerContext({ id = 'housing_furniture', title = 'Furniture', options = options })
    lib.showContext('housing_furniture')
end)

-- ─── Expose current house to furniture save ─────────────────
-- We listen for the event from the furniture save handler above.
-- Because Lua shares a single runtime per resource, we could also
-- just read insideHouse directly — but using an event keeps files decoupled.

AddEventHandler('qb-housing:client:getCurrentHouse', function(cb)
    -- insideHouse is declared in client/main.lua — shared in the same runtime
    cb(insideHouse)
end)
