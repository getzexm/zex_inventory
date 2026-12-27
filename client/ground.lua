-- What is on the ground, dropped or placed: shown with an object of the game. Aim at it to take it (zex_target), else E
-- takes the closest one. A bag can also be searched where it is: aim, or G. Nothing to see yet: the card and E, always.
-- Only here, only close: nothing is shared. One loop, and it sleeps longer when everything is far.
local T = ZEX.Text
-- For an item without its own model, or whose model the game does not know here: the first one it knows. It loads them
-- with the map, so a model can be unknown in one place and known in another. These were all seen in the game.
local OTHERS = { 'prop_am_backpack_01a', 'prop_am_beach_bag_01a', 'prop_am_box_cardboard_01a', 'prop_am_box_paper_01a' }
local AGAIN = 5000                                -- milliseconds before another try when it knows none
local SEEN, MOST, REACH = Config.GroundSeen, Config.GroundMost, Config.GroundReach
local items, shown = {}, {}                       -- what is around; its number → its object, 0: nothing to see
-- An older ZexM only hides the model of a weapon: the game closes if it is deleted. So it stays while the player is away, instead
-- of a new one at each return.
local weapons = {}                                -- its number → true: shown with the model of a weapon
local making = {}                                 -- its number → true while the game loads its model
local places = {}                                 -- its number → where it is
local try = {}                                    -- its number → when to try again
local aimed = {}                                  -- its number → its choices in zex_target
local fell = {}                                   -- its number → true: the weapon that fell from this player's hand
local moves = {}                                  -- its number → how many times the server moved it, as shown here
local falling                                     -- that weapon, until its item is on the ground: { name, object }
local run = 0                                     -- the loop that counts: a new one replaces it

-- Where it lies: on the ground under the place it was dropped from, even from the air. The ground is not loaded yet: just below.
local lies = {}                                   -- its number → that place, once known
function GroundOf(d)
  if d.turn then return vector3(d.coords.x, d.coords.y, d.coords.z) end   -- the server knows where it really lies
  if lies[d.id] then return lies[d.id] end
  local at = vector3(d.coords.x, d.coords.y, d.coords.z - 1.0)
  local found, z = GetGroundZFor_3dCoord(d.coords.x, d.coords.y, d.coords.z)
  if found ~= true and found ~= 1 then return at end
  lies[d.id] = vector3(at.x, at.y, z)
  return lies[d.id]
end

local function free()
  return not IsCuffed() and not IsInventoryOpen() and not ZEX.IsDead() and not IsPedInAnyVehicle(PlayerPedId(), false)
end
-- Taken by aiming, with zex_target. set 6m_ramasser_alt 0 in config.cfg: with E, as without it.
local function alt() return GetConvarInt('6m_ramasser_alt', 1) ~= 0 end
local function aims() return alt() and free() end
local function ask(f, d)
  Prompt('ground')
  Prompt('search')
  local ok, why = ZEX[f](d.id)
  if not ok then ZEX.Notify(Because(why), 'error') end
end
local function words(d) return d.count > 1 and ('%d × %s'):format(d.count, d.label) or d.label end

-- Something long, like a bat: its two ends, so that any part of it can be aimed at.
local LONG = 0.5                                  -- metres
function EndsOf(object)
  if not object or object == 0 or not DoesEntityExist(object) or not GetOffsetFromEntityInWorldCoords then return nil end
  local low, high = GetModelDimensions(GetEntityModel(object))
  local size, side = high - low, 'x'
  for _, k in ipairs({ 'y', 'z' }) do if size[k] > size[side] then side = k end end
  if size[side] < LONG or size[side] > 3.0 then return nil end
  local l = {}
  for i, v in ipairs({ low, high }) do
    local p = { x = (low.x + high.x) / 2, y = (low.y + high.y) / 2, z = (low.z + high.z) / 2 }
    p[side] = v[side]
    l[i] = GetOffsetFromEntityInWorldCoords(object, p.x, p.y, p.z)
  end
  return l
end

-- A place, not the object: some objects cannot be touched by the aim.
local function aimAt(d)
  local at = GroundOf(d)
  local l = { { text = T('take_back', words(d)), icon = 'hand', distance = REACH, condition = aims, action = function() ask('PickupItem', d) end } }
  if d.bag then l[2] = { text = T('search', d.label), icon = 'search', distance = REACH, condition = aims, action = function() ask('OpenDrop', d) end } end
  return ZEX.AddTarget({ coords = { x = at.x, y = at.y, z = at.z + (d.turn and 0.05 or 0.2) }, radius = 0.5, ends = EndsOf(shown[d.id]) }, l)
end
local function aimAgain(d)
  if not aimed[d.id] then return end
  ZEX.RemoveTarget(aimed[d.id])
  aimed[d.id] = aimAt(d)
end

-- Hidden first: the weapon stayed on the screen after DeleteEntity alone (19/12).
local function delete(object)
  SetEntityVisible(object, false, false)
  DeleteEntity(object)
end

-- The game can take that weapon back from the ground by itself: it is then in hand with a full clip, and the inventory knows
-- nothing of it, so the player cannot drop it any more. It leaves the hand, and its item is picked up like any other.
local function guard(mine)
  CreateThread(function()
    local gone, stop = false, GetGameTimer() + 10000
    while GetGameTimer() < stop do
      Wait(500)
      local ped = PlayerPedId()
      if gone and Holds(mine.spec) then return end          -- taken in hand from the inventory
      if not HasPedGotWeapon(ped, mine.spec, false) then
        gone = gone or not Holds(mine.spec)
      elseif gone then
        Wait(1000)                                          -- the server may have just given it: its word comes after the weapon
        if Holds(mine.spec) then return end
        RemoveWeaponFromPed(ped, mine.spec)
        print(('the game took %s back from the ground: it goes to the inventory'):format(mine.name))
        for _, d in ipairs(items) do if d.id == mine.id then return ask('PickupItem', d) end end
        return
      end
      for _, d in ipairs(items) do if d.id == mine.id then stop = GetGameTimer() + 10000 end end   -- as long as it lies there
    end
  end)
end

-- The weapon that just fell from the hand, waiting for its item. Returns what to call with the answer of the server.
function Falls(name, object, spec)
  local mine = { name = name, object = object, spec = spec }
  falling = mine
  guard(mine)
  return function(ok)
    CreateThread(function()
      if ok then Wait(3000) end
      if falling == mine then falling = nil end
      if not mine.taken and DoesEntityExist(object) then delete(object) end
    end)
  end
end
-- Something else than a weapon that the game let fall, waiting for its item: exports.zex_inventory:ShowFallen(name, object).
exports('ShowFallen', function(name, object)
  local mine = { name = name, object = object }
  falling = mine
  SetTimeout(6000, function()
    if falling == mine then falling = nil end
    if not mine.taken and DoesEntityExist(object) then delete(object) end
  end)
end)
-- It fell by itself: the choice of zex_target goes with it while it rolls. The server is told, so the others see it there too. Once it
-- lies still it does not move any more, the same for everyone.
local ROLLS, AWAY, HIGH = 20000, 30.0, 10.0       -- milliseconds, metres, metres above, at most
local function follow(d, object)
  local shape, from = GetEntityModel(object), GroundOf(d)
  local function tell(at, turn) TriggerServerEvent('zex:dropLies', d.id, { x = at.x, y = at.y, z = at.z }, { x = turn.x, y = turn.y, z = turn.z }, shape) end
  CreateThread(function()
    local stop, still, last, told, when = GetGameTimer() + ROLLS, 0, nil, nil, 0
    local at, turn
    while shown[d.id] == object and DoesEntityExist(object) do
      at, turn = GetEntityCoords(object), GetEntityRotation(object, 2)
      still = last and #(at - last) < 0.02 and still + 1 or 0
      if not last or still == 0 then
        lies[d.id], places[d.id] = at, at
        aimAgain(d)
      end
      last = at
      if still >= 8 or GetGameTimer() > stop then break end   -- 1.6 s: it can stop a moment, then roll again
      if (not told or #(at - told) > 0.5) and GetGameTimer() - when > 500 then
        tell(at, turn)
        told, when = at, GetGameTimer()
      end
      Wait(200)
    end
    if shown[d.id] ~= object or not DoesEntityExist(object) then return end
    FreezeEntityPosition(object, true)
    -- It went through the ground: nobody could take it any more. Back on the ground, where it went through.
    local function under(z) local found, g = GetGroundZFor_3dCoord(at.x, at.y, z) return (found == true or found == 1) and g or nil end
    local top = not under(at.z + 1.5) and under(d.coords.z + 1.0)
    if top then
      at = vector3(at.x, at.y, top + 0.05)
      SetEntityCoords(object, at.x, at.y, at.z, false, false, false, false)
    end
    -- Too far, or on a roof: the server refuses that place. Back where it was dropped, the same for everyone.
    if #(vector3(at.x, at.y, from.z) - from) > AWAY or at.z > from.z + HIGH then
      at = from
      SetEntityCoords(object, at.x, at.y, at.z, false, false, false, false)
    end
    lies[d.id], places[d.id] = at, at
    aimAgain(d)
    tell(at, turn)
  end)
end

-- Exactly as it lies in the game of who dropped it.
local function put(object, d)
  SetEntityCoords(object, d.coords.x, d.coords.y, d.coords.z, false, false, false, false)
  SetEntityRotation(object, d.turn.x, d.turn.y, d.turn.z, 2, true)
  FreezeEntityPosition(object, true)
end

local function create(d)
  local f = falling
  -- Mine, not the same weapon that someone else drops at the same moment. An older zexframework does not say who.
  local mine = f and f.name == d.name and (d.by == nil or d.by == GetPlayerServerId(PlayerId()))
  if mine and DoesEntityExist(f.object) and #(GetEntityCoords(f.object) - GroundOf(d)) < (d.by and AWAY or 5.0) then
    f.taken, f.id, falling, weapons[d.id], fell[d.id] = true, d.id, nil, true, true
    return f.object, true
  end
  local at, h, shape = GroundOf(d), d.heading or 0.0, nil
  local function one(model)
    local object = model and IsModelInCdimage(model) and ZexM.CreateObject(model, at.x, at.y, at.z, h) or 0
    if object == 0 then return false end
    shape = model
    return object
  end
  -- An item without a model: the one of the weapon that fell, as the game showed it. Never something bigger than a weapon.
  local function weapon()
    if not d.shape then return nil end
    local low, high = GetModelDimensions(d.shape)
    local size = high - low
    return size.x < 2.5 and size.y < 2.5 and size.z < 2.5 and one(d.shape)
  end
  local object = one(d.model) or weapon()
  weapons[d.id] = object and (shape == d.shape or tostring(d.model):find('^w_')) and true or nil
  for _, model in ipairs(OTHERS) do object = object or one(model) end
  try[d.id] = not object and GetGameTimer() + AGAIN or nil
  if not object then return 0 end
  if d.turn and weapons[d.id] then
    put(object, d)
    return object
  end
  -- Its lowest point on the ground, not its middle. A weapon lies on its side, the thinnest one.
  local low, high = GetModelDimensions(shape)
  local up = -low.z
  if weapons[d.id] and SetEntityRotation and high.z > low.z then
    if high.x - low.x < high.y - low.y then
      SetEntityRotation(object, 0.0, 90.0, h, 2, true)
      up = math.max(high.x, -low.x)
    else
      SetEntityRotation(object, 90.0, 0.0, h, 2, true)
      up = math.max(high.y, -low.y)
    end
  end
  SetEntityCoords(object, at.x, at.y, at.z + up + 0.01, false, false, false, false)
  FreezeEntityPosition(object, true)
  return object
end

-- Removed once, never twice: forgotten first.
local function remove(id)
  local object = shown[id]
  shown[id], try[id], places[id], weapons[id], fell[id], moves[id] = nil, nil, nil, nil, nil, nil
  if aimed[id] then aimed[id] = ZEX.RemoveTarget(aimed[id]) and nil end
  if object and object ~= 0 and DoesEntityExist(object) then delete(object) end
end

-- Shows the closest ones. Returns the one to take with E, or the closest, and its distance.
local function look(mine)
  local me, l, wanted, here = GetEntityCoords(PlayerPedId()), {}, {}, {}
  for _, d in ipairs(items) do l[#l + 1] = { d, #(me - GroundOf(d)) } end
  for _, d in ipairs(items) do here[d.id] = true end
  table.sort(l, function(a, b) return a[2] < b[2] end)
  for i = 1, ZexM.CreateObject and math.min(#l, MOST) or 0 do
    local d = l[i][1]
    if l[i][2] > SEEN then break end
    wanted[d.id] = true
    if fell[d.id] and not DoesEntityExist(shown[d.id]) then remove(d.id) end   -- the game took it back: shown as the others
    if not making[d.id] and (not shown[d.id] or try[d.id] and GetGameTimer() >= try[d.id]) then
      making[d.id], shown[d.id], places[d.id], moves[d.id] = true, 0, GroundOf(d), d.moves
      local object, mineFell = create(d)          -- it can wait for the model: the item may be gone after it
      making[d.id] = nil
      if shown[d.id] then
        shown[d.id] = object
        if mineFell then follow(d, object) end
      else
        try[d.id], weapons[d.id], fell[d.id], moves[d.id] = nil, nil, nil, nil
        if object ~= 0 then delete(object) end
      end
      if shown[d.id] and ZEX.HasTarget() and not aimed[d.id] then aimed[d.id] = aimAt(d) end
      if run ~= mine then return end              -- another loop has a newer list
    elseif not making[d.id] and moves[d.id] ~= d.moves then   -- it still rolls in the game of who dropped it
      moves[d.id], places[d.id] = d.moves, GroundOf(d)
      if not fell[d.id] then
        if d.shape and not weapons[d.id] then
          remove(d.id)                            -- a bag until now: its real model is known, shown at the next look
        else
          if shown[d.id] ~= 0 and weapons[d.id] then put(shown[d.id], d) end
          aimAgain(d)
        end
      end
    end
  end
  for id in pairs(shown) do
    local stays = weapons[id] and (here[id] or #(me - places[id]) > SEEN)
    if not wanted[id] and not stays then remove(id) end
  end
  local first = l[1]
  for _, e in ipairs(ZEX.HasTarget() and alt() and l or {}) do
    if e[2] > REACH then break end
    if (shown[e[1].id] or 0) == 0 then first = e break end   -- nothing to aim at: it needs the card
  end
  if first then return first[1], first[2] end
end

local function start()
  run = run + 1
  local mine = run
  if #items == 0 and not next(shown) then return end
  CreateThread(function()
    while not ZEX.HasArrived() do Wait(500) end
    while run == mine do
      local d, far = look(mine)
      if run ~= mine then return end
      if not d and not next(shown) then break end
      if not d then
        Prompt('ground')
        Prompt('search')
        Wait(2000)
      elseif far <= REACH and (not (ZEX.HasTarget() and alt()) or (shown[d.id] or 0) == 0) and free() then
        Prompt('ground', 38, T('take_back', words(d)))
        Prompt('search', 47, d.bag and T('search', d.label) or nil)
        local stop = GetGameTimer() + 250
        while run == mine and GetGameTimer() < stop do
          local f = IsControlJustPressed(0, 38) and 'PickupItem' or d.bag and IsControlJustPressed(0, 47) and 'OpenDrop'
          if f and not IsNuiFocused() then
            ask(f, d)
            break
          end
          Wait(0)
        end
      else
        Prompt('ground')
        Prompt('search')
        Wait(math.floor(math.max(500, math.min(5000, (far - SEEN) * 15))))   -- nobody goes faster than 65 m/s
      end
    end
    if run == mine then Prompt('ground') Prompt('search') end
  end)
end
AddEventHandler('zex:onTarget', function(yes)
  for id in pairs(aimed) do aimed[id] = nil end
  for _, d in ipairs(yes and items or {}) do if shown[d.id] then aimed[d.id] = aimAt(d) end end
  start()
end)
AddEventHandler('zex:onDrops', function(list)
  local kept = {}
  for _, d in ipairs(list) do kept[d.id] = lies[d.id] end
  items, lies = list, kept
  start()
end)
items = ZEX.GetDrops()
start()
