# Project status

Last updated: 2027-01-01.

This file says what is actually delivered, what is being worked on and what is
open. It is the first file to read (see [AGENTS.md](AGENTS.md)). Update it in
the same commit as any work that changes the delivery state.

## Goal

A clean alpha: about one hour of play, hub, 5 missions, 2 dungeons, 4-hero
combat with a dynamic camera, every visual from VoxelGen, a third-person
camera in the dungeon, in combat and in a walkable 3D hub
([decision](docs/decisions/2026-12-21-3d-hub-in-alpha.md)), shared on a private itch.io page. Full plan and scope:
[docs/decisions/2026-12-19-alpha-plan.md](docs/decisions/2026-12-19-alpha-plan.md).

## Where we are

**Phase 1 — clean up the repo** (in progress, started 2026-12-19), in
parallel with **Phase 2 — VoxelGen for the game**. **Phase 3 — playable loop**
started on 2026-12-21 with the mission loop.

| Phase | State |
| --- | --- |
| 1. Clean up tactical-rpg | In progress |
| 2. VoxelGen for the game | In progress (combat test scene, animation tool) |
| 3. Playable loop end to end | In progress (mission loop) |
| 4. Content and assets | Not started |
| 5. Polish and build | Not started |

### Phase 1 checklist

- [x] Latest code (`feature/3d-isometric-dungeon`, up to 2026-10-26) pushed
      and used as the base.
- [x] Design docs migrated from Notion to [docs/](docs/README.md).
- [x] Single process file ([AGENTS.md](AGENTS.md)), decisions folder, this
      status file.
- [x] Pre-commit docs hook, CI (GUT, Godot import, review table), reviewer
      profiles ([docs/pr-validation.md](docs/pr-validation.md)).
- [ ] Protect `main` on GitHub (ruleset requiring a PR, the `PR / Tests`
      check and the `PR / Review report` status, both with GitHub Actions as
      their source, see [pr-validation.md](docs/pr-validation.md#merge-conditions)):
      Thomas, in the repository settings.
- [x] Remove the Sukuna model (no rights) and replace Kael's model with the
      VoxelGen `body_warrior` (2026-12-20), now `hero_warrior`.
- [x] Only VoxelGen art: Lyra, Vex and the wolf in VoxelGen, grey silhouette
      for the other enemies, VoxelGen hall as battle background; old models,
      voxels, terrain and open-world prefabs removed (2026-12-20,
      [decision](docs/decisions/2026-12-20-voxelgen-only.md)).
- [x] Dungeon rooms drawn with VoxelGen kit pieces (floor, walls, pillars,
      torches, chests, barrels) (2026-12-20). Irregular stones on the floors, walls and
      town cobbles, darker rooms lit by their torches, halo of the flames, darker corners and an
      edge of light around the bodies (2026-12-31,
      [decision](docs/decisions/2026-12-31-stones-and-darker-rooms.md)); about 850 fps (before the furniture) in a fight on
      Thomas's computer in 1920x1080.
- [x] Every enemy in VoxelGen (13: wolf, bandit, goblin, skeleton, orc, dark
      mage, slime, bat, spider, wraith, forest elemental, troll, minotaur) and
      the nine special-room props (lectern, counter, bedroll, basin, altar,
      item table, banner, rune disc, campfire); the wolf is animated
      (2026-12-20). Troll, orc, wolf, forest elemental and wraith rebuilt with
      flat planes and points instead of rounded blobs, after Thomas found them
      "un peu trop ronds" (2026-12-21).
- [ ] Repo hygiene: untrack `/src` and `/sprites`, empty `tools/` of
      open-world leftovers, move the PoE PDF and `Zentharos.jpg` out.
- [ ] Dead code: `DayNightCycle` autoload, dead EventBus
      signals, old test files.
- [ ] Debug buttons behind a build flag.
- [ ] Known bugs: stop at the first uncleared combat room, missing `data/chests/`.
- [ ] Out-of-scope Notion tasks set to Canceled.
- [ ] Music in OGG, Git LFS, one history rewrite (needs Thomas's go at that
      moment). LFS also takes `assets/voxelgen/**/*.glb`.

## What works today

- Main menu, new game, save and load; a save made in a dungeon reopens it
  at the same place.
- Walkable 3D hub: a market square closed by 32 houses built from a VoxelGen
  house kit (the 16 opening on the square can be entered), streets blocked
  by carts, walked in third person; a fountain, a great tree over a tavern terrace, lamps and
  flowers dress it ([decision](docs/decisions/2026-12-31-dressed-square-and-dungeons.md)); the water,
  the leaves and the fires move, and so do the hair, clothes and faces of heroes and keepers
  ([decision](docs/decisions/2026-12-31-a-world-that-moves.md)); stations for
  the departure table, merchant, weaver, doctor,
  blacksmith and party camp, a keeper behind each service stall
  ([hub-and-missions.md](docs/hub-and-missions.md#3d-hub)).
- A second town, Tarvil, a fishing village with a quay on the sea, open after the first mission; the departure table
  teleports the party between the towns already visited
  ([hub-and-missions.md](docs/hub-and-missions.md#towns)).
- Departure table: missions (3 placeholders), story and contracts on a relief map, one action to leave
  ([hub-and-missions.md](docs/hub-and-missions.md#departure-table)). Two quests cannot be finished yet:
  `act1_investigation` (its receipt is nowhere) and `doctors_supplies`
  (its dialogues exist, but the doctor and blacksmith stations do not open them).
- Mission loop: departure table → the mission's own procedural
  dungeon → its boss → exit, or the way out offered once all is explored → gold and a Spatial Rune paid once
  ([hub-and-missions.md](docs/hub-and-missions.md#mission-loop)).
- 3D dungeon world (`scenes/dungeon_world/`): procedural rooms, special
  rooms, in-room combat, minimap, quest tracker. Closed rooms of 16 m with doors to open
  (2026-12-24). The stash is closed there: what the party does not carry stays in the room, in a sack,
  until it leaves ([loot-and-economy.md](docs/loot-and-economy.md#in-a-dungeon)). Explored in third person
  (camera behind the party, 2026-12-22); reached from the departure table.
- Turn-based combat, 4 heroes against N, with the cinematic melee rush
  (attacker runs to the target, the camera follows) for heroes, enemies and
  creatures; enemies have mana and cast their spells.
- Dungeon rooms are furnished as a study, an armoury or a crypt, along the walls
  ([dungeon-world-system.md](docs/dungeon-world-system.md)).
- Dynamic combat camera in both the classic battle scene and the dungeon
  combat: on a hero's turn the menu stands beside them and the camera turns around
  them with the menu, then goes behind the party to choose a target; it follows the
  attacks; heroes take a ready stance for the hovered action
  ([combat-system.md](docs/combat-system.md)). Exploration keeps its camera. Dungeon
  fights and the camp of the menus are seen through an 85 mm lens with blur, like a model on a table (2026-12-31;
  on Thomas's computer, about 850 fps in a fight with the blur, 970 without, before the furniture).
- Interfaces ([ui-style.md](docs/ui-style.md)): the Esc menu is the party's
  camp, with a new inventory page, a spells page, the passives, the quests and every stat with what it is made of; the inventory shows the
  hero's slots, taken and free; the departure table, the merchant,
  the forge, the loot, the fights, the dungeon rooms and the dialogues have the same style
  and can be played with the keyboard; an item tile has the colour of its rarity;
  a dungeon is left for the village; only the squad screen, which nothing opens, keeps the old one.
  The menus take a colour in each act, green in act 1
  ([decision](docs/decisions/2026-12-31-a-colour-per-act.md)).
- The three heroes have one dressed model each, the same on every screen, wearing the
  armour and holding the weapons of their backpack, the big ones with both hands; a Plant
  Arm lets them hold a two-handed weapon in one hand, or is a long arm out of the back
  with a weapon of its own (Vex, to test). Metal shines, leather is worn, cloth is woven
  ([characters-and-party.md](docs/characters-and-party.md#items-on-the-model)).
- Passives ([passive-skill-tree.md](docs/passive-skill-tree.md)): one tree of 39 passives for all
  heroes, bought with gold, with six entrances open to everyone; each hero learns their own.
- Spells ([spell-recipes.md](docs/spell-recipes.md)): 28 recipes, an item and the
  gems linked to it in the backpack; each hero learns one by assembling it. The
  amounts are a first draft, to balance by playing; bows have no recipe yet.
- Difficulty: the three missions are gentle and get harder one after the other, measured
  with simulated fights, to check by playing
  ([combat-system.md](docs/combat-system.md#difficulty-of-the-missions)).
- VoxelGen combat test scene (`scenes/debug/voxelgen_battle_test.tscn`) with
  VoxelGen heroes, wolves and a 4-armed gorilla, and the animation preview
  tool (`tools/anim_preview/`, [docs/animation_format.md](docs/animation_format.md)).
- Fight animations: blows, run, spells, Defend, blow taken, fall and getting up come from
  a free library ([decision](docs/decisions/2026-12-24-library-animations.md)); the bow
  keeps a hand-made one. An animation maker (`tools/anim_maker/`) makes those of the wolf, the bat,
  the spider and the slime, whose models bend at the joints (2027-01-01), and is in trial on a bow
  shot that the battles do not use yet
  ([decision](docs/decisions/2026-12-31-animation-maker.md)). The three heroes have
  smaller hands and lower shoulder joints since.
- Sounds: the files are kept, each with its own volume and without a late start; the
  levels are measured, to adjust by ear ([decision](docs/decisions/2026-12-24-sound-levels.md)).
  No music on the loot screen of a fight. Pitch, volume and, except for the
  shortest, end change at each play, and
  the clicks, the moved items and the hits have four versions each
  ([decision](docs/decisions/2026-12-25-varied-clicks-and-hits.md)).
- Exploring is heard: steps that change with the floor and are never twice the same, an ambience in
  the village and in the dungeons, music very low with pauses
  ([decision](docs/decisions/2026-12-24-steps-and-ambience.md)); levels to adjust by ear.
- A blow is heard in layers, for heroes and enemies: the weapon in the air, what it lands on and
  the voice of the one hit. Fighters are heard running. The fountain, the great tree, the tavern, the fires and
  the sea are heard where they stand, a rug muffles the steps, and each kind of dungeon room has its
  own distant sounds. All CC0 ([decision](docs/decisions/2026-12-31-layered-fight-sounds.md));
  chosen and levelled by measure, to judge by ear.
- A lost fight in a dungeon brings the party back to the village as it was before it left
  ([decision](docs/decisions/2026-12-26-defeat-undoes-the-dungeon.md)).
- GUT: the runner reports 1211 tests, all passing (2027-01-01).
- Debug window: with Developer tools on, F1 gives gold, a Spatial Rune and any item, in the village, a dungeon or a menu
  ([scene-management-and-ui.md](docs/scene-management-and-ui.md#debug-window)).

## Next (Phase 3)

Order agreed on 2026-12-21
([decision](docs/decisions/2026-12-21-3d-hub-in-alpha.md)):

- [x] Mission loop: a mission launches its own dungeon, ends with its boss and
      pays its rewards when the party leaves (2026-12-21).
- [x] No XP: everything is bought with gold, heroes grow through their
      backpack; XP removed from missions and quests (2026-12-21,
      [decision](docs/decisions/2026-12-21-no-xp-progression-by-gold.md)).
- [x] Save and load with a dungeon in progress: a load brings the party back
      into the dungeon, same room (2026-12-22,
      [decision](docs/decisions/2026-12-22-load-resumes-dungeon.md),
      [save-system.md](docs/save-system.md#dungeon-run)). The Esc-menu
      `receive_data` bug was in the legacy dungeon scene; `dungeon_world` has
      a GUT test for it.
- [x] Mission unlock conditions: required missions and story-flag gates;
      the 3 missions unlock in a chain (2026-12-22,
      [hub-and-missions.md](docs/hub-and-missions.md#unlock-conditions)).
- [x] Third-person camera and movement in the 3D dungeon (2026-12-22,
      [dungeon-world-system.md](docs/dungeon-world-system.md#third-person-navigation-2026-12-22)):
      follow camera pulled in front of walls, party shown. Not yet checked in
      the editor by Thomas. The wall proximity shader stays unused for now.
- [x] Walkable third-person 3D hub, reusing the dungeon movement and camera
      (2026-12-22, outdoor village; 2026-12-23, market square with walk-in
      houses and stall keepers,
      [decision](docs/decisions/2026-12-22-hub-outdoor-village.md)): it opens
      the departure table, shops and NPCs. Checked in the editor by Thomas on
      2026-12-23: roofs now stay inside houses and the camera comes closer
      there; that change is not yet re-checked.
- [x] Interfaces redone as the party's camp
      ([decision](docs/decisions/2026-12-23-camp-ui.md)): Esc menu and
      inventory, spells, passives, quests, stats, options, main menu, departure table, merchant, forge, loot, fights, dungeon map and rooms, dialogues done
      (2026-12-23).

## Known gaps

- 70 of the 145 item pictures are still to be drawn (chain and plate armour,
  rings, recipes...): the item shows its name instead. What the alpha puts in the backpack is done:
  12 weapons ([decision](docs/decisions/2026-12-24-weapon-pictures-and-shapes.md)),
  11 pieces of armour, 12 gems, the potion and 4 forge items
  ([decision](docs/decisions/2026-12-25-gear-pictures.md)). The Plant Arm keeps its old picture;
  quest items have none.
- Rings and amulets do not show on the heroes; armour, weapons and the Plant Arm do.
- The glossary is empty.
- Tarvil uses the houses, stalls and keepers of the first town, sells the same things and has no quest of its own;
  the sea is a flat plane.
- A fight reads the status chances and the health cost of gems on the first weapon
  of the backpack only; gems of this kind on the second weapon do nothing.
- The missions give 3 Spatial Runes, enough for the second bag of each hero; the bags after
  need more ([decision](docs/decisions/2026-12-25-bag-rune-from-mission-bosses.md)).
- The 3 missions are placeholders (content, chain order).
- Only 3 playable characters (warrior, mage, rogue) out of 6 planned.
- Only the wolf has creature animations (gallop, bite, trot). Bat, spider and
  slime have no clips yet (no wing, eight-leg or blob rig): they go to their target
  with the plain walk cycle and throw their body forward; the humanoid enemies use
  the hero clips.
- Metal, leather and cloth have their own shine and grain on heroes, keepers, enemies
  and gear only; scenery (rooms, village, camp) is still plain.
- The "Developer tools" setting, which lists the editors in the main menu, outlines the fighters in a fight and gives gold and items with F1, is open to every player.

## Open questions

- Who commands plants: Vex does for now, to test the Plant Arm. Heroes share one passive
  tree since 2026-12-26, so it can be a passive anyone learns, or stay with one hero.

- Character density (1/128 or 1/64 m per voxel): to measure in combat
  (decision 3). Kael ships at 1/128 until then.
- Who the 3 to 5 new playable characters are.
- The 5 missions and the short story that links them.

## One-time migration notes

- 2026-12-19: `.claude/settings.local.json` is no longer tracked. Before
  pulling, back up your local copy; after pulling, remove its
  `tools/prompt_guard.py` and `tools/review_hook.py` hook entries (those
  scripts are gone and a failing UserPromptSubmit hook blocks every prompt),
  and its `gdscript_check.py` entry (now in the shared `.claude/settings.json`).
  Then run `git config core.hooksPath .githooks` once.

## After the alpha

Ideas kept out of scope until the alpha ships: investigation between
dungeons, more than two towns, backpacks as items
any hero can equip, chapters, multiple endings, cutscenes, full gamepad and
Steam Deck, the 1,000-node passive tree.
