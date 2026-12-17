<div align="center">

<img src="docs/banner.jpg" alt="NoName Dev — free FiveM developer menu" width="100%">

# NoName Dev — free FiveM developer menu

**One menu, every dev tool: type `/dev` and everything is right there.**<br>
Search · favorites · entity editor · event spy · zone creator · ESX, QBCore, Qbox & Standalone

![FiveM](https://img.shields.io/badge/FiveM-ready-65a1ff?style=flat-square)
![ESX](https://img.shields.io/badge/ESX-compatible-65a1ff?style=flat-square)
![QBCore](https://img.shields.io/badge/QBCore-compatible-65a1ff?style=flat-square)
![Qbox](https://img.shields.io/badge/Qbox-compatible-65a1ff?style=flat-square)
![Price](https://img.shields.io/badge/price-free-2ea043?style=flat-square)

[🛒 More scripts](https://nonamescripts.com) · [💬 Discord](https://discord.gg/STDkcZeuqT)

</div>

---

<p align="center">
  <img src="docs/screenshots/1-home.jpg" width="49%" alt="Home page">
  <img src="docs/screenshots/2-search.jpg" width="49%" alt="Search the whole menu">
</p>

## 📦 Installation

1. Download **`noname_dev.zip`** from the [latest release](https://github.com/NoNameScriptsFiveM/noname-dev/releases/latest) — the folder already has the right name. (Using **Code → Download ZIP** instead? Rename the folder to `noname_dev`.)
2. Put it in your `resources` folder.
3. Add this line to your `server.cfg`, **after** your framework and inventory:
   ```cfg
   ensure noname_dev
   ```
4. Optional, for the **Refresh** button (detect new resources):
   ```cfg
   add_ace resource.noname_dev command.refresh allow
   ```
5. Edit `config.lua` if you want: language (EN / FR), permissions, quick lists. Framework and inventory are detected automatically. No dependency (ox_lib not required).

## Controls
- Arrow keys: move / change value · Enter: select · Backspace: back · Esc: close
- **X**: add / remove a favorite (shown on the home page)
- **F9** (rebindable): mouse mode — drag the header, click items, wheel, right-click = back, click the breadcrumb to jump back
- Position, accent colour, per-category colours, size and language are saved per player

## Home
Profile card (name, ID, group, job, health, armor, cash, bank), **search the whole menu**, **clean all**, favorites, 8 quick toggles (noclip, god, invisible, coords, laser, freecam, hide HUD, entity labels), copy coords (←→ to choose the format) and 14 category tiles.

## Copy coordinates
Formats: `vector3`, `vector4`, `vec3()`, `vec4()`, **vector4 on the ground**, `x, y, z`, `{ x, y, z, w }`, JSON, heading.
FiveM's browser only writes to the Windows clipboard after a key press or click inside the menu: when you copy with the keyboard or a hotkey, a **"Ready to copy"** card appears — press **Enter** (or Ctrl+C) and it is copied. In mouse mode a click copies directly. Every copy goes to **Tools › Copy history** (last 20).

## Categories
- **Player**: heal (health + hunger/thirst/stress), revive, health/armor sliders, godmode, noclip, invisible, super jump, fast run, stamina, never wanted, infinite ammo, clean, reload skin, change ped, freemode
- **Job**: every job with grades, duty (QB), unemployed, by name
- **Resources**: restart / start / stop, "restart last", recent, favourites, search, refresh; critical resources ask for confirmation
- **Teleport**: waypoint, coordinates, previous position, saved spots, places
- **Vehicles**: catalog of every vehicle by class (add-ons included) + search, repair, wash, flip, max performance, fuel, keys, engine, doors, colour, livery, neons, extras, plate, godmode, copy model / ESX-QB props JSON, delete
- **Weapons**: given **into the inventory** (ox_inventory / qs / QB items, ESX loadout) with ammo
- **Inventory**: give cash/bank, remove / set, give items (search + quantity), clear inventory
- **Players**: goto, bring, spectate, freeze, revive, heal, set job, give items / money / weapons, open inventory, private message, copy ID / license, kick
- **Creation**: freecam, hide HUD, prop placement (code copied), **bone attach tester**, **blip & marker tester**, **zone creator** (ox_lib `lib.zones.poly`, PolyZone or vec3 list), **test NPCs**, **particle tester**, animation tester, clothing tester
- **Tools**: coords overlay, aim laser (E coords · G model · X edit · H delete), entity labels, **entity editor**, **event spy**, ruler, copy history, trigger client / server events with JSON args, run command, hashes, interior
- **Coordinates**, **World** (time, weather, blackout, clear area, slow motion, density, night / thermal vision), **Server** (info, announcement, staff log, delete empty vehicles), **Settings**

## New in 2.3
- **Search**: type a few letters ("repair", "weather") and run any action from the results.
- **Favorites**: press X on any item to pin it on the home page (max 12).
- **Clean all**: removes everything you spawned while testing (props, NPCs, blips, particles, zone, ruler, attached prop, your last empty vehicle).
- **Bone attach tester**: 16 props (phone, tablet, radio, coffee, clipboard…) on 12 bones, live position / rotation sliders, play an animation, copy `AttachEntityToEntity` code. It refuses to start with a weapon in hand and never touches weapons or your inventory.
- **Entity editor**: aim with the laser and press X (or Tools › Edit aimed entity): move, rotate, freeze, collision, place on ground, bring in front of you, copy coords, delete. Players are excluded.
- **Event spy**: live list of received events with their data. FiveM can't listen to *every* event, so it watches an editable list (ESX, QB, ox, baseevents) + game events (damage, deaths…) + all state bags. Filter, pause, copy.

## Hotkeys
Unbound by default (`Config.Hotkeys`). Each staff member binds them in Esc › Settings › Key Bindings › FiveM, search "NoName Dev":
noclip, aim laser, coords overlay, freecam, TP to waypoint, copy coords, heal + revive, repair vehicle, search, clean all, edit aimed entity.

## Noclip
If a server noclip listed in `Config.ExternalNoclip` is running, the menu's Noclip button uses it (same key, speed and permission). Otherwise the built-in noclip is used.

## Permissions (ranks)
`Config.Ranks` gives each group a level (ESX group, QB permission or ACE `group.<name>`): owner/god 100, superadmin 90, admin/dev 80, mod 50, helper 10.
`Config.MinRank = 80` → **admins only** open the menu. ACE `noname_dev.use` = `Config.AceRank`.
`Config.Permissions` sets the level needed per server action (money, items, weapons, job, resources, kick, announce, server-wide cleanup…).
Every server action is checked server side and written to the staff log (menu + console).

## Discord logs
Disabled by default. Set `Config.Discord.webhook`, or better in server.cfg: `set noname_dev_webhook "https://discord.com/api/webhooks/..."`.

## Performance
Idle: no per-frame work. Navigation only moves the highlight, live pages only patch the changed cells.

---

<div align="center">

### Like it? Check out our premium scripts

[**WeaponCraft**](https://nonamescripts.com/scripts/weaponcraft) · [**Gear**](https://nonamescripts.com/scripts/gear) · [**Posters**](https://nonamescripts.com/scripts/posters) · [**Phone**](https://nonamescripts.com/scripts/phone) · [**Multichar**](https://nonamescripts.com/scripts/multichar) · [**Clothing**](https://nonamescripts.com/scripts/clothing) · [**Pause Menu**](https://nonamescripts.com/scripts/pausemenu) · [**Rewind**](https://nonamescripts.com/scripts/rewind)

Free too: [**NoName HUD**](https://github.com/NoNameScriptsFiveM/noname-hud) · [**NoName Car HUD**](https://github.com/NoNameScriptsFiveM/noname-vehiclehud) · [**NoName Loading Screen**](https://github.com/NoNameScriptsFiveM/noname-loadscreen)

⭐ If this helped your server, leave a star — it really helps!

Made by [**NoName Scripts**](https://nonamescripts.com)

</div>
