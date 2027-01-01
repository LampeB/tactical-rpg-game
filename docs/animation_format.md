# Pose animation clips (`data/animations/*.json`)

Keyframed animations for rigid-part models (VoxelGen bodies, and any model whose parts
use the battle names). Played by `PoseAnimPlayer` (`scripts/utils/pose_anim_player.gd`),
checked with the preview tool (`tools/anim_preview/`).

## File

```json
{
  "name": "example",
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
- `loop`: the clip cycles. `hold`: it keeps its last pose at the end (`death`: the body
  stays on the ground) instead of going back to rest.
- `hip_height`: height of the hips of the body the clip was made for; `root` is scaled to
  the hips of the model. Without it, `root` is used as written.
- `shape`: `[wide, high, deep, lean to the left, lean forward]` stretches the `Body` part (the
  slime); 1 is its size at rest, a lean is metres per metre of height.
- `events`: named times. The player emits `event_fired(name)`; the preview marks them.

## Animation maker

`tools/anim_maker/` makes a clip from a sketch (`tools/anim_maker/sketches/*.json`): where the
fists, the feet and the eyes are, at a few moments. It bends the elbows and the knees, and
physics fills in between:

- each point follows its goal with a spring of its own weight (`SPRINGS`): the trunk gathers
  itself before a move, the arms overshoot and settle;
- the hips go where the weight of the body falls between the feet as asked (`weight`: 0 on the
  right foot, 1 on the left one), and on the foot that stays when the other one steps;
- a foot on the ground does not slide; two feet that get a new place in the same key go one after the other;
- the weight leaves a foot before that foot lifts;
- nothing goes through the body: at each picture, `body_check.gd` compares the arms, the bow
  string and the arrow with the head, the neck, the trunk and the legs (boxes with round corners),
  and the arms, the string and the arrow with each other; what enters is pushed out, and the push
  comes and goes softly;
- `kicks` push a point at a moment, in metres or degrees per second (the recoil of a shot); not the feet.

```
godot --headless --path . -s res://tools/anim_maker/anim_maker.gd -- --sketch=bow_shot
```

It writes the clip and says what is wrong with it: a goal too far for a limb, a weight off the
feet, a part still inside another one, a bow that is not upright. A test of the clip, with the
arrow from the quiver on, refuses what is deeper than 6 mm, or 35 mm for the upper arm that lies
on the chest. An arm two centimetres short for an instant does not show. Then look at the contact
sheet ([preview](#preview)), change the sketch, and start again.

A sketch has a `name`, a `body` (its `.glb`), a `length`, `events`, `keys`, and if need be `kicks`
and `string` (`from` and `to`, two events; `hand`; `brace`, metres from the fist on the bow to the
string at rest; `rest`, how far over the fist the arrow lies, the same as `BowString.ARROW_REST`).
A key has a time `t`, an `ease` as in a clip, and gives only what changes; between two keys that
give it, a point goes from one to the other. A foot leaves at the key just before the one that
gives its new place; when both feet get one in the same key, the right one goes first, the left
one after. Points are in metres in front of the body (x to its left, z forward), for the body
named in the sketch.

| In a key | |
|---|---|
| `LeftFist`, `RightFist` | centre of the fist |
| `LeftAim`, `RightAim` | the way the knuckles point; `null`: along the forearm |
| `LeftElbow`, `RightElbow` | the way the elbow points; `null`: down and back |
| `LeftFoot`, `RightFoot` | `[x, z, turn]` on the ground; `null`: its place at rest |
| `hips_turn`, `chest_turn` | lean forward, turn to the left, tilt, in degrees; the chest's come on top |
| `crouch`, `weight`, `look` | how low the hips are, which foot carries, the point looked at |
| `draw` | how far a string is drawn; `string` says which hand holds it, between two events |

`bow_shot` is the first clip made this way. It is not used in the battles yet. `BowString`
(`scripts/utils/bow_string.gd`) bends the bow: its limbs and the halves of its string are parts of
their own in `bow.glb` and `longbow.glb`. The bow is a little turned in the hand, so that its
string stays on the inner side of the forearm. `BowShot` (`scripts/utils/bow_shot.gd`) plays what
goes with the clip: the string, the arrow from the quiver to its flight, and the hand that draws,
two fingers on the string (`StringHand`, node `hook_r` of the heroes, hidden otherwise). The
quiver is on the right hip, where the hand reaches it without passing by the head.

Before the battles use it: the check holds for the `body` of the sketch, Vex, with the short bow.
On Lyra the hand enters the head, on Kael the arm enters the chest, and the string of the longbow
enters a thigh, so each needs its own clip or its own push; and the string hand has no gloves.

### Beasts

A sketch whose body is a beast goes to `beast_maker.gd`, with the same command. It has a `name`, a
`body`, a `length`, `loop` or `hold`, `events`, and:

| In a sketch | |
|---|---|
| `keys` | poses at moments: `at` (the body moves, metres), a part by its name (degrees), `shape` and `lean`, `feet` (places from rest, `[x, y, z, tilt]`, by the name of a foot or the start of it: `Front`, `Left1`), `limp` (1: the legs go with the body, not with the ground), `curl` (the legs fold) |
| `waves` | what comes back at each turn, on top of the keys: `[x, y, z, times per clip, share of a turn it is late by, how sharp]`; the wings, the breath, the back of a gallop |
| `gait` | the legs of a walk or a run: `stride` (metres covered with a foot on the ground), `duty` (share of the step on the ground), `lift`, `heel` and `curl` (tilts of the foot), `late` (share of a step each foot is late by) |

Each part follows its keys with a spring of its own weight (`SPRINGS`); the tail, the abdomen and
the top of the slime hang from the body and are dragged by its moves (`HANGING`); the knees bend so
that each foot is where the gait or the key asks. The report says when a leg is too short: in a
gallop or a leap the foot then leaves the ground, which is what one wants. The tests refuse a part
that enters the ground by more than 4 cm and a foot that slips in a walk.

## Clips of the library

Most humanoid clips come from the Universal Animation Library 1 and 2 (Standard) by
Quaternius, CC0: [quaternius.com](https://quaternius.com). `tools/convert_animations.gd`
converts them, 30 keys per second; its `CLIPS` table says which library clip gives
which game clip, and at what time its events are. The library itself is not in the
repository. To add or change a clip, edit the table and run:

```
godot --headless --path . -s res://tools/convert_animations.gd -- \
    --library=<folder with UAL1_Standard.fbx and UAL2_Standard.fbx> [--only=cast,hurt]
```

| Clip | Used for |
|---|---|
| `run` | the run to the target and back |
| `attack_slash`, `attack_slash_back` | a blow; they alternate when a skill strikes several times |
| `attack_heavy` | a blow with a mace or a shield |
| `cast` | a spell; it leaves on `release`, the arm comes back meanwhile |
| `defend` | choosing Defend |
| `hurt` | taking a blow |
| `death`, `stand_up` | falling, and getting up when healed |
| `stance_melee`, `stance_spell`, `stance_guard` | ready poses in the menu |

`stance_bow` is hand-made: the library has no bow. `bow_shot` and the clips of the beasts come from the [animation maker](#animation-maker).

## Parts

`Hip, Chest, Neck, Head, LeftArm, LeftForearm, LeftHand, RightArm, RightForearm,
RightHand, LeftThigh, LeftLeg, LeftFoot, RightThigh, RightLeg, RightFoot`.

### Beasts

`VoxelGenModel.prepare` renames the parts of a beast (`BEAST_PART_NAMES`) and sets the model meta
`rig` (`humanoid` for bodies):

| Rig | Beast | Parts |
|---|---|---|
| `quadruped` | wolf | `Body, Rump, Neck, Head, Jaw, Tail, TailTip`, and for each leg (`FrontLeft`, `FrontRight`, `BackLeft`, `BackRight`) `...Leg, ...Shin, ...Foot` |
| `bat` | bat | `Body, Head`, and for each side `...Wing, ...WingMid, ...WingTip` |
| `spider` | spider | `Body, Abdomen, Fangs`, and eight legs `LeftLeg1, LeftShin1` ... `RightLeg4, RightShin4`, counted from the front |
| `slime` | slime | `Body, Tip` |

Angles are from the rest pose. x > 0 dips the nose, opens the jaw and lifts the tail; a leg goes
forward with x < 0; z > 0 lifts the left wing, z < 0 the right one. A `joint_*` node under a part is
a ball of the same voxels, hidden just under the surface: it fills the gap of a bent joint.

The battle asks for clips by their humanoid name; `PoseAnimPlayer.rig_clip(model, name)` gives the
clip of the rig (`PoseAnimPlayer.BEAST_CLIPS`):

| Humanoid clip | Beast clip |
|---|---|
| `idle`, `stance_melee`, `stance_guard` | `<rig>_idle` |
| `walk` | `<rig>_walk`; the bat and the slime have none and use `<rig>_run` |
| `run` | `<rig>_run` |
| `attack_slash`, `attack_slash_back`, `attack_heavy` | `<rig>_bite`, which lands on `hit` |
| `hurt`, `death` | `<rig>_hurt`, `<rig>_death` |

A name without a version for beasts (spells, bow) plays nothing. A model of no known rig gets
`creature`: `rig_clip` returns "" for every clip, so it runs with a walk cycle and strikes with a
body lunge ([melee rush](#melee-rush-cinematic-attack)). Between two actions `ModelAnimator` plays
the idle and walk clips of a beast, each starting somewhere else in its clip so that a pack does
not move as one; an action goes on from the pose the beast is in.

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

A bow with its string, the quiver, an arrow and the string hand: `--bow` (or `--bow=longbow`), for a clip with the events
`grab`, `nock` and `release`.

A beast: `--anim=quadruped_bite --model=res://assets/voxelgen/enemies/wolf.glb`.

Writes `<anim>_sheet.png`: side view (top) and three-quarter view (bottom), one column per
sampled time plus one per event. Video: add `--write-movie out.avi --fixed-fps 30` before
`--` and `--play [--view=0|1]` after it.

`data/animations/calibrate.json` raises each limb in turn: use it to check a new model.

## In battle

`battle_sprite.gd` plays the clips above on models that have the `pose_rig` meta. A clip
starts from the pose the body is in. The old tween animations stay for the models without
clips and for shooting. Nothing waits for `hurt` or `stand_up`: the next action
takes over.

A fighter struck down while attacking ends the move first: a hero falls once back in
place, an enemy falls where it is. A dead enemy fades once it
is on the ground; a creature without a `death` clip fades at once.

## Melee rush (cinematic attack)

For a blow that needs contact (basic attack, physical skill on one enemy), the fighter
runs to its target (`BattleSprite.rush_attack`, `run` clip), strikes (one of the attack clips),
and runs back. Models without these clips use their walk cycle and a body lunge. The damage, popups and hurt reaction are applied on the `hit` event of the slash
(`attack_hit` signal), not after the animation. `AttackCinematic`
(`scenes/battle/attack_cinematic.gd`) drives the camera meanwhile: over-the-shoulder
chase, a shot of the blow picked so that no other combatant blocks it, a short hitstop
and shake on the hit, then it follows the attacker back.

## Changelog

- **2027-01-01** — the beasts: joints, rigs `bat`, `spider`, `slime`, `beast_maker.gd`, `shape`; their idle, run, bite, hurt and death. `quadruped_stance` gave way to `quadruped_idle`.
- **2026-12-31** — animation maker, `bow_shot`, bows that bend; nothing goes through the body, `BowShot`, the string hand and the quiver.
- **2026-12-24** — clips of the Universal Animation Library, `hold`, `hip_height`, `tools/convert_animations.gd`.
- **2026-12-24** — enemies and models without clips also run to their target.
- **2026-12-20** — four-legged rigs: quadruped part names, `rig` meta, `rig_clip` and the wolf clips (`quadruped_run`, `quadruped_bite`, `quadruped_stance`).
