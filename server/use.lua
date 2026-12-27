-- Using an item, from the click to the end of its effect (server/effects). Everything is decided here, never by the player's game.
--
-- An item leaves when its effect begins and comes back if it fails: nobody loses one for nothing.
local T = ZEX.Text
local busy = {}   -- player → the name of what they are using

local function alike(a, b)
  if type(a) ~= 'table' or type(b) ~= 'table' then return a == b end
  for k, v in pairs(a) do if not alike(v, b[k]) then return false end end
  for k in pairs(b) do if a[k] == nil then return false end end
  return true
end
-- The slot that holds this very item now, with this data: its own first, another if it moved. nil: it left.
local function where(player, item, data)
  local o = player.getItem(item.slot)
  if o and o.name == item.name and alike(o.data, data) then return o.slot end
  for _, other in ipairs(player.getInventory()) do
    if other.name == item.name and alike(other.data, data) then return other.slot end
  end
end

-- Takes one, or one use of it. Returns a function that gives it back, or nil.
local function take(player, use, item)
  if use.tool or use.place or use.gadget or use.weapon or use.vest then return function() end end
  local d = item.data
  if not use.uses then
    if not player.removeItem(item.name, 1, item.slot) then return nil end
    return function() player.addItem(item.name, 1, d) end
  end
  local left = (d and math.tointeger(d.uses) or use.uses) - 1
  local new = { uses = left }
  for k, v in pairs(d or {}) do if k ~= 'uses' then new[k] = v end end
  if item.count == 1 and left > 0 then
    if not player.setItemData(item.slot, new) then return nil end
    return function()
      local slot = where(player, item, new)
      if slot then player.setItemData(slot, d) end
    end
  end
  if not player.removeItem(item.name, 1, item.slot) then return nil end
  if left > 0 and not player.addItem(item.name, 1, new) then   -- no slot for the one that is started
    player.addItem(item.name, 1, d)
    return nil, 'no_room'
  end
  return function()
    if left > 0 then   -- the one that is started comes back first: given away meanwhile, nothing comes back
      local slot = where(player, item, new)
      if not slot or not player.removeItem(item.name, 1, slot) then return end
    end
    player.addItem(item.name, 1, d)
  end
end

local function same(player, item)
  local now = player.getItem(item.slot)
  return now and now.name == item.name and now or nil
end

-- After a wait: the player and the item, if they can still use it.
local function still(src, item)
  local player = ZEX.GetPlayer(src)
  local now = player and same(player, item)
  if now and not ZEX.IsDead(src) and not ZEX.IsCuffed(src) then return player, now end
end

local function run(src, item, use, effect)
  if ZEX.IsDead(src) then return 'not_now' end
  if ZEX.IsCuffed(src) then return 'hands_tied' end
  local player = ZEX.GetPlayer(src)
  if not player then return nil end
  local hand = effect.gesture and not (effect.off and effect.off(src, item)) and Hands.Held(src)   -- the gesture needs both hands
  if hand then
    TriggerClientEvent('zex_inventory:putFirst', src, hand.label, hand.slot)   -- with the key they chose
    return nil
  end
  if use.needs and player.getItemCount(use.needs) == 0 then return 'needs', (ZEX.GetItems()[use.needs] or {}).label or use.needs end
  local found, why
  if effect.find then
    found, why = effect.find(src, use, item)
    if not found then return why end
    player, item = still(src, item)
    if not player then return nil end
  end
  if use.time and not effect.gesture then
    TriggerClientEvent('zex_inventory:using', src, item.label, use.time)
    Wait(use.time * 1000)
    player, item = still(src, item)
    if not player then return nil end
    if effect.find then
      found, why = effect.find(src, use, item, found)
      if not found then return why end
    end
  end
  if effect.before then   -- the item stays theirs until the end of it
    local ok, no = effect.before(src, use, item, found)
    if not ok then return no end
    player = ZEX.GetPlayer(src)
    local slot = player and not ZEX.IsDead(src) and not ZEX.IsCuffed(src) and where(player, item, item.data)
    if not slot then return 'not_now' end
    item = player.getItem(slot)
  end
  local back, no = take(player, use, item)
  if not back then return no or 'not_now' end
  local called, ok, reason, lost = pcall(effect.act, src, use, item, found)
  if called and ok then return nil end
  if not lost then back() end
  if not called then print(('^1item "%s": %s^7'):format(item.name, tostring(ok))) return 'unavailable' end
  return reason
end

local function usable(name, use)
  local effect, kinds = nil, {}
  for kind in pairs(Effects) do if use[kind] then kinds[#kinds + 1] = kind end end
  table.sort(kinds)   -- always the same one, not the one the memory gives first
  if use.hunger or use.thirst then table.insert(kinds, 1, 'food') end
  effect = Effects[kinds[1]]
  if #kinds > 1 then
    print(('^3items.lua: "%s" has several effects (%s): only "%s" is used^7'):format(name, table.concat(kinds, ', '), kinds[1]))
  end
  if not effect then return print(('^1items.lua: the "use" of "%s" is not known^7'):format(name)) end
  ZEX.RegisterUsableItem(name, function(src, item)
    if busy[src] then return Say(src, 'error', 'busy', busy[src]) end
    busy[src] = item.label
    local called, why, word = pcall(run, src, item, use, effect)
    if effect.after then effect.after(src) end
    busy[src] = nil
    if not called then print(('^1item "%s": %s^7'):format(name, tostring(why))) why = 'unavailable' end
    if why then Say(src, 'error', why, word) end
  end)
end
for name, d in pairs(Items) do if d.use then usable(name, d.use) end end
for name, d in pairs(Weapons) do usable(name, { weapon = d }) end

-- A weapon given by a command (giveitem): with a full clip, and in the hand if it is free.
AddEventHandler('zex:itemByCommand', function(src, name, count)
  local weapon, player = Weapons[name], ZEX.GetPlayer(src)
  if not weapon or not player then return end
  local new
  for _, o in ipairs(player.getInventory()) do
    if count > 0 and o.name == name and not (o.data and o.data.serial) then   -- without a number: nobody has held it yet
      count = count - 1
      if weapon.stack or player.setItemData(o.slot, { serial = Hands.NewSerial(), clip = weapon.clip }) then new = new or o.slot end
    end
  end
  if not new or busy[src] or Hands.Held(src) or ZEX.IsCuffed(src) or ZEX.IsDead(src) then return end
  local ok, why = Hands.Take(src, player.getItem(new), weapon.spec, weapon)
  if not ok then Say(src, 'error', why) end
end)

-- The phone, when no script has taken the item with ZEX.RegisterUsableItem('phone', …): it opens zex_phone. Without zex_phone,
-- the player is told, and the owner reads once in the console what to turn on.
local toldOwner = false
AddEventHandler('zex:itemNoUse', function(src, item)
  if item.name ~= 'phone' then return end
  CancelEvent()
  if ZEX.IsDead(src) then return Say(src, 'error', 'not_now') end
  if ZEX.IsCuffed(src) then return Say(src, 'error', 'hands_tied') end
  if GetResourceState('zex_phone') == 'started' then return TriggerClientEvent('zex_inventory:phone', src) end
  Say(src, 'error', 'no_phone')
  if toldOwner then return end
  toldOwner = true
  print('^3zex_inventory: a player used their phone, and nothing opens it. In server.cfg, remove the # in front of "ensure zex_phone", then start the server again. The line 6m_telephone of config.cfg does not change this. With another phone: ZEX.RegisterUsableItem(\'phone\', …) in its script.^7')
end)

-- The player writes on a note or a notebook.
ZEX.RegisterServerCallback('zex_inventory:write', function(src, slot, text)
  local player = ZEX.GetPlayer(src)
  local item = player and math.type(slot) == 'integer' and player.getItem(slot)
  local d = item and Items[item.name]
  if not d or not d.use or not d.use.note or type(text) ~= 'string' then return false end
  local data = item.data or {}
  text = text:gsub('[\0-\31\127]', function(c) return c == '\n' and c or '' end)
  if ZEX.RefusesLink and ZEX.RefusesLink(src, text) then return true end   -- already told
  data.text = text ~= '' and text:sub(1, utf8.offset(text, 1001) and utf8.offset(text, 1001) - 1 or #text) or nil
  return player.setItemData(slot, data)
end)

-- For the window: the word of the button "use" of each item, how many uses, its ammo.
local VERB = { health = 'use', armour = 'use', vest = 'wear', revive = 'use', open = 'open', vehicle = 'use', card = 'show', roll = 'play', cuffs = 'use', note = 'write', gadget = 'hold', place = 'place' }
local info = {}
for name, d in pairs(Items) do
  local i, use = { uses = d.use and d.use.uses, armour = d.use and d.use.vest, kind = d.kind }, d.use
  for kind, verb in pairs(VERB) do if use and use[kind] then i.verb = verb end end
  if use and (use.gesture == 'eat' or use.gesture == 'drink') then i.verb = use.gesture end
  info[name] = i
end
for name, d in pairs(Weapons) do info[name] = { verb = 'hold', clip = d.clip, ammo = d.ammo, kind = 'weapon' } end
for name in pairs(Ammo) do info[name] = { kind = 'weapon' } end
if info.phone then info.phone.verb = 'use' end

ZEX.RegisterServerCallback('zex_inventory:start', function(src)
  return ZEX.IsCuffed(src), { items = info, settings = ZEX.GetItemSettings() }
end)

-- For your resources --------------------------------------------------------------------------------

-- exports.zex_inventory:GiveVehicleKey(source, network id of the vehicle)
exports('GiveVehicleKey', function(src, id)
  local v, player = SixM.GetNetworkVehicle and SixM.GetNetworkVehicle(id), ZEX.GetPlayer(src)
  if not v or not v.key or not player then return false end
  return player.addItem('car_key', 1, { vehicle = v.key })
end)
-- Kept for the scripts written before zexframework 0.9: ZEX.IsCuffed and ZEX.SetCuffed do the same.
exports('IsCuffed', function(src) return ZEX.IsCuffed(src) end)
exports('SetCuffed', function(src, on) return ZEX.SetCuffed(src, on == true) == true end)

AddEventHandler('playerDropped', function()
  local src = tonumber(source)
  busy[src] = nil
end)
