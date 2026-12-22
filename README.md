# bn-more-mods

Two mods for [Cataclysm: Bright Nights](https://github.com/cataclysmbn/Cataclysm-BN):

| Mod          | Folder          | What it adds                                                                                                                                                                                              |
| ------------ | --------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| More Bionics | `more_bionics/` | 10 bionics: Thrusted Elbows, Triple Jointed Wrist, Food Molecular Reconstructor, Evolving Nano Machines, Skeletal Power Storage, X-ray Optics, Book Scanner, Booming Larynx, Thrumper, Bacterium Desolver |
| More Traits  | `more_traits/`  | 5 traits: Absorbent Eater, Hate Fueled, Second Stomach, Over-Adaptive, Perceptive Eyes                                                                                                                    |

See [`docs/DESIGN.md`](docs/DESIGN.md) for what every bionic and trait does.

## Requirements

Some features need engine support that stock Bright Nights does not have yet. Build the game from
the `main` branch of [DollieSon/Cataclysm-BN](https://github.com/DollieSon/Cataclysm-BN). It adds:

- enchantment values `SMASH_STRENGTH`, `THROW_RANGE`, `THROW_DAMAGE`, `WATER_CAPACITY`,
  `ENCUMBRANCE_WORN`, `CONTAINER_VIEW_RANGE`
- Lua hooks `on_character_stat_bonuses`, `on_character_power_spent`,
  `on_character_display_bionic_info`
- Lua bindings `Item:detach()` and `Item:get_contained()`
- Lua bindings `gapi.sound()` and `Sound.from_tile_range()`, and the item rot bindings
  `Item:rotten()`, `Item:set_relative_rot()` and related
- the `SHOW_TASTED_FOOD` mutation flag
- a fix for `character_value` `var_value`

## Install

Put (or link) this folder inside the game's `mods/` folder, for example:

```bat
mklink /J "C:\path\to\Cataclysm-BN\mods\bn-more-mods" "C:\path\to\bn-more-mods"
```

Then enable **More Bionics** and/or **More Traits** when you create a world.

## Tuning

Balance numbers are at the top of each mod's `preload.lua` (`mod.config`).
