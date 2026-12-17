-------------------------------------------------------------------------------
-- noname_dev · moteur du menu / menu engine (v2 : grille, profil, teintes)
-------------------------------------------------------------------------------
Dev = {
    open = false,
    mouse = false,
    modal = false,
    stack = {},
    framework = 'standalone',
    inventory = 'framework',
    profile = nil,
    locale = GetResourceKvpString('noname_dev:locale') or Config.Locale or 'fr'
}

function L(fr, en)
    return Dev.locale == 'en' and (en or fr) or fr
end

-- Listes traduites construites au chargement : reconstruites quand on change de langue en jeu
local localeHooks = {}
function Dev.OnLocale(fn) fn() localeHooks[#localeHooks + 1] = fn end
function Dev.RunLocaleHooks()
    for _, fn in ipairs(localeHooks) do
        local ok, err = pcall(fn)
        if not ok then print('^1[noname_dev] locale: ' .. tostring(err)) end
    end
end

-------------------------------------------------------------------------------
-- Appels serveur (promesses)
-------------------------------------------------------------------------------
local pending, nextId = {}, 0

function Dev.Call(name, ...)
    nextId = nextId + 1
    local id = nextId
    local p = promise.new()
    pending[id] = p
    TriggerServerEvent('noname_dev:call', id, name, ...)
    SetTimeout(8000, function()
        if pending[id] then pending[id]:resolve(nil); pending[id] = nil end
    end)
    return Citizen.Await(p)
end

RegisterNetEvent('noname_dev:reply', function(id, result)
    local p = pending[id]
    if p then pending[id] = nil; p:resolve(result) end
end)

-------------------------------------------------------------------------------
-- UI helpers
-------------------------------------------------------------------------------
function Dev.Notify(kind, text)
    SendNUIMessage({ action = 'toast', kind = kind or 'info', text = text })
end

Dev.copyHistory = {}
local copyWait
RegisterNUICallback('copied', function(data, cb)
    cb(1)
    if copyWait then
        local p = copyWait copyWait = nil
        p:resolve(data and data.ok and 'ok' or (data and data.cancel and 'cancel' or 'fail'))
    end
end)

-- La page n'a pas pu copier toute seule (pas de geste récent dans la page) :
-- elle affiche « Entrée pour copier » et demande le focus clavier.
RegisterNUICallback('copyFocus', function(_, cb)
    cb(1)
    if copyWait then
        Dev.clipFocus = true
        Dev.ApplyFocus()
    end
end)

-- Copie réelle dans le presse-papiers Windows.
-- Le CEF de FiveM exige un vrai geste (touche/clic) dans la page : si le menu est
-- en mode souris, ça passe direct ; sinon la page affiche une petite carte et
-- l'utilisateur appuie sur Entrée (ou Ctrl+C). Résultat : 'ok' | 'cancel' | 'fail' | 'replaced'.
local function clipboardWrite(text)
    if copyWait then local old = copyWait copyWait = nil old:resolve('replaced') end
    local p = promise.new()
    copyWait = p
    SetTimeout(20000, function()
        if copyWait == p then
            copyWait = nil
            SendNUIMessage({ action = 'copyCancel' })
            p:resolve('fail')
        end
    end)
    SendNUIMessage({ action = 'copy', text = text })
    local res = Citizen.Await(p)
    if copyWait == nil and Dev.clipFocus then
        Dev.clipFocus = false
        Dev.ApplyFocus()
    end
    return res
end

function Dev.Copy(text, label)
    text = tostring(text)
    local h = Dev.copyHistory
    for i = #h, 1, -1 do if h[i] == text then table.remove(h, i) end end
    table.insert(h, 1, text)
    while #h > 20 do table.remove(h) end
    CreateThread(function()
        local res = clipboardWrite(text)
        if res == 'ok' then
            if text:find('\n') or #text > 140 then
                Dev.Notify('copy', label or L('Copié dans le presse-papiers', 'Copied to clipboard'))
            else
                Dev.Notify('copy', (label or L('Copié', 'Copied')) .. ' : ' .. text)
            end
        elseif res == 'cancel' then
            Dev.Notify('info', L('Copie annulée (gardée dans l\'historique)', 'Copy cancelled (kept in history)'))
        elseif res == 'fail' then
            Dev.Notify('err', L('Copie impossible — retrouve-la dans Outils › Historique des copies', 'Copy failed — find it in Tools › Copy history'))
        end
    end)
end

local modalPromise

local function applyFocus()
    local cursor = Dev.modal or (Dev.open and Dev.mouse) or Dev.forceFocus == true
    local want = cursor or Dev.clipFocus == true
    SetNuiFocus(want, cursor)
    SetNuiFocusKeepInput(false)
end
Dev.ApplyFocus = applyFocus

-- opts = { title, label, placeholder, default, numeric }
function Dev.Input(opts)
    Dev.modal = true
    applyFocus()
    modalPromise = promise.new()
    SendNUIMessage({ action = 'input', opts = opts, ok = 'OK', cancel = L('Annuler', 'Cancel') })
    local res = Citizen.Await(modalPromise)
    Dev.modal = false
    applyFocus()
    if res == nil or res == '' then return nil end
    if opts.numeric then return tonumber(res) end
    return res
end

function Dev.Confirm(title, text, danger)
    Dev.modal = true
    applyFocus()
    modalPromise = promise.new()
    SendNUIMessage({ action = 'confirm', title = title, text = text, danger = danger, yes = L('Confirmer', 'Confirm'), no = L('Annuler', 'Cancel') })
    local res = Citizen.Await(modalPromise)
    Dev.modal = false
    applyFocus()
    return res == true
end

RegisterNUICallback('modal', function(data, cb)
    cb(1)
    if modalPromise then
        local p = modalPromise
        modalPromise = nil
        p:resolve(data.value)
    end
end)

-------------------------------------------------------------------------------
-- Pile de menus + disposition en grille (4 colonnes)
-------------------------------------------------------------------------------
local COLS = 4
local function current() return Dev.stack[#Dev.stack] end
Dev.Current = current

local function selectable(it)
    return it and it.type ~= 'sep' and it.type ~= 'text' and not (it.type == 'info' and not it.action) and not it.disabled
end

local function layout(menu, list)
    local rows, r, c = {}, 1, 0
    for i, it in ipairs(list) do
        local w = it.type == 'sep' and COLS or math.min(COLS, it.w or COLS)
        if c + w > COLS then r = r + 1 c = 0 end
        it._row, it._col, it._w = r, c, w
        rows[r] = rows[r] or {}
        rows[r][#rows[r] + 1] = i
        c = c + w
        if it.type == 'sep' then r = r + 1 c = 0 end
    end
    menu._rows, menu._maxRow = rows, r
end

-- Zéro texte coupé : une case en demi-largeur dont le texte ne rentre pas passe en
-- pleine largeur (budgets en caractères mesurés sur le rendu réel, police 13 px).
local function tlen(s) s = tostring(s or '') return utf8.len(s) or #s end
function Dev.FitWidths(list)
    for _, it in ipairs(list) do
        local w, t = it.w or COLS, it.type
        if (w == 2 or w == 3) and t ~= 'sep' then
            local need, budget
            if t == 'list' or t == 'slider' then
                local mo = 0
                if t == 'list' and type(it.options) == 'table' then
                    for _, o in ipairs(it.options) do mo = math.max(mo, tlen(o)) end
                else
                    local ok, s = true, it.value
                    if it.format then ok, s = pcall(it.format, it.value) end
                    mo = math.max(tlen(ok and s or ''), 5)
                end
                need, budget = tlen(it.label) + mo, (w == 2 and 16 or 26)
            else
                need = tlen(it.label) + (it.right and (tlen(it.right) + 2) or 0) + (it.badge and 6 or 0)
                budget = (t == 'check' and (w == 2 and 16 or 26)) or (w == 2 and 22 or 33)
            end
            if need > budget then it.w = COLS end
        end
    end
end

local function build(menu)
    local ok, list = pcall(menu.build, menu)
    if not ok then
        print('^1[noname_dev] menu error: ' .. tostring(list))
        list = { { type = 'info', label = L('Erreur du menu (voir F8)', 'Menu error (see F8)'), right = '!' } }
    end
    list = list or {}
    menu.vals = menu.vals or {}
    for _, it in ipairs(list) do
        if (it.type == 'list' or it.type == 'slider') and not it.noKeep and menu.vals[it.label] ~= nil then
            it.value = menu.vals[it.label]
        end
    end
    Dev.FitWidths(list)
    layout(menu, list)
    menu._items = list
    return list
end

local function clampIndex(menu, list)
    local n = #list
    if n == 0 then menu.index = 1 return end
    menu.index = math.max(1, math.min(menu.index or 1, n))
    if selectable(list[menu.index]) then return end
    for i = menu.index, n do if selectable(list[i]) then menu.index = i return end end
    for i = menu.index, 1, -1 do if selectable(list[i]) then menu.index = i return end end
end

local function fmtSlider(it)
    if it.format then return it.format(it.value) end
    return tostring(it.value)
end

function Dev.Render()
    local m = current()
    if not Dev.open or not m then return end
    local list = build(m)
    clampIndex(m, list)
    local out = {}
    for i, it in ipairs(list) do
        local t = it.type or 'button'
        local e = {
            t = t, label = it.label, desc = it.desc, right = it.right, icon = it.icon,
            color = it.color, disabled = it.disabled or nil, w = it._w, caption = it.caption,
            badge = it.badge, tint = it.tint, key = it.key
        }
        if t == 'check' then e.checked = it.checked and true or false
        elseif t == 'list' then
            e.option = it.options[it.value or 1]
            e.pos = ('%d/%d'):format(it.value or 1, #it.options)
        elseif t == 'slider' then
            e.option = fmtSlider(it)
            e.pct = (it.value - it.min) / math.max(0.0001, it.max - it.min)
        end
        out[i] = e
    end
    local crumbs = {}
    for _, s in ipairs(Dev.stack) do crumbs[#crumbs + 1] = s.title end
    local hero
    if m.hero then
        local okh, h = pcall(m.hero, m)
        if okh then hero = h end
    end
    SendNUIMessage({
        action = 'render',
        title = m.title,
        subtitle = m.subtitle,
        icon = m.icon,
        tint = m.tint,
        crumbs = crumbs,
        depth = #Dev.stack,
        items = out,
        index = m.index,
        mouse = Dev.mouse,
        hero = hero,
        mouseKey = Config.MouseKey,
        keys = {
            nav = L('naviguer', 'move'), change = L('changer', 'change'), ok = L('valider', 'select'),
            back = L('retour', 'back'), mouse = L('souris', 'mouse'), close = L('fermer', 'close'), fav = '★'
        }
    })
end

-- Sélection seule : pas de reconstruction du menu (optimisation)
function Dev.RenderSel()
    local m = current()
    if not Dev.open or not m then return end
    SendNUIMessage({ action = 'sel', index = m.index })
end

function Dev.Push(menu)
    menu.index = menu.index or 1
    Dev.stack[#Dev.stack + 1] = menu
    if menu.onOpen then CreateThread(function() menu.onOpen(menu); Dev.Render() end) end
    Dev.Render()
end

function Dev.Pop()
    if #Dev.stack > 1 then
        local m = table.remove(Dev.stack)
        if m.onClose then m.onClose(m) end
        PlaySoundFrontend(-1, 'BACK', 'HUD_FRONTEND_DEFAULT_SOUNDSET', true)
        Dev.Render()
    else
        Dev.Close()
    end
end

function Dev.Refresh() Dev.Render() end

local function run(fn, ...)
    local args = { ... }
    CreateThread(function()
        local ok, err = pcall(fn, table.unpack(args))
        if not ok then print('^1[noname_dev] ' .. tostring(err)) end
        Dev.Render()
    end)
end
Dev.Run = run

local function navSound() PlaySoundFrontend(-1, 'NAV_UP_DOWN', 'HUD_FRONTEND_DEFAULT_SOUNDSET', true) end

-- Haut / bas : rangée précédente / suivante, colonne la plus proche
function Dev.Move(dir)
    local m = current(); if not m or not m._items then return end
    local list, rows = m._items, m._rows
    local cur = list[m.index]
    if not cur then return end
    local center = cur._col + cur._w / 2
    local r = cur._row
    for _ = 1, m._maxRow do
        r = r + dir
        if r < 1 then r = m._maxRow elseif r > m._maxRow then r = 1 end
        local best, bestD
        for _, i in ipairs(rows[r] or {}) do
            local it = list[i]
            if selectable(it) then
                local d = math.abs((it._col + it._w / 2) - center)
                if not bestD or d < bestD then best, bestD = i, d end
            end
        end
        if best then
            m.index = best
            navSound()
            Dev.RenderSel()
            return
        end
    end
end

local function linear(m, dir)
    local list, n, i = m._items, #m._items, m.index
    for _ = 1, n do
        i = i + dir
        if i < 1 then i = n elseif i > n then i = 1 end
        if selectable(list[i]) then m.index = i return true end
    end
end

-- Gauche / droite : change la valeur, ou se déplace dans la rangée (tuiles)
function Dev.Horizontal(dir)
    local m = current(); if not m or not m._items then return end
    local it = m._items[m.index]
    if not it then return end
    if it.type == 'list' or it.type == 'slider' then return Dev.Change(dir) end
    local row = m._rows[it._row] or {}
    local count = 0
    for _, i in ipairs(row) do if selectable(m._items[i]) then count = count + 1 end end
    if count > 1 or it._w < COLS then
        if linear(m, dir) then navSound() Dev.RenderSel() end
    end
end

function Dev.Change(dir)
    local m = current(); if not m then return end
    local it = (m._items or {})[m.index]
    if not it or it.disabled then return end
    if it.type == 'list' then
        local n = #it.options
        it.value = ((it.value or 1) - 1 + dir) % n + 1
        m.vals[it.label] = it.value
        PlaySoundFrontend(-1, 'NAV_LEFT_RIGHT', 'HUD_FRONTEND_DEFAULT_SOUNDSET', true)
        if it.onChange then run(it.onChange, it.value, it) else Dev.Render() end
    elseif it.type == 'slider' then
        local v = it.value + dir * (it.step or 1)
        v = math.max(it.min, math.min(it.max, v))
        v = math.floor(v * 1000 + 0.5) / 1000
        if v == it.value then return end
        it.value = v
        m.vals[it.label] = v
        PlaySoundFrontend(-1, 'NAV_LEFT_RIGHT', 'HUD_FRONTEND_DEFAULT_SOUNDSET', true)
        if it.onChange then run(it.onChange, v, it) else Dev.Render() end
    end
end

function Dev.Select()
    local m = current(); if not m then return end
    local it = (m._items or {})[m.index]
    if not selectable(it) then return end
    PlaySoundFrontend(-1, 'SELECT', 'HUD_FRONTEND_DEFAULT_SOUNDSET', true)
    if it.type == 'check' then
        it.checked = not it.checked
        if it.onToggle then run(it.onToggle, it.checked, it) else Dev.Render() end
    elseif it.type == 'sub' then
        local sub = type(it.menu) == 'function' and it.menu() or it.menu
        if sub then
            -- chemin d'étiquettes depuis l'accueil (favoris / recherche)
            if it._favPath then sub._path = it._favPath
            elseif m._path then
                local p = {} for i, v in ipairs(m._path) do p[i] = v end
                p[#p + 1] = it.label
                sub._path = p
            end
            Dev.Push(sub)
        end
    elseif it.action then
        run(it.action, it)
    elseif it.type == 'list' or it.type == 'slider' then
        if it.onSelect then run(it.onSelect, it.value, it) end
    end
end

-------------------------------------------------------------------------------
-- Ouverture / fermeture
-------------------------------------------------------------------------------
function Dev.Close()
    if not Dev.open then return end
    Dev.open = false
    Dev.mouse = false
    applyFocus()
    SendNUIMessage({ action = 'close' })
end

-- Masque le menu un moment (placement de props, freecam…) puis le rouvre
function Dev.Hide() if Dev.open then Dev.hidden = true Dev.Close() end end
function Dev.Unhide() if Dev.hidden then Dev.hidden = false Dev.open = true Dev.Render() end end

local opening = false
function Dev.Open()
    if Dev.open or opening then return end
    opening = true
    local res = Dev.Call('access')
    opening = false
    if not res then
        Dev.Notify('err', L('Le serveur ne répond pas', 'Server not responding'))
        return
    end
    if not res.ok then
        Dev.Notify('err', L('Accès refusé : réservé au staff', 'Access denied: staff only'))
        return
    end
    Dev.allowed = true
    Dev.allowedAt = GetGameTimer()
    Dev.perms = res.perms or {}
    Dev.rank = res.rank
    Dev.framework = res.framework or 'standalone'
    Dev.inventory = res.inventory or 'framework'
    Dev.profile = res.profile
    Dev.job = res.profile and res.profile.job
    Dev.open = true
    Dev.hidden = false
    if #Dev.stack == 0 then Dev.Push(DevMenus.Root()) else Dev.Render() end
end

function Dev.Toggle()
    if Dev.open then Dev.Close() else CreateThread(Dev.Open) end
end

function Dev.RefreshProfile()
    local r = Dev.Call('profile')
    if r and r.ok then Dev.profile = r.profile Dev.job = r.profile.job end
end

RegisterCommand(Config.Command, function() Dev.Toggle() end, false)
RegisterKeyMapping(Config.Command, 'NoName Dev : ' .. L('ouvrir le menu', 'open menu'), 'keyboard', Config.OpenKey or '')

RegisterCommand('+noname_dev_mouse', function()
    if not Dev.open or Dev.modal then return end
    Dev.mouse = not Dev.mouse
    applyFocus()
    Dev.Render()
end, false)
RegisterCommand('-noname_dev_mouse', function() end, false)
RegisterKeyMapping('+noname_dev_mouse', 'NoName Dev : ' .. L('mode souris', 'mouse mode'), 'keyboard', Config.MouseKey or 'F9')

-- Droit sur une action serveur (Config.Permissions) / right on a server action
Dev.perms = {}
function Dev.Can(action) return Dev.perms[action] ~= false end

-- Accès staff mémorisé (pour les raccourcis clavier)
function Dev.CheckAccess()
    if Dev.allowed ~= nil and Dev.allowedAt and GetGameTimer() - Dev.allowedAt < 300000 then return Dev.allowed end
    local res = Dev.Call('access')
    Dev.allowed = res and res.ok or false
    Dev.allowedAt = GetGameTimer()
    if res and res.ok then
        Dev.framework = res.framework or Dev.framework
        Dev.inventory = res.inventory or Dev.inventory
        Dev.profile = res.profile
    end
    return Dev.allowed
end

-- Raccourcis : non assignés par défaut, à régler dans Paramètres > Raccourcis > FiveM
function Dev.Hotkey(name, fr, en, fn)
    RegisterCommand('nn_dev_' .. name, function()
        CreateThread(function()
            if Dev.CheckAccess() then fn() end
        end)
    end, false)
    RegisterKeyMapping('nn_dev_' .. name, 'NoName Dev : ' .. L(fr, en), 'keyboard', (Config.Hotkeys or {})[name] or '')
end

-------------------------------------------------------------------------------
-- NUI (souris / clavier en focus)
-------------------------------------------------------------------------------
RegisterNUICallback('click', function(data, cb)
    cb(1)
    local m = current(); if not m then return end
    local i = tonumber(data.index)
    if i and m._items and selectable(m._items[i]) then
        m.index = i
        if data.dir then Dev.Change(data.dir) else Dev.Select() end
    end
end)

RegisterNUICallback('hover', function(data, cb)
    cb(1)
    local m = current(); if not m then return end
    local i = tonumber(data.index)
    if i and i ~= m.index and m._items and selectable(m._items[i]) then
        m.index = i
        Dev.RenderSel()
    end
end)

RegisterNUICallback('crumb', function(data, cb)
    cb(1)
    local depth = tonumber(data.depth)
    if not depth then return end
    while #Dev.stack > math.max(1, depth) do table.remove(Dev.stack) end
    Dev.Render()
end)

RegisterNUICallback('nav', function(data, cb)
    cb(1)
    local k = data.key
    if k == 'up' then Dev.Move(-1)
    elseif k == 'down' then Dev.Move(1)
    elseif k == 'left' then Dev.Horizontal(-1)
    elseif k == 'right' then Dev.Horizontal(1)
    elseif k == 'enter' then Dev.Select()
    elseif k == 'back' then Dev.Pop()
    elseif k == 'fav' then if Dev.ToggleFav then Dev.ToggleFav() end
    elseif k == 'close' then
        Dev.blockPause = GetGameTimer() + 600
        Dev.Close()
    elseif k == 'mouseoff' then
        Dev.blockPause = GetGameTimer() + 600
        Dev.mouse = false
        applyFocus()
        Dev.Render()
    end
end)

-------------------------------------------------------------------------------
-- Contrôles clavier (sans focus)
-------------------------------------------------------------------------------
local held = {}
local function pressed(control)
    if IsDisabledControlJustPressed(0, control) then
        held[control] = GetGameTimer() + 380
        return true
    end
    if IsDisabledControlPressed(0, control) then
        local t = held[control]
        if t and GetGameTimer() >= t then
            held[control] = GetGameTimer() + 70
            return true
        end
    else
        held[control] = nil
    end
    return false
end

local MENU_CONTROLS = { 172, 173, 174, 175, 194, 201, 200, 27, 73 } -- flèches, Entrée, Retour, Échap, téléphone, X (favori)
CreateThread(function()
    while true do
        if Dev.open and not Dev.mouse and not Dev.modal then
            for i = 1, #MENU_CONTROLS do DisableControlAction(0, MENU_CONTROLS[i], true) end
            if pressed(172) then Dev.Move(-1) end
            if pressed(173) then Dev.Move(1) end
            if pressed(174) then Dev.Horizontal(-1) end
            if pressed(175) then Dev.Horizontal(1) end
            if IsDisabledControlJustPressed(0, 201) then Dev.Select() end
            if IsDisabledControlJustPressed(0, 194) then Dev.Pop() end
            if IsDisabledControlJustPressed(0, 73) and Dev.ToggleFav then Dev.ToggleFav() end
            if IsDisabledControlJustPressed(0, 200) then
                Dev.Close()
                Dev.blockPause = GetGameTimer() + 600
            end
            Wait(0)
        elseif Dev.blockPause and GetGameTimer() < Dev.blockPause then
            DisableControlAction(0, 200, true)
            DisableControlAction(0, 199, true)
            Wait(0)
        else
            Wait(150)
        end
    end
end)

-- Menus « live » : rafraîchis automatiquement
CreateThread(function()
    while true do
        local m = current()
        if Dev.open and m and m.live then Dev.Render() Wait(m.live) else Wait(400) end
    end
end)

-- Profil (argent, job) rafraîchi quand l'accueil est ouvert
CreateThread(function()
    while true do
        Wait(5000)
        if Dev.open and #Dev.stack == 1 then Dev.RefreshProfile() Dev.Render() end
    end
end)

AddEventHandler('onResourceStop', function(name)
    if name == GetCurrentResourceName() and (Dev.open or Dev.forceFocus) then SetNuiFocus(false, false) end
end)

CreateThread(function()
    Wait(500)
    SendNUIMessage({ action = 'init', locale = Dev.locale })
end)
