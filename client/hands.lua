-- The weapon in hand: tells the server which rounds are left, only when that changed.
-- The reserve of the game never counts the clip.
local hold, last

-- Is this weapon in hand for the inventory?
function Holds(spec) return hold ~= nil and hold.spec == spec end

-- A weapon in hand; and the game no longer has it: thrown, or fallen.
function HoldsWeapon() return hold ~= nil and hold.serial ~= nil end
local watched, seeking = {}, {}   -- the weapons this file looks after; the ones just gone from the hand, not found yet
function HandFalls() return next(seeking) ~= nil or HoldsWeapon() and not hold.dropped and not HasPedGotWeapon(PlayerPedId(), hold.spec, false) end

-- Never found, and its item is back in the inventory: if it shows up later, it is not one more to take (client/loot.lua).
local strays = {}
function IsStray(model, at)
  for i = #strays, 1, -1 do
    local one = strays[i]
    if GetGameTimer() - one.t > 60000 then table.remove(strays, i)
    elseif one.model == model and #(one.at - at) <= 30.0 then table.remove(strays, i) return true end
  end
  return false
end

local function report()
  local ped = PlayerPedId()
  if not hold or not hold.reserve or not HasPedGotWeapon(ped, hold.spec, false) then return end
  local ok, clip = GetAmmoInClip(ped, hold.spec)
  local reserve = GetAmmoInPedWeapon(ped, hold.spec)
  local now = ('%s %s %s'):format(hold.n, clip, reserve)
  if not ok or now == last then return end
  last = now
  TriggerServerEvent('zex_inventory:ammo', hold.n, math.tointeger(clip), math.tointeger(reserve))
end

-- The game itself took it out of the hand: thrown, knocked down, dead, getting in a car. It lies somewhere: its item goes to the ground
-- with it. Found nowhere: put away, the item stays theirs. Never both, never none.
local LOST, FAR = 20, 30.0                        -- looks, one every quarter of a second; metres
local function lost(h)
  if h.dropped then return true end
  local object = ZexM.GetFallenWeapon and ZexM.GetFallenWeapon(h.model, FAR) or 0
  if object == 0 then return false end
  h.dropped = true
  local done = Falls(h.name, object, h.spec)
  local ok = ZEX.AwaitServerCallback('zex_inventory:lost', h.serial)
  done(ok)
  return true
end
local function watch(h)
  watched[h] = true
  local had, gone, turn = false, 0, 0
  local function look()
    if ZexM.IgnoreGroundWeapons then ZexM.IgnoreGroundWeapons(FAR) end   -- the ones of others, before mine can fall
    while hold == h and not h.dropped do
      Wait(250)
      if hold ~= h or h.dropped then break end
      if HasPedGotWeapon(PlayerPedId(), h.spec, false) then
        had, gone, turn = true, 0, turn + 1
        if turn % 4 == 1 and ZexM.IgnoreGroundWeapons then ZexM.IgnoreGroundWeapons(FAR) end
      elseif had then
        gone = gone + 1
        if gone > 1 and lost(h) then return end
        if gone >= LOST then
          TriggerServerEvent('zex_inventory:fell')
          -- Found too late: its item is back in the inventory, so it cannot stay there too.
          for _ = 1, 20 do
            Wait(500)
            if hold and (not h.model or hold.spec == h.spec) then return end   -- it could be the new one
            local object = ZexM.GetFallenWeapon(h.model, FAR)
            if object ~= 0 then h.dropped = true return Falls(h.name, object, h.spec)(false) end
          end
          return
        end
      end
    end
    -- Dead, or another one asked for: the server puts it away at once, and the game may have let it fall just before.
    for _ = 1, not h.dropped and (gone > 0 or h.away or IsEntityDead(PlayerPedId())) and 6 or 0 do
      if lost(h) then return end
      Wait(250)
    end
  end
  CreateThread(function()
    look()
    if not h.dropped and h.model and (gone > 0 or h.away or IsEntityDead(PlayerPedId())) then
      strays[#strays + 1] = { model = h.model, at = GetEntityCoords(PlayerPedId()), t = GetGameTimer() }
    end
    watched[h], seeking[h] = nil, nil
  end)
end

RegisterNetEvent('zex_inventory:hold', function(h)
  report()
  if hold and hold.serial and not HasPedGotWeapon(PlayerPedId(), hold.spec, false) then hold.away = true end
  if hold and watched[hold] then seeking[hold] = true end   -- until its look is over
  hold, last = h, nil
  ShowHand(h)
  if h and h.serial and ZexM.GetFallenWeapon then watch(h) end
  if not h or not h.reserve then return end
  local ped = PlayerPedId()
  SetPedAmmo(ped, h.spec, h.reserve)
  CreateThread(function()
    while hold == h do
      Wait(500)
      if hold == h then report() end
    end
  end)
end)

-- Ammo came or left while the weapon is in hand: the change. Or the game shows too many: the right number.
-- Never the clip: the game would fill it again.
RegisterNetEvent('zex_inventory:reserve', function(n, change, exact)
  if not hold then return end
  local ped = PlayerPedId()
  hold.n = n
  SetPedAmmo(ped, hold.spec, exact or math.max(0, GetAmmoInPedWeapon(ped, hold.spec) + change))
end)

-- Drops an item. The weapon in hand falls from it, as in the game, before the server takes it away: ground.lua shows
-- that one. Nothing in hand, or an older ZexM: the server only.
function DropFromHand(slot, count)
  local h, object = hold, 0
  if ZexM.DropWeapon and h and h.serial then
    for _, o in ipairs(ZEX.GetInventory().items) do
      if o.slot == slot and o.name == h.name and o.data and o.data.serial == h.serial then
        report()   -- the last rounds: the game does not know them any more after this
        object = ZexM.DropWeapon() or 0
        h.dropped = object ~= 0 or nil
        break
      end
    end
  end
  if object == 0 then return ZEX.DropItem(slot, count) end
  local done = Falls(h.name, object, h.spec)
  local ok, why = ZEX.DropItem(slot, count)
  done(ok)
  if not ok then TriggerServerEvent('zex_inventory:fell') end   -- still theirs, but not in hand any more
  return ok, why
end

-- For your own scripts: exports.zex_inventory:DropFromHand(slot, count). True, or false and why.
exports('DropFromHand', DropFromHand)

-- The weapons of the save of the game are not items.
CreateThread(function()
  while not ZEX.HasArrived() do Wait(500) end
  if ZexM.GetPlayerWeapons then RemoveAllPedWeapons(PlayerPedId(), true) end
end)
