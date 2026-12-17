-- Détection du framework / Framework detection (ESX · QBCore · Qbox · standalone)

local function running(name)
    local s = GetResourceState(name)
    return s == 'started' or s == 'starting'
end
IsResourceRunning = running

function DetectFramework()
    local fw = Config.Framework or 'auto'
    if fw ~= 'auto' then return fw end
    if running('qbx_core') then return 'qbx' end
    if running('qb-core') then return 'qb' end
    if running('es_extended') then return 'esx' end
    return 'standalone'
end

function DetectInventory()
    if running('ox_inventory') then return 'ox' end
    if running('qs-inventory') then return 'qs' end
    return 'framework'
end
