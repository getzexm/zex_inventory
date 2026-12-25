-- The trunk: Alt on a vehicle, from behind, opens it. It only asks: the server checks.
local T = ZEX.Text

local function openTrunk(v)
  local ok, why = OpenVehicleSide(v, 'trunk')
  if not ok then ZEX.Notify(Because(why), 'error') end
end
-- The vehicle whose trunk can be opened from here, or 0.
local function behind()
  if not IsTrunkPossible() or IsPedInAnyVehicle(PlayerPedId(), false) then return 0 end
  local v = SixM.GetVehicleBehindPlayer(1.5) or 0
  return v ~= 0 and SixM.GetVehicleNetworkId and SixM.GetVehicleNetworkId(v) ~= 0 and v or 0
end

-- Aim at the vehicle, with zex_target and a ZexM that can. Else the key F: twice a second on foot, and at each image only behind a
-- vehicle, to take the key from the game.
-- set 6m_coffres_alt 0 in config.cfg: always the key.
local function alt() return GetConvarInt('6m_coffres_alt', 1) ~= 0 end
local run, aimed = 0, nil
local function trunk()
  run = run + 1
  local mine = run
  Prompt('trunk')
  if aimed then aimed = ZEX.RemoveTarget(aimed) and nil end
  if ZEX.HasTarget('entities') then
    aimed = ZEX.AddTarget({ type = 'vehicle' }, { text = T('open_trunk'), icon = 'box', distance = 5.0,
      condition = function(t) return alt() and behind() == t.entity end, action = function(t) openTrunk(t.entity) end })
  end
  while run == mine do
    local v = not (aimed and alt()) and behind() or 0
    if v == 0 then
      Prompt('trunk')
      Wait(aimed and 1000 or 500)
    else
      Prompt('trunk', 23, T('open_trunk'))
      local stop = GetGameTimer() + 500
      while GetGameTimer() < stop and not IsInventoryOpen() and run == mine do
        DisableControlAction(0, 23, true)
        if IsDisabledControlJustPressed(0, 23) then
          openTrunk(v)
          Wait(500)
        end
        Wait(0)
      end
    end
  end
end
CreateThread(function()
  Wait(0)   -- the other files of the resource are read first
  while not ZEX.IsPlayerLoaded() do Wait(500) end
  if not SixM.GetVehicleBehindPlayer then return end
  AddEventHandler('zex:onTarget', function() CreateThread(trunk) end)
  trunk()
end)
