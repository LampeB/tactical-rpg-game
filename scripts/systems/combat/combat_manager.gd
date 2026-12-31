class_name CombatManager
extends RefCounted
## Manages turn-based combat logic: turn order, action execution, win/lose.
## Pure logic — no UI. Emits signals for the battle scene to react to.
## NOTE: Cannot reference autoloads (EventBus, GameManager) because class_name
## scripts compile before autoloads are registered. Battle scene bridges to autoloads.

signal turn_ready(entity: CombatEntity)
signal action_resolved(results: Dictionary)
signal combat_finished(victory: bool)
signal status_ticked(entity: CombatEntity, damage: int, status_name: String)
signal entity_died(entity: CombatEntity)
signal counter_attacked(defender: CombatEntity, attacker: CombatEntity, result: Dictionary)  ## Before entity_died
signal log_message(text: String, color: Color)

var encounter: EncounterData
var all_entities: Array[CombatEntity] = []
var player_entities: Array[CombatEntity] = []
var enemy_entities: Array[CombatEntity] = []
var turn_order: Array[CombatEntity] = []
var current_entity: CombatEntity = null
var is_combat_active: bool = false
var round_number: int = 0  ## 0 during the first round; a round ends when everyone alive has played
var _waiting_this_round: Array[CombatEntity] = []  ## Still to play in the current round
var gold_earned: int = 0  ## Set on victory for the scene to read
var player_fled: bool = false  ## True when the player chose to flee (not a defeat)


func start_combat(
	encounter_data: EncounterData,
	party_entities: Array,
	enemy_list: Array,
) -> void:
	encounter = encounter_data
	player_entities.assign(party_entities)
	enemy_entities.assign(enemy_list)
	all_entities.clear()
	all_entities.append_array(player_entities)
	all_entities.append_array(enemy_entities)
	is_combat_active = true
	round_number = 0
	_waiting_this_round.assign(all_entities)
	log_message.emit("[INIT] Players: %d, Enemies: %d" % [player_entities.size(), enemy_entities.size()], Color.WHITE)
	for i in range(player_entities.size()):
		var e: CombatEntity = player_entities[i]
		log_message.emit("[INIT]   Player: %s — HP:%d/%d MP:%d/%d SPD:%.0f ATK:%.0f DEF:%.0f" % [e.entity_name, e.current_hp, e.max_hp, e.current_mp, e.max_mp, e.get_effective_stat(Enums.Stat.SPEED), e.get_effective_stat(Enums.Stat.PHYSICAL_ATTACK), e.get_effective_stat(Enums.Stat.PHYSICAL_DEFENSE)], Color.WHITE)
	for i in range(enemy_entities.size()):
		var e: CombatEntity = enemy_entities[i]
		log_message.emit("[INIT]   Enemy: %s — HP:%d/%d SPD:%.0f ATK:%.0f DEF:%.0f" % [e.entity_name, e.current_hp, e.max_hp, e.get_effective_stat(Enums.Stat.SPEED), e.get_effective_stat(Enums.Stat.PHYSICAL_ATTACK), e.get_effective_stat(Enums.Stat.PHYSICAL_DEFENSE)], Color.WHITE)
	# Apply start_shield passive to entities that have it
	for i in range(player_entities.size()):
		var e: CombatEntity = player_entities[i]
		if e.has_passive_effect(PassiveEffects.START_SHIELD):
			e.shield_hp = PassiveEffects.START_SHIELD_AMOUNT
			log_message.emit("%s gains a shield (15 HP)!" % e.entity_name, Color(0.4, 0.8, 1.0))
	
	_build_turn_order()
	log_message.emit("Battle started: %s" % encounter.display_name, Color.WHITE)


func _build_turn_order() -> void:
	# Initialize time_until_turn for all entities
	# Faster characters have lower time increments, so they act more frequently
	var is_round_one: bool = (round_number == 0)
	for i in range(all_entities.size()):
		var entity: CombatEntity = all_entities[i]
		if not entity.is_dead:
			# First turn setup
			if entity.time_until_turn == 0.0:
				var speed: float = entity.get_effective_stat(Enums.Stat.SPEED)
				# First strike passive grants immediate first turn
				if is_round_one and entity.has_passive_effect(PassiveEffects.FIRST_STRIKE):
					entity.time_until_turn = 0.0
				else:
					# Random initial offset (0-50% of normal turn time) for variety
					entity.time_until_turn = randf_range(0.0, Constants.TURN_TIME_BASE / 2.0 / speed)

	# Build initial turn order (just for logging)
	turn_order.clear()
	for i in range(all_entities.size()):
		var entity: CombatEntity = all_entities[i]
		if not entity.is_dead:
			turn_order.append(entity)
	turn_order.sort_custom(func(a: CombatEntity, b: CombatEntity) -> bool:
		return a.time_until_turn < b.time_until_turn
	)
	var order_names: String = ", ".join(turn_order.map(func(e: CombatEntity) -> String: return "%s(%.0f,t=%.1f)" % [e.entity_name, e.get_effective_stat(Enums.Stat.SPEED), e.time_until_turn]))
	log_message.emit("[TURN ORDER] Initial: %s" % order_names, Color(0.6, 0.6, 0.6))


func advance_turn() -> void:
	# Loop instead of recursion to prevent stack overflow when skipping many entities
	while is_combat_active:
		# Find entity with lowest time_until_turn (who goes next)
		var next_entity: CombatEntity = null
		var min_time: float = INF
		for i in range(all_entities.size()):
			var entity: CombatEntity = all_entities[i]
			if not entity.is_dead and entity.time_until_turn < min_time:
				min_time = entity.time_until_turn
				next_entity = entity

		if not next_entity:
			log_message.emit("[TURN] No more entities can act!", Color(0.6, 0.6, 0.6))
			return

		current_entity = next_entity

		_count_round(current_entity)

		log_message.emit("[TURN] %s's turn (time=%.1f, HP:%d/%d)" % [current_entity.entity_name, current_entity.time_until_turn, current_entity.current_hp, current_entity.max_hp], Color(0.6, 0.6, 0.6))

		# Skip dead entities
		if current_entity.is_dead:
			log_message.emit("[TURN] %s is dead, skipping" % current_entity.entity_name, Color(0.6, 0.6, 0.6))
			continue

		# Tick status effects at turn start
		if not current_entity.status_effects.is_empty():
			log_message.emit("[STATUS] Ticking %d status(es) on %s" % [current_entity.status_effects.size(), current_entity.entity_name], Color(0.6, 0.6, 0.6))
		_tick_statuses(current_entity)

		# Tick gem-based status effects (Burn, Poisoned, Chilled, Shocked)
		if not current_entity.active_gem_status_effects.is_empty():
			log_message.emit("[GEM STATUS] Ticking %d gem effect(s) on %s" % [current_entity.active_gem_status_effects.size(), current_entity.entity_name], Color(0.6, 0.6, 0.6))
			current_entity.process_gem_status_effects()

		# Check if entity died from status tick
		if current_entity.is_dead:
			log_message.emit("[TURN] %s died from status effects" % current_entity.entity_name, Color(0.6, 0.6, 0.6))
			entity_died.emit(current_entity)
			_check_combat_end()
			continue

		# Clear defending flag (lasts one round)
		if current_entity.is_defending:
			log_message.emit("[TURN] %s defend stance cleared" % current_entity.entity_name, Color(0.6, 0.6, 0.6))
		current_entity.is_defending = false

		# Reset block to equipment base (Slay the Spire style — block doesn't carry over)
		current_entity.reset_block()

		# Tick cooldowns
		current_entity.tick_cooldowns()

		# Check if entity can act (stun, etc.)
		if not current_entity.can_act():
			log_message.emit("%s is unable to act!" % current_entity.entity_name, Color(1.0, 0.6, 0.2))
			_increment_turn_time(current_entity)
			continue

		# Check Shocked status — chance to skip turn entirely
		var shocked_effect: StatusEffect = current_entity.get_gem_status_effect(Enums.StatusEffectType.SHOCKED)
		if shocked_effect and shocked_effect.skip_turn_chance > 0.0:
			if randf() < shocked_effect.skip_turn_chance:
				log_message.emit("%s is paralyzed by shock and can't move!" % current_entity.entity_name, Color(1.0, 0.6, 0.2))
				_increment_turn_time(current_entity)
				continue

		log_message.emit("[TURN] Emitting turn_ready for %s (is_player=%s)" % [current_entity.entity_name, str(current_entity.is_player)], Color(0.6, 0.6, 0.6))
		turn_ready.emit(current_entity)
		return


func _count_round(acting: CombatEntity) -> void:
	_waiting_this_round.assign(_waiting_this_round.filter(
		func(entity: CombatEntity) -> bool: return not entity.is_dead))
	if _waiting_this_round.is_empty():
		round_number += 1
		_waiting_this_round.assign(get_alive_players() + get_alive_enemies())
	_waiting_this_round.erase(acting)


func execute_attack(source: CombatEntity, target: CombatEntity, weapon: ItemData = null) -> Dictionary:
	log_message.emit("[ACTION] %s → Attack → %s (target HP:%d/%d, defending:%s)" % [source.entity_name, target.entity_name, target.current_hp, target.max_hp, str(target.is_defending)], Color(0.6, 0.6, 0.6))

	_increment_turn_time(source)

	# First-hit evasion (guaranteed dodge, once per battle)
	if not target.first_hit_evasion_used and target.has_passive_effect(PassiveEffects.FIRST_HIT_EVASION):
		target.first_hit_evasion_used = true
		log_message.emit("%s's shadow cloak deflects %s's attack!" % [target.entity_name, source.entity_name], Color(0.4, 0.9, 1.0))
		var dodge_result: Dictionary = {
			"source": source, "target": target,
			"action_type": Enums.CombatAction.ATTACK,
			"actual_damage": 0, "dodged": true,
		}
		action_resolved.emit(dodge_result)
		return dodge_result

	# Evasion check
	if target.has_passive_effect(PassiveEffects.EVASION):
		if randf() < PassiveEffects.EVASION_CHANCE:
			log_message.emit("%s dodges %s's attack!" % [target.entity_name, source.entity_name], Color(0.4, 0.9, 1.0))
			var dodge_result: Dictionary = {
				"source": source, "target": target,
				"action_type": Enums.CombatAction.ATTACK,
				"actual_damage": 0, "dodged": true,
			}
			action_resolved.emit(dodge_result)
			return dodge_result

	# Calculate and apply primary damage
	var result: Dictionary = DamageCalculator.calculate_basic_attack(source, target, weapon)

	# Execute threshold — bonus damage to low-HP targets
	if source.has_passive_effect(PassiveEffects.EXECUTE_THRESHOLD):
		var hp_pct: float = float(target.current_hp) / float(maxi(target.max_hp, 1))
		if hp_pct <= PassiveEffects.EXECUTE_THRESHOLD_HP_PERCENT:
			result.amount = int(float(result.amount) * PassiveEffects.EXECUTE_BONUS_DAMAGE)
			log_message.emit("%s senses weakness — execute bonus!" % source.entity_name, Color(1.0, 0.2, 0.2))

	var dmg_type: int = result.get("damage_type", Enums.DamageType.PHYSICAL)
	log_message.emit("[DAMAGE] Calculated: %d, crit: %s, type: %s" % [result.amount, str(result.is_crit), Enums.get_damage_type_name(dmg_type as Enums.DamageType)], Color(0.6, 0.6, 0.6))
	var target_was_alive: bool = not target.is_dead
	var actual: int = target.take_damage(result.amount, dmg_type as Enums.DamageType)
	result["actual_damage"] = actual
	result["target"] = target
	result["source"] = source
	result["action_type"] = Enums.CombatAction.ATTACK

	var crit_text: String = " (CRITICAL!)" if result.is_crit else ""
	log_message.emit(
		"%s attacks %s for %d damage%s" % [source.entity_name, target.entity_name, actual, crit_text],
		Color(1.0, 0.3, 0.3) if result.is_crit else Color.WHITE,
	)

	# Auto-revive detection
	if not target.is_dead and target.auto_revive_used and target.current_hp > 0 and actual >= result.amount:
		log_message.emit("%s survives a lethal blow and revives at %d HP!" % [target.entity_name, target.current_hp], Color(1.0, 0.84, 0.0))

	# Secondary effects
	result["splash_results"] = _apply_aoe_splash(source, target)
	_apply_status_procs(source, target, result, actual, target_was_alive)
	_apply_post_attack_effects(source, target, result, actual)

	# Multi-hit from item (extra hits at reduced damage)
	var extra_hits: int = source.get_extra_hit_count()
	if extra_hits > 0 and not target.is_dead and actual > 0:
		var fraction: float = source.get_extra_hit_damage_fraction()
		for _hit in range(extra_hits):
			if target.is_dead:
				break
			var extra_dmg: Dictionary = DamageCalculator.calculate_basic_attack(source, target)
			var extra_type: int = extra_dmg.get("damage_type", Enums.DamageType.PHYSICAL)
			var reduced: int = maxi(int(float(extra_dmg.amount) * fraction), 1)
			var extra_actual: int = target.take_damage(reduced, extra_type as Enums.DamageType)
			actual += extra_actual
			result["actual_damage"] = actual
			log_message.emit(
				"%s strikes again for %d damage!" % [source.entity_name, extra_actual],
				Color(1.0, 0.7, 0.3),
			)

	if target.is_dead:
		log_message.emit("%s has been defeated!" % target.entity_name, Color(1.0, 0.5, 0.5))
		entity_died.emit(target)
		_apply_on_kill_effects(source, target)

	# On-kill effects for AoE splash kills
	var splash_results: Array = result.get("splash_results", [])
	for sr_idx in range(splash_results.size()):
		var sr: Dictionary = splash_results[sr_idx]
		var splash_tgt: CombatEntity = sr.target
		if splash_tgt.is_dead:
			_apply_on_kill_effects(source, splash_tgt)

	# Counter-attack
	if actual > 0 and target.has_passive_effect(PassiveEffects.COUNTER_ATTACK) and not target.is_dead and not source.is_dead:
		if randf() < PassiveEffects.COUNTER_CHANCE:
			var counter_result: Dictionary = DamageCalculator.calculate_basic_attack(target, source)
			var counter_type: int = counter_result.get("damage_type", Enums.DamageType.PHYSICAL)
			var counter_dmg: int = source.take_damage(counter_result.amount, counter_type as Enums.DamageType)
			counter_result["actual_damage"] = counter_dmg
			counter_attacked.emit(target, source, counter_result)
			log_message.emit("%s counter-attacks for %d damage!" % [target.entity_name, counter_dmg], Color(1.0, 0.7, 0.3))
			if source.is_dead:
				log_message.emit("%s has been defeated by counter-attack!" % source.entity_name, Color(1.0, 0.5, 0.5))
				entity_died.emit(source)

	action_resolved.emit(result)
	_check_combat_end()
	return result


func _apply_aoe_splash(source: CombatEntity, primary_target: CombatEntity) -> Array:
	## Splash damage to all other enemies when source has force_aoe.
	var splash_results: Array = []
	if not source.is_player or (not source.has_force_aoe() and not source.has_innate_force_aoe()):
		return splash_results

	log_message.emit("[AOE] %s has force_aoe — splashing to all enemies!" % source.entity_name, Color(1.0, 0.6, 0.2))
	var splash_targets: Array = get_alive_enemies()
	for s_i in range(splash_targets.size()):
		var splash_target: CombatEntity = splash_targets[s_i]
		if splash_target == primary_target or splash_target.is_dead:
			continue
		var splash_dmg: Dictionary = DamageCalculator.calculate_basic_attack(source, splash_target)
		var splash_type: int = splash_dmg.get("damage_type", Enums.DamageType.PHYSICAL)
		var splash_actual: int = splash_target.take_damage(splash_dmg.amount, splash_type as Enums.DamageType)
		log_message.emit(
			"  Explosive splash hits %s for %d damage!" % [splash_target.entity_name, splash_actual],
			Color(1.0, 0.6, 0.2),
		)
		splash_results.append({"target": splash_target, "damage": splash_actual, "is_crit": splash_dmg.is_crit})
		if splash_target.is_dead:
			log_message.emit("%s has been defeated!" % splash_target.entity_name, Color(1.0, 0.5, 0.5))
			entity_died.emit(splash_target)
	return splash_results


func _apply_status_procs(source: CombatEntity, target: CombatEntity, result: Dictionary, actual: int, target_was_alive: bool) -> void:
	## Roll gem/innate status effect procs on the target.
	if actual <= 0 or not source.is_player or not target_was_alive:
		return
	var modifier_state: ToolModifierState = source.get_primary_tool_modifier_state()
	if not modifier_state:
		return
	for proc in modifier_state.status_procs:
		var effect_name: String = Enums.get_status_effect_name(proc.type)
		var roll: float = randf()
		var chance_pct: int = int(proc.chance * 100)
		if roll < proc.chance:
			var stacks: int = proc.crit_stacks if result.is_crit else proc.stacks
			var status_template: StatusEffect = _get_status_effect_template(proc.type)
			if status_template:
				target.apply_gem_status_effect(status_template, stacks)
				var crit_tag: String = " (CRIT — %d stacks)" % stacks if result.is_crit else " (+%d stack)" % stacks
				log_message.emit("%s proc! %s is afflicted with %s%s" % [effect_name, target.entity_name, effect_name, crit_tag], Color(1.0, 0.6, 0.2))
		else:
			log_message.emit("%s failed to proc (%d%%)" % [effect_name, chance_pct], Constants.COLOR_TEXT_FADED)


func _apply_post_attack_effects(source: CombatEntity, target: CombatEntity, result: Dictionary, actual: int) -> void:
	## Apply HP cost, lifesteal, and thorns after an attack lands.

	# Gem HP cost per attack (e.g. MeGummy)
	if source.is_player and not source.is_dead:
		var modifier_state: ToolModifierState = source.get_primary_tool_modifier_state()
		if modifier_state and modifier_state.hp_cost_per_attack > 0:
			var hp_lost: int = source.take_damage(modifier_state.hp_cost_per_attack)
			if hp_lost > 0:
				log_message.emit("%s suffers %d HP from unstable gem!" % [source.entity_name, hp_lost], Color(0.9, 0.3, 0.6))
				result["self_damage"] = hp_lost
				if source.is_dead:
					log_message.emit("%s has been defeated by their own gem!" % source.entity_name, Color(1.0, 0.5, 0.5))
					entity_died.emit(source)

	# Lifesteal
	if actual > 0 and not source.is_dead:
		var lifesteal_pct: float = 0.0
		if source.has_passive_effect(PassiveEffects.LIFESTEAL_10):
			lifesteal_pct = 0.10
		elif source.has_passive_effect(PassiveEffects.LIFESTEAL_5):
			lifesteal_pct = 0.05
		var item_ls: float = source.get_item_lifesteal_percent()
		if item_ls > 0.0:
			lifesteal_pct = maxf(lifesteal_pct, item_ls)
		if lifesteal_pct > 0.0:
			var heal_amount: int = maxi(int(float(actual) * lifesteal_pct), 1)
			var healed: int = source.heal(heal_amount)
			if healed > 0:
				log_message.emit("%s drains %d HP!" % [source.entity_name, healed], Color(0.6, 1.0, 0.6))

	# Thorns
	if actual > 0 and target.has_passive_effect(PassiveEffects.THORNS) and not target.is_dead and not source.is_dead:
		var thorn_dmg: int = source.take_damage(PassiveEffects.THORNS_DAMAGE)
		if thorn_dmg > 0:
			log_message.emit("%s takes %d thorn damage!" % [source.entity_name, thorn_dmg], Color(0.8, 0.5, 0.2))
			if source.is_dead:
				log_message.emit("%s has been defeated by thorns!" % source.entity_name, Color(1.0, 0.5, 0.5))
				entity_died.emit(source)


func _apply_on_kill_effects(source: CombatEntity, _target: CombatEntity) -> void:
	## Apply on-kill effects to the source when a target dies.
	if source.is_dead:
		return

	# On-kill heal from weapon
	var heal_pct: float = source.get_on_kill_heal_percent()
	if heal_pct > 0.0:
		var heal_amount: int = maxi(int(float(source.max_hp) * heal_pct), 1)
		var healed: int = source.heal(heal_amount)
		if healed > 0:
			log_message.emit("%s devours the fallen — restores %d HP!" % [source.entity_name, healed], Color(0.6, 1.0, 0.6))

	# Damage shield on kill
	if source.has_passive_effect(PassiveEffects.DAMAGE_SHIELD_ON_KILL):
		source.shield_hp += PassiveEffects.DAMAGE_SHIELD_ON_KILL_AMOUNT
		log_message.emit("%s gains a %d HP shield!" % [source.entity_name, PassiveEffects.DAMAGE_SHIELD_ON_KILL_AMOUNT], Color(0.4, 0.8, 1.0))

	# MP on kill
	if source.has_passive_effect(PassiveEffects.MP_ON_KILL):
		var restored: int = source.restore_mp(PassiveEffects.MP_ON_KILL_AMOUNT)
		if restored > 0:
			log_message.emit("%s absorbs %d MP from the fallen!" % [source.entity_name, restored], Color(0.4, 0.6, 1.0))


func execute_defend(source: CombatEntity) -> Dictionary:
	log_message.emit("[ACTION] %s → Defend" % source.entity_name, Color(0.6, 0.6, 0.6))

	# Increment source's turn timer (acts AFTER the action completes)
	_increment_turn_time(source)

	source.is_defending = true
	# Defend block: if armor < 10% max HP → armor + 10% max HP; else → armor * 2
	var hp_floor: int = maxi(int(source.max_hp * 0.1), 1)
	var mp_floor: int = maxi(int(source.max_mp * 0.1), 1)
	if source.base_armor < hp_floor:
		source.physical_armor = source.base_armor + hp_floor
	else:
		source.physical_armor = source.base_armor * 2
	if source.base_spirit_shield < mp_floor:
		source.spirit_shield = source.base_spirit_shield + mp_floor
	else:
		source.spirit_shield = source.base_spirit_shield * 2
	var result: Dictionary = {
		"source": source,
		"action_type": Enums.CombatAction.DEFEND,
	}
	var block_text: String = " (ARM:%d, SHD:%d)" % [source.physical_armor, source.spirit_shield]
	log_message.emit("%s takes a defensive stance%s." % [source.entity_name, block_text], Color(0.5, 0.8, 1.0))
	action_resolved.emit(result)
	return result


func execute_skill(source: CombatEntity, skill: SkillData, targets: Array) -> Dictionary:
	var target_names: String = ", ".join(targets.map(func(t: CombatEntity) -> String: return t.entity_name))
	log_message.emit("[ACTION] %s → Skill: %s (phys:%.1f, mag:%.1f, MP cost:%d) → %s" % [source.entity_name, skill.display_name, skill.physical_scaling, skill.magical_scaling, skill.mp_cost, target_names], Color(0.6, 0.6, 0.6))

	# Increment source's turn timer (acts AFTER the action completes)
	_increment_turn_time(source)

	# Handle use_all_mp skills: capture MP before spending
	var mp_spent: int = 0
	if skill.use_all_mp:
		mp_spent = source.current_mp
		source.spend_mp(mp_spent)
		log_message.emit("%s channels ALL %d MP!" % [source.entity_name, mp_spent], Color(1.0, 0.4, 0.0))
	else:
		source.spend_mp(skill.mp_cost)

	if skill.cooldown_turns > 0:
		source.cooldowns[skill.id] = skill.cooldown_turns

	var result: Dictionary = {
		"source": source,
		"action_type": Enums.CombatAction.SKILL,
		"skill": skill,
		"target_results": [],
	}

	# Damage-dealing skill
	if skill.has_damage():
		for t_i in range(targets.size()):
			var target: CombatEntity = targets[t_i]
			if target.is_dead:
				continue
			var dmg: Dictionary
			if skill.use_all_mp and skill.mp_damage_ratio > 0.0:
				# Special: damage = MP spent * ratio, bypasses normal formula
				var raw_dmg: int = maxi(int(float(mp_spent) * skill.mp_damage_ratio), 1)
				dmg = {"amount": raw_dmg, "is_crit": false, "damage_type": Enums.DamageType.MAGICAL}
			else:
				dmg = DamageCalculator.calculate_skill_damage(source, target, skill)
			var skill_dmg_type: int = dmg.get("damage_type", Enums.DamageType.PHYSICAL)
			var actual: int = target.take_damage(dmg.amount, skill_dmg_type as Enums.DamageType)
			var crit_text: String = " (CRITICAL!)" if dmg.is_crit else ""
			log_message.emit(
				"%s uses %s on %s for %d damage%s" % [source.entity_name, skill.display_name, target.entity_name, actual, crit_text],
				Color(1.0, 0.9, 0.3),
			)
			var target_result: Dictionary = {"target": target, "damage": actual, "is_crit": dmg.is_crit, "defended": dmg.get("defended", false)}

			# Apply status effects
			for s_i in range(skill.applied_statuses.size()):
				var status = skill.applied_statuses[s_i]
				if status is StatusEffectData:
					var dur_override: int = skill.status_duration_overrides[s_i] if s_i < skill.status_duration_overrides.size() else 0
					var apply_result: String = target.apply_status(status, dur_override)
					if apply_result == "applied" or apply_result == "replaced" or apply_result == "stacked":
						target_result["status_applied"] = status.display_name
						log_message.emit("%s is afflicted with %s!" % [target.entity_name, status.display_name], Color(1.0, 0.6, 0.2))
					elif apply_result == "refreshed":
						log_message.emit("%s's %s duration refreshed." % [target.entity_name, status.display_name], Color(0.8, 0.8, 0.4))
					elif apply_result == "ignored":
						log_message.emit("%s resists %s (stronger effect active)." % [target.entity_name, status.display_name], Color(0.6, 0.6, 0.6))

			result.target_results.append(target_result)

			if target.is_dead:
				log_message.emit("%s has been defeated!" % target.entity_name, Color(1.0, 0.5, 0.5))
				entity_died.emit(target)

	# Healing skill
	if skill.heal_amount > 0 or skill.heal_percent > 0.0:
		for t_i in range(targets.size()):
			var target: CombatEntity = targets[t_i]
			var heal_val: int = DamageCalculator.calculate_healing(
				skill.heal_amount, skill.heal_percent, target.max_hp,
			)
			if target.is_dead:
				# Healing a KO'd ally revives them at the healed amount.
				target.is_dead = false
				target.current_hp = clampi(heal_val, 1, target.max_hp)
				log_message.emit(
					"%s is back on their feet with %d HP!" % [target.entity_name, target.current_hp],
					Color(1.0, 0.84, 0.0),
				)
				result.target_results.append(
					{"target": target, "heal": target.current_hp, "revived": true})
				continue
			var actual_heal: int = target.heal(heal_val)
			log_message.emit(
				"%s uses %s — %s recovers %d HP" % [source.entity_name, skill.display_name, target.entity_name, actual_heal],
				Color(0.3, 1.0, 0.3),
			)
			result.target_results.append({"target": target, "heal": actual_heal})

	action_resolved.emit(result)
	_check_combat_end()
	return result


func execute_flee() -> bool:
	@warning_ignore("incompatible_ternary")
	log_message.emit("[ACTION] Flee attempt (can_flee: %s)" % str(encounter.can_flee if encounter else "no encounter"), Color(0.6, 0.6, 0.6))
	if encounter and not encounter.can_flee:
		log_message.emit("Can't flee from this battle!", Color(1.0, 0.3, 0.3))
		return false
	log_message.emit("Fled from battle!", Color(0.8, 0.8, 0.8))
	is_combat_active = false
	player_fled = true
	combat_finished.emit(false)
	return true


func get_alive_players() -> Array:
	var alive: Array = []
	for i in range(player_entities.size()):
		var entity: CombatEntity = player_entities[i]
		if not entity.is_dead:
			alive.append(entity)
	return alive


func get_alive_enemies() -> Array:
	var alive: Array = []
	for i in range(enemy_entities.size()):
		var entity: CombatEntity = enemy_entities[i]
		if not entity.is_dead:
			alive.append(entity)
	return alive


func get_turn_order() -> Array:
	# Simulate the next 10 turns to show upcoming turn order
	return _simulate_future_turns(10)


func _simulate_future_turns(count: int) -> Array:
	# Create a copy of entity times to simulate forward without affecting actual state
	var entity_times: Dictionary = {}  # CombatEntity -> float (time_until_turn)
	var active_entities: Array = []

	for i in range(all_entities.size()):
		var entity: CombatEntity = all_entities[i]
		if not entity.is_dead:
			entity_times[entity] = entity.time_until_turn
			active_entities.append(entity)

	if active_entities.is_empty():
		return []

	var future_order: Array = []

	# Simulate forward `count` turns
	for turn_idx in range(count):
		# Find entity with minimum time
		var next_entity: CombatEntity = null
		var min_time: float = INF

		for j in range(active_entities.size()):
			var entity: CombatEntity = active_entities[j]
			var time: float = entity_times[entity]
			if time < min_time:
				min_time = time
				next_entity = entity

		if not next_entity:
			break

		future_order.append(next_entity)

		# Increment this entity's time for next turn
		var speed: float = next_entity.get_effective_stat(Enums.Stat.SPEED)
		var time_increment: float = Constants.TURN_TIME_BASE / max(speed, 1.0)
		entity_times[next_entity] = entity_times[next_entity] + time_increment

	return future_order


# === Internal ===

func _increment_turn_time(entity: CombatEntity) -> void:
	## Increments an entity's turn timer based on their speed.
	## Called AFTER an action executes, not before.
	var speed: float = entity.get_effective_stat(Enums.Stat.SPEED)
	var time_increment: float = Constants.TURN_TIME_BASE / max(speed, 1.0)
	entity.time_until_turn += time_increment


func _tick_statuses(entity: CombatEntity) -> void:
	# Mana regen passive — restore MP at turn start
	if entity.has_passive_effect(PassiveEffects.MANA_REGEN):
		var restored: int = entity.restore_mp(PassiveEffects.MANA_REGEN_AMOUNT)
		if restored > 0:
			log_message.emit("%s regenerates %d MP." % [entity.entity_name, restored], Color(0.4, 0.6, 1.0))
	
	var expired: Array = []
	for i in range(entity.status_effects.size() - 1, -1, -1):
		var effect: Dictionary = entity.status_effects[i]
		var data: StatusEffectData = effect.data

		# DoT damage
		if data.tick_damage > 0 and data.tick_on_start:
			var dmg: int = data.tick_damage * effect.stacks
			var actual: int = entity.take_damage(dmg, data.tick_damage_type)
			status_ticked.emit(entity, actual, data.display_name)
			log_message.emit(
				"%s takes %d damage from %s" % [entity.entity_name, actual, data.display_name],
				Color(1.0, 0.6, 0.2),
			)

		# HoT healing
		if data.tick_heal > 0 and data.tick_on_start:
			var heal_val: int = data.tick_heal * effect.stacks
			var actual_heal: int = entity.heal(heal_val)
			if actual_heal > 0:
				log_message.emit(
					"%s recovers %d HP from %s" % [entity.entity_name, actual_heal, data.display_name],
					Color(0.3, 1.0, 0.3),
				)

		# Decrement duration
		if effect.remaining_turns > 0:
			effect.remaining_turns -= 1
			if effect.remaining_turns <= 0:
				expired.append(i)
		# -1 duration = permanent, don't decrement

	# Remove expired effects (iterate in reverse to keep indices valid)
	for e_i in range(expired.size()):
		var idx: int = expired[e_i]
		var expired_data: StatusEffectData = entity.status_effects[idx].data
		entity.status_effects.remove_at(idx)
		log_message.emit(
			"%s's %s has worn off." % [entity.entity_name, expired_data.display_name],
			Color(1.0, 0.6, 0.2),
		)


func _check_combat_end() -> void:
	if not is_combat_active:
		return

	var alive_players: Array = get_alive_players()
	var alive_enemies: Array = get_alive_enemies()
	log_message.emit("[CHECK END] Alive players: %d, Alive enemies: %d" % [alive_players.size(), alive_enemies.size()], Color(0.6, 0.6, 0.6))

	if alive_enemies.is_empty():
		# Victory
		is_combat_active = false
		gold_earned = encounter.bonus_gold
		for i in range(enemy_entities.size()):
			var entity: CombatEntity = enemy_entities[i]
			if entity.enemy_data:
				gold_earned += entity.enemy_data.gold_reward

		# Double gold passive — any alive player with the effect doubles gold
		for i in range(player_entities.size()):
			var pe: CombatEntity = player_entities[i]
			if not pe.is_dead and pe.has_passive_effect(PassiveEffects.DOUBLE_GOLD):
				gold_earned *= 2
				log_message.emit("%s's fortune doubles the gold!" % pe.entity_name, Color(1.0, 0.84, 0.0))
				break  # Only apply once

		log_message.emit("Victory! Earned %d gold." % gold_earned, Color(1.0, 0.84, 0.0))
		combat_finished.emit(true)

	elif alive_players.is_empty():
		# Defeat
		is_combat_active = false
		log_message.emit("Defeat...", Color(1.0, 0.2, 0.2))
		combat_finished.emit(false)


func _get_status_effect_template(effect_type: int) -> StatusEffect:
	## Returns the status effect template for the given type.
	## Loads from data/status_effects/ directory.
	match effect_type:
		Enums.StatusEffectType.BURN:
			return load("res://data/status_effects/burn.tres")
		Enums.StatusEffectType.POISONED:
			return load("res://data/status_effects/poisoned.tres")
		Enums.StatusEffectType.CHILLED:
			return load("res://data/status_effects/chilled.tres")
		Enums.StatusEffectType.SHOCKED:
			return load("res://data/status_effects/shocked.tres")
		_:
			return null
