# Design

What each bionic and trait does in game. Balance numbers live in `mod.config` at the top of each
mod's `preload.lua` and in the JSON files.

## More Bionics

All bionics are CBM items in the normal bionic loot groups (`bionics`, plus `bionics_common`,
`bionics_mil` or `bionics_sci` where they fit). Install them like any other CBM. All of them can
also be picked at character creation (`"starting_bionic": true`, cost in `points`).

| Bionic                       | Type      | Power          | Effect                                                                                 |
| ---------------------------- | --------- | -------------- | -------------------------------------------------------------------------------------- |
| Thrusted Elbows              | toggled   | 10 J per turn  | +8 bash damage on melee attacks; smash strength ×1.5 against terrain and furniture     |
| Triple Jointed Wrist         | toggled   | 5 J per turn   | thrown items fly 50% farther and deal 20% more damage                                  |
| Food Molecular Reconstructor | activated | 10 kJ per use  | converts one food or drink (stack) into food and water blocks                          |
| Evolving Nano Machines       | passive   | none           | levels up from spent bionic power; +1% to all base stats per level                     |
| Skeletal Power Storage       | passive   | none           | +780 kJ power capacity                                                                 |
| X-ray Optics                 | passive   | none           | see into and pick up from furniture containers up to 3 tiles away                      |
| Book Scanner                 | activated | 50 kJ per scan | burns a book and teaches it over 3 days                                                |
| Booming Larynx               | activated | 100 kJ per use | 15 bash damage and a 2-turn stun to hostiles within 4 tiles; noise carries 12 tiles    |
| Thrumper                     | activated | 50 kJ per use  | plants a sonic charge that goes off after 1 s – 5 min; creatures hear it 60 tiles away |
| Bacterium Desolver           | activated | 20 kJ per item | makes one rotten food or drink (stack) fresh again                                     |

### Food Molecular Reconstructor

- Pick any food or drink in your inventory or on an adjacent tile. A drink in a container is
  converted and the container is kept.
- After each conversion the picker opens again, so you can convert several items in one go. Press
  Esc to stop. Each conversion costs 10 kJ (the first is the activation cost); it stops when you run
  out of power.
- Food blocks = round down(calories × 0.9 ÷ 50); water blocks = round down(quench × 0.9 ÷ 10),
  over the whole stack.
- Rotten and poisonous food is accepted. Medicine is not.
- Food blocks give 50 kcal and water blocks give 10 quench. Neither spoils.
- Picking something too small to make one block costs nothing. Cancelling before the first
  conversion refunds the activation cost.

### Evolving Nano Machines

- Counts every joule of bionic power the character spends: activation costs, toggled drains, and
  power used by tools. Recharging does not lower the count. Refunded activations are taken back
  off.
- Requirement for level n, in kJ: levels 1–10 need 100 × n. Each later block of 10 starts at
  (first level of the block) × 100 × 10^block and adds that much per level:

  | Level        | kJ                        |
  | ------------ | ------------------------- |
  | 1 / 2 / 10   | 100 / 200 / 1,000         |
  | 11 / 12 / 20 | 11,000 / 22,000 / 110,000 |
  | 21 / 22      | 210,000 / 420,000         |

- Level cap 50. Each level adds 1% of each base stat. Fractions add up until they make a whole
  point (base 8 needs level 13 for +1).
- The bionic menu description shows the level, progress toward the next level, and the current
  stat bonus.
- Removing the bionic removes the bonus but keeps the level for a reinstall.

### X-ray Optics

- Furniture containers (dressers, lockers, crates…) show their contents in look-around and on the
  map from up to 3 tiles away, if you can see the tile. Sealed containers stay hidden.
- With a far container in reach, the pickup key (`g`) opens a cursor: pick any adjacent tile or a
  container within 3 tiles.
- The Advanced Inventory Manager still works only on adjacent tiles.

### Book Scanner

- Pick a book in your inventory or on an adjacent tile. It is destroyed.
- It is accepted when it can still teach something: your skill level (plus books of that skill
  already queued) is below the book's maximum, or it holds a recipe you do not know.
- Up to 5 books learn in parallel. Each takes 72 hours:
  - The skill's progress bar fills a little every hour; after 72 hours you are at least one level
    higher than when you scanned it.
  - Its recipes are memorized one by one, spread evenly over the 72 hours, whatever their skill
    requirement.
- The bionic menu description lists the queue with progress.
- Removing the bionic pauses the queue; reinstalling resumes it.

### Booming Larynx

- Hits every hostile creature within 4 tiles; you and friendly creatures are not hurt.
- Cast through the spell system (`mb_booming_yell` in `spells.json`).

### Thrumper

- Pick an adjacent tile (or your own) with ground to plant in; walls and other impassable terrain
  are refused. Then pick a timer: 1, 5, 10 or 30 seconds, 1, 2, 3 or 5 minutes, or a custom number
  of seconds (1–300). One second is one turn.
- A `thrumper charge` item is left on the tile. The game runs its timer like a grenade's, so it
  goes off even if you walk away. If you leave the area, it goes off when you come back.
- When the timer runs out, it makes a loud noise ("a deep, pounding THRUMP!") at the charge's
  position that creatures hear up to 60 tiles away in the open, then the charge is destroyed.
  Walls and terrain muffle it as they do any other sound. It does no damage.
- The charge can be picked up while its timer runs; it then goes off where you are.
- Cancelling the tile or timer menu refunds the activation cost.
- Range and longest timer are `thrumper_range_tiles` and `thrumper_max_seconds` in `mod.config`.

### Bacterium Desolver

- Pick a rotten food or drink in your inventory or on an adjacent tile. A drink in a container is
  restored and the container is kept. Only rotten items are offered.
- The whole item or stack becomes fresh, and it starts to spoil again from now at its normal rate.
  Poison and other properties are not changed.
- Food that has rotted away completely (at 2× its shelf life) is gone and cannot be restored.
- Like the Reconstructor, the picker opens again after each item; each one costs 20 kJ (the
  first is the activation cost) and it stops when you run out of power. Cancelling before the
  first item refunds the activation cost.
- `desolver_relative_rot` in `mod.config` sets how fresh it gets (0 = fresh, 0.5 = half of its
  shelf life used).

## More Traits

All are starting traits.

| Trait           | Points | Effect                                                                                 |
| --------------- | ------ | -------------------------------------------------------------------------------------- |
| Absorbent Eater | 3      | +1 max HP on every body part per kind of food first eaten; eaten foods show `(tasted)` |
| Hate Fueled     | 2      | +5% of each base stat per visible hostile within 3 tiles, up to 10 (+50%)              |
| Second Stomach  | 1      | +50% food storage; can drink 300 thirst units past hydrated                            |
| Over-Adaptive   | 3      | −30% encumbrance from worn clothing, armor and bags only                               |
| Perceptive Eyes | 2      | +20% range for guns, bows, crossbows and slings (not thrown items)                     |

### Absorbent Eater

- Counts each item type once, food or drink. Medicine does not count.
- `(tasted)` is shown on food and drink names for a character with the trait.
- Losing the trait removes the HP bonus; the list of tasted foods is kept.

### Hate Fueled

- Updates every turn. Fractions round down per stat (base 8 needs 3 hostiles for +1).
- The bonus counts for everything that uses current stats, such as carry weight and throwing.
