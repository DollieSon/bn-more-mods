gdebug.log_info("More Bionics: main")

---@type ModMoreBionics
local mod = game.mod_runtime[game.current_mod]
local gettext = locale.gettext

local bio_nano = BionicDataId.new("mb_bio_nano_machines")
local bio_scanner = BionicDataId.new("mb_bio_book_scanner")
local item_food_block = ItypeId.new("mb_food_block")
local item_water_block = ItypeId.new("mb_water_block")
local spell_yell = SpellTypeId.new("mb_booming_yell")
local item_thrumper_charge = ItypeId.new("mb_thrumper_charge")

-- Must match `act_cost` in bionics.json: refunded when the player cancels.
local cost_reconstructor = Energy.from_kilojoule(10)
local cost_scanner = Energy.from_kilojoule(50)
local cost_thrumper = Energy.from_kilojoule(50)
local cost_desolver = Energy.from_kilojoule(20)

-- ── Shared helpers ──────────────────────────────────────────────────────────

---Reads an integer character value, defaulting to 0.
---@param ch Character
---@param key string
---@return integer
local function get_int(ch, key) return math.tointeger(tonumber(ch:get_value(key))) or 0 end

---Stores an integer character value.
---@param ch Character
---@param key string
---@param value integer
local function set_int(ch, key, value) ch:set_value(key, tostring(value)) end

---Splits `text` on a single-character separator; empty fields are kept.
---@param text string
---@param sep string
---@return string[]
local function split(text, sep)
  local out = {}
  for field in (text .. sep):gmatch("(.-)" .. sep:gsub("%p", "%%%0")) do
    table.insert(out, field)
  end
  return out
end

---Adds percent of each base stat to the current stat bonuses; fractions round down.
---@param ch Character
---@param percent integer
local function add_stat_percent(ch, percent)
  ch:mod_str_bonus(ch:get_str_base() * percent // 100)
  ch:mod_dex_bonus(ch:get_dex_base() * percent // 100)
  ch:mod_int_bonus(ch:get_int_base() * percent // 100)
  ch:mod_per_bonus(ch:get_per_base() * percent // 100)
end

-- ── Evolving Nano Machines ──────────────────────────────────────────────────

local nano_level_key = "mb_nano_level"
local nano_progress_key = "mb_nano_progress_j"

---Power in kJ needed to go from level `n - 1` to level `n`.
---Levels 1-10 need 100 kJ x n. Every later block of 10 levels starts at its first level x 100 kJ
---x 10^block and grows by that much each level: level 11 = 11,000, 12 = 22,000, 20 = 110,000,
---21 = 210,000, 22 = 420,000.
---@param n integer
---@return integer
mod.nano_requirement_kj = function(n)
  local block = (n - 1) // 10
  local scale = 1
  for _ = 1, block do
    scale = scale * 10
  end
  local first = block * 10 + 1
  return first * 100 * scale * (n - block * 10)
end

---Adds spent power to the nano counter and levels up as many times as it covers.
---@param ch Character
---@param joules integer
local function nano_add_progress(ch, joules)
  local max_level = mod.config.nano_max_level
  local level = get_int(ch, nano_level_key)
  if level >= max_level then return end

  local progress = get_int(ch, nano_progress_key) + joules
  local gained = 0
  while level < max_level do
    local need = mod.nano_requirement_kj(level + 1) * 1000
    if progress < need then break end
    progress = progress - need
    level = level + 1
    gained = gained + 1
  end
  if level >= max_level then progress = 0 end

  set_int(ch, nano_level_key, level)
  set_int(ch, nano_progress_key, progress)
  if gained > 0 and ch:is_avatar() then
    gapi.add_msg(MsgType.good, string.format(gettext("Your nanomachines evolve!  They are now level %d."), level))
  end
end

---Counts power spent by a character with Evolving Nano Machines.
---@param params OnCharacterPowerSpentParams
mod.nano_on_power_spent = function(params)
  local ch = params.character
  if not ch:has_bionic(bio_nano) then return end
  nano_add_progress(ch, params.amount:to_joule())
end

---Applies the nano stat bonus before current stats are computed.
---@param params OnCharacterStatBonusesParams
mod.nano_on_stat_bonuses = function(params)
  local ch = params.character
  if not ch:has_bionic(bio_nano) then return end
  local percent = get_int(ch, nano_level_key) * mod.config.nano_percent_per_level
  if percent > 0 then add_stat_percent(ch, percent) end
end

---Live status text for the Evolving Nano Machines bionic menu entry.
---@param ch Character
---@return string
local function nano_info(ch)
  local max_level = mod.config.nano_max_level
  local level = get_int(ch, nano_level_key)
  local percent = level * mod.config.nano_percent_per_level
  local lines = { string.format(gettext("Level: %d / %d"), level, max_level) }
  if level < max_level then
    table.insert(
      lines,
      string.format(
        gettext("Next level: %d / %d kJ spent"),
        get_int(ch, nano_progress_key) // 1000,
        mod.nano_requirement_kj(level + 1)
      )
    )
  else
    table.insert(lines, gettext("Fully evolved."))
  end
  table.insert(
    lines,
    string.format(
      gettext("Stat bonus: +%d%% (Str +%d, Dex +%d, Int +%d, Per +%d)"),
      percent,
      ch:get_str_base() * percent // 100,
      ch:get_dex_base() * percent // 100,
      ch:get_int_base() * percent // 100,
      ch:get_per_base() * percent // 100
    )
  )
  return table.concat(lines, "\n")
end

---Gives back an activation cost when the player cancels, and takes it off the nano counter.
---@param who Character
---@param cost Energy
mod.refund_power = function(who, cost)
  who:mod_power_level(cost)
  if who:has_bionic(bio_nano) then
    set_int(who, nano_progress_key, math.max(0, get_int(who, nano_progress_key) - cost:to_joule()))
  end
end

---@alias BatchStepResult "done"|"skipped"|"cancelled"

---Runs `step` (one pick in a picker) again and again until the player presses Esc or power runs
---out. The activation cost pays for the first "done" step; each later one costs `cost` again.
---Nothing is charged for a "skipped" or "cancelled" step; with no "done" step at all, the
---activation cost is refunded.
---@param who Character
---@param cost Energy
---@param step fun(who: Character): BatchStepResult
---@param no_power_msg string shown when power runs out
local function run_batch(who, cost, step, no_power_msg)
  local done = 0
  while true do
    if done > 0 and who:get_power_level():to_joule() < cost:to_joule() then
      gapi.add_msg(MsgType.info, no_power_msg)
      break
    end
    local result = step(who)
    if result == "cancelled" then break end
    if result == "done" then
      if done > 0 then who:mod_power_level(Energy.from_joule(-cost:to_joule())) end
      done = done + 1
    end
  end

  if done == 0 then mod.refund_power(who, cost) end
end

---Returns the food or drink in a picked item: the item itself, or the drink inside a container.
---@param it Item
---@return Item?
local function comestible_in(it)
  if it:is_comestible() then return it end
  if not it:is_container() or it:is_container_empty() then return nil end
  local food = it:get_contained()
  if food == nil or not food:is_comestible() then return nil end
  return food
end

---Number of portions in a food or drink (the stack size for stackable items).
---@param food Item
---@return integer
local function portions_of(food) return food:is_stackable() and math.max(1, food.charges) or 1 end

-- ── Food Molecular Reconstructor ────────────────────────────────────────────

---Returns the food or drink to convert for a picked item (the item itself, or the drink inside a
---container), or nil when there is nothing worth converting.
---@param it Item
---@return Item?
local function reconstruct_target(it)
  local food = comestible_in(it)
  if food == nil then return nil end
  if food:is_medication() then return nil end
  if food:get_kcal() <= 0 and food:get_quench() <= 0 then return nil end
  return food
end

---Opens the picker once and converts the chosen food or drink (stack).
---@param who Character
---@return BatchStepResult
local function reconstruct_once(who)
  local picked = gapi.inv_map_splice({
    title = gettext("Reconstruct which food or drink?  (Esc to stop)"),
    failure = gettext("You have nothing to reconstruct."),
    radius = 1,
    check = function(p) return reconstruct_target(p.item) ~= nil end,
  })
  local food = picked and reconstruct_target(picked)
  if food == nil then return "cancelled" end

  local cfg = mod.config
  local portions = portions_of(food)
  local food_blocks =
    math.floor(math.max(0, food:get_kcal()) * portions * cfg.reconstructor_efficiency / cfg.food_block_kcal)
  local water_blocks =
    math.floor(math.max(0, food:get_quench()) * portions * cfg.reconstructor_efficiency / cfg.water_block_quench)
  if food_blocks == 0 and water_blocks == 0 then
    gapi.add_msg(MsgType.info, gettext("There is too little in that to reconstruct."))
    return "skipped"
  end

  local name = food:tname(portions, false, 0)
  food:detach()
  if food_blocks > 0 then who:create_item(item_food_block, food_blocks) end
  if water_blocks > 0 then who:create_item(item_water_block, water_blocks) end
  gapi.add_msg(
    MsgType.good,
    string.format(
      gettext("You reconstruct the %s into %d food blocks and %d water blocks."),
      name,
      food_blocks,
      water_blocks
    )
  )
  return "done"
end

---Converts food and drink one pick at a time until the player presses Esc or power runs out.
---@param params table
mod.food_reconstructor_activate = function(params)
  ---@type Character
  local who = params.user
  if not who:is_avatar() then
    mod.refund_power(who, cost_reconstructor)
    return
  end
  run_batch(
    who,
    cost_reconstructor,
    reconstruct_once,
    gettext("You don't have enough bionic power to reconstruct more.")
  )
end

-- ── Bacterium Desolver ──────────────────────────────────────────────────────

---Returns the rotten food or drink in a picked item, or nil when it has none.
---@param it Item
---@return Item?
local function desolve_target(it)
  local food = comestible_in(it)
  if food == nil or not food:rotten() then return nil end
  return food
end

---Opens the picker once and makes the chosen rotten food or drink (stack) fresh again.
---@param who Character
---@return BatchStepResult
local function desolve_once(who)
  local picked = gapi.inv_map_splice({
    title = gettext("Restore which spoiled food or drink?  (Esc to stop)"),
    failure = gettext("You have no spoiled food or drink."),
    radius = 1,
    check = function(p) return desolve_target(p.item) ~= nil end,
  })
  local food = picked and desolve_target(picked)
  if food == nil then return "cancelled" end

  local name = food:tname(portions_of(food), false, 0)
  food:set_relative_rot(mod.config.desolver_relative_rot)
  gapi.add_msg(MsgType.good, string.format(gettext("The bacteria in the %s dissolve away."), name))
  return "done"
end

---Restores spoiled food and drink one pick at a time until the player presses Esc or power runs out.
---@param params table
mod.desolver_activate = function(params)
  ---@type Character
  local who = params.user
  if not who:is_avatar() then
    mod.refund_power(who, cost_desolver)
    return
  end
  run_batch(who, cost_desolver, desolve_once, gettext("You don't have enough bionic power to restore more."))
end

-- ── Book Scanner ────────────────────────────────────────────────────────────

---@class BookScan
---@field skill string skill id, or "" when the book only teaches recipes
---@field target integer skill level this scan finishes at
---@field hours integer hours of progress so far
---@field learned integer recipes learned so far
---@field recipes string[] recipe ids to learn, in order
---@field name string book name, for messages

---@param i integer
---@return string
local function scan_key(i) return "mb_scan_" .. i end

---Reads scan slot `i`, or nil when it is free. Stored as "skill|target|hours|learned|r1,r2|name".
---@param ch Character
---@param i integer
---@return BookScan?
local function read_scan(ch, i)
  local raw = ch:get_value(scan_key(i))
  if raw == "" then return nil end
  local parts = split(raw, "|")
  local recipes = {}
  for _, rid in ipairs(split(parts[5] or "", ",")) do
    if rid ~= "" then table.insert(recipes, rid) end
  end
  return {
    skill = parts[1] or "",
    target = math.tointeger(tonumber(parts[2])) or 0,
    hours = math.tointeger(tonumber(parts[3])) or 0,
    learned = math.tointeger(tonumber(parts[4])) or 0,
    recipes = recipes,
    name = parts[6] or "",
  }
end

---Saves scan slot `i`; nil frees it.
---@param ch Character
---@param i integer
---@param scan BookScan?
local function write_scan(ch, i, scan)
  if scan == nil then
    ch:remove_value(scan_key(i))
    return
  end
  ch:set_value(
    scan_key(i),
    table.concat({
      scan.skill,
      tostring(scan.target),
      tostring(scan.hours),
      tostring(scan.learned),
      table.concat(scan.recipes, ","),
      scan.name,
    }, "|")
  )
end

---Returns every active scan with its slot index.
---@param ch Character
---@return { slot: integer, scan: BookScan }[]
local function active_scans(ch)
  local out = {}
  for i = 1, mod.config.scanner_max_books do
    local scan = read_scan(ch, i)
    if scan ~= nil then table.insert(out, { slot = i, scan = scan }) end
  end
  return out
end

---What scanning `it` would teach `who` now, after the scans already queued; nil if nothing.
---@param who Character
---@param it Item
---@return { skill: string, target: integer, recipes: string[] }?
local function book_plan(who, it)
  if not it:is_book() then return nil end
  local book = it:get_type():obj():slot_book()
  if book == nil then return nil end

  local queued_levels, queued_recipes = {}, {}
  for _, entry in ipairs(active_scans(who)) do
    local s = entry.scan
    if s.skill ~= "" then queued_levels[s.skill] = (queued_levels[s.skill] or 0) + 1 end
    for _, rid in ipairs(s.recipes) do
      queued_recipes[rid] = true
    end
  end

  local plan = { skill = "", target = 0, recipes = {} }
  local skill = book.skill
  if skill:str() ~= SkillId.NULL_ID():str() then
    local target = who:get_skill_level(skill) + (queued_levels[skill:str()] or 0) + 1
    if target <= book.skill_max then
      plan.skill = skill:str()
      plan.target = target
    end
  end
  for _, br in pairs(book.recipes) do
    local rid = br.recipe:recipe_id()
    if not who:knows_recipe(rid) and not queued_recipes[rid:str()] then table.insert(plan.recipes, rid:str()) end
  end

  if plan.skill == "" and #plan.recipes == 0 then return nil end
  return plan
end

---Destroys a book and queues it for gradual learning.
---@param params table
mod.book_scanner_activate = function(params)
  ---@type Character
  local who = params.user
  if not who:is_avatar() then
    mod.refund_power(who, cost_scanner)
    return
  end

  local free_slot = nil
  for i = 1, mod.config.scanner_max_books do
    if read_scan(who, i) == nil then
      free_slot = i
      break
    end
  end
  if free_slot == nil then
    gapi.add_msg(
      MsgType.info,
      string.format(gettext("Your Book Scanner is already learning from %d books."), mod.config.scanner_max_books)
    )
    mod.refund_power(who, cost_scanner)
    return
  end

  local picked = gapi.inv_map_splice({
    title = gettext("Scan which book?"),
    failure = gettext("You have no book that can teach you anything new."),
    radius = 1,
    check = function(p) return book_plan(who, p.item) ~= nil end,
  })
  local plan = picked and book_plan(who, picked)
  if plan == nil then
    mod.refund_power(who, cost_scanner)
    return
  end

  local name = picked:tname(1, false, 0):gsub("|", "/")
  picked:detach()
  write_scan(who, free_slot, {
    skill = plan.skill,
    target = plan.target,
    hours = 0,
    learned = 0,
    recipes = plan.recipes,
    name = name,
  })
  gapi.add_msg(
    MsgType.good,
    string.format(
      gettext("The %s crumbles to ash as your Book Scanner reads it.  You will absorb it over %d hours."),
      name,
      mod.config.scanner_hours
    )
  )
end

---Advances one scan by one hour: trains its skill a little and learns recipes that are due.
---@param who Character
---@param scan BookScan
---@return boolean finished
local function advance_scan(who, scan)
  local total = mod.config.scanner_hours
  scan.hours = scan.hours + 1

  if scan.skill ~= "" then
    local skill = SkillId.new(scan.skill)
    local level = who:get_skill_level(skill)
    if level < scan.target then
      if scan.hours >= total then
        who:set_skill_level(skill, scan.target)
      else
        local need = 100 * (level + 1) * (level + 1)
        who:get_skill_level_object(skill):train(math.ceil(need / total), true)
      end
    end
  end

  local due = math.min(#scan.recipes, #scan.recipes * scan.hours // total)
  while scan.learned < due do
    scan.learned = scan.learned + 1
    local rid = RecipeId.new(scan.recipes[scan.learned])
    if not who:knows_recipe(rid) then who:learn_recipe(rid) end
  end

  return scan.hours >= total
end

---Hourly: advances every queued scan while the Book Scanner is installed (removal pauses them).
---@return boolean keep_running
mod.book_scanner_hourly = function()
  local who = gapi.get_avatar()
  if not who:has_bionic(bio_scanner) then return true end

  for _, entry in ipairs(active_scans(who)) do
    local scan = entry.scan
    if advance_scan(who, scan) then
      write_scan(who, entry.slot, nil)
      gapi.add_msg(MsgType.good, string.format(gettext("You finish absorbing the %s."), scan.name))
    else
      write_scan(who, entry.slot, scan)
    end
  end
  return true
end

---Live status text for the Book Scanner bionic menu entry.
---@param ch Character
---@return string
local function scanner_info(ch)
  local scans = active_scans(ch)
  local lines = {
    string.format(gettext("Books in memory: %d / %d"), #scans, mod.config.scanner_max_books),
  }
  for _, entry in ipairs(scans) do
    local s = entry.scan
    local percent = s.hours * 100 // mod.config.scanner_hours
    local skill_text = s.skill ~= "" and string.format(" (+1 %s)", (s.skill:gsub("^%l", string.upper))) or ""
    table.insert(
      lines,
      string.format(gettext("%s%s: %d%%, %d recipes left"), s.name, skill_text, percent, #s.recipes - s.learned)
    )
  end
  return table.concat(lines, "\n")
end

-- ── Booming Larynx ──────────────────────────────────────────────────────────

---Casts the yell spell centered on the user.
---@param params table
mod.booming_larynx_activate = function(params)
  ---@type Character
  local who = params.user
  SpellSimple.new(spell_yell, true):cast(who, who:get_pos_ms())
  if who:is_avatar() then gapi.add_msg(MsgType.warning, gettext("You let out an ear-piercing yell!")) end
end

-- ── Thrumper ────────────────────────────────────────────────────────────────

-- Timer choices offered in the menu, in seconds; longer ones than the config allows are hidden.
local thrumper_presets = { 1, 5, 10, 30, 60, 120, 180, 300 }

---Formats a number of seconds as "45 seconds", "2 minutes" or "1 minute 30 seconds".
---@param seconds integer
---@return string
local function format_seconds(seconds)
  local minutes, rest = seconds // 60, seconds % 60
  local parts = {}
  if minutes > 0 then
    table.insert(parts, string.format(locale.vgettext("%d minute", "%d minutes", minutes), minutes))
  end
  if rest > 0 or minutes == 0 then
    table.insert(parts, string.format(locale.vgettext("%d second", "%d seconds", rest), rest))
  end
  return table.concat(parts, " ")
end

---Asks for the timer: a preset, or a custom number of seconds. Returns nil when cancelled.
---@return integer?
local function thrumper_pick_seconds()
  local max_seconds = mod.config.thrumper_max_seconds
  local presets = {}
  for _, s in ipairs(thrumper_presets) do
    if s <= max_seconds then table.insert(presets, s) end
  end

  local menu = UiList.new()
  menu:title(gettext("Set the thrumper's timer"))
  for i, s in ipairs(presets) do
    menu:add(i, format_seconds(s))
  end
  local custom = #presets + 1
  menu:add(custom, gettext("Custom…"))
  local choice = menu:query()
  if choice >= 1 and choice < custom then return presets[choice] end
  if choice ~= custom then return nil end

  local popup = PopupInputStr.new()
  popup:title(string.format(gettext("Seconds until it goes off (1-%d):"), max_seconds))
  local seconds = popup:query_int()
  if seconds == nil or seconds < 1 then return nil end
  return math.min(seconds, max_seconds)
end

---Plants a thrumper charge on an adjacent tile with a timer the player picks.
---The charge is a real item: the game counts its timer down (1 per turn) and runs
---`MB_THRUMPER_GO_OFF` when it reaches zero, even if the player has walked away.
---@param params table
mod.thrumper_activate = function(params)
  ---@type Character
  local who = params.user
  if not who:is_avatar() then
    mod.refund_power(who, cost_thrumper)
    return
  end

  local pos = gapi.choose_adjacent(gettext("Plant the thrumper charge where?"), false)
  if pos == nil then
    mod.refund_power(who, cost_thrumper)
    return
  end
  local here = gapi.get_map()
  if here:get_ter_at(pos):obj():get_movecost() <= 0 then
    gapi.add_msg(MsgType.info, gettext("There is no ground there to plant it in."))
    mod.refund_power(who, cost_thrumper)
    return
  end

  local seconds = thrumper_pick_seconds()
  if seconds == nil then
    mod.refund_power(who, cost_thrumper)
    return
  end

  local charge = gapi.create_item(item_thrumper_charge, -1)
  -- activate() resets the counter to the type's countdown_interval, so set the timer after it.
  charge:activate()
  charge:set_counter(seconds)
  if here:add_item(pos, charge) ~= nil then
    gapi.add_msg(MsgType.info, gettext("There is no room there for the charge."))
    mod.refund_power(who, cost_thrumper)
    return
  end
  gapi.add_msg(
    MsgType.good,
    string.format(
      gettext("You drive a thrumper charge into the ground.  It will go off in %s."),
      format_seconds(seconds)
    )
  )
end

---`countdown_action` of a thrumper charge: a loud noise at the charge's position. The game
---destroys the charge afterwards (`countdown_destroy`).
---@param params table
---@return integer
mod.thrumper_go_off = function(params)
  gapi.sound(params.pos, Sound.from_tile_range(mod.config.thrumper_range_tiles), gettext("a deep, pounding THRUMP!"))
  return 0
end

-- ── Bionic menu info ────────────────────────────────────────────────────────

---Appends live status to the bionic menu description of mod bionics.
---@param params OnCharacterDisplayBionicInfoParams
mod.on_display_bionic_info = function(params)
  local id = params.bionic_id:str()
  if id == "mb_bio_nano_machines" then
    params.results.text = nano_info(params.character)
  elseif id == "mb_bio_book_scanner" then
    params.results.text = scanner_info(params.character)
  end
end
