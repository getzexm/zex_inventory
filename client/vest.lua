-- The vest on the character: the game only has armour while a protection is worn. ZexM puts one on; here it comes off,
-- and the server is told what is left of it. Nothing runs without a vest.
local PLACE = 'F8BB65BE'        -- the place of the vest among the clothes
local vest                      -- the one worn: { name, serial }
local chosen = {}               -- model → the vest the game took for it: the same one comes back
local none = {}                 -- model → when no vest went on it: not tried again for 10 minutes

local function can() return type(SixM.SetPlayerOutfitPiece) == 'function' and type(SixM.GetPlayerOutfitPieces) == 'function' and type(SixM.GetPlayerOutfitState) == 'function' end
-- The code of the vest worn, '' if there is none, nil if the game has not read the clothes yet.
local function piece()
  local text = SixM.GetPlayerOutfitPieces()
  return text and (text:match('(%x+):' .. PLACE) or '')
end
local function waitFor(ms, f)
  local limit = GetGameTimer() + ms
  while not f() do
    if GetGameTimer() > limit then return false end
    Wait(100)
  end
  return true
end
local function settled() return SixM.GetPlayerOutfitState() ~= 'en cours' end

-- key: '' to take it off. Returns false if the game refused.
local function wear(key, ms)
  waitFor(ms or 10000, function() return settled() and piece() end)
  local old = piece()
  if old == key then return true end
  if not old or not SixM.SetPlayerOutfitPiece(PLACE, key, old:sub(9)) then return false end
  Wait(0)
  waitFor(ms or 15000, settled)
  return waitFor(ms and 1000 or 3000, function() return piece() == key end)
end

-- Off at once. SixM.RemovePlayerVest does it all; an older ZexM: the clothes, then the armour.
local function takeOff(left)
  if type(SixM.RemovePlayerVest) ~= 'function' then
    local ok = not can() or wear('')
    if ok then SetPedArmour(PlayerPedId(), 0) end
    return ok
  end
  waitFor(10000, function() return settled() and piece() end)
  if not SixM.RemovePlayerVest() then return piece() == '' end   -- there was none
  Wait(0)
  waitFor(15000, settled)
  local ok = waitFor(3000, function() return piece() == '' end)
  if not ok and left then SetPedArmour(PlayerPedId(), left) end
  return ok
end

-- What is left, once a second and only when it changed. The armour reads 0 while clothes are changing: that has to last.
local function watch(mine)
  CreateThread(function()
    local last, zero, without = nil, 0, 0
    while vest == mine do
      Wait(1000)
      if vest ~= mine then return end
      if ZEX.IsDead() then goto next end   -- told at the death: the game may change it after
      without = can() and piece() == '' and without + 1 or 0
      if without >= 5 then
        vest = nil
        ShowVest(nil)
        return TriggerServerEvent('zex_inventory:vestLost', mine.serial)
      end
      local left = math.tointeger(GetPedArmour(PlayerPedId())) or 0
      zero = left == 0 and zero + 1 or 0
      if left ~= last and without == 0 and (left > 0 or zero >= 5) then
        last = left
        TriggerServerEvent('zex_inventory:armour', left)
      end
      ::next::
    end
  end)
end

-- Being put on or taken off, with its gesture. Never for ever: the answer of the server can be lost.
local moving
function IsVestBusy() return moving ~= nil and GetGameTimer() - moving < 45000 end
exports('IsVestBusy', IsVestBusy)

RegisterNetEvent('zex_inventory:vest', function(n, what, d)
  if what == 'busy' then
    moving = d and GetGameTimer() or nil
    return
  end
  if what == 'on' then
    vest = d
    if can() then
      local key = piece()
      if key and key ~= '' then chosen[SixM.GetPlayerModel()] = key end
    end
    ShowVest(d)
    return watch(d)
  end
  if what == 'gone' then   -- taken off with its gesture: ZexM has done everything
    vest = nil
    return ShowVest(nil)
  end
  if what == 'none' then
    if can() then none[SixM.GetPlayerModel()] = GetGameTimer() end
    return
  end
  CreateThread(function()
    if what == 'ready' then
      local model = can() and SixM.GetPlayerModel()
      local key, since = chosen[model], none[model]
      if since and GetGameTimer() - since < 600000 then return TriggerServerEvent('zex_inventory:vestDone', n, false) end
      return TriggerServerEvent('zex_inventory:vestDone', n, not key or wear(key, 3000))
    end
    if what == 'late' then
      local key = can() and not vest and piece()
      if key and key ~= '' then
        chosen[SixM.GetPlayerModel()], none[SixM.GetPlayerModel()] = key, nil
        takeOff()
      end
      return TriggerServerEvent('zex_inventory:vestDone', n, true)
    end
    local mine, left = vest, math.tointeger(GetPedArmour(PlayerPedId()))
    vest = nil
    if left == 0 then left = nil end   -- already told if it is true
    local ok = takeOff(left)
    if ok then
      ShowVest(nil)
    elseif mine then
      vest = mine
      watch(mine)
    end
    TriggerServerEvent('zex_inventory:vestDone', n, ok, left)
  end)
end)

AddEventHandler('zex:onDeath', function()
  if vest then TriggerServerEvent('zex_inventory:armour', math.tointeger(GetPedArmour(PlayerPedId())) or 0) end
end)

-- For zex_character: this place is an item while a vest is worn, it is not kept with the clothes.
exports('GetVestPlace', function() return vest and PLACE or nil end)

AddEventHandler('onResourceStop', function(name)
  if name ~= GetCurrentResourceName() or not vest then return end
  local key = can() and piece()
  if type(SixM.RemovePlayerVest) == 'function' then SixM.RemovePlayerVest()
  elseif key and key ~= '' then SixM.SetPlayerOutfitPiece(PLACE, '', key:sub(9)) end
  SetPedArmour(PlayerPedId(), 0)
end)
