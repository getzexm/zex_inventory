-- What an item does to a body: food, care, the vest, getting someone up.
--
-- Effects.<name>: what the "use" of items.lua does. "use = { health = 40 }" calls Effects.health. To add yours, write a new
-- file next to this one and put it in fxmanifest.lua, before server/use.lua:
--
-- find(src, use, item, before): what it will work on, or nil and the text that says why not. It may wait.
-- "before": what it found when the player began, the second time it is called.
-- gesture: the effect takes its own time, with an animation of the game.
-- before(src, use, item): what takes that time, before the item is taken. true, or false and the text that says why not.
-- after(src): always called at the end, whatever happened.
-- act(src, use, item, found): true, or false and the text that says why not. 'lost': it broke.
Effects = {}

-- What ZexM needs for a gesture. Gestures, in items.lua: the object and the animation of every item with this gesture.
function GestureOptions(use, item, always)
  local g = type(Gestures) == 'table' and Gestures[use.gesture] or {}
  return { gesture = use.gesture, seconds = use.time, model = item.model or g.model or nil, animation = use.animation or g.animation or nil, consumable = use.consumable, always = always or nil }
end

-- The character plays the gesture of the game: ZexM answers once the effect is there.
-- Food and drinks always work, in full health too. "always" asks ZexM for the gesture even then; a ZexM that
-- does not know it answers "full" at once: the time passes without the gesture. Care is refused in full health.
local BODY = { dead = 'not_now', stopped = 'stopped', gone = 'not_now', timeout = 'not_now', armed = 'armed' }
function BodyState(state, what) return state == 'full' and what .. '_full' or BODY[state] or 'unavailable' end
local function body(call, what)
  return { gesture = true, act = function(src, use, item)
    local food = use.gesture == 'eat' or use.gesture == 'drink'
    local state = Ask(ZexM[call], src, use[what], GestureOptions(use, item, food))
    if state == 'full' and food then
      TriggerClientEvent('zex_inventory:using', src, item.label, use.time)
      Wait((use.time or 0) * 1000)
      return true
    end
    return state == 'ok', BodyState(state, what)
  end }
end
Effects.health = body('AddPlayerHealth', 'health')
-- Food and drinks: the gesture first, for its whole time even if the game of the player says it is over before. Then the item
-- is taken, and only then it gives the hunger and thirst of zexframework. "health" too if the item has some.
local eat = body('AddPlayerHealth', 'health')
Effects.food = { gesture = true, before = function(src, use, item)
  local seconds, start = use.time or 3, GetGameTimer()
  local ok, why = eat.act(src, { health = 0, gesture = use.gesture, time = seconds, animation = use.animation, consumable = use.consumable }, item)
  if not ok then return false, why end
  repeat
    if not ZEX.GetPlayer(src) or ZEX.IsDead(src) or ZEX.IsCuffed(src) then return false, 'stopped' end
    local left = seconds * 1000 - (GetGameTimer() - start)
    if left > 0 then Wait(math.min(250, left)) end
  until left <= 0
  return true
end, act = function(src, use)
  if (use.health or 0) > 0 then Ask(ZexM.AddPlayerHealth, src, use.health, {}) end
  for _, name in ipairs({ 'hunger', 'thirst' }) do
    if use[name] then ZEX.AddStatus(src, name, use[name]) end
  end
  return true
end }
-- off: it only comes off. With the gesture of ZexM, the hands have to be free for that too.
Effects.vest = { gesture = true, off = function(src, item) return not Vest.HasGesture() and Vest.IsThis(src, item) end, act = Vest.Use }
-- A plate goes on the vest that is worn.
Effects.armour = {
  gesture = true,
  find = function(src)
    local w = Vest.Worn(src)
    if w and w.armour < w.most then return w end
    return nil, w and 'armour_full' or 'vest_none'
  end,
  act = function(src, use, item, w)
    local points = math.min(use.armour, w.most - w.armour)
    local state = Ask(ZexM.AddPlayerArmour, src, points, GestureOptions(use, item))
    if state ~= 'ok' then return false, BodyState(state, 'armour') end
    Vest.Add(src, points)
    return true
  end,
}

-- Config.ReviveWho of zex_actions: the same rule as its "Help up". Without it, or with an older one: everyone.
-- The second answer: "Help up" is on.
local function mayRevive(src, who)
  if GetResourceState('zex_actions') ~= 'started' then return true, false end
  local ok, yes, on = pcall(function() return exports.zex_actions:CanRevive(src, who) end)
  return not ok or yes ~= false, ok and on == true
end
local waiting = {}   -- who uses the item → who is down and waits for the end of it. Only with Config.Person.Revive
Effects.revive = {
  find = function(src, use, _, before)
    local refused, on = false, {}
    local function test(p)
      if not ZEX.IsDead(p) then return false end
      local yes
      yes, on[p] = mayRevive(src, p)
      if yes then return true end
      refused = true
      return false
    end
    -- At the end, the same player as at the start if they still can.
    local who = before and Near.Distance(src, before) <= Config.ReviveDistance and test(before) and on[before] and before or Near.Player(src, Config.ReviveDistance, test)
    if who and not before and on[who] then   -- they do not get up alone meanwhile
      local ok, held = pcall(ZEX.HoldDeath, who, (use.time or 0) + 3)
      if ok and held == true then waiting[src] = who end
    end
    return who, refused and 'cannot_help' or 'nobody_down'
  end,
  act = function(_, use, _, who) return ZEX.Revive(who, nil, use.revive * 2) == true, 'nobody_down' end,
  after = function(src)
    local who = waiting[src]
    waiting[src] = nil
    if who then pcall(ZEX.HoldDeath, who, 0) end
  end,
}
