-------------------------------------------------------------------------------
-- Pont serveur / Server bridge : ESX · QBCore · Qbox · standalone
-------------------------------------------------------------------------------
Bridge = {}

local FW = DetectFramework()
local ESX, QBCore
Bridge.Framework = FW

if FW == 'esx' then
    ESX = exports['es_extended']:getSharedObject()
elseif FW == 'qb' or FW == 'qbx' then
    local ok, core = pcall(function() return exports['qb-core']:GetCoreObject() end)
    if ok then QBCore = core end
end

local function inv() return DetectInventory() end

local function qbPlayer(src)
    if FW == 'qbx' then
        local ok, p = pcall(function() return exports.qbx_core:GetPlayer(src) end)
        if ok and p then return p end
    end
    return QBCore and QBCore.Functions.GetPlayer(src) or nil
end

local function xPlayer(src) return ESX and ESX.GetPlayerFromId(src) or nil end

-------------------------------------------------------------------------------
-- Permissions
-------------------------------------------------------------------------------
-------------------------------------------------------------------------------
-- Rangs / permissions (cache 5 s par joueur)
-------------------------------------------------------------------------------
local rankCache = {}
AddEventHandler('playerDropped', function() rankCache[source] = nil end)

local function computeRank(src)
    local best, bestName = 0, 'user'
    local function consider(name)
        local lvl = Config.Ranks[name]
        if lvl and lvl > best then best, bestName = lvl, name end
    end
    if IsPlayerAceAllowed(src, 'noname_dev.use') and (Config.AceRank or 100) > best then
        best, bestName = Config.AceRank or 100, 'ace'
    end
    if ESX then
        local x = xPlayer(src)
        if x then consider(x.getGroup()) end
    elseif QBCore and QBCore.Functions.HasPermission then
        for name in pairs(Config.Ranks) do
            local ok, has = pcall(QBCore.Functions.HasPermission, src, name)
            if ok and has then consider(name) end
        end
    end
    for name in pairs(Config.Ranks) do
        if IsPlayerAceAllowed(src, 'group.' .. name) then consider(name) end
    end
    return best, bestName
end

-- Niveau et nom du rang d'un joueur / player's rank level and name
function Bridge.GetRank(src)
    if src == 0 then return 1000, 'console' end
    local c = rankCache[src]
    if c and c.t > GetGameTimer() then return c.lvl, c.name end
    local lvl, name = computeRank(src)
    rankCache[src] = { lvl = lvl, name = name, t = GetGameTimer() + 5000 }
    return lvl, name
end

local function levelOf(v)
    if type(v) == 'number' then return v end
    if type(v) == 'string' then return Config.Ranks[v] or Config.MinRank end
    return Config.MinRank
end

function Bridge.IsStaff(src)
    return (Bridge.GetRank(src)) >= (Config.MinRank or 80)
end

-- Droit d'utiliser une action serveur précise / right to use one server action
function Bridge.CanUse(src, action)
    local lvl = Bridge.GetRank(src)
    local need = math.max(Config.MinRank or 80, levelOf((Config.Permissions or {})[action]))
    return lvl >= need
end

function Bridge.GetGroup(src)
    if ESX then
        local x = xPlayer(src)
        if x then return x.getGroup() end
    end
    local _, name = Bridge.GetRank(src)
    return name
end

-------------------------------------------------------------------------------
-- Identité
-------------------------------------------------------------------------------
function Bridge.GetName(src)
    if ESX then
        local x = xPlayer(src)
        local ok, name = pcall(function() return x.getName() end)
        if ok and name and name ~= '' then return name end
    elseif QBCore or FW == 'qbx' then
        local p = qbPlayer(src)
        local c = p and p.PlayerData.charinfo
        if c and c.firstname then return ('%s %s'):format(c.firstname, c.lastname or '') end
    end
    return GetPlayerName(src) or '?'
end

function Bridge.GetCharId(src)
    if ESX then local x = xPlayer(src) return x and x.identifier end
    local p = qbPlayer(src)
    return p and p.PlayerData.citizenid
end

function Bridge.GetIdentifiers(src)
    local out = { char = Bridge.GetCharId(src) }
    for _, id in ipairs(GetPlayerIdentifiers(src)) do
        local kind, value = id:match('^(%w+):(.+)$')
        if kind and (kind == 'license' or kind == 'discord' or kind == 'steam' or kind == 'fivem') then out[kind] = id end
    end
    return out
end

-------------------------------------------------------------------------------
-- Job
-------------------------------------------------------------------------------
function Bridge.GetJob(src)
    if ESX then
        local x = xPlayer(src)
        if x and x.job then
            return { name = x.job.name, label = x.job.label, grade = tonumber(x.job.grade) or 0, gradeLabel = x.job.grade_label }
        end
    elseif QBCore or FW == 'qbx' then
        local p = qbPlayer(src)
        local j = p and p.PlayerData.job
        if j then
            local g = type(j.grade) == 'table' and (j.grade.level or j.grade.grade) or j.grade
            local gl = type(j.grade) == 'table' and j.grade.name or nil
            return { name = j.name, label = j.label, grade = tonumber(g) or 0, gradeLabel = gl, onduty = j.onduty }
        end
    end
end

function Bridge.SetJob(src, name, grade)
    grade = tonumber(grade) or 0
    if ESX then
        local x = xPlayer(src)
        if not x then return false end
        if ESX.DoesJobExist and not ESX.DoesJobExist(name, grade) then return false end
        x.setJob(name, grade)
        return true
    elseif FW == 'qbx' then
        local ok = pcall(function() exports.qbx_core:SetJob(src, name, grade) end)
        if ok then return true end
    end
    local p = qbPlayer(src)
    if p then
        local ok, res = pcall(p.Functions.SetJob, name, grade)
        return ok and res ~= false
    end
    return false
end

function Bridge.ToggleDuty(src)
    local p = (QBCore or FW == 'qbx') and qbPlayer(src)
    if not p then return nil end
    local on = not p.PlayerData.job.onduty
    p.Functions.SetJobDuty(on)
    TriggerClientEvent('QBCore:Client:SetDuty', src, on)
    return on
end

function Bridge.GetJobs()
    local raw
    if ESX then
        local ok, jobs = pcall(ESX.GetJobs)
        if ok then raw = jobs end
    elseif FW == 'qbx' then
        local ok, jobs = pcall(function() return exports.qbx_core:GetJobs() end)
        if ok then raw = jobs end
    end
    if not raw and QBCore then raw = QBCore.Shared and QBCore.Shared.Jobs end

    local list = {}
    if type(raw) ~= 'table' then return list end
    for name, job in pairs(raw) do
        local grades = {}
        if type(job.grades) == 'table' then
            for key, g in pairs(job.grades) do
                grades[#grades + 1] = {
                    grade = tonumber(g.grade) or tonumber(key) or 0,
                    label = g.label or g.name or tostring(key)
                }
            end
            table.sort(grades, function(a, b) return a.grade < b.grade end)
        end
        if #grades == 0 then grades[1] = { grade = 0, label = '0' } end
        list[#list + 1] = { name = name, label = job.label or name, grades = grades }
    end
    table.sort(list, function(a, b) return tostring(a.label):lower() < tostring(b.label):lower() end)
    return list
end

-------------------------------------------------------------------------------
-- Argent / money ('cash' | 'bank')
-------------------------------------------------------------------------------
function Bridge.GetMoney(src)
    if ESX then
        local x = xPlayer(src)
        if not x then return 0, 0 end
        local cash = x.getAccount('money')
        local bank = x.getAccount('bank')
        return cash and cash.money or 0, bank and bank.money or 0
    end
    local p = qbPlayer(src)
    if p then return p.PlayerData.money.cash or 0, p.PlayerData.money.bank or 0 end
    return 0, 0
end

-- mode : 'add' | 'remove' | 'set'
function Bridge.Money(src, mode, account, amount)
    amount = math.floor(tonumber(amount) or 0)
    if amount < 0 or (amount == 0 and mode ~= 'set') then return false end
    if ESX then
        local x = xPlayer(src)
        if not x then return false end
        local acc = account == 'cash' and 'money' or 'bank'
        if mode == 'add' then x.addAccountMoney(acc, amount)
        elseif mode == 'remove' then x.removeAccountMoney(acc, amount)
        else x.setAccountMoney(acc, amount) end
        return true
    end
    local p = qbPlayer(src)
    if not p then return false end
    if mode == 'add' then return p.Functions.AddMoney(account, amount, 'noname_dev') ~= false
    elseif mode == 'remove' then return p.Functions.RemoveMoney(account, amount, 'noname_dev') ~= false
    else return p.Functions.SetMoney(account, amount, 'noname_dev') ~= false end
end

-------------------------------------------------------------------------------
-- Items
-------------------------------------------------------------------------------
local function rawItems()
    if inv() == 'ox' then
        local ok, items = pcall(function() return exports.ox_inventory:Items() end)
        if ok and items then return items end
    end
    if ESX then
        local ok, items = pcall(function() return ESX.Items or (ESX.GetItems and ESX.GetItems()) end)
        if ok and items then return items end
    end
    if QBCore then return QBCore.Shared and QBCore.Shared.Items end
end

function Bridge.AddItem(src, item, count)
    count = math.max(1, math.floor(tonumber(count) or 1))
    local i = inv()
    if i == 'ox' then
        local ok, res = pcall(function() return exports.ox_inventory:AddItem(src, item, count) end)
        return ok and res and true or false
    elseif i == 'qs' then
        local ok, res = pcall(function() return exports['qs-inventory']:AddItem(src, item, count) end)
        return ok and res ~= false
    end
    if ESX then
        local x = xPlayer(src)
        if not x then return false end
        if ESX.GetItemLabel and not ESX.GetItemLabel(item) then return false end
        x.addInventoryItem(item, count)
        return true
    end
    local p = qbPlayer(src)
    if p then
        local ok, res = pcall(p.Functions.AddItem, item, count)
        if ok and res and QBCore and QBCore.Shared.Items[item] then
            TriggerClientEvent('inventory:client:ItemBox', src, QBCore.Shared.Items[item], 'add', count)
        end
        return ok and res and true or false
    end
    return false
end

function Bridge.SearchItems(query)
    query = (query or ''):lower()
    local out, raw = {}, rawItems()
    if type(raw) ~= 'table' then return out end
    for name, it in pairs(raw) do
        local label = (type(it) == 'table' and it.label) or name
        if query == '' or tostring(name):lower():find(query, 1, true) or tostring(label):lower():find(query, 1, true) then
            out[#out + 1] = { name = name, label = label }
        end
    end
    table.sort(out, function(a, b) return tostring(a.label):lower() < tostring(b.label):lower() end)
    while #out > 120 do table.remove(out) end
    return out
end

function Bridge.ClearInventory(src)
    local i = inv()
    if i == 'ox' then
        return pcall(function() exports.ox_inventory:ClearInventory(src) end)
    elseif i == 'qs' then
        return pcall(function() exports['qs-inventory']:ClearInventory(src) end)
    end
    if ESX then
        local x = xPlayer(src)
        if not x then return false end
        for _, it in ipairs(x.getInventory() or {}) do
            if (it.count or 0) > 0 then x.removeInventoryItem(it.name, it.count) end
        end
        for _, w in ipairs(x.getLoadout() or {}) do x.removeWeapon(w.name) end
        return true
    end
    local p = qbPlayer(src)
    if p then
        if p.Functions.ClearInventory then p.Functions.ClearInventory() return true end
        if GetResourceState('qb-inventory') == 'started' then
            return pcall(function() exports['qb-inventory']:ClearInventory(src) end)
        end
    end
    return false
end

-- Ouvre l'inventaire d'un joueur pour le staff
function Bridge.OpenInventory(src, target)
    local i = inv()
    if i == 'ox' then
        return pcall(function() exports.ox_inventory:forceOpenInventory(src, 'player', target) end)
    elseif i == 'qs' then
        TriggerClientEvent('qs-inventory:client:openPlayerInventory', src, target)
        return true
    end
    if GetResourceState('qb-inventory') == 'started' then
        local ok = pcall(function() exports['qb-inventory']:OpenInventoryById(src, target) end)
        if ok then return true end
        TriggerClientEvent('inventory:client:OpenInventory', src, 'otherplayer', target)
        return true
    end
    return false
end

-------------------------------------------------------------------------------
-- Armes : dans l'inventaire (ox / qs / QB items) ou loadout ESX
-------------------------------------------------------------------------------
function Bridge.GetWeapons()
    local out = {}
    local i = inv()
    if i == 'ox' then
        local ok, items = pcall(function() return exports.ox_inventory:Items() end)
        if ok and items then
            for name, it in pairs(items) do
                if it.weapon then out[#out + 1] = { name = name, label = it.label or name, ammo = it.ammoname } end
            end
        end
    elseif QBCore and QBCore.Shared.Weapons then
        for _, w in pairs(QBCore.Shared.Weapons) do
            if w.name then out[#out + 1] = { name = w.name, label = w.label or w.name, ammo = w.ammotype } end
        end
    elseif ESX and ESX.GetWeaponList then
        for _, w in ipairs(ESX.GetWeaponList()) do
            out[#out + 1] = { name = w.name, label = w.label or w.name }
        end
    end
    if #out == 0 then
        for _, w in ipairs(Config.Weapons) do out[#out + 1] = { name = w, label = w:gsub('WEAPON_', ''):lower() } end
    end
    table.sort(out, function(a, b) return tostring(a.label):lower() < tostring(b.label):lower() end)
    return out
end

-- Retourne true, 'inventory' | 'loadout' | 'native'
function Bridge.GiveWeapon(src, weapon, ammo)
    ammo = math.max(0, math.floor(tonumber(ammo) or 0))
    local i = inv()
    if i == 'ox' then
        local name = weapon:upper()
        local ok, res = pcall(function() return exports.ox_inventory:AddItem(src, name, 1) end)
        if not ok or not res then return false end
        if ammo > 0 then
            local okd, data = pcall(function() return exports.ox_inventory:Items(name) end)
            if okd and data and data.ammoname then
                pcall(function() exports.ox_inventory:AddItem(src, data.ammoname, ammo) end)
            end
        end
        return true, 'inventory'
    elseif i == 'qs' then
        local ok, res = pcall(function() return exports['qs-inventory']:AddItem(src, weapon:lower(), 1) end)
        return ok and res ~= false, 'inventory'
    end
    if QBCore or FW == 'qbx' then
        local p = qbPlayer(src)
        if not p then return false end
        local name = weapon:lower()
        local ok, res = pcall(p.Functions.AddItem, name, 1, false, { ammo = ammo, quality = 100 })
        if ok and res and QBCore and QBCore.Shared.Items[name] then
            TriggerClientEvent('inventory:client:ItemBox', src, QBCore.Shared.Items[name], 'add')
        end
        return ok and res and true or false, 'inventory'
    end
    if ESX then
        local x = xPlayer(src)
        if not x then return false end
        x.addWeapon(weapon:upper(), ammo)
        return true, 'loadout'
    end
    return true, 'native'
end

function Bridge.GiveAmmo(src, weapon, count)
    count = math.max(1, math.floor(tonumber(count) or 0))
    if inv() == 'ox' then
        local ok, data = pcall(function() return exports.ox_inventory:Items(weapon:upper()) end)
        if ok and data and data.ammoname then
            local ok2, res = pcall(function() return exports.ox_inventory:AddItem(src, data.ammoname, count) end)
            return ok2 and res and true or false, data.ammoname
        end
        return false
    end
    if ESX then
        local x = xPlayer(src)
        if x then x.addWeaponAmmo(weapon:upper(), count) return true end
    end
    return false
end

function Bridge.RemoveWeapons(src)
    local i = inv()
    if i == 'ox' then
        local ok, items = pcall(function() return exports.ox_inventory:GetInventoryItems(src) end)
        if ok and items then
            for _, it in pairs(items) do
                if it.name and it.name:upper():find('^WEAPON_') then
                    exports.ox_inventory:RemoveItem(src, it.name, it.count or 1, nil, it.slot)
                end
            end
        end
        return true
    end
    if ESX then
        local x = xPlayer(src)
        if x then for _, w in ipairs(x.getLoadout() or {}) do x.removeWeapon(w.name) end end
        return true
    end
    local p = qbPlayer(src)
    if p then
        for _, it in pairs(p.PlayerData.items or {}) do
            if it and it.name and it.name:lower():find('^weapon_') then p.Functions.RemoveItem(it.name, it.amount or 1, it.slot) end
        end
        return true
    end
    return false
end

-------------------------------------------------------------------------------
-- Santé
-------------------------------------------------------------------------------
function Bridge.Revive(src)
    if IsResourceRunning('noname_ambulance') or IsResourceRunning('esx_ambulancejob') then
        TriggerClientEvent('esx_ambulancejob:revive', src)
    elseif IsResourceRunning('qb-ambulancejob') or IsResourceRunning('qbx_medical') then
        TriggerClientEvent('hospital:client:Revive', src)
    else
        TriggerClientEvent('noname_dev:selfRevive', src)
    end
end

function Bridge.FillNeeds(src)
    if ESX then
        TriggerClientEvent('esx_status:set', src, 'hunger', 1000000)
        TriggerClientEvent('esx_status:set', src, 'thirst', 1000000)
    end
    local p = qbPlayer(src)
    if p then
        p.Functions.SetMetaData('hunger', 100)
        p.Functions.SetMetaData('thirst', 100)
        p.Functions.SetMetaData('stress', 0)
        TriggerClientEvent('hud:client:UpdateNeeds', src, 100, 100)
    end
end
