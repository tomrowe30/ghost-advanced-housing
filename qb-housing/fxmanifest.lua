fx_version 'cerulean'
game 'gta5'

author 'qb-housing'
description 'QBCore Housing System with Furniture, Keys & Instancing'
version '1.0.0'

shared_scripts {
    '@qb-core/shared/locale.lua',
    'shared/config.lua',
}

client_scripts {
    'client/main.lua',
    'client/furniture.lua',
}

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'server/main.lua',
}

dependencies {
    'qb-core',
    'oxmysql',
    'ox_lib',
}

lua54 'yes'
