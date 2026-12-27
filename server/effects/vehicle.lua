-- What an item does to a vehicle: repair, wash, open the lock, the key. The rules of an effect: body.lua.
local VEHICLE = {
  repair = function(v) return ZEX.RepairVehicle(v.id) end,
  wash = function(v) return ZexM.CleanVehicle and ZexM.CleanVehicle(v.id) end,
  unlock = function(v) return ZexM.SetVehicleLock and ZexM.SetVehicleLock(v.id, 1) end,
}
local LOCKED = { [2] = true, [3] = true, [5] = true, [7] = true, [10] = true, [20] = true }
Effects.vehicle = {
  find = function(src, use, item, before)
    local key = use.vehicle == 'key' and (item.data and item.data.vehicle or '') or nil
    local metres = key and Config.KeyDistance or Config.VehicleDistance
    local wanted
    if before then wanted = before.id elseif not key then wanted = Near.ShareVehicle(src, metres) end
    local v = Near.Vehicle(src, metres, key, wanted)
    -- The lock of a vehicle that was just shared comes a little after it (2 s).
    local tries = 0
    while v and use.vehicle == 'unlock' and v.lock == nil and tries < 12 do
      Wait(250)
      tries = tries + 1
      v = Near.Vehicle(src, metres, nil, v.id)
    end
    if not v then return nil, key and 'key_far' or wanted and 'not_now' or 'no_vehicle' end
    if not key and (v.speed or 0) > 1 then return nil, 'vehicle_moves' end
    if use.vehicle == 'unlock' and not LOCKED[v.lock] then return nil, 'vehicle_open' end
    return v
  end,
  act = function(src, use, _, v)
    if use.vehicle == 'key' then
      if not ZexM.SetVehicleLock then return false, 'unavailable' end
      local open = LOCKED[v.lock]
      if not ZexM.SetVehicleLock(v.id, open and 1 or 2) then return false, 'unavailable' end
      Say(src, 'success', open and 'car_open' or 'car_closed')
      return true
    end
    if use.luck and math.random(100) > use.luck then return false, 'broke', true end
    if not VEHICLE[use.vehicle](v) then return false, 'unavailable' end
    Say(src, 'success', 'vehicle_' .. use.vehicle)
    return true
  end,
}
