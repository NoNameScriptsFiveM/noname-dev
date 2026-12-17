-------------------------------------------------------------------------------
-- noname_dev · serveur
-------------------------------------------------------------------------------
local RES = GetCurrentResourceName()
local Handlers = {}
local Logs = {}

local critical = {}
for _, r in ipairs(Config.CriticalResources) do critical[r] = true end

-------------------------------------------------------------------------------
-- Logs Discord (désactivés si aucun webhook) : regroupés, 10 par envoi
-------------------------------------------------------------------------------
local webhook = GetConvar('noname_dev_webhook', '')
if webhook == '' then webhook = (Config.Discord and Config.Discord.webhook) or '' end
local discordQueue = {}

local function discordId(src)
    for _, id in ipairs(GetPlayerIdentifiers(src) or {}) do
        if id:sub(1, 8) == 'discord:' then return id:sub(9) end
    end
end

local function queueDiscord(src, text)
    if webhook == '' then return end
    local name = GetPlayerName(src) or 'console'
    local did = src ~= 0 and discordId(src) or nil
    discordQueue[#discordQueue + 1] = {
        description = text .. (did and ('\n<@' .. did .. '>') or ''),
        color = (Config.Discord and Config.Discord.color) or 3967999,
        author = { name = ('%s [%s]'):format(name, src) },
        footer = { text = (src ~= 0 and GetPlayerIdentifierByType(src, 'license')) or 'console' },
        timestamp = os.date('!%Y-%m-%dT%H:%M:%SZ')
    }
end

CreateThread(function()
    while true do
        Wait(3000)
        if webhook ~= '' and #discordQueue > 0 then
            local batch = {}
            for i = 1, math.min(10, #discordQueue) do batch[i] = table.remove(discordQueue, 1) end
            PerformHttpRequest(webhook, function(code)
                if code ~= 200 and code ~= 204 then print(('^3[noname_dev] webhook Discord : code %s^7'):format(tostring(code))) end
            end, 'POST', json.encode({ username = (Config.Discord and Config.Discord.name) or 'NoName Dev', embeds = batch }),
            { ['Content-Type'] = 'application/json' })
        end
    end
end)

-- Journal staff traduit selon Config.Locale (le serveur ne connaît pas la langue de chaque joueur)
local LOG_EN = {
    ['action refusée (rang trop bas) : %s'] = 'action denied (rank too low): %s',
    ['tentative sans permission : %s'] = 'attempt without permission: %s',
    ['argent %s %s %s -> %s'] = 'money %s %s %s -> %s',
    ['arme %s (%s balles) -> %s'] = 'weapon %s (%s rounds) -> %s',
    ['munitions %s x%s'] = 'ammo %s x%s',
    ['retire les armes -> %s'] = 'removed weapons -> %s',
    ['vide l\'inventaire -> %s'] = 'cleared inventory -> %s',
    ['ouvre l\'inventaire de %s'] = 'opened inventory of %s',
    ['soigne -> %s'] = 'heal -> %s',
    ['annonce : %s'] = 'announcement: %s',
    ['message privé -> %s : %s'] = 'private message -> %s: %s',
    ['nettoyage serveur : %d véhicule(s) vide(s)'] = 'server cleanup: %d empty vehicle(s)',
}
local EN = Config.Locale == 'en'

local function log(src, msg, ...)
    if EN and LOG_EN[msg] then msg = LOG_EN[msg] end
    local text = msg:format(...)
    table.insert(Logs, 1, { t = os.date('%H:%M:%S'), who = GetPlayerName(src) or 'console', id = src, text = text })
    while #Logs > 80 do table.remove(Logs) end
    if Config.Log then print(('^5[noname_dev]^7 %s (%s) : %s'):format(GetPlayerName(src) or '?', src, text)) end
    queueDiscord(src, text)
end

-- Cible valide (nil = soi-même)
local function target(src, t)
    t = tonumber(t) or src
    if not GetPlayerName(t) then return nil end
    return t
end

local function who(src, t)
    return t == src and (EN and 'self' or 'soi') or ('%s [%d]'):format(GetPlayerName(t) or '?', t)
end

-- Anti-spam : un non-staff est ignoré après un refus (30 s), et loggé une seule fois
local denied = {}
AddEventHandler('playerDropped', function() denied[source] = nil end)

RegisterNetEvent('noname_dev:call', function(id, name, ...)
    local src = source
    if type(name) ~= 'string' then return end
    local fn = Handlers[name]
    local result
    local now = os.time()
    if denied[src] and denied[src] > now and name ~= 'access' then
        TriggerClientEvent('noname_dev:reply', src, id, { ok = false, err = 'no_permission' })
        return
    end
    if fn then
        if name == 'access' or Bridge.CanUse(src, name) then
            local ok, res = pcall(fn, src, ...)
            if ok then result = res else
                print(('^1[noname_dev] error %s : %s^7'):format(name, res))
                result = { ok = false, err = 'server_error' }
            end
        else
            result = { ok = false, err = 'no_permission' }
            if Bridge.IsStaff(src) then
                -- staff, mais rang trop bas pour cette action précise
                log(src, 'action refusée (rang trop bas) : %s', name)
            else
                if not denied[src] then log(src, 'tentative sans permission : %s', name) end
                denied[src] = now + 30
            end
        end
    end
    TriggerClientEvent('noname_dev:reply', src, id, result)
end)

-------------------------------------------------------------------------------
-- Profil / accès
-------------------------------------------------------------------------------
local function profile(src)
    local cash, bank = Bridge.GetMoney(src)
    return {
        name = Bridge.GetName(src),
        player = GetPlayerName(src),
        group = Bridge.GetGroup(src),
        job = Bridge.GetJob(src),
        cash = cash, bank = bank,
        ping = GetPlayerPing(src),
        players = #GetPlayers()
    }
end

Handlers.access = function(src)
    if not Bridge.IsStaff(src) then return { ok = false } end
    local perms = {}
    for action in pairs(Config.Permissions or {}) do perms[action] = Bridge.CanUse(src, action) end
    local lvl, rank = Bridge.GetRank(src)
    return { ok = true, framework = Bridge.Framework, inventory = DetectInventory(), profile = profile(src),
        perms = perms, rank = rank, level = lvl }
end

Handlers.profile = function(src) return { ok = true, profile = profile(src) } end

-------------------------------------------------------------------------------
-- Job
-------------------------------------------------------------------------------
Handlers.jobs = function() return { ok = true, jobs = Bridge.GetJobs() } end

Handlers.setJob = function(src, t, name, grade)
    t = target(src, t)
    if not t or type(name) ~= 'string' or name == '' then return { ok = false } end
    local ok = Bridge.SetJob(t, name, grade)
    if ok then log(src, 'job %s %s -> %s', name, tostring(grade), who(src, t)) end
    return { ok = ok, job = Bridge.GetJob(t) }
end

Handlers.duty = function(src)
    local on = Bridge.ToggleDuty(src)
    return { ok = on ~= nil, onduty = on }
end

-------------------------------------------------------------------------------
-- Argent / items / armes
-------------------------------------------------------------------------------
Handlers.money = function(src, t, mode, account, amount)
    t = target(src, t)
    if not t or (account ~= 'cash' and account ~= 'bank') then return { ok = false } end
    local ok = Bridge.Money(t, mode or 'add', account, amount)
    if ok then log(src, 'argent %s %s %s -> %s', mode or 'add', account, tostring(amount), who(src, t)) end
    local cash, bank = Bridge.GetMoney(t)
    return { ok = ok, cash = cash, bank = bank }
end

Handlers.searchItems = function(_, query) return { ok = true, items = Bridge.SearchItems(query) } end

Handlers.item = function(src, t, item, count)
    t = target(src, t)
    if not t or type(item) ~= 'string' or item == '' then return { ok = false } end
    local ok = Bridge.AddItem(t, item, count)
    if ok then log(src, 'item %s x%s -> %s', item, tostring(count), who(src, t)) end
    return { ok = ok }
end

Handlers.weapons = function() return { ok = true, list = Bridge.GetWeapons(), inventory = DetectInventory() } end

Handlers.weapon = function(src, t, weapon, ammo)
    t = target(src, t)
    if not t or type(weapon) ~= 'string' then return { ok = false } end
    local ok, mode = Bridge.GiveWeapon(t, weapon, ammo)
    if ok then log(src, 'arme %s (%s balles) -> %s', weapon, tostring(ammo), who(src, t)) end
    return { ok = ok, mode = mode }
end

Handlers.ammo = function(src, weapon, count)
    if type(weapon) ~= 'string' then return { ok = false } end
    local ok, ammoName = Bridge.GiveAmmo(src, weapon, count)
    if ok then log(src, 'munitions %s x%s', ammoName or weapon, tostring(count)) end
    return { ok = ok, ammo = ammoName }
end

Handlers.removeWeapons = function(src, t)
    t = target(src, t)
    if not t then return { ok = false } end
    local ok = Bridge.RemoveWeapons(t)
    log(src, 'retire les armes -> %s', who(src, t))
    return { ok = ok }
end

Handlers.clearInventory = function(src, t)
    t = target(src, t)
    if not t then return { ok = false } end
    local ok = Bridge.ClearInventory(t)
    log(src, 'vide l\'inventaire -> %s', who(src, t))
    return { ok = ok and true or false }
end

Handlers.openInventory = function(src, t)
    t = target(src, t)
    if not t or t == src then return { ok = false } end
    local ok = Bridge.OpenInventory(src, t)
    if ok then log(src, 'ouvre l\'inventaire de %s', who(src, t)) end
    return { ok = ok and true or false }
end

-------------------------------------------------------------------------------
-- Santé / contrôle joueur
-------------------------------------------------------------------------------
Handlers.revive = function(src, t)
    t = target(src, t)
    if not t then return { ok = false } end
    Bridge.Revive(t)
    log(src, 'revive -> %s', who(src, t))
    return { ok = true }
end

Handlers.heal = function(src, t)
    t = target(src, t)
    if not t then return { ok = false } end
    Bridge.FillNeeds(t)
    TriggerClientEvent('noname_dev:heal', t)
    if t ~= src then log(src, 'soigne -> %s', who(src, t)) end
    return { ok = true }
end

Handlers.freeze = function(src, t, state)
    t = target(src, t)
    if not t or t == src then return { ok = false } end
    TriggerClientEvent('noname_dev:freeze', t, state and true or false)
    log(src, '%s -> %s', state and 'freeze' or 'unfreeze', who(src, t))
    return { ok = true }
end

Handlers.kick = function(src, t, reason)
    t = target(src, t)
    if not t or t == src then return { ok = false } end
    log(src, 'kick %s : %s', who(src, t), tostring(reason))
    DropPlayer(t, ('[Staff] %s'):format((reason and reason ~= '') and reason or 'Kick'))
    return { ok = true }
end

Handlers.playerInfo = function(src, t)
    t = target(src, t)
    if not t then return { ok = false } end
    local cash, bank = Bridge.GetMoney(t)
    local ped = GetPlayerPed(t)
    return {
        ok = true,
        name = Bridge.GetName(t), job = Bridge.GetJob(t), cash = cash, bank = bank,
        ping = GetPlayerPing(t), health = GetEntityHealth(ped), armor = GetPedArmour(ped),
        ids = Bridge.GetIdentifiers(t)
    }
end

-------------------------------------------------------------------------------
-- Ressources
-------------------------------------------------------------------------------
Handlers.resources = function()
    local list = {}
    for i = 0, GetNumResources() - 1 do
        local name = GetResourceByFindIndex(i)
        if name and name ~= '_cfx_internal' then
            list[#list + 1] = {
                name = name,
                state = GetResourceState(name),
                version = GetResourceMetadata(name, 'version', 0),
                author = GetResourceMetadata(name, 'author', 0),
                critical = critical[name] or nil
            }
        end
    end
    table.sort(list, function(a, b) return a.name:lower() < b.name:lower() end)
    return { ok = true, list = list, self = RES }
end

Handlers.resource = function(src, action, name)
    if type(name) ~= 'string' or GetResourceState(name) == 'missing' then
        return { ok = false, err = 'missing' }
    end
    if name == RES then return { ok = false, err = 'self' } end
    local t = GetGameTimer()
    if action == 'restart' then
        if GetResourceState(name) == 'started' then StopResource(name) end
        Wait(100)
        StartResource(name)
    elseif action == 'start' then
        StartResource(name)
    elseif action == 'stop' then
        StopResource(name)
    else
        return { ok = false }
    end
    Wait(50)
    local state = GetResourceState(name)
    log(src, '%s %s -> %s', action, name, state)
    local ok = (action == 'stop' and state == 'stopped') or (action ~= 'stop' and (state == 'started' or state == 'starting'))
    return { ok = ok, state = state, ms = GetGameTimer() - t }
end

Handlers.refresh = function(src)
    ExecuteCommand('refresh')
    log(src, 'refresh')
    return { ok = true }
end

-------------------------------------------------------------------------------
-- Joueurs / serveur
-------------------------------------------------------------------------------
Handlers.players = function()
    local list = {}
    for _, id in ipairs(GetPlayers()) do
        local n = tonumber(id)
        local job = Bridge.GetJob(n)
        list[#list + 1] = { id = n, name = GetPlayerName(n) or '?', rp = Bridge.GetName(n), ping = GetPlayerPing(n), job = job and (job.label or job.name) or nil }
    end
    table.sort(list, function(a, b) return a.id < b.id end)
    return { ok = true, list = list }
end

Handlers.gotoPlayer = function(src, t)
    t = tonumber(t)
    local ped = t and GetPlayerPed(t)
    if not ped or ped == 0 then return { ok = false } end
    local c = GetEntityCoords(ped)
    log(src, 'goto %s', who(src, t))
    return { ok = true, coords = { x = c.x, y = c.y, z = c.z } }
end

Handlers.bring = function(src, t)
    t = tonumber(t)
    if not t or not GetPlayerName(t) or t == src then return { ok = false } end
    local c = GetEntityCoords(GetPlayerPed(src))
    TriggerClientEvent('noname_dev:teleport', t, { x = c.x + 1.0, y = c.y, z = c.z })
    log(src, 'bring %s', who(src, t))
    return { ok = true }
end

Handlers.announce = function(src, text)
    if type(text) ~= 'string' or text == '' then return { ok = false } end
    text = text:sub(1, 300)
    TriggerClientEvent('noname_dev:announce', -1, text, GetPlayerName(src))
    log(src, 'annonce : %s', text)
    return { ok = true }
end

Handlers.message = function(src, t, text)
    t = target(src, t)
    if not t or type(text) ~= 'string' or text == '' then return { ok = false } end
    text = text:sub(1, 300)
    TriggerClientEvent('noname_dev:announce', t, text, GetPlayerName(src), true)
    log(src, 'message privé -> %s : %s', who(src, t), text)
    return { ok = true }
end

-- Supprime les véhicules sans aucun occupant (tout le serveur, OneSync)
Handlers.cleanVehicles = function(src)
    local count = 0
    for _, veh in ipairs(GetAllVehicles()) do
        if DoesEntityExist(veh) then
            local empty = true
            for seat = -1, 6 do
                local ped = GetPedInVehicleSeat(veh, seat)
                if ped and ped ~= 0 then empty = false break end
            end
            if empty then DeleteEntity(veh) count = count + 1 end
        end
    end
    log(src, 'nettoyage serveur : %d véhicule(s) vide(s)', count)
    return { ok = true, count = count }
end

Handlers.logs = function() return { ok = true, list = Logs } end

Handlers.serverInfo = function()
    local started = 0
    for i = 0, GetNumResources() - 1 do
        if GetResourceState(GetResourceByFindIndex(i)) == 'started' then started = started + 1 end
    end
    return {
        ok = true,
        players = #GetPlayers(),
        maxPlayers = GetConvarInt('sv_maxclients', 48),
        uptime = math.floor(GetGameTimer() / 1000),
        resources = started,
        framework = Bridge.Framework,
        inventory = DetectInventory(),
        hostname = GetConvar('sv_projectName', GetConvar('sv_hostname', '?')),
        build = GetConvar('version', '?'):match('v1%.0%.0%.(%d+)') or '?',
        onesync = GetConvar('onesync', 'off')
    }
end

AddEventHandler('onResourceStart', function(name)
    if name ~= RES then return end
    print(('^5[noname_dev]^7 v' .. GetResourceMetadata(GetCurrentResourceName(), 'version', 0) .. ' ready - framework ^2%s^7 - inventory ^2%s^7 - /%s'):format(Bridge.Framework, DetectInventory(), Config.Command))
end)
