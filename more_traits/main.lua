gdebug.log_info("More Traits: main")

---@type ModMoreTraits
local mod = game.mod_runtime[game.current_mod]
local gettext = locale.gettext

local trait_absorbent = MutationBranchId.new("mt_absorbent_eater")
local trait_hate = MutationBranchId.new("mt_hate_fueled")

--- Character value that counts kinds of food eaten (read by the trait's HEALTH_POINTS enchantment).
local absorbed_key = "mt_absorbed_foods"
--- Prefix of the per-food character value; the engine shows "(tasted)" when it is set.
local tasted_prefix = "tasted_food:"

---Reads an integer character value, defaulting to 0.
---@param ch Character
---@param key string
---@return integer
local function get_int(ch, key) return math.tointeger(tonumber(ch:get_value(key))) or 0 end

---Absorbent Eater: the first time a character eats each kind of food, count it and raise max HP.
---@param params OnCharacterConsumeParams
mod.on_consume = function(params)
  local ch = params.char
  local food = params.item
  if not ch:has_trait(trait_absorbent) then return end
  if food:is_medication() then return end

  local key = tasted_prefix .. food:get_type():str()
  if ch:get_value(key) ~= "" then return end
  -- Read the name before marking it tasted, so the message has no "(tasted)" tag.
  local name = food:tname(1, false, 0)
  ch:set_value(key, "1")

  local count = get_int(ch, absorbed_key) + 1
  ch:set_value(absorbed_key, tostring(count))
  -- Recalculates enchantments and max HP from the new count.
  ch:reset()
  if ch:is_avatar() then
    gapi.add_msg(
      MsgType.good,
      string.format(gettext("Your body absorbs something new from the %s.  (%d kinds of food)"), name, count)
    )
  end
end

---Hate Fueled: +5% of each base stat per visible hostile within 3 tiles, up to 10 hostiles.
---Runs before current stats are computed, so the bonus also counts for strength-derived values.
---@param params OnCharacterStatBonusesParams
mod.on_stat_bonuses = function(params)
  local ch = params.character
  if not ch:has_trait(trait_hate) then return end

  local cfg = mod.config
  local hostiles = math.min(#ch:get_hostile_creatures(cfg.hate_range), cfg.hate_max_hostiles)
  if hostiles == 0 then return end

  local percent = hostiles * cfg.hate_percent_per_hostile
  ch:mod_str_bonus(ch:get_str_base() * percent // 100)
  ch:mod_dex_bonus(ch:get_dex_base() * percent // 100)
  ch:mod_int_bonus(ch:get_int_base() * percent // 100)
  ch:mod_per_bonus(ch:get_per_base() * percent // 100)
end
