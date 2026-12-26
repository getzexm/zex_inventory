-- The weapons the game itself lays on the ground (client/loot.lua). The server does not see them: only the game of each player does. So it
-- cannot know that one is really there. What it does: close to the player, once for everyone, never the copy of a weapon
-- that a player has, no rounds, so many an hour, and one line in the console for each. The hand still comes from hands.lua only.
local SAME, COPY, REACH = 1.0, 15.0, Config.GroundReach + 2.0   -- metres
local AGAIN, HOUR = 30 * 60000, 3600000                         -- milliseconds
local taken, times = {}, {}                                      -- { model, at, instance, t }; identifier → when they took one

local function count(id)
  local l, t = {}, GetGameTimer()
  for _, one in ipairs(times[id] or {}) do if t - one < HOUR then l[#l + 1] = one end end
  times[id] = #l > 0 and l or nil
  return #l
end
-- In the game of a player, the others are copies: their weapon can fall there, and it is still theirs.
local function isCopy(src, names, at)
  for _, p in ipairs(ZEX.GetPlayers()) do
    local where = ZEX.GetPlayerCoords(p.source)
    if where and #(where - at) <= COPY and ZEX.SameInstance(src, p.source) and Hands.Had(p.source, names, p.source == src) then return true end
  end
  for _, d in ipairs(ZEX.GetDrops()) do
    if names[d.name] and #(vector3(d.coords.x, d.coords.y, d.coords.z) - at) <= COPY then return true end
  end
  return false
end

-- In the language of the server, as in the inventory.
ZEX.RegisterServerCallback('zex_inventory:lootNames', function()
  local items, l = ZEX.GetItems(), {}
  for model, names in pairs(LootModels) do l[model] = (items[names[1]] or {}).label end
  return l
end)

ZEX.RegisterServerCallback('zex_inventory:loot', function(src, model, at, exact)
  local list = type(model) == 'string' and LootModels[model]
  local player, me = ZEX.GetPlayer(src), ZEX.GetPlayerCoords(src)
  if not LootIsOn() or not list or not player or not me or type(at) ~= 'table' and type(at) ~= 'vector3' then return false, 'not_now' end
  local l = {}
  for i, k in ipairs({ 'x', 'y', 'z' }) do
    l[i] = at[k]
    if type(l[i]) ~= 'number' or l[i] ~= l[i] or math.abs(l[i]) > 1e6 then return false, 'not_now' end
  end
  at = vector3(l[1], l[2], l[3])
  local ped = GetPlayerPed(src)
  if ZEX.IsDead(src) or ZEX.IsCuffed(src) or GetVehiclePedIsIn and (GetVehiclePedIsIn(ped, false) or 0) ~= 0 then return false, ZEX.IsCuffed(src) and 'cuffed' or 'not_now' end
  if #(me - at) > REACH then return false, 'far' end
  local names, name = {}, list[1]
  for _, one in ipairs(list) do
    names[one] = true
    if one == exact then name = one end
  end
  local t, instance = GetGameTimer(), ZEX.GetInstance(src) or 0
  for i = #taken, 1, -1 do
    local one = taken[i]
    if t - one.t > AGAIN then table.remove(taken, i)
    elseif one.model == model and one.instance == instance and #(one.at - at) <= SAME then return false, 'gone' end
  end
  if isCopy(src, names, at) then return false, 'gone' end
  if count(player.identifier) >= Config.LootHour then return false, 'limit' end
  local mine = { model = model, at = at, instance = instance, t = t }
  taken[#taken + 1] = mine               -- before the item: the next one who asks is too late
  local ok, why = player.addItem(name, 1, not Weapons[name].stack and { serial = Hands.NewSerial(), clip = 0 } or nil)
  if not ok then
    for i, one in ipairs(taken) do if one == mine then table.remove(taken, i) break end end
    return false, why
  end
  times[player.identifier] = times[player.identifier] or {}
  table.insert(times[player.identifier], t)
  print(('zex_inventory: %s (%d) took %s from the ground at %.0f %.0f %.0f'):format(player.name, src, name, at.x, at.y, at.z))
  for _, p in ipairs(ZEX.GetPlayers()) do
    if ZEX.SameInstance(src, p.source) then TriggerClientEvent('zex_inventory:looted', p.source, model, at.x, at.y, at.z) end
  end
  return true
end)
