fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'noname_dev'
author 'NoName Scripts'
description 'Developer menu /dev · ESX / QBCore / Qbox · FR / EN'
version '2.3.0'

shared_scripts {
    'config.lua',
    'shared/framework.lua'
}

server_scripts {
    'server/bridge.lua',
    'server/main.lua'
}

client_scripts {
    'client/main.lua',
    'client/features.lua',
    'client/menus.lua',
    'client/extra.lua'
}

ui_page 'html/index.html'

files {
    'html/index.html',
    'html/style.css',
    'html/script.js'
}

-- Standard version (Cfx Asset Escrow): these files stay readable and editable
escrow_ignore {
    'config.lua',
    'README.md',
    'shared/framework.lua',
    'server/bridge.lua',
}
