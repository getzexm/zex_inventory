-- The keys and the distances of the inventory. Restart the server after a change.
-- The items: items.lua. The weapons: weapons.lua. The weights and the number of slots: config.lua of zexframework.
Config = {}

-- The first keys: each player can change theirs in the settings of the game.
Config.OpenKey = 'TAB'                          -- opens and closes the window
Config.QuickKeys = { '1', '2', '3', '4', '5' }  -- use the first five slots, in this order. Fewer: the next ones have no key

-- How far, in metres
Config.CuffDistance = 2.0      -- the player who is handcuffed or freed with an item
Config.ReviveDistance = 3.0    -- the player who is helped up with an item
Config.VehicleDistance = 4.5   -- the vehicle that is repaired, washed or opened with an item
Config.KeyDistance = 15.0      -- the vehicle locked or unlocked with its key
Config.CardDistance = 3.0      -- who sees a card that is shown
Config.DiceDistance = 8.0      -- who sees the dice, the coin or the card that is drawn

-- What is on the ground
Config.GroundSeen = 60.0       -- in metres: farther, nothing is drawn
Config.GroundMost = 40         -- objects drawn at the same time, the closest first
Config.GroundReach = 2.0       -- in metres, to take it
Config.LootHour = 20          -- the weapons the game lays down itself (set 6m_ramasser_jeu 1: on): how many one player can take in an hour
