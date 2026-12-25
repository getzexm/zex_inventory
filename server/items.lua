-- The items are given to ZEX, which stores and carries them, and knows their names in every language.
CreateThread(function()
  local n = 0
  for name, d in pairs(Items) do
    n = n + (ZEX.RegisterItem(name, { label = d.label, weight = d.weight, max = d.max, stack = d.stack, model = d.model,
      bag = d.bag and { slots = d.bag[1], weight = d.bag[2] } or nil, gameName = d.use and d.use.gadget }) and 1 or 0)
  end
  for name, d in pairs(Weapons) do
    n = n + (ZEX.RegisterItem(name, { label = d.label, weight = d.weight, stack = d.stack and 0 or 1, model = WeaponModels ~= false and d.model or nil, gameName = d.spec }) and 1 or 0)
  end
  for name, d in pairs(Ammo) do n = n + (ZEX.RegisterItem(name, { label = d.label, weight = d.weight }) and 1 or 0) end
  print(('zex_inventory: %d items'):format(n))
end)
