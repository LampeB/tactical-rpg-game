# Notion Tasks Map
<\!-- Auto-generated from Notion Tasks database (787232f1-3840-4c99-9f5b-a4e3da59293c) -->
<\!-- Data source (Claude AI connector): fe3e9c59-0d0b-4072-a5ee-96051dc534b9 -->
<\!-- Total tasks: 402 (Todo: 59, In Progress: 11, Done: 271, OnHold: 7, Canceled: 54) -->
<\!-- Last updated: 2026-12-19 (merged: FPS dungeon navigation 2026-10-26; pose animations and cinematic melee rush, 2 follow-up tasks) -->

<\!-- ============================================================
NOTION SYNC RECONCILED 2026-10-24 — the pending block that sat here has been
applied to the live Notion database. Both items were handled:
  - "Review procedural dungeon generation algorithm" (36d7700f-d0fb-8134-9f25-f8d1193ac3f9)
    closed as Done with a full resolution description.
  - "Wire game_menu.tscn as ESC overlay" (35d7700f-d0fb-81ec-a5c1-d7f164d28229)
    received an addendum; not reopened.
Nothing is pending. The counts in the header above are refreshed below.
============================================================ -->

## Prerequisites

### Todo
| Name | Notion ID |
|---|---|
| Design multi-floor dungeons (5-7 dungeons, 3-5 floors, bosses) | 3147700f-d0fb-81fa-83e2-f2424660f5ef |
| In-game shop editor (create/manage shops, define inventory and pricing) | 3147700f-d0fb-81ba-88fa-d2f169fb6a3b |
| Mission unlock conditions logic (chapter + prereqs + flags evaluator) | 34f7700f-d0fb-81d4-83c7-e20dd059b1e7 |

### Canceled
| Name | Notion ID |
|---|---|
| Read BATTLE_ARENA_CENTER dynamically from BattleArea3D node (arena missions shelved) | 35d7700f-d0fb-8120-8571-fd81553f6446 |
| Replace GameManager.preloaded_battle_bg hack (arena missions shelved) | 35d7700f-d0fb-81fb-aadd-d2b7362b6145 |

### Done
| Name | Notion ID |
|---|---|
| Scène d'aperçu voxel + boucle de vérification visuelle | 4037700f-d0fb-8198-a57c-c6249f5df511 |
| Voxel Phase 1: greedy meshing offline (vox_to_mesh.py, 22x moins de triangles) | 3217700f-d0fb-81f0-aa48-f23f133f2509 |
| MissionDatabase autoload (scans data/missions/) | 34f7700f-d0fb-8109-9fa6-c0ca12306837 |
| Asset folder reorganization + centralized AssetPaths | 3357700f-d0fb-8103-a1f7-d0a4233f3280 |
| Hub scene framework (HubScene with NPC menu navigation) | 34f7700f-d0fb-81ce-a05e-ff441531e0a6 |
| MissionData resource (mission definition) | 34f7700f-d0fb-819f-8cba-f5825ccdb5ba |
| Chest opened state persistence (story flags) | 3147700f-d0fb-8144-b4f2-c5a86a55c8d5 |
| Create town area maps (Willowbrook starter town + Forest Clearing) | 3147700f-d0fb-813e-877a-d3243e44be13 |
| Quest EventBus integration (quest signals) | 3147700f-d0fb-81ec-8e9e-c87c73daa4e3 |
| Quest log UI (active/completed quests, tracking, rewards) | 3147700f-d0fb-81e1-b662-c547118990b5 |
| Quest marker visuals (icons above NPCs/locations) | 3147700f-d0fb-81e2-a100-da43c582626a |
| Quest story flag integration (set/check flags for map unlocking) | 3147700f-d0fb-8154-a271-f92bb5924b7c |
| QuestData resource (id, title, objectives, rewards, prerequisites) | 3147700f-d0fb-81af-9407-d357a359aec7 |
| QuestManager autoload (track quests, check objectives, award rewards) | 3147700f-d0fb-8192-861e-f99e647a1be0 |
| QuestObjective resource (kill, collect, talk_to, reach_location) | 3147700f-d0fb-81f2-b001-f59a8b365536 |
| Chest scene (Area3D, interact to open, animation) | 3147700f-d0fb-8155-a5c0-f76b87605bde |
| ChestData resource (id, loot_table, opened_flag, visual_type) | 3147700f-d0fb-816b-95d8-e0901308d9b7 |
| Connect chests to LootTable/LootGenerator systems | 3147700f-d0fb-81a2-88ae-e79c214e2564 |
| Loot popup UI (skip — loot screen used directly) | 3147700f-d0fb-8183-99c5-d733d508be01 |
| Connect shop to existing inventory system (GridInventory) | 3147700f-d0fb-81fa-9503-fb18c56790eb |
| Dialogue UI scene (portrait, text box, choices, typewriter effect) | 3147700f-d0fb-813d-8b3d-e60f4a0b60ab |
| Dialogue tree data structure (nodes, choices, conditions, outcomes) | 3147700f-d0fb-81c5-995c-de5acb39f78a |
| In-game NPC/dialogue editor | 3147700f-d0fb-818f-b549-c632838e7cff |
| NPC & dialogue system (NpcData, dialogue tree, dialogue UI, NPC markers) | 3147700f-d0fb-819d-a8db-ca9bd148bf24 |
| Npc scene (Area2D, triggers dialogue on interact) | 3147700f-d0fb-8164-8585-d9c32e8a8d9b |
| Permanently remove items from shop stock when bought | 3147700f-d0fb-8195-9b19-fd4024d1ae34 |
| NpcData resource (id, display_name, portrait, dialogue_tree, role) | 3147700f-d0fb-8158-b647-d1675a82f68e |
| NpcDatabase autoload | 3147700f-d0fb-8169-9066-d2da0150ab94 |
| Shop UI scene (buy/sell panels, item grid, gold, confirmation) | 3147700f-d0fb-8122-a35d-de6c9db96e18 |
| Shop system (ShopData, shop UI, shopkeeper NPC integration) | 3147700f-d0fb-81ac-857e-c3c3ca83503a |
| ShopData resource (id, display_name, inventory, pricing, restock) | 3147700f-d0fb-814d-8a17-e7d93f9f66d2 |
| ShopDatabase autoload (scans data/shops/) | 3147700f-d0fb-81be-889e-da2f2de6d12d |
| Shopkeeper NPC integration (role=merchant opens shop UI) | 3147700f-d0fb-8106-b4f3-ff384d6a4415 |

## Combat

### In Progress
| Name | Notion ID |
|---|---|
| Design contextual combat environment system — room type to battle background | 3687700f-d0fb-815c-b5af-faeba0398367 |
| Dungeon play-test round 2: KO'd allies visible + revivable, ESC menu, post-combat party positioning | 3927700f-d0fb-8170-8afd-e2dbcbfed170 |

### Todo
| Name | Notion ID |
|---|---|
| Caméra TPS en combat + post-process style Octopath sur la bascule | 4037700f-d0fb-8118-94c9-c9b1a1d51fea |
| Camera movements during battle action selection (attack, defend, skill, item) | 31e7700f-d0fb-812e-8d98-c9959dd2fdef |
| Fold arena missions into Guild Board as Contracts tab (dormant) | 3927700f-d0fb-81a1-9bf9-eb7d96295e10 |
| Dynamic enemy respawning system | 3477700f-d0fb-81a7-bc85-c28fa6540caa |
| Dynamic spell lighting (temporary lights on fireballs, explosions, healing) | 31a7700f-d0fb-81d9-b5fd-dad335dd6b8e |
| Enemy drop rates (per-enemy loot tables with rarity-based chances) | 36a7700f-d0fb-8139-8efc-e59e50705724 |
| Enemy melee rush attacks (cinematic, per-enemy clips) | 43b7700f-d0fb-819d-942a-c81ddddca1c3 |
| Investigate 3D combat scene — assess current state and identify what works | 3687700f-d0fb-8103-b62e-f117d09dfd3d |

### In Progress
| Name | Notion ID |
|---|---|
| Procedural attack animations (slash, thrust, bash per weapon type) | 3167700f-d0fb-81eb-ac24-c3a121c9bc8f |

### Done
| Name | Notion ID |
|---|---|
| 3D damage popup positioning (Camera3D.unproject_position) | 3157700f-d0fb-81ce-a429-c4b709ed7255 |
| Battle backgrounds from map areas (editor tool + runtime rendering) | 31d7700f-d0fb-8135-b97a-e4a8d1f2eb4c |
| Battle → hub return flow (rewards + completion tracking) | 34f7700f-d0fb-81d2-8fe3-f605a60e8cb3 |
| Fix dungeon combat HUD panels blocking 3D mouse picking | 37c7700f-d0fb-810d-9186-df788da328f5 |
| Fix flaky test: test_state_is_victory_after_win (post-victory enemy turn race) | 3917700f-d0fb-81f4-a9df-e6c3bdae7705 |
| Buff/debuff status effects library (minor + major tiers, 14 effects) | 31e7700f-d0fb-814f-93c7-e11a5a71d06b |
| Buff/debuff tier override system (major replaces minor, same-tier refreshes duration) | 31e7700f-d0fb-8187-ad93-d343525886c0 |
| Camera behind player characters during fights (orbital intro, per-character focus, walk-in) | 3217700f-d0fb-81a1-9a90-c42cbae821af |
| Cinematic melee rush + keyframed pose animations (PoseAnimPlayer, preview tool) | 43b7700f-d0fb-81bf-8997-cce57661ddd5 |
| Create enemy variety (10 types with unique skills, loot tables, encounters) | 3147700f-d0fb-81f8-add1-c877a64ed3ec |
| Dead characters persist death across battles (no auto-revive) | 3147700f-d0fb-81f1-8f45-fc6389364961 |
| EncounterZoneData for enemy spawn areas | 3147700f-d0fb-8166-8fcb-f55ede7b5342 |
| Implement defend action (damage reduction via shield/defense) | 3147700f-d0fb-81a3-853e-dd34af44a4d4 |
| KO'd characters still play animations / act during battle | 3147700f-d0fb-8101-b64d-e663c1304ba2 |
| Persist HP/Mana after fights | 3147700f-d0fb-8119-8955-f25b43a7be3a |
| Refactor: Battle highlight logic duplication (_clear/_update target highlights) | 31e7700f-d0fb-8198-8198-df9480a240af |
| Restrict roaming enemies from entering town/NPC areas | 3147700f-d0fb-81af-9c68-e10347a8d3e9 |
| Rework block system: physical armor + spirit shield (Slay the Spire style, item-granted per turn) | 3217700f-d0fb-818c-bfbd-e5e37dfe61a4 |
| Runtime errors: typed array assignment from Variant | 3147700f-d0fb-81de-886d-db067f32a2a2 |
| Use skills/items outside of combat (healing) | 3147700f-d0fb-8171-8223-c3f36449a4f2 |
| Visible roaming enemies (Chrono Trigger style) | 3147700f-d0fb-8128-86b2-d501c34afda8 |
| Weapon model attachment in battle (3D props on character hands) | 3357700f-d0fb-81cb-98ac-c495f400e591 |

### OnHold
| Name | Notion ID |
|---|---|
| In-game enemy editor (debug/dev tool) | 3147700f-d0fb-8107-bc59-e7045338d970 |
| Procedural cast/spell animations (channel, release, recoil) | 3167700f-d0fb-81fb-a067-c9a60e934df5 |

### Canceled
| Name | Notion ID |
|---|---|
| Overworld encounter balancing (enemy count, spawn positions) | 3147700f-d0fb-819c-8b91-c1216a41e3db |
| Patrol path system for roaming enemies | 3477700f-d0fb-8104-8ba9-d793b9ed73c9 |

## Items

### Todo
| Name | Notion ID |
|---|---|
| Shop restock policy (potions restock; weapons/gems/armor do not) | 36a7700f-d0fb-81de-9ee5-db85461c633c |
| Weapon prop models missing from repo (assets/3D/props not committed) | 43b7700f-d0fb-8111-887d-f31490774b30 |

### Done
| Name | Notion ID |
|---|---|
| Merge catalysts: whetstone system (consumable required to merge above Uncommon) | 36a7700f-d0fb-81a1-ab63-f3bcda605588 |
| Rarity expansion: 6 → 9 tiers (enum, constants, upgrade system, generator) | 36a7700f-d0fb-81a8-aa12-d4820bf46a1f |
| Fix: InventoryUndo doesn't store to_rotation on move (undo restores wrong rotation) | 31e7700f-d0fb-81e1-adc8-d2f1d325ecbd |
| Allow modifiers (gems) to affect armor items | 3147700f-d0fb-81d1-af2d-f10546c9ff49 |
| Design unique legendary items with special effects | 3147700f-d0fb-816e-a5dc-f950c0edc8c2 |
| Armor slot system (helmet, chestplate, gloves, legs, boots) | 3147700f-d0fb-8128-a032-dac89055321a |
| Create jewelry items (necklaces, rings with various effects) | 3147700f-d0fb-811c-90c9-f225ed1b7f0d |
| Backpack tier upgrade system (6 tiers, custom shapes, Weaver NPC) | 3147700f-d0fb-8144-8820-ec459d66c111 |
| Backpack upgrade feedback prompt (success/failure message) | 3197700f-d0fb-81dc-af51-d998b928d381 |
| Create armor items with subtypes per slot (5 slots × 4 weight classes) | 3147700f-d0fb-8159-a100-e41b635b055b |
| Display current backpack tier on inventory screen | 3197700f-d0fb-8178-a211-efdfadb30b57 |
| Escalating Spatial Rune cost per backpack tier | 3197700f-d0fb-81a9-b074-eb3cd5e7da38 |
| Expand backpack tiers to 10 with growing shapes | 3197700f-d0fb-815f-b03e-c9829e725cee |
| In-game backpack tier editor (visual grid editor for designers) | 3197700f-d0fb-8124-9842-e3065f25a15f |
| Balance item stats across all tiers | 3147700f-d0fb-81ab-9b39-f75c2f232060 |
| Block percentage property for weapons | 3147700f-d0fb-81c7-950b-f01963d9df36 |
| Custom modifier reach patterns for gems | 3147700f-d0fb-818a-b7eb-e2ab083a4726 |
| Expand weapon variety (new types, innate effects, custom shapes) | 3147700f-d0fb-8180-9e85-e834807b386f |
| Fire gem conditional modifier system | 3147700f-d0fb-81a8-b1ac-d16bb32fad6a |
| Gem design document with reach patterns and tradeoff gems | 31a7700f-d0fb-81f2-871e-c8cc5bd4db83 |
| Hand slot restrictions and weapon hand requirements | 3147700f-d0fb-8129-9675-e03c4ec008bc |
| In-game item editor | 3147700f-d0fb-8155-ab6d-eab88cd8ed20 |
| Inventory grid size upgrades (dedicated resource, not gold) | 3147700f-d0fb-81b6-8525-ff52bea333a2 |
| Item and reach pattern rotation with sprite rotation | 3147700f-d0fb-81bd-8eeb-fc40ffd1e6e4 |
| Item merging by superposing on inventory grid (same-family upgrade) | 3147700f-d0fb-8137-9f62-c46bd2a68bb7 |
| Loot screen item merging (combine adjacent-rarity items post-battle) | 3147700f-d0fb-8131-a045-de18285e13a5 |
| Item crafting system (blacksmith, recipes, blueprints, crafting UI) | 3147700f-d0fb-81da-8598-ebb390809f59 |
| Item database with IDs instead of hardcoding | 3147700f-d0fb-814c-9916-ff72715f5626 |
| Item editor missing fields for innate status effect modifiers | 3147700f-d0fb-811c-bcf3-c99075f27515 |
| Items not picked up from loot panel are lost (no auto-stash) | 3147700f-d0fb-81e7-87d0-d940aaa6e299 |
| Jewelry system (1 necklace, up to 10 rings) | 3147700f-d0fb-81c2-860c-f8c2a1a93a80 |
| Per-character backpack tier selection via Weaver | 3197700f-d0fb-81fa-9239-dd21c31aec28 |
| Loot grid shapes depend on the encounter | 3147700f-d0fb-8141-b6bf-d214ea169ddb |
| Remove gold cost from blacksmith recipes (ingredients only) | 3147700f-d0fb-8189-9733-c20b7f5cc375 |
| Replace loot screen items list with Tetris-style loot grid | 3147700f-d0fb-8131-ac33-c40d90865392 |
| Rotating an item does not rotate its reach shape | 3147700f-d0fb-8148-902e-e729f3b84bc8 |
| Shield system (ACTIVE_TOOL, 1 hand) | 3147700f-d0fb-8104-8f62-fd67ad3217bd |
| Skills determined by items | 3147700f-d0fb-8194-a085-e4f65c8b7154 |

## UI

### In Progress
| Name | Notion ID |
|---|---|
| Hub cleanup: single Guild Board + quest dungeons routed to dungeon_world | 3927700f-d0fb-8194-a2dd-e9d33deb274b |
| Quest/objective tracker HUD during dungeon exploration | 36d7700f-d0fb-8165-a3e2-f74bc94a73c3 |

### Todo
| Name | Notion ID |
|---|---|
| Cap du joueur sur la minimap : décider si un graphe de salles peut en porter un | 4057700f-d0fb-81ff-8d20-c16a16936d0e |
| INV-1: Extract InventoryDragState class | 3377700f-d0fb-81cf-8cb0-c3a93fd385c2 |
| INV-2: Consolidate input handling | 3377700f-d0fb-816f-b4e5-fcef85480665 |
| INV-3: Add glow effect to grid cells | 3377700f-d0fb-8179-8daa-e690d5330501 |
| INV-4: Rework star overlay system | 3377700f-d0fb-8150-8647-e78eee207ca5 |
| INV-5: New hover feedback system | 3377700f-d0fb-81f3-bad7-e29ece75844b |
| INV-6: Drag preview snap and dim | 3377700f-d0fb-81eb-a633-c3546bc51e79 |
| INV-7: Drag-over modifier preview | 3377700f-d0fb-81d5-83e2-c4623b7d4fbb |
| INV-8: Item displacement to stash | 3377700f-d0fb-81a2-9bcc-df35ebd5377c |
| INV-9: Clean up debug logs and dead code | 3377700f-d0fb-8134-ad77-eecdbc016220 |
| Make it possible to use sprites for every UI element | 3147700f-d0fb-8125-924b-dd89c0d6c368 |
| Skill visual effects / particles | 3147700f-d0fb-81ca-b249-d2ef0b18fe13 |

### Done
| Name | Notion ID |
|---|---|
| Wire game_menu.tscn as ESC overlay and connect show_message toast | 35d7700f-d0fb-81ec-a5c1-d7f164d28229 |
| Active skills summary on inventory tab | 3147700f-d0fb-8114-988a-fc8f39722d9f |
| Mission Board UI (list available missions) | 34f7700f-d0fb-8126-b6b9-eff3b77e0cc3 |
| Mission briefing screen (mission detail + start button) | 34f7700f-d0fb-810f-83a7-d8c026c7d253 |
| Add status effect proc roll results to battle log | 3147700f-d0fb-8185-87e1-f4c60ca022cd |
| Buff/debuff UI indicators in battle (icons + remaining turns on entity bars) | 31e7700f-d0fb-81fe-9102-dd1f290f3df0 |
| Brightness/gamma setting in graphics options | 31a7700f-d0fb-81bd-97d2-c12bd9665a8e |
| Font size accessibility setting (global scaling) | 31d7700f-d0fb-81ff-b44d-cbeffb97162f |
| Hover tooltip on skills in the stats screen | 3147700f-d0fb-81ad-af11-d4c89a122b55 |
| Auto-fill ingredients in crafting recipes | 3187700f-d0fb-81df-bb9d-f87b59bec21c |
| Highlight matching inventory/stash items when hovering a recipe ingredient | 3187700f-d0fb-814c-b7b4-c76366ceb13c |
| Quick indicator showing if player can craft a recipe (has all ingredients) | 3187700f-d0fb-810f-bea5-f407af15a305 |
| Redo main menu (hide debug tools in non-debug builds, hide Continue when no save exists) | 31e7700f-d0fb-818d-93c4-fbf423683d32 |
| Scale inventory grid UI to support 25x25 backpack sizes | 3197700f-d0fb-81d7-ab44-f163e6492f40 |
| Add a way to throw away / discard items (from stash and inventory) | 3147700f-d0fb-815a-bdd9-e2e7a8b905ef |
| Add stash button to loot screen | 3157700f-d0fb-8144-8b98-dce78dd6206c |
| Cascading parse error from misaligned indentation in item_ | 3147700f-d0fb-81da-a238-da97d9ce20ed |
| Click-relative drag anchor | 3167700f-d0fb-81dd-95c8-ecad0569141c |
| Click-to-inspect vs hold-to-drag item interaction | 3167700f-d0fb-818d-8ea1-c4a76ff6f301 |
| ESC should leave current interface/screen (except battles) | 3147700f-d0fb-8161-93a5-ff4492e35669 |
| Equipment slots indicator panel in inventory UI | 3147700f-d0fb-81fa-a966-f0c1c065485b |
| Limit the size of the stash (enforce MAX_STASH_SLOTS cap) | 3147700f-d0fb-81ca-bb5f-ca52d08ffe82 |
| Loot screen Use button should show target selection popup | 3147700f-d0fb-81f0-bb82-d3b6b4bbe982 |
| Passive + active skills summary on stat tab | 3147700f-d0fb-8164-a2cf-f1e040d541f2 |
| Passive skills summary on skill tab | 3147700f-d0fb-81a8-ac83-ecb3e75d9b71 |
| Pause menu (canvas overlay on overworld) | 3147700f-d0fb-811b-b66e-dfc7febb13eb |
| Persistent party character cards on overworld HUD | 3147700f-d0fb-8110-b6a0-fd11955a5120 |
| Post-battle loot screen with drag-and-drop | 3147700f-d0fb-81c2-89f5-d71b3757d61c |
| Reduce tooltip size and anchor to fixed screen area | 3147700f-d0fb-8115-aa38-c13daf38af9f |
| Settings menu with keyboard rebinding | 3147700f-d0fb-8118-a2d7-da6aba515db9 |
| Squad composition management | 3147700f-d0fb-8102-b0f6-ca4b09adefda |
| Squad screen navigation fix | 3147700f-d0fb-81ff-8966-da551579994a |
| Stash sorting and filtering (by type, rarity; primary + secondary sort) | 3147700f-d0fb-8177-b8a8-f2c7956f3ad3 |
| Take All button on loot screen (enabled when items fit in stash) | 31c7700f-d0fb-8129-8021-cdc40ee4a0c3 |
| Stat screen per character | 3147700f-d0fb-81fd-8c8c-c66fcafd3574 |
| Tooltip doesn't disappear in blacksmith interface | 3147700f-d0fb-8122-8a64-da9a1102d7fe |
| Shadow quality setting in graphics options (off/low/medium/high) | 31a7700f-d0fb-81e6-8234-ffbe8e29cc12 |
| Show number of hands required on weapon card | 3147700f-d0fb-812e-af35-da5c79b9e2b9 |
| UI scale option in settings | 31a7700f-d0fb-8119-8d48-fe49d5aa3000 |
| Unified screen/menu presentation (consistent pattern for all menus) | 3147700f-d0fb-81f2-bd15-d73a21e44b32 |
| Display settings (fullscreen/borderless/windowed + resolution picker) | 31a7700f-d0fb-81fb-b2bb-f1070815de55 |
| Fix: Guild board stale quest list on dungeon pop-back | 36d7700f-d0fb-81e7-80bc-e5df13807a0d |
| Fix dungeon HUD visible during battle (already fixed in 572ec9d8, closed on audit) | 3697700f-d0fb-81f0-9693-c255e9ae02bb |
| Fix: Dialogue typewriter timer not stopped on ESC close (no fix needed — child node freed with scene) | 31e7700f-d0fb-81af-a03a-e0fb18a9d030 |
| Fix: Empty squad crash risk in character hub (no fix needed — all access paths guarded) | 31e7700f-d0fb-8126-910c-f31a784b563e |
| Fix: Shop purchase tracking uses object references instead of item IDs (no fix needed — object refs correct for session-local buy-back) | 31e7700f-d0fb-81dc-9d04-e4b01724e57f |
| Foldable Locked Skills section + element icons in inventory bar | 33c7700f-d0fb-812a-a4f4-f60d5ba5b237 |
| Perf: Shop per-frame highlight checks during drag (moved to one-time call on drag start) | 31e7700f-d0fb-810a-bcf7-fe5be67bfc9c |
| Refactor: Shop drag start duplication (4 identical _start_drag_from_* methods) | 31e7700f-d0fb-8109-be01-ed664bdeaaed |

### Canceled
| Name | Notion ID |
|---|---|
| Damage numbers animation in combat | 3147700f-d0fb-818f-ba77-c458d030d861 |
| Dungeon System Phase 9: Dungeon map UI (superseded by grid design) | 3627700f-d0fb-813a-be50-fedcb3cfd05b |
| Screen shake on critical hits | 3147700f-d0fb-81a2-aec3-c2ce33493ba1 |

## World

### In Progress
| Name | Notion ID |
|---|---|
| Dungeon interactable room type (generic quest/dialogue/item room) | 37b7700f-d0fb-81af-9f9a-edbf1df53fc8 |
| Dungeon room library system (multi-size rooms + embedded combat cells) | 37b7700f-d0fb-8182-b306-d49198e7cce2 |
| new_game roster uses shared CharacterData resources (stat changes leak across games) | 3917700f-d0fb-81fa-baaf-d1b7f9a336b8 |
| Place vault keys in dungeon content (grant vault_key_flag via events/quests) | 3917700f-d0fb-816f-bc13-e23390eed218 |
| Port dungeon event system into dungeon_world (EVENT rooms currently inert) | 3917700f-d0fb-81e4-aa85-ce0e4d7bd0e6 |
| Tasks reached via Travel Map (no auto-teleport on accept) | 3927700f-d0fb-8195-93eb-ce0224aec563 |

### Todo
| Name | Notion ID |
|---|---|
| Passe éclairage donjon : LightmapGI, fog volumétrique, sources ponctuelles | 4037700f-d0fb-818d-8489-ce545049d9a2 |
| 3D lighting system (DirectionalLight, ambient, per-zone lighting profiles) | 31a7700f-d0fb-8145-a7c2-ef8d8cde6072 |
| Delete old grid dungeon system once Atalake is verified in dungeon_world | 3927700f-d0fb-81d1-8d51-fcb467278315 |
| Expand passive skill tree (PoE-style, 1000-1500 nodes) | 3147700f-d0fb-8186-a0b1-d7f151d23b39 |
| Walkable town hub (dungeon-world tech): buildings as enter-able interactables | 3927700f-d0fb-81d8-9213-e3311b6a37ae |
| Dungeon roaming enemies — patrol movement within large rooms | 37b7700f-d0fb-8115-a949-d27b0efbca46 |
| DEVIL DEAL room: trade HP/gold/items for powerful rewards (Binding of Isaac style) | 36c7700f-d0fb-8106-aa50-f648a68a9daf |
| Multi-hub system + travel UI (3-5 hubs across the game) | 34f7700f-d0fb-81c5-a0c2-ed34ca69f130 |

### Done
| Name | Notion ID |
|---|---|
| Exploration donjon en vue FPS (caméra perspective + déplacement relatif caméra) | 4037700f-d0fb-815a-ab89-ef8f947963e1 |
| Review procedural dungeon generation algorithm | 36d7700f-d0fb-8134-9f25-f8d1193ac3f9 |
| Add mechanic to block parts of the map if conditions aren't met | 3147700f-d0fb-8175-a151-f28116c4da26 |
| CURE room type: lift dungeon-run curses (shrine maluses) | 36c7700f-d0fb-817a-b840-e5575423926f |
| Deviled Bargain (ITEM_DEAL) — themed UI, character picker, all 3 cost types | 38a7700f-d0fb-8183-8a44-f8da094e4233 |
| Dungeon exit room: leave dungeon via exit, sealed until boss defeated | 3917700f-d0fb-8149-a007-d36d10c1a8c2 |
| Fix REST room ignoring heal_percent (panel meta read after free) | 3917700f-d0fb-8132-8bef-ef40f7b935e9 |
| Fix dungeon NPC panel scene paths (shop.tscn / blacksmith.tscn don't exist) | 3917700f-d0fb-8101-8931-cca1688c7ab7 |
| SHRINE room type: dedicated blessing/curse room | 36c7700f-d0fb-81f6-aa8e-de6f55d2f57e |
| VAULT room type: locked door requiring a key found elsewhere in the dungeon | 36c7700f-d0fb-8122-9420-c01ed7d3eb41 |
| Mercenary Guild + procedural Task board (missions + procedural tasks, 5 slots) | 36a7700f-d0fb-8113-9e15-c7d409c4d212 |
| Travel Map scene (MapLocationData-driven pin map) | 37a7700f-d0fb-814c-badf-f86464e21acc |
| Animated 3D character system (skeletal models + UAL animations) | 3357700f-d0fb-814b-9267-d6a50eed6735 |
| Base map refactor (base_map + overworld + local_map architecture) | 3357700f-d0fb-813a-a9e5-efb96a5e286c |
| Character database | 3147700f-d0fb-8131-889b-f4923fdd4e7f |
| Cleanup pass 3: remove MapDatabase autoload, MapData family, dead overworld tools and locations | 3537700f-d0fb-817a-b388-fbbde01d47f1 |
| Forest zone system (noise-based patches per island) | 32e7700f-d0fb-81d1-a252-dfe00875daea |
| GIMP-based map painting system (ORA export/import) | 32e7700f-d0fb-8178-b6ed-c513803d0e04 |
| Invisible wall system (7168×7168 grid from GIMP painting) | 32e7700f-d0fb-81d4-bb98-ce42c7e2af75 |
| Overworld generation system (dual islands, mountains, biomes) | 32e7700f-d0fb-81ae-b050-c0b2ca31b29b |
| Player movement blocking (walls, water) | 32e7700f-d0fb-81be-9202-ebf546e730c8 |
| POI system (8 types with GIMP painting) | 32e7700f-d0fb-8172-8f83-f2a5fe6a8c37 |
| River painting and import from GIMP (water mesh + bank textures, no auto-carve) | 32e7700f-d0fb-814f-bcef-e11dbc42a7de |
| SpawnPoint3D and ConnectionMarker improvements | 32e7700f-d0fb-81a7-a837-d0e33c1fb01b |
| Zone system (13 zones with noise-based texture variation) | 32e7700f-d0fb-8197-814d-ddb655e0f758 |
| Improve terrain textures (PBR texture pipeline, 12+8 textures) | 3217700f-d0fb-81f7-94d7-cbacd80d3554 |
| Fix orbit camera hiding mouse cursor on scene transitions | 3227700f-d0fb-814d-bb81-f93d45187773 |
| Hide and confine mouse cursor during right-click camera orbit | 31d7700f-d0fb-8176-81e6-d3457debd704 |
| Sprint option on overworld (hold Shift to run faster) | 3217700f-d0fb-81e4-b9df-fc2e8453d162 |
| Make skill tree connections non-directional (symmetric adjacency) | 3147700f-d0fb-81f1-97ef-fdb331aa69c6 |
| Passive tree: JSON source + O(1) Dictionary cache | 36b7700f-d0fb-8108-8f93-c5b51f06e1a7 |
| Party management NPC/location (recruit, dismiss, swap roster) | 3147700f-d0fb-8187-8530-dd486e9eac4b |
| Day/night cycle with sun/moon discs, stars, and moon phases | 31d7700f-d0fb-81ca-8369-d82f8404b36c |
| NPC wandering patrol system (random movement within radius) | 3217700f-d0fb-8128-98dd-dd676430ec81 |
| Sun and global light sources (DirectionalLight3D, day/night feel) | 31c7700f-d0fb-813c-9c09-ea2db648611b |
| Fix NPC/enemy ground positioning (auto-grounding + terrain offset) | 31c7700f-d0fb-81a9-8a92-eb792748e73e |
| Hunter NPC with enemy respawn dialogue action | 33f7700f-d0fb-81e6-923e-def6acd035d4 |
| FF6-style overworld with WASD movement and camera follow | 3147700f-d0fb-8199-84ab-fd7b81806a26 |
| In-game skill tree editor | 3147700f-d0fb-81e3-9f0b-d127387d464f |
| Lake location debug heal (full HP/MP) | 3147700f-d0fb-81a7-acd5-d6fc7fbd5cb6 |
| LocationData system with unlock flags and fast travel | 3147700f-d0fb-8163-9df0-efa02f183795 |
| Multi-part voxel models (split humanoids into articulated limbs with joint pivots) | 3167700f-d0fb-814d-8751-f83f9be095ad |
| Multiple save slots with ring buffer history and auto-save (v5) | 3147700f-d0fb-8193-8014-e7962d0b616b |
| Passive skill tree (gold-based unlocks) | 3147700f-d0fb-8193-aa88-c621abf57896 |
| Procedural walk/idle animations (ModelAnimator) | 3167700f-d0fb-81c4-9b93-d8fa5e1062a5 |
| Replace fixed skill tree gold cost with formula based on total unlocked | 3147700f-d0fb-814a-b361-e4cf3a502314 |
| Camera occlusion system (fade objects blocking player view) | 31d7700f-d0fb-813f-abf0-fc09537f2b9e |
| Save/load system | 3147700f-d0fb-81da-b76d-df2d3a042f5f |
| Perf: MapCache O(n) eviction on every insertion (no fix needed — cache size is 3, O(1) in practice) | 31e7700f-d0fb-8133-8cbf-df15c2ba40a6 |
| Perf: Overworld enemy group queries not cached (no fix needed — event-driven, not per-frame) | 31e7700f-d0fb-81ca-bfff-df054cac4183 |
| Dungeon System Phase 9: Combat integration with environment_type | 3687700f-d0fb-81d3-86f8-e35ba812a11b |
| Dungeon System Phase 10: Event rooms + secret rooms | 3687700f-d0fb-8134-b5dc-d5021fbc4b25 |
| Dungeon System Phase 11: Persistence finalization | 3687700f-d0fb-8141-ba80-dcd703e65ef2 |
| Dungeon System Phase 8: Party navigation + room entry | 3687700f-d0fb-8103-8361-d57ef6d6797b |
| Dungeon System Phase 6: DungeonManager grid refactor | 3687700f-d0fb-81b0-9b20-e78e19024afb |
| Dungeon System Phase 7: Grid map UI | 3687700f-d0fb-812f-9a84-f1418c9cf9d3 |
| Dungeon System Phase 5: Grid data model | 3687700f-d0fb-8144-9f09-c8b4bf0fc975 |
| Dungeon System Phase 4: Cleanup — delete hallway code and data | 3687700f-d0fb-81a8-a5e6-c7fd8878d5e9 |
| Dungeon System Phase 1: Data Foundation (resource types + enums) | 3627700f-d0fb-8163-9b9f-cf01df179f76 |
| Dungeon System Phase 2: DungeonManager autoload + SaveManager integration | 3627700f-d0fb-815e-ba19-ea066d3c868a |
| Dungeon System Phase 3: Dungeon scene shell + camera system | 3627700f-d0fb-813c-8c0c-db03180fe334 |
| Refactor: Replace magic integers in MapData terrain and PassiveNodeData prerequisite_mode with enums | 31e7700f-d0fb-8196-b221-e966fc7f5a49 |

### Canceled
| Name | Notion ID |
|---|---|
| 3D terrain with elevation (hills, cliffs, heightmap support, player/camera adaptation) | 3217700f-d0fb-81cf-9733-ceb9f5de8672 |
| Better water visuals (animated shader, transparency, reflections, waves) | 3217700f-d0fb-8151-b808-ea6b486dcc33 |
| Complex NPC behavior (pathfinding, schedules, interactions, not just circular wandering) | 3217700f-d0fb-8127-92fa-cb86bce17ec3 |
| Dungeon System Phase 4: Hallway walking + room entry navigation (superseded by grid design) | 3627700f-d0fb-817b-bcd2-db26c7cfd1aa |
| Dungeon System Phase 5: Combat room integration (superseded by grid design) | 3627700f-d0fb-811e-9544-ddcf84d4dc3e |
| Dungeon System Phase 6: Event room system — clue, trap, NPC (superseded by grid design) | 3627700f-d0fb-8180-98c0-f720570a021a |
| Dungeon System Phase 7: Interactable object system (superseded by grid design) | 3627700f-d0fb-8119-9c82-e558027d8d1f |
| Dungeon System Phase 8: Investigation system + cross-dungeon unlocks (superseded by grid design) | 3627700f-d0fb-81d9-961a-c59d19cd684e |
| Dungeon System Phase 10: First content — Blackwood House + Mill Cave (content invented without request) | 3627700f-d0fb-81e9-a831-cd9a5371aa06 |
| Dungeon System Phase 11: Procedural layout generator (superseded by grid design) | 3627700f-d0fb-8161-81b9-efd018a62d0d |
| Enemy aggro system (monsters chase player when close enough) | 3217700f-d0fb-8192-8bff-c03350d5630d |
| Fixed map system (editable, different placeable elements from DB) | 3147700f-d0fb-81e1-bb8b-efcc06f8f395 |
| Fog profiles per biome (BiomeFogProfile resource) | 3477700f-d0fb-8117-af69-d4cbe9419154 |
| Modular quest/event trigger system for maps | 3477700f-d0fb-8164-98fb-c6d84fa1396f |
| Placeable fireflies (light at night, invisible during day) | 31e7700f-d0fb-8192-9f97-e4a5945f0c73 |
| Torch and point light sources for caves/dungeons (OmniLight3D with flicker) | 31a7700f-d0fb-8124-97da-dfb58099b239 |
| Voxel Phase 2: VoxelTerrain chunk manager (loading, culling, camera distance) | 3217700f-d0fb-8169-a991-fb61a97e4db2 |
| Voxel Phase 3: VoxelMapData resource and MapLoader integration | 3217700f-d0fb-819e-ad44-c28b33c98060 |
| Voxel Phase 5: Water shader system (animated waves, transparency, reflections) | 3217700f-d0fb-81cf-a027-c0c179306f22 |
| Voxel Phase 6: Terrain texturing (triplanar shader, texture atlas) | 3217700f-d0fb-816b-b49b-cdbe27308f55 |
| Weather system (rain, snow, wind intensity) | 3477700f-d0fb-81a3-a6ec-e1a3cd8b6207 |

## Audio

### Todo
| Name | Notion ID |
|---|---|

### Done
| Name | Notion ID |
|---|---|
| Ambient/environmental sounds on overworld | 3147700f-d0fb-81b4-a552-ddbe7cc4a6bd |
| Audio settings (master, music, SFX volume) in settings menu | 3147700f-d0fb-8120-b141-c71105c35878 |
| Background music for each scene (menu, overworld, battle, menus) | 3147700f-d0fb-815c-9201-ea3e1510d788 |
| Smooth music transitions when switching scenes (crossfade) | 3147700f-d0fb-818f-9658-da34eecfe665 |
| Sound effects for combat (attacks, skills, hits, misses, crits) | 3147700f-d0fb-8139-9a2e-d717663bc021 |
| Sound effects for events (gold earned, item pickup, passive unlocked) | 3147700f-d0fb-814b-9aeb-eaa923296267 |
| Sound effects for UI interactions (clicks, navigation, drag & drop) | 3147700f-d0fb-819d-841c-c48673a23278 |
| Victory and defeat jingles | 3147700f-d0fb-810e-b701-f87c98675251 |

### Canceled
| Name | Notion ID |
|---|---|
| Footstep sounds on overworld (terrain-aware, walk/sprint) | 3217700f-d0fb-8199-b95a-c20479fb2250 |

## Story

### Todo
| Name | Notion ID |
|---|---|
| Story chapter system (chapter tracking + advancement) | 34f7700f-d0fb-81df-af43-e61e325281ea |

### Done
| Name | Notion ID |
|---|---|
| Atalake Part 2 — collapsed tenement + tenant NPC + quest chain | 36d7700f-d0fb-81ce-ab62-ffa22172acd1 |
| Atalake Part 3 — The Youngest Son (east wing boss fight) | 36e7700f-d0fb-81a2-9758-f8c7f9409696 |
| Quest item pocket (key items) | 36c7700f-d0fb-81c8-9fd2-edc2f01f9758 |
| Quest phase system (QuestPhaseData, phase-aware QuestManager, multi-phase quests) | 37a7700f-d0fb-8127-9328-ded6a6a14506 |

### OnHold
| Name | Notion ID |
|---|---|
| Character development (unique abilities, recruitment through story) | 3147700f-d0fb-8117-9a63-d0229a710e9e |
| Cinematic animation system (cutscene keyframes, emotes, camera) | 3167700f-d0fb-8100-81ba-ca342993e653 |
| Multiple endings based on choices | 3147700f-d0fb-810a-a46f-f7665b9547fb |
| Story mode with cutscenes (dialogue boxes, portraits, animations) | 3147700f-d0fb-81e4-ab7f-db0be244f117 |

## Gamepad

### Todo
| Name | Notion ID |
|---|---|
| Full gamepad support (all menus, combat, overworld, inventory) | 3147700f-d0fb-8186-8a07-dc1d01cb7b13 |
| Inventory/stash cursor navigation with stick or d-pad | 3147700f-d0fb-8174-b620-fed634211481 |
| On-screen button prompts (auto-switch keyboard/gamepad glyphs) | 3147700f-d0fb-81a5-b5aa-d3da863465d7 |
| Steam Deck compatibility (16:10, touch input, Steam Input profile) | 3147700f-d0fb-8153-8191-e352b4bd66ba |

## Localisation

### Done
| Name | Notion ID |
|---|---|
| Initial languages: English + French | 3147700f-d0fb-810c-94aa-d524fe8067f5 |
| Integrate Godot TranslationServer (CSV/PO translation files) | 3147700f-d0fb-81c0-ac58-e8680c955a0f |
| Language selector in settings menu (persist across sessions) | 3147700f-d0fb-81dc-b6b5-f6cfe10825c3 |

## QoL

### Todo
| Name | Notion ID |
|---|---|
| Lier les actions move_* à physical_keycode (ZQSD inopérant en AZERTY) | 4057700f-d0fb-81bf-9f5d-f0d2b2815bf8 |
| SceneManager: recover gracefully when a pushed scene fails to load | 3917700f-d0fb-81c8-8ee0-eb8a68008b04 |

### OnHold
| Name | Notion ID |
|---|---|
| Equipment loadout presets | 3147700f-d0fb-81f3-847b-fb6e0c531b16 |

### Done
| Name | Notion ID |
|---|---|
| Batch sell items | 3147700f-d0fb-8156-8cd8-e5ddc36aaa8a |
| Test coverage: scene-path integrity scan + dungeon room flow integration tests | 3917700f-d0fb-8120-983e-f45bf867f372 |
| Set up GUT test framework + starter test suite | 3527700f-d0fb-817d-9963-e83ebe0cfec4 |
| Colorblind-friendly item rarity palette (alternate color scheme in settings) | 31a7700f-d0fb-81eb-b63a-eb24fa14c8ab |
| Persist audio settings across sessions (save/load volumes to disk) | 3217700f-d0fb-811f-8fff-f9cff9730f9a |
| Font size accessibility option in settings | 31a7700f-d0fb-819a-a559-e03b7a9161b8 |
| Battle speed controls | 3147700f-d0fb-81c4-b2e5-d61ae1108830 |
| Equipment comparison tooltips | 3147700f-d0fb-81af-9b15-f99954c257eb |
| Full GDScript warning cleanup (~50+ warnings fixed) | 3147700f-d0fb-8176-bc39-ee92449e85f4 |
| In-game constants/variables editor (live UI tweaking without restart) | 31a7700f-d0fb-811c-892d-de28e42a725f |
| Item sorting and filtering in inventory | 3147700f-d0fb-8104-915f-f271f0b0994f |
| Multiple save slots (5-10) with metadata | 3147700f-d0fb-81a1-a075-f7cb35bbae6f |
| Fix: SaveManager vitals re-clamping uses fragile heuristic (add save version flag) | 31e7700f-d0fb-8107-baaf-d39753948616 |
| Scene stashing and terrain cache for faster transitions | 31d7700f-d0fb-81c9-8e90-cd1dd0ff7d24 |
| Tutorial / onboarding for new mechanics | 3147700f-d0fb-8135-a266-d09ba2607b2a |
| Fix: Missing FileAccess error handling in autoloads (no fix needed — all calls already check null) | 31e7700f-d0fb-81c0-8d5a-c79c08b113ac |
| Fix: TutorialManager global pause can break in-progress UI state (no fix needed — tutorials only fire at scene init) | 31e7700f-d0fb-8192-958c-f2bf8c1e8a83 |
| Perf: DisplayManager font rescaling fires on every Control node add (no fix needed — early-returns at default scale) | 31e7700f-d0fb-8162-99a5-fcacb779cade |
| Perf: QuestManager iterates all quests on every inventory change (no fix needed — <30 lookups, infrequent) | 31e7700f-d0fb-8182-be76-e7b1cf2233ea |
| Refactor: Extract generic database loader helper (deduplicate 6 database autoloads) | 31e7700f-d0fb-812a-8a3b-f4aab2cbb191 |
| Refactor: Move NpcRole enum from npc_data.gd to central Enums.gd | 31e7700f-d0fb-811c-af42-e77b2ce2c5fd |
| Refactor: QuestManager verbose dictionary iteration pattern (unnecessary array copies) | 31e7700f-d0fb-8134-9dff-f377b9855f12 |

## Map Editor

### Todo
| Name | Notion ID |
|---|---|

### Done
| Name | Notion ID |
|---|---|
| Fix npc_editor.gd parse error: DialogueLine/String type mismatch in dialogue lines | 3c27700f-d0fb-81da-be8f-cd5b99f3c1e1 |
| Allow placing map elements at different heights (terrain elevation, ups and downs) | 3217700f-d0fb-8179-bd37-f9a05f13c380 |
| Forest map generator: @tool script with Poisson disk tree placement | 33f7700f-d0fb-8173-bf20-d96a8ad5be1d |
| Poisson disk sampling utility for prop placement | 33f7700f-d0fb-8104-9d49-f0548c2b0a43 |
| Map-to-map transitions (ConnectionMarker, editor tool, save/load) | 31d7700f-d0fb-814c-8757-e57a39153512 |
| MapData, MapElement, MapConnection resource scripts | 3147700f-d0fb-8141-ac6e-ee067a9e7bc3 |
| MapDatabase autoload | 3147700f-d0fb-81ab-a6f4-ea9947b348ff |
| MapLoader runtime (convert MapData to playable scenes) | 3147700f-d0fb-81e7-b2c8-f73d0a9e46fc |

### Canceled
| Name | Notion ID |
|---|---|
| Biome-aware generation system (generalize forest generator) | 3477700f-d0fb-8116-bc02-d46a2df6e9ec |
| Building generator from modular pieces | 3477700f-d0fb-814e-857d-fd99e88f2491 |
| Canvas interaction (select, place, drag, delete) | 3147700f-d0fb-8193-af8b-fdbfba5c26ef |
| Canvas rendering (grid, elements by type, spawn marker) | 3147700f-d0fb-8188-b1f9-cc2fec86fa6b |
| Cave/indoor map generation system | 3477700f-d0fb-819f-b26e-fb4f61a2b7e2 |
| Default overworld map (export current overworld to MapData) | 3147700f-d0fb-813a-ac29-f0090ea6d61b |
| Generator uses PropScatter for MultiMesh vegetation | 3477700f-d0fb-813c-ad3a-cb3a4c327eab |
| Main menu button integration for map editor | 3147700f-d0fb-81e1-93d6-ecc0151abd58 |
| Map editor save/load (ResourceSaver, MapDatabase.reload()) | 3147700f-d0fb-8139-ad92-ef4e504e0dcf |
| Map editor scene layout (.tscn) | 3147700f-d0fb-8132-a958-fa6c3c4904c7 |
| Map encounter editor (place and edit encounters on map) | 3477700f-d0fb-8128-a5ef-e69f30660157 |
| Map list panel (CRUD, search, dirty tracking) | 3147700f-d0fb-8185-baad-fc2ffe8645d7 |
| Property panel (map properties + per-element-type sections) | 3147700f-d0fb-8136-a690-d3203f860d02 |
| Scalable map generator: MultiMesh vegetation + chunk streaming | 3477700f-d0fb-8195-aafa-c8d52f25b7c7 |
| Vegetation density mask for per-vertex prop density control | 3477700f-d0fb-81f4-a05f-fba254810bcd |
| Voxel Phase 4: 3D brush system for map editor (box/sphere, XYZ dimensions) | 3217700f-d0fb-811e-a902-df897ba5c3dd |
| Voxel Phase 7: Map migration tool (convert 1x1 GridMap maps to 0.25 voxel format) | 3217700f-d0fb-8109-9e35-ca0cb7701fa8 |

## Terrain

### Todo
| Name | Notion ID |
|---|---|
| Brancher le kit de blocs sur room_instance (remplacer les murs BoxMesh) | 4057700f-d0fb-81f2-aeb4-e31875d00d58 |
| Répétition visible des blocs : décliner chaque topologie en plusieurs graines | 4057700f-d0fb-81d4-86b3-dd8d0c78985c |
| Restructurer le générateur de kit autour de blocs cubiques de 4 m (6 topologies) | 4047700f-d0fb-81b8-b3c4-cbf2424b4688 |
| Raccordement des pièces du kit : appariement de bords par tuiles de Wang | 4047700f-d0fb-8104-b962-ef02d8fc0bde |
| Cuire la couleur des voxels en texture plutôt qu'en matériaux (UV + lightmaps) | 4047700f-d0fb-81d9-86c5-ed2629a5af7a |
| Protéger les petites pierres de la surérosion dans le générateur de kit | 4047700f-d0fb-8167-896a-f3e49ec40e0e |
| Kit de décor voxel modulaire (murs, sols, plafonds, props) | 4037700f-d0fb-81a8-9558-f20cc9b76cfc |

### Done
| Name | Notion ID |
|---|---|
| Gen Overhaul P2: River system (path tracing, carving, mesh, shader) | 3277700f-d0fb-8132-a2c4-c41aca615eba |
| Phase 9: River system (spline-based water mesh following terrain) | 3227700f-d0fb-816a-97dd-ed8d7f65a52a |
| Phase 1: Chunk streaming manager (load/unload by player distance) | 3227700f-d0fb-8127-bf65-db7872a52844 |
| Phase 1: Heightmap mesh generator (ArrayMesh per chunk) | 3227700f-d0fb-8145-b1df-faf56ae15ef8 |
| Phase 1: HeightmapData resource (chunk size, heights array, splatmap, biome) | 3227700f-d0fb-8165-80aa-d8c3fbe05284 |
| Phase 1: Terrain collision (StaticBody3D per chunk from heightmap) | 3227700f-d0fb-8196-a4d9-d0e0dd363caa |
| Phase 1: Terrain splatmap shader (blend textures by height and slope) | 3227700f-d0fb-817b-980c-cbf23c7c4f5e |
| Phase 2: Import and configure Material-LIB terrain textures | 3227700f-d0fb-819f-8251-d009d1b934dd |
| Phase 2: Terrain LOD system (reduced vertex count for distant chunks) | 3227700f-d0fb-81ac-9441-e04641097f08 |
| Phase 2: Water system - flat bodies (lakes, sea, animated shader) | 3227700f-d0fb-8182-8c86-c16663883c14 |
| Phase 3: Import Stylized Nature MegaKit as scatter props | 3227700f-d0fb-81b8-8e30-e5329077a5d5 |
| Phase 3: MultiMesh prop scattering system (per chunk, biome-aware) | 3227700f-d0fb-812b-9b89-f04f453e4f53 |
| Phase 3: Prop collision (trees/rocks block player, grass/flowers visual only) | 3227700f-d0fb-810e-918a-d9a0d96129b6 |
| Phase 4: Import Medieval Village MegaKit as placeable structure pieces | 3227700f-d0fb-81d3-a8b3-cd34538900c0 |
| Phase 4: Structure placement system (snap to grid, place on heightmap) | 3227700f-d0fb-81d9-80a6-c6dc9602c35f |
| Phase 5: Adapt markers (chests, locations, connections) for heightmap | 3227700f-d0fb-8185-b9db-ff492951836e |
| Phase 5: NavMesh generation per chunk (NPC/enemy pathfinding) | 3227700f-d0fb-81e5-976f-e235443e8c9a |
| Phase 5: New world controller scene (chunk management, element spawning) | 3227700f-d0fb-8143-94aa-d0137d2ac7cd |
| Phase 5: Update NPC markers for NavMesh pathfinding | 3227700f-d0fb-81ed-b8ed-d17d8d361287 |
| Phase 5: Update roaming enemies for NavMesh pathfinding and aggro | 3227700f-d0fb-8109-8e9d-f18cf95eabb7 |
| Phase 6: Battle area zones on heightmap terrain | 3227700f-d0fb-81fa-84d3-e7a49a881e02 |
| Phase 6: Battle background from terrain chunks (replace GridMap builder) | 3227700f-d0fb-81fd-9cc7-ec962da9f6d2 |
| Phase 7: Noise-based heightmap generation (biome profiles) | 3227700f-d0fb-816b-9b01-e82cd05413aa |
| Phase 7: Procedural prop scattering rules (biome-aware placement) | 3227700f-d0fb-814a-bb28-d9d97883f4de |
| Phase 3: Foliage wind shader (vertex displacement on grass/trees) | 3227700f-d0fb-8108-9ccd-c00d25947810 |
| Phase 5: Update player controller (heightmap physics, jump, slope limits) | 3227700f-d0fb-81f5-a948-d55cd90c6d7f |
| Phase 7: Procedural town/village layout generation | 3227700f-d0fb-816b-b892-d6685bd2fc46 |

### Canceled
| Name | Notion ID |
|---|---|
| Phase 8: Battle area and zone definition editor | 3227700f-d0fb-816b-bb25-e448e99b6219 |
| Phase 8: Prop placement and scatter editor | 3227700f-d0fb-8168-8ae4-c9aa49144a25 |
| Phase 8: Structure placement editor | 3227700f-d0fb-81b4-b80b-c711bf16be2d |
| Phase 8: Terrain height painting tool (@tool editor plugin) | 3227700f-d0fb-8156-9136-e1c7e14fe2a8 |
| Phase 8: Terrain splatmap painting tool | 3227700f-d0fb-81c5-b323-fdb4215e8c06 |
| Phase 9: Distant landmark rendering (LOD billboards for far landmarks) | 3227700f-d0fb-8112-8e55-cbece3fb04a2 |

## Cleanup

### Todo
| Name | Notion ID |
|---|---|
| Bug : VoxImporter met tous les modèles .vox en miroir (permutation d'axes) | 4037700f-d0fb-819f-bc7f-d724f092d479 |

### Done
| Name | Notion ID |
|---|---|
| Delete hidden MapEditorButton from main_menu.tscn | 35d7700f-d0fb-8107-bfa1-d72ddbbbff7d |
| Remove 12 dead overworld terrain scripts | 35d7700f-d0fb-818d-aefc-f06cea650764 |
| Remove dead EventBus signals: location_prompt_visible, quest_failed | 35d7700f-d0fb-8115-93a0-c18a40255ef9 |
| Remove dead scenes: test_3d, ortho_test, pause_menu | 35d7700f-d0fb-8113-847e-e25493abfe0f |

## 3D Migration

### Todo
| Name | Notion ID |
|---|---|

### Done
| Name | Notion ID |
|---|---|
| 3D damage popup positioning (Camera3D.unproject_position) | 3157700f-d0fb-81ce-a429-c4b709ed7255 |
| 3D equipment models (weapon props on character hands) | 3157700f-d0fb-8123-8cfc-e54ef7f3c76f |
| Visual equipment system (3D character appearance changes with gear) | 3157700f-d0fb-81e0-8c8b-e175caafef03 |
| 3D project foundation (WorldEnvironment, lighting, renderer, physics layers) | 3157700f-d0fb-81ad-8a3f-d70c0325f9f4 |
| Add model_scene field to CharacterData, EnemyData, NpcData | 3157700f-d0fb-81fc-919d-ddeb8e113937 |
| Create GridMap terrain MeshLibrary (grass, dirt, stone, water blocks) | 3157700f-d0fb-813d-8fea-d3c5a0983843 |
| CSG character model factory (humanoid primitives, color tinting) | 3157700f-d0fb-81ae-a9b9-eee898a9b5d2 |
| Create voxel models for all game objects (characters, enemies, items, world) | 3157700f-d0fb-8109-bb44-c2759d60ceeb |
| Free-rotating orbit camera system (Camera3D, orbit, zoom, pan) | 3157700f-d0fb-813b-8b8a-ff8a95e0b5ad |
| MagicaVoxel import pipeline (.vox models, replace CSG placeholders) | 3157700f-d0fb-810a-88ca-d26a22f357fe |
| Multi-part voxel models (split humanoids into articulated limbs with joint pivots) | 3167700f-d0fb-814d-8751-f83f9be095ad |
| Procedural attack animations (slash, thrust, bash per weapon type) | 3167700f-d0fb-81eb-ac24-c3a121c9bc8f |
| Procedural walk/idle animations (ModelAnimator) | 3167700f-d0fb-81c4-9b93-d8fa5e1062a5 |
| Port battle scene to 3D (Node3D BattleWorld, Camera3D, CSG models) | 3157700f-d0fb-816a-9d4f-e013c03f2468 |
| Port markers to 3D (location, NPC, enemy, encounter zones) | 3157700f-d0fb-81fb-adc8-f1ecc9017a4d |
| Port overworld to 3D (Node3D, GridMap, CharacterBody3D) | 3157700f-d0fb-8103-997e-f8eba4f96720 |
| Replace 2D world objects with 3D CSG meshes (trees, rocks, bushes) | 3157700f-d0fb-81d6-9716-f728b10176d4 |
