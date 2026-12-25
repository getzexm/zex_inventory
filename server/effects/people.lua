-- Between players: the cards, the dice, the notes, the handcuffs. The rules of an effect: body.lua.
local T = ZEX.Text

-- Who the card is for: the first player who shows it. A resource can write it before, with the data
-- { name = …, birth = … } of the item.
Effects.card = { act = function(src, use, item)
  local player = ZEX.GetPlayer(src)
  local d = item.data or {}
  if not d.name then
    local i = player.getIdentity and player.getIdentity()
    d.name = i and (i.firstname .. ' ' .. i.lastname) or player.name
    d.birth = i and i.dateofbirth or nil
    player.setItemData(item.slot, d)
  end
  local text = d.birth and T('card_born', d.name, d.birth) or d.name
  Near.Around(src, Config.CardDistance, function(p) ZEX.Notify(p, text, 'info', 8, T('card_' .. use.card)) end)
  return true
end }

local COLOURS = { 'hearts', 'spades', 'clubs', 'diamonds' }
local ROLL = {
  dice = function() return math.random(6) end,
  coin = function() return T(math.random(2) == 1 and 'heads' or 'tails') end,
  card = function()
    local n = math.random(13)
    return T('card_of', ({ T('ace'), [11] = T('jack'), [12] = T('queen'), [13] = T('king') })[n] or n, T(COLOURS[math.random(4)]))
  end,
}
Effects.roll = { act = function(src, use)
  local text = T('roll_' .. use.roll, ZEX.GetPlayer(src).name, ROLL[use.roll]())
  Near.Around(src, Config.DiceDistance, function(p) ZEX.Notify(p, text, 'info', 5) end)
  return true
end }

Effects.note = { act = function(src, _, item)
  TriggerClientEvent('zex_inventory:note', src, item.slot, item.label, item.data and item.data.text or '')
  return true
end }

-- Arrests
-- Whoever cuffs them (this inventory or another script): what they hold is put away.
AddEventHandler('zex:cuffChanged', function(src, on)
  if on then Hands.PutAway(src) end
  TriggerEvent('zex_inventory:cuffed', src, on)
end)
Effects.cuffs = {
  find = function(src, use)
    local on = use.cuffs == 'on'
    return Near.Player(src, Config.CuffDistance, function(p) return ZEX.IsCuffed(p) ~= on and not ZEX.IsDead(p) end), on and 'nobody_close' or 'nobody_cuffed'
  end,
  -- Config.CuffJobs and the consent of zex_actions count here too. Without it, or with an older one: everyone, at once.
  before = function(src, use, _, who)
    if use.cuffs ~= 'on' or GetResourceState('zex_actions') ~= 'started' then return true end
    local ok, yes, why = pcall(function() return exports.zex_actions:AllowCuff(src, who) end)
    if not ok or yes then return true end
    return false, why
  end,
  act = function(src, use, _, who)
    local on = use.cuffs == 'on'
    if Near.Distance(src, who) > Config.CuffDistance + 1.0 or ZEX.IsCuffed(who) == on or ZEX.IsDead(who) then return false, 'not_now' end   -- while they answered
    if ZEX.SetCuffed(who, on) ~= true then return false, 'nobody_close' end
    Say(src, 'success', on and 'cuffs_on' or 'cuffs_off')
    Say(who, 'info', on and 'cuffs_you' or 'cuffs_you_off')
    return true
  end,
}
