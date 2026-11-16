fx_version 'cerulean'
game 'gta5'
description 'AK47 MultiJob Management System'
version '1.0.1'
author 'MenanAk47'
lua54 'yes'

ui_page 'web/index.html'
--ui_page 'http://localhost:5173'

files {
    'web/**/*',
}

shared_scripts {
    '@ak47_lib/init.lua',
    'config.lua',
    'locales/locale.lua',
    'locales/en.lua',
}

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'server/main.lua',
}

client_scripts {
    'client/main.lua',
}

dependencies {
    'ak47_lib',
}
