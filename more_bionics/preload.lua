gdebug.log_info("More Bionics: preload")

---@class ModMoreBionics
---@field config MoreBionicsConfig
---@field refund_power fun(who: Character, cost: Energy)
---@field food_reconstructor_activate fun(params: table)
---@field book_scanner_activate fun(params: table)
---@field book_scanner_hourly fun(): boolean
---@field booming_larynx_activate fun(params: table)
---@field thrumper_activate fun(params: table)
---@field thrumper_go_off fun(params: table): integer
---@field desolver_activate fun(params: table)
---@field nano_on_power_spent fun(params: OnCharacterPowerSpentParams)
---@field nano_on_stat_bonuses fun(params: OnCharacterStatBonusesParams)
---@field on_display_bionic_info fun(params: OnCharacterDisplayBionicInfoParams)
local mod = game.mod_runtime[game.current_mod]

---@class MoreBionicsConfig
---@field reconstructor_efficiency number share of calories and quench kept (0.9 = 90%)
---@field food_block_kcal integer kcal per food block (must match `calories` of mb_food_block)
---@field water_block_quench integer quench per water block (must match `quench` of mb_water_block)
---@field nano_max_level integer highest Evolving Nano Machines level
---@field nano_percent_per_level integer stat percent per nano level
---@field scanner_max_books integer books the Book Scanner can learn from at once
---@field scanner_hours integer hours one scanned book takes
---@field thrumper_range_tiles integer how far away creatures hear a thrumper charge go off, in tiles
---@field thrumper_max_seconds integer longest thrumper timer, in seconds (1 second = 1 turn)
---@field desolver_relative_rot number rot left after the Bacterium Desolver, as a share of shelf life (0 = fresh)
mod.config = {
  reconstructor_efficiency = 0.9,
  food_block_kcal = 50,
  water_block_quench = 10,
  nano_max_level = 100,
  nano_percent_per_level = 1,
  scanner_max_books = 15,
  scanner_hours = 72,
  thrumper_range_tiles = 60,
  thrumper_max_seconds = 300,
  desolver_relative_rot = 0,
}

game.bionic_functions["mb_bio_food_reconstructor"] = {
  on_activate = function(...) return mod.food_reconstructor_activate(...) end,
}
game.bionic_functions["mb_bio_book_scanner"] = {
  on_activate = function(...) return mod.book_scanner_activate(...) end,
}
game.bionic_functions["mb_bio_booming_larynx"] = {
  on_activate = function(...) return mod.booming_larynx_activate(...) end,
}
game.bionic_functions["mb_bio_thrumper"] = {
  on_activate = function(...) return mod.thrumper_activate(...) end,
}
game.bionic_functions["mb_bio_bacterium_desolver"] = {
  on_activate = function(...) return mod.desolver_activate(...) end,
}

-- `countdown_action` of mb_thrumper_charge: runs when its timer reaches zero.
game.iuse_functions["MB_THRUMPER_GO_OFF"] = function(...) return mod.thrumper_go_off(...) end

game.add_hook("on_character_power_spent", function(...) return mod.nano_on_power_spent(...) end)
game.add_hook("on_character_stat_bonuses", function(...) return mod.nano_on_stat_bonuses(...) end)
game.add_hook("on_character_display_bionic_info", function(...) return mod.on_display_bionic_info(...) end)
gapi.add_on_every_x_hook(TimeDuration.from_hours(1), function(...) return mod.book_scanner_hourly(...) end)
