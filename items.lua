-- The items of your server. One line per item: copy a line to add yours, delete a line to remove one.
--
--   weight   in grams                      label   the name of an item of yours: label = 'My item'
--   max      the most a player can carry   stack   the most per slot (1: never piled)
--   kind     the color behind its picture: 'food', 'care', 'tool', 'paper', 'leisure', 'weapon'. Without it: gray
--   model    the object of the game, on the ground or once placed
--   use      what happens when a player uses it:
--     hunger = 30        gives back hunger, out of 100 thirst = 10       gives back thirst, out of 100
--                        (the hunger and thirst of zexframework: ZEX.AddStatus; food and drinks give no health)
--     health = 15        gives health, out of 100      vest = 50        worn: this armour, out of 100. Again: taken off
--     armour = 25        repairs the vest that is worn
--     gesture = 'eat'    the animation of the game: 'eat', 'drink', 'pills', 'bandage' or 'vest'
--     consumable = '…'   the way the game itself eats or drinks it. Without it: the gesture, with "model" in the hand
--     time = 3           seconds before it works (3 for food if nothing is written)
--     uses = 5         works 5 times, then it is gone
--     needs = 'lighter'  another item they must have   tool = true      it is not used up
--     open = { soda = 6 }   becomes these items        place = true     put on the ground, can be taken back
--     vehicle = 'repair', 'patch', 'wash', 'unlock'    the closest vehicle
--     luck = 60          works 60 times out of 100     revive = 50      gets the closest player up, with this health
--     card = 'id'        shows it to people around     roll = 'dice', 'coin' or 'card'
--     cuffs = 'on', 'off' or 'cut'                     gadget = '…'     taken in hand
--     note = true        something can be written on it
--   bag      { slots, weight }: other items go inside
--
-- The first start writes the names and weights in the database (table zex_items). After that, change a
-- weight there. The "use" part is always read here.
-- The names of these items, in 24 languages: zexframework/locales, part "items".

-- For every item with this gesture: the object in the hand when the item has no model of its own, and the animation.
-- false: the ones ZexM chooses, good as they are. To play another animation of the game:
--   drink = { model = false, animation = { dict = 'name of the dictionary', clip = 'name of the clip' } },
--   clip: a name, a hash, or a list of 8 at most, played one after the other: clip = { 'intro', 'loop', 'outro' }.
-- 'pills', 'bandage' and 'vest' can have a line here too. For one item only: the same animation = { … } in its "use".
Gestures = {
  eat   = { model = false, animation = false },
  drink = { model = false, animation = false },
}

Items = {
  -- Drinks
  water            = { kind = 'food', weight = 500, max = 10, model = 'prop_am_drinkable_raine_bottle_01a', use = { thirst = 35, gesture = 'drink', consumable = 'consumable_drink_water_bottle_001', time = 3 } },
  soda             = { kind = 'food', weight = 350, max = 12, model = 'prop_am_drinkable_ecola_can_01a', use = { thirst = 25, gesture = 'drink', consumable = 'consumable_drink_soda_can_001', time = 3 } },
  lemon_soda       = { kind = 'food', weight = 350, max = 12, use = { thirst = 25, gesture = 'drink', consumable = 'consumable_drink_soda_can_001', time = 3 } },
  iced_tea         = { kind = 'food', weight = 350, max = 12, model = 'prop_am_drinkable_greentea_cup_01a', use = { thirst = 25, gesture = 'drink', time = 3 } },
  orange_juice     = { kind = 'food', weight = 400, max = 10, model = 'prop_am_drinkable_juice_cupplastic_01a', use = { hunger = 5, thirst = 30, gesture = 'drink', time = 3 } },
  coffee           = { kind = 'food', weight = 250, max = 5, model = 'prop_am_drinkable_coffee_cup_01a', use = { thirst = 15, gesture = 'drink', consumable = 'consumable_drink_coffee_low_001', time = 3 } },
  tea              = { kind = 'food', weight = 250, max = 5, model = 'prop_am_drinkable_greentea_cup_01a', use = { thirst = 20, gesture = 'drink', time = 3 } },
  milk             = { kind = 'food', weight = 1000, max = 5, model = 'prop_am_jug_milk_01a', use = { hunger = 5, thirst = 15, gesture = 'drink', time = 3, uses = 3 } },
  milkshake        = { kind = 'food', weight = 450, max = 5, model = 'prop_am_drink_milkshake_cy_01a', use = { hunger = 15, thirst = 20, gesture = 'drink', time = 4 } },
  smoothie         = { kind = 'food', weight = 400, max = 5, model = 'prop_am_drinkable_smoothie_01a', use = { hunger = 10, thirst = 25, gesture = 'drink', consumable = 'consumable_drink_smoothie_001', time = 3 } },
  coconut          = { kind = 'food', weight = 900, max = 5, model = 'prop_am_drinkable_cocktail_coconut_01a', use = { thirst = 35, gesture = 'drink', time = 4 } },
  energy_drink     = { kind = 'food', weight = 350, max = 6, model = 'prop_am_energy_junkenergy_can_01a', use = { thirst = 20, gesture = 'drink', consumable = 'consumable_drink_energy_drink_001', time = 3 } },
  beer             = { kind = 'food', weight = 450, max = 12, model = 'prop_am_drinkable_barracho_bottle_01a', use = { thirst = 10, gesture = 'drink', consumable = 'consumable_drink_beer_bottle_barracho_001', time = 4 } },
  wine             = { kind = 'food', weight = 1300, max = 3, use = { thirst = 5, gesture = 'drink', consumable = 'consumable_drink_wine_bottle_red_low_001', time = 4, uses = 6 } },
  champagne        = { kind = 'food', weight = 1500, max = 3, model = 'prop_am_champagne_bleuterd_bottle_01a', use = { thirst = 5, gesture = 'drink', consumable = 'consumable_drink_champagne_bottle_low_001', time = 4, uses = 6 } },
  whiskey          = { kind = 'food', weight = 1200, max = 3, model = 'prop_am_whiskey_johnsamuels_bottle_01a', use = { thirst = 2, gesture = 'drink', consumable = 'consumable_drink_whiskey_bottle_001', time = 3, uses = 8 } },
  vodka            = { kind = 'food', weight = 1200, max = 3, model = 'prop_am_vodka_nogo_bottle_01a', use = { thirst = 2, gesture = 'drink', time = 3, uses = 8 } },
  rum              = { kind = 'food', weight = 1200, max = 3, model = 'prop_am_rum_baracoa_bottle_01a', use = { thirst = 2, gesture = 'drink', time = 3, uses = 8 } },
  tequila          = { kind = 'food', weight = 1200, max = 3, model = 'prop_am_tequila_chingon_bottle_01a', use = { thirst = 2, gesture = 'drink', time = 3, uses = 8 } },
  cocktail         = { kind = 'food', weight = 350, max = 4, model = 'prop_am_drink_cocktail_01a', use = { thirst = 10, gesture = 'drink', time = 4 } },

  -- Food
  burger           = { kind = 'food', weight = 300, max = 8, model = 'prop_am_eat_burger_01a', use = { hunger = 35, gesture = 'eat', time = 5 } },
  chicken_burger   = { kind = 'food', weight = 300, max = 8, model = 'prop_am_eat_burger_chicken_01a', use = { hunger = 35, gesture = 'eat', time = 5 } },
  hotdog           = { kind = 'food', weight = 200, max = 8, model = 'prop_am_eat_hotdog_01a', use = { hunger = 25, gesture = 'eat', consumable = 'consumable_food_hotdog_001', time = 4 } },
  fries            = { kind = 'food', weight = 150, max = 8, model = 'prop_am_eat_papercup_fries_01a', use = { hunger = 15, gesture = 'eat', time = 4 } },
  fried_chicken    = { kind = 'food', weight = 400, max = 5, model = 'prop_am_chicken_grilled_basket_01a', use = { hunger = 40, gesture = 'eat', time = 6 } },
  pizza_slice      = { kind = 'food', weight = 120, max = 12, model = 'prop_am_eat_pizza_slice_01a', use = { hunger = 20, gesture = 'eat', time = 4 } },
  taco             = { kind = 'food', weight = 150, max = 10, model = 'prop_am_eat_taco_01a', use = { hunger = 20, gesture = 'eat', time = 4 } },
  burrito          = { kind = 'food', weight = 300, max = 8, model = 'prop_am_food_discarded_burrito_01a', use = { hunger = 35, gesture = 'eat', time = 5 } },
  empanada         = { kind = 'food', weight = 130, max = 10, model = 'prop_am_eat_empanada_01a', use = { hunger = 18, gesture = 'eat', consumable = 'consumable_food_empanada_001', time = 4 } },
  sandwich         = { kind = 'food', weight = 250, max = 8, model = 'prop_am_eat_sandwich_sub_01a', use = { hunger = 30, gesture = 'eat', consumable = 'consumable_food_sandwich_001', time = 5 } },
  cuban_sandwich   = { kind = 'food', weight = 300, max = 8, model = 'prop_am_eat_sandwich_sub_cuban_01a', use = { hunger = 35, gesture = 'eat', time = 5 } },
  noodles          = { kind = 'food', weight = 350, max = 6, model = 'prop_am_noodles_sloshpots_cup_01a', use = { hunger = 30, thirst = 5, gesture = 'eat', consumable = 'consumable_food_noodles_001', time = 5 } },
  sushi            = { kind = 'food', weight = 250, max = 6, model = 'prop_am_food_sushi_nigiri_01a', use = { hunger = 25, gesture = 'eat', time = 5 } },
  waffle           = { kind = 'food', weight = 150, max = 8, model = 'prop_am_eat_waffle_hank_01a', use = { hunger = 18, gesture = 'eat', time = 4 } },
  croissant        = { kind = 'food', weight = 80, max = 10, model = 'prop_am_eat_croissant_01a', use = { hunger = 12, gesture = 'eat', time = 3 } },
  donut            = { kind = 'food', weight = 80, max = 12, model = 'prop_am_eat_donut_01a', use = { hunger = 10, gesture = 'eat', consumable = 'consumable_food_donut_001', time = 3 } },
  cake_slice       = { kind = 'food', weight = 150, max = 6, use = { hunger = 15, gesture = 'eat', consumable = 'consumable_food_cake_001', time = 4 } },
  ice_cream        = { kind = 'food', weight = 150, max = 4, model = 'prop_am_eat_icecream_cone_01a', use = { hunger = 10, thirst = 5, gesture = 'eat', time = 4 } },
  chips            = { kind = 'food', weight = 100, max = 10, model = 'prop_am_eat_chips_quads_01a', use = { hunger = 8, gesture = 'eat', consumable = 'consumable_food_chips_quads_001', time = 4 } },
  pretzels         = { kind = 'food', weight = 100, max = 10, model = 'prop_am_snack_pretzels_topknots_01a', use = { hunger = 8, gesture = 'eat', time = 4 } },
  nuts             = { kind = 'food', weight = 100, max = 10, model = 'prop_am_snacks_nuts_knickerbocker_01a', use = { hunger = 8, gesture = 'eat', time = 3 } },
  candy_bar        = { kind = 'food', weight = 60, max = 12, model = 'prop_am_eat_candybox_02a', use = { hunger = 8, gesture = 'eat', consumable = 'consumable_food_candy_bar_001', time = 3 } },
  protein_bar      = { kind = 'food', weight = 60, max = 12, model = 'prop_am_eat_proteinbar_egoch_01a', use = { hunger = 15, gesture = 'eat', consumable = 'consumable_food_energy_bar_001', time = 3 } },
  bubble_gum       = { kind = 'food', weight = 30, max = 5, model = 'prop_am_snack_candy_bubblebumgum_01a', use = { hunger = 1, gesture = 'eat', time = 3, uses = 10 } },
  apple            = { kind = 'food', weight = 150, max = 10, model = 'prop_am_eat_apple_01a', use = { hunger = 12, thirst = 5, gesture = 'eat', consumable = 'consumable_food_fruit_apple_001', time = 3 } },
  banana           = { kind = 'food', weight = 130, max = 10, model = 'prop_am_banana_01a', use = { hunger = 12, gesture = 'eat', time = 3 } },
  orange           = { kind = 'food', weight = 160, max = 10, model = 'prop_am_orange_01a', use = { hunger = 10, thirst = 8, gesture = 'eat', time = 3 } },

  -- Packs: using them gives what is inside
  water_pack       = { kind = 'food', weight = 3000, max = 2, stack = 1, model = 'prop_am_water_raine_pack_01a', use = { open = { water = 6 }, time = 2 } },
  soda_pack        = { kind = 'food', weight = 2100, max = 2, stack = 1, model = 'prop_am_soda_ecola_pack_01a', use = { open = { soda = 6 }, time = 2 } },
  beer_pack        = { kind = 'food', weight = 2700, max = 2, stack = 1, model = 'prop_am_beer_barracho_pack_01a', use = { open = { beer = 6 }, time = 2 } },
  pizza_box        = { kind = 'food', weight = 720, max = 3, stack = 1, model = 'prop_am_pizza_box_barrenland_01a', use = { open = { pizza_slice = 6 }, time = 2 } },
  donut_box        = { kind = 'food', weight = 480, max = 3, stack = 1, model = 'prop_am_food_box_donut_rb_01a', use = { open = { donut = 6 }, time = 2 } },

  -- Care and protection
  bandage          = { kind = 'care', weight = 50, max = 10, model = 'prop_am_ped_trauma_kit_bandage_01a', use = { health = 25, gesture = 'bandage', time = 5 } },
  painkillers      = { kind = 'care', weight = 60, max = 3, model = 'prop_am_com_pills_bottle_02a', use = { health = 15, gesture = 'pills', time = 2, uses = 5 } },
  first_aid_kit    = { kind = 'care', weight = 1200, max = 2, model = 'prop_am_com_bag_firstaid_01a', use = { health = 100, gesture = 'bandage', time = 10 } },
  trauma_kit       = { kind = 'care', weight = 3000, max = 1, model = 'prop_am_com_bag_traumakit_01a', use = { health = 100, gesture = 'bandage', time = 8, uses = 5 } },
  adrenaline       = { kind = 'care', weight = 80, max = 3, model = 'prop_am_syringe_01a', use = { revive = 30, time = 6 } },
  defibrillator    = { kind = 'care', weight = 2500, max = 1, stack = 1, model = 'prop_am_defibrillator_01a', use = { revive = 60, time = 8, tool = true } },
  armor_plate      = { kind = 'care', weight = 1200, max = 4, use = { armour = 25, gesture = 'vest', time = 4 } },
  light_armor      = { kind = 'care', weight = 2500, max = 1, model = 'prop_am_pu_player_armour_02a', use = { vest = 50, gesture = 'vest', time = 5 } },
  body_armor       = { kind = 'care', weight = 5000, max = 1, model = 'prop_am_pu_player_armour_01a', use = { vest = 100, gesture = 'vest', time = 7 } },

  -- Taken in hand: using them again puts them away
  flashlight       = { kind = 'tool', weight = 300, max = 1, stack = 1, use = { gadget = 'weaponspec_tool_flashlight_default' } },
  binoculars       = { kind = 'tool', weight = 800, max = 1, stack = 1, use = { gadget = 'weaponspec_tool_binoculars_default' } },
  camera           = { kind = 'tool', weight = 600, max = 1, stack = 1, model = 'prop_am_camera_digital_01a', use = { gadget = 'weaponspec_tool_camera_default' } },
  metal_detector   = { kind = 'tool', weight = 1500, max = 1, stack = 1, use = { gadget = 'weaponspec_tool_detector_default' } },
  fishing_rod      = { kind = 'tool', weight = 900, max = 1, stack = 1, use = { gadget = 'weaponspec_sports_fishingrod_default' } },
  fuel_can         = { kind = 'tool', weight = 4000, max = 1, stack = 1, model = 'prop_am_jerrycan_01a', use = { gadget = 'weaponspec_tool_fuelcan_default' } },
  parachute        = { kind = 'tool', weight = 8000, max = 1, stack = 1, model = 'prop_am_pu_player_bag_parachute_01a', use = { gadget = 'tool_parachute_backpack' } },

  -- Vehicles
  repair_kit       = { kind = 'tool', weight = 4000, max = 2, model = 'prop_am_tool_socket_set_01a', use = { vehicle = 'repair', time = 12 } },
  toolbox          = { kind = 'tool', weight = 8000, max = 1, stack = 1, model = 'prop_am_toolbox_03a', use = { vehicle = 'repair', time = 8, uses = 10 } },
  wash_kit         = { kind = 'tool', weight = 800, max = 3, model = 'prop_am_cleaner_sponge_01a', use = { vehicle = 'wash', time = 8, uses = 5 } },
  lockpick         = { kind = 'tool', weight = 50, max = 5, use = { vehicle = 'unlock', time = 8, luck = 60 } },
  car_key          = { kind = 'tool', weight = 30, stack = 1, model = 'prop_am_keys_car_01a', use = { vehicle = 'key', tool = true } },

  -- Bags: other items go inside
  wallet           = { kind = 'tool', weight = 100, max = 1, model = 'prop_am_wallet_mens_01a', bag = { 8, 500 } },
  envelope         = { kind = 'tool', weight = 20, max = 5, model = 'prop_am_envelope_01a', bag = { 3, 300 } },
  key_ring         = { kind = 'tool', weight = 40, max = 1, bag = { 15, 600 } },
  paper_bag        = { kind = 'tool', weight = 50, max = 3, bag = { 8, 4000 } },
  lunch_box        = { kind = 'tool', weight = 400, max = 1, bag = { 6, 3000 } },
  cooler           = { kind = 'tool', weight = 2500, max = 1, model = 'prop_am_ice_cooler_01a', bag = { 12, 12000 } },
  briefcase        = { kind = 'tool', weight = 1500, max = 1, model = 'prop_am_bag_briefcase_01a', bag = { 10, 8000 } },
  backpack         = { kind = 'tool', weight = 900, max = 1, model = 'prop_am_backpack_01a', bag = { 15, 12000 } },
  duffel_bag       = { kind = 'tool', weight = 1200, max = 1, model = 'prop_am_bag_player_duffle_gym_02a', bag = { 20, 20000 } },
  weapon_case      = { kind = 'tool', weight = 3000, max = 1, model = 'prop_am_guncase_01a', bag = { 6, 20000 } },
  ammo_box         = { kind = 'tool', weight = 1500, max = 1, model = 'prop_am_ammo_box_01a', bag = { 12, 10000 } },

  -- Papers
  id_card          = { kind = 'paper', weight = 10, max = 1, stack = 1, model = 'prop_am_ped_id_driver_01a', use = { card = 'id', tool = true } },
  driver_license   = { kind = 'paper', weight = 10, max = 1, stack = 1, model = 'prop_am_ped_id_driver_01a', use = { card = 'driver', tool = true } },
  weapon_license   = { kind = 'paper', weight = 10, max = 1, stack = 1, use = { card = 'weapon', tool = true } },
  passport         = { kind = 'paper', weight = 50, max = 1, stack = 1, model = 'prop_am_passport_01a', use = { card = 'passport', tool = true } },
  police_badge     = { kind = 'paper', weight = 80, max = 1, stack = 1, use = { card = 'badge', tool = true } },
  press_card       = { kind = 'paper', weight = 10, max = 1, stack = 1, use = { card = 'press', tool = true } },
  notebook         = { kind = 'paper', weight = 150, max = 3, stack = 1, model = 'prop_am_notebook_01a', use = { note = true, tool = true } },
  paper_note       = { kind = 'paper', weight = 5, max = 20, stack = 1, model = 'prop_am_cs_note_01a', use = { note = true, tool = true } },

  -- Arrests
  handcuffs        = { kind = 'tool', weight = 300, max = 2, model = 'prop_am_ped_handcuffs_01a', use = { cuffs = 'on', time = 2 } },
  zip_ties         = { kind = 'tool', weight = 20, max = 5, use = { cuffs = 'on', time = 3 } },
  handcuff_key     = { kind = 'tool', weight = 10, max = 1, model = 'prop_am_ped_handcuffs_key_01a', use = { cuffs = 'off', time = 2, tool = true } },
  bolt_cutters     = { kind = 'tool', weight = 3000, max = 1, use = { cuffs = 'cut', time = 6, uses = 5 } },

  -- Placed on the ground, for everyone
  road_cone        = { kind = 'leisure', weight = 1500, max = 5, model = 'prop_am_roadcone_01a', use = { place = true } },
  road_barrier     = { kind = 'leisure', weight = 6000, max = 2, model = 'prop_am_barrier_plastic_01a', use = { place = true, time = 2 } },
  wet_floor_sign   = { kind = 'leisure', weight = 1000, max = 2, model = 'prop_am_sign_wetfloor_01a', use = { place = true } },
  camping_chair    = { kind = 'leisure', weight = 2500, max = 2, model = 'prop_am_chair_camping_01a', use = { place = true } },
  folding_table    = { kind = 'leisure', weight = 6000, max = 1, model = 'prop_am_table_plastic_folding_01a', use = { place = true, time = 2 } },
  tent             = { kind = 'leisure', weight = 7000, max = 1, model = 'prop_am_camping_tent_s_01a', use = { place = true, time = 5 } },
  fire_pit         = { kind = 'leisure', weight = 8000, max = 1, model = 'prop_am_firepit_01a', use = { place = true, time = 3 } },
  barbecue         = { kind = 'leisure', weight = 10000, max = 1, model = 'prop_am_bbq_01a', use = { place = true, time = 3 } },
  lantern          = { kind = 'leisure', weight = 900, max = 2, model = 'prop_am_lantern_01a', use = { place = true } },
  beach_towel      = { kind = 'leisure', weight = 500, max = 2, model = 'prop_am_towel_beach_01a', use = { place = true } },
  beach_ball       = { kind = 'leisure', weight = 300, max = 1, model = 'prop_am_beachball_01a', use = { place = true } },
  speaker          = { kind = 'leisure', weight = 1500, max = 1, model = 'prop_am_speaker_portable_01a', use = { place = true } },

  -- Games
  dice             = { kind = 'leisure', weight = 10, max = 5, model = 'prop_am_ped_dice_01a', use = { roll = 'dice', tool = true } },
  lucky_coin       = { kind = 'leisure', weight = 10, max = 1, model = 'prop_am_25cent_01a', use = { roll = 'coin', tool = true } },
  playing_cards    = { kind = 'leisure', weight = 100, max = 1, model = 'prop_am_playing_cards_01a', use = { roll = 'card', tool = true } },

  -- Devices. The phone opens zex_phone (server.cfg). Another phone, or the others: ZEX.RegisterUsableItem('phone', …) in your script
  phone            = { kind = 'tool', weight = 200, max = 1, stack = 1, model = 'prop_am_smartphone_01a' },
  radio            = { kind = 'tool', weight = 400, max = 1, stack = 1, model = 'prop_am_walkie_talkie_01a' },
  tablet           = { kind = 'tool', weight = 600, max = 1, stack = 1, model = 'prop_am_tablet_01a' },
  laptop           = { kind = 'tool', weight = 2000, max = 1, stack = 1, model = 'prop_am_laptop_01a' },
}
