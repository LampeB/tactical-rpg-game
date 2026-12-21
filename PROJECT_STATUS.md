# Project status

Last updated: 2026-12-20.

This file says what is actually delivered, what is being worked on and what is
open. It is the first file to read (see [AGENTS.md](AGENTS.md)). Update it in
the same commit as any work that changes the delivery state.

## Goal

A clean alpha: about one hour of play, hub, 5 missions, 2 dungeons, 4-hero
combat with a dynamic camera, every visual from VoxelGen, a third-person
camera in the dungeon and in combat (the hub stays a menu), shared on a private itch.io page. Full plan and scope:
[docs/decisions/2026-12-19-alpha-plan.md](docs/decisions/2026-12-19-alpha-plan.md).

## Where we are

**Phase 1 — clean up the repo** (in progress, started 2026-12-19), in
parallel with **Phase 2 — VoxelGen for the game**.

| Phase | State |
| --- | --- |
| 1. Clean up tactical-rpg | In progress |
| 2. VoxelGen for the game | In progress (combat test scene, animation tool) |
| 3. Playable loop end to end | Not started |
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
      VoxelGen `body_warrior` (2026-12-20).
- [x] Only VoxelGen art: Lyra, Vex and the wolf in VoxelGen, grey silhouette
      for the other enemies, VoxelGen hall as battle background; old models,
      voxels, terrain and open-world prefabs removed (2026-12-20,
      [decision](docs/decisions/2026-12-20-voxelgen-only.md)).
- [x] Dungeon rooms drawn with VoxelGen kit pieces (floor, walls, pillars,
      torches, chests, barrels) (2026-12-20).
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
      signals, `_auto_equip_starter_weapons`, old test files.
- [ ] Debug buttons behind a build flag.
- [ ] Known bugs: empty `receive_data` after the Esc menu in the dungeon,
      stop at the first uncleared combat room, combat log `[INIT]` /
      `[TURN]` / `[STATUS]` lines, missing `data/chests/`.
- [ ] Out-of-scope Notion tasks set to Canceled.
- [ ] Music in OGG, Git LFS, one history rewrite (needs Thomas's go at that
      moment). LFS also takes `assets/voxelgen/**/*.glb`.

## What works today

- Main menu, new game, save and load.
- Hub (menu scene): guild board, party, inventory, blacksmith, shop,
  crafting, passive tree, NPC dialogue, travel map, journal. The mission board
  (3 missions) and briefing exist but have no hub button since 2026-10-26.
- 3D dungeon world (`scenes/dungeon_world/`): procedural rooms, special
  rooms, in-room combat, minimap, quest tracker. Explored in first person
  today; reached from the travel map after accepting a quest or task on the
  guild board, not from missions.
- Turn-based combat, 4 heroes against N, with the cinematic melee rush
  (attacker runs to the target, the camera follows) for VoxelGen rigs;
  in real battles this now includes Kael.
- Dynamic combat camera in both the classic battle scene and the dungeon
  combat: the shot changes while browsing the menu, choosing a target and
  during attacks; heroes take a ready stance for the hovered action
  ([combat-system.md](docs/combat-system.md)). Exploration keeps its camera.
- VoxelGen combat test scene (`scenes/debug/voxelgen_battle_test.tscn`) with
  VoxelGen heroes, wolves and a 4-armed gorilla, and the animation preview
  tool (`tools/anim_preview/`, [docs/animation_format.md](docs/animation_format.md)).
- GUT: the runner reports 427 tests, all passing (2026-12-20).

## Next (Phase 3, already known)

- Third-person camera and movement in the 3D dungeon, replacing the first
  person view ([decision](docs/decisions/2026-12-19-third-person-everywhere.md)).
  Keep the wall proximity shader (`assets/shaders/dungeon_wall.gdshader`)
  for it: do not delete it in the Phase 1 cleanup.
- Put the mission board back in the hub; missions launch their dungeon,
  boss rooms, XP and levels (see the plan).

## Known gaps

- XP is shown but never given; no levels.
- The mission board is not reachable from the hub (button removed on
  2026-10-26).
- Missions do not launch a dungeon; no boss room; no unlock conditions.
- Only 3 playable characters (warrior, mage, rogue) out of 6 planned.
- Only the wolf has creature animations (gallop, bite, trot). Bat, spider and
  slime have no clips yet (no wing, eight-leg or blob rig): they attack with the
  old lunge tweens; the humanoid enemies use the hero clips. Melee weapons are a placeholder
  sword; bows and staves show nothing. The
  VoxelGen surface shader is not applied to in-game VoxelGen models yet.
- Debug buttons are visible in the menus.

## Open questions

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
dungeons, multi-hub, chapters, multiple endings, cutscenes, full gamepad and
Steam Deck, the 1,000-node passive tree.
