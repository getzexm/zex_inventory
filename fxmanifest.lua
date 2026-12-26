-- zex_inventory: the items of your server, what they do, and the window that shows them.
-- Change the keys and the distances in config.lua, the items in items.lua. Their pictures: page/images/<name of the item>.png
fx_version 'cerulean'
game 'gta6'
lua54 'yes'

name 'zex_inventory'
description 'The inventory: the window, food, care, bags, tools, weapons, ammo, trunks'
version '0.6.0'

dependency 'zexframework'

zex_version '0.9'

shared_script '@zexframework/import.lua'
server_scripts {
  'config.lua', 'items.lua', 'weapons.lua', 'loot_models.lua', 'server/items.lua', 'server/near.lua', 'server/hands.lua', 'server/loot.lua', 'server/vest.lua',
  'server/effects/body.lua', 'server/effects/vehicle.lua', 'server/effects/people.lua', 'server/effects/hand.lua', 'server/use.lua',
}
client_scripts { 'config.lua', 'weapons.lua', 'loot_models.lua', 'client/window.lua', 'client/trunk.lua', 'client/hands.lua', 'client/vest.lua', 'client/clothes.lua', 'client/ground.lua', 'client/effects.lua', 'client/loot.lua' }

ui_page 'page/index.html'
files { 'page/index.html', 'page/*.js', 'page/matiere.css', 'page/fonts/*', 'page/images/*.png' }
