-- The weapons the game itself lays on the ground, known by their model: the same list for the server and for the game of the player.
-- Their models are the ones of weapons.lua. The game has more: these are not told apart, so the plainest one is given.
local MORE = {
  w_me_baseballbat_01 = 'weapon_bat', w_me_baseballbat_02 = 'weapon_bat',
  w_lr_hauners_01 = 'weapon_launcher_rocket', w_lr_hauners_02 = 'weapon_launcher_rocket',
}
for i = 1, 7 do MORE[('w_me_knife_%02d'):format(i)] = 'weapon_knife' end

LootModels = {}   -- model → the names of its weapons, the plainest first
for name, w in pairs(Weapons) do
  if w.model then
    LootModels[w.model] = LootModels[w.model] or {}
    table.insert(LootModels[w.model], name)
  end
end
for _, l in pairs(LootModels) do table.sort(l, function(a, b) return #a == #b and a < b or #a < #b end) end
for model, name in pairs(MORE) do if Weapons[name] and not LootModels[model] then LootModels[model] = { name } end end

-- Off by default: set 6m_ramasser_jeu 1 in config.cfg turns it on, 0 off, at any time.
function LootIsOn() return GetConvarInt('6m_ramasser_jeu', 0) == 1 end
