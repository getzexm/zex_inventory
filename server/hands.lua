-- What a player has in hand: a weapon or a tool, one at a time. The game only has that one.
--
-- The rounds: the ones in the clip stay with the weapon (data.clip), the others are items. The game of
-- the player says what is left; the server only accepts less than before. A game that shows more rounds than
-- they have is told once what the reserve is, never the clip: the game would reload, and so on for ever.
-- After that, what its count loses is what they shot.
Hands = {}
local held, left = {}, {}   -- player → { item, spec, serial, ammo, clip, reserve, n, told, seen }; left: just put away
local number = 0

local function nextNumber() number = number + 1 return number end
local function newSerial()
  local l, letters = {}, 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789'
  for i = 1, 8 do local p = math.random(#letters) l[i] = letters:sub(p, p) end
  return table.concat(l)
end

Hands.NewSerial = newSerial

-- The slot that holds what is in hand.
local function find(player, h)
  for _, o in ipairs(player.getInventory()) do
    if o.name == h.item and (not h.serial or o.data and o.data.serial == h.serial) then return o end
  end
end

-- What they hold: { label, slot }, or nil.
function Hands.Held(src)
  local h, player = held[src], ZEX.GetPlayer(src)
  local item = h and player and find(player, h)
  return item and { label = item.label, slot = item.slot } or nil
end

-- Is one of these weapons in their hand, or was it a moment ago? gone: only the one that just left it.
local JUST, LATER = 10000, 60000   -- milliseconds
function Hands.Had(src, names, gone)
  local h, l = held[src], left[src]
  if h and not gone and names[h.item] then return true end
  return l ~= nil and names[l.item] == true and GetGameTimer() - l.away < (gone and JUST or LATER)
end

function Hands.PutAway(src)
  local h = held[src]
  if not h then return end
  held[src], left[src], h.away = nil, h, GetGameTimer()
  TriggerClientEvent('zex_inventory:hold', src, nil)
  if SixM.RemoveWeapon then SixM.RemoveWeapon(src, h.spec, function() end) end
end

-- weapon: its line in weapons.lua; nothing for a tool. The same again: put away.
function Hands.Take(src, item, spec, weapon)
  local was, data = held[src], item.data or {}
  Hands.PutAway(src)
  if was and was.item == item.name and was.serial == data.serial then return true end
  local player = ZEX.GetPlayer(src)
  if weapon and not weapon.stack and not data.serial then
    data.serial = newSerial()
    if not player.setItemData(item.slot, data) then return false, 'not_now' end
  end
  local h = { item = item.name, spec = spec, serial = data.serial, clip = 0 }
  if weapon then
    h.ammo, h.max = weapon.stack and item.name or weapon.ammo, weapon.clip and weapon.clip + 1 or 0
    h.clip = weapon.clip and math.tointeger(data.clip) or 0
  end
  local state = Ask(SixM.GiveWeapon, src, spec, { equip = true, ammo = weapon and (weapon.stack and item.count or 0) or nil, clip = weapon and weapon.clip and h.clip or nil })
  if state ~= 'ok' and state ~= 'already' then return false, 'unavailable' end
  held[src] = h
  -- Meanwhile they may have left, died or given it away.
  player = ZEX.GetPlayer(src)
  if not player or ZEX.IsDead(src) or not find(player, h) then Hands.PutAway(src) return false, 'not_now' end
  if h.ammo then
    h.reserve = player.getItemCount(h.ammo)
    h.n = nextNumber()
    -- What they can fire: the server counts the rounds it sees.
    if SixM.SetAmmoAllowance then SixM.SetAmmoAllowance(src, spec, h.clip + h.reserve) end
  end
  TriggerClientEvent('zex_inventory:hold', src, { n = h.n, spec = h.spec, reserve = h.reserve,
    name = h.item, serial = h.serial, model = weapon and weapon.model or nil, label = item.label, slot = item.slot })
  return true
end

-- The clip stays with the weapon, the reserve is the items. Counted on the items themselves, never on what the player's
-- game said before: rounds only go from one to the other, and what is written on both never goes up in all.
-- A weapon that is not in their slots any more keeps its clip: the reserve can then only go down.
local function keep(player, h, clip, reserve)
  local item, has = h.serial and find(player, h), player.getItemCount(h.ammo)
  local inClip = item and math.tointeger(item.data.clip) or 0
  local total = inClip + has
  clip = item and math.min(clip, total) or 0
  local change = math.max(0, math.min(has + reserve - h.reserve, total - clip)) - has
  if change > 0 and not player.canCarryItem(h.ammo, change) then clip, change = inClip, 0 end   -- no room: they stay in the clip
  h.reserve = h.reserve + change
  if item then h.clip = clip end
  if item and clip ~= inClip then
    item.data.clip = clip
    if not player.setItemData(item.slot, item.data) then return end
  end
  if change < 0 then player.removeItem(h.ammo, -change) elseif change > 0 then player.addItem(h.ammo, change) end
end

-- It fell from their hand but could not be dropped: put away.
RegisterNetEvent('zex_inventory:fell', function() Hands.PutAway(source) end, { debit = 2 })

-- The game let it fall by itself, and the player sees it on the ground: its item goes there too, with its number, its rounds and all it
-- keeps. Only what they hold, or held a moment ago (dead: already put away).
local MOMENT = 5000   -- milliseconds
ZEX.RegisterServerCallback('zex_inventory:lost', function(src, serial)
  local player, h = ZEX.GetPlayer(src), nil
  for _, one in ipairs({ held[src] or {}, left[src] or {} }) do h = h or type(serial) == 'string' and one.serial == serial and one or nil end
  if not h or not player then return false end
  if h ~= held[src] and GetGameTimer() - h.away > MOMENT then return false end
  local item = find(player, h)
  local ok = item and player.dropItem(item.slot, 1) or false
  if h == held[src] then Hands.PutAway(src) end   -- not dropped: still theirs, not in hand any more
  return ok
end)

RegisterNetEvent('zex_inventory:ammo', function(n, clip, reserve)
  local src = source
  local h = held[src] and held[src].n == n and held[src] or left[src] and left[src].n == n and left[src]
  local player = ZEX.GetPlayer(src)
  if math.type(n) ~= 'integer' or not h or not h.reserve or not player or math.type(clip) ~= 'integer' or math.type(reserve) ~= 'integer' then return end
  if h.max == 0 then clip, reserve = 0, clip + reserve end   -- a grenade has no clip
  if clip < 0 or reserve < 0 or clip > 100000 or reserve > 100000 then return end
  local theirs, total = clip + reserve, h.clip + h.reserve
  if theirs > total then
    local shot = h.seen and math.max(0, h.seen - theirs) or 0
    h.seen, total = theirs, math.max(0, total - shot)
    clip = math.min(clip, h.max, total)
    if not h.told and h == held[src] then
      h.told, h.n = true, nextNumber()
      print(('^3zex_inventory: the game of %s (%d) shows %d + %d rounds for %s, they have %d + %d. Its reserve is set to %d, once.^7')
        :format(player.name, src, theirs - reserve, reserve, h.item, h.clip, h.reserve, total - clip))
      TriggerClientEvent('zex_inventory:reserve', src, h.n, nil, total - clip)
    end
  else
    h.seen, total, clip = nil, theirs, math.min(clip, h.max)
  end
  keep(player, h, clip, total - clip)
end, { debit = 10 })   -- "debit" is ZexM's own word: the most per second and per player

-- The items moved: the weapon may be gone, or there is more or less ammo.
local function follow(src)
  src = tonumber(src)
  local h, player = held[src], ZEX.GetPlayer(src)
  if not h or not player then return end
  if not find(player, h) then return Hands.PutAway(src) end
  if not h.reserve then return end
  local change = player.getItemCount(h.ammo) - h.reserve
  if change == 0 then return end
  h.reserve, h.n = h.reserve + change, nextNumber()
  if change > 0 and SixM.AddAmmoAllowance then SixM.AddAmmoAllowance(src, h.spec, change) end
  if h.seen then h.seen = math.max(0, h.seen + change) end
  TriggerClientEvent('zex_inventory:reserve', src, h.n, change)
end
for _, e in ipairs({ 'zex:itemAdded', 'zex:itemRemoved', 'zex:itemDropped', 'zex:itemPicked', 'zex:itemMoved' }) do AddEventHandler(e, follow) end
AddEventHandler('zex:itemGiven', function(src, other) follow(src) follow(other) end)
AddEventHandler('zex:playerDied', function(src) Hands.PutAway(tonumber(src)) end)
-- Another character of the same player: this weapon is not theirs, and its last rounds are not either.
AddEventHandler('zex:characterLeaving', function(src)
  Hands.PutAway(src)
  left[src] = nil
end)

AddEventHandler('playerDropped', function()
  local src = tonumber(source)
  held[src], left[src] = nil, nil
end)
AddEventHandler('onResourceStop', function(name)
  if name == GetCurrentResourceName() then for src in pairs(held) do Hands.PutAway(src) end end
end)
