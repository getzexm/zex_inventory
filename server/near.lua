-- What is close to a player: the others, the vehicles. The server measures, never the player's game.
Near = {}
local T = ZEX.Text

function Say(src, kind, name, ...) ZEX.Notify(src, T(name, ...), kind) end
function Near.Distance(a, b)
  local p, q = ZEX.GetPlayerCoords(a), ZEX.GetPlayerCoords(b)
  return p and q and ZEX.SameInstance(a, b) and #(p - q) or math.huge
end
-- The closest other player within so many metres, if test(player) is true. Never one of the staff who watches unseen.
function Near.Player(src, metres, test)
  local best
  for _, p in ipairs(ZEX.GetPlayers()) do
    if p.source ~= src then
      local d = Near.Distance(src, p.source)
      if d <= metres and not ZEX.IsUnseen(p.source) and test(p.source) then best, metres = p.source, d end
    end
  end
  return best
end
function Near.Around(src, metres, f)
  for _, p in ipairs(ZEX.GetPlayers()) do
    if p.source == src or Near.Distance(src, p.source) <= metres then f(p.source) end
  end
end
-- "wanted": the network id to prefer, if this vehicle is close enough too.
function Near.Vehicle(src, metres, key, wanted)
  local me, best, nearest = ZEX.GetPlayerCoords(src), nil, metres
  -- GetNetworkEntities only knows the shared objects: the vehicles have their own list.
  if not me or not ZexM.GetNetworkVehicles then return nil end
  for _, v in pairs(ZexM.GetNetworkVehicles()) do
    local d = #(me - vector3(v.x, v.y, v.z))
    if d <= metres and (not key or v.key == key) and ZEX.SameInstanceAsVehicle(src, v.id) then
      if v.id == wanted then return v end
      if d <= nearest then best, nearest = v, d end
    end
  end
  return best
end
-- The server does not know a parked car nobody has entered: the game of the player shares the closest one
-- (client/effects.lua). Returns its network id, only a hint: Near.Vehicle checks the distance itself. true: there is
-- one, but it cannot be shared now. It must not be told that there is none.
local sharing, shares = {}, 0   -- number → { src, answer }
function Near.ShareVehicle(src, metres)
  if not ZexM.GetNetworkVehicles then return nil end
  shares = shares + 1
  local n, answer = shares, promise.new()
  sharing[n] = { src = src, answer = answer }
  SetTimeout(6000, function() if sharing[n] then sharing[n] = nil answer:resolve(true) end end)
  TriggerClientEvent('zex_inventory:shareVehicle', src, n, metres)
  return Citizen.Await(answer) or nil
end
RegisterNetEvent('zex_inventory:vehicleShared', function(n, id)
  local w = sharing[n]
  if not w or w.src ~= source then return end
  sharing[n] = nil
  w.answer:resolve(math.type(id) == 'integer' and id or id == true)
end, { debit = 5 })
-- A function of ZexM that answers later: wait for its answer, and for the number that comes with some of them.
function Ask(f, ...)
  if not f then return 'unavailable' end
  local answer = promise.new()
  local a = { ... }
  a[#a + 1] = function(...)
    if answer then answer:resolve({ ... }) end
    answer = nil
  end
  local waited = answer
  f(table.unpack(a))
  local r = Citizen.Await(waited)
  return r[1], r[2]
end
