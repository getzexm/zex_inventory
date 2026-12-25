-- The vest a player wears, one at a time. Like a weapon in hand, the item keeps its slot: it is marked there, and
-- using it again takes it off. What is left of it stays with the item (data.armour, out of 100): taking it off and
-- putting it back on repairs nothing.
Vest = {}
local T = ZEX.Text
local worn = {}                 -- player → { item, serial, armour, most }
local waiting, number = {}, 0

-- Asks the game of the player (client/vest.lua) and waits: 'ready' puts back the vest it had chosen (false: none fits this
-- model), 'off' takes it off at once, without a gesture, 'late' too, after remembering it.
-- Returns true or false, and what is left of the vest.
local function ask(src, what)
  number = number + 1
  local n, answer = number, promise.new()
  waiting[n] = { src = src, answer = answer }
  SetTimeout(40000, function() if waiting[n] then waiting[n] = nil answer:resolve({ false }) end end)
  TriggerClientEvent('zex_inventory:vest', src, n, what)
  local r = Citizen.Await(answer)
  return r[1], r[2]
end
RegisterNetEvent('zex_inventory:vestDone', function(n, ok, left)
  local w = waiting[n]
  if not w or w.src ~= source then return end
  waiting[n] = nil
  w.answer:resolve({ ok == true, math.type(left) == 'integer' and left or nil })
end, { debit = 5 })

local function find(player, w)
  for _, o in ipairs(player.getInventory()) do
    if o.name == w.item and o.data and o.data.serial == w.serial then return o end
  end
end

-- The player says what is left: never more than before. One less is only the rounding of the game.
local function keep(src, w, left)
  if not left or left < 0 or left >= w.armour - (left > 0 and 1 or 0) then return end
  w.armour = left
  local player = ZEX.GetPlayer(src)
  local item = player and find(player, w)
  if item then
    item.data.armour = left
    player.setItemData(item.slot, item.data)
  end
end
RegisterNetEvent('zex_inventory:armour', function(left)
  local src = source
  local w = worn[src]
  if not w or w.armour == 0 or math.type(left) ~= 'integer' then return end
  keep(src, w, left)
  if w.armour == 0 then ZEX.Notify(src, T('vest_dead'), 'error', 6) end
end, { debit = 5 })

function Vest.Worn(src) return worn[src] end
function Vest.IsThis(src, item)
  local w = worn[src]
  return w ~= nil and w.item == item.name and item.data ~= nil and item.data.serial == w.serial
end

-- With its gesture, if this ZexM knows how. The answer of ZexM, and what is left of the vest: announced by the player's
-- game, so keep() never takes it for more than what is written here, and anything but 0 to 100 is ignored.
local ENDED, SECONDS = { ok = true, none = true }, 3
local function gesture(src, w, o)
  local state, left = Ask(SixM.RemovePlayerArmour, src, o)
  if worn[src] ~= w then return true end              -- it came off meanwhile, or the player left
  if state == 'ok' and math.type(left) == 'integer' and left <= 100 then keep(src, w, left) end
  if ENDED[state] then
    worn[src] = nil
    TriggerClientEvent('zex_inventory:vest', src, nil, 'gone')
    return true
  end
  -- timeout: nobody knows. It stays marked; if it did come off, the player's game says so (vestLost).
  if state == 'timeout' then return false, 'vest_unsure', state end
  return false, state ~= 'unavailable' and BodyState(state, 'armour') or 'vest_stuck', state
end

-- use, item: the player takes it off. Without them, it left with its item: at once. ZexM refuses while a weapon is in
-- their hands, or may not answer: then their game takes it off alone. After "armed", ZexM is asked again: the vest is off
-- when ZexM says so, not when the player's game does.
-- Returns true, or false and the text that says why it is still on.
function Vest.TakeOff(src, use, item)
  local w = worn[src]
  if not w then return true end
  if use and Vest.HasGesture() then
    local o = GestureOptions(use, item)
    o.seconds = SECONDS
    return gesture(src, w, o)
  end
  local state
  if Vest.HasGesture() then
    local off, _, why = gesture(src, w, { seconds = 0 })
    if off then return true end
    state = why
  end
  local ok, left = ask(src, 'off')
  if worn[src] ~= w then return true end
  keep(src, w, left)
  if state == 'armed' then return gesture(src, w, { seconds = 0 }) end
  if not ok then return false, 'vest_stuck' end
  worn[src] = nil
  return true
end
function Vest.HasGesture() return type(SixM.RemovePlayerArmour) == 'function' end

-- Other clothes took its place, or it came off after ZexM stopped waiting: the player's game says so. Its word alone
-- frees nothing: ZexM takes off at once what would be left, and the vest stays marked until it has.
RegisterNetEvent('zex_inventory:vestLost', function(serial)
  local src = source
  local w = worn[src]
  if not w or w.serial ~= serial or w.leaving then return end
  w.leaving = true
  CreateThread(function()
    if Vest.HasGesture() then gesture(src, w, { seconds = 0 }) else Vest.TakeOff(src) end
    w.leaving = nil
  end)
end, { debit = 2 })

-- ZexM can try several vests, for 25 seconds. Here: the time of the gesture and of the first one. A vest that comes later
-- is remembered for this model and taken off: the next time, it is the first one.
local ONE_TRY = 6
local function putOn(src, left, o)
  local answer = promise.new()
  local state
  SixM.AddPlayerArmour(src, left, o, function(r)
    if state == 'late' then return r == 'ok' and CreateThread(function() ask(src, 'late') end) end
    state = r
    answer:resolve(r)
  end)
  SetTimeout(math.floor(((o.seconds or 0) + ONE_TRY) * 1000), function()
    if state then return end
    state = 'late'
    answer:resolve('late')
  end)
  return Citizen.Await(answer)
end

local function useVest(src, use, item)
  local this, w = Vest.IsThis(src, item), worn[src]
  local off, why = Vest.TakeOff(src, use, item)
  if not off then return false, why end
  local player = ZEX.GetPlayer(src)
  if not player then return false, 'not_now' end      -- they left during the gesture
  if this then
    ZEX.Notify(src, T('vest_off', math.floor(w.armour / w.most * 100 + 0.5)), 'info', 6)
    return true
  end
  -- The other vest took time to come off: this one has to be where it was.
  local here = player.getItem(item.slot)
  local data = here and here.data or {}
  if not here or here.name ~= item.name or data.serial ~= (item.data and item.data.serial) then return false, 'not_now' end
  local left = math.tointeger(data.armour) or use.vest
  if left < 1 then return false, 'vest_dead' end
  if not data.serial then
    data.serial = Hands.NewSerial()
    if not player.setItemData(item.slot, data) then return false, 'not_now' end
  end
  if not ask(src, 'ready') then return false, 'vest_no_fit' end
  if not SixM.AddPlayerArmour then return false, 'unavailable' end
  local state = putOn(src, left, GestureOptions(use, item))
  if state == 'late' or state == 'unavailable' then
    TriggerClientEvent('zex_inventory:vest', src, nil, 'none')
    return false, 'vest_no_fit'
  end
  if state ~= 'ok' then return false, BodyState(state, 'armour') end
  w = { item = item.name, serial = data.serial, armour = left, most = use.vest }
  worn[src] = w
  player = ZEX.GetPlayer(src)
  local now = player and find(player, w)
  if not now then Vest.TakeOff(src) return false, 'not_now' end   -- given or dropped meanwhile
  TriggerClientEvent('zex_inventory:vest', src, nil, 'on', { name = w.item, serial = w.serial })
  TriggerClientEvent('zex_inventory:vestOn', src, now.slot)   -- how to take it off, with the key they chose
  return true
end

-- Their game knows while it lasts: the clothes are not changed meanwhile (client/clothes.lua, zex_character).
function Vest.Use(src, use, item)
  TriggerClientEvent('zex_inventory:vest', src, nil, 'busy', true)
  local ran, ok, why = pcall(useVest, src, use, item)
  TriggerClientEvent('zex_inventory:vest', src, nil, 'busy', false)
  if not ran then error(ok, 0) end
  return ok, why
end

-- A plate: only on the vest that is worn, never more than when it was new.
function Vest.Add(src, points)
  local w = worn[src]
  if not w then return end
  w.armour = math.min(w.most, w.armour + points)
  local player = ZEX.GetPlayer(src)
  local item = player and find(player, w)
  if not item then return end
  item.data.armour = w.armour
  player.setItemData(item.slot, item.data)
end

-- Given, dropped, put in a trunk: it comes off. Refused: tried again until it is off.
local function follow(src)
  src = tonumber(src)
  local w, player = worn[src], ZEX.GetPlayer(src)
  if not w or not player or w.following or find(player, w) then return end
  w.following = true
  CreateThread(function()
    while worn[src] == w and not Vest.TakeOff(src) do
      Wait(5000)
      player = ZEX.GetPlayer(src)
      if not player or find(player, w) then break end
    end
    w.following = nil
  end)
end
for _, e in ipairs({ 'zex:itemRemoved', 'zex:itemDropped', 'zex:itemMoved', 'zex:itemGiven' }) do AddEventHandler(e, follow) end

-- Up again: the game starts again without armour. The vest comes off, with what was left at the death.
AddEventHandler('zex:playerRevived', function(src)
  src = tonumber(src)
  if worn[src] then CreateThread(function() Vest.TakeOff(src) end) end
end)

-- Another character of the same player: the vest stays with the one who wore it.
AddEventHandler('zex:characterLeaving', function(src)
  if not worn[src] then return end
  worn[src] = nil
  TriggerClientEvent('zex_inventory:vest', src, 0, 'off')
end)
AddEventHandler('playerDropped', function() worn[tonumber(source)] = nil end)
