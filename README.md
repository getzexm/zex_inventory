# zex_inventory

The inventory of ZEX: the window, 218 items that work, weapons, ammo, bags, trunks and gloveboxes. It needs `zexframework`.

A resource for [ZexM](https://getzexm.com) servers. Version `0.6.1`, the one that comes with ZexM 0.4.6. It is public and you can modify it: see [the license](#license). What changed: [CHANGELOG](CHANGELOG.md).

> [!WARNING]
> The ZEX resources are still in beta. Names and settings can change between two versions.

| | |
|---|---|
| Needs | a ZexM server, [`zexframework`](https://github.com/getsixm/zex) 0.9 or newer, [`zex_sql`](https://github.com/getsixm/zex) |
| Works better with | [`zex_target`](https://github.com/getsixm/zex_target), [`zex_interact`](https://github.com/getsixm/zex_interact) |
| Documentation | [getzexm.com/docs/zex/inventory](https://getzexm.com/docs/zex/inventory/) |

## Install

A server created with the ZexM launcher already has this resource. To add it to another server, or to take this version:

1. Stop the server. If it already has a folder `zex_inventory`, keep a copy: your changes would be lost.
2. Put this repository in the `resources` folder of the server. The folder must be named exactly `zex_inventory`: in the ZIP of GitHub, it is `zex_inventory-main`, rename it.
3. In `server.cfg`, after `ensure zex_sql` and `ensure zexframework`:

```cfg
ensure zex_inventory
```

4. Start the server.

## How it works

| | |
|---|---|
| **TAB** | opens and closes the window. In a vehicle: a short press |
| **1 to 5** | uses the item of the first five slots. A weapon: the same key puts it away. A vest: the same key takes it off, with a gesture that needs both hands |
| **Alt** on a vehicle, from behind (`zex_target`) | opens its trunk. Only without `zex_target`: **F** |
| In the front seats, **TAB** | shows the glovebox |

An item on the ground, placed or dropped: aim at it with `zex_target` (Alt) to take it. Without `zex_target`, or with `Config.Resources.Target = ''` in zexframework: the prompt of `zex_interact`, **E** to take it. A bag keeps what is inside and can be searched where it is (aim at it, or **G**), one player at a time; it closes when they walk away. Each game draws the ones closer than 60 m, 40 at most. How many there can be, and how long they stay: `Config.GroundMax`, `GroundMaxPlayer` and `GroundMinutes` of zexframework. Thrown away, it lands on the ground in front of the player, even from the air. A weapon that the game itself lets fall (thrown, knocked down, dead) goes to the ground too, and everyone sees it where it stopped.

The weapons the game itself lays down, those of the passers-by and of the map, are taken the same way. It is off by default: `set 6m_ramasser_jeu 1` in `config.cfg` turns it on, at any time. The server decides: one player gets it, it leaves the ground for everyone, and it comes without rounds. A weapon that a player near there just had is refused, so none is there twice. `Config.LootHour`: how many a player can take in an hour, 20 as delivered. The models are in `loot_models.lua`. Some models serve several weapons: the simplest one is given.

In the window: drag, right click for the options, Shift + click to send across.

Around the character, what they wear: a click takes a piece off, another click puts it back. `Config.Undress = false` in `zex_character` hides it.

- **The keys and the distances**: `config.lua`.
- **Your items**: `items.lua`, `weapons.lua`. A weapon on the ground shows its own model; `WeaponModels = false` in `weapons.lua` puts a bag instead, for all of them. The sizes and weights of the player, trunks and gloveboxes: `Config` of zexframework.
- **Your pictures**: `page/images/<name of the item>.png`, square, 256 x 256. To put yours, replace the file and keep its name, then restart the resource. A new item of `items.lua` needs its own file. Without its picture, an item is shown with a plain drawing. The color behind it: `kind` in `items.lua` (food, care, tool, paper, leisure, weapon).
- **The look**: titles, letters and slot colors are in `style/matiere.css` of zexframework, shared with `zex_character`. `page/matiere.css` is the same file, only used without zexframework.
- **The language and your words**: `Config.Language` and `Config.Texts` of zexframework. The names of the items too.

**Food and drinks** give back hunger and thirst, out of 100: `use = { hunger = 30, thirst = 10, gesture = 'eat', time = 4 }` in `items.lua`. They work through `ZEX.AddStatus` of zexframework, and give no health; add `health = 5` to an item if you want some. Care (bandages, kits) gives health.

**Vehicles**: repair kits, the wash kit and the lockpick work on the closest vehicle, 4.5 m at most, parked cars of the game included: the game of the player shares it first (`ZexM.NetworkRegisterVehicle`), then the server finds it and checks the distance itself. With an older ZexM, only the vehicles the server already knows. A key only works on its own vehicle, 15 m at most. If no vehicle is found, the item stays.

A weapon keeps its number (`data.serial`) and the rounds of its clip (`data.clip`). The other rounds are items: reloading and shooting take them. If a game shows more rounds than the player has, the server console says so, and nothing is created. Only the weapon in hand exists in the game.

## Yours instead

- **Only the window**: remove this resource, ZEX keeps the items. Your window reads `ZEX.GetInventory()` and follows `zex:onSlots`.
- **The items too**: `Config.Resources.Inventory` of zexframework, with the exports it asks for. Remove this resource: it only works with the items of ZEX.

Both are in the README of zexframework, "Another inventory". What leaves with this resource: the 218 items of `items.lua`, the weapons as items, the trunks, the vests and the vehicle keys.

## For your resources

| Client | |
|---|---|
| `exports.zex_inventory:Open()`, `Close()`, `IsOpen()` | the window |
| `exports.zex_inventory:DropFromHand(slot, count)` | drops an item; the weapon in hand really falls from it. `true`, or `false` and why |
| `exports.zex_inventory:GetVestPlace()` | the place of the clothes used by the vest that is worn, or `nil` |
| `exports.zex_inventory:IsVestBusy()` | `true` while a vest is being put on or taken off |
| `exports.zex_inventory:IsVestBusy()` | `true` while a vest is being put on or taken off: wait before another gesture |
| `exports.zex_inventory:ShowFallen(name, object)` | an object your script just let fall, while its item reaches the ground (`name`: the item). It is shown by the inventory then; without an item after 6 seconds, it is deleted |
| `AddEventHandler('zex_inventory:onOpen', function(open) end)` | the window opens (`true`) or closes. `zex:onInventoryOpen` says the same for any inventory: prefer it |

A stash opened with `player.openStash(name, coords)` opens the window by itself.

| Server | |
|---|---|
| `exports.zex_inventory:GiveVehicleKey(id, network id)` | the key of a vehicle |
| `exports.zex_inventory:IsCuffed(id)`, `SetCuffed(id, yes)` | handcuffs, kept for older scripts: they call `ZEX.IsCuffed` and `ZEX.SetCuffed` of zexframework |

```lua
-- client: closes the window, then drops one item of slot 1
if exports.zex_inventory:IsOpen() then exports.zex_inventory:Close() end
local ok, why = exports.zex_inventory:DropFromHand(1, 1)
-- server
exports.zex_inventory:GiveVehicleKey(source, NetworkGetNetworkIdFromEntity(vehicle))
```

To give, take or count items, use the player of zexframework (`player.addItem`, `removeItem`, `getItemCount`: its README). What the bins give by luck, and its exports: README of `zex_actions`, "What a search finds" and "For your resources".

## Report a problem

Open an issue with the version of ZexM, what you did and what the console says. Issues are public: never paste your `server.cfg`, a password, an IP address or the license of a player.

## License

Public and modifiable: you may use this resource and change it for your own servers. You may not redistribute or sell it, even modified. The files that your server sends to the players who join it do not count as redistribution. The whole text: [LICENSE](LICENSE). The fonts have their own license, next to them.

The framework, `zexframework` and `zex_sql`, is under another license, MIT: [github.com/getsixm/zex](https://github.com/getsixm/zex).

ZexM is not affiliated with Rockstar Games or Take-Two Interactive.
