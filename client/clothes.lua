-- The clothes around the character in the window: a click takes one off, another click puts it back. zex_character does it
-- (Config.Undress there); the bulletproof vest is an item, used like from its slot. Without zex_character, or once it is off
-- there: nothing is shown.
local PIECES = { 'hat', 'glasses', 'mask', 'necklace', 'top', 'vest', 'backpack', 'gloves', 'watch', 'ring', 'pants', 'socks', 'shoes' }
local T = ZEX.Text
local busy = false
local lastVest   -- the serial of the last vest worn

-- In zex_character: what the export returns, or false and 'off'.
local function character(name, ...)
  if GetResourceState('zex_character') ~= 'started' then return false, 'off' end
  local ok, a, b = pcall(function(...) return exports.zex_character[name](nil, ...) end, ...)
  if not ok then return false, 'off' end   -- an older one
  return a, b
end

-- The vest worn and true; else the one a click puts on, the last one worn, or the first of the inventory. nil: none.
local function findVest()
  local info, mine, first, last = ItemInfo(), WornVest(), nil, nil
  for _, o in ipairs((ZEX.GetInventory() or {}).items or {}) do
    local serial = o.data and o.data.serial
    if info[o.name] and info[o.name].armour then
      if mine and o.name == mine.name and serial == mine.serial then lastVest = serial return o, true end
      first = first or o
      if serial and serial == lastVest then last = o end
    end
  end
  return last or first, false
end

local function slots()
  local clothes, l = character('GetClothes'), {}
  local vest, worn = findVest()
  for _, id in ipairs(PIECES) do l[#l + 1] = { id = id, state = type(clothes) == 'table' and clothes[id] or 'none' } end
  for _, s in ipairs(l) do
    if s.id == 'vest' then
      s.state = worn and 'on' or vest and 'off' or 'none'
      local most = vest and ItemInfo()[vest.name].armour
      s.left = vest and math.floor(math.min(1.0, (vest.data and vest.data.armour or most) / most) * 100 + 0.5) or nil
    end
  end
  return l
end

-- first: the window opens, the words go with it.
function ShowClothes(first)
  local _, why = character('CanChangeClothes')
  if why == 'off' then return end
  local words
  if first then
    local names = ZEX.GetTexts('zex_character')
    words = { take_off = T('verb_take_off'), put_on = T('verb_wear'), all_off = T('window_all_off'), all_on = T('window_all_on') }
    for _, id in ipairs(PIECES) do words[id] = names[id] end
    words.ring = T('window_jewelry')
  end
  SendNUIMessage({ action = 'outfit', words = words, slots = slots() })
end

local function useVest(on)
  local item, worn = findVest()
  if not item or worn == on then return true end
  local ok, why = ZEX.UseItem(item.slot)
  if not ok then return false, why end
  -- The answer comes before the gesture: the clothes only move once it is over.
  local function is() return (WornVest() ~= nil) == on end
  local limit = GetGameTimer() + 2000
  while not is() and not IsVestBusy() and GetGameTimer() < limit do Wait(50) end
  while IsVestBusy() do Wait(100) end
  if is() then return true end
  return false, 'said'   -- the server said why
end

-- All of them: the vest goes first, and comes back last, only if it was worn. A second try does not forget it.
local vestWasOn = false
local function change(id, all)
  if id == 'vest' then
    local _, worn = findVest()
    vestWasOn = false
    return useVest(not worn)
  end
  local can, why = character('CanChangeClothes')
  if not can then return false, why end
  if id then
    local clothes = character('GetClothes')
    return character(type(clothes) == 'table' and clothes[id] == 'on' and 'TakeOffClothes' or 'PutOnClothes', id, true)
  end
  local ok, reason
  if all == 'off' then
    local _, worn = findVest()
    if worn then
      vestWasOn = true
      ok, reason = useVest(false)
      if not ok then return false, reason end
    end
    ok, reason = character('TakeOffClothes', 'all', true)
  else ok, reason = character('PutOnClothes', 'all', true) end
  if not ok and reason ~= 'nothing' then return false, reason end
  if all == 'on' and vestWasOn then
    vestWasOn = false
    return useVest(true)
  end
  return true
end

local known = {}
for _, id in ipairs(PIECES) do known[id] = true end
RegisterNUICallback('outfit', function(d, answer)
  local id, all = d.id, d.all
  if busy or not IsInventoryOpen() or not known[id] and all ~= 'off' and all ~= 'on' then return answer({ slots = slots() }) end
  busy = true
  local ran, ok, why = pcall(change, known[id] and id or nil, all)
  busy = false
  if not ran then print(('^1zex_inventory (clothes): %s^7'):format(tostring(ok))) ok, why = false, nil end
  if not ok and why ~= 'said' then ZEX.Notify(Because(why), 'error') end
  answer({ slots = slots() })
end)
