-- The window. TAB opens it. Keys 1 to 5 use the first five slots. The trunk of a vehicle: client/trunk.lua.
-- It only asks: the server checks and does everything.
local T = ZEX.Text
local open, pageReady, closedAt = false, false, -1000
local right = 'ground'      -- what is on the right: 'ground', 'open' (a trunk, a stash) or the number of a bag
local part                  -- 'trunk' or 'glovebox', asked to the server
local info, settings = {}, { distance = 3.0 }
local shownGround, near = '', nil

function SetItemInfo(d)
  if d then info, settings = d.items, d.settings or settings end
end
function ItemInfo() return info end

local WORDS = { 'title', 'sub', 'quick', 'keys', 'give', 'give_sub', 'give_short', 'take', 'store', 'drop', 'split', 'rename', 'ok', 'back',
  'help_drag', 'help_drag_do', 'help_right', 'help_right_do', 'help_shift', 'help_shift_do', 'help_close', 'help_close_do', 'note_hint', 'save',
  'empty_slot', 'uses', 'uses_one', 'protection', 'clip', 'serial', 'decimal', 'kg' }
local function words()
  local w = {}
  for _, name in ipairs(WORDS) do w[name] = T('window_' .. name) end
  for _, verb in ipairs({ 'use', 'wear', 'open', 'show', 'play', 'write', 'hold', 'place', 'eat', 'drink', 'put_away', 'take_off' }) do w['verb_' .. verb] = T('verb_' .. verb) end
  w.away_key = T('away_key', '{1}')
  w.too_heavy, w.no_slot, w.money, w.lang = T('why_weight'), T('why_slots'), ZEX.FormatMoney(1234567), ZEX.GetLanguage()
  return w
end

local WHY = { weight = 1, slots = 1, limit = 1, bag = 1, far = 1, gone = 1, locked = 1, moving = 1, rename = 1, ground = 1, busy = 1, refused = 1, does_not_fit = 1 }
function Because(why)
  if why == 'cuffed' then return T('hands_tied') end
  return T(WHY[why] and 'why_' .. why or 'not_now')
end

-- What is on the ground within reach, always in the same order.
local function ground()
  local me, l = GetEntityCoords(PlayerPedId()), {}
  if not IsPedInAnyVehicle(PlayerPedId(), false) then
    for _, d in ipairs(ZEX.GetDrops()) do
      if #(me - GroundOf(d)) <= settings.distance then l[#l + 1] = d end
    end
  end
  table.sort(l, function(a, b) return a.id < b.id end)
  local items = {}
  for i, d in ipairs(l) do items[i] = { slot = i, id = d.id, name = d.name, label = d.label, count = d.count, weight = 0 } end
  return items
end
local function rightSide()
  local r
  if right ~= 'ground' then r = ZEX.GetInventory(right) end
  if r then
    r.kind = right == 'open' and (part or 'stash') or 'bag'
    r.sub = T(r.kind == 'bag' and 'window_bag_sub' or 'window_stash_sub')
    return r
  end
  right = 'ground'
  local items = ground()
  return { kind = 'ground', label = T('window_ground'), sub = T('window_ground_sub'), slots = math.max(30, #items), maxWeight = 0, items = items }
end

-- The closest player who can be given something.
local function closest()
  local me, best, d = GetEntityCoords(PlayerPedId()), nil, settings.distance
  for _, p in ipairs(GetActivePlayers()) do
    if p ~= PlayerId() then
      local far = #(me - GetEntityCoords(GetPlayerPed(p)))
      if far <= d then
        local id, name = GetPlayerServerId(p), GetPlayerName(p)
        best, d = { id = id, name = ZEX.ShownName and ZEX.ShownName(id, name) or name }, far
      end
    end
  end
  return best
end

local function refresh(all)
  local who = closest()
  if all or (who and who.id) ~= (near and near.id) then
    near = who
    SendNUIMessage({ action = 'near', near = near })
  end
  if right ~= 'ground' then return end
  local r = rightSide()
  local now = json.encode(r.items)
  if all or now ~= shownGround then
    shownGround = now
    SendNUIMessage({ action = 'right', right = r })
  end
end

-- The key of a slot of the quick access, as the player chose it in the settings. nil: this slot has none.
function QuickKey(slot)
  local first = Config.QuickKeys[slot]
  if not first or not SixM.GetKeyMapping then return first and tostring(first) end
  return (SixM.GetKeyMapping('zex_slot_' .. slot))
end
-- For the window: what it shows, and the name of the key (the one of RegisterKeyMapping), to know it when it is pressed there.
local function quickKeys()
  local l, names = {}, {}
  for i = 1, 5 do
    l[i], names[i] = QuickKey(i) or '', ''
    if l[i] ~= '' and SixM.GetKeyMapping then names[i] = select(2, SixM.GetKeyMapping('zex_slot_' .. i)) or '' end
  end
  return l, names
end
local function howToPutAway(slot)
  local k = QuickKey(slot)
  return k and T('away_key', k) or T('away_menu')
end
-- The server knows the slot, only the game of the player knows its key.
RegisterNetEvent('zex_inventory:putFirst', function(label, slot) ZEX.Notify(T('put_first', label) .. ' ' .. howToPutAway(slot), 'error', 6) end)
RegisterNetEvent('zex_inventory:vestOn', function(slot)
  local k = QuickKey(slot)
  ZEX.Notify(k and T('vest_on_key', k) or T('vest_on_menu'), 'success', 8)
end)
-- Changed in the settings: the window shows the new one at once.
AddEventHandler('sixm:keyMappingChanged', function()
  if open ~= 'window' then return end
  local keys, names = quickKeys()
  SendNUIMessage({ action = 'quickKeys', keys = keys, names = names })
end)

-- F1 to F12, ALT and the mouse never reach the page: ZexM tells us, and the page does what it does with the other keys.
AddEventHandler('sixm:keyInPage', function(command)
  if open ~= 'window' then return end
  local slot = tonumber(command:match('^zex_slot_(%d+)$'))
  if slot or command == 'zex_inventory' then SendNUIMessage({ action = 'pressed', slot = slot }) end
end)

-- What is in hand, from the server: the window shows its slot. The first one of the session says how to put it away.
local hand, told = nil, false
function ShowHand(h)
  hand = h and { name = h.name, serial = h.serial } or nil
  if open == 'window' then SendNUIMessage({ action = 'hand', hand = hand }) end
  if not h or told then return end
  told = true
  ZEX.Notify(T('in_hand', h.label) .. ' ' .. howToPutAway(h.slot), 'info', 8)
end

-- The vest worn, from client/vest.lua: its slot is marked too.
local vest
function ShowVest(d)
  vest = d
  if open == 'window' then
    SendNUIMessage({ action = 'vest', vest = vest })
    ShowClothes()
  end
end
function WornVest() return vest end

function IsInventoryOpen() return open ~= false end

-- For the resources that draw something on the screen: they hide it behind the window. The first event is the same with
-- any inventory (README.md of zexframework), the second one is ours.
local function tell()
  TriggerEvent('zex:onInventoryOpen', open ~= false)
  TriggerEvent('zex_inventory:onOpen', open ~= false)
end

-- The minimap goes away behind the window, whole: its signs were seen through it. Then the choice of the player comes back.
local mapHidden = false
local function hideMap(on)
  if on == mapHidden then return end
  mapHidden = on
  -- In a thread of ours: ZexM keeps this request under the name of the resource that calls. Opened by exports.zex_inventory:Open() from
  -- another resource and closed with the key, it was hidden by one and given back by the other: the minimap never came back.
  CreateThread(function()
    if on then DisplayRadar(false)
    elseif SixM.SetMinimapMode then SixM.SetMinimapMode('player') else DisplayRadar(true) end
  end)
end

function CloseInventory()
  if not open then return end
  open, closedAt = false, GetGameTimer()
  tell()
  hideMap(false)
  SetNuiFocus(false, false)
  SendNUIMessage({ action = 'close' })
  if SixM.HidePlayerPreview then SixM.HidePlayerPreview(250) end
  if ZEX.GetInventory('open') then CreateThread(function() ZEX.CloseStash() end) end
end

local function possible()
  return pageReady and not IsCuffed() and not ZEX.IsDead() and ZEX.IsPlayerLoaded() and ZEX.HasArrived() and not IsPauseMenuActive()
end

local function focus(mode)
  SetNuiFocus(true, true)
  CreateThread(function()
    while open == mode do   -- a menu of the game opened at the same time keeps the mouse: ask for it again
      Wait(500)
      if open ~= mode then return end
      if not IsNuiFocused() then SetNuiFocus(true, true) end
      if mode == 'window' then refresh() end
    end
  end)
end

local function show(which)
  if open or not possible() or IsNuiFocused() then return false end
  open, right = 'window', which or 'ground'
  Prompt('ground')
  Prompt('search')
  Prompt('trunk')
  tell()
  hideMap(true)
  local player, accounts = ZEX.GetPlayerData(), {}
  for name in pairs(player.accounts) do accounts[name] = true end
  local i = player.identity
  near = closest()
  local r = rightSide()
  shownGround = json.encode(r.items)
  local keys, names = quickKeys()
  SendNUIMessage({ action = 'open', words = words(), info = info, accounts = accounts, player = ZEX.GetInventory(), right = r, near = near, hand = hand, vest = vest, quickKeys = keys, quickNames = names,
    me = { name = i and i.firstname .. ' ' .. i.lastname or player.name, job = player.job and player.job.label } })
  ShowClothes(true)
  focus('window')
  if SixM.ShowPlayerPreview then SixM.ShowPlayerPreview({ screenX = 0.5 }) end
  return true
end

-- For client/trunk.lua
function IsTrunkPossible() return settings.trunk and not open and possible() end

local asking = false
function OpenVehicleSide(v, which)
  local id = SixM.GetVehicleNetworkId and SixM.GetVehicleNetworkId(v) or 0
  if asking or id == 0 then return false, 'vehicle' end
  asking, part = true, which
  local ok, why = ZEX.OpenVehicle(id, which, GetDisplayNameFromVehicleModel(GetEntityModel(v)))
  asking = false
  if not ok then part = nil end
  return ok, why
end

local function toggle()
  if open then return CloseInventory() end
  if GetGameTimer() - closedAt < 250 or asking or not possible() then return end
  CreateThread(function()
    local v = GetVehiclePedIsIn(PlayerPedId(), false)
    if v ~= 0 and settings.glovebox and OpenVehicleSide(v, 'glovebox') then return end   -- it opens the window itself
    show()
  end)
end
RegisterCommand('zex_inventory', toggle)
for i = 1, #Config.QuickKeys do
  RegisterCommand('zex_slot_' .. i, function()
    if open or not possible() or IsNuiFocused() then return end
    CreateThread(function() ZEX.UseItem(i) end)
  end)
end
CreateThread(function()
  while not ZEX.HasTexts() do Wait(100) end   -- the names of the keys, in the language of the server
  RegisterKeyMapping('zex_inventory', T('key_window'), 'keyboard', Config.OpenKey)
  if SixM.SetKeyMappingTap then SixM.SetKeyMappingTap('zex_inventory', 'vehicle') end
  for i, key in ipairs(Config.QuickKeys) do RegisterKeyMapping('zex_slot_' .. i, T('key_quick', i), 'keyboard', tostring(key)) end
end)

-- What changes -------------------------------------------------------------------------------------

AddEventHandler('zex:onInventory', function(which, content)
  if which == 'open' then
    if not content then
      part = nil
      if right == 'open' then
        right = 'ground'
        if open == 'window' then refresh(true) end
      end
    elseif open == 'window' then
      right = 'open'
      SendNUIMessage({ action = 'right', right = rightSide() })
    elseif not show('open') then CreateThread(function() ZEX.CloseStash() end) end
  elseif open ~= 'window' then return
  elseif which == 'player' then SendNUIMessage({ action = 'player', player = content })
  elseif which == right then
    if content then SendNUIMessage({ action = 'right', right = rightSide() }) else right = 'ground' refresh(true) end
  end
end)
AddEventHandler('zex:onSlots', function(which, slots)
  if open ~= 'window' then return end
  if which == 'player' then SendNUIMessage({ action = 'slots', zone = 'player', slots = slots })
  elseif which == right then SendNUIMessage({ action = 'slots', zone = 'right', slots = slots }) end
end)
AddEventHandler('zex:onDrops', function() if open == 'window' then refresh() end end)
AddEventHandler('zex:onDeath', CloseInventory)
-- ZexM took the mouse back because the page did not answer ESC: close. A menu of the game: the window stays.
AddEventHandler('sixm:focusLost', function(resource, why)
  if resource == GetCurrentResourceName() and why ~= 'menu' then CloseInventory() end
end)
AddEventHandler('onResourceStop', function(name) if name == GetCurrentResourceName() then CloseInventory() end end)

-- What the player asks -----------------------------------------------------------------------------

RegisterNUICallback('ready', function(_, answer) pageReady = true answer(true) end)
RegisterNUICallback('close', function(_, answer) answer(true) CloseInventory() end)

-- Refused: the page showed it too early, it gets everything again.
local function reply(answer, ok, why)
  if ok then return answer({ ok = true }) end
  answer({ ok = false, text = Because(why), player = ZEX.GetInventory(), right = rightSide() })
end

RegisterNUICallback('move', function(d, answer)
  if open ~= 'window' then return answer({ ok = true }) end
  if right == 'ground' and d.from ~= d.to then
    if d.to == 'right' then return reply(answer, DropFromHand(d.slot, d.count)) end
    return reply(answer, ZEX.PickupItem(d.id, d.toSlot))
  end
  reply(answer, ZEX.MoveItem(d.from == 'player' and 'player' or right, d.slot, d.to == 'player' and 'player' or right, d.toSlot, d.count))
end)
RegisterNUICallback('give', function(d, answer) reply(answer, ZEX.GiveItem(d.slot, d.id, d.count)) end)
RegisterNUICallback('rename', function(d, answer) reply(answer, ZEX.RenameItem(d.slot, d.label)) end)
RegisterNUICallback('use', function(d, answer)   -- the window closes: the movement of the character is seen
  answer({ ok = true })
  CloseInventory()
  local ok, why = ZEX.UseItem(d.slot)
  if not ok then ZEX.Notify(Because(why), 'error') end
end)
-- bag: its number; nothing: back to the trunk or the ground.
RegisterNUICallback('right', function(d, answer)
  right = d.bag and ZEX.GetInventory(d.bag) and d.bag or ZEX.GetInventory('open') and 'open' or 'ground'
  answer({ ok = true, right = rightSide() })
end)

-- A note
AddEventHandler('zex_inventory:onNote', function(slot, label, text)
  if not possible() then return end
  CancelEvent()
  CloseInventory()
  open = 'note'
  tell()
  SendNUIMessage({ action = 'note', slot = slot, label = label, text = text, words = words() })
  focus('note')
end)
RegisterNUICallback('write', function(d, answer)
  answer({ ok = true })
  CloseInventory()
  if not ZEX.AwaitServerCallback('zex_inventory:write', d.slot, d.text) then ZEX.Notify(T('not_now'), 'error') end
end)

exports('Open', function() return show() end)
exports('Close', CloseInventory)
exports('IsOpen', IsInventoryOpen)
