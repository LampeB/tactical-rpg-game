class_name BattleCameraConfig
extends Resource
## Collection of camera angle presets for each battle state/action.
## Edit in inspector or via the BattleCameraPreview scene.

@export_group("States")
@export var home: BattleCameraPreset            ## Default idle / enemy turn
@export var player_turn: BattleCameraPreset     ## When a player's turn starts
@export var victory: BattleCameraPreset         ## Victory state
@export var defeat: BattleCameraPreset          ## Defeat state

@export_group("Actions")
@export var attack: BattleCameraPreset          ## After choosing Attack
@export var skill: BattleCameraPreset           ## After choosing Skill
@export var item: BattleCameraPreset            ## After choosing Item
@export var defend: BattleCameraPreset          ## After choosing Defend
@export var flee: BattleCameraPreset            ## After choosing Flee

@export_group("Menu & targeting")
@export var preview_on_hover: bool = true       ## Hovering a menu action previews its camera angle
@export var target_select: BattleCameraPreset   ## Over the attacker's shoulder while picking a target (anchored on the attacker)
@export var target_focus: BattleCameraPreset    ## Hovering a single enemy target (anchored on that enemy)
@export var ally_focus: BattleCameraPreset      ## Hovering a single ally target (anchored on that ally)

@export_group("Action sequence")
## Shots played while an attack, skill or item resolves: attacker, projectile flight, impact.
## Offsets are written for a player acting on an enemy; they are mirrored on X when
## the attacker (windup, travel) or the target (impact) is on the other side.
@export var action_sequence_enabled: bool = true
@export var enemy_turns_use_sequence: bool = true  ## Also play the shots on enemy turns
@export var action_windup: BattleCameraPreset   ## On the attacker while it winds up (anchored on the attacker)
@export var action_travel: BattleCameraPreset   ## Side view while a projectile flies (anchored on the attacker)
@export var action_impact: BattleCameraPreset   ## On a single target at impact (anchored on the target)
@export var action_impact_area: BattleCameraPreset  ## Area actions at impact (anchored on the arena center)
@export var windup_lead: float = 0.2  ## Seconds the camera gets before the attack animation starts
@export var impact_hold: float = 0.4  ## Seconds to hold the impact shot after the reactions
@export var enemy_windup_hold: float = 0.7  ## Enemy turns: seconds the side shot holds before the attack plays
