gdebug.log_info("More Traits: preload")

---@class ModMoreTraits
---@field config MoreTraitsConfig
---@field on_consume fun(params: OnCharacterConsumeParams)
---@field on_stat_bonuses fun(params: OnCharacterStatBonusesParams)
local mod = game.mod_runtime[game.current_mod]

---@class MoreTraitsConfig
---@field hate_range integer tiles around the character that count for Hate Fueled
---@field hate_percent_per_hostile integer stat percent gained per hostile
---@field hate_max_hostiles integer hostiles past this count give nothing more
mod.config = {
  hate_range = 3,
  hate_percent_per_hostile = 5,
  hate_max_hostiles = 10,
}

game.add_hook("on_character_consume", function(...) return mod.on_consume(...) end)
game.add_hook("on_character_stat_bonuses", function(...) return mod.on_stat_bonuses(...) end)
