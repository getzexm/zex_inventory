-- What the player sees and feels. The server decides.
local T = ZEX.Text
local cuffed = false
function IsCuffed() return cuffed end

RegisterNetEvent('zex_inventory:using', function(label, seconds) ZEX.Notify(T('using', label), 'info', seconds) end)

-- The inventory window opens the note. Without it, the text is shown here.
RegisterNetEvent('zex_inventory:note', function(slot, label, text)
  TriggerEvent('zex_inventory:onNote', slot, label, text)
  if not WasEventCanceled() then ZEX.Notify(text ~= '' and text or T('note_empty'), 'info', 10, label) end
end)

-- The server looks for a vehicle to repair, wash or open: the closest one, shared with the other players if it
-- is not yet. Answers its network id, true if there is one but it cannot be shared now, false if there is none.
-- A script that aims at a vehicle says which one, just before it uses the item: that one comes first.
local aimed, aimedAt = 0, 0
AddEventHandler('zex_inventory:aimedVehicle', function(v) aimed, aimedAt = v, GetGameTimer() end)
RegisterNetEvent('zex_inventory:shareVehicle', function(n, metres)
  local me, best = GetEntityCoords(PlayerPedId()), nil
  if aimed ~= 0 and GetGameTimer() - aimedAt < 5000 and #(me - GetEntityCoords(aimed)) <= metres then best = aimed end
  aimed = 0
  for _, v in ipairs(not best and GetGamePool('CVehicle') or {}) do
    local d = #(me - GetEntityCoords(v))
    if d <= metres then best, metres = v, d end
  end
  local id = best and SixM.GetVehicleNetworkId and SixM.GetVehicleNetworkId(best) or 0
  if best and id == 0 and SixM.GetVehicleNetworkId and SixM.NetworkRegisterVehicle and SixM.NetworkRegisterVehicle(best) then
    local stop = GetGameTimer() + 5000
    repeat
      id = SixM.GetVehicleNetworkId(best)
      if id == 0 then Wait(100) end
    until id ~= 0 or GetGameTimer() > stop
  end
  TriggerServerEvent('zex_inventory:vehicleShared', n, id ~= 0 and id or best ~= nil)
end)

-- Handcuffed (zexframework holds the hands): the window closes.
AddEventHandler('zex:onCuffed', function(on)
  cuffed = on == true
  if cuffed then CloseInventory() end
end)

-- What to press, with zex_interact. Without it: the help text of ZexM.
-- Each place has its card: 'ground', 'trunk'. No text: its card goes away.
local NAMES = { [38] = '~INPUT_CONTEXT~', [23] = '~INPUT_ENTER~', [47] = '~INPUT_DETONATE~' }
local cards = {}
function Prompt(place, key, text)
  if not text and not cards[place] then return end
  cards[place] = text and { key = key, text = text } or nil
  local list = {}
  for _, name in ipairs({ 'ground', 'search', 'loot', 'trunk' }) do list[#list + 1] = cards[name] end
  if #list == 0 then return ZEX.HidePrompt() end
  if ZEX.ShowPrompt(list) or not text then return end
  BeginTextCommandDisplayHelp('STRING')
  AddTextComponentSubstringPlayerName(NAMES[key] .. ' ' .. text)
  EndTextCommandDisplayHelp(0, false, false, 600)
end

CreateThread(function()
  while not ZEX.IsPlayerLoaded() do Wait(500) end
  local on, info = ZEX.AwaitServerCallback('zex_inventory:start')
  SetItemInfo(info)
  cuffed = on == true
  if cuffed then CloseInventory() end
end)

-- The item phone: takes zex_phone out, or puts it away.
RegisterNetEvent('zex_inventory:phone', function()
  local ok, done = pcall(function()
    local phone = exports.zex_phone
    if phone:isOpen() then phone:close() return true end
    return phone:open()
  end)
  if ok and done then return end
  -- In a vehicle, dead, in the pause menu, or while it goes away: not now. Otherwise it cannot open here at all: said as it is. F8 has the reason.
  local ped = PlayerPedId()
  local later = IsPedInAnyVehicle(ped, false) or IsEntityDead(ped) or IsPauseMenuActive() or (SixM.IsHoldingPhone and SixM.IsHoldingPhone())
  ZEX.Notify(T(not ok and 'unavailable' or later and 'not_now' or 'no_phone'), 'error')
end)
