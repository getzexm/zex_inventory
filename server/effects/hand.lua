-- What an item becomes: opened, taken in hand, put on the ground. The rules of an effect: body.lua.
Effects.open = { act = function(src, use)
  local player, given = ZEX.GetPlayer(src), {}
  for name, n in pairs(use.open) do
    if not player.addItem(name, n) then
      for other, count in pairs(given) do player.removeItem(other, count) end
      return false, 'no_room'
    end
    given[name] = n
  end
  return true
end }

-- Taken in hand, put away (server/hands.lua)
Effects.gadget = { act = function(src, use, item) return Hands.Take(src, item, use.gadget) end }
Effects.weapon = { act = function(src, use, item) return Hands.Take(src, item, use.weapon.spec, use.weapon) end }

-- Placed on the ground, in front of the player. zexframework keeps it, and anyone can take it.
Effects.place = { act = function(src, _, item)
  local p, h = ZEX.GetPlayerCoords(src)
  if not p then return false, 'unavailable' end
  local a = math.rad(h or 0.0)
  local ok, why = ZEX.GetPlayer(src).placeItem(item.slot, { x = p.x - math.sin(a) * 1.2, y = p.y + math.cos(a) * 1.2, z = p.z, heading = h })
  return ok, why == 'ground' and 'why_ground' or 'not_now'
end }
