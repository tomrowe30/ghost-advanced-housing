-- ============================================================
--  qb-housing · server/main.lua
-- ============================================================
local QBCore = exports['qb-core']:GetCoreObject()

-- ─── Helpers ────────────────────────────────────────────────

local function getHouseRow(property)
    return MySQL.single.await('SELECT * FROM player_houses WHERE property = ?', { property })
end

local function getCitizenId(src)
    local player = QBCore.Functions.GetPlayer(src)
    return player and player.PlayerData.citizenid or nil
end

-- ─── Buy House ──────────────────────────────────────────────

QBCore.Functions.CreateCallback('qb-housing:server:buyHouse', function(source, cb, property)
    local cfg  = Config.Properties[property]
    if not cfg then return cb(false, 'Unknown property.') end

    local row = getHouseRow(property)
    if row then return cb(false, 'This property is already owned.') end

    local player = QBCore.Functions.GetPlayer(source)
    if not player then return cb(false, 'Player not found.') end

    if player.PlayerData.money.bank < cfg.price then
        return cb(false, 'Insufficient funds.')
    end

    player.Functions.RemoveMoney('bank', cfg.price, 'house-purchase')

    MySQL.insert.await(
        'INSERT INTO player_houses (property, owner, furniture, keys) VALUES (?, ?, ?, ?)',
        { property, player.PlayerData.citizenid, '[]', '[]' }
    )

    cb(true, ('You purchased %s for $%s!'):format(cfg.label, QBCore.Shared.SeparateInt(cfg.price)))
    TriggerClientEvent('QBCore:Notify', source, ('Welcome home! You now own %s.'):format(cfg.label), 'success')
end)

-- ─── Sell House ─────────────────────────────────────────────

QBCore.Functions.CreateCallback('qb-housing:server:sellHouse', function(source, cb, property)
    local cid = getCitizenId(source)
    if not cid then return cb(false) end

    local row = getHouseRow(property)
    if not row or row.owner ~= cid then
        return cb(false, 'You do not own this property.')
    end

    local cfg      = Config.Properties[property]
    local refund   = math.floor(cfg.price * 0.5)   -- 50 % sell-back
    local player   = QBCore.Functions.GetPlayer(source)

    player.Functions.AddMoney('bank', refund, 'house-sale')
    MySQL.query.await('DELETE FROM player_houses WHERE property = ?', { property })

    cb(true, ('Sold for $%s (50 %% refund).'):format(QBCore.Shared.SeparateInt(refund)))
end)

-- ─── Get Player Houses ──────────────────────────────────────

QBCore.Functions.CreateCallback('qb-housing:server:getMyHouses', function(source, cb)
    local cid = getCitizenId(source)
    if not cid then return cb({}) end

    local rows = MySQL.query.await(
        'SELECT property FROM player_houses WHERE owner = ?', { cid }
    )
    cb(rows or {})
end)

-- ─── Check Access (owner OR key holder) ─────────────────────

QBCore.Functions.CreateCallback('qb-housing:server:hasAccess', function(source, cb, property)
    local cid = getCitizenId(source)
    if not cid then return cb(false) end

    local row = getHouseRow(property)
    if not row then return cb(false) end
    if row.owner == cid then return cb(true) end

    local keys = json.decode(row.keys) or {}
    for _, k in ipairs(keys) do
        if k == cid then return cb(true) end
    end
    cb(false)
end)

-- ─── Give Key ───────────────────────────────────────────────

RegisterNetEvent('qb-housing:server:giveKey', function(property, targetSrc)
    local src    = source
    local cid    = getCitizenId(src)
    local row    = getHouseRow(property)

    if not row or row.owner ~= cid then
        return TriggerClientEvent('QBCore:Notify', src, 'You do not own this property.', 'error')
    end

    local keys = json.decode(row.keys) or {}
    if #keys >= Config.MaxKeysPerHouse then
        return TriggerClientEvent('QBCore:Notify', src, 'Key limit reached for this property.', 'error')
    end

    local targetPlayer = QBCore.Functions.GetPlayer(targetSrc)
    if not targetPlayer then
        return TriggerClientEvent('QBCore:Notify', src, 'Target player not found.', 'error')
    end

    local targetCid = targetPlayer.PlayerData.citizenid
    for _, k in ipairs(keys) do
        if k == targetCid then
            return TriggerClientEvent('QBCore:Notify', src, 'That player already has a key.', 'error')
        end
    end

    keys[#keys + 1] = targetCid
    MySQL.update.await('UPDATE player_houses SET keys = ? WHERE property = ?', { json.encode(keys), property })

    local cfg = Config.Properties[property]
    TriggerClientEvent('QBCore:Notify', src, ('Key given to %s.'):format(GetPlayerName(targetSrc)), 'success')
    TriggerClientEvent('QBCore:Notify', targetSrc, ('You received a key to %s.'):format(cfg.label), 'success')
end)

-- ─── Remove Key ─────────────────────────────────────────────

RegisterNetEvent('qb-housing:server:removeKey', function(property, targetCid)
    local src  = source
    local cid  = getCitizenId(src)
    local row  = getHouseRow(property)

    if not row or row.owner ~= cid then
        return TriggerClientEvent('QBCore:Notify', src, 'You do not own this property.', 'error')
    end

    local keys    = json.decode(row.keys) or {}
    local newKeys = {}
    for _, k in ipairs(keys) do
        if k ~= targetCid then newKeys[#newKeys + 1] = k end
    end

    MySQL.update.await('UPDATE player_houses SET keys = ? WHERE property = ?', { json.encode(newKeys), property })
    TriggerClientEvent('QBCore:Notify', src, 'Key removed.', 'success')
end)

-- ─── Get Keys List ──────────────────────────────────────────

QBCore.Functions.CreateCallback('qb-housing:server:getKeys', function(source, cb, property)
    local cid = getCitizenId(source)
    local row = getHouseRow(property)
    if not row or row.owner ~= cid then return cb({}) end
    cb(json.decode(row.keys) or {})
end)

-- ─── Save / Load Furniture ──────────────────────────────────

RegisterNetEvent('qb-housing:server:saveFurniture', function(property, furnitureData)
    local src = source
    local cid = getCitizenId(src)
    local row = getHouseRow(property)
    if not row or row.owner ~= cid then return end

    MySQL.update.await(
        'UPDATE player_houses SET furniture = ? WHERE property = ?',
        { json.encode(furnitureData), property }
    )
end)

QBCore.Functions.CreateCallback('qb-housing:server:getFurniture', function(source, cb, property)
    local row = getHouseRow(property)
    if not row then return cb({}) end
    cb(json.decode(row.furniture) or {})
end)
