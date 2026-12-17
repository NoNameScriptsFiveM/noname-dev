-------------------------------------------------------------------------------
-- noname_dev · fonctions / features
-------------------------------------------------------------------------------
F = {
    god = false, invisible = false, noclip = false, superjump = false, fastrun = false,
    stamina = false, nowanted = false, infammo = false,
    coords = false, laser = false, entities = false, entityRadius = 25.0,
    vehgod = false, deleteOld = true, spawnInside = true,
    noclipSpeed = 1.0,
    timeOverride = false, hour = 12, minute = 0, weatherOverride = false, weather = 'CLEAR',
    blackout = false,
    zone = { active = false, points = {}, thickness = 4.0 },
    measuring = false
}

local lastPos -- pour « retour à la position précédente »
local spawnedVeh

local function vec4str(c, h)
    return ('vector4(%.2f, %.2f, %.2f, %.2f)'):format(c.x, c.y, c.z, h)
end
local function vec3str(c)
    return ('vector3(%.2f, %.2f, %.2f)'):format(c.x, c.y, c.z)
end
Fmt = { v3 = vec3str, v4 = vec4str }

function Fmt.Coords(fmt)
    local ped = PlayerPedId()
    local c, h = GetEntityCoords(ped), GetEntityHeading(ped)
    if fmt == 'v3' then return vec3str(c)
    elseif fmt == 'v4' then return vec4str(c, h)
    elseif fmt == 'xyz' then return ('%.2f, %.2f, %.2f'):format(c.x, c.y, c.z)
    elseif fmt == 'table' then return ('{ x = %.2f, y = %.2f, z = %.2f, w = %.2f }'):format(c.x, c.y, c.z, h)
    elseif fmt == 'json' then return ('{"x":%.2f,"y":%.2f,"z":%.2f,"w":%.2f}'):format(c.x, c.y, c.z, h)
    elseif fmt == 'heading' then return ('%.2f'):format(h)
    elseif fmt == 'vec3' then return ('vec3(%.2f, %.2f, %.2f)'):format(c.x, c.y, c.z)
    elseif fmt == 'vec4' then return ('vec4(%.2f, %.2f, %.2f, %.2f)'):format(c.x, c.y, c.z, h)
    elseif fmt == 'ground' then
        -- Z au sol (markers, props, zones) au lieu du centre du ped (~1 m plus haut)
        local found, gz = GetGroundZFor_3dCoord(c.x, c.y, c.z + 0.5, false)
        if not found then gz = c.z - (GetEntityHeightAboveGround(ped) or 1.0) end
        return vec4str(vector3(c.x, c.y, gz), h)
    end
    return vec3str(c)
end

-------------------------------------------------------------------------------
-- Téléportation
-------------------------------------------------------------------------------
local function tpEntity()
    local ped = PlayerPedId()
    local veh = GetVehiclePedIsIn(ped, false)
    if veh ~= 0 and GetPedInVehicleSeat(veh, -1) == ped then return veh end
    return ped
end

function Dev.Teleport(x, y, z, h, findGround)
    local ped = PlayerPedId()
    local ent = tpEntity()
    lastPos = { c = GetEntityCoords(ped), h = GetEntityHeading(ped) }
    DoScreenFadeOut(200)
    while not IsScreenFadedOut() do Wait(0) end
    FreezeEntityPosition(ent, true)
    RequestCollisionAtCoord(x, y, z or 500.0)
    if findGround then
        local gz
        SetEntityCoordsNoOffset(ent, x, y, 1000.0, false, false, false)
        for _ = 1, 40 do
            RequestCollisionAtCoord(x, y, 1000.0)
            local found, g = GetGroundZFor_3dCoord(x, y, 1000.0, false)
            if found then gz = g break end
            Wait(25)
        end
        if not gz then
            for height = 950.0, 0.0, -50.0 do
                SetEntityCoordsNoOffset(ent, x, y, height, false, false, false)
                RequestCollisionAtCoord(x, y, height)
                Wait(20)
                local found, g = GetGroundZFor_3dCoord(x, y, height, false)
                if found then gz = g break end
            end
        end
        z = (gz or z or 100.0) + 1.0
    end
    SetEntityCoordsNoOffset(ent, x, y, z + 0.0, false, false, false)
    if h then SetEntityHeading(ent, h + 0.0) end
    local t = GetGameTimer() + 1500
    while not HasCollisionLoadedAroundEntity(ent) and GetGameTimer() < t do Wait(0) end
    FreezeEntityPosition(ent, false)
    DoScreenFadeIn(250)
end

function Dev.TeleportWaypoint()
    local blip = GetFirstBlipInfoId(8)
    if not DoesBlipExist(blip) then
        Dev.Notify('err', L('Aucun point GPS sur la carte', 'No waypoint on the map'))
        return
    end
    local c = GetBlipInfoIdCoord(blip)
    Dev.Teleport(c.x, c.y, c.z, nil, true)
    Dev.Notify('ok', L('Téléporté au point GPS', 'Teleported to waypoint'))
end

function Dev.TeleportBack()
    if not lastPos then
        Dev.Notify('err', L('Aucune position précédente', 'No previous position'))
        return
    end
    local p = lastPos
    Dev.Teleport(p.c.x, p.c.y, p.c.z, p.h, false)
end

-- Accepte « 1.0, 2.0, 3.0 », « vector3(1,2,3) », « {x=1, y=2, z=3} », …
function Dev.ParseCoords(text)
    local n = {}
    for num in tostring(text):gmatch('%-?%d+%.?%d*') do n[#n + 1] = tonumber(num) end
    -- ignore le « 3 »/« 4 » de vector3/vector4
    if tostring(text):find('vector[34]') then table.remove(n, 1) end
    if #n < 2 then return nil end
    return n[1], n[2], n[3], n[4]
end

RegisterNetEvent('noname_dev:teleport', function(c)
    Dev.Teleport(c.x, c.y, c.z, nil, false)
end)

RegisterNetEvent('noname_dev:selfRevive', function()
    local ped = PlayerPedId()
    local c, h = GetEntityCoords(ped), GetEntityHeading(ped)
    NetworkResurrectLocalPlayer(c.x, c.y, c.z, h, true, false)
    ped = PlayerPedId()
    SetEntityHealth(ped, GetEntityMaxHealth(ped))
    ClearPedBloodDamage(ped)
    ClearPedTasksImmediately(ped)
end)

-------------------------------------------------------------------------------
-- Joueur
-------------------------------------------------------------------------------
function Dev.HealLocal()
    local ped = PlayerPedId()
    SetEntityHealth(ped, GetEntityMaxHealth(ped))
    ClearPedBloodDamage(ped)
    ResetPedVisibleDamage(ped)
end

-- vie + faim / soif / stress (serveur, ESX & QB)
function Dev.Heal(target)
    local r = Dev.Call('heal', target)
    if not target then Dev.HealLocal() end
    return r and r.ok
end

RegisterNetEvent('noname_dev:heal', function() Dev.HealLocal() end)

function Dev.SetModel(model)
    local hash = type(model) == 'number' and model or joaat(model)
    if not IsModelInCdimage(hash) or not IsModelValid(hash) then
        Dev.Notify('err', L('Modèle invalide : ', 'Invalid model: ') .. tostring(model))
        return false
    end
    RequestModel(hash)
    local t = GetGameTimer() + 5000
    while not HasModelLoaded(hash) and GetGameTimer() < t do Wait(0) end
    SetPlayerModel(PlayerId(), hash)
    SetPedDefaultComponentVariation(PlayerPedId())
    SetModelAsNoLongerNeeded(hash)
    return true
end

-------------------------------------------------------------------------------
-- Véhicules
-------------------------------------------------------------------------------
function Dev.CurrentVehicle(allowLast)
    local ped = PlayerPedId()
    local veh = GetVehiclePedIsIn(ped, false)
    if veh == 0 and allowLast then
        local c = GetEntityCoords(ped)
        veh = GetClosestVehicle(c.x, c.y, c.z, 6.0, 0, 70)
    end
    if veh == 0 then
        Dev.Notify('err', L('Aucun véhicule (entre dedans ou approche-toi)', 'No vehicle (get in or get closer)'))
        return nil
    end
    return veh
end

local function control(ent)
    NetworkRequestControlOfEntity(ent)
    local t = GetGameTimer() + 1000
    while not NetworkHasControlOfEntity(ent) and GetGameTimer() < t do
        NetworkRequestControlOfEntity(ent)
        Wait(0)
    end
    return NetworkHasControlOfEntity(ent)
end
Dev.Control = control

function Dev.DeleteEntity(ent)
    if not DoesEntityExist(ent) then return end
    control(ent)
    SetEntityAsMissionEntity(ent, true, true)
    if IsEntityAVehicle(ent) then DeleteVehicle(ent) else DeleteEntity(ent) end
    if DoesEntityExist(ent) then SetEntityCoords(ent, 0.0, 0.0, -100.0) DeleteEntity(ent) end
end

function Dev.SetFuel(veh, level)
    SetVehicleFuelLevel(veh, level + 0.0)
    if GetResourceState('LegacyFuel') == 'started' then pcall(function() exports.LegacyFuel:SetFuel(veh, level) end) end
    if GetResourceState('cdn-fuel') == 'started' then pcall(function() exports['cdn-fuel']:SetFuel(veh, level) end) end
    if GetResourceState('ps-fuel') == 'started' then pcall(function() exports['ps-fuel']:SetFuel(veh, level) end) end
    if GetResourceState('ox_fuel') == 'started' then Entity(veh).state:set('fuel', level, true) end
end

function Dev.SpawnVehicle(model)
    model = tostring(model):lower()
    local hash = joaat(model)
    if not IsModelInCdimage(hash) or not IsModelAVehicle(hash) then
        Dev.Notify('err', L('Véhicule introuvable : ', 'Vehicle not found: ') .. model)
        return
    end
    RequestModel(hash)
    local t = GetGameTimer() + 8000
    while not HasModelLoaded(hash) and GetGameTimer() < t do Wait(0) end
    if not HasModelLoaded(hash) then
        Dev.Notify('err', L('Le modèle ne charge pas : ', 'Model failed to load: ') .. model)
        return
    end
    local ped = PlayerPedId()
    local cur = GetVehiclePedIsIn(ped, false)
    if F.deleteOld then
        if cur ~= 0 then Dev.DeleteEntity(cur) end
        if spawnedVeh and DoesEntityExist(spawnedVeh) then Dev.DeleteEntity(spawnedVeh) end
    end
    local c, h = GetEntityCoords(ped), GetEntityHeading(ped)
    local pos = F.spawnInside and c or (c + GetEntityForwardVector(ped) * 4.0)
    local veh = CreateVehicle(hash, pos.x, pos.y, pos.z, h, true, false)
    SetModelAsNoLongerNeeded(hash)
    SetVehicleOnGroundProperly(veh)
    SetVehicleNumberPlateText(veh, 'NN DEV')
    SetVehicleEngineOn(veh, true, true, false)
    SetVehicleDirtLevel(veh, 0.0)
    SetVehicleHasBeenOwnedByPlayer(veh, true)
    SetEntityAsMissionEntity(veh, true, true)
    Dev.SetFuel(veh, 100.0)
    if F.spawnInside then TaskWarpPedIntoVehicle(ped, veh, -1) end
    -- clés (QB / Qbox / qs / wasabi…)
    local plate = GetVehicleNumberPlateText(veh)
    TriggerEvent('vehiclekeys:client:SetOwner', plate)
    TriggerServerEvent('qb-vehiclekeys:server:AcquireVehicleKeys', plate)
    spawnedVeh = veh
    Dev.spawnedVeh = veh
    Dev.lastVehicle = model
    Dev.Notify('ok', L('Véhicule spawné : ', 'Vehicle spawned: ') .. model)
end

function Dev.RepairVehicle(veh)
    control(veh)
    SetVehicleFixed(veh)
    SetVehicleDeformationFixed(veh)
    SetVehicleEngineHealth(veh, 1000.0)
    SetVehicleBodyHealth(veh, 1000.0)
    SetVehiclePetrolTankHealth(veh, 1000.0)
    SetVehicleUndriveable(veh, false)
    SetVehicleDirtLevel(veh, 0.0)
    WashDecalsFromVehicle(veh, 1.0)
    Dev.SetFuel(veh, 100.0)
end

function Dev.MaxTune(veh)
    control(veh)
    SetVehicleModKit(veh, 0)
    for _, mod in ipairs({ 11, 12, 13, 15, 16 }) do
        SetVehicleMod(veh, mod, GetNumVehicleMods(veh, mod) - 1, false)
    end
    ToggleVehicleMod(veh, 18, true) -- turbo
    ToggleVehicleMod(veh, 22, true) -- xénons
    SetVehicleWindowTint(veh, 1)
end

-------------------------------------------------------------------------------
-- Raycast (laser)
-------------------------------------------------------------------------------
local function rotToDir(rot)
    local z, x = math.rad(rot.z), math.rad(rot.x)
    local cx = math.abs(math.cos(x))
    return vector3(-math.sin(z) * cx, math.cos(z) * cx, math.sin(x))
end

local function raycast(dist)
    local cam = GetGameplayCamCoord()
    local dir = rotToDir(GetGameplayCamRot(2))
    local dest = cam + dir * dist
    local ray = StartShapeTestLosProbe(cam.x, cam.y, cam.z, dest.x, dest.y, dest.z, -1, PlayerPedId(), 4)
    local res, hit, coords, _, ent
    repeat
        res, hit, coords, _, ent = GetShapeTestResult(ray)
        if res == 1 then Wait(0) end
    until res ~= 1
    return hit == 1, coords, ent
end

local function entityType(ent)
    if not ent or ent == 0 or not DoesEntityExist(ent) then return nil end
    local t = GetEntityType(ent)
    return t == 1 and 'ped' or t == 2 and 'vehicle' or t == 3 and 'object' or nil
end

local function modelName(ent, kind)
    local hash = GetEntityModel(ent)
    if kind == 'vehicle' then
        local n = GetDisplayNameFromVehicleModel(hash)
        if n and n ~= 'CARNOTFOUND' then return n:lower(), hash end
    end
    return nil, hash
end

local function hex(hash)
    return ('0x%08X'):format(hash & 0xFFFFFFFF)
end
F.Raycast, F.EntityType, F.ModelName, F.Hex = raycast, entityType, modelName, hex

local function drawText3D(c, text, scale)
    local on, x, y = World3dToScreen2d(c.x, c.y, c.z)
    if not on then return end
    SetTextScale(scale or 0.28, scale or 0.28)
    SetTextFont(4)
    SetTextCentre(true)
    SetTextOutline()
    SetTextColour(255, 255, 255, 230)
    BeginTextCommandDisplayText('STRING')
    AddTextComponentSubstringPlayerName(text)
    EndTextCommandDisplayText(x, y)
end

-------------------------------------------------------------------------------
-- Boucles / loops
-------------------------------------------------------------------------------
-- Toggles par frame
CreateThread(function()
    while true do
        local busy = false
        local pid, ped = PlayerId(), PlayerPedId()
        if F.god then busy = true SetEntityInvincible(ped, true) SetPlayerInvincible(pid, true) end
        if F.superjump then busy = true SetSuperJumpThisFrame(pid) end
        if F.stamina then busy = true RestorePlayerStamina(pid, 1.0) end
        if F.invisible then busy = true SetEntityVisible(ped, false, false) SetEntityLocallyVisible(ped) SetEntityAlpha(ped, 160, false) end
        if F.nowanted then
            busy = true
            if GetPlayerWantedLevel(pid) > 0 then ClearPlayerWantedLevel(pid) end
        end
        if F.vehgod then
            busy = true
            local veh = GetVehiclePedIsIn(ped, false)
            if veh ~= 0 then
                SetEntityInvincible(veh, true)
                SetVehicleCanBeVisiblyDamaged(veh, false)
                SetVehicleTyresCanBurst(veh, false)
                if GetVehicleEngineHealth(veh) < 1000.0 then SetVehicleFixed(veh) end
            end
        end
        Wait(busy and 0 or 250)
    end
end)

function F.SetGod(on)
    F.god = on
    if not on then SetEntityInvincible(PlayerPedId(), false) SetPlayerInvincible(PlayerId(), false) end
end
function F.SetInvisible(on)
    F.invisible = on
    if not on then local ped = PlayerPedId() SetEntityVisible(ped, true, false) ResetEntityAlpha(ped) end
end
function F.SetFastRun(on)
    F.fastrun = on
    SetRunSprintMultiplierForPlayer(PlayerId(), on and 1.49 or 1.0)
    SetSwimMultiplierForPlayer(PlayerId(), on and 1.49 or 1.0)
end
function F.SetNoWanted(on)
    F.nowanted = on
    SetMaxWantedLevel(on and 0 or 5)
end
function F.SetInfAmmo(on)
    F.infammo = on
    SetPedInfiniteAmmoClip(PlayerPedId(), on)
end
function F.SetVehGod(on)
    F.vehgod = on
    if not on then
        local veh = GetVehiclePedIsIn(PlayerPedId(), false)
        if veh ~= 0 then SetEntityInvincible(veh, false) SetVehicleCanBeVisiblyDamaged(veh, true) SetVehicleTyresCanBurst(veh, true) end
    end
end

-- Noclip
local noclipEnt
function F.SetNoclip(on)
    F.noclip = on
    local ped = PlayerPedId()
    if on then
        local veh = GetVehiclePedIsIn(ped, false)
        noclipEnt = (veh ~= 0 and GetPedInVehicleSeat(veh, -1) == ped) and veh or ped
        control(noclipEnt)
        FreezeEntityPosition(noclipEnt, true)
        SetEntityCollision(noclipEnt, false, false)
        SetEntityVisible(noclipEnt, false, false)
        SetEntityInvincible(noclipEnt, true)
    elseif noclipEnt then
        local ent = noclipEnt
        noclipEnt = nil
        FreezeEntityPosition(ent, false)
        SetEntityCollision(ent, true, true)
        SetEntityVisible(ent, true, false)
        ResetEntityAlpha(ent)
        if not F.god or ent ~= ped then SetEntityInvincible(ent, false) end
        if ent == ped and not F.invisible then SetEntityVisible(ped, true, false) end
        PlaceObjectOnGroundProperly(ent)
    end
end

local NOCLIP_CONTROLS = { 30, 31, 32, 33, 34, 35, 36, 21, 44, 38, 22, 23, 75, 85 }
CreateThread(function()
    while true do
        if F.noclip and noclipEnt and DoesEntityExist(noclipEnt) then
            local ent = noclipEnt
            for i = 1, #NOCLIP_CONTROLS do DisableControlAction(0, NOCLIP_CONTROLS[i], true) end
            local rot = GetGameplayCamRot(2)
            local dir = rotToDir(rot)
            local right = vector3(math.cos(math.rad(rot.z)), math.sin(math.rad(rot.z)), 0.0)
            local speed = 12.0 * F.noclipSpeed * GetFrameTime()
            if IsDisabledControlPressed(0, 21) then speed = speed * 4.0 end   -- Shift
            if IsDisabledControlPressed(0, 36) then speed = speed * 0.25 end  -- Ctrl
            local move = vector3(0.0, 0.0, 0.0)
            if IsDisabledControlPressed(0, 32) then move = move + dir end
            if IsDisabledControlPressed(0, 33) then move = move - dir end
            if IsDisabledControlPressed(0, 35) then move = move + right end
            if IsDisabledControlPressed(0, 34) then move = move - right end
            if IsDisabledControlPressed(0, 38) then move = move + vector3(0, 0, 1.0) end -- E
            if IsDisabledControlPressed(0, 44) then move = move - vector3(0, 0, 1.0) end -- Q
            local p = GetEntityCoords(ent) + move * speed
            SetEntityCoordsNoOffset(ent, p.x, p.y, p.z, true, true, true)
            SetEntityHeading(ent, rot.z)
            SetEntityVelocity(ent, 0.0, 0.0, 0.0)
            SetEntityLocallyVisible(ent)
            SetEntityAlpha(ent, 120, false)
            if ent ~= PlayerPedId() then SetEntityLocallyVisible(PlayerPedId()) end
            Wait(0)
        else
            Wait(200)
        end
    end
end)

-- Overlay coordonnées
CreateThread(function()
    local wasOn = false
    while true do
        if F.coords then
            wasOn = true
            local ped = PlayerPedId()
            local c, h = GetEntityCoords(ped), GetEntityHeading(ped)
            local s1, s2 = GetStreetNameAtCoord(c.x, c.y, c.z)
            local street = GetStreetNameFromHashKey(s1)
            if s2 ~= 0 then street = street .. ' / ' .. GetStreetNameFromHashKey(s2) end
            local veh = GetVehiclePedIsIn(ped, false)
            SendNUIMessage({
                action = 'coords',
                x = c.x, y = c.y, z = c.z, h = h,
                street = street,
                zone = GetLabelText(GetNameOfZone(c.x, c.y, c.z)),
                interior = GetInteriorFromEntity(ped),
                speed = veh ~= 0 and math.floor(GetEntitySpeed(veh) * 3.6) or nil,
                fps = math.floor(1.0 / math.max(GetFrameTime(), 0.001))
            })
            Wait(100)
        else
            if wasOn then SendNUIMessage({ action = 'coords', hide = true }) wasOn = false end
            Wait(300)
        end
    end
end)

-- Laser d'entité : E = copier coords · G = copier modèle/hash · H = supprimer
CreateThread(function()
    local wasOn, lastSend = false, 0
    while true do
        if F.laser then
            wasOn = true
            local hit, coords, ent = raycast(80.0)
            local ped = PlayerPedId()
            local from = GetEntityCoords(ped)
            local kind = hit and entityType(ent) or nil
            if hit then
                DrawLine(from.x, from.y, from.z, coords.x, coords.y, coords.z, 77, 163, 255, 200)
                DrawMarker(28, coords.x, coords.y, coords.z, 0, 0, 0, 0, 0, 0, 0.08, 0.08, 0.08, 77, 163, 255, 220, false, false, 2, false, nil, nil, false)
                if kind then
                    local mn, mh = GetModelDimensions(GetEntityModel(ent))
                    local top = GetOffsetFromEntityInWorldCoords(ent, 0.0, 0.0, mh.z + 0.25)
                    DrawMarker(0, top.x, top.y, top.z, 0, 0, 0, 0, 0, 0, 0.25, 0.25, 0.25, 255, 200, 60, 200, true, false, 2, false, nil, nil, false)
                end
            end
            DisableControlAction(0, 38, true)
            DisableControlAction(0, 47, true)
            DisableControlAction(0, 74, true)
            DisableControlAction(0, 73, true)
            local info
            if hit then
                info = { coords = vec3str(coords) }
                if kind then
                    local name, hash = modelName(ent, kind)
                    local ec, eh = GetEntityCoords(ent), GetEntityHeading(ent)
                    info.kind = kind
                    info.model = name
                    info.hash = hash
                    info.hex = hex(hash)
                    info.entity = ent
                    info.netId = NetworkGetEntityIsNetworked(ent) and NetworkGetNetworkIdFromEntity(ent) or nil
                    info.ecoords = vec4str(ec, eh)
                    info.health = GetEntityHealth(ent)
                    if kind == 'vehicle' then info.plate = GetVehicleNumberPlateText(ent) end
                end
                if F.zone.active or F.measuring then
                    -- E sert au créateur de zone / à la mesure
                elseif IsDisabledControlJustPressed(0, 38) then
                    Dev.Copy(kind and info.ecoords or info.coords)
                elseif IsDisabledControlJustPressed(0, 47) and kind then
                    Dev.Copy(info.model or tostring(info.hash), L('Modèle copié', 'Model copied'))
                elseif IsDisabledControlJustPressed(0, 73) and kind and Dev.EditEntity
                    and not (Dev.open and not Dev.mouse) then   -- X sert aux favoris quand le menu clavier est ouvert
                    Dev.EditEntity(ent, true)
                elseif IsDisabledControlJustPressed(0, 74) and kind and not (kind == 'ped' and IsPedAPlayer(ent)) then
                    Dev.DeleteEntity(ent)
                    Dev.Notify('ok', L('Entité supprimée', 'Entity deleted'))
                end
            end
            if GetGameTimer() - lastSend > 120 then
                lastSend = GetGameTimer()
                SendNUIMessage({ action = 'laser', info = info or { none = true } })
            end
            Wait(0)
        else
            if wasOn then SendNUIMessage({ action = 'laser', hide = true }) wasOn = false end
            Wait(300)
        end
    end
end)

-- Étiquettes des entités proches
-- Optimisé : le scan des pools (coûteux) se fait 4 fois par seconde, l'affichage chaque frame.
local POOLS = { 'CVehicle', 'CPed', 'CObject' }
local labelList, labelScan = {}, 0
local function scanLabels()
    local me, myPed = GetEntityCoords(PlayerPedId()), PlayerPedId()
    local r, list = F.entityRadius, {}
    for p = 1, #POOLS do
        local pool = GetGamePool(POOLS[p])
        for i = 1, #pool do
            local ent = pool[i]
            if ent ~= myPed and #(me - GetEntityCoords(ent)) < r then
                local kind = entityType(ent)
                local name, hash = modelName(ent, kind)
                local net = NetworkGetEntityIsNetworked(ent) and (' · net ' .. NetworkGetNetworkIdFromEntity(ent)) or ''
                local col = kind == 'vehicle' and '~b~' or kind == 'ped' and '~g~' or '~y~'
                list[#list + 1] = { ent = ent, text = ('%s%s~w~\n%s%s'):format(col, name or hex(hash), ent, net) }
                if #list >= 60 then return list end -- limite pour garder les FPS
            end
        end
    end
    return list
end

CreateThread(function()
    local up = vector3(0, 0, 1.0)
    while true do
        if F.entities then
            if GetGameTimer() > labelScan then
                labelScan = GetGameTimer() + 250
                labelList = scanLabels()
            end
            for i = 1, #labelList do
                local l = labelList[i]
                if DoesEntityExist(l.ent) then drawText3D(GetEntityCoords(l.ent) + up, l.text, 0.25) end
            end
            Wait(0)
        else
            if #labelList > 0 then labelList = {} end
            Wait(400)
        end
    end
end)

-- Monde (local)
local WEATHERS = { 'CLEAR', 'EXTRASUNNY', 'CLOUDS', 'OVERCAST', 'RAIN', 'THUNDER', 'CLEARING', 'FOGGY', 'SMOG', 'SNOW', 'BLIZZARD', 'XMAS', 'HALLOWEEN', 'NEUTRAL' }
F.Weathers = WEATHERS

CreateThread(function()
    local wasTime, wasWeather = false, false
    while true do
        if F.timeOverride then
            wasTime = true
            NetworkOverrideClockTime(F.hour, F.minute, 0)
        elseif wasTime then
            wasTime = false
            NetworkClearClockTimeOverride()
        end
        if F.weatherOverride then
            if wasWeather ~= F.weather then
                wasWeather = F.weather
                ClearOverrideWeather()
                SetWeatherTypeOvertimePersist(F.weather, 2.0)
            end
            SetOverrideWeather(F.weather)
            SetWeatherTypeNowPersist(F.weather)
            local snow = F.weather == 'XMAS' or F.weather == 'SNOW' or F.weather == 'BLIZZARD'
            SetForceVehicleTrails(snow)
            SetForcePedFootstepsTracks(snow)
        elseif wasWeather then
            wasWeather = false
            ClearOverrideWeather()
            ClearWeatherTypePersist()
            SetForceVehicleTrails(false)
            SetForcePedFootstepsTracks(false)
        end
        Wait(F.timeOverride and 0 or 500)
    end
end)

function F.SetBlackout(on)
    F.blackout = on
    SetArtificialLightsState(on)
    SetArtificialLightsStateAffectsVehicles(false)
end

function Dev.ClearArea(radius)
    local me = GetEntityCoords(PlayerPedId())
    local n = 0
    for _, pool in ipairs({ 'CVehicle', 'CPed' }) do
        for _, ent in ipairs(GetGamePool(pool)) do
            if ent ~= PlayerPedId() and #(me - GetEntityCoords(ent)) < radius then
                local skip = (pool == 'CPed' and IsPedAPlayer(ent))
                    or (pool == 'CVehicle' and not IsVehicleSeatFree(ent, -1) and IsPedAPlayer(GetPedInVehicleSeat(ent, -1)))
                    or ent == GetVehiclePedIsIn(PlayerPedId(), false)
                if not skip then Dev.DeleteEntity(ent) n = n + 1 end
            end
        end
    end
    return n
end


-------------------------------------------------------------------------------
-- v2 · barre d'aide (touches) en bas de l'écran
-------------------------------------------------------------------------------
local helpers, helpOrder = {}, {}
function Dev.HelpBar(id, title, keys)
    if keys then
        if not helpers[id] then helpOrder[#helpOrder + 1] = id end
        helpers[id] = { title = title, keys = keys }
    else
        helpers[id] = nil
        for i = #helpOrder, 1, -1 do if helpOrder[i] == id then table.remove(helpOrder, i) end end
    end
    local top = helpOrder[#helpOrder]
    SendNUIMessage({ action = 'helpbar', data = top and helpers[top] or nil })
end

-- Noclip du serveur (Config.ExternalNoclip) : s'il tourne, le menu s'en sert
-- au lieu du sien, pour ne jamais avoir deux noclips en même temps.
local function externalNoclip()
    for _, n in ipairs(Config.ExternalNoclip or {}) do
        if GetResourceState(n.resource) == 'started' then return n end
    end
end
F.ExternalNoclip = externalNoclip

local _setNoclip = F.SetNoclip
function F.SetNoclip(on)
    local ext = externalNoclip()
    if ext then
        if noclipEnt then _setNoclip(false) Dev.HelpBar('noclip', nil, nil) end
        local cur = LocalPlayer.state[ext.state] and true or false
        if cur ~= (on and true or false) then ExecuteCommand(ext.command) end
        F.noclip = on and true or false
        -- l'état réel arrive par le state bag (le serveur peut refuser)
        SetTimeout(700, function()
            local e = externalNoclip()
            if e then F.noclip = LocalPlayer.state[e.state] and true or false end
            if Dev.open then Dev.Render() end
        end)
        return
    end
    _setNoclip(on)
    Dev.HelpBar('noclip', on and 'Noclip' or nil, on and {
        { 'W A S D', L('bouger', 'move') }, { 'E / Q', L('monter / descendre', 'up / down') },
        { 'Shift', L('vite', 'fast') }, { 'Ctrl', L('lent', 'slow') }
    } or nil)
end

-- Garde la case « Noclip » du menu synchro avec le noclip du serveur
-- (activé par sa propre touche ou ailleurs)
CreateThread(function()
    while true do
        local ext = externalNoclip()
        if ext and not noclipEnt then
            local cur = LocalPlayer.state[ext.state] and true or false
            if cur ~= F.noclip then
                F.noclip = cur
                if Dev.open then Dev.Render() end
            end
        end
        Wait(500)
    end
end)

-------------------------------------------------------------------------------
-- Cacher le HUD (captures / vidéos)
-------------------------------------------------------------------------------
F.hideHud = false
function F.SetHideHud(on)
    F.hideHud = on
    DisplayRadar(not on)
    if GetResourceState('noname_hud') == 'started' then pcall(function() exports.noname_hud:SetVisible(not on) end) end
    TriggerEvent('noname_dev:hudHidden', on)
end

CreateThread(function()
    while true do
        if F.hideHud then HideHudAndRadarThisFrame() Wait(0) else Wait(400) end
    end
end)

-------------------------------------------------------------------------------
-- Freecam
-------------------------------------------------------------------------------
F.freecam = false
F.freecamSpeed = 1.0
local fc = {}

function F.SetFreecam(on)
    local ped = PlayerPedId()
    if on == F.freecam then return end
    F.freecam = on
    if on then
        if F.noclip then F.SetNoclip(false) end
        local c, r = GetGameplayCamCoord(), GetGameplayCamRot(2)
        fc.fov = GetGameplayCamFov()
        fc.cam = CreateCamWithParams('DEFAULT_SCRIPTED_CAMERA', c.x, c.y, c.z, r.x, 0.0, r.z, fc.fov, true, 2)
        RenderScriptCams(true, true, 350, true, false)
        FreezeEntityPosition(ped, true)
        Dev.HelpBar('freecam', 'Freecam', {
            { 'W A S D', L('bouger', 'move') }, { L('Souris', 'Mouse'), L('regarder', 'look') },
            { 'E / Q', L('monter / descendre', 'up / down') }, { 'Shift / Ctrl', L('vite / lent', 'fast / slow') },
            { L('Molette', 'Wheel'), 'FOV' }
        })
    else
        RenderScriptCams(false, true, 350, true, false)
        if fc.cam then DestroyCam(fc.cam, false) end
        fc.cam = nil
        ClearFocus()
        FreezeEntityPosition(ped, false)
        Dev.HelpBar('freecam', nil)
    end
end

function F.FreecamInfo()
    if not fc.cam then return nil end
    local c, r = GetCamCoord(fc.cam), GetCamRot(fc.cam, 2)
    return ('coords = vector3(%.2f, %.2f, %.2f), rot = vector3(%.2f, %.2f, %.2f), fov = %.1f'):format(c.x, c.y, c.z, r.x, r.y, r.z, GetCamFov(fc.cam))
end

CreateThread(function()
    while true do
        if F.freecam and fc.cam then
            DisableAllControlActions(0)
            for _, c in ipairs({ 245, 249, 199 }) do EnableControlAction(0, c, true) end -- chat, push-to-talk, pause
            local mx, my = GetDisabledControlNormal(0, 1), GetDisabledControlNormal(0, 2)
            local rot = GetCamRot(fc.cam, 2)
            local sens = fc.fov / 50.0
            local rx = math.max(-89.0, math.min(89.0, rot.x - my * 8.0 * sens))
            local rz = rot.z - mx * 8.0 * sens
            SetCamRot(fc.cam, rx, 0.0, rz, 2)
            local dir = rotToDir(vector3(rx, 0.0, rz))
            local right = vector3(math.cos(math.rad(rz)), math.sin(math.rad(rz)), 0.0)
            local speed = 10.0 * F.freecamSpeed * GetFrameTime()
            if IsDisabledControlPressed(0, 21) then speed = speed * 4.0 end
            if IsDisabledControlPressed(0, 36) then speed = speed * 0.2 end
            local move = vector3(0.0, 0.0, 0.0)
            if IsDisabledControlPressed(0, 32) then move = move + dir end
            if IsDisabledControlPressed(0, 33) then move = move - dir end
            if IsDisabledControlPressed(0, 35) then move = move + right end
            if IsDisabledControlPressed(0, 34) then move = move - right end
            if IsDisabledControlPressed(0, 38) then move = move + vector3(0, 0, 1.0) end
            if IsDisabledControlPressed(0, 44) then move = move - vector3(0, 0, 1.0) end
            local p = GetCamCoord(fc.cam) + move * speed
            SetCamCoord(fc.cam, p.x, p.y, p.z)
            if IsDisabledControlJustPressed(0, 15) then fc.fov = math.max(10.0, fc.fov - 4.0) end
            if IsDisabledControlJustPressed(0, 14) then fc.fov = math.min(110.0, fc.fov + 4.0) end
            SetCamFov(fc.cam, fc.fov)
            SetFocusPosAndVel(p.x, p.y, p.z, 0.0, 0.0, 0.0)
            Wait(0)
        else
            Wait(300)
        end
    end
end)

-------------------------------------------------------------------------------
-- Placement de props
-------------------------------------------------------------------------------
Dev.props = {}

local function propCode(model, obj)
    local c, r = GetEntityCoords(obj), GetEntityRotation(obj, 2)
    return ("{ model = '%s', coords = vector4(%.2f, %.2f, %.2f, %.2f), rot = vector3(%.2f, %.2f, %.2f) }"):format(
        model, c.x, c.y, c.z, GetEntityHeading(obj), r.x, r.y, r.z)
end
Dev.PropCode = propCode

function Dev.PlaceProp(model)
    local hash = tonumber(model) or joaat(model)
    if not IsModelInCdimage(hash) then
        Dev.Notify('err', L('Prop introuvable : ', 'Prop not found: ') .. tostring(model))
        return
    end
    RequestModel(hash)
    local t = GetGameTimer() + 5000
    while not HasModelLoaded(hash) and GetGameTimer() < t do Wait(0) end
    if not HasModelLoaded(hash) then Dev.Notify('err', L('Le modèle ne charge pas', 'Model failed to load')) return end

    Dev.Hide()
    local ped = PlayerPedId()
    local start = GetEntityCoords(ped) + GetEntityForwardVector(ped) * 2.0
    local obj = CreateObject(hash, start.x, start.y, start.z, false, false, false)
    SetModelAsNoLongerNeeded(hash)
    SetEntityAlpha(obj, 170, false)
    SetEntityCollision(obj, false, false)
    FreezeEntityPosition(obj, true)
    local heading, zoff, snap = GetEntityHeading(ped), 0.0, true
    local pos = start
    Dev.HelpBar('place', L('Placement : ', 'Placing: ') .. tostring(model), {
        { 'E', L('poser', 'place') }, { L('Molette', 'Wheel'), L('tourner', 'rotate') },
        { '↑ / ↓', L('hauteur', 'height') }, { 'Shift', L('précis', 'fine') },
        { 'G', L('coller au sol', 'snap to ground') }, { L('Retour', 'Backspace'), L('annuler', 'cancel') }
    })
    local placed = false
    local PLACE_CONTROLS = { 24, 25, 14, 15, 16, 17, 38, 47, 140, 141, 142, 172, 173, 194, 200, 37 }
    while true do
        Wait(0)
        for i = 1, #PLACE_CONTROLS do DisableControlAction(0, PLACE_CONTROLS[i], true) end
        local hit, coords = raycast(40.0)
        if hit then pos = coords end
        local fine = IsControlPressed(0, 21)
        if IsDisabledControlJustPressed(0, 15) or IsDisabledControlJustPressed(0, 17) then heading = heading + (fine and 1.0 or 15.0) end
        if IsDisabledControlJustPressed(0, 14) or IsDisabledControlJustPressed(0, 16) then heading = heading - (fine and 1.0 or 15.0) end
        if IsDisabledControlPressed(0, 172) then zoff = zoff + (fine and 0.002 or 0.02) snap = false end
        if IsDisabledControlPressed(0, 173) then zoff = zoff - (fine and 0.002 or 0.02) snap = false end
        if IsDisabledControlJustPressed(0, 47) then snap = true zoff = 0.0 end
        SetEntityCoordsNoOffset(obj, pos.x, pos.y, pos.z + zoff, false, false, false)
        SetEntityRotation(obj, 0.0, 0.0, heading, 2, false)
        if snap then PlaceObjectOnGroundProperly(obj) end
        if IsDisabledControlJustPressed(0, 38) then placed = true break end
        if IsDisabledControlJustPressed(0, 194) or IsDisabledControlJustPressed(0, 200) then break end
    end
    Dev.HelpBar('place', nil)
    if placed then
        ResetEntityAlpha(obj)
        SetEntityCollision(obj, true, true)
        Dev.props[#Dev.props + 1] = { obj = obj, model = tostring(model) }
        Dev.Copy(propCode(tostring(model), obj), L('Prop posé, code copié', 'Prop placed, code copied'))
    else
        DeleteEntity(obj)
    end
    Dev.blockPause = GetGameTimer() + 600
    Dev.Unhide()
end

function Dev.DeleteProps()
    for _, p in ipairs(Dev.props) do if DoesEntityExist(p.obj) then DeleteEntity(p.obj) end end
    Dev.props = {}
end

AddEventHandler('onResourceStop', function(name)
    if name ~= GetCurrentResourceName() then return end
    Dev.DeleteProps()
    if F.freecam then RenderScriptCams(false, false, 0, true, false) ClearFocus() end
    if F.hideHud then DisplayRadar(true) end
end)

-------------------------------------------------------------------------------
-- Animations
-------------------------------------------------------------------------------
function Dev.PlayAnim(dict, anim, flag)
    if not DoesAnimDictExist(dict) then
        Dev.Notify('err', L('Dictionnaire introuvable : ', 'Dictionary not found: ') .. dict)
        return false
    end
    RequestAnimDict(dict)
    local t = GetGameTimer() + 3000
    while not HasAnimDictLoaded(dict) and GetGameTimer() < t do Wait(0) end
    local ped = PlayerPedId()
    TaskPlayAnim(ped, dict, anim, 8.0, -8.0, -1, flag or 1, 0, false, false, false)
    Wait(200)
    if not IsEntityPlayingAnim(ped, dict, anim, 3) then
        Dev.Notify('err', L('Animation introuvable dans ce dictionnaire', 'Animation not found in this dictionary'))
        return false
    end
    RemoveAnimDict(dict)
    return true
end

function Dev.StopAnim()
    local ped = PlayerPedId()
    ClearPedTasks(ped)
    ClearPedSecondaryTask(ped)
end

-------------------------------------------------------------------------------
-- Spectate
-------------------------------------------------------------------------------
local spec
function Dev.StopSpectate()
    if not spec then return end
    local ped = PlayerPedId()
    NetworkSetInSpectatorMode(false, ped)
    if spec.moved then
        SetEntityCoordsNoOffset(ped, spec.pos.x, spec.pos.y, spec.pos.z, false, false, false)
    end
    FreezeEntityPosition(ped, false)
    SetEntityCollision(ped, true, true)
    if not F.invisible then SetEntityVisible(ped, true, false) end
    spec = nil
    Dev.HelpBar('spectate', nil)
end

function Dev.Spectate(serverId, coords, name)
    if spec then Dev.StopSpectate() end
    local ped = PlayerPedId()
    spec = { pos = GetEntityCoords(ped), target = serverId }
    local player = GetPlayerFromServerId(serverId)
    if player == -1 and coords then
        spec.moved = true
        SetEntityVisible(ped, false, false)
        SetEntityCollision(ped, false, false)
        FreezeEntityPosition(ped, true)
        SetEntityCoordsNoOffset(ped, coords.x, coords.y, coords.z + 30.0, false, false, false)
        local t = GetGameTimer() + 4000
        while player == -1 and GetGameTimer() < t do Wait(100) player = GetPlayerFromServerId(serverId) end
    end
    if player == -1 then
        Dev.StopSpectate()
        Dev.Notify('err', L('Joueur hors de portée', 'Player out of range'))
        return
    end
    NetworkSetInSpectatorMode(true, GetPlayerPed(player))
    Dev.HelpBar('spectate', L('Spectate : ', 'Spectating: ') .. (name or serverId), {
        { '/dev', L('« Arrêter le spectate »', '"Stop spectating"') }
    })
end
function Dev.IsSpectating() return spec ~= nil end

-------------------------------------------------------------------------------
-- Événements reçus du staff
-------------------------------------------------------------------------------
RegisterNetEvent('noname_dev:freeze', function(state)
    local ped = PlayerPedId()
    FreezeEntityPosition(ped, state)
    local veh = GetVehiclePedIsIn(ped, false)
    if veh ~= 0 then FreezeEntityPosition(veh, state) end
end)

RegisterNetEvent('noname_dev:announce', function(text, from, private)
    SendNUIMessage({ action = 'announce', text = text, from = from,
        label = private and L('Message du staff', 'Staff message') or L('Annonce du staff', 'Staff announcement') })
    PlaySoundFrontend(-1, 'CHECKPOINT_PERFECT', 'HUD_MINI_GAME_SOUNDSET', true)
end)

-------------------------------------------------------------------------------
-- Véhicule : clés, propriétés, infos
-------------------------------------------------------------------------------
function Dev.GiveKeys(veh)
    local plate = GetVehicleNumberPlateText(veh)
    TriggerEvent('vehiclekeys:client:SetOwner', plate)
    TriggerServerEvent('qb-vehiclekeys:server:AcquireVehicleKeys', plate)
    if GetResourceState('qs-vehiclekeys') == 'started' then
        pcall(function() exports['qs-vehiclekeys']:GiveKeys(plate, GetDisplayNameFromVehicleModel(GetEntityModel(veh)), true) end)
    end
    if GetResourceState('wasabi_carlock') == 'started' then pcall(function() exports.wasabi_carlock:GiveKey(plate) end) end
    if GetResourceState('MrNewbVehicleKeys') == 'started' then pcall(function() exports.MrNewbVehicleKeys:GiveKeys(veh) end) end
end

function Dev.VehicleProps(veh)
    if GetResourceState('es_extended') == 'started' then
        local ok, props = pcall(function() return exports.es_extended:getSharedObject().Game.GetVehicleProperties(veh) end)
        if ok and props then return props end
    end
    if GetResourceState('qb-core') == 'started' then
        local ok, props = pcall(function() return exports['qb-core']:GetCoreObject().Functions.GetVehicleProperties(veh) end)
        if ok and props then return props end
    end
    return {
        model = GetEntityModel(veh), plate = GetVehicleNumberPlateText(veh),
        color1 = select(1, GetVehicleColours(veh)), color2 = select(2, GetVehicleColours(veh)),
        livery = GetVehicleLivery(veh)
    }
end

-------------------------------------------------------------------------------
-- v2.1 · point visé (laser) ou position des pieds
-------------------------------------------------------------------------------
local function aimOrFeet()
    if F.laser then
        local hit, c = raycast(80.0)
        if hit then return c end
    end
    local ped = PlayerPedId()
    local c = GetEntityCoords(ped)
    return vector3(c.x, c.y, c.z - 0.98)
end
Dev.AimOrFeet = aimOrFeet

-------------------------------------------------------------------------------
-- Créateur de zones (ox_lib / PolyZone)
-------------------------------------------------------------------------------
local Z = F.zone

function Dev.ZoneStart()
    Z.active = true
    Dev.HelpBar('zone', L('Zone : ', 'Zone: ') .. #Z.points .. ' points', {
        { 'E', L('ajouter un point', 'add point') }, { 'G', L('retirer le dernier', 'remove last') },
        { 'Laser', L('point visé si actif', 'aimed point if on') }, { '/dev', L('copier / terminer', 'copy / finish') }
    })
end

function Dev.ZoneStop()
    Z.active = false
    Dev.HelpBar('zone', nil)
end

function Dev.ZoneClear() Z.points = {} if Z.active then Dev.ZoneStart() end end

function Dev.ZoneAdd(c)
    Z.points[#Z.points + 1] = c or aimOrFeet()
    PlaySoundFrontend(-1, 'SELECT', 'HUD_FRONTEND_DEFAULT_SOUNDSET', true)
    if Z.active then Dev.ZoneStart() end
end

function Dev.ZoneUndo()
    if #Z.points > 0 then table.remove(Z.points) end
    if Z.active then Dev.ZoneStart() end
end

local function zoneBounds()
    local minZ, maxZ = math.huge, -math.huge
    for _, p in ipairs(Z.points) do minZ = math.min(minZ, p.z) maxZ = math.max(maxZ, p.z) end
    return minZ, math.max(maxZ, minZ) + Z.thickness
end

function Dev.ZoneCode(kind)
    if #Z.points < 3 then return nil end
    local lines = {}
    if kind == 'polyzone' then
        local minZ, maxZ = zoneBounds()
        lines[1] = 'PolyZone:Create({'
        for _, p in ipairs(Z.points) do lines[#lines + 1] = ('    vector2(%.2f, %.2f),'):format(p.x, p.y) end
        lines[#lines + 1] = ("}, { name = 'zone', minZ = %.2f, maxZ = %.2f, debugPoly = true })"):format(minZ, maxZ)
    elseif kind == 'points' then
        for _, p in ipairs(Z.points) do lines[#lines + 1] = ('vec3(%.2f, %.2f, %.2f),'):format(p.x, p.y, p.z) end
    else
        lines[1] = 'lib.zones.poly({'
        lines[2] = '    points = {'
        for _, p in ipairs(Z.points) do lines[#lines + 1] = ('        vec3(%.2f, %.2f, %.2f),'):format(p.x, p.y, p.z + Z.thickness / 2) end
        lines[#lines + 1] = '    },'
        lines[#lines + 1] = ('    thickness = %.1f,'):format(Z.thickness)
        lines[#lines + 1] = '    debug = true,'
        lines[#lines + 1] = '})'
    end
    return table.concat(lines, '\n')
end

CreateThread(function()
    while true do
        local n = #Z.points
        if Z.active or n > 0 then
            if Z.active then
                DisableControlAction(0, 38, true)
                DisableControlAction(0, 47, true)
                if IsDisabledControlJustPressed(0, 38) then Dev.ZoneAdd() end
                if IsDisabledControlJustPressed(0, 47) then Dev.ZoneUndo() end
            end
            local h = Z.thickness
            for i = 1, n do
                local a = Z.points[i]
                local b = Z.points[i % n + 1]
                local last = (i == n)
                local r, g, bl = 77, 163, 255
                if last then r, g, bl = 255, 200, 60 end
                DrawLine(a.x, a.y, a.z, a.x, a.y, a.z + h, 77, 163, 255, 220)
                if n > 1 then
                    DrawLine(a.x, a.y, a.z, b.x, b.y, b.z, r, g, bl, 220)
                    DrawLine(a.x, a.y, a.z + h, b.x, b.y, b.z + h, r, g, bl, 220)
                end
                DrawMarker(28, a.x, a.y, a.z, 0, 0, 0, 0, 0, 0, 0.12, 0.12, 0.12, 77, 163, 255, 220, false, false, 2, false, nil, nil, false)
            end
            if Z.active then
                local c = aimOrFeet()
                DrawMarker(28, c.x, c.y, c.z, 0, 0, 0, 0, 0, 0, 0.1, 0.1, 0.1, 255, 255, 255, 180, false, false, 2, false, nil, nil, false)
                if n > 0 then
                    local l = Z.points[n]
                    DrawLine(l.x, l.y, l.z, c.x, c.y, c.z, 255, 255, 255, 120)
                end
            end
            Wait(0)
        else
            Wait(300)
        end
    end
end)

-------------------------------------------------------------------------------
-- Règle : distance entre deux points
-------------------------------------------------------------------------------
F.measureA = nil
function Dev.MeasureStart()
    F.measureA = aimOrFeet()
    F.measuring = true
    Dev.HelpBar('measure', L('Mesure', 'Measure'), {
        { 'E', L('nouveau point A', 'new point A') }, { 'G', L('copier la distance', 'copy distance') },
        { 'Laser', L('point visé si actif', 'aimed point if on') }
    })
end
function Dev.MeasureStop()
    F.measuring = false
    F.measureA = nil
    Dev.HelpBar('measure', nil)
end
function Dev.MeasureDistance()
    if not F.measureA then return nil end
    return #(aimOrFeet() - F.measureA)
end

CreateThread(function()
    while true do
        if F.measuring and F.measureA then
            local a, b = F.measureA, aimOrFeet()
            local d = #(b - a)
            DrawLine(a.x, a.y, a.z, b.x, b.y, b.z, 255, 200, 60, 230)
            DrawMarker(28, a.x, a.y, a.z, 0, 0, 0, 0, 0, 0, 0.1, 0.1, 0.1, 255, 200, 60, 230, false, false, 2, false, nil, nil, false)
            drawText3D((a + b) / 2 + vector3(0, 0, 0.3), ('~y~%.2f m~w~  (Δz %.2f)'):format(d, b.z - a.z), 0.35)
            DisableControlAction(0, 38, true)
            DisableControlAction(0, 47, true)
            if IsDisabledControlJustPressed(0, 38) then F.measureA = b end
            if IsDisabledControlJustPressed(0, 47) then Dev.Copy(('%.2f'):format(d), L('Distance copiée', 'Distance copied')) end
            Wait(0)
        else
            Wait(300)
        end
    end
end)

-------------------------------------------------------------------------------
-- Monde : vitesse du temps, visions, densité (local)
-------------------------------------------------------------------------------
F.timeScale, F.density, F.nightVision, F.thermal = 1.0, 1.0, false, false

function F.SetNightVision(on) F.nightVision = on SetNightvision(on) if on then F.thermal = false SetSeethrough(false) end end
function F.SetThermal(on) F.thermal = on SetSeethrough(on) if on then F.nightVision = false SetNightvision(false) end end

CreateThread(function()
    local scaled = false
    while true do
        local busy = false
        if F.timeScale < 1.0 then
            busy, scaled = true, true
            SetTimeScale(F.timeScale)
        elseif scaled then
            scaled = false
            SetTimeScale(1.0)
        end
        if F.density < 1.0 then
            busy = true
            local d = F.density
            SetVehicleDensityMultiplierThisFrame(d)
            SetRandomVehicleDensityMultiplierThisFrame(d)
            SetParkedVehicleDensityMultiplierThisFrame(d)
            SetPedDensityMultiplierThisFrame(d)
            SetScenarioPedDensityMultiplierThisFrame(d, d)
            if not F._dens then F._dens = true SetGarbageTrucks(false) SetRandomBoats(false) end
        elseif F._dens then
            F._dens = false
            SetGarbageTrucks(true)
            SetRandomBoats(true)
        end
        Wait(busy and 0 or 500)
    end
end)

-------------------------------------------------------------------------------
-- PNJ de test
-------------------------------------------------------------------------------
Dev.peds = {}
function Dev.SpawnPed(model, freeze)
    local hash = tonumber(model) or joaat(model)
    if not IsModelInCdimage(hash) or not IsModelAPed(hash) then
        Dev.Notify('err', L('Ped introuvable : ', 'Ped not found: ') .. tostring(model))
        return
    end
    RequestModel(hash)
    local t = GetGameTimer() + 5000
    while not HasModelLoaded(hash) and GetGameTimer() < t do Wait(0) end
    if not HasModelLoaded(hash) then Dev.Notify('err', L('Le modèle ne charge pas', 'Model failed to load')) return end
    local me = PlayerPedId()
    local pos = GetEntityCoords(me) + GetEntityForwardVector(me) * 2.0
    local ped = CreatePed(4, hash, pos.x, pos.y, pos.z - 0.98, GetEntityHeading(me) + 180.0, false, true)
    SetModelAsNoLongerNeeded(hash)
    SetEntityInvincible(ped, true)
    SetBlockingOfNonTemporaryEvents(ped, true)
    SetPedFleeAttributes(ped, 0, false)
    SetPedCanRagdoll(ped, false)
    if freeze then FreezeEntityPosition(ped, true) end
    Dev.peds[#Dev.peds + 1] = { ped = ped, model = tostring(model) }
    Dev.Notify('ok', L('PNJ créé : ', 'NPC spawned: ') .. tostring(model))
    return ped
end

function Dev.DeletePeds()
    for _, p in ipairs(Dev.peds) do if DoesEntityExist(p.ped) then DeleteEntity(p.ped) end end
    Dev.peds = {}
end

-------------------------------------------------------------------------------
-- Testeur de particules
-------------------------------------------------------------------------------
Dev.ptfx = {}
function Dev.PlayPtfx(dict, name, loop, scale)
    RequestNamedPtfxAsset(dict)
    local t = GetGameTimer() + 4000
    while not HasNamedPtfxAssetLoaded(dict) and GetGameTimer() < t do Wait(0) end
    if not HasNamedPtfxAssetLoaded(dict) then
        Dev.Notify('err', L('Asset introuvable : ', 'Asset not found: ') .. dict)
        return false
    end
    local me = PlayerPedId()
    local c = F.laser and aimOrFeet() or (GetEntityCoords(me) + GetEntityForwardVector(me) * 3.0 - vector3(0, 0, 0.9))
    UseParticleFxAssetNextCall(dict)
    local ok
    if loop then
        local h = StartParticleFxLoopedAtCoord(name, c.x, c.y, c.z, 0.0, 0.0, 0.0, scale + 0.0, false, false, false, false)
        ok = h and h ~= 0
        if ok then Dev.ptfx[#Dev.ptfx + 1] = h end
    else
        ok = StartParticleFxNonLoopedAtCoord(name, c.x, c.y, c.z, 0.0, 0.0, 0.0, scale + 0.0, false, false, false)
    end
    if not ok then Dev.Notify('err', L('Effet introuvable dans cet asset : ', 'Effect not found in this asset: ') .. name) end
    return ok
end

function Dev.StopPtfx()
    for _, h in ipairs(Dev.ptfx) do StopParticleFxLooped(h, false) RemoveParticleFx(h, false) end
    Dev.ptfx = {}
end

-------------------------------------------------------------------------------
-- Testeur de blips
-------------------------------------------------------------------------------
F.blipT = { sprite = 1, color = 3, scale = 0.9, name = 'Blip test', short = true, preview = false }
Dev.blips = {}
local previewBlip

local function applyBlip(b, t)
    SetBlipSprite(b, t.sprite)
    SetBlipColour(b, t.color)
    SetBlipScale(b, t.scale + 0.0)
    SetBlipAsShortRange(b, t.short)
    BeginTextCommandSetBlipName('STRING')
    AddTextComponentSubstringPlayerName(t.name)
    EndTextCommandSetBlipName(b)
end

function Dev.BlipRefresh()
    local t = F.blipT
    if t.preview then
        local c = GetEntityCoords(PlayerPedId())
        if not previewBlip or not DoesBlipExist(previewBlip) then previewBlip = AddBlipForCoord(c.x, c.y, c.z) end
        SetBlipCoords(previewBlip, c.x, c.y, c.z)
        applyBlip(previewBlip, t)
        SetBlipAsShortRange(previewBlip, false)
    elseif previewBlip then
        RemoveBlip(previewBlip)
        previewBlip = nil
    end
end

function Dev.BlipPlace()
    local c = GetEntityCoords(PlayerPedId())
    local b = AddBlipForCoord(c.x, c.y, c.z)
    applyBlip(b, F.blipT)
    Dev.blips[#Dev.blips + 1] = { blip = b, coords = c, sprite = F.blipT.sprite, color = F.blipT.color, name = F.blipT.name }
end

function Dev.DeleteBlips()
    for _, b in ipairs(Dev.blips) do if DoesBlipExist(b.blip) then RemoveBlip(b.blip) end end
    Dev.blips = {}
end

function Dev.BlipCode()
    local t, c = F.blipT, GetEntityCoords(PlayerPedId())
    return table.concat({
        ('local blip = AddBlipForCoord(%.2f, %.2f, %.2f)'):format(c.x, c.y, c.z),
        ('SetBlipSprite(blip, %d)'):format(t.sprite),
        ('SetBlipColour(blip, %d)'):format(t.color),
        ('SetBlipScale(blip, %.2f)'):format(t.scale),
        ('SetBlipAsShortRange(blip, %s)'):format(tostring(t.short)),
        "BeginTextCommandSetBlipName('STRING')",
        ("AddTextComponentSubstringPlayerName('%s')"):format(t.name:gsub("'", "\\'")),
        'EndTextCommandSetBlipName(blip)'
    }, '\n')
end

-------------------------------------------------------------------------------
-- Testeur de markers
-------------------------------------------------------------------------------
F.markerT = { type = 1, color = 1, alpha = 160, scale = 1.0, height = 1.0, bob = false, rotate = false, face = false, preview = false }
F.MarkerColors = {
    { 'Bleu', 61, 139, 255 }, { 'Rouge', 239, 68, 68 }, { 'Vert', 34, 197, 94 }, { 'Jaune', 234, 179, 8 },
    { 'Orange', 249, 115, 22 }, { 'Violet', 139, 92, 246 }, { 'Cyan', 6, 182, 212 }, { 'Blanc', 255, 255, 255 }
}

local function markerPos()
    local ped = PlayerPedId()
    local c = GetEntityCoords(ped) + GetEntityForwardVector(ped) * 3.0
    return vector3(c.x, c.y, c.z - 0.98)
end

function Dev.MarkerCode()
    local t = F.markerT
    local col = F.MarkerColors[t.color]
    local p = markerPos()
    return ('DrawMarker(%d, %.2f, %.2f, %.2f, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, %.2f, %.2f, %.2f, %d, %d, %d, %d, %s, %s, 2, %s, nil, nil, false)')
        :format(t.type, p.x, p.y, p.z, t.scale, t.scale, t.height, col[2], col[3], col[4], t.alpha,
            tostring(t.bob), tostring(t.face), tostring(t.rotate))
end

CreateThread(function()
    while true do
        local t = F.markerT
        if t.preview then
            local col = F.MarkerColors[t.color]
            local p = markerPos()
            DrawMarker(t.type, p.x, p.y, p.z, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, t.scale + 0.0, t.scale + 0.0, t.height + 0.0,
                col[2], col[3], col[4], t.alpha, t.bob, t.face, 2, t.rotate, nil, nil, false)
            Wait(0)
        else
            Wait(400)
        end
    end
end)

AddEventHandler('onResourceStop', function(name)
    if name ~= GetCurrentResourceName() then return end
    Dev.DeleteBlips()
    if previewBlip then RemoveBlip(previewBlip) end
end)

AddEventHandler('onResourceStop', function(name)
    if name ~= GetCurrentResourceName() then return end
    Dev.DeletePeds()
    Dev.StopPtfx()
    if F.timeScale < 1.0 then SetTimeScale(1.0) end
    if F.nightVision then SetNightvision(false) end
    if F.thermal then SetSeethrough(false) end
end)