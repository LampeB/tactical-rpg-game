# Alpha plan: scope, asset pipeline, repo weight, release

- **Date**: 2026-12-19
- **Decided by**: Thomas, answers to the "Plan pour une alpha propre" doc
  (decision cards in the planning thread)
- **Status**: accepted. Decision 7 is detailed in
  [2026-12-19-repo-docs-and-pr-workflow.md](2026-12-19-repo-docs-and-pr-workflow.md);
  the camera question that followed is in
  [2026-12-19-third-person-everywhere.md](2026-12-19-third-person-everywhere.md).

## Goal of the alpha

A player who does not know the project starts a Windows executable and plays
for about an hour without getting stuck, without debug tools and without
placeholder assets: hub, 5 missions, 2 dungeons, 4-hero combat with a dynamic
camera, every visual made with VoxelGen.

The alpha is ready when:

- the 5 missions can be finished end to end, from a new game to the last boss;
- no debug button or debug text is visible (combat log included);
- every model comes from VoxelGen, with a single palette;
- no asset the project has no rights to is in the repo or the build;
- GUT tests pass, with tests for the dungeon, progression and saving;
- the Windows build runs at 60 fps in combat on Thomas's machine;
- 2 or 3 outside players finished it without help.

## Scope freeze

No new system until the alpha: only finish, connect and fill what exists.
New ideas go to the "After the alpha" list in
[PROJECT_STATUS.md](../../PROJECT_STATUS.md).

| System | In the alpha | Note |
| --- | --- | --- |
| Hub, mission board, briefing | Yes | Add mission unlock conditions; walkable 3D hub ([2026-12-21](2026-12-21-3d-hub-in-alpha.md)) |
| Dungeon | Yes | Fix known bugs, link to missions, add bosses |
| Turn-based combat, 4 heroes | Yes | Camera shots during attacks, target choice |
| Grid inventory and gems | Yes | Finish INV-1 to INV-9 only if a bug hurts the player |
| Progression (XP, levels) | No | No XP: progression is bought with gold, through the backpack ([2026-12-21](2026-12-21-no-xp-progression-by-gold.md)) |
| Passive tree | Yes, reduced | Keep the current tree, not the 1,000-node extension |
| Shop, blacksmith, crafting | Yes | As is, content tuned to the 5 missions |
| Save | Yes | Test with a dungeon in progress |
| Hub dialogue and NPCs | Yes | 3 to 5 NPCs, alpha story texts |
| Investigation between dungeons | Frozen | After the alpha |
| Multi-hub, chapters, multiple endings, cutscenes | Frozen | After the alpha, except a second town ([2026-12-27](2026-12-27-second-town-and-teleport.md)) |
| Full gamepad, Steam Deck | Frozen | Keyboard and mouse only |
| Internal editors (items, NPCs, tree, maps) | Dev tools | Hidden in the build, kept in the editor |
| Open world, terrain, rivers, day/night cycle | Removed | Known dead code, to delete |

## Decisions

1. **VoxelGen is the single model pipeline.** It replaces
   `tools/generate_vox_python.py` and the current `.vox` files. Two voxel
   pipelines with different palettes and part names would mean two styles on
   screen.
2. **The VoxelGen bible is rewritten for this RPG**: third-person view, close
   combat camera, hub, dungeon rooms. The first-person target is dropped.
3. **Character density: measure first.** A combat scene with 8 characters at
   1/128 then at 1/64 m per voxel; keep 1/128 if it holds 60 fps, otherwise
   1/64.
4. **Hybrid asset production.** Body templates and the kit are written by
   hand; variants and props through the `/generate-asset` skill in Claude
   Code (no API bill); then hand retouching in the VoxelGen editor.
5. **Party: 4 heroes in combat, 6 playable characters to recruit (maybe 8).**
   Three exist (warrior, mage, rogue); 3 to 5 are to be created.
6. **Repo weight** (`.git` 628 MB, assets 726 MB): music in OGG, Git LFS for
   binaries, then one single history rewrite with a backup first, when no
   other branch is open.
7. **Process inspired by PonderIn**: one `AGENTS.md`, game docs in the repo,
   `docs/decisions/`, `PROJECT_STATUS.md`, PRs reviewed by AI reviewers with a
   review table checked in CI. Notion keeps only tasks. See the
   [workflow decision](2026-12-19-repo-docs-and-pr-workflow.md).
8. **Release**: a private itch.io page with a link, for a few testers. No
   store work before feedback.
9. **Retouching tool**: an in-house editor in VoxelGen rather than
   MagicaVoxel. It knows the materials, surfaces and character parts, and
   keeps retouches as a layer that survives regeneration (Phase 2). Voxels
   stay the rendering choice, to confirm with the combat test.

## Roadmap

Phases 1 and 2 run together. Content (Phase 4) waits for both the full loop
and a VoxelGen that delivers into the game. No dates: they depend on
Thomas's available time.

1. **Clean up tactical-rpg**: light repo, no dead code, docs that tell the
   truth. Exit: GUT green, the game starts, nothing out of scope left.
2. **VoxelGen for the game**: assets the game loads as they are, hand
   retouching that survives regeneration. Exit: one hero, two wolves and one
   room from VoxelGen in the real combat scene at 60 fps.
3. **Playable loop end to end** with placeholder assets: mission → dungeon →
   boss → hub, save and load, combat camera shots (XP and levels dropped on
   2026-12-21, see [the decision](2026-12-21-no-xp-progression-by-gold.md)). Exit: one
   mission goes from the board to the boss and back, with GUT tests.
4. **Content and assets**: 4+ heroes (6 playable), 8 enemies + 2 bosses, 4–5
   hub NPCs, 2 dungeon kit themes, ~25 props, ~12 weapon silhouettes, 5
   missions, 2 dungeons of 8–12 rooms, balancing, short story. Exit: no
   old-pipeline asset left in the build.
5. **Polish and build**: skill effects, sound and music, title screen and
   credits, performance pass, Windows build, 2–3 testers, private itch.io page.

## Risks

| Risk | Counter |
| --- | --- |
| A new pivot or a new system on the way | New ideas go to "After the alpha" |
| VoxelGen characters not good enough in close-ups | The Phase 2 combat test decides early; fallback to the current pipeline for characters only |
| Agent cost drifts | Run cap, cost tracked per asset, hand recipes for what repeats |
| History rewrite breaks clones or branches | Once, after Phase 1, with a backup, when no branch is open |
| Content takes longer than planned | Cut to 3 missions and 1 dungeon rather than delay the alpha |

The full plan, with Thomas's comments, is the Claude doc "Plan pour une alpha
propre" (https://claude.ai/artifact/VcEoz5k7FJ4rzgJSVTFxoA).
