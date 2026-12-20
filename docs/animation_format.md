# Pose animation clips (`data/animations/*.json`)

Keyframed animations for rigid-part models (VoxelGen bodies, and any model whose parts
use the battle names). Played by `PoseAnimPlayer` (`scripts/utils/pose_anim_player.gd`),
checked with the preview tool (`tools/anim_preview/`).

## File

```json
{
  "name": "attack_slash",
  "length": 1.3,
  "events": {"hit": 0.56},
  "keys": [
    {"t": 0.0, "pose": {}},
    {"t": 0.36, "ease": "out", "root": [0, -0.05, -0.08],
     "pose": {"Chest": [8, -14, 0], "RightArm": [-150, 0, -25], "RightForearm": [-50, 0, 0]}},
    {"t": 1.3, "pose": {}}
  ]
}
```

- `keys`: key poses in time order. A part that a key leaves out is at its rest pose in
  that key, so `{"pose": {}}` is the rest pose.
- Angles: Euler degrees `[x, y, z]` from rest, Godot order (YXZ).
- `root`: moves the whole model, metres in model space (x side, y up, z forward).
- `ease`: shape of the segment that ends at this key: `linear`, `in` (accelerates, for
  strikes), `out` (decelerates, for wind-ups), `inout` (default).
- `events`: named times. The player emits `event_fired(name)`; the preview marks them.

## Parts

`Hip, Chest, Neck, Head, LeftArm, LeftForearm, LeftHand, RightArm, RightForearm,
RightHand, LeftThigh, LeftLeg, LeftFoot, RightThigh, RightLeg, RightFoot`.

## Conventions (model faces +Z, Y up)

Arm and leg angles are measured from the limb hanging **straight down**, whatever the
model's rest pose (VoxelGen bodies rest in an A-pose, arms about 35 degrees out). The
player corrects for it, so a clip works on any body.

| Part | x | y | z |
|---|---|---|---|
| Arm, thigh | < 0 forward (-90 = straight ahead, -180 = overhead), > 0 back | twist | right side: < 0 out; left side: > 0 out |
| Forearm | < 0 bends the elbow | twist | |
| Lower leg | > 0 bends the knee | | |
| Hand | > 0 tips a held blade down | | |
| Hip, Chest, Head | > 0 leans forward | > 0 turns to the character's left | tilt |

A weapon held in `RightHandAttach` (added by `PoseAnimPlayer.add_hand_attach`) points
forward when the arm hangs; the blade direction is about the sum of the arm, forearm
and hand x angles (-90 = up, 0 = forward, +90 = down).

## Preview

```
godot --path . res://tools/anim_preview/anim_preview.tscn -- --anim=attack_slash \
    --model=../VoxelGen/godot/assets/innkeeper.glb --sword --out=build/anim
```

Writes `<anim>_sheet.png`: side view (top) and three-quarter view (bottom), one column per
sampled time plus one per event. Video: add `--write-movie out.avi --fixed-fps 30` before
`--` and `--play [--view=0|1]` after it.

`data/animations/calibrate.json` raises each limb in turn: use it to check a new model.

## In battle

`battle_sprite.gd` plays a clip for an attack when the model has the `pose_rig` meta and
the clip exists (`attack_slash` for sword, axe, dagger and bash for now). Otherwise the
old tween animations run.

## Melee rush (cinematic attack)

For a basic attack, a sprite whose `can_rush_attack()` is true (pose rig + `run` and
`attack_slash` clips) runs to its target (`BattleSprite.rush_attack`), slashes, and runs
back. The damage, popups and hurt reaction are applied on the `hit` event of the slash
(`attack_hit` signal), not after the animation. `AttackCinematic`
(`scenes/battle/attack_cinematic.gd`) drives the camera meanwhile: over-the-shoulder
chase, a shot of the blow picked so that no other combatant blocks it, a short hitstop
and shake on the hit, then it follows the attacker back.
