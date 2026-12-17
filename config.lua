Config = {}

-- 'auto' | 'esx' | 'qb' | 'qbx' | 'standalone'
Config.Framework = 'auto'

-- Langue du menu / Menu language : 'fr' | 'en'
Config.Locale = 'en'

-- Commande d'ouverture / Open command
Config.Command = 'dev'

-- Touche d'ouverture (modifiable dans Paramètres > Raccourcis FiveM). '' = aucune
-- Open key (rebindable in FiveM key bindings). '' = none
Config.OpenKey = ''

-- Touche du mode souris (déplacer le menu / cliquer). Rebindable.
-- Mouse mode key (drag the menu / click items). Rebindable.
Config.MouseKey = 'F9'

-------------------------------------------------------------------------------
-- PERMISSIONS PAR RANG / RANK PERMISSIONS
-------------------------------------------------------------------------------
-- Niveau de chaque groupe (ESX group / QB permission / ACE group.<nom>).
-- Level of each group. Higher = more power.
Config.Ranks = {
    owner = 100, god = 100,
    superadmin = 90,
    admin = 80, dev = 80,
    mod = 50, moderator = 50,
    helper = 10, support = 10
}

-- Niveau minimum pour ouvrir le menu. 80 = admins seulement (pas les modos).
-- Minimum level to open the menu. 80 = admins only (no moderators).
Config.MinRank = 80

-- L'ACE 'noname_dev.use' donne ce niveau / ACE 'noname_dev.use' grants this level
Config.AceRank = 100

-- Niveau requis par action serveur (nom de rang ou nombre). Absent = Config.MinRank.
-- Required level per server action (rank name or number). Missing = Config.MinRank.
-- Ex. pour laisser les modos ouvrir le menu mais pas donner d'argent :
-- Config.MinRank = 50 puis money = 'admin', item = 'admin', weapon = 'admin'…
Config.Permissions = {
    money = 'admin',          -- donner / retirer de l'argent
    item = 'admin',           -- donner des items
    weapon = 'admin',         -- donner des armes
    clearInventory = 'admin', -- vider un inventaire
    setJob = 'admin',         -- mettre un job
    resource = 'admin',       -- restart / start / stop
    refresh = 'admin',
    kick = 'admin',
    freeze = 'admin',
    announce = 'admin',
    message = 'admin',
    cleanVehicles = 'admin',  -- supprimer les véhicules vides de tout le serveur
    -- Note : ESX Legacy récent n'a que 'user' et 'admin'. Ne mets 'superadmin' que si ce groupe existe chez toi.
}

-------------------------------------------------------------------------------
-- LOGS DISCORD / DISCORD LOGS
-------------------------------------------------------------------------------
-- Vide = désactivé. Tu peux aussi mettre le webhook dans server.cfg (plus sûr) :
-- Empty = disabled. You can also set it in server.cfg (safer):
--   set noname_dev_webhook "https://discord.com/api/webhooks/..."
Config.Discord = {
    webhook = '',
    name = 'NoName Dev',
    color = 3967999 -- #3d8bff
}

-- Ressources qui demandent une confirmation avant restart/stop
-- Resources that need a confirmation before restart/stop
Config.CriticalResources = {
    'es_extended', 'qb-core', 'qbx_core', 'oxmysql', 'ox_lib', 'ox_inventory',
    'spawnmanager', 'sessionmanager', 'mapmanager', 'monitor', 'txAdmin'
}

-- Lieux de téléportation rapides / Quick teleport spots (label_en = nom anglais, optionnel / optional English name)
Config.Locations = {
    { label = 'Mission Row PD',      coords = vector4(428.23, -984.28, 29.76, 3.0) },
    { label = 'Pillbox Hospital',    coords = vector4(298.67, -584.39, 43.26, 70.0) },
    { label = 'Legion Square',       coords = vector4(195.17, -933.77, 29.70, 144.0) },
    { label = 'LS Customs (Burton)', coords = vector4(-365.43, -131.80, 37.88, 69.0) },
    { label = 'Aéroport LSIA', label_en = 'LSIA Airport', coords = vector4(-1037.75, -2737.85, 20.17, 330.0) },
    { label = 'Sandy Shores',        coords = vector4(1853.40, 3686.77, 34.27, 210.0) },
    { label = 'Paleto Bay',          coords = vector4(-448.35, 6011.04, 31.72, 315.0) },
    { label = 'Mont Chiliad', label_en = 'Mount Chiliad', coords = vector4(501.78, 5604.62, 797.91, 175.0) },
    { label = 'Vinewood Sign',       coords = vector4(711.36, 1198.13, 348.53, 0.0) },
    { label = 'Fort Zancudo',        coords = vector4(-2047.40, 3132.10, 32.81, 60.0) },
}

-- Véhicules rapides / Quick vehicles
Config.Vehicles = {
    'adder', 'zentorno', 't20', 'sultan', 'kuruma', 'police', 'police3', 'ambulance',
    'flatbed', 'sanchez', 'bmx', 'buzzard2', 'frogger', 'dinghy', 'insurgent'
}

-- Armes rapides / Quick weapons
Config.Weapons = {
    'WEAPON_PISTOL', 'WEAPON_COMBATPISTOL', 'WEAPON_SMG', 'WEAPON_CARBINERIFLE',
    'WEAPON_PUMPSHOTGUN', 'WEAPON_SNIPERRIFLE', 'WEAPON_STUNGUN', 'WEAPON_FLASHLIGHT',
    'WEAPON_NIGHTSTICK', 'WEAPON_KNIFE', 'WEAPON_PETROLCAN', 'WEAPON_FIREEXTINGUISHER'
}

-- Props rapides (placement) / Quick props
Config.Props = {
    'prop_barrier_work05', 'prop_roadcone02a', 'prop_bench_01a', 'prop_table_03', 'prop_chair_01a',
    'prop_toolchest_05', 'prop_tool_bench02', 'prop_boombox_01', 'prop_cs_cardbox_01', 'prop_atm_01',
    'prop_vend_soda_01', 'prop_parknmeter_01', 'prop_ld_greenscreen_01', 'prop_tv_flat_01'
}

-- Scénarios rapides / Quick scenarios
Config.Scenarios = {
    'WORLD_HUMAN_SMOKING', 'WORLD_HUMAN_CLIPBOARD', 'WORLD_HUMAN_HAMMERING', 'WORLD_HUMAN_WELDING',
    'WORLD_HUMAN_COP_IDLES', 'WORLD_HUMAN_GUARD_STAND', 'WORLD_HUMAN_LEANING', 'WORLD_HUMAN_SEAT_WALL',
    'WORLD_HUMAN_MUSICIAN', 'WORLD_HUMAN_PARTYING', 'PROP_HUMAN_SEAT_CHAIR', 'CODE_HUMAN_MEDIC_TEND_TO_DEAD',
    'WORLD_HUMAN_MECHANIC', 'WORLD_HUMAN_STAND_MOBILE'
}

-- PNJ de test rapides / Quick test NPCs
Config.Peds = {
    'a_m_y_business_01', 'a_f_y_business_01', 's_m_y_cop_01', 's_m_m_paramedic_01', 's_m_y_construct_01',
    'a_m_m_farmer_01', 'g_m_y_ballaeast_01', 'mp_m_shopkeep_01', 's_m_m_security_01', 'a_c_shepherd'
}

-- Particules rapides { asset, effet } / Quick particles { asset, effect }
Config.Particles = {
    { 'core', 'exp_grd_bzgas_smoke' },
    { 'core', 'ent_sht_electrical_box' },
    { 'core', 'exp_grd_grenade_smoke' },
    { 'scr_rcbarry2', 'scr_clown_appears' },
    { 'scr_rcbarry1', 'scr_alien_disintegrate' },
    { 'scr_trevor1', 'scr_trev1_trailer_boosh' },
    { 'scr_indep_fireworks', 'scr_indep_firework_trailburst' }
}

-- Touches par défaut des raccourcis ('' = aucune, chaque joueur assigne la sienne dans FiveM)
-- Default hotkeys ('' = none, each player binds their own in FiveM settings)
Config.Hotkeys = {
    noclip = '', laser = '', coords = '', freecam = '', tpgps = '', copycoords = '', heal = '', repair = '',
    search = '', cleanall = '', edit = ''
}

-- Noclip du serveur : si une de ces ressources tourne, le bouton Noclip du menu
-- l'utilise (même touche, même vitesse, même permission) au lieu du noclip intégré.
-- Server noclip: if one of these resources runs, the menu's Noclip uses it instead of the built-in one.
--   resource = nom de la ressource · command = commande qui l'active/désactive · state = clé du state bag joueur
Config.ExternalNoclip = {
    { resource = 'noname_noclip', command = 'vice_noclip', state = 'vice_noclip' },
}

-- Journal console des actions staff / Console log of staff actions
Config.Log = true
