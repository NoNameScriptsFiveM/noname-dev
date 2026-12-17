-------------------------------------------------------------------------------
-- noname_dev · v2.3 : recherche, favoris, tout nettoyer, attache sur os,
-- éditeur d'entité visée, espion d'events
-------------------------------------------------------------------------------
local TX = { search = '#3d8bff', attach = '#ec4899', edit = '#14b8a6', spy = '#8b5cf6' }

local function sep(label) return { type = 'sep', label = label } end
local function info(label, right, action, desc) return { type = 'info', label = label, right = right, action = action, desc = desc } end
local function kvpGet(key, def)
    local s = GetResourceKvpString('noname_dev:' .. key)
    if not s then return def end
    local ok, v = pcall(json.decode, s)
    if ok and v ~= nil then return v end
    return def
end
local function kvpSet(key, v) SetResourceKvp('noname_dev:' .. key, json.encode(v)) end

local function usable(it)
    if not it or it.type == 'sep' or it.type == 'text' or it.disabled then return false end
    if it.type == 'info' and not it.action then return false end
    return true
end

local function clone(it)
    local c = {}
    for k, v in pairs(it) do c[k] = v end
    c._row, c._col, c._w = nil, nil, nil
    return c
end

local function subOf(it)
    local ok, sub = pcall(function() if type(it.menu) == 'function' then return it.menu() end return it.menu end)
    if ok and type(sub) == 'table' and sub.build then return sub end
end

-- Pendant un parcours (recherche, favoris), l'accueil n'ajoute pas ses favoris
-- (sinon récursion infinie et doublons).
Dev.crawling = false

local function buildList(menu)
    local ok, list = pcall(menu.build, menu)
    if ok and type(list) == 'table' then return list end
    return {}
end

-------------------------------------------------------------------------------
-- Recherche dans tout le menu
-------------------------------------------------------------------------------
local ACC = { ['à'] = 'a', ['â'] = 'a', ['ä'] = 'a', ['é'] = 'e', ['è'] = 'e', ['ê'] = 'e', ['ë'] = 'e', ['î'] = 'i', ['ï'] = 'i',
    ['ô'] = 'o', ['ö'] = 'o', ['ù'] = 'u', ['û'] = 'u', ['ü'] = 'u', ['ç'] = 'c', ['É'] = 'e', ['È'] = 'e', ['À'] = 'a' }
local function norm(s)
    s = tostring(s or ''):lower()
    for k, v in pairs(ACC) do s = s:gsub(k, v) end
    return s
end

-- Parcourt l'accueil et ses sous-menus (3 niveaux). Les menus qui chargent leurs
-- données au serveur à l'ouverture (onOpen) ne sont pas explorés.
local function crawl(visit)
    Dev.crawling = true
    local seen = {}
    local function walk(menu, path, depth)
        for _, it in ipairs(buildList(menu)) do
            if usable(it) and not it.noSearch then
                visit(it, path)
                if it.type == 'sub' and depth < 3 then
                    local sub = subOf(it)
                    if sub and not sub.onOpen and not sub.noCrawl then
                        local key = (sub.title or '?') .. '#' .. #path
                        if not seen[key] then
                            seen[key] = true
                            local p = {} for i, v in ipairs(path) do p[i] = v end
                            p[#p + 1] = it.label
                            walk(sub, p, depth + 1)
                        end
                    end
                end
            end
        end
    end
    local ok, err = pcall(walk, DevMenus.Root(), {}, 1)
    Dev.crawling = false
    if not ok then print('^1[noname_dev] search: ' .. tostring(err)) end
end

local function pathText(path)
    if #path == 0 then return L('Accueil', 'Home') end
    return table.concat(path, ' › ')
end

local function searchResults(query)
    local q = norm(query)
    local words = {}
    for w in q:gmatch('%S+') do words[#words + 1] = w end
    local found, dupe = {}, {}
    crawl(function(it, path)
        local label = norm(it.label)
        local hay = label .. ' ' .. norm(it.desc) .. ' ' .. norm(table.concat(path, ' '))
        for _, w in ipairs(words) do if not hay:find(w, 1, true) then return end end
        local key = pathText(path) .. '|' .. tostring(it.label)
        if dupe[key] then return end
        dupe[key] = true
        local score = label:find(words[1] or '', 1, true) == 1 and 0 or (label:find(words[1] or '', 1, true) and 1 or 2)
        local c = clone(it)
        local p = {} for i, v in ipairs(path) do p[i] = v end
        p[#p + 1] = it.label
        c._favPath = p
        c.w = 4
        c._score = score
        c.desc = pathText(path) .. (it.desc and (' · ' .. it.desc) or '')
        if c.type ~= 'list' and c.type ~= 'slider' and c.type ~= 'check' and not c.right then c.right = path[#path] end
        found[#found + 1] = c
    end)
    table.sort(found, function(a, b)
        if a._score ~= b._score then return a._score < b._score end
        return tostring(a.label) < tostring(b.label)
    end)
    while #found > 60 do table.remove(found) end
    return found
end

function DevMenus.Search(query)
    return {
        title = L('Recherche', 'Search'), subtitle = '« ' .. query .. ' »', icon = 'search', tint = TX.search, noCrawl = true,
        build = function()
            local items = {
                { label = L('Nouvelle recherche…', 'New search…'), icon = 'search', color = 'accent', noSearch = true,
                  action = function()
                      local q = Dev.Input({ title = L('Rechercher', 'Search'), placeholder = L('ex. réparer, vector4, météo', 'e.g. repair, vector4, weather'), default = query })
                      if q then Dev.Pop() Dev.Push(DevMenus.Search(q)) end
                  end },
            }
            local res = searchResults(query)
            items[#items + 1] = sep(#res > 0 and (L('Résultats', 'Results') .. ' · ' .. #res) or L('Aucun résultat', 'No results'))
            for _, r in ipairs(res) do items[#items + 1] = r end
            if #res == 0 then
                items[#items + 1] = info(L('Essaie un mot plus court (ex. « veh », « coord »)', 'Try a shorter word (e.g. "veh", "coord")'), '')
            end
            return items
        end
    }
end

function Dev.Search(fromHotkey)
    CreateThread(function()
        if not Dev.open then Dev.Open() end
        if not Dev.open then return end
        local q = Dev.Input({ title = L('Rechercher dans le menu', 'Search the menu'), placeholder = L('ex. réparer, vector4, météo, noclip', 'e.g. repair, vector4, weather, noclip'), default = Dev.lastSearch })
        if not q then return end
        Dev.lastSearch = q
        Dev.Push(DevMenus.Search(q))
    end)
end

-------------------------------------------------------------------------------
-- Favoris (X sur n'importe quel élément → épinglé à l'accueil)
-------------------------------------------------------------------------------
local favs = {}
Dev.OnLocale(function() favs = kvpGet('favs_' .. Dev.locale, {}) end)   -- une liste par langue (les chemins sont des étiquettes)
local favCache, favCacheAt = {}, 0

local function favKey(path) return table.concat(path, '\31') end

local function findFav(path)
    local k = favKey(path)
    for i, f in ipairs(favs) do if favKey(f) == k then return i end end
end

-- Retrouve le menu parent d'un favori (gardé en cache 15 s : ses fermetures
-- et son état restent les mêmes d'un rendu à l'autre).
local function favParent(path)
    local k = favKey(path)
    local c = favCache[k]
    if c ~= nil and GetGameTimer() - favCacheAt < 15000 then return c or nil end
    local menu = DevMenus.Root()
    for i = 1, #path - 1 do
        local found
        for _, it in ipairs(buildList(menu)) do
            if it.label == path[i] and it.type == 'sub' then found = it break end
        end
        menu = found and subOf(found) or nil
        if not menu then break end
    end
    favCache[k] = menu or false
    return menu
end

function Dev.FavItems()
    if Dev.crawling or #favs == 0 then return {} end
    if GetGameTimer() - favCacheAt >= 15000 then favCache = {} favCacheAt = GetGameTimer() end
    Dev.crawling = true
    local out = {}
    for _, path in ipairs(favs) do
        local parent = favParent(path)
        if parent then
            for _, it in ipairs(buildList(parent)) do
                if it.label == path[#path] and usable(it) then
                    local c = clone(it)
                    c._favPath = path
                    c.w = 2
                    c.icon = c.icon or 'star'
                    c.desc = '★ ' .. pathText({ table.unpack(path, 1, #path - 1) }) .. (it.desc and (' · ' .. it.desc) or '')
                    out[#out + 1] = c
                    break
                end
            end
        end
    end
    Dev.crawling = false
    return out
end

function Dev.ToggleFav()
    local m = Dev.Current and Dev.Current()
    if not m or not m._items then return end
    local it = m._items[m.index]
    if not usable(it) or it.noSearch then return end
    local path = it._favPath
    if not path and m._path then
        path = {} for i, v in ipairs(m._path) do path[i] = v end
        path[#path + 1] = it.label
    end
    if not path or #path < 2 then
        return Dev.Notify('info', #(path or {}) == 1 and L('Déjà sur l\'accueil', 'Already on home') or L('Cet élément ne peut pas être mis en favori', 'This item can\'t be a favorite'))
    end
    local i = findFav(path)
    if i then
        table.remove(favs, i)
        Dev.Notify('info', L('Retiré des favoris : ', 'Removed from favorites: ') .. tostring(it.label))
    else
        if #favs >= 12 then return Dev.Notify('err', L('Maximum 12 favoris', '12 favorites max')) end
        favs[#favs + 1] = path
        Dev.Notify('ok', L('★ Ajouté aux favoris (accueil) : ', '★ Added to favorites (home): ') .. tostring(it.label))
    end
    kvpSet('favs_' .. Dev.locale, favs)
    favCache = {}
    PlaySoundFrontend(-1, 'SELECT', 'HUD_FRONTEND_DEFAULT_SOUNDSET', true)
    Dev.Render()
end

-------------------------------------------------------------------------------
-- Attache sur un os : props tenus (téléphone, tablette…), jamais d'armes
-------------------------------------------------------------------------------
local ATTACH_PROPS, BONES, ANIMS
Dev.OnLocale(function()
ATTACH_PROPS = {
    { L('Téléphone', 'Phone'), 'prop_npc_phone_02' }, { L('Téléphone 2', 'Phone 2'), 'prop_amb_phone' },
    { L('Tablette', 'Tablet'), 'prop_cs_tablet' }, { 'Radio', 'prop_cs_hand_radio' },
    { L('Cigarette', 'Cigarette'), 'prop_amb_ciggy_01' }, { L('Café', 'Coffee'), 'p_amb_coffeecup_01' },
    { L('Bière', 'Beer'), 'prop_amb_beer_bottle' }, { 'Burger', 'prop_cs_burger_01' },
    { 'Clipboard', 'p_amb_clipboard_01' }, { L('Bloc-notes', 'Notepad'), 'prop_notepad_01' },
    { L('Parapluie', 'Umbrella'), 'p_amb_brolly_01' }, { L('Mallette', 'Briefcase'), 'prop_ld_case_01' },
    { L('Boîte', 'Box'), 'hei_prop_heist_box' }, { L('Rose', 'Rose'), 'prop_single_rose' },
    { L('Caméra', 'Camera'), 'prop_pap_camera_01' }, { 'Micro', 'p_ing_microphonel_01' },
}
BONES = {
    { L('Main droite', 'Right hand'), 57005 }, { L('Main gauche', 'Left hand'), 18905 },
    { L('Paume droite (PH_R)', 'Right palm (PH_R)'), 28422 }, { L('Paume gauche (PH_L)', 'Left palm (PH_L)'), 60309 },
    { L('Tête', 'Head'), 31086 }, { L('Cou', 'Neck'), 39317 }, { L('Dos (Spine3)', 'Back (Spine3)'), 24818 },
    { L('Bassin', 'Pelvis'), 11816 }, { L('Cuisse droite', 'Right thigh'), 51826 }, { L('Cuisse gauche', 'Left thigh'), 58271 },
    { L('Pied droit', 'Right foot'), 52301 }, { L('Pied gauche', 'Left foot'), 14201 },
}
ANIMS = {
    { L('Aucune', 'None') },
    { L('Appel', 'Phone call'), 'cellphone@', 'cellphone_call_listen_base' },
    { L('Texto', 'Texting'), 'cellphone@', 'cellphone_text_read_base' },
    { L('Tablette', 'Tablet'), 'amb@code_human_in_bus_passenger_idles@female@tablet@base', 'base' },
    { L('Boire', 'Drink'), 'amb@world_human_drinking@coffee@male@idle_a', 'idle_c' },
    { L('Fumer', 'Smoke'), 'amb@world_human_aa_smoke@male@idle_a', 'idle_c' },
    { L('Porter une boîte', 'Carry box'), 'anim@heists@box_carry@', 'idle' },
    { 'Clipboard', 'missfam4', 'base' },
}
end)
local POS_STEPS, ROT_STEPS = { 0.001, 0.005, 0.01, 0.05 }, { 0.5, 1.0, 5.0, 15.0 }

local A = { obj = nil, model = 'prop_npc_phone_02', prop = 1, bone = 1, boneId = 57005, x = 0.0, y = 0.0, z = 0.0, rx = 0.0, ry = 0.0, rz = 0.0, ps = 3, rs = 3, anim = 1, hidden = false }
local function armed(ped) return IsPedArmed(ped, 7) end

local function attachApply()
    local ped = PlayerPedId()
    if not A.obj or not DoesEntityExist(A.obj) then return end
    DetachEntity(A.obj, false, false)
    AttachEntityToEntity(A.obj, ped, GetPedBoneIndex(ped, A.boneId), A.x + 0.0, A.y + 0.0, A.z + 0.0, A.rx + 0.0, A.ry + 0.0, A.rz + 0.0, true, true, false, true, 1, true)
end

local function attachPlayAnim()
    local ped = PlayerPedId()
    local a = ANIMS[A.anim]
    if not a or not a[2] then if A.lastDict then StopAnimTask(ped, A.lastDict, A.lastAnim, 1.0) end A.lastDict = nil return end
    if A.lastDict then StopAnimTask(ped, A.lastDict, A.lastAnim, 1.0) end
    RequestAnimDict(a[2])
    local t = GetGameTimer() + 3000
    while not HasAnimDictLoaded(a[2]) and GetGameTimer() < t do Wait(0) end
    if not HasAnimDictLoaded(a[2]) then return Dev.Notify('err', L('Anim introuvable', 'Anim not found')) end
    TaskPlayAnim(ped, a[2], a[3], 4.0, -4.0, -1, 49, 0, false, false, false)
    A.lastDict, A.lastAnim = a[2], a[3]
end

function Dev.AttachStop()
    if A.obj and DoesEntityExist(A.obj) then DetachEntity(A.obj, false, false) DeleteEntity(A.obj) end
    A.obj = nil
    if A.lastDict then StopAnimTask(PlayerPedId(), A.lastDict, A.lastAnim, 1.0) A.lastDict = nil end
end

local function attachStart(model)
    local ped = PlayerPedId()
    -- Jamais d'arme en main pendant le test : le prop prendrait sa place et
    -- l'inventaire (ox / QB) croirait encore l'arme équipée.
    if armed(ped) then
        return Dev.Notify('err', L('Range ton arme d\'abord (le testeur ne touche pas aux armes)', 'Holster your weapon first (the tester never touches weapons)'))
    end
    local hash = tonumber(model) or joaat(model)
    if not IsModelInCdimage(hash) then return Dev.Notify('err', L('Prop introuvable : ', 'Prop not found: ') .. tostring(model)) end
    RequestModel(hash)
    local t = GetGameTimer() + 5000
    while not HasModelLoaded(hash) and GetGameTimer() < t do Wait(0) end
    if not HasModelLoaded(hash) then return Dev.Notify('err', L('Le modèle ne charge pas', 'Model did not load')) end
    if A.obj and DoesEntityExist(A.obj) then DeleteEntity(A.obj) end
    local c = GetEntityCoords(ped)
    A.obj = CreateObject(hash, c.x, c.y, c.z + 0.2, false, false, false)   -- local seulement, jamais réseau
    SetModelAsNoLongerNeeded(hash)
    SetEntityCollision(A.obj, false, false)
    SetEntityCanBeDamaged(A.obj, false)
    A.model = tostring(model)
    A.hidden = false
    attachApply()
end

-- Pendant le test : si une arme sort (inventaire, roue), le prop se cache au
-- lieu de se battre avec elle ; tir et roue des armes bloqués.
CreateThread(function()
    while true do
        if A.obj then
            if not DoesEntityExist(A.obj) then A.obj = nil
            else
                local isArmed = armed(PlayerPedId())
                if isArmed ~= A.hidden then A.hidden = isArmed SetEntityVisible(A.obj, not isArmed, false) end
                if not isArmed then
                    DisableControlAction(0, 24, true) DisableControlAction(0, 257, true)
                    DisableControlAction(0, 140, true) DisableControlAction(0, 141, true) DisableControlAction(0, 142, true)
                    DisableControlAction(0, 37, true)
                end
            end
            Wait(0)
        else
            Wait(500)
        end
    end
end)

local function attachCode(kind)
    local b = BONES[A.bone] and A.boneId == BONES[A.bone][2] and BONES[A.bone][1] or ('bone ' .. A.boneId)
    if kind == 'native' then
        return ("local prop = CreateObject(`%s`, 0.0, 0.0, 0.0, true, true, false)\n" ..
            "AttachEntityToEntity(prop, ped, GetPedBoneIndex(ped, %d), %.3f, %.3f, %.3f, %.2f, %.2f, %.2f, true, true, false, true, 1, true) -- %s")
            :format(A.model, A.boneId, A.x, A.y, A.z, A.rx, A.ry, A.rz, b)
    elseif kind == 'emote' then
        return ("AnimationOptions = { Prop = '%s', PropBone = %d, PropPlacement = { %.3f, %.3f, %.3f, %.2f, %.2f, %.2f } }")
            :format(A.model, A.boneId, A.x, A.y, A.z, A.rx, A.ry, A.rz)
    end
    return ("{ model = '%s', bone = %d, pos = vec3(%.3f, %.3f, %.3f), rot = vec3(%.2f, %.2f, %.2f) }")
        :format(A.model, A.boneId, A.x, A.y, A.z, A.rx, A.ry, A.rz)
end

function DevMenus.Attach()
    return {
        title = L('Attache sur un os', 'Bone attach'), subtitle = L('Props tenus · réglage en direct', 'Held props · live tuning'), icon = 'user', tint = TX.attach,
        build = function()
            local on = A.obj ~= nil
            local pOpts, bOpts, aOpts, psOpts, rsOpts = {}, {}, {}, {}, {}
            for i, p in ipairs(ATTACH_PROPS) do pOpts[i] = p[1] end
            for i, b in ipairs(BONES) do bOpts[i] = b[1] end
            for i, a in ipairs(ANIMS) do aOpts[i] = a[1] end
            for i, s in ipairs(POS_STEPS) do psOpts[i] = tostring(s) end
            for i, s in ipairs(ROT_STEPS) do rsOpts[i] = tostring(s) .. '°' end
            local ps, rs = POS_STEPS[A.ps], ROT_STEPS[A.rs]
            local function pos(label, key)
                return { type = 'slider', label = label, icon = 'radius', w = 2, value = A[key], min = -1.5, max = 1.5, step = ps, noKeep = true, disabled = not on,
                    format = function(v) return ('%.3f'):format(v) end, onChange = function(v) A[key] = v attachApply() end }
            end
            local function rot(label, key)
                return { type = 'slider', label = label, icon = 'refresh', w = 2, value = A[key], min = -180.0, max = 180.0, step = rs, noKeep = true, disabled = not on,
                    format = function(v) return ('%.1f°'):format(v) end, onChange = function(v) A[key] = v attachApply() end }
            end
            local items = {
                { type = 'list', label = 'Prop', icon = 'cube', w = 2, options = pOpts, value = A.prop, noKeep = true,
                  desc = L('←→ choisir · Entrée attacher', '←→ pick · Enter attach'),
                  onChange = function(v) A.prop = v if A.obj then attachStart(ATTACH_PROPS[v][2]) end end,
                  onSelect = function(v) A.prop = v attachStart(ATTACH_PROPS[v][2]) end },
                { label = L('Prop par nom', 'Prop by name'), icon = 'edit', w = 2, right = on and A.model or nil, action = function()
                    local mdl = Dev.Input({ title = L('Modèle du prop', 'Prop model'), placeholder = 'prop_npc_phone_02', default = A.model })
                    if mdl then attachStart(mdl) end
                end },
                { type = 'list', label = L('Os', 'Bone'), icon = 'user', w = 2, options = bOpts, value = A.bone, noKeep = true,
                  onChange = function(v) A.bone = v A.boneId = BONES[v][2] attachApply() end },
                { label = L('Os par ID', 'Bone by ID'), icon = 'hash', w = 2, right = tostring(A.boneId), action = function()
                    local id = Dev.Input({ title = L('ID de l\'os (ex. 57005)', 'Bone ID (e.g. 57005)'), default = tostring(A.boneId), numeric = true })
                    if id then A.boneId = math.floor(id) for i, b in ipairs(BONES) do if b[2] == A.boneId then A.bone = i end end attachApply() end
                end },
                sep(L('Position', 'Position')),
                { type = 'list', label = L('Pas', 'Step'), icon = 'speed', w = 2, options = psOpts, value = A.ps, noKeep = true, onChange = function(v) A.ps = v end },
                { type = 'list', label = L('Pas rotation', 'Rotation step'), icon = 'speed', w = 2, options = rsOpts, value = A.rs, noKeep = true, onChange = function(v) A.rs = v end },
                pos('X', 'x'), rot(L('Rot X', 'Rot X'), 'rx'),
                pos('Y', 'y'), rot(L('Rot Y', 'Rot Y'), 'ry'),
                pos('Z', 'z'), rot(L('Rot Z', 'Rot Z'), 'rz'),
                { type = 'list', label = L('Animation', 'Animation'), icon = 'run', w = 2, options = aOpts, value = A.anim, noKeep = true,
                  desc = L('Pour voir le prop en situation (haut du corps, tu peux marcher)', 'See the prop in context (upper body, you can walk)'),
                  onChange = function(v) A.anim = v attachPlayAnim() end },
                { label = L('Remettre à zéro', 'Reset'), icon = 'refresh', w = 2, disabled = not on, action = function()
                    A.x, A.y, A.z, A.rx, A.ry, A.rz = 0.0, 0.0, 0.0, 0.0, 0.0, 0.0 attachApply()
                end },
                sep(L('Copier', 'Copy')),
                { label = 'AttachEntityToEntity', icon = 'code', w = 2, color = 'accent', disabled = not on, action = function() Dev.Copy(attachCode('native'), L('Code copié', 'Code copied')) end },
                { label = L('Table config', 'Config table'), icon = 'copy', w = 2, disabled = not on, action = function() Dev.Copy(attachCode('table'), L('Config copiée', 'Config copied')) end },
                { label = L('Format emote (PropPlacement)', 'Emote format (PropPlacement)'), icon = 'copy', w = 2, disabled = not on, action = function() Dev.Copy(attachCode('emote'), L('Copié', 'Copied')) end },
                { label = L('Retirer le prop', 'Remove prop'), icon = 'trash', w = 2, color = 'red', disabled = not on, action = Dev.AttachStop },
            }
            if on and A.hidden then
                table.insert(items, 1, info(L('Prop caché : tu as une arme en main', 'Prop hidden: you have a weapon out'), '!'))
            end
            return items
        end
    }
end

-------------------------------------------------------------------------------
-- Éditeur de l'entité visée
-------------------------------------------------------------------------------
local E = { ent = nil, ps = 3, rs = 2, collision = true, outline = false }
local E_POS, E_ROT = { 0.01, 0.05, 0.1, 0.5, 1.0 }, { 1.0, 5.0, 15.0, 45.0 }

local function outline(ent, on)
    if not ent or not DoesEntityExist(ent) then return end
    pcall(SetEntityDrawOutline, ent, on)
    if on then pcall(SetEntityDrawOutlineColor, 77, 163, 255, 255) end
end

local function canEdit(ent)
    if not ent or ent == 0 or not DoesEntityExist(ent) then return false end
    if IsEntityAPed(ent) and IsPedAPlayer(ent) then return false end
    return true
end

function DevMenus.EditEntity()
    return {
        title = L('Éditeur d\'entité', 'Entity editor'), subtitle = L('Déplace, tourne, fige, copie', 'Move, rotate, freeze, copy'), icon = 'target', tint = TX.edit,
        live = 250, noCrawl = true,
        onClose = function() outline(E.ent, false) E.outline = false end,
        build = function()
            local ent = E.ent
            if not canEdit(ent) then
                return { info(L('L\'entité n\'existe plus', 'Entity no longer exists'), '') }
            end
            local kind = F.EntityType(ent)
            local name, hash = F.ModelName(ent, kind)
            local c, r = GetEntityCoords(ent), GetEntityRotation(ent, 2)
            local ps, rs = E_POS[E.ps], E_ROT[E.rs]
            local psOpts, rsOpts = {}, {}
            for i, s in ipairs(E_POS) do psOpts[i] = tostring(s) .. ' m' end
            for i, s in ipairs(E_ROT) do rsOpts[i] = tostring(s) .. '°' end
            local function move(label, axis)
                local v = c[axis]
                return { type = 'slider', label = label, icon = 'radius', w = 2, value = v, min = v - 1000.0, max = v + 1000.0, step = ps, noKeep = true,
                    format = function(x) return ('%.2f'):format(x) end,
                    onChange = function(x)
                        Dev.Control(ent)
                        local p = GetEntityCoords(ent)
                        local n = { x = p.x, y = p.y, z = p.z } n[axis] = x
                        SetEntityCoordsNoOffset(ent, n.x + 0.0, n.y + 0.0, n.z + 0.0, false, false, false)
                    end }
            end
            local function turn(label, axis)
                return { type = 'slider', label = label, icon = 'refresh', w = 2, value = r[axis], min = -180.0, max = 180.0, step = rs, noKeep = true,
                    format = function(x) return ('%.1f°'):format(x) end,
                    onChange = function(x)
                        Dev.Control(ent)
                        local q = GetEntityRotation(ent, 2)
                        local n = { x = q.x, y = q.y, z = q.z } n[axis] = x
                        SetEntityRotation(ent, n.x + 0.0, n.y + 0.0, n.z + 0.0, 2, true)
                    end }
            end
            return {
                info(L('Modèle', 'Model'), (name or F.Hex(hash)) .. ' · ' .. (kind or '?'), function() Dev.Copy(name or tostring(hash)) end, L('Entrée : copier le modèle', 'Enter: copy model')),
                { type = 'list', label = L('Pas', 'Step'), icon = 'speed', w = 2, options = psOpts, value = E.ps, noKeep = true, onChange = function(v) E.ps = v end },
                { type = 'list', label = L('Pas rotation', 'Rotation step'), icon = 'speed', w = 2, options = rsOpts, value = E.rs, noKeep = true, onChange = function(v) E.rs = v end },
                move('X', 'x'), turn(L('Tangage (X)', 'Pitch (X)'), 'x'),
                move('Y', 'y'), turn(L('Roulis (Y)', 'Roll (Y)'), 'y'),
                move('Z', 'z'), turn(L('Cap (Z)', 'Heading (Z)'), 'z'),
                sep(),
                { type = 'check', label = L('Figer', 'Freeze'), icon = 'snow', w = 2, checked = IsEntityPositionFrozen(ent),
                  onToggle = function(v) Dev.Control(ent) FreezeEntityPosition(ent, v) end },
                { type = 'check', label = 'Collision', icon = 'cube', w = 2, checked = E.collision,
                  onToggle = function(v) E.collision = v Dev.Control(ent) SetEntityCollision(ent, v, v) end },
                { type = 'check', label = L('Contour', 'Outline'), icon = 'eye', w = 2, checked = E.outline,
                  onToggle = function(v) E.outline = v outline(ent, v) end },
                { label = L('Poser au sol', 'Snap to ground'), icon = 'down', w = 2, action = function()
                    Dev.Control(ent)
                    if kind == 'vehicle' then SetVehicleOnGroundProperly(ent)
                    elseif kind == 'object' then PlaceObjectOnGroundProperly(ent)
                    else
                        local p = GetEntityCoords(ent)
                        local ok, gz = GetGroundZFor_3dCoord(p.x, p.y, p.z + 1.0, false)
                        if ok then SetEntityCoordsNoOffset(ent, p.x, p.y, gz, false, false, false) end
                    end
                end },
                { label = L('Amener devant moi', 'Bring in front of me'), icon = 'user', w = 2, action = function()
                    local ped = PlayerPedId()
                    local p = GetOffsetFromEntityInWorldCoords(ped, 0.0, kind == 'vehicle' and 4.0 or 1.5, 0.0)
                    Dev.Control(ent)
                    SetEntityCoords(ent, p.x, p.y, p.z, false, false, false, false)
                end },
                { label = L('Y aller', 'Go to'), icon = 'pin', w = 2, action = function()
                    local p = GetEntityCoords(ent) Dev.Teleport(p.x, p.y, p.z + 1.0, nil, false)
                end },
                sep(L('Copier', 'Copy')),
                { label = 'vector4', icon = 'copy', w = 2, color = 'accent', action = function()
                    local p = GetEntityCoords(ent) Dev.Copy(Fmt.v4(p, GetEntityHeading(ent)))
                end },
                { label = L('Coords + rotation', 'Coords + rotation'), icon = 'code', w = 2, action = function()
                    Dev.Copy(Dev.PropCode(name or tostring(hash), ent), L('Code copié', 'Code copied'))
                end },
                { label = L('Supprimer l\'entité', 'Delete entity'), icon = 'trash', color = 'red', action = function()
                    Dev.DeleteEntity(ent) E.ent = nil Dev.Notify('ok', L('Entité supprimée', 'Entity deleted')) Dev.Pop()
                end },
            }
        end
    }
end

-- Repère au-dessus de l'entité éditée
CreateThread(function()
    while true do
        local m = Dev.Current and Dev.Current()
        if Dev.open and m and m.title == L('Éditeur d\'entité', 'Entity editor') and E.ent and DoesEntityExist(E.ent) then
            local _, mx = GetModelDimensions(GetEntityModel(E.ent))
            local top = GetOffsetFromEntityInWorldCoords(E.ent, 0.0, 0.0, mx.z + 0.35)
            DrawMarker(2, top.x, top.y, top.z, 0, 0, 0, 180.0, 0, 0, 0.3, 0.3, 0.3, 20, 184, 166, 220, true, true, 2, false, nil, nil, false)
            Wait(0)
        else
            Wait(400)
        end
    end
end)

function Dev.EditEntity(ent, open)
    if not canEdit(ent) then return Dev.Notify('err', L('Impossible d\'éditer ça (joueur ou rien visé)', 'Can\'t edit that (player or nothing aimed)')) end
    CreateThread(function()
        if open and not Dev.open then Dev.Open() end
        if not Dev.open then return end
        if E.ent and E.ent ~= ent then outline(E.ent, false) E.outline = false end
        E.ent = ent
        E.collision = true
        local m = Dev.Current()
        if m and m.title == L('Éditeur d\'entité', 'Entity editor') then Dev.Render() else Dev.Push(DevMenus.EditEntity()) end
    end)
end

function Dev.EditAimed(open)
    local _, _, ent = F.Raycast(80.0)
    if not F.EntityType(ent) then
        return Dev.Notify('err', L('Vise un objet, un véhicule ou un PNJ (active le laser pour mieux viser)', 'Aim at an object, vehicle or NPC (turn on the laser to aim better)'))
    end
    Dev.EditEntity(ent, open)
end

-------------------------------------------------------------------------------
-- Espion d'events
-- FiveM ne permet pas d'écouter « tous » les events : on écoute une liste
-- (modifiable), les events du jeu (gameEventTriggered) et les state bags.
-------------------------------------------------------------------------------
local DEFAULT_WATCH = {
    'esx:playerLoaded', 'esx:setJob', 'esx:setAccountMoney', 'esx:onPlayerDeath', 'esx:addInventoryItem', 'esx:removeInventoryItem',
    'QBCore:Client:OnPlayerLoaded', 'QBCore:Client:OnJobUpdate', 'QBCore:Player:SetPlayerData', 'QBCore:Client:OnMoneyChange',
    'ox_inventory:updateInventory', 'ox_inventory:currentWeapon',
    'baseevents:onPlayerDied', 'baseevents:onPlayerKilled', 'baseevents:enteredVehicle', 'baseevents:leftVehicle',
}
local S = { on = false, game = true, bags = true, paused = false, filter = nil, log = {}, refs = {}, gameRef = nil, bagRef = nil,
    watch = kvpGet('spy_watch', DEFAULT_WATCH) }

local function spyPush(kind, name, args)
    if S.paused then return end
    if S.filter and not norm(name):find(norm(S.filter), 1, true) then return end
    local ok, txt = pcall(json.encode, args)
    txt = ok and txt or '?'
    if #txt > 700 then txt = txt:sub(1, 700) .. '…' end
    table.insert(S.log, 1, { t = GetGameTimer(), kind = kind, name = name, args = txt })
    while #S.log > 150 do table.remove(S.log) end
end

local function spyListen(name)
    if S.refs[name] then return end
    RegisterNetEvent(name)   -- sans ça, les events venant du serveur n'arrivent pas ici (handler qui ne fait que noter)
    S.refs[name] = AddEventHandler(name, function(...) spyPush('event', name, { ... }) end)
end

local function spyStart()
    S.on = true
    for _, n in ipairs(S.watch) do spyListen(n) end
    if S.game and not S.gameRef then
        S.gameRef = AddEventHandler('gameEventTriggered', function(name, args) spyPush('game', name, args) end)
    end
    if S.bags and not S.bagRef then
        S.bagRef = AddStateBagChangeHandler(nil, nil, function(bag, key, value, _, replicated)
            spyPush('bag', bag .. ' › ' .. key, value)
        end)
    end
end

local function spyStop()
    S.on = false
    for n, ref in pairs(S.refs) do RemoveEventHandler(ref) S.refs[n] = nil end
    if S.gameRef then RemoveEventHandler(S.gameRef) S.gameRef = nil end
    if S.bagRef then RemoveStateBagChangeHandler(S.bagRef) S.bagRef = nil end
end

local function spyRestart() if S.on then spyStop() spyStart() end end
function Dev.SpyActive() return S.on end

local KIND
Dev.OnLocale(function() KIND = { event = 'event', game = L('jeu', 'game'), bag = 'state' } end)

local function watchMenu()
    return {
        title = L('Events écoutés', 'Watched events'), subtitle = L('Entrée = retirer', 'Enter = remove'), icon = 'list', tint = TX.spy, noCrawl = true,
        build = function()
            local items = {
                { label = L('Ajouter un event…', 'Add an event…'), icon = 'plus', color = 'accent', action = function()
                    local n = Dev.Input({ title = L('Nom de l\'event à écouter', 'Event name to watch'), placeholder = 'monscript:client:update' })
                    if not n then return end
                    for _, w in ipairs(S.watch) do if w == n then return end end
                    S.watch[#S.watch + 1] = n kvpSet('spy_watch', S.watch)
                    if S.on then spyListen(n) end
                end },
                { label = L('Remettre la liste par défaut', 'Reset to default list'), icon = 'refresh', action = function()
                    S.watch = {} for i, v in ipairs(DEFAULT_WATCH) do S.watch[i] = v end
                    kvpSet('spy_watch', S.watch) spyRestart()
                end },
                sep(#S.watch .. ' events'),
            }
            for i, n in ipairs(S.watch) do
                items[#items + 1] = { label = n, icon = 'bolt', right = L('retirer', 'remove'), action = function()
                    table.remove(S.watch, i) kvpSet('spy_watch', S.watch)
                    if S.refs[n] then RemoveEventHandler(S.refs[n]) S.refs[n] = nil end
                end }
            end
            return items
        end
    }
end

function DevMenus.Spy()
    return {
        title = L('Espion d\'events', 'Event spy'), subtitle = L('En direct', 'Live'), icon = 'eye', tint = TX.spy, live = 500, noCrawl = true,
        build = function()
            local now = GetGameTimer()
            local items = {
                { type = 'check', label = L('Espion actif', 'Spy on'), icon = 'eye', w = 2, checked = S.on, color = S.on and 'accent' or nil,
                  onToggle = function(v) if v then spyStart() else spyStop() end end },
                { type = 'check', label = 'Pause', icon = 'stop', w = 2, checked = S.paused, onToggle = function(v) S.paused = v end },
                { type = 'check', label = L('Events du jeu', 'Game events'), icon = 'bolt', w = 2, checked = S.game,
                  desc = L('gameEventTriggered : dégâts, morts, entrées véhicule…', 'gameEventTriggered: damage, deaths, vehicle entries…'),
                  onToggle = function(v) S.game = v spyRestart() end },
                { type = 'check', label = 'State bags', icon = 'tag', w = 2, checked = S.bags,
                  desc = L('Toutes les valeurs de state bag qui changent (joueurs, véhicules, global)', 'Every changing state bag value (players, vehicles, global)'),
                  onToggle = function(v) S.bags = v spyRestart() end },
                { label = L('Filtre', 'Filter'), icon = 'search', w = 2, right = S.filter or L('aucun', 'none'), action = function()
                    local f = Dev.Input({ title = L('Filtrer par nom (vide = tout)', 'Filter by name (empty = all)'), default = S.filter })
                    S.filter = f
                end },
                { type = 'sub', label = L('Events écoutés', 'Watched events'), icon = 'list', w = 2, right = tostring(#S.watch), menu = watchMenu },
                { label = L('Vider', 'Clear'), icon = 'trash', w = 2, disabled = #S.log == 0, action = function() S.log = {} end },
                { label = L('Tout copier (JSON)', 'Copy all (JSON)'), icon = 'copy', w = 2, disabled = #S.log == 0, action = function()
                    local out = {}
                    for i, e in ipairs(S.log) do out[i] = { kind = e.kind, name = e.name, args = e.args } end
                    Dev.Copy(json.encode(out), L('Journal copié', 'Log copied'))
                end },
                sep(S.on and (L('Reçus', 'Received') .. ' · ' .. #S.log) or L('Active l\'espion pour voir les events', 'Turn the spy on to see events')),
            }
            for i = 1, math.min(#S.log, 40) do
                local e = S.log[i]
                local age = math.floor((now - e.t) / 1000)
                items[#items + 1] = { label = e.name, icon = e.kind == 'bag' and 'tag' or (e.kind == 'game' and 'bolt' or 'code'),
                    right = KIND[e.kind] .. ' · ' .. (age < 60 and (age .. ' s') or (math.floor(age / 60) .. ' min')),
                    desc = e.args, action = function() Dev.Copy(e.name .. ' ' .. e.args) end }
            end
            return items
        end
    }
end

-------------------------------------------------------------------------------
-- Tout nettoyer
-------------------------------------------------------------------------------
function Dev.CleanAll()
    CreateThread(function()
        local n = 0
        local function cnt(t) return t and #t or 0 end
        n = cnt(Dev.props) + cnt(Dev.peds) + cnt(Dev.blips) + cnt(Dev.ptfx)
        if Dev.Confirm then
            local ok = Dev.Confirm(L('Tout nettoyer ?', 'Clean everything?'),
                L('Supprime tes props, PNJ, blips, effets, zone, mesure, prop attaché et le dernier véhicule spawné (s\'il est vide).',
                  'Deletes your props, NPCs, blips, FX, zone, ruler, attached prop and the last spawned vehicle (if empty).'), true)
            if not ok then return end
        end
        if Dev.DeleteProps then Dev.DeleteProps() end
        if Dev.DeletePeds then Dev.DeletePeds() end
        if Dev.StopPtfx then Dev.StopPtfx() end
        if Dev.DeleteBlips then Dev.DeleteBlips() end
        if F.blipT then F.blipT.preview = false if Dev.BlipRefresh then Dev.BlipRefresh() end end
        if F.markerT then F.markerT.preview = false end
        if F.zone then if F.zone.active then Dev.ZoneStop() end if Dev.ZoneClear then Dev.ZoneClear() end end
        if F.measuring then Dev.MeasureStop() end
        if A.obj then Dev.AttachStop() n = n + 1 end
        if E.ent then outline(E.ent, false) E.ent = nil end
        local veh = Dev.spawnedVeh
        if veh and DoesEntityExist(veh) then
            local empty = true
            for seat = -1, GetVehicleMaxNumberOfPassengers(veh) - 1 do
                local p = GetPedInVehicleSeat(veh, seat)
                if p ~= 0 and p ~= PlayerPedId() then empty = false end
            end
            if empty then
                if GetVehiclePedIsIn(PlayerPedId(), false) == veh then TaskLeaveVehicle(PlayerPedId(), veh, 16) Wait(300) end
                Dev.DeleteEntity(veh) n = n + 1
            end
            Dev.spawnedVeh = nil
        end
        Dev.Notify('ok', L('Nettoyé', 'Cleaned') .. (n > 0 and (' · ' .. n .. ' ' .. L('élément(s)', 'item(s)')) or ''))
        Dev.Render()
    end)
end

AddEventHandler('onResourceStop', function(name)
    if name ~= GetCurrentResourceName() then return end
    if A.obj and DoesEntityExist(A.obj) then DeleteEntity(A.obj) end
    if E.ent then outline(E.ent, false) end
end)
