# Armour shows on the heroes, and the Skeletal Arm becomes a Plant Arm

- **Decided by**: Thomas, 2026-12-24; details by Claude
- **Status**: applies; that Vex commands plants is only there to test the rules

## Context

Weapons showed on the heroes but armour did not. The Skeletal Arm gave everyone a third
hand, and once it held a shield only the shield could be seen. Kael, Lyra and Vex are
placeholders, and whether heroes differ by passives of their own or share one passive
tree is not decided.

## Options

- Armour in the alpha, or later.
- Keep the arm of bones, or make it an arm of plants with a different use for the hero
  who commands plants.

## Decision

- Helmet, torso, gloves, legs and boots show on the hero on every screen, with one look
  per material: cloth, leather, chain and plate (Thomas). Rings and amulets do not show.
- The item is a Plant Arm (Thomas). It lets its bearer hold a two-handed weapon in one
  hand. For whoever commands plants it is one more hand instead, for one more one-handed
  weapon.
- Vex commands plants for now, to test the mechanics (Thomas). It is a setting of the
  character, `CharacterData.commands_plants`, so it can move to another hero or be given
  by a passive later.
- One Plant Arm helps with one two-handed weapon; two arms help with two.
- The vines wind around the arm that holds the weapon; for who commands plants, the arm
  grows from the back.

## Consequences

- The rarity of an armour does not change its look; its tile shows it.
- Armour is made for the body of each hero: a new hero needs their own models, rebuilt
  by the VoxelGen recipe (`library/hero_armor.py`), about 14 MB per hero.
- The saves that hold a `skeleton_arm_*` item lose it; there is no released game yet.
