-- The weapons the game itself lays on the ground: the one of a passer-by, the ones of the map. Aim at it to take it (zex_target), else E.
-- Only this game sees them: the server decides, and the item it gives has no rounds. The weapon never goes straight to the hand.
local T = ZEX.Text
local NEAR, FAR, SAME = 8.0, 30.0, 1.0   -- metres: where they are looked for; what hands.lua ignores; two places that are the same
local MOST = 40
local found = {}                         -- its object → { model, at, target, hidden }
local taken = {}                         -- what someone took: { model, at }
local labels, models                     -- model → the name to show; what GetEntityModel says → model

-- The resource 6m-armes, if the server has it: while /stopweapon is on, nothing is taken.
local stopped = false
RegisterNetEvent('6m-armes:state', function(on) stopped = on == true end)
AddEventHandler('onClientResourceStop', function(name) if name == '6m-armes' then stopped = false end end)

local function all() local l = {} for object in pairs(found) do l[#l + 1] = object end return l end

local function whole(n) return n >= -0x80000000 and n <= 0xFFFFFFFF and n & 0xFFFFFFFF or n end
local function modelOf(object)
  if not models then
    models = {}
    for model in pairs(LootModels) do models[whole(GetHashKey(model))] = model end
  end
  return models[whole(GetEntityModel(object))]
end
local function free() return not stopped and not IsCuffed() and not IsInventoryOpen() and not ZEX.IsDead() and not IsPedInAnyVehicle(PlayerPedId(), false) end
local function aims() return GetConvarInt('6m_ramasser_alt', 1) ~= 0 end

local function forget(object, gone)
  local l = found[object]
  if not l then return end
  found[object] = nil
  if l.target then ZEX.RemoveTarget(l.target) end
  if gone and DoesEntityExist(object) then
    SetEntityVisible(object, false, false)
    DeleteEntity(object)
  end
end

-- name: the exact weapon, if the game said it. Returns true if it is in the inventory now.
local function ask(object, l, name)
  if l.asked then return end
  l.asked = true
  local ok, why = ZEX.AwaitServerCallback('zex_inventory:loot', l.model, { x = l.at.x, y = l.at.y, z = l.at.z }, name)
  l.asked = nil
  if ok or why == 'gone' then forget(object, true) end
  if not ok then ZEX.Notify(Because(why), 'error') end
  return ok
end
local function show(object, l)
  local text = T('take_back', labels[l.model] or l.model)
  l.text = text
  if not ZEX.HasTarget() then return end
  l.target = ZEX.AddTarget({ coords = { x = l.at.x, y = l.at.y, z = l.at.z + 0.05 }, radius = 0.5, ends = EndsOf(object) }, { { text = text, icon = 'hand',
    distance = Config.GroundReach, condition = function() return aims() and free() end, action = function() ask(object, l) end } })
end

local function wasTaken(model, at)
  for _, t in ipairs(taken) do if t.model == model and #(t.at - at) <= SAME then return true end end
  return false
end
-- The ones that came near. With a weapon in hand, hands.lua ignores what lies on the ground, to find that weapon if it falls: seen
-- here for a moment, and ignored again before anything else runs.
local function look()
  if HandFalls() then return end         -- the one that is falling is theirs: hands.lua finds it
  local armed = HoldsWeapon()
  if armed then ZexM.IgnoreGroundWeapons(0.01) end
  for _ = 1, 5 do
    local object = ZexM.GetFallenWeapon(nil, NEAR)
    if object == 0 or found[object] then break end
    local model, at = modelOf(object), GetEntityCoords(object)
    if model and (wasTaken(model, at) or IsStray(model, at)) then
      SetEntityVisible(object, false, false)
      DeleteEntity(object)
    else
      -- 6m_butin_cache hides what the map lays down: it shows again once it is ours, so it is hidden here.
      found[object] = { model = model, at = at, hidden = GetConvarInt('6m_butin_cache', 0) == 1 and not IsEntityVisible(object) or nil }
    end
  end
  if armed then
    ZexM.IgnoreGroundWeapons(FAR)
    ZexM.IgnoreGroundWeapons(FAR)
  end
end

-- The game gives it by itself to who walks on it: in hand, and the inventory knows nothing. It leaves the hand and becomes an item.
local function walkedOn(l)
  for _, name in ipairs(LootModels[l.model]) do
    local spec = Weapons[name].spec
    if HasPedGotWeapon(PlayerPedId(), spec, false) and not Holds(spec) then
      Wait(1000)                         -- the server may have just given that one: its word comes after the weapon
      if Holds(spec) or not HasPedGotWeapon(PlayerPedId(), spec, false) then return end
      RemoveWeaponFromPed(PlayerPedId(), spec)
      return ask(0, l, name)
    end
  end
end

local function check()
  local me, count, first, best = GetEntityCoords(PlayerPedId()), 0, nil, Config.GroundReach
  for _, object in ipairs(all()) do
    local l = found[object]
    if not l then goto next end
    if not DoesEntityExist(object) then
      forget(object)
      if l.model and not l.asked and not l.hidden and #(me - l.at) < 4.0 then walkedOn(l) end
      goto next
    end
    if l.hidden then SetEntityVisible(object, false, false) goto next end
    if not l.model then goto next end
    local at = GetEntityCoords(object)
    local far, moved = #(me - at), #(at - l.at) > 0.05
    if l.target and (moved or far > NEAR) then l.target = ZEX.RemoveTarget(l.target) and nil end
    l.at = at
    count = count + 1
    if far > FAR * 2 or count > MOST and far > NEAR then forget(object) goto next end
    if not l.target and far <= NEAR and not l.asked then show(object, l) end
    if far <= best and not l.asked then first, best = object, far end
    ::next::
  end
  return first
end

RegisterNetEvent('zex_inventory:looted', function(model, x, y, z)
  local at = vector3(x, y, z)
  taken[#taken + 1] = { model = model, at = at }
  if #taken > 200 then table.remove(taken, 1) end
  for _, object in ipairs(all()) do
    local l = found[object]
    if l.model == model and not l.asked and #(l.at - at) <= SAME then forget(object, true) end
  end
end)
AddEventHandler('zex:onTarget', function() for _, l in pairs(found) do l.target = nil end end)

CreateThread(function()
  while not ZEX.HasArrived() do Wait(500) end
  while true do
    local on = LootIsOn() and not stopped and ZexM.GetFallenWeapon and ZexM.IgnoreGroundWeapons   -- an older ZexM has neither
    if on and not labels then labels = ZEX.AwaitServerCallback('zex_inventory:lootNames') end
    if not on or not labels then
      for _, object in ipairs(all()) do forget(object) end
      Prompt('loot')
      Wait(2000)
    elseif not free() then
      Prompt('loot')
      Wait(500)
    else
      look()
      local object = check()
      local l = object and found[object]
      if l and not (ZEX.HasTarget() and aims()) then
        Prompt('loot', 38, l.text)
        local stop = GetGameTimer() + 500
        while GetGameTimer() < stop do
          if IsControlJustPressed(0, 38) and not IsNuiFocused() then Prompt('loot') ask(object, l) break end
          Wait(0)
        end
      else
        Prompt('loot')
        Wait(500)
      end
    end
  end
end)
