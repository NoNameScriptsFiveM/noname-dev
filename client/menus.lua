-------------------------------------------------------------------------------
-- noname_dev · pages du menu v2 / menu pages v2
-------------------------------------------------------------------------------
DevMenus = {}

-- Stockage local (KVP)
local function kvpGet(key, def)
    local raw = GetResourceKvpString('noname_dev:' .. key)
    if not raw then return def end
    local ok, v = pcall(json.decode, raw)
    return ok and v or def
end
local function kvpSet(key, v) SetResourceKvp('noname_dev:' .. key, json.encode(v)) end

local favorites = kvpGet('favorites', {})
local recents = kvpGet('recents', {})
local savedSpots = kvpGet('spots', {})
local recentVeh = kvpGet('recentveh', {})
local recentAnims = kvpGet('recentanims', {})
local lastResource = recents[1]

-- Teintes des catégories
local TINT = {
    player = '#22c55e', job = '#f59e0b', res = '#3d8bff', tp = '#06b6d4', veh = '#ef4444',
    weapons = '#f97316', inv = '#eab308', players = '#8b5cf6', tools = '#14b8a6', create = '#ec4899',
    world = '#0ea5e9', coords = '#84cc16', server = '#64748b', settings = '#94a3b8'
}

local function sep(label) return { type = 'sep', label = label } end
local function info(label, right, action, desc) return { type = 'info', label = label, right = right, action = action, desc = desc } end

local function money(n)
    n = math.floor(tonumber(n) or 0)
    local s = tostring(math.abs(n)):reverse():gsub('(%d%d%d)', '%1 '):reverse():gsub('^ ', '')
    return (n < 0 and '-' or '') .. s .. ' $'
end

local function result(res, okText, errText)
    if res and res.ok then
        if okText then Dev.Notify('ok', okText) end
        return true
    end
    if res and res.err == 'no_permission' then errText = L('Permission refusée', 'Permission denied') end
    Dev.Notify('err', errText or L('Échec', 'Failed'))
    return false
end

local function targetLabel(target)
    if not target then return nil end
    return ('[%d] %s'):format(target.id, target.name)
end

local COPY_FORMATS = { 'v3', 'v4', 'xyz', 'table', 'json', 'heading', 'vec3', 'vec4', 'ground' }
local COPY_LABELS, COPY_SHORT
Dev.OnLocale(function()
COPY_LABELS = { 'vector3', 'vector4', 'x, y, z', '{ x, y, z, w }', 'JSON', 'heading', 'vec3()', 'vec4()', L('vector4 au sol', 'vector4 ground') }
COPY_SHORT = { 'vector3', 'vector4', 'x, y, z', 'table', 'JSON', 'heading', 'vec3', 'vec4', L('au sol', 'ground') }
end)
local copyFmt = kvpGet('copyfmt', 2)
if not COPY_FORMATS[copyFmt] then copyFmt = 2 end

-------------------------------------------------------------------------------
-- Ressources
-------------------------------------------------------------------------------
local resCache, resFilter, resSelf = nil, '', 'noname_dev'

local function stateColor(state)
    if state == 'started' then return 'green'
    elseif state == 'stopped' then return 'grey'
    elseif state == 'starting' or state == 'stopping' then return 'orange' end
    return 'red'
end

local function stateLabel(state)
    local map = {
        started = L('démarrée', 'started'), stopped = L('arrêtée', 'stopped'),
        starting = L('démarrage', 'starting'), stopping = L('arrêt', 'stopping'),
        uninitialized = L('non chargée', 'not loaded'), missing = L('absente', 'missing')
    }
    return map[state] or state
end

local function loadResources()
    local res = Dev.Call('resources')
    if res and res.ok then resCache = res.list resSelf = res.self end
end

local function pushRecent(name)
    for i = #recents, 1, -1 do if recents[i] == name then table.remove(recents, i) end end
    table.insert(recents, 1, name)
    while #recents > 8 do table.remove(recents) end
    kvpSet('recents', recents)
    lastResource = name
end

local function isCritical(name)
    for _, r in ipairs(Config.CriticalResources) do if r == name then return true end end
    return false
end

function Dev.ResourceAction(action, name)
    if name == resSelf then
        Dev.Notify('err', L('Impossible sur noname_dev lui-même : console « ensure noname_dev »', 'Not possible on noname_dev itself: console "ensure noname_dev"'))
        return
    end
    if action ~= 'start' and isCritical(name) then
        if not Dev.Confirm(L('Ressource critique', 'Critical resource'),
            (L('« %s » est une ressource critique. Un %s peut casser le serveur ou déconnecter des joueurs. Continuer ?',
               '"%s" is a critical resource. A %s can break the server or disconnect players. Continue?')):format(name, action), true) then
            return
        end
    end
    Dev.Notify('info', ('%s %s…'):format(action, name))
    local res = Dev.Call('resource', action, name)
    if res and res.err == 'missing' then
        Dev.Notify('err', L('Ressource introuvable : ', 'Resource not found: ') .. name .. L(' (fais « Refresh » si elle est nouvelle)', ' (use "Refresh" if it is new)'))
        return
    end
    local verb = ({ restart = L('redémarrée', 'restarted'), start = L('démarrée', 'started'), stop = L('arrêtée', 'stopped') })[action]
    if result(res, ('%s %s · %d ms'):format(name, verb, res and res.ms or 0),
        ('%s : %s (%s). %s'):format(name, L('échec', 'failed'), res and stateLabel(res.state) or '?', L('Regarde la console F8 / serveur.', 'Check the F8 / server console.'))) then
        pushRecent(name)
    end
    if resCache and res then
        for _, r in ipairs(resCache) do if r.name == name then r.state = res.state end end
    end
end

local function resourceMenu(r)
    return {
        title = r.name, subtitle = L('Ressource', 'Resource'), icon = 'box', tint = TINT.res,
        build = function()
            local cur = r
            if resCache then for _, x in ipairs(resCache) do if x.name == r.name then cur = x end end end
            local started = cur.state == 'started'
            return {
                info(L('État', 'State'), stateLabel(cur.state)),
                info('Version', cur.version or '-'),
                info(L('Auteur', 'Author'), cur.author or '-'),
                sep(),
                { label = L('Redémarrer', 'Restart'), icon = 'restart', w = 2, color = 'accent', action = function() Dev.ResourceAction('restart', r.name) end },
                started
                    and { label = L('Arrêter', 'Stop'), icon = 'stop', w = 2, color = 'red', action = function() Dev.ResourceAction('stop', r.name) end }
                    or { label = L('Démarrer', 'Start'), icon = 'play', w = 2, color = 'green', action = function() Dev.ResourceAction('start', r.name) end },
                { type = 'check', label = L('Favori', 'Favorite'), icon = 'star', checked = favorites[r.name] == true,
                  onToggle = function(v) favorites[r.name] = v or nil kvpSet('favorites', favorites) end },
                { label = L('Copier le nom', 'Copy name'), icon = 'copy', w = 2, action = function() Dev.Copy(r.name) end },
                { label = L('Copier « ensure »', 'Copy "ensure"'), icon = 'copy', w = 2, action = function() Dev.Copy('ensure ' .. r.name) end },
            }
        end
    }
end

local function resItem(r)
    return {
        type = 'sub', label = r.name, icon = favorites[r.name] and 'star' or 'box',
        right = stateLabel(r.state), color = stateColor(r.state),
        badge = r.critical and 'CORE' or nil,
        menu = function() return resourceMenu(r) end
    }
end

function DevMenus.Resources()
    return {
        title = L('Ressources', 'Resources'), subtitle = L('Restart, start, stop', 'Restart, start, stop'), icon = 'box', tint = TINT.res,
        onOpen = function() loadResources() end,
        build = function()
            local items = {}
            if lastResource then
                items[#items + 1] = { label = L('Restart : ', 'Restart: ') .. lastResource, icon = 'restart', color = 'accent', badge = L('RAPIDE', 'QUICK'),
                    desc = L('Redémarre la dernière ressource utilisée', 'Restart the last used resource'),
                    action = function() Dev.ResourceAction('restart', lastResource) end }
            end
            items[#items + 1] = { label = L('Restart par nom', 'Restart by name'), icon = 'edit', w = 2, action = function()
                local name = Dev.Input({ title = L('Restart une ressource', 'Restart a resource'), placeholder = 'my_resource', default = lastResource })
                if name then Dev.ResourceAction('restart', name) end
            end }
            items[#items + 1] = { label = L('Start par nom', 'Start by name'), icon = 'play', w = 2, action = function()
                local name = Dev.Input({ title = L('Démarrer une ressource', 'Start a resource'), placeholder = 'my_resource' })
                if name then Dev.ResourceAction('start', name) end
            end }
            items[#items + 1] = { label = L('Refresh', 'Refresh'), icon = 'refresh', w = 2,
                desc = L('Détecte les nouvelles ressources du dossier (ACE command.refresh)', 'Detects new resources in the folder (ACE command.refresh)'),
                action = function()
                    result(Dev.Call('refresh'), L('Refresh envoyé', 'Refresh sent'))
                    Wait(400)
                    loadResources()
                end }
            items[#items + 1] = { label = L('Rechercher', 'Search'), icon = 'search', w = 2, right = resFilter ~= '' and resFilter or nil,
                action = function()
                    local q = Dev.Input({ title = L('Filtrer les ressources', 'Filter resources'), placeholder = 'noname', default = resFilter })
                    resFilter = (q or ''):lower()
                end }

            if not resCache then
                items[#items + 1] = info(L('Chargement…', 'Loading…'), '')
                return items
            end

            local byName = {}
            for _, r in ipairs(resCache) do byName[r.name] = r end
            if #recents > 0 and resFilter == '' then
                items[#items + 1] = sep(L('Récentes · Entrée = restart', 'Recent · Enter = restart'))
                for _, name in ipairs(recents) do
                    local r = byName[name]
                    if r then
                        items[#items + 1] = { label = name, icon = 'restart', right = stateLabel(r.state), color = stateColor(r.state),
                            action = function() Dev.ResourceAction('restart', name) end }
                    end
                end
            end

            local favs = {}
            for _, r in ipairs(resCache) do
                if favorites[r.name] and (resFilter == '' or r.name:lower():find(resFilter, 1, true)) then favs[#favs + 1] = r end
            end
            if #favs > 0 then
                items[#items + 1] = sep(L('Favoris', 'Favorites'))
                for _, r in ipairs(favs) do items[#items + 1] = resItem(r) end
            end

            local started, list = 0, {}
            for _, r in ipairs(resCache) do
                if r.state == 'started' then started = started + 1 end
                if resFilter == '' or r.name:lower():find(resFilter, 1, true) then list[#list + 1] = r end
            end
            items[#items + 1] = sep(('%s · %d/%d %s'):format(L('Toutes', 'All'), started, #resCache, L('démarrées', 'started')))
            for i, r in ipairs(list) do
                if i > 400 then break end
                items[#items + 1] = resItem(r)
            end
            if #list == 0 then items[#items + 1] = info(L('Aucun résultat', 'No result'), '') end
            return items
        end
    }
end

-------------------------------------------------------------------------------
-- Job (soi ou un joueur)
-------------------------------------------------------------------------------
local jobsCache, jobFilter = nil, ''

local function jobText(j)
    if not j then return L('aucun', 'none') end
    return ('%s · %s'):format(j.label or j.name, j.gradeLabel or j.grade)
end

function DevMenus.Job(target)
    local tJob
    local function setJob(name, grade)
        local res = Dev.Call('setJob', target and target.id, name, grade)
        if result(res, nil, L('Job invalide ou refusé', 'Invalid or refused job')) then
            if target then tJob = res.job else Dev.job = res.job if Dev.profile then Dev.profile.job = res.job end end
            Dev.Notify('ok', (target and (targetLabel(target) .. ' → ') or 'Job : ') .. jobText(res.job))
        end
    end
    return {
        title = target and ('Job · ' .. target.name) or 'Job', subtitle = L('←→ grade · Entrée appliquer', '←→ grade · Enter apply'),
        icon = 'briefcase', tint = TINT.job,
        onOpen = function()
            local r = Dev.Call('jobs')
            jobsCache = r and r.jobs or {}
            if target then
                local p = Dev.Call('playerInfo', target.id)
                tJob = p and p.job
            else
                Dev.RefreshProfile()
            end
        end,
        build = function()
            local cur = target and tJob or Dev.job
            local items = {
                info(L('Job actuel', 'Current job'), jobText(cur), function() if cur then Dev.Copy(cur.name) end end, L('Entrée : copier le nom', 'Enter: copy name')),
            }
            if not target and (Dev.framework == 'qb' or Dev.framework == 'qbx') then
                items[#items + 1] = { type = 'check', label = L('En service', 'On duty'), icon = 'badge', checked = cur and cur.onduty or false,
                    onToggle = function()
                        local r = Dev.Call('duty')
                        if result(r) and Dev.job then Dev.job.onduty = r.onduty end
                    end }
            end
            items[#items + 1] = { label = L('Chômeur', 'Unemployed'), icon = 'user', w = 2, action = function() setJob('unemployed', 0) end }
            items[#items + 1] = { label = L('Job par nom', 'Job by name'), icon = 'edit', w = 2, action = function()
                local name = Dev.Input({ title = L('Nom du job', 'Job name'), placeholder = 'police' })
                if not name then return end
                local grade = Dev.Input({ title = 'Grade', placeholder = '0', default = '0', numeric = true }) or 0
                setJob(name, grade)
            end }
            items[#items + 1] = { label = L('Rechercher', 'Search'), icon = 'search', right = jobFilter ~= '' and jobFilter or nil,
                action = function()
                    jobFilter = (Dev.Input({ title = L('Filtrer les jobs', 'Filter jobs'), placeholder = 'police', default = jobFilter }) or ''):lower()
                end }
            if not jobsCache then items[#items + 1] = info(L('Chargement…', 'Loading…'), '') return items end
            items[#items + 1] = sep(('%d jobs'):format(#jobsCache))
            for _, j in ipairs(jobsCache) do
                if jobFilter == '' or j.name:lower():find(jobFilter, 1, true) or tostring(j.label):lower():find(jobFilter, 1, true) then
                    local opts, start = {}, 1
                    for i, g in ipairs(j.grades) do
                        opts[i] = ('%d · %s'):format(g.grade, g.label)
                        if cur and cur.name == j.name and cur.grade == g.grade then start = i end
                    end
                    local mine = cur and cur.name == j.name
                    items[#items + 1] = {
                        type = 'list', label = j.label, options = opts, value = start,
                        color = mine and 'accent' or nil, icon = mine and 'check' or 'briefcase', desc = j.name,
                        onSelect = function(v) setJob(j.name, j.grades[v].grade) end
                    }
                end
            end
            return items
        end
    }
end

-------------------------------------------------------------------------------
-- Joueur
-------------------------------------------------------------------------------
local function reloadSkin()
    if GetResourceState('illenium-appearance') == 'started' then
        TriggerEvent('illenium-appearance:client:reloadSkin')
    elseif Dev.framework == 'esx' then
        local ok, ESX = pcall(function() return exports.es_extended:getSharedObject() end)
        if ok and ESX then
            ESX.TriggerServerCallback('esx_skin:getPlayerSkin', function(skin)
                if skin then TriggerEvent('skinchanger:loadSkin', skin) end
            end)
        end
    else
        TriggerServerEvent('qb-clothes:loadPlayerSkin')
    end
    Dev.Notify('ok', L('Skin rechargé', 'Skin reloaded'))
end

function DevMenus.Player()
    return {
        title = L('Joueur', 'Player'), subtitle = L('Ton personnage', 'Your character'), icon = 'user', tint = TINT.player,
        live = 500,
        build = function()
            local ped = PlayerPedId()
            local hp = math.max(0, GetEntityHealth(ped) - 100)
            local maxHp = math.max(1, GetEntityMaxHealth(ped) - 100)
            return {
                { label = L('Soigner', 'Heal'), icon = 'heart', w = 2, desc = L('Vie, faim, soif, stress (ESX / QB)', 'Health, hunger, thirst, stress (ESX / QB)'),
                  action = function() Dev.Heal() Dev.Notify('ok', L('Soigné', 'Healed')) end },
                { label = L('Réanimer', 'Revive'), icon = 'revive', w = 2, action = function() result(Dev.Call('revive'), L('Réanimé', 'Revived')) end },
                { type = 'slider', label = L('Vie', 'Health'), icon = 'heart', value = math.floor(hp / maxHp * 100 / 10 + 0.5) * 10, min = 0, max = 100, step = 10, noKeep = true,
                  format = function(v) return v .. ' %' end,
                  onChange = function(v) SetEntityHealth(PlayerPedId(), 100 + math.floor(maxHp * v / 100)) end },
                { type = 'slider', label = L('Armure', 'Armor'), icon = 'shield', value = math.floor(GetPedArmour(ped) / 10 + 0.5) * 10, min = 0, max = 100, step = 10, noKeep = true,
                  format = function(v) return v .. ' %' end, onChange = function(v) SetPedArmour(PlayerPedId(), v) end },
                sep(L('Pouvoirs', 'Powers')),
                { type = 'check', label = 'Godmode', icon = 'shield', w = 2, checked = F.god, onToggle = F.SetGod },
                { type = 'check', label = 'Noclip', icon = 'fly', w = 2, checked = F.noclip, onToggle = F.SetNoclip,
                  desc = F.ExternalNoclip() and L('Utilise le noclip du serveur (Shift = vitesse)', 'Uses the server noclip (Shift = speed)') or nil },
                { type = 'check', label = L('Invisible', 'Invisible'), icon = 'eye', w = 2, checked = F.invisible, onToggle = F.SetInvisible },
                { type = 'check', label = L('Super saut', 'Super jump'), icon = 'up', w = 2, checked = F.superjump, onToggle = function(v) F.superjump = v end },
                { type = 'check', label = L('Course rapide', 'Fast run'), icon = 'speed', w = 2, checked = F.fastrun, onToggle = F.SetFastRun },
                { type = 'check', label = L('Endurance ∞', 'Stamina ∞'), icon = 'bolt', w = 2, checked = F.stamina, onToggle = function(v) F.stamina = v end },
                { type = 'check', label = L('Jamais recherché', 'Never wanted'), icon = 'star', w = 2, checked = F.nowanted, onToggle = F.SetNoWanted },
                { type = 'check', label = L('Munitions ∞', 'Ammo ∞'), icon = 'gun', w = 2, checked = F.infammo, onToggle = F.SetInfAmmo },
                { type = 'slider', label = L('Vitesse noclip', 'Noclip speed'), icon = 'speed', value = F.noclipSpeed, min = 0.25, max = 8.0, step = 0.25,
                  disabled = F.ExternalNoclip() ~= nil,
                  format = function(v) return ('x%.2f'):format(v) end, onChange = function(v) F.noclipSpeed = v end },
                sep(L('Apparence', 'Appearance')),
                { label = L('Nettoyer', 'Clean'), icon = 'sparkle', w = 2, action = function()
                    local p = PlayerPedId() ClearPedBloodDamage(p) ResetPedVisibleDamage(p) ClearPedWetness(p) ClearPedEnvDirt(p)
                end },
                { label = L('Recharger le skin', 'Reload skin'), icon = 'refresh', w = 2, action = reloadSkin },
                { label = L('Changer de ped', 'Change ped'), icon = 'user', w = 2,
                  desc = L('Remplace ton skin jusqu\'au « Recharger le skin »', 'Replaces your skin until "Reload skin"'),
                  action = function()
                    local m = Dev.Input({ title = L('Modèle de ped', 'Ped model'), placeholder = 'a_m_y_skater_01' })
                    if m and Dev.SetModel(m) then Dev.Notify('ok', 'Ped : ' .. m) end
                end },
                { type = 'list', label = 'Freemode', icon = 'users', w = 2, options = { L('Homme', 'Male'), L('Femme', 'Female') }, value = 1,
                  onSelect = function(v) Dev.SetModel(v == 1 and 'mp_m_freemode_01' or 'mp_f_freemode_01') end },
                { label = L('Suicide', 'Suicide'), icon = 'skull', color = 'red', action = function() SetEntityHealth(PlayerPedId(), 0) end },
            }
        end
    }
end

-------------------------------------------------------------------------------
-- Armes (dans l'inventaire : ox_inventory / qs / QB items, loadout ESX)
-------------------------------------------------------------------------------
local weaponsCache, weaponFilter = nil, ''
local AMMO = { 0, 30, 60, 120, 250 }

local function giveWeapon(target, w, ammo)
    local r = Dev.Call('weapon', target and target.id, w.name, ammo)
    if not (r and r.ok) then
        result(r, nil, L('Impossible de donner l\'arme (inventaire plein ?)', 'Could not give the weapon (inventory full?)'))
        return
    end
    if r.mode == 'native' and not target then
        GiveWeaponToPed(PlayerPedId(), joaat(w.name), ammo, false, true)
    end
    local where = r.mode == 'inventory' and L(' → inventaire', ' → inventory') or ''
    Dev.Notify('ok', ('%s%s%s'):format(w.label, ammo > 0 and (' + ' .. ammo .. L(' balles', ' rounds')) or '', where))
end

function DevMenus.Weapons(target)
    return {
        title = target and (L('Armes · ', 'Weapons · ') .. target.name) or L('Armes', 'Weapons'),
        subtitle = Dev.inventory == 'ox' and L('Ajoutées dans ox_inventory', 'Added to ox_inventory') or L('Ajoutées à l\'inventaire', 'Added to the inventory'),
        icon = 'gun', tint = TINT.weapons,
        onOpen = function()
            if not weaponsCache then local r = Dev.Call('weapons') weaponsCache = r and r.list or {} end
        end,
        build = function(m)
            local aOpts = {}
            for i, a in ipairs(AMMO) do aOpts[i] = a == 0 and L('aucune', 'none') or tostring(a) end
            m.ammoSel = m.ammoSel or 3
            local items = {
                { type = 'list', label = L('Munitions données', 'Ammo given'), icon = 'box', options = aOpts, value = m.ammoSel,
                  onChange = function(v) m.ammoSel = v end },
                { label = L('Arme par nom', 'Weapon by name'), icon = 'edit', w = 2, action = function()
                    local n = Dev.Input({ title = L('Nom de l\'arme', 'Weapon name'), placeholder = 'WEAPON_PISTOL' })
                    if not n then return end
                    n = n:upper()
                    if not n:find('^WEAPON_') then n = 'WEAPON_' .. n end
                    giveWeapon(target, { name = n, label = n }, AMMO[m.ammoSel])
                end },
                { label = L('Rechercher', 'Search'), icon = 'search', w = 2, right = weaponFilter ~= '' and weaponFilter or nil, action = function()
                    weaponFilter = (Dev.Input({ title = L('Filtrer les armes', 'Filter weapons'), placeholder = 'pistol', default = weaponFilter }) or ''):lower()
                end },
            }
            if not target then
                items[#items + 1] = { label = L('Munitions pour l\'arme en main', 'Ammo for weapon in hand'), icon = 'plus', w = 2, action = function()
                    local name
                    if Dev.inventory == 'ox' then
                        local ok, cur = pcall(function() return exports.ox_inventory:getCurrentWeapon() end)
                        name = ok and cur and cur.name
                    end
                    if not name then
                        local hash = GetSelectedPedWeapon(PlayerPedId())
                        for _, w in ipairs(weaponsCache or {}) do if joaat(w.name) == hash then name = w.name end end
                    end
                    if not name or joaat(name) == joaat('WEAPON_UNARMED') then Dev.Notify('err', L('Aucune arme en main', 'No weapon in hand')) return end
                    local r = Dev.Call('ammo', name, math.max(30, AMMO[m.ammoSel]))
                    if not result(r, L('Munitions ajoutées', 'Ammo added') .. (r and r.ammo and (' (' .. r.ammo .. ')') or ''), L('Pas de munitions pour cette arme', 'No ammo for this weapon')) then return end
                end }
                items[#items + 1] = { type = 'check', label = L('Munitions ∞', 'Ammo ∞'), icon = 'bolt', w = 2, checked = F.infammo, onToggle = F.SetInfAmmo }
            end
            items[#items + 1] = { label = L('Retirer toutes les armes', 'Remove all weapons'), icon = 'trash', color = 'red', action = function()
                if not Dev.Confirm(L('Retirer les armes', 'Remove weapons'), L('Retirer toutes les armes de l\'inventaire ?', 'Remove every weapon from the inventory?'), true) then return end
                result(Dev.Call('removeWeapons', target and target.id), L('Armes retirées', 'Weapons removed'))
                if not target then RemoveAllPedWeapons(PlayerPedId(), true) end
            end }
            if not weaponsCache then items[#items + 1] = info(L('Chargement…', 'Loading…'), '') return items end
            local list = {}
            for _, w in ipairs(weaponsCache) do
                if weaponFilter == '' or w.name:lower():find(weaponFilter, 1, true) or tostring(w.label):lower():find(weaponFilter, 1, true) then list[#list + 1] = w end
            end
            items[#items + 1] = sep(('%d %s · %s'):format(#list, L('armes', 'weapons'), L('Entrée = donner', 'Enter = give')))
            for _, w in ipairs(list) do
                items[#items + 1] = { label = w.label, right = w.name:lower(), icon = 'gun', action = function() giveWeapon(target, w, AMMO[m.ammoSel]) end }
            end
            return items
        end
    }
end

-------------------------------------------------------------------------------
-- Inventaire & argent (soi ou un joueur)
-------------------------------------------------------------------------------
local QTY = { 1, 5, 10, 25, 50, 100, 250 }
local AMOUNTS = { 1000, 5000, 10000, 50000, 100000, 1000000 }

function DevMenus.Inventory(target)
    local bal = {}
    local function refresh()
        if target then
            local p = Dev.Call('playerInfo', target.id)
            if p and p.ok then bal.cash, bal.bank = p.cash, p.bank end
        else
            Dev.RefreshProfile()
            if Dev.profile then bal.cash, bal.bank = Dev.profile.cash, Dev.profile.bank end
        end
    end
    local function moneyOp(mode, account, amount)
        local r = Dev.Call('money', target and target.id, mode, account, amount)
        if result(r) then
            bal.cash, bal.bank = r.cash, r.bank
            if not target and Dev.profile then Dev.profile.cash, Dev.profile.bank = r.cash, r.bank end
            local sign = mode == 'add' and '+' or mode == 'remove' and '-' or '= '
            Dev.Notify('ok', ('%s%s %s'):format(sign, money(amount), account == 'cash' and 'cash' or L('banque', 'bank')))
        end
    end
    return {
        title = target and ('Inventaire · ' .. target.name) or L('Inventaire & argent', 'Inventory & money'),
        subtitle = Dev.inventory == 'ox' and 'ox_inventory' or Dev.framework:upper(), icon = 'cash', tint = TINT.inv,
        onOpen = refresh,
        build = function(m)
            local aOpts = {}
            for i, a in ipairs(AMOUNTS) do aOpts[i] = money(a) end
            local qOpts = {}
            for i, q in ipairs(QTY) do qOpts[i] = 'x' .. q end
            m.qty = m.qty or 1
            local items = {
                info('Cash', bal.cash and money(bal.cash) or '…'),
                info(L('Banque', 'Bank'), bal.bank and money(bal.bank) or '…'),
                { type = 'list', label = L('Donner cash', 'Give cash'), icon = 'cash', options = aOpts, value = 3, desc = L('←→ montant · Entrée donner', '←→ amount · Enter give'),
                  onSelect = function(v) moneyOp('add', 'cash', AMOUNTS[v]) end },
                { type = 'list', label = L('Donner banque', 'Give bank'), icon = 'bank', options = aOpts, value = 3,
                  onSelect = function(v) moneyOp('add', 'bank', AMOUNTS[v]) end },
                { label = L('Montant précis', 'Exact amount'), icon = 'edit', w = 2, action = function()
                    local a = Dev.Input({ title = L('Montant à donner (cash)', 'Amount to give (cash)'), default = '2500', numeric = true })
                    if a then moneyOp('add', 'cash', math.floor(a)) end
                end },
                { label = L('Retirer / définir', 'Remove / set'), icon = 'minus', w = 2, action = function()
                    local acc = Dev.Input({ title = L('Compte : cash ou bank', 'Account: cash or bank'), default = 'cash' })
                    if acc ~= 'cash' and acc ~= 'bank' then return end
                    local a = Dev.Input({ title = L('Montant (préfixe = pour définir, ex. =0)', 'Amount (prefix = to set, e.g. =0)'), default = '1000' })
                    if not a then return end
                    if a:sub(1, 1) == '=' then moneyOp('set', acc, math.floor(tonumber(a:sub(2)) or 0))
                    else moneyOp('remove', acc, math.floor(tonumber(a) or 0)) end
                end },
                sep('Items'),
                { type = 'list', label = L('Quantité', 'Quantity'), icon = 'box', options = qOpts, value = m.qty, onChange = function(v) m.qty = v end },
                { label = L('Item par nom', 'Item by name'), icon = 'edit', w = 2, action = function()
                    local n = Dev.Input({ title = L('Nom de l\'item', 'Item name'), placeholder = 'water' })
                    if n then result(Dev.Call('item', target and target.id, n, QTY[m.qty]), ('+%d %s'):format(QTY[m.qty], n), L('Item inconnu ou inventaire plein', 'Unknown item or full inventory')) end
                end },
                { label = L('Chercher un item', 'Search item'), icon = 'search', w = 2, right = m.query, action = function()
                    local q = Dev.Input({ title = L('Chercher un item', 'Search item'), placeholder = 'burger', default = m.query })
                    if not q then return end
                    m.query = q
                    local r = Dev.Call('searchItems', q)
                    m.results = r and r.items or {}
                end },
            }
            if target then
                items[#items + 1] = { label = L('Ouvrir son inventaire', 'Open their inventory'), icon = 'box', w = 2, action = function()
                    if result(Dev.Call('openInventory', target.id), nil, L('Inventaire non supporté', 'Inventory not supported')) then Dev.Close() end
                end }
            end
            items[#items + 1] = { label = L('Vider l\'inventaire', 'Clear inventory'), icon = 'trash', color = 'red', w = target and 2 or 4, action = function()
                if not Dev.Confirm(L('Vider l\'inventaire', 'Clear inventory'), L('Tous les items seront supprimés. Continuer ?', 'Every item will be deleted. Continue?'), true) then return end
                result(Dev.Call('clearInventory', target and target.id), L('Inventaire vidé', 'Inventory cleared'))
            end }
            if m.results then
                items[#items + 1] = sep(('%d %s'):format(#m.results, L('résultat(s) · Entrée = donner', 'result(s) · Enter = give')))
                for _, it in ipairs(m.results) do
                    items[#items + 1] = { label = it.label, right = it.name, icon = 'box', action = function()
                        result(Dev.Call('item', target and target.id, it.name, QTY[m.qty]), ('+%d %s'):format(QTY[m.qty], it.label), L('Inventaire plein ou refusé', 'Inventory full or refused'))
                    end }
                end
            end
            return items
        end
    }
end

-------------------------------------------------------------------------------
-- Téléportation
-------------------------------------------------------------------------------
local function spotMenu(i)
    local s = savedSpots[i]
    return {
        title = s.label, subtitle = L('Position sauvegardée', 'Saved spot'), icon = 'bookmark', tint = TINT.tp,
        build = function()
            return {
                info('Coords', ('%.1f, %.1f, %.1f'):format(s.x, s.y, s.z)),
                { label = L('Se téléporter', 'Teleport'), icon = 'pin', color = 'accent', action = function() Dev.Teleport(s.x, s.y, s.z, s.h, false) end },
                { label = L('Copier vector4', 'Copy vector4'), icon = 'copy', w = 2, action = function() Dev.Copy(Fmt.v4(vector3(s.x, s.y, s.z), s.h or 0.0)) end },
                { label = L('Renommer', 'Rename'), icon = 'edit', w = 2, action = function()
                    local n = Dev.Input({ title = L('Nouveau nom', 'New name'), default = s.label })
                    if n then s.label = n kvpSet('spots', savedSpots) end
                end },
                { label = L('Supprimer', 'Delete'), icon = 'trash', color = 'red', action = function()
                    table.remove(savedSpots, i) kvpSet('spots', savedSpots) Dev.Pop()
                end },
            }
        end
    }
end

function DevMenus.Teleport()
    return {
        title = L('Téléportation', 'Teleport'), subtitle = L('Se déplacer instantanément', 'Move instantly'), icon = 'map', tint = TINT.tp,
        build = function()
            local items = {
                { label = L('Point GPS', 'Waypoint'), icon = 'pin', w = 2, color = 'accent', action = Dev.TeleportWaypoint },
                { label = L('Position précédente', 'Previous position'), icon = 'back', w = 2, action = Dev.TeleportBack },
                { label = L('Aux coordonnées', 'To coordinates'), icon = 'edit', w = 2,
                  desc = L('Colle « x, y, z » ou un vector3 / vector4', 'Paste "x, y, z" or a vector3 / vector4'),
                  action = function()
                    local t = Dev.Input({ title = L('Coordonnées', 'Coordinates'), placeholder = 'vector3(428.2, -984.3, 29.7)' })
                    if not t then return end
                    local x, y, z, h = Dev.ParseCoords(t)
                    if not x then Dev.Notify('err', L('Coordonnées invalides', 'Invalid coordinates')) return end
                    Dev.Teleport(x, y, z, h, z == nil)
                end },
                { label = L('Sauvegarder ici', 'Save here'), icon = 'save', w = 2, action = function()
                    local n = Dev.Input({ title = L('Nom de la position', 'Spot name'), placeholder = L('Garage mécano', 'Mechanic garage') })
                    if not n then return end
                    local ped = PlayerPedId()
                    local c = GetEntityCoords(ped)
                    savedSpots[#savedSpots + 1] = { label = n, x = c.x, y = c.y, z = c.z, h = GetEntityHeading(ped) }
                    kvpSet('spots', savedSpots)
                    Dev.Notify('ok', L('Position sauvegardée', 'Spot saved'))
                end },
            }
            if #savedSpots > 0 then
                items[#items + 1] = sep(L('Mes positions', 'My spots'))
                for i, s in ipairs(savedSpots) do
                    items[#items + 1] = { type = 'sub', label = s.label, icon = 'bookmark', menu = function() return spotMenu(i) end }
                end
            end
            items[#items + 1] = sep(L('Lieux', 'Places'))
            for _, loc in ipairs(Config.Locations) do
                items[#items + 1] = { label = L(loc.label, loc.label_en), icon = 'map', w = 2, action = function()
                    local c = loc.coords
                    Dev.Teleport(c.x, c.y, c.z, c.w, false)
                end }
            end
            return items
        end
    }
end

-------------------------------------------------------------------------------
-- Coordonnées
-------------------------------------------------------------------------------
function DevMenus.Coords()
    return {
        title = L('Coordonnées', 'Coordinates'), subtitle = L('Afficher et copier', 'Show and copy'), icon = 'pin', tint = TINT.coords,
        live = 200,
        build = function()
            local ped = PlayerPedId()
            local c, h = GetEntityCoords(ped), GetEntityHeading(ped)
            return {
                info('X', ('%.2f'):format(c.x), function() Dev.Copy(('%.2f'):format(c.x)) end),
                info('Y', ('%.2f'):format(c.y), function() Dev.Copy(('%.2f'):format(c.y)) end),
                info('Z', ('%.2f'):format(c.z), function() Dev.Copy(('%.2f'):format(c.z)) end),
                info('Heading', ('%.2f'):format(h), function() Dev.Copy(('%.2f'):format(h)) end),
                sep(),
                { type = 'list', label = L('Copier en', 'Copy as'), icon = 'copy', options = COPY_LABELS, value = copyFmt, noKeep = true,
                  desc = L('←→ format (gardé pour l\'accueil et le raccourci) · Entrée copier', '←→ format (kept for home and hotkey) · Enter copy'),
                  onChange = function(v) copyFmt = v kvpSet('copyfmt', v) end,
                  onSelect = function(v) Dev.Copy(Fmt.Coords(COPY_FORMATS[v])) end },
                { label = 'vector3', icon = 'copy', w = 2, action = function() Dev.Copy(Fmt.Coords('v3')) end },
                { label = 'vector4', icon = 'copy', w = 2, action = function() Dev.Copy(Fmt.Coords('v4')) end },
                { label = L('vector4 au sol', 'vector4 ground'), icon = 'pin', w = 2,
                  desc = L('Z collé au sol : parfait pour markers, props, zones', 'Z snapped to ground: great for markers, props, zones'),
                  action = function() Dev.Copy(Fmt.Coords('ground')) end },
                { label = L('Point GPS', 'Waypoint'), icon = 'map', w = 2, desc = L('Copie les coords du point GPS sur la map', 'Copy the map waypoint coords'),
                  action = function()
                      local b = GetFirstBlipInfoId(8)
                      if not DoesBlipExist(b) then return Dev.Notify('err', L('Aucun point GPS', 'No waypoint set')) end
                      local w = GetBlipInfoIdCoord(b)
                      local found, gz = GetGroundZFor_3dCoord(w.x, w.y, 1000.0, false)
                      Dev.Copy(('vector3(%.2f, %.2f, %.2f)'):format(w.x, w.y, found and gz or w.z))
                  end },
                { label = L('Coords véhicule', 'Vehicle coords'), icon = 'car', w = 2, action = function()
                    local veh = Dev.CurrentVehicle(true)
                    if veh then Dev.Copy(Fmt.v4(GetEntityCoords(veh), GetEntityHeading(veh))) end
                end },
                { label = L('Caméra', 'Camera'), icon = 'camera', w = 2, action = function()
                    local cc, cr = GetGameplayCamCoord(), GetGameplayCamRot(2)
                    Dev.Copy(('vector3(%.2f, %.2f, %.2f), rot = vector3(%.2f, %.2f, %.2f)'):format(cc.x, cc.y, cc.z, cr.x, cr.y, cr.z))
                end },
                { type = 'check', label = L('Overlay', 'Overlay'), icon = 'eye', w = 2, checked = F.coords, onToggle = function(v) F.coords = v end },
                { type = 'check', label = L('Laser', 'Laser'), icon = 'target', w = 2, checked = F.laser,
                  desc = L('E copier coords · G copier modèle · H supprimer', 'E copy coords · G copy model · H delete'),
                  onToggle = function(v) F.laser = v end },
            }
        end
    }
end

-------------------------------------------------------------------------------
-- Véhicules
-------------------------------------------------------------------------------
local CLASS
Dev.OnLocale(function() CLASS = {
    [0] = L('Compactes', 'Compacts'), L('Berlines', 'Sedans'), 'SUV', L('Coupés', 'Coupes'), 'Muscle', L('Sport classiques', 'Sports classics'),
    'Sport', 'Super', L('Motos', 'Motorcycles'), 'Off-road', L('Industriels', 'Industrial'), L('Utilitaires', 'Utility'), 'Vans',
    L('Vélos', 'Cycles'), L('Bateaux', 'Boats'), L('Hélicoptères', 'Helicopters'), L('Avions', 'Planes'), L('Service', 'Service'),
    L('Urgence', 'Emergency'), L('Militaire', 'Military'), L('Commercial', 'Commercial'), L('Trains', 'Trains'), 'Open wheel'
} end)
local vehIndex

local function vehLabel(model)
    local lbl = GetLabelText(GetDisplayNameFromVehicleModel(joaat(model)))
    if not lbl or lbl == 'NULL' then return model end
    return lbl
end

local function buildVehIndex()
    vehIndex = { classes = {}, all = {} }
    local ok, models = pcall(GetAllVehicleModels)
    if not ok or type(models) ~= 'table' then models = Config.Vehicles end
    for _, model in ipairs(models) do
        local name = model:lower()
        local cls = GetVehicleClassFromName(joaat(name))
        local e = { model = name, label = vehLabel(name), class = cls }
        vehIndex.all[#vehIndex.all + 1] = e
        vehIndex.classes[cls] = vehIndex.classes[cls] or {}
        table.insert(vehIndex.classes[cls], e)
    end
    local sorter = function(a, b) return a.label:lower() < b.label:lower() end
    table.sort(vehIndex.all, sorter)
    for _, l in pairs(vehIndex.classes) do table.sort(l, sorter) end
end

local function spawn(model)
    Dev.SpawnVehicle(model)
    for i = #recentVeh, 1, -1 do if recentVeh[i] == model then table.remove(recentVeh, i) end end
    table.insert(recentVeh, 1, model)
    while #recentVeh > 8 do table.remove(recentVeh) end
    kvpSet('recentveh', recentVeh)
end

local function vehModelItem(e)
    return { label = e.label, right = e.model, icon = 'car', action = function() spawn(e.model) end }
end

local function vehClassMenu(cls)
    return {
        title = CLASS[cls] or ('Classe ' .. cls), subtitle = L('Entrée = spawn', 'Enter = spawn'), icon = 'car', tint = TINT.veh,
        build = function()
            local items = {}
            for _, e in ipairs(vehIndex.classes[cls] or {}) do items[#items + 1] = vehModelItem(e) end
            return items
        end
    }
end

function DevMenus.VehicleBrowser()
    return {
        title = L('Catalogue', 'Catalog'), subtitle = L('Tous les véhicules (add-ons inclus)', 'All vehicles (add-ons included)'), icon = 'car', tint = TINT.veh,
        onOpen = function() if not vehIndex then buildVehIndex() end end,
        build = function(m)
            if not vehIndex then return { info(L('Chargement…', 'Loading…'), '') } end
            local items = {
                { label = L('Rechercher', 'Search'), icon = 'search', right = m.query, action = function()
                    local q = Dev.Input({ title = L('Chercher un véhicule', 'Search a vehicle'), placeholder = 'sultan', default = m.query })
                    m.query = q and q:lower() or nil
                end },
            }
            if m.query and m.query ~= '' then
                items[#items + 1] = sep(L('Résultats', 'Results'))
                local n = 0
                for _, e in ipairs(vehIndex.all) do
                    if e.model:find(m.query, 1, true) or e.label:lower():find(m.query, 1, true) then
                        items[#items + 1] = vehModelItem(e)
                        n = n + 1
                        if n >= 150 then break end
                    end
                end
                if n == 0 then items[#items + 1] = info(L('Aucun résultat', 'No result'), '') end
            end
            items[#items + 1] = sep(('%d %s'):format(#vehIndex.all, L('véhicules', 'vehicles')))
            for cls = 0, 22 do
                local l = vehIndex.classes[cls]
                if l and #l > 0 then
                    items[#items + 1] = { type = 'sub', label = CLASS[cls] or tostring(cls), icon = 'car', w = 2, right = tostring(#l), menu = function() return vehClassMenu(cls) end }
                end
            end
            return items
        end
    }
end

local COLORS
Dev.OnLocale(function() COLORS = {
    { L('Noir', 'Black'), 0 }, { L('Blanc', 'White'), 111 }, { L('Gris', 'Grey'), 4 }, { L('Rouge', 'Red'), 27 },
    { L('Bleu', 'Blue'), 64 }, { L('Vert', 'Green'), 53 }, { L('Jaune', 'Yellow'), 88 }, { 'Orange', 38 },
    { L('Rose', 'Pink'), 135 }, { L('Violet', 'Purple'), 145 }, { L('Noir mat', 'Matte black'), 12 }, { 'Chrome', 120 },
} end)

local function vehExtrasMenu(veh)
    return {
        title = 'Extras', subtitle = L('Entrée = activer / désactiver', 'Enter = toggle'), icon = 'plus', tint = TINT.veh,
        build = function()
            local items = {}
            for id = 0, 20 do
                if DoesExtraExist(veh, id) then
                    items[#items + 1] = { type = 'check', label = 'Extra ' .. id, icon = 'plus', w = 2, checked = IsVehicleExtraTurnedOn(veh, id),
                        onToggle = function(v) Dev.Control(veh) SetVehicleExtra(veh, id, not v) end }
                end
            end
            if #items == 0 then items[1] = info(L('Aucun extra sur ce véhicule', 'No extra on this vehicle'), '') end
            return items
        end
    }
end

function DevMenus.Vehicle()
    return {
        title = L('Véhicules', 'Vehicles'), subtitle = L('Spawn et outils', 'Spawn and tools'), icon = 'car', tint = TINT.veh,
        live = 600,
        build = function()
            local ped = PlayerPedId()
            local veh = GetVehiclePedIsIn(ped, false)
            local colorOpts = {}
            for i, c in ipairs(COLORS) do colorOpts[i] = c[1] end
            local items = {
                { label = L('Spawn par nom', 'Spawn by name'), icon = 'plus', w = 2, color = 'accent', action = function()
                    local m = Dev.Input({ title = L('Modèle du véhicule', 'Vehicle model'), placeholder = 'adder', default = Dev.lastVehicle })
                    if m then spawn(m:lower()) end
                end },
                { type = 'sub', label = L('Catalogue', 'Catalog'), icon = 'list', w = 2, menu = DevMenus.VehicleBrowser },
                { type = 'check', label = L('Supprimer l\'ancien', 'Delete previous'), icon = 'trash', w = 2, checked = F.deleteOld, onToggle = function(v) F.deleteOld = v end },
                { type = 'check', label = L('Spawn dedans', 'Spawn inside'), icon = 'user', w = 2, checked = F.spawnInside, onToggle = function(v) F.spawnInside = v end },
            }
            if #recentVeh > 0 then
                items[#items + 1] = { type = 'list', label = L('Récents', 'Recent'), icon = 'clock', options = recentVeh, value = 1,
                    desc = L('←→ choisir · Entrée spawn', '←→ pick · Enter spawn'), onSelect = function(v) spawn(recentVeh[v]) end }
            end
            if veh ~= 0 then
                local model = GetDisplayNameFromVehicleModel(GetEntityModel(veh)):lower()
                items[#items + 1] = sep(L('Véhicule actuel', 'Current vehicle'))
                items[#items + 1] = info(model, ('%s · %d km/h · %d%% %s · %d%% %s'):format(
                    GetVehicleNumberPlateText(veh), math.floor(GetEntitySpeed(veh) * 3.6),
                    math.floor(GetVehicleEngineHealth(veh) / 10), L('moteur', 'engine'),
                    math.floor(GetVehicleFuelLevel(veh)), L('essence', 'fuel')))
                local liveries = GetVehicleLiveryCount(veh)
                local livOpts = {}
                if liveries > 0 then for i = 1, liveries do livOpts[i] = tostring(i - 1) end end
                local tail = {
                    { label = L('Réparer', 'Repair'), icon = 'wrench', w = 2, action = function() Dev.RepairVehicle(veh) Dev.Notify('ok', L('Réparé', 'Repaired')) end },
                    { label = L('Laver', 'Wash'), icon = 'sparkle', w = 2, action = function() SetVehicleDirtLevel(veh, 0.0) WashDecalsFromVehicle(veh, 1.0) end },
                    { label = L('Retourner', 'Flip'), icon = 'up', w = 2, action = function()
                        Dev.Control(veh)
                        local r = GetEntityRotation(veh, 2)
                        SetEntityRotation(veh, 0.0, 0.0, r.z, 2, true)
                        SetVehicleOnGroundProperly(veh)
                    end },
                    { label = L('Perf. max', 'Max perf'), icon = 'bolt', w = 2, action = function() Dev.MaxTune(veh) Dev.Notify('ok', L('Moteur, freins, boîte, suspension, turbo au max', 'Engine, brakes, gearbox, suspension, turbo maxed')) end },
                    { label = L('Plein d\'essence', 'Refuel'), icon = 'fuel', w = 2, action = function() Dev.SetFuel(veh, 100.0) Dev.Notify('ok', L('Plein fait', 'Refueled')) end },
                    { label = L('Donner les clés', 'Give keys'), icon = 'key', w = 2, action = function() Dev.GiveKeys(veh) Dev.Notify('ok', L('Clés données', 'Keys given')) end },
                    { type = 'check', label = L('Moteur', 'Engine'), icon = 'power', w = 2, checked = GetIsVehicleEngineRunning(veh),
                      onToggle = function(v) SetVehicleEngineOn(veh, v, true, true) end },
                    { type = 'check', label = L('Invincible', 'Godmode'), icon = 'shield', w = 2, checked = F.vehgod, onToggle = F.SetVehGod },
                    { type = 'list', label = L('Portes', 'Doors'), icon = 'door', options = { L('Tout ouvrir', 'Open all'), L('Tout fermer', 'Close all'), L('Capot', 'Hood'), L('Coffre', 'Trunk') }, value = 1,
                      onSelect = function(v)
                        Dev.Control(veh)
                        if v == 1 then for d = 0, 5 do SetVehicleDoorOpen(veh, d, false, false) end
                        elseif v == 2 then SetVehicleDoorsShut(veh, false)
                        else
                            local d = v == 3 and 4 or 5
                            if GetVehicleDoorAngleRatio(veh, d) > 0.1 then SetVehicleDoorShut(veh, d, false) else SetVehicleDoorOpen(veh, d, false, false) end
                        end
                      end },
                    { type = 'list', label = L('Couleur', 'Color'), icon = 'paint', options = colorOpts, value = 1,
                      onChange = function(v) Dev.Control(veh) SetVehicleColours(veh, COLORS[v][2], COLORS[v][2]) end },
                }
                for _, t in ipairs(tail) do items[#items + 1] = t end
                if liveries > 0 then
                    items[#items + 1] = { type = 'list', label = 'Livery', icon = 'paint', options = livOpts, value = math.max(1, GetVehicleLivery(veh) + 1), noKeep = true,
                        onChange = function(v) Dev.Control(veh) SetVehicleLivery(veh, v - 1) end }
                end
                items[#items + 1] = { type = 'check', label = 'Neons', icon = 'bulb', w = 2, checked = IsVehicleNeonLightEnabled(veh, 0),
                    onToggle = function(v) for i = 0, 3 do SetVehicleNeonLightEnabled(veh, i, v) end SetVehicleNeonLightsColour(veh, 0, 150, 255) end }
                items[#items + 1] = { type = 'sub', label = 'Extras', icon = 'plus', w = 2, menu = function() return vehExtrasMenu(veh) end }
                items[#items + 1] = { label = L('Plaque', 'Plate'), icon = 'edit', w = 2, action = function()
                    local p = Dev.Input({ title = L('Plaque (8 max)', 'Plate (8 max)'), default = GetVehicleNumberPlateText(veh) })
                    if p then Dev.Control(veh) SetVehicleNumberPlateText(veh, p:sub(1, 8)) end
                end }
                items[#items + 1] = { label = L('Copier modèle', 'Copy model'), icon = 'copy', w = 2, action = function() Dev.Copy(model) end }
                items[#items + 1] = { label = L('Copier les props (JSON)', 'Copy props (JSON)'), icon = 'code', w = 2,
                    desc = L('Propriétés ESX / QB du véhicule (mods, couleurs, plaque…)', 'ESX / QB vehicle properties (mods, colors, plate…)'),
                    action = function() Dev.Copy(json.encode(Dev.VehicleProps(veh)), L('Props copiées', 'Props copied')) end }
                items[#items + 1] = { label = L('Supprimer', 'Delete'), icon = 'trash', w = 2, color = 'red', action = function()
                    Dev.DeleteEntity(veh) Dev.Notify('ok', L('Véhicule supprimé', 'Vehicle deleted'))
                end }
            else
                items[#items + 1] = sep(L('Véhicule proche', 'Nearby vehicle'))
                items[#items + 1] = { label = L('Réparer le plus proche', 'Repair nearest'), icon = 'wrench', w = 2, action = function()
                    local v = Dev.CurrentVehicle(true) if v then Dev.RepairVehicle(v) Dev.Notify('ok', L('Réparé', 'Repaired')) end
                end }
                items[#items + 1] = { label = L('Supprimer le plus proche', 'Delete nearest'), icon = 'trash', w = 2, color = 'red', action = function()
                    local v = Dev.CurrentVehicle(true) if v then Dev.DeleteEntity(v) Dev.Notify('ok', L('Véhicule supprimé', 'Vehicle deleted')) end
                end }
                items[#items + 1] = { label = L('Entrer dans le plus proche', 'Enter nearest'), icon = 'car', action = function()
                    local v = Dev.CurrentVehicle(true)
                    if v then
                        local seat = IsVehicleSeatFree(v, -1) and -1 or -2
                        TaskWarpPedIntoVehicle(PlayerPedId(), v, seat)
                    end
                end }
            end
            return items
        end
    }
end

-------------------------------------------------------------------------------
-- Création : freecam, props, animations, vêtements
-------------------------------------------------------------------------------
local COMPONENTS, PROPS
Dev.OnLocale(function() COMPONENTS = {
    { 1, L('Masque', 'Mask') }, { 2, L('Cheveux', 'Hair') }, { 3, L('Bras / torse', 'Arms / torso') }, { 4, L('Pantalon', 'Legs') },
    { 5, L('Sac', 'Bag') }, { 6, L('Chaussures', 'Shoes') }, { 7, L('Accessoire', 'Accessory') }, { 8, L('T-shirt', 'Undershirt') },
    { 9, L('Gilet', 'Vest') }, { 10, L('Décals', 'Decals') }, { 11, L('Haut', 'Top') }, { 0, L('Visage', 'Face') }
}
PROPS = { { 0, L('Chapeau', 'Hat') }, { 1, L('Lunettes', 'Glasses') }, { 2, L('Oreilles', 'Ears') }, { 6, L('Montre', 'Watch') }, { 7, L('Bracelet', 'Bracelet') } } end)

function DevMenus.Clothing()
    local st = { kind = 1, slot = 11 }
    return {
        title = L('Testeur de vêtements', 'Clothing tester'), subtitle = L('Drawables et textures en direct', 'Live drawables and textures'), icon = 'shirt', tint = TINT.create,
        build = function()
            local ped = PlayerPedId()
            local list = st.kind == 1 and COMPONENTS or PROPS
            local idx = 1
            for i, c in ipairs(list) do if c[1] == st.slot then idx = i end end
            local id = list[idx][1]
            st.slot = id
            local slotOpts = {}
            for i, c in ipairs(list) do slotOpts[i] = ('%d · %s'):format(c[1], c[2]) end
            local d, maxD, t, maxT
            if st.kind == 1 then
                d = GetPedDrawableVariation(ped, id)
                maxD = GetNumberOfPedDrawableVariations(ped, id) - 1
                t = GetPedTextureVariation(ped, id)
                maxT = math.max(0, GetNumberOfPedTextureVariations(ped, id, d) - 1)
            else
                d = GetPedPropIndex(ped, id)
                maxD = GetNumberOfPedPropDrawableVariations(ped, id) - 1
                t = math.max(0, GetPedPropTextureIndex(ped, id))
                maxT = d >= 0 and math.max(0, GetNumberOfPedPropTextureVariations(ped, id, d) - 1) or 0
            end
            local function apply(dd, tt)
                if st.kind == 1 then SetPedComponentVariation(ped, id, dd, tt, 0)
                elseif dd < 0 then ClearPedProp(ped, id)
                else SetPedPropIndex(ped, id, dd, tt, true) end
            end
            local code = st.kind == 1
                and ('SetPedComponentVariation(ped, %d, %d, %d, 0)'):format(id, d, t)
                or ('SetPedPropIndex(ped, %d, %d, %d, true)'):format(id, d, t)
            return {
                { type = 'list', label = 'Type', icon = 'list', options = { L('Composants', 'Components'), L('Accessoires (props)', 'Props') }, value = st.kind, noKeep = true,
                  onChange = function(v) st.kind = v st.slot = v == 1 and 11 or 0 end },
                { type = 'list', label = L('Emplacement', 'Slot'), icon = 'tag', options = slotOpts, value = idx, noKeep = true,
                  onChange = function(v) st.slot = list[v][1] end },
                { type = 'slider', label = 'Drawable', icon = 'shirt', value = d, min = st.kind == 1 and 0 or -1, max = math.max(0, maxD), step = 1, noKeep = true,
                  format = function(v) return ('%d / %d'):format(v, maxD) end,
                  onChange = function(v) apply(v, 0) end },
                { type = 'slider', label = 'Texture', icon = 'paint', value = t, min = 0, max = maxT, step = 1, noKeep = true,
                  format = function(v) return ('%d / %d'):format(v, maxT) end,
                  onChange = function(v) apply(d, v) end },
                { label = L('Drawable précis', 'Exact drawable'), icon = 'edit', w = 2, action = function()
                    local v = Dev.Input({ title = 'Drawable (0 - ' .. maxD .. ')', default = tostring(d), numeric = true })
                    if v then apply(math.floor(v), 0) end
                end },
                { label = L('Copier le code', 'Copy code'), icon = 'code', w = 2, desc = code, action = function() Dev.Copy(code) end },
                { label = L('Tout copier (JSON)', 'Copy all (JSON)'), icon = 'copy', w = 2, action = function()
                    local out = { components = {}, props = {} }
                    for c = 0, 11 do out.components[#out.components + 1] = { c, GetPedDrawableVariation(ped, c), GetPedTextureVariation(ped, c) } end
                    for _, p in ipairs(PROPS) do out.props[#out.props + 1] = { p[1], GetPedPropIndex(ped, p[1]), GetPedPropTextureIndex(ped, p[1]) } end
                    Dev.Copy(json.encode(out), L('Tenue copiée', 'Outfit copied'))
                end },
                { label = L('Recharger le skin', 'Reload skin'), icon = 'refresh', w = 2, action = reloadSkin },
            }
        end
    }
end

local ANIM_FLAGS
Dev.OnLocale(function() ANIM_FLAGS = { { L('Boucle', 'Loop'), 1 }, { L('Haut du corps', 'Upper body'), 48 }, { L('Boucle + haut', 'Loop + upper'), 49 }, { L('Une fois', 'Once'), 0 }, { L('Figer à la fin', 'Hold last frame'), 2 } } end)

function DevMenus.Anims()
    local st = { dict = 'amb@world_human_clipboard@male@idle_a', anim = 'idle_c', flag = 1 }
    local function play()
        if Dev.PlayAnim(st.dict, st.anim, ANIM_FLAGS[st.flag][2]) then
            local key = st.dict .. ' ' .. st.anim
            for i = #recentAnims, 1, -1 do if recentAnims[i] == key then table.remove(recentAnims, i) end end
            table.insert(recentAnims, 1, key)
            while #recentAnims > 8 do table.remove(recentAnims) end
            kvpSet('recentanims', recentAnims)
        end
    end
    return {
        title = L('Animations', 'Animations'), subtitle = L('Tester dict / anim / scénarios', 'Test dict / anim / scenarios'), icon = 'run', tint = TINT.create,
        build = function()
            local fOpts = {}
            for i, f in ipairs(ANIM_FLAGS) do fOpts[i] = ('%s (%d)'):format(f[1], f[2]) end
            local items = {
                { label = 'Dict', icon = 'edit', right = st.dict, action = function()
                    local v = Dev.Input({ title = L('Dictionnaire', 'Dictionary'), default = st.dict }) if v then st.dict = v end
                end },
                { label = 'Anim', icon = 'edit', right = st.anim, action = function()
                    local v = Dev.Input({ title = 'Animation', default = st.anim }) if v then st.anim = v end
                end },
                { type = 'list', label = 'Flag', icon = 'tag', options = fOpts, value = st.flag, onChange = function(v) st.flag = v end },
                { label = L('Jouer', 'Play'), icon = 'play', w = 2, color = 'accent', action = play },
                { label = L('Arrêter', 'Stop'), icon = 'stop', w = 2, action = Dev.StopAnim },
                { label = L('Copier le code', 'Copy code'), icon = 'code', action = function()
                    Dev.Copy(("TaskPlayAnim(ped, '%s', '%s', 8.0, -8.0, -1, %d, 0, false, false, false)"):format(st.dict, st.anim, ANIM_FLAGS[st.flag][2]))
                end },
            }
            if #recentAnims > 0 then
                items[#items + 1] = sep(L('Récentes', 'Recent'))
                for _, key in ipairs(recentAnims) do
                    local dict, anim = key:match('^(%S+) (%S+)$')
                    if dict then
                        items[#items + 1] = { label = anim, right = dict, icon = 'run', action = function() st.dict, st.anim = dict, anim play() end }
                    end
                end
            end
            items[#items + 1] = sep(L('Scénarios', 'Scenarios'))
            for _, s in ipairs(Config.Scenarios) do
                items[#items + 1] = { label = s:gsub('WORLD_HUMAN_', ''):gsub('_', ' '):lower(), icon = 'user', w = 2, desc = s, action = function()
                    ClearPedTasksImmediately(PlayerPedId())
                    TaskStartScenarioInPlace(PlayerPedId(), s, 0, true)
                end }
            end
            return items
        end
    }
end

local function propMenu(i)
    local p = Dev.props[i]
    return {
        title = p.model, subtitle = L('Prop posé', 'Placed prop'), icon = 'cube', tint = TINT.create,
        build = function()
            if not DoesEntityExist(p.obj) then return { info(L('Ce prop n\'existe plus', 'This prop no longer exists'), '') } end
            return {
                { label = L('Copier le code', 'Copy code'), icon = 'code', action = function() Dev.Copy(Dev.PropCode(p.model, p.obj)) end },
                { label = L('Y aller', 'Go to'), icon = 'pin', w = 2, action = function()
                    local c = GetEntityCoords(p.obj) Dev.Teleport(c.x, c.y, c.z + 1.0, nil, false)
                end },
                { label = L('Supprimer', 'Delete'), icon = 'trash', w = 2, color = 'red', action = function()
                    DeleteEntity(p.obj) table.remove(Dev.props, i) Dev.Pop()
                end },
            }
        end
    }
end

function DevMenus.Create()
    return {
        title = L('Création', 'Creation'), subtitle = L('Freecam, props, anims, vêtements', 'Freecam, props, anims, clothing'), icon = 'cube', tint = TINT.create,
        build = function()
            local items = {
                sep('Freecam'),
                { type = 'check', label = 'Freecam', icon = 'camera', w = 2, checked = F.freecam, onToggle = F.SetFreecam,
                  desc = L('WASD + souris, E/Q hauteur, molette = FOV. Idéal pour les captures.', 'WASD + mouse, E/Q height, wheel = FOV. Great for screenshots.') },
                { type = 'check', label = L('Cacher le HUD', 'Hide HUD'), icon = 'eyeoff', w = 2, checked = F.hideHud, onToggle = F.SetHideHud },
                { type = 'slider', label = L('Vitesse freecam', 'Freecam speed'), icon = 'speed', value = F.freecamSpeed, min = 0.1, max = 5.0, step = 0.1,
                  format = function(v) return ('x%.1f'):format(v) end, onChange = function(v) F.freecamSpeed = v end },
                { label = L('Copier la caméra', 'Copy camera'), icon = 'copy', disabled = not F.freecam, action = function()
                    local s = F.FreecamInfo() if s then Dev.Copy(s) end
                end },
                sep('Props'),
                { type = 'sub', label = L('Attache sur un os', 'Attach to bone'), icon = 'user', color = 'accent', menu = DevMenus.Attach,
                  desc = L('Téléphone, tablette, café… Colle un prop à la main, la tête, le dos… règle-le en direct et copie le code', 'Stick a prop to the hand, head, back… tune it live and copy the code') },
                { label = L('Placer un prop', 'Place a prop'), icon = 'cube', w = 2, color = 'accent', action = function()
                    local m = Dev.Input({ title = L('Modèle du prop', 'Prop model'), placeholder = 'prop_bench_01a', default = Dev.lastProp })
                    if m then Dev.lastProp = m Dev.PlaceProp(m) end
                end },
                { type = 'list', label = L('Rapide', 'Quick'), icon = 'list', w = 2, options = Config.Props, value = 1,
                  onSelect = function(v) Dev.lastProp = Config.Props[v] Dev.PlaceProp(Config.Props[v]) end },
            }
            if #Dev.props > 0 then
                for i, p in ipairs(Dev.props) do
                    items[#items + 1] = { type = 'sub', label = p.model, icon = 'cube', right = '#' .. i, menu = function() return propMenu(i) end }
                end
                items[#items + 1] = { label = L('Supprimer tous mes props', 'Delete all my props'), icon = 'trash', color = 'red', action = Dev.DeleteProps }
            end
            items[#items + 1] = sep(L('Outils de création', 'Creation tools'))
            items[#items + 1] = { type = 'sub', label = L('Créateur de zones', 'Zone creator'), icon = 'map', w = 2, menu = DevMenus.Zone,
                right = #F.zone.points > 0 and (#F.zone.points .. ' pts') or nil,
                desc = L('Pose des points et copie le code ox_lib ou PolyZone', 'Place points and copy ox_lib or PolyZone code') }
            items[#items + 1] = { type = 'sub', label = L('PNJ de test', 'Test NPCs'), icon = 'users', w = 2, menu = DevMenus.Peds,
                right = #Dev.peds > 0 and tostring(#Dev.peds) or nil }
            items[#items + 1] = { type = 'sub', label = L('Particules', 'Particles'), icon = 'sparkle', w = 2, menu = DevMenus.Ptfx }
            items[#items + 1] = { type = 'sub', label = L('Blips & markers', 'Blips & markers'), icon = 'pin', w = 2, menu = DevMenus.Blips,
                desc = L('Choisis sprite, couleur, taille : aperçu en direct, puis copie le code', 'Pick sprite, color, scale: live preview, then copy the code') }
            items[#items + 1] = { type = 'sub', label = L('Animations', 'Animations'), icon = 'run', w = 2, menu = DevMenus.Anims }
            items[#items + 1] = { type = 'sub', label = L('Vêtements', 'Clothing'), icon = 'shirt', w = 2, menu = DevMenus.Clothing }
            return items
        end
    }
end

-------------------------------------------------------------------------------
-- Créateur de zones / PNJ / particules (v2.1)
-------------------------------------------------------------------------------
function DevMenus.Zone()
    return {
        title = L('Créateur de zones', 'Zone creator'), subtitle = 'ox_lib · PolyZone', icon = 'map', tint = TINT.create,
        live = 500,
        build = function()
            local Z = F.zone
            local n = #Z.points
            local function copy(kind)
                local code = Dev.ZoneCode(kind)
                if not code then Dev.Notify('err', L('Il faut au moins 3 points', 'At least 3 points needed')) return end
                Dev.Copy(code, L('Code de la zone copié', 'Zone code copied'))
            end
            return {
                { type = 'check', label = L('Mode création', 'Creation mode'), icon = 'edit', w = 2, checked = Z.active,
                  desc = L('E ajoute un point (tes pieds, ou le point visé si le laser est actif) · G retire le dernier', 'E adds a point (your feet, or the aimed point if the laser is on) · G removes the last'),
                  onToggle = function(v) if v then Dev.ZoneStart() else Dev.ZoneStop() end end },
                { type = 'check', label = L('Laser (point visé)', 'Laser (aimed point)'), icon = 'target', w = 2, checked = F.laser, onToggle = function(v) F.laser = v end },
                info(L('Points', 'Points'), tostring(n)),
                { type = 'slider', label = L('Hauteur', 'Height'), icon = 'up', value = Z.thickness, min = 0.5, max = 30.0, step = 0.5,
                  format = function(v) return ('%.1f m'):format(v) end, onChange = function(v) Z.thickness = v end },
                { label = L('Ajouter ici', 'Add here'), icon = 'plus', w = 2, action = function() Dev.ZoneAdd() end },
                { label = L('Retirer le dernier', 'Remove last'), icon = 'minus', w = 2, disabled = n == 0, action = Dev.ZoneUndo },
                sep(L('Copier', 'Copy')),
                { label = 'ox_lib (lib.zones.poly)', icon = 'copy', w = 2, color = 'accent', disabled = n < 3, action = function() copy('ox') end },
                { label = 'PolyZone', icon = 'copy', w = 2, disabled = n < 3, action = function() copy('polyzone') end },
                { label = L('Liste de vec3', 'vec3 list'), icon = 'copy', w = 2, disabled = n == 0, action = function()
                    Dev.Copy(Dev.ZoneCode('points') or '', L('Points copiés', 'Points copied'))
                end },
                { label = L('Tout effacer', 'Clear all'), icon = 'trash', w = 2, color = 'red', disabled = n == 0, action = function()
                    if Dev.Confirm(L('Effacer la zone', 'Clear zone'), L('Effacer tous les points ?', 'Clear all points?'), true) then Dev.ZoneClear() end
                end },
            }
        end,
    }
end

function DevMenus.Peds()
    return {
        title = L('PNJ de test', 'Test NPCs'), subtitle = L('Visibles par toi seulement', 'Only visible to you'), icon = 'users', tint = TINT.create,
        build = function(m)
            m.freeze = m.freeze ~= false
            local items = {
                { type = 'check', label = L('Figé sur place', 'Frozen in place'), icon = 'stop', checked = m.freeze, onToggle = function(v) m.freeze = v end },
                { label = L('Ped par nom', 'Ped by name'), icon = 'edit', w = 2, color = 'accent', action = function()
                    local p = Dev.Input({ title = L('Modèle du ped', 'Ped model'), placeholder = 'a_m_y_business_01', default = Dev.lastPed })
                    if p then Dev.lastPed = p Dev.SpawnPed(p, m.freeze) end
                end },
                { type = 'list', label = L('Rapide', 'Quick'), icon = 'list', w = 2, options = Config.Peds, value = 1,
                  onSelect = function(v) Dev.SpawnPed(Config.Peds[v], m.freeze) end },
            }
            if #Dev.peds > 0 then
                items[#items + 1] = sep(L('Mes PNJ', 'My NPCs'))
                for i, p in ipairs(Dev.peds) do
                    items[#items + 1] = { label = p.model, icon = 'user', right = '#' .. i, desc = L('Entrée = copier ses coords', 'Enter = copy its coords'),
                        action = function()
                            if DoesEntityExist(p.ped) then Dev.Copy(Fmt.v4(GetEntityCoords(p.ped), GetEntityHeading(p.ped))) end
                        end }
                end
                items[#items + 1] = { label = L('Supprimer tous mes PNJ', 'Delete all my NPCs'), icon = 'trash', color = 'red', action = Dev.DeletePeds }
            end
            return items
        end
    }
end

function DevMenus.Ptfx()
    return {
        title = L('Particules', 'Particles'), subtitle = L('Tester un effet (local)', 'Test an effect (local)'), icon = 'sparkle', tint = TINT.create,
        build = function(m)
            m.loop = m.loop or false
            m.scale = m.scale or 1.0
            local presets = {}
            for i, p in ipairs(Config.Particles) do presets[i] = p[2] end
            return {
                { type = 'check', label = L('En boucle', 'Looped'), icon = 'refresh', w = 2, checked = m.loop, onToggle = function(v) m.loop = v end },
                { type = 'slider', label = L('Taille', 'Scale'), icon = 'radius', w = 2, value = m.scale, min = 0.1, max = 5.0, step = 0.1,
                  format = function(v) return ('x%.1f'):format(v) end, onChange = function(v) m.scale = v end },
                { label = L('Effet par nom', 'Effect by name'), icon = 'edit', color = 'accent',
                  desc = L('Asset puis nom de l\'effet. Joué devant toi, ou au point visé si le laser est actif.', 'Asset then effect name. Played in front of you, or at the aimed point if the laser is on.'),
                  action = function()
                    local d = Dev.Input({ title = L('Asset (dictionnaire)', 'Asset (dictionary)'), placeholder = 'core', default = Dev.lastPtfxDict })
                    if not d then return end
                    local n = Dev.Input({ title = L('Nom de l\'effet', 'Effect name'), placeholder = 'exp_grd_bzgas_smoke', default = Dev.lastPtfxName })
                    if not n then return end
                    Dev.lastPtfxDict, Dev.lastPtfxName = d, n
                    Dev.PlayPtfx(d, n, m.loop, m.scale)
                end },
                { type = 'list', label = L('Rapide', 'Quick'), icon = 'list', options = presets, value = 1,
                  onSelect = function(v) local p = Config.Particles[v] Dev.PlayPtfx(p[1], p[2], m.loop, m.scale) end },
                { label = L('Copier le code', 'Copy code'), icon = 'copy', w = 2, disabled = not Dev.lastPtfxDict, action = function()
                    Dev.Copy(("UseParticleFxAssetNextCall('%s')\nStartParticleFxLoopedAtCoord('%s', x, y, z, 0.0, 0.0, 0.0, %.1f, false, false, false, false)")
                        :format(Dev.lastPtfxDict, Dev.lastPtfxName, m.scale), L('Code copié', 'Code copied'))
                end },
                { label = L('Arrêter les boucles', 'Stop loops'), icon = 'stop', w = 2, color = 'red', disabled = #Dev.ptfx == 0, action = Dev.StopPtfx },
            }
        end
    }
end

function DevMenus.Blips()
    return {
        title = L('Blips & markers', 'Blips & markers'), subtitle = L('Aperçu en direct + code', 'Live preview + code'), icon = 'pin', tint = TINT.create,
        onClose = function() F.blipT.preview = false Dev.BlipRefresh() F.markerT.preview = false end,
        build = function()
            local b, mk = F.blipT, F.markerT
            local cOpts = {}
            for i, c in ipairs(F.MarkerColors) do cOpts[i] = c[1] end
            local function upd() Dev.BlipRefresh() end
            return {
                sep('Blip'),
                { type = 'check', label = L('Aperçu sur la carte', 'Preview on the map'), icon = 'eye', w = 2, checked = b.preview,
                  desc = L('Le blip suit tes réglages en direct (minimap ou carte Échap)', 'The blip follows your settings live (minimap or Esc map)'),
                  onToggle = function(v) b.preview = v upd() end },
                { label = L('Nom', 'Name'), icon = 'edit', w = 2, right = b.name, action = function()
                    local n = Dev.Input({ title = L('Nom du blip', 'Blip name'), default = b.name })
                    if n then b.name = n upd() end
                end },
                { type = 'slider', label = 'Sprite', icon = 'pin', value = b.sprite, min = 1, max = 900, step = 1, noKeep = true,
                  desc = L('←→ (maintenir pour défiler) · Entrée = numéro précis', '←→ (hold to scroll) · Enter = exact number'),
                  onChange = function(v) b.sprite = v upd() end,
                  onSelect = function()
                    local n = Dev.Input({ title = 'Sprite', numeric = true, default = b.sprite })
                    if n then b.sprite = math.max(1, math.floor(n)) upd() end
                  end },
                { type = 'slider', label = L('Couleur', 'Color'), icon = 'paint', value = b.color, min = 0, max = 85, step = 1, noKeep = true,
                  onChange = function(v) b.color = v upd() end },
                { type = 'slider', label = L('Taille', 'Scale'), icon = 'radius', value = b.scale, min = 0.3, max = 2.0, step = 0.1, noKeep = true,
                  format = function(v) return ('%.1f'):format(v) end, onChange = function(v) b.scale = v upd() end },
                { type = 'check', label = L('Courte portée', 'Short range'), icon = 'radius', w = 2, checked = b.short, onToggle = function(v) b.short = v end },
                { label = L('Poser ici', 'Place here'), icon = 'plus', w = 2, action = function() Dev.BlipPlace() Dev.Notify('ok', L('Blip posé', 'Blip placed')) end },
                { label = L('Copier le code', 'Copy code'), icon = 'copy', w = 2, color = 'accent', action = function() Dev.Copy(Dev.BlipCode(), L('Code du blip copié', 'Blip code copied')) end },
                { label = L('Supprimer mes blips', 'Delete my blips'), icon = 'trash', w = 2, color = 'red', disabled = #Dev.blips == 0,
                  right = #Dev.blips > 0 and tostring(#Dev.blips) or nil, action = Dev.DeleteBlips },
                sep('Marker'),
                { type = 'check', label = L('Aperçu devant toi', 'Preview in front of you'), icon = 'eye', checked = mk.preview, onToggle = function(v) mk.preview = v end },
                { type = 'slider', label = 'Type', icon = 'cube', value = mk.type, min = 0, max = 43, step = 1, noKeep = true, onChange = function(v) mk.type = v end },
                { type = 'list', label = L('Couleur', 'Color'), icon = 'paint', options = cOpts, value = mk.color, noKeep = true, onChange = function(v) mk.color = v end },
                { type = 'slider', label = L('Opacité', 'Opacity'), icon = 'eye', value = mk.alpha, min = 20, max = 255, step = 5, noKeep = true, onChange = function(v) mk.alpha = v end },
                { type = 'slider', label = L('Largeur', 'Width'), icon = 'radius', value = mk.scale, min = 0.1, max = 10.0, step = 0.1, noKeep = true,
                  format = function(v) return ('%.1f'):format(v) end, onChange = function(v) mk.scale = v end },
                { type = 'slider', label = L('Hauteur', 'Height'), icon = 'up', value = mk.height, min = 0.1, max = 10.0, step = 0.1, noKeep = true,
                  format = function(v) return ('%.1f'):format(v) end, onChange = function(v) mk.height = v end },
                { type = 'check', label = L('Rebond', 'Bob'), icon = 'up', w = 2, checked = mk.bob, onToggle = function(v) mk.bob = v end },
                { type = 'check', label = L('Rotation', 'Rotate'), icon = 'refresh', w = 2, checked = mk.rotate, onToggle = function(v) mk.rotate = v end },
                { type = 'check', label = L('Face à la caméra', 'Face camera'), icon = 'camera', w = 2, checked = mk.face, onToggle = function(v) mk.face = v end },
                { label = L('Copier le code', 'Copy code'), icon = 'copy', w = 2, color = 'accent', action = function() Dev.Copy(Dev.MarkerCode(), L('Code du marker copié', 'Marker code copied')) end },
            }
        end
    }
end

function DevMenus.CopyHistory()
    return {
        title = L('Historique des copies', 'Copy history'), subtitle = L('20 dernières', 'Last 20'), icon = 'copy', tint = TINT.tools,
        build = function()
            local items = {}
            for _, t in ipairs(Dev.copyHistory) do
                local short = t:gsub('\n', ' ⏎ ')
                if #short > 60 then short = short:sub(1, 57) .. '…' end
                items[#items + 1] = { label = short, icon = 'copy', desc = #t > 60 and t or nil, action = function() Dev.Copy(t) end }
            end
            if #items == 0 then items[1] = info(L('Rien copié pour l\'instant', 'Nothing copied yet'), '') end
            return items
        end
    }
end

-------------------------------------------------------------------------------
-- Outils dev
-------------------------------------------------------------------------------
local function parseArgs(text)
    if not text or text == '' then return {} end
    local ok, v = pcall(json.decode, '[' .. text .. ']')
    if ok and type(v) == 'table' then return v end
    return { text }
end

function DevMenus.Tools()
    return {
        title = L('Outils dev', 'Dev tools'), subtitle = L('Debug, entités, events', 'Debug, entities, events'), icon = 'terminal', tint = TINT.tools,
        build = function()
            return {
                { type = 'check', label = L('Overlay coords', 'Coords overlay'), icon = 'pin', w = 2, checked = F.coords, onToggle = function(v) F.coords = v end },
                { type = 'check', label = L('Laser de visée', 'Aim laser'), icon = 'target', w = 2, checked = F.laser,
                  desc = L('E copier coords · G copier modèle · H supprimer l\'entité', 'E copy coords · G copy model · H delete entity'),
                  onToggle = function(v) F.laser = v end },
                { type = 'check', label = L('Étiquettes entités', 'Entity labels'), icon = 'tag', w = 2, checked = F.entities, onToggle = function(v) F.entities = v end },
                { type = 'check', label = L('Cacher le HUD', 'Hide HUD'), icon = 'eyeoff', w = 2, checked = F.hideHud, onToggle = F.SetHideHud },
                { type = 'slider', label = L('Rayon des étiquettes', 'Label radius'), icon = 'radius', value = F.entityRadius, min = 5, max = 100, step = 5,
                  format = function(v) return v .. ' m' end, onChange = function(v) F.entityRadius = v end },
                { type = 'check', label = L('Règle (mesure)', 'Ruler (measure)'), icon = 'radius', w = 2, checked = F.measuring,
                  desc = L('Distance entre un point A et toi (ou le point visé). E = nouveau point A · G = copier', 'Distance between point A and you (or the aimed point). E = new point A · G = copy'),
                  onToggle = function(v) if v then Dev.MeasureStart() else Dev.MeasureStop() end end },
                { type = 'sub', label = L('Historique des copies', 'Copy history'), icon = 'copy', w = 2, menu = DevMenus.CopyHistory,
                  right = #Dev.copyHistory > 0 and tostring(#Dev.copyHistory) or nil },
                { label = L('Éditer l\'entité visée', 'Edit aimed entity'), icon = 'target', w = 2, color = 'accent',
                  desc = L('Vise un objet, un véhicule ou un PNJ puis Entrée (ou X avec le laser)', 'Aim at an object, vehicle or NPC then Enter (or X with the laser)'),
                  action = function() Dev.EditAimed() end },
                sep('Events'),
                { type = 'sub', label = L('Espion d\'events', 'Event spy'), icon = 'eye', color = 'accent', menu = DevMenus.Spy,
                  desc = L('Events reçus, events du jeu et state bags en direct', 'Live received events, game events and state bags'),
                  right = Dev.SpyActive and Dev.SpyActive() and 'ON' or nil },
                { label = L('Event client', 'Client event'), icon = 'bolt', w = 2,
                  desc = L('TriggerEvent local. Arguments en JSON : "abc", 12, true', 'Local TriggerEvent. JSON args: "abc", 12, true'),
                  action = function()
                    local n = Dev.Input({ title = L('Nom de l\'event client', 'Client event name'), placeholder = 'esx:showNotification', default = Dev.lastCEvent })
                    if not n then return end
                    Dev.lastCEvent = n
                    local a = Dev.Input({ title = L('Arguments (JSON, optionnel)', 'Arguments (JSON, optional)'), placeholder = '"Bonjour", 5' })
                    TriggerEvent(n, table.unpack(parseArgs(a)))
                    Dev.Notify('ok', 'TriggerEvent ' .. n)
                end },
                { label = L('Event serveur', 'Server event'), icon = 'server', w = 2,
                  desc = L('TriggerServerEvent. Arguments en JSON.', 'TriggerServerEvent. JSON arguments.'),
                  action = function()
                    local n = Dev.Input({ title = L('Nom de l\'event serveur', 'Server event name'), placeholder = 'my_resource:server:test', default = Dev.lastSEvent })
                    if not n then return end
                    Dev.lastSEvent = n
                    local a = Dev.Input({ title = L('Arguments (JSON, optionnel)', 'Arguments (JSON, optional)'), placeholder = '"abc", 12' })
                    TriggerServerEvent(n, table.unpack(parseArgs(a)))
                    Dev.Notify('ok', 'TriggerServerEvent ' .. n)
                end },
                { label = L('Commande', 'Command'), icon = 'terminal', w = 2, desc = L('Comme F8 / chat', 'Like F8 / chat'), action = function()
                    local cmd = Dev.Input({ title = L('Commande', 'Command'), placeholder = 'e sit', default = Dev.lastCmd })
                    if cmd then Dev.lastCmd = cmd ExecuteCommand((cmd:gsub('^/', ''))) end
                end },
                { label = L('Copier un hash', 'Copy a hash'), icon = 'hash', w = 2, action = function()
                    local m = Dev.Input({ title = L('Nom (modèle, arme, item…)', 'Name (model, weapon, item…)'), placeholder = 'prop_bench_01a' })
                    if m then Dev.Copy(('%s = %d (0x%08X)'):format(m, joaat(m), joaat(m) & 0xFFFFFFFF)) end
                end },
                sep(L('Infos', 'Info')),
                { label = L('Mon ID serveur', 'My server ID'), icon = 'user', w = 2, right = tostring(GetPlayerServerId(PlayerId())),
                  action = function() Dev.Copy(tostring(GetPlayerServerId(PlayerId()))) end },
                { label = L('Intérieur', 'Interior'), icon = 'home', w = 2, action = function()
                    local ped = PlayerPedId()
                    local int = GetInteriorFromEntity(ped)
                    if int == 0 then Dev.Notify('err', L('Pas dans un intérieur', 'Not in an interior')) return end
                    Dev.Copy(('interior %d · room %d'):format(int, GetRoomKeyFromEntity(ped)))
                end },
                { label = L('Modèle de mon ped', 'My ped model'), icon = 'user', w = 2, action = function()
                    local h = GetEntityModel(PlayerPedId())
                    Dev.Copy(('%d (0x%08X)'):format(h, h & 0xFFFFFFFF))
                end },
                { label = L('Arme en main', 'Weapon in hand'), icon = 'gun', w = 2, action = function()
                    local h = GetSelectedPedWeapon(PlayerPedId())
                    Dev.Copy(('%d (0x%08X)'):format(h, h & 0xFFFFFFFF))
                end },
            }
        end
    }
end

-------------------------------------------------------------------------------
-- Monde (local)
-------------------------------------------------------------------------------
function DevMenus.World()
    return {
        title = L('Monde', 'World'), subtitle = L('Effets locaux (juste pour toi)', 'Local effects (only for you)'), icon = 'cloud', tint = TINT.world,
        build = function()
            local wIdx = 1
            for i, w in ipairs(F.Weathers) do if w == F.weather then wIdx = i end end
            return {
                { type = 'check', label = L('Forcer l\'heure', 'Force time'), icon = 'clock', w = 2, checked = F.timeOverride, onToggle = function(v) F.timeOverride = v end },
                { type = 'check', label = L('Forcer la météo', 'Force weather'), icon = 'cloud', w = 2, checked = F.weatherOverride, onToggle = function(v) F.weatherOverride = v end },
                { type = 'slider', label = L('Heure', 'Hour'), icon = 'clock', value = F.hour, min = 0, max = 23, step = 1,
                  format = function(v) return ('%02d:%02d'):format(v, F.minute) end,
                  onChange = function(v) F.hour = v F.timeOverride = true end },
                { type = 'list', label = L('Météo', 'Weather'), icon = 'cloud', options = F.Weathers, value = wIdx,
                  onChange = function(v) F.weather = F.Weathers[v] F.weatherOverride = true end },
                { type = 'check', label = 'Blackout', icon = 'bulb', w = 2, checked = F.blackout, onToggle = F.SetBlackout },
                { label = L('Nettoyer (50 m)', 'Clear (50 m)'), icon = 'trash', w = 2, color = 'red',
                  desc = L('Supprime PNJ et véhicules vides autour de toi', 'Deletes NPCs and empty vehicles around you'),
                  action = function() Dev.Notify('ok', ('%d %s'):format(Dev.ClearArea(50.0), L('entité(s) supprimée(s)', 'entity(ies) deleted'))) end },
                sep(L('Vidéo & tests', 'Video & tests')),
                { type = 'slider', label = L('Vitesse du temps', 'Time speed'), icon = 'clock', value = F.timeScale, min = 0.1, max = 1.0, step = 0.1,
                  desc = L('Ralenti (local). 100 % = normal.', 'Slow motion (local). 100% = normal.'),
                  format = function(v) return math.floor(v * 100 + 0.5) .. ' %' end, onChange = function(v) F.timeScale = v end },
                { type = 'slider', label = L('Trafic et PNJ', 'Traffic & NPCs'), icon = 'car', value = F.density, min = 0.0, max = 1.0, step = 0.1,
                  desc = L('Densité locale. 0 % = rues vides (parfait pour filmer).', 'Local density. 0% = empty streets (great for filming).'),
                  format = function(v) return math.floor(v * 100 + 0.5) .. ' %' end, onChange = function(v) F.density = v end },
                { type = 'check', label = L('Vision nocturne', 'Night vision'), icon = 'eye', w = 2, checked = F.nightVision, onToggle = F.SetNightVision },
                { type = 'check', label = L('Vision thermique', 'Thermal vision'), icon = 'eye', w = 2, checked = F.thermal, onToggle = F.SetThermal },
            }
        end
    }
end

-------------------------------------------------------------------------------
-- Joueurs en ligne
-------------------------------------------------------------------------------
local playersCache

local function playerMenu(p)
    local pi
    return {
        title = ('[%d] %s'):format(p.id, p.name), subtitle = p.rp ~= p.name and p.rp or L('Joueur', 'Player'), icon = 'user', tint = TINT.players,
        onOpen = function() pi = Dev.Call('playerInfo', p.id) end,
        build = function(m)
            local items = {}
            if pi and pi.ok then
                items[#items + 1] = info('Job', jobText(pi.job))
                items[#items + 1] = info(L('Argent', 'Money'), ('%s · %s %s'):format(money(pi.cash), money(pi.bank), L('banque', 'bank')))
                items[#items + 1] = info(L('Vie / armure', 'Health / armor'), ('%d · %d · %d ms'):format(math.max(0, pi.health - 100), pi.armor, pi.ping))
            end
            local list = {
                sep(L('Déplacement', 'Movement')),
                { label = L('Aller vers', 'Go to'), icon = 'pin', w = 2, action = function()
                    local r = Dev.Call('gotoPlayer', p.id)
                    if result(r) then Dev.Teleport(r.coords.x, r.coords.y, r.coords.z, nil, false) end
                end },
                { label = L('Amener ici', 'Bring'), icon = 'down', w = 2, action = function() result(Dev.Call('bring', p.id), L('Joueur amené', 'Player brought')) end },
                { label = 'Spectate', icon = 'eye', w = 2, action = function()
                    local r = Dev.Call('gotoPlayer', p.id)
                    if result(r) then Dev.Spectate(p.id, r.coords, p.name) end
                end },
                { type = 'check', label = 'Freeze', icon = 'snow', w = 2, checked = m.frozen == true, onToggle = function(v)
                    if result(Dev.Call('freeze', p.id, v)) then m.frozen = v end
                end },
                sep(L('Santé', 'Health')),
                { label = L('Réanimer', 'Revive'), icon = 'revive', w = 2, action = function() result(Dev.Call('revive', p.id), L('Réanimé', 'Revived')) end },
                { label = L('Soigner', 'Heal'), icon = 'heart', w = 2, action = function() result(Dev.Call('heal', p.id), L('Soigné', 'Healed')) end },
                sep(L('Gestion', 'Management')),
                { type = 'sub', label = 'Job', icon = 'briefcase', w = 2, menu = function() return DevMenus.Job(p) end },
                { type = 'sub', label = L('Inventaire & argent', 'Inventory & money'), icon = 'cash', w = 2, menu = function() return DevMenus.Inventory(p) end },
                { type = 'sub', label = L('Donner une arme', 'Give a weapon'), icon = 'gun', w = 2, menu = function() return DevMenus.Weapons(p) end },
                { label = L('Ouvrir l\'inventaire', 'Open inventory'), icon = 'box', w = 2, action = function()
                    if result(Dev.Call('openInventory', p.id), nil, L('Inventaire non supporté', 'Inventory not supported')) then Dev.Close() end
                end },
                { label = L('Message privé', 'Private message'), icon = 'megaphone', w = 2, action = function()
                    local t = Dev.Input({ title = L('Message à ', 'Message to ') .. p.name, placeholder = L('Viens me voir au poste', 'Come see me') })
                    if t then result(Dev.Call('message', p.id, t), L('Message envoyé', 'Message sent')) end
                end },
                { label = L('Copier l\'ID', 'Copy ID'), icon = 'copy', w = 2, action = function() Dev.Copy(tostring(p.id)) end },
                { label = L('Copier la license', 'Copy license'), icon = 'copy', w = 2, action = function()
                    local ids = pi and pi.ids or {}
                    Dev.Copy(ids.license or ids.char or '?')
                end },
                { label = 'Kick', icon = 'logout', color = 'red', action = function()
                    local reason = Dev.Input({ title = L('Raison du kick', 'Kick reason'), placeholder = L('Raison', 'Reason') })
                    if not reason then return end
                    if Dev.Confirm('Kick', ('%s ?'):format(p.name), true) then
                        if result(Dev.Call('kick', p.id, reason), L('Joueur kické', 'Player kicked')) then Dev.Pop() end
                    end
                end },
            }
            for _, it in ipairs(list) do items[#items + 1] = it end
            return items
        end
    }
end

function DevMenus.Players()
    return {
        title = L('Joueurs en ligne', 'Online players'), subtitle = L('Gestion des joueurs', 'Player management'), icon = 'users', tint = TINT.players,
        onOpen = function() local r = Dev.Call('players') playersCache = r and r.list or {} end,
        build = function(m)
            local items = {
                { label = L('Actualiser', 'Refresh'), icon = 'refresh', w = 2, action = function()
                    local r = Dev.Call('players') playersCache = r and r.list or {}
                end },
                { label = L('Rechercher', 'Search'), icon = 'search', w = 2, right = m.query, action = function()
                    local q = Dev.Input({ title = L('Nom ou ID', 'Name or ID'), default = m.query })
                    m.query = q and q:lower() or nil
                end },
            }
            if Dev.IsSpectating() then
                items[#items + 1] = { label = L('Arrêter le spectate', 'Stop spectating'), icon = 'stop', color = 'red', action = Dev.StopSpectate }
            end
            if not playersCache then items[#items + 1] = info(L('Chargement…', 'Loading…'), '') return items end
            items[#items + 1] = sep(('%d %s'):format(#playersCache, L('joueur(s)', 'player(s)')))
            local me = GetPlayerServerId(PlayerId())
            for _, p in ipairs(playersCache) do
                local q = m.query
                if not q or q == '' or tostring(p.id) == q or p.name:lower():find(q, 1, true) or tostring(p.rp):lower():find(q, 1, true) then
                    items[#items + 1] = { type = 'sub', label = ('[%d] %s'):format(p.id, p.name),
                        right = p.id == me and L('toi', 'you') or (p.job or (p.ping .. ' ms')),
                        desc = p.rp ~= p.name and p.rp or nil,
                        icon = 'user', color = p.id == me and 'accent' or nil, menu = function() return playerMenu(p) end }
                end
            end
            return items
        end
    }
end

-------------------------------------------------------------------------------
-- Serveur & journal
-------------------------------------------------------------------------------
local function uptime(s)
    return ('%dh %02dm'):format(math.floor(s / 3600), math.floor(s % 3600 / 60))
end

local function logsMenu()
    local logs
    return {
        title = L('Journal staff', 'Staff log'), subtitle = L('80 dernières actions', 'Last 80 actions'), icon = 'list', tint = TINT.server,
        onOpen = function() local r = Dev.Call('logs') logs = r and r.list or {} end,
        build = function()
            if not logs then return { info(L('Chargement…', 'Loading…'), '') } end
            local items = { { label = L('Actualiser', 'Refresh'), icon = 'refresh', action = function() local r = Dev.Call('logs') logs = r and r.list or {} end } }
            for _, l in ipairs(logs) do
                items[#items + 1] = info(('%s · %s'):format(l.t, l.who), '', function() Dev.Copy(l.text) end, l.text)
                items[#items].right = l.text
            end
            if #logs == 0 then items[#items + 1] = info(L('Aucune action pour l\'instant', 'No action yet'), '') end
            return items
        end
    }
end

function DevMenus.Server()
    local s
    return {
        title = L('Serveur', 'Server'), subtitle = L('Infos, annonce, journal', 'Info, announcement, log'), icon = 'server', tint = TINT.server,
        onOpen = function() s = Dev.Call('serverInfo') end,
        build = function()
            if not s then return { info(L('Chargement…', 'Loading…'), '') } end
            return {
                info(L('Nom', 'Name'), s.hostname),
                info('Framework', ('%s · %s'):format(s.framework, s.inventory)),
                info(L('Joueurs', 'Players'), ('%d / %d'):format(s.players, s.maxPlayers)),
                info(L('Ressources démarrées', 'Started resources'), tostring(s.resources)),
                info(L('En ligne depuis', 'Uptime'), uptime(s.uptime)),
                info('Artifact · OneSync', ('%s · %s'):format(s.build, s.onesync)),
                sep(),
                { label = L('Annonce à tous', 'Announce to all'), icon = 'megaphone', w = 2, color = 'accent', action = function()
                    local t = Dev.Input({ title = L('Message de l\'annonce', 'Announcement message'), placeholder = L('Redémarrage dans 5 minutes', 'Restart in 5 minutes') })
                    if t then result(Dev.Call('announce', t), L('Annonce envoyée', 'Announcement sent')) end
                end },
                { type = 'sub', label = L('Journal staff', 'Staff log'), icon = 'list', w = 2, menu = logsMenu },
                { label = L('Véhicules vides (tout le serveur)', 'Empty vehicles (whole server)'), icon = 'trash', color = 'red',
                  disabled = not Dev.Can('cleanVehicles'), right = not Dev.Can('cleanVehicles') and L('rang trop bas', 'rank too low') or nil,
                  desc = L('Supprime tous les véhicules sans personne dedans, partout sur la map', 'Deletes every vehicle with nobody inside, everywhere on the map'),
                  action = function()
                    if not Dev.Confirm(L('Nettoyer le serveur', 'Clean the server'),
                        L('Supprimer TOUS les véhicules vides de la map ? Les véhicules garés des joueurs disparaîtront aussi.', 'Delete ALL empty vehicles on the map? Players\' parked vehicles will also disappear.'), true) then return end
                    local r = Dev.Call('cleanVehicles')
                    if result(r) then Dev.Notify('ok', ('%d %s'):format(r.count or 0, L('véhicule(s) supprimé(s)', 'vehicle(s) deleted'))) end
                  end },
                { label = L('Actualiser', 'Refresh'), icon = 'refresh', action = function() s = Dev.Call('serverInfo') end },
            }
        end
    }
end

-------------------------------------------------------------------------------
-- Paramètres
-------------------------------------------------------------------------------
local ACCENTS
Dev.OnLocale(function() ACCENTS = { { L('Bleu', 'Blue'), '#3d8bff' }, { 'Violet', '#8b5cf6' }, { 'Cyan', '#06b6d4' }, { L('Vert', 'Green'), '#22c55e' }, { 'Orange', '#f97316' }, { L('Rouge', 'Red'), '#ef4444' }, { L('Rose', 'Pink'), '#ec4899' } } end)
local settings = kvpGet('settings', { accent = 1, scale = 1.0, catColors = true })
if settings.catColors == nil then settings.catColors = true end
Dev.settings = settings

local function applySettings()
    SendNUIMessage({ action = 'settings', accent = (ACCENTS[settings.accent] or ACCENTS[1])[2], scale = settings.scale, catColors = settings.catColors })
end
CreateThread(function() Wait(800) applySettings() end)

function DevMenus.Settings()
    return {
        title = L('Paramètres', 'Settings'), subtitle = L('Apparence du menu', 'Menu appearance'), icon = 'gear', tint = TINT.settings,
        build = function()
            local aOpts = {}
            for i, a in ipairs(ACCENTS) do aOpts[i] = a[1] end
            return {
                { type = 'list', label = L('Langue', 'Language'), icon = 'globe', options = { 'Français', 'English' }, value = Dev.locale == 'en' and 2 or 1,
                  onChange = function(v)
                    Dev.locale = v == 2 and 'en' or 'fr'
                    SetResourceKvp('noname_dev:locale', Dev.locale)
                    Dev.RunLocaleHooks()
                    SendNUIMessage({ action = 'init', locale = Dev.locale })
                    Dev.stack = {}
                    Dev.Push(DevMenus.Root())
                    Dev.Push(DevMenus.Settings())
                  end },
                { type = 'list', label = L('Couleur', 'Accent'), icon = 'paint', options = aOpts, value = settings.accent,
                  onChange = function(v) settings.accent = v kvpSet('settings', settings) applySettings() end },
                { type = 'check', label = L('Couleur par catégorie', 'Per-category colors'), icon = 'paint', checked = settings.catColors,
                  onToggle = function(v) settings.catColors = v kvpSet('settings', settings) applySettings() end },
                { type = 'slider', label = L('Taille', 'Scale'), icon = 'radius', value = settings.scale, min = 0.7, max = 1.4, step = 0.05,
                  format = function(v) return math.floor(v * 100 + 0.5) .. ' %' end,
                  onChange = function(v) settings.scale = v kvpSet('settings', settings) applySettings() end },
                { label = L('Remettre en haut à gauche', 'Reset position'), icon = 'back', action = function() SendNUIMessage({ action = 'resetPos' }) end },
                info(L('Déplacer le menu', 'Move the menu'), Config.MouseKey, nil, L('Mode souris puis glisse l\'en-tête', 'Mouse mode then drag the header')),
                info(L('Raccourcis clavier', 'Keyboard shortcuts'), L('Échap › Touches › FiveM', 'Esc › Key Bindings › FiveM'), nil,
                    L('Échap > Paramètres > Raccourcis > FiveM, cherche « NoName Dev » : noclip, laser, coords, freecam, TP GPS, copier coords, soigner, réparer, rechercher, tout nettoyer, éditer l\'entité visée.',
                      'Esc > Settings > Key Bindings > FiveM, search "NoName Dev": noclip, laser, coords, freecam, TP waypoint, copy coords, heal, repair, search, clean all, edit aimed entity.')),
            }
        end
    }
end

-------------------------------------------------------------------------------
-- Accueil / root
-------------------------------------------------------------------------------
local function heroData()
    local p = Dev.profile or {}
    local ped = PlayerPedId()
    local hp = math.max(0, GetEntityHealth(ped) - 100) / math.max(1, GetEntityMaxHealth(ped) - 100)
    local job = p.job
    return {
        name = p.name or GetPlayerName(PlayerId()),
        player = p.player,
        id = GetPlayerServerId(PlayerId()),
        group = p.group,
        job = job and ('%s · %s'):format(job.label or job.name, job.gradeLabel or job.grade) or nil,
        cash = p.cash and money(p.cash) or nil,
        bank = p.bank and money(p.bank) or nil,
        health = math.floor(hp * 100),
        armor = GetPedArmour(ped),
        framework = (Dev.framework or ''):upper(),
        inventory = Dev.inventory == 'ox' and 'OX' or nil,
        players = p.players,
        labels = { cash = 'Cash', bank = L('Banque', 'Bank'), health = L('Vie', 'Health'), armor = L('Armure', 'Armor'), online = L('en ligne', 'online') }
    }
end

local function tile(label, icon, tint, menu, caption)
    return { type = 'sub', label = label, icon = icon, tint = tint, w = 2, caption = caption, menu = menu }
end

function DevMenus.Root()
    return {
        title = 'NoName Dev', subtitle = L('Menu développeur', 'Developer menu'), icon = 'code', _path = {}, isRoot = true,
        hero = heroData,
        live = 1000,
        build = function()
            local items = {
                { label = L('Rechercher…', 'Search…'), icon = 'search', w = 2, color = 'accent', noSearch = true,
                  desc = L('Tape un mot (ex. « répar », « vector ») · X sur n\'importe quoi = favori', 'Type a word (e.g. "repair", "vector") · X on anything = favorite'),
                  action = function() Dev.Search() end },
                { label = L('Tout nettoyer', 'Clean all'), icon = 'trash', w = 2, color = 'red',
                  desc = L('Enlève tout ce que tu as créé : props, PNJ, véhicule, blips, zones, effets, attache', 'Removes everything you created: props, NPCs, vehicle, blips, zones, FX, attach'),
                  action = function() Dev.CleanAll() end },
                { type = 'check', label = 'Noclip', icon = 'fly', w = 1, checked = F.noclip, onToggle = F.SetNoclip,
                  desc = L('WASD · E monter · Q descendre · Shift vite · Ctrl lent', 'WASD · E up · Q down · Shift fast · Ctrl slow') },
                { type = 'check', label = 'God', icon = 'shield', w = 1, checked = F.god, onToggle = F.SetGod, desc = 'Godmode' },
                { type = 'check', label = L('Invis.', 'Invis.'), icon = 'eye', w = 1, checked = F.invisible, onToggle = F.SetInvisible, desc = L('Invisible pour les autres', 'Invisible to others') },
                { type = 'check', label = 'Coords', icon = 'pin', w = 1, checked = F.coords, onToggle = function(v) F.coords = v end, desc = L('Coordonnées à l\'écran', 'On-screen coordinates') },
                { type = 'check', label = 'Laser', icon = 'target', w = 1, checked = F.laser, onToggle = function(v) F.laser = v end,
                  desc = L('Infos de ce que tu vises · E coords · G modèle · H supprimer', 'Info on what you aim · E coords · G model · H delete') },
                { type = 'check', label = 'Freecam', icon = 'camera', w = 1, checked = F.freecam, onToggle = F.SetFreecam, desc = L('Caméra libre (WASD + souris)', 'Free camera (WASD + mouse)') },
                { type = 'check', label = 'HUD', icon = 'eyeoff', w = 1, checked = F.hideHud, onToggle = F.SetHideHud, desc = L('Cacher tout le HUD (captures)', 'Hide the whole HUD (screenshots)') },
                { type = 'check', label = L('Labels', 'Labels'), icon = 'tag', w = 1, checked = F.entities, onToggle = function(v) F.entities = v end, desc = L('Étiquettes des entités proches', 'Nearby entity labels') },
            }
            if Dev.IsSpectating() then
                items[#items + 1] = { label = L('Arrêter le spectate', 'Stop spectating'), icon = 'stop', color = 'red', action = Dev.StopSpectate }
            end
            if lastResource then
                items[#items + 1] = { label = L('Restart : ', 'Restart: ') .. lastResource, icon = 'restart', color = 'accent', badge = L('RAPIDE', 'QUICK'),
                    desc = L('Redémarre la dernière ressource utilisée', 'Restart the last used resource'),
                    action = function() Dev.ResourceAction('restart', lastResource) end }
            end
            items[#items + 1] = { label = L('TP au GPS', 'TP waypoint'), icon = 'pin', w = 2, action = Dev.TeleportWaypoint }
            items[#items + 1] = { label = L('Soigner + réanimer', 'Heal + revive'), icon = 'heart', w = 2, action = function()
                Dev.Call('revive') Wait(300) Dev.Heal() Dev.Notify('ok', L('Soigné', 'Healed'))
            end }
            items[#items + 1] = { label = L('Réparer le véhicule', 'Repair vehicle'), icon = 'wrench', w = 2, action = function()
                local v = Dev.CurrentVehicle(true) if v then Dev.RepairVehicle(v) Dev.Notify('ok', L('Réparé', 'Repaired')) end
            end }
            items[#items + 1] = { type = 'list', label = L('Copier', 'Copy'), icon = 'copy', w = 2, options = COPY_SHORT, value = copyFmt, noKeep = true,
                desc = L('←→ changer le format · Entrée copier tes coordonnées', '←→ change format · Enter copy your coordinates'),
                onChange = function(v) copyFmt = v kvpSet('copyfmt', v) end,
                onSelect = function(v) Dev.Copy(Fmt.Coords(COPY_FORMATS[v])) end }

            if Dev.FavItems then
                local favs = Dev.FavItems()
                if #favs > 0 then
                    items[#items + 1] = sep(L('Favoris', 'Favorites'))
                    for _, f in ipairs(favs) do items[#items + 1] = f end
                end
            end

            local job = Dev.job
            local onlineTxt = Dev.profile and Dev.profile.players and (Dev.profile.players .. ' ' .. L('en ligne', 'online')) or nil
            items[#items + 1] = sep(L('Catégories', 'Categories'))
            items[#items + 1] = tile(L('Joueur', 'Player'), 'user', TINT.player, DevMenus.Player, L('Vie, pouvoirs, ped', 'Health, powers, ped'))
            items[#items + 1] = tile('Job', 'briefcase', TINT.job, DevMenus.Job, job and (job.label or job.name) or L('Se set un job', 'Set a job'))
            items[#items + 1] = tile(L('Ressources', 'Resources'), 'box', TINT.res, DevMenus.Resources, lastResource or 'Restart · start · stop')
            items[#items + 1] = tile(L('Téléportation', 'Teleport'), 'map', TINT.tp, DevMenus.Teleport, L('GPS, lieux, positions', 'Waypoint, places, spots'))
            items[#items + 1] = tile(L('Véhicules', 'Vehicles'), 'car', TINT.veh, DevMenus.Vehicle, L('Catalogue, tuning, outils', 'Catalog, tuning, tools'))
            items[#items + 1] = tile(L('Armes', 'Weapons'), 'gun', TINT.weapons, DevMenus.Weapons, Dev.inventory == 'ox' and L('Dans ox_inventory', 'Into ox_inventory') or L('Dans l\'inventaire', 'Into inventory'))
            items[#items + 1] = tile(L('Inventaire', 'Inventory'), 'cash', TINT.inv, DevMenus.Inventory, L('Items, cash, banque', 'Items, cash, bank'))
            items[#items + 1] = tile(L('Joueurs', 'Players'), 'users', TINT.players, DevMenus.Players, onlineTxt or L('Gestion', 'Management'))
            items[#items + 1] = tile(L('Création', 'Creation'), 'cube', TINT.create, DevMenus.Create, L('Props, zones, blips, PNJ, FX', 'Props, zones, blips, NPCs, FX'))
            items[#items + 1] = tile(L('Outils dev', 'Dev tools'), 'terminal', TINT.tools, DevMenus.Tools, L('Laser, règle, events', 'Laser, ruler, events'))
            items[#items + 1] = tile(L('Coordonnées', 'Coordinates'), 'pin', TINT.coords, DevMenus.Coords, L('Afficher, copier', 'Show, copy'))
            items[#items + 1] = tile(L('Monde', 'World'), 'cloud', TINT.world, DevMenus.World, L('Heure, météo', 'Time, weather'))
            items[#items + 1] = tile(L('Serveur', 'Server'), 'server', TINT.server, DevMenus.Server, L('Infos, annonce, journal', 'Info, announce, log'))
            items[#items + 1] = tile(L('Paramètres', 'Settings'), 'gear', TINT.settings, DevMenus.Settings, L('Langue, couleur, taille', 'Language, color, size'))
            return items
        end
    }
end

-------------------------------------------------------------------------------
-- Raccourcis clavier (non assignés par défaut : Échap > Paramètres > Raccourcis > FiveM)
-------------------------------------------------------------------------------
local function refreshOpen() if Dev.open then Dev.Render() end end
Dev.Hotkey('noclip', 'noclip', 'noclip', function() F.SetNoclip(not F.noclip) refreshOpen() end)
Dev.Hotkey('laser', 'laser de visée', 'aim laser', function() F.laser = not F.laser refreshOpen() end)
Dev.Hotkey('coords', 'overlay coordonnées', 'coords overlay', function() F.coords = not F.coords refreshOpen() end)
Dev.Hotkey('freecam', 'freecam', 'freecam', function() F.SetFreecam(not F.freecam) refreshOpen() end)
Dev.Hotkey('tpgps', 'TP au point GPS', 'TP to waypoint', Dev.TeleportWaypoint)
Dev.Hotkey('search', 'rechercher dans le menu', 'search the menu', function() Dev.Search(true) end)
Dev.Hotkey('cleanall', 'tout nettoyer', 'clean all', function() Dev.CleanAll() end)
Dev.Hotkey('edit', 'éditer l\'entité visée', 'edit aimed entity', function() Dev.EditAimed(true) end)
Dev.Hotkey('copycoords', 'copier les coordonnées', 'copy coordinates', function() Dev.Copy(Fmt.Coords(COPY_FORMATS[copyFmt])) end)
Dev.Hotkey('heal', 'soigner + réanimer', 'heal + revive', function() Dev.Call('revive') Wait(300) Dev.Heal() Dev.Notify('ok', L('Soigné', 'Healed')) end)
Dev.Hotkey('repair', 'réparer le véhicule', 'repair vehicle', function()
    local v = Dev.CurrentVehicle(true) if v then Dev.RepairVehicle(v) Dev.Notify('ok', L('Réparé', 'Repaired')) end
end)
