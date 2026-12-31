# Panels under the menus, breaking up into cubes

- **Decided by**: Thomas, 2026-12-31, after trials on the quests page; details by Claude
- **Status**: applies

## Context

Thomas likes to see the campfire and the heroes behind the menus, but the zones were
not clear enough, on the quests page first. He asked for real panels over the scene,
without hiding it.

## Options

1. Two floating panels with cut corners, the camp all around.
2. Two panels coming from the sides, whose inner edge follows the curve of the texts.

## Decision

The second one, with an edge that breaks up into cubes like the end of a brush stroke,
only more so.

- One component for every menu: `CampPanel`. It slides from one page to the next.
- The scene keeps its full light between or beside the panels, and the camera frames
  the squad in that gap (`CampStage.BETWEEN`).
- The loose cubes drift slowly and never cover a text.

## Consequences

- This completes [the camp](2026-12-23-camp-ui.md), whose texts lay on the scene with
  only a side shade: a zone now has a visible limit, still without a frame.
- The fight menu, the dungeon rooms and the dialogues do not change.
