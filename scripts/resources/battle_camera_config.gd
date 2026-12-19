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
