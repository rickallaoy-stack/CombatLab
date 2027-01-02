class_name AwakeningComponent
extends Node

# Composant autonome de mode « Éveil » avec Stand (Hikari uniquement pour l'instant).
# Complet (Étapes 1 à 4) :
# - Étape 1 : maintien 0,6 s, hitstop, assombrissement, nom du Stand, onde répulsive, Stand doré + Halo (8 s)
# - Étape 2 : jauge d'Éveil (frappe / encaisse), seuil 50 % sous 35 % PV (1×/round), annulation sur coup reçu (-50 % jauge)
# - Étape 3 : écho retardé des attaques par le Stand (dégâts réduits) + Brise-Stand sur gros combo encaissé
# - Étape 4 : Coup Final (awaken + Attaque) consommant le temps restant -> Épée de Lumière Céleste
# + Épées orbitales (Spécial Haut en Éveil) et Épées téléguidées (Spécial Avant en Éveil).

signal awakening_changed(current: float, maximum: float)
signal awakening_state_changed(active: bool, stand_name: String, dim_alpha: float, dim_duration: float)

const HALO_VFX_SCRIPT: GDScript = preload("res://scripts/combat/light_halo_vfx.gd")
const GRAVITY_AURA_VFX_SCRIPT: GDScript = preload("res://scripts/combat/gravity_aura_vfx.gd")
const ORBIT_SWORDS_SCRIPT: GDScript = preload("res://scripts/combat/orbiting_light_swords.gd")
const HOMING_SWORD_SCRIPT: GDScript = preload("res://scripts/combat/homing_light_sword.gd")
const LIGHT_SWORD_STRIKE_SCRIPT: GDScript = preload("res://scripts/combat/light_sword_rain.gd")
const GRAVITY_PULL_SCRIPT: GDScript = preload("res://scripts/combat/gravity_pull_vortex.gd")
const GRAVITY_CRUSH_SCRIPT: GDScript = preload("res://scripts/combat/gravity_crush_zone.gd")
const GRAVITY_SINGULARITY_SCRIPT: GDScript = preload("res://scripts/combat/gravity_singularity_finisher.gd")
const NOVA_FRAMES_PATH: String = "res://assets/effects/light_nova/nova_frames.tres"
const ORB_FRAMES_PATH: String = "res://assets/effects/orb/orb_frames.tres"

@export_group("Activation & Durée")
@export var allowed_character_id: String = ""
@export var hold_duration: float = 0.6
@export var stand_duration: float = 8.0
@export var activation_hitstop: float = 0.12
@export var activation_shake: float = 9.0
@export var screen_dim_alpha: float = 0.48
@export var screen_dim_duration: float = 0.42
@export var push_wave_radius: float = 175.0
@export var push_wave_depth: float = 60.0
@export var push_wave_force: Vector2 = Vector2(540.0, 180.0)

@export_group("Stand Visuel & Bloom")
@export var stand_scale: Vector2 = Vector2(1.22, 1.22)
@export var stand_offset: Vector2 = Vector2(-28.0, -8.0)
@export var stand_tint: Color = Color(1.42, 1.12, 0.36, 0.68)
@export var stand_follow_speed: float = 14.0
@export var show_halo_vfx: bool = true

@export_group("Jauge d'Éveil (Étape 2)")
@export var gauge_max: float = 100.0
@export var gain_on_hit_dealt: float = 8.0
@export var gain_on_hit_taken: float = 13.0
@export var gain_on_blocked_ratio: float = 0.45
@export var low_hp_threshold_ratio: float = 0.35
@export var low_hp_cost_ratio: float = 0.5
@export var cancel_gauge_loss_ratio: float = 0.5
@export var require_gauge_for_activation: bool = true

@export_group("Écho d'Attaques & Brise-Stand (Étape 3)")
@export var echo_delay: float = 0.16
@export var echo_damage_ratio: float = 0.45
@export var echo_reach_x: float = 86.0
@export var break_combo_hits: int = 3
@export var break_combo_damage: int = 28
@export var break_combo_window: float = 2.0
@export var break_stun_duration: float = 1.1

@export_group("Épées de Lumière (Éveil)")
@export var orbit_sword_count: int = 4
@export var orbit_summon_mp_cost: int = 20
@export var orbit_sword_damage: int = 7
@export var orbit_sword_guard_damage: float = 16.0
@export var orbit_hit_cooldown: float = 0.55
@export var homing_sword_mp_cost: int = 12
@export var homing_direct_mp_cost: int = 18
@export var homing_sword_speed: float = 230.0
@export var homing_sword_turn_rate: float = 3.2
@export var homing_sword_damage: int = 15
@export var homing_sword_guard_damage: float = 42.0
@export var homing_sword_lifetime: float = 4.2

@export_group("Gravité — Singularité (Jay)")
@export var jay_pull_mp_cost: int = 16
@export var jay_pull_speed: float = 640.0
@export var jay_pull_damage: int = 10
@export var jay_pull_guard_damage: float = 28.0
@export var jay_crush_mp_cost: int = 22
@export var jay_crush_damage: int = 16
@export var jay_crush_guard_damage: float = 44.0

@export_group("Coup Final (Étape 4)")
@export var finisher_enabled: bool = true
@export var finisher_damage: int = 26
@export var finisher_side_damage: int = 18
@export var finisher_offset_x: float = 112.0
@export var finisher_hitstop: float = 0.11
@export var finisher_shake: float = 9.5

var player: PlayerController
var gauge: float = 0.0
var is_active: bool = false
var is_channeling: bool = false
var time_remaining: float = 0.0
var low_hp_discount_used: bool = false

var _hold_timer: float = 0.0
var _stand_ghost: AnimatedSprite2D
var _halo_vfx: Node2D
var _halo_char_id: String = ""
var _orbit_swords: Node2D

var _pending_echoes: Array[Dictionary] = []
var _stand_lunge_timer: float = 0.0
var _stand_lunge_facing: int = 1

var _break_combo_timer: float = 0.0
var _break_combo_hits: int = 0
var _break_combo_damage: int = 0
var _awaken_must_release: bool = false


func setup(owner_player: PlayerController) -> void:
	player = owner_player
	reset_for_round()


func is_supported() -> bool:
	if player == null or player.character_data == null:
		return false
	if not allowed_character_id.is_empty():
		return player.character_data.id == allowed_character_id
	return player.character_data.has_stand


func _get_effective_stand_tint() -> Color:
	if player != null and player.character_data != null and player.character_data.id != "hikari":
		var sc: Color = player.character_data.stand_color
		return Color(sc.r * 1.45, sc.g * 1.35, sc.b * 1.45, stand_tint.a)
	return stand_tint


func get_required_gauge() -> float:
	if not require_gauge_for_activation:
		return 0.0
	if player != null and not low_hp_discount_used and player.max_hp > 0:
		if float(player.hp) <= float(player.max_hp) * low_hp_threshold_ratio:
			return gauge_max * low_hp_cost_ratio
	return gauge_max


func is_ready_to_activate() -> bool:
	if not is_supported() or is_active:
		return false
	return gauge >= get_required_gauge()


func reset_for_round() -> void:
	deactivate(false)
	is_channeling = false
	_hold_timer = 0.0
	low_hp_discount_used = false
	_pending_echoes.clear()
	_stand_lunge_timer = 0.0
	_reset_break_tracker()
	gauge = gauge_max if (is_supported() and not require_gauge_for_activation) else 0.0
	awakening_changed.emit(gauge, gauge_max)


func _reset_break_tracker() -> void:
	_break_combo_timer = 0.0
	_break_combo_hits = 0
	_break_combo_damage = 0


func add_gauge(amount: float) -> void:
	if not is_supported() or is_active or amount <= 0.0:
		return
	var next_val: float = clampf(gauge + amount, 0.0, gauge_max)
	if not is_equal_approx(next_val, gauge):
		gauge = next_val
		awakening_changed.emit(gauge, gauge_max)


func on_hit_dealt(_damage_amount: int, blocked: bool, is_echo: bool = false) -> void:
	if not is_supported() or is_active or is_echo:
		return
	var gain: float = gain_on_hit_dealt * (gain_on_blocked_ratio if blocked else 1.0)
	add_gauge(gain)


# Renvoie true si le Stand vient d'être brisé (Hikari passe directement en State.STUNNED)
func on_hit_taken(damage_amount: int, blocked: bool, hit_dir: int) -> bool:
	if not is_supported() or player == null:
		return false

	# 1. Touchée pendant le maintien d'activation (0,6 s) : annule et coûte la moitié de la jauge
	if is_channeling and not blocked:
		_cancel_channel_with_penalty()
		return false

	# 2. En mode Stand actif : gros combo encaissé -> Brise-Stand + étourdissement bref
	if is_active:
		if not blocked and player.hp > 0:
			_break_combo_timer = break_combo_window
			_break_combo_hits += 1
			_break_combo_damage += damage_amount
			if _break_combo_hits >= break_combo_hits or _break_combo_damage >= break_combo_damage:
				_trigger_stand_break(hit_dir)
				return true
		return false

	# 3. Hors Éveil : encaisser remplit la jauge un peu plus vite que frapper
	var gain: float = gain_on_hit_taken * (gain_on_blocked_ratio if blocked else 1.0)
	add_gauge(gain)
	return false


func queue_attack_echo(atk_data: AttackData, base_damage: int, atk_facing: int) -> void:
	if not is_active or not is_supported() or player == null:
		return
	var echo_dmg: int = maxi(1, int(round(float(base_damage) * echo_damage_ratio)))
	var anim_name: StringName = atk_data.animation_name if atk_data != null else &"attack1"
	var kb: Vector2 = (atk_data.knockback * 0.6) if atk_data != null else Vector2(95.0, 0.0)
	var gdmg: float = (atk_data.guard_damage * 0.5) if atk_data != null else 10.0
	_pending_echoes.append({
		"timer": maxf(0.02, echo_delay),
		"damage": echo_dmg,
		"facing": atk_facing if atk_facing != 0 else player.facing,
		"anim": anim_name,
		"knockback": kb,
		"guard_damage": gdmg,
	})


func process_step(delta: float) -> void:
	if not is_supported():
		if is_active or is_channeling:
			deactivate(false)
		return
	if player.hp <= 0 or player.state == PlayerController.State.KO:
		if is_active or is_channeling:
			deactivate(true)
		return
	if player.controls_locked:
		if is_channeling:
			_cancel_channel_silent()
		return

	if is_active:
		_update_active_stand(delta)
	else:
		_update_activation_hold(delta)


func _can_start_channel() -> bool:
	if is_active or player.z_pos > 0.0:
		return false
	if not (player.state in [PlayerController.State.NORMAL, PlayerController.State.STAND_ACTIVATE]):
		return false
	return gauge >= get_required_gauge()


func _update_activation_hold(delta: float) -> void:
	var action: StringName = player.get_input_action("awaken")
	var holding: bool = InputMap.has_action(action) and Input.is_action_pressed(action)

	if holding and _can_start_channel():
		if not is_channeling:
			is_channeling = true
			_hold_timer = 0.0
			player.state = PlayerController.State.STAND_ACTIVATE
			player.velocity = Vector2.ZERO
			player.is_running = false
			player._play_anim_fallback(&"stand_activate", &"charge")
		_hold_timer += delta
		var ratio: float = clampf(_hold_timer / maxf(0.05, hold_duration), 0.0, 1.0)
		if player._hit_flash_timer <= 0.0:
			var sc: Color = player.character_data.stand_color if player.character_data != null else Color(1.0, 0.86, 0.32, 1.0)
			player.animated_sprite.modulate = Color(
				lerpf(1.0, 0.85 + sc.r * 0.85, ratio),
				lerpf(1.0, 0.85 + sc.g * 0.75, ratio),
				lerpf(1.0, 0.85 + sc.b * 0.85, ratio),
				1.0
			)
		if _hold_timer >= hold_duration:
			_activate()
	elif is_channeling:
		_cancel_channel_silent()


func _cancel_channel_silent() -> void:
	is_channeling = false
	_hold_timer = 0.0
	if player != null:
		player.animated_sprite.modulate = Color.WHITE
		if player.state == PlayerController.State.STAND_ACTIVATE:
			player.state = PlayerController.State.NORMAL


func _cancel_channel_with_penalty() -> void:
	is_channeling = false
	_hold_timer = 0.0
	var loss: float = gauge_max * cancel_gauge_loss_ratio
	gauge = maxf(0.0, gauge - loss)
	awakening_changed.emit(gauge, gauge_max)
	if player != null:
		player.animated_sprite.modulate = Color.WHITE
		player._spawn_floating_text("ÉVEIL INTERROMPU !", Color(1.0, 0.36, 0.28, 1.0), 1.18)


func _activate() -> void:
	is_channeling = false
	_hold_timer = 0.0
	is_active = true
	time_remaining = stand_duration
	_awaken_must_release = true
	_pending_echoes.clear()
	_reset_break_tracker()
	if player != null:
		player._awaken_recent_timer = 0.0

	if require_gauge_for_activation:
		var used_discount: bool = (not low_hp_discount_used) and player.max_hp > 0 and float(player.hp) <= float(player.max_hp) * low_hp_threshold_ratio and gauge < gauge_max
		if used_discount:
			low_hp_discount_used = true
		gauge = 0.0
		awakening_changed.emit(gauge_max, gauge_max)

	player.state = PlayerController.State.NORMAL
	player.animated_sprite.modulate = Color.WHITE
	player._invuln_timer = maxf(player._invuln_timer, 0.35)
	player._hit_flash_timer = 0.14
	var flash_col: Color = player.character_data.stand_color if player.character_data != null else Color(1.0, 0.86, 0.32, 1.0)
	player._hit_flash_color = Color(1.1 + flash_col.r, 1.0 + flash_col.g * 0.85, 0.8 + flash_col.b, 1.0)
	player._play_sfx(PlayerController.SFX_SPECIAL)
	player._trigger_impact_juice(activation_hitstop, activation_shake)

	_ensure_stand_visuals()
	_sync_stand_visual(1.0, true)
	if _stand_ghost != null:
		_stand_ghost.visible = true
	if _halo_vfx != null:
		_halo_vfx.visible = show_halo_vfx
		if show_halo_vfx and _halo_vfx.has_method("play_activation_burst"):
			_halo_vfx.call("play_activation_burst")

	_emit_push_wave()

	var stand_label: String = player.character_data.stand_name if (player.character_data != null and not player.character_data.stand_name.is_empty()) else "HALO DE LUMIÈRE"
	var col: Color = player.character_data.stand_color if player.character_data != null else Color(1.0, 0.86, 0.32, 1.0)
	player._spawn_floating_text("%s!" % stand_label, col, 1.4)
	awakening_state_changed.emit(true, stand_label, screen_dim_alpha, screen_dim_duration)


# Activation immédiate sans onde de recul ni hitstop (utilisée par la zone de test Labo Éveil)
func force_activate_instant() -> void:
	if not is_supported() or player == null:
		return
	is_channeling = false
	_hold_timer = 0.0
	is_active = true
	time_remaining = stand_duration
	_awaken_must_release = false
	_pending_echoes.clear()
	_reset_break_tracker()
	gauge = gauge_max
	player.state = PlayerController.State.NORMAL
	player.animated_sprite.modulate = Color.WHITE
	_ensure_stand_visuals()
	_sync_stand_visual(1.0, true)
	if _stand_ghost != null:
		_stand_ghost.visible = true
	if _halo_vfx != null:
		_halo_vfx.visible = show_halo_vfx
		if show_halo_vfx and _halo_vfx.has_method("play_activation_burst"):
			_halo_vfx.call("play_activation_burst")
	var stand_label: String = player.character_data.stand_name if (player.character_data != null and not player.character_data.stand_name.is_empty()) else "ÉVEIL"
	awakening_changed.emit(gauge_max, gauge_max)
	awakening_state_changed.emit(true, stand_label, 0.0, 0.0)


func _update_active_stand(delta: float) -> void:
	time_remaining = maxf(0.0, time_remaining - delta)
	if _awaken_must_release and player != null:
		var act: StringName = player.get_input_action("awaken")
		if not (InputMap.has_action(act) and Input.is_action_pressed(act)):
			_awaken_must_release = false
			player._awaken_recent_timer = 0.0
	if _stand_lunge_timer > 0.0:
		_stand_lunge_timer = maxf(0.0, _stand_lunge_timer - delta)
	if _break_combo_timer > 0.0:
		_break_combo_timer = maxf(0.0, _break_combo_timer - delta)
		if _break_combo_timer <= 0.0:
			_break_combo_hits = 0
			_break_combo_damage = 0

	_process_pending_echoes(delta)
	_sync_stand_visual(delta, false)

	# Affiche le temps restant sur la jauge d'Éveil du HUD pendant les 8 s
	var ratio: float = clampf(time_remaining / maxf(0.05, stand_duration), 0.0, 1.0)
	awakening_changed.emit(ratio * gauge_max, gauge_max)

	if time_remaining <= 0.0:
		deactivate(true)


func _process_pending_echoes(delta: float) -> void:
	if _pending_echoes.is_empty():
		return
	var i: int = 0
	while i < _pending_echoes.size():
		var entry: Dictionary = _pending_echoes[i]
		var rem: float = float(entry["timer"]) - delta
		if rem <= 0.0:
			_pending_echoes.remove_at(i)
			_execute_stand_echo(entry)
		else:
			entry["timer"] = rem
			_pending_echoes[i] = entry
			i += 1


func _execute_stand_echo(entry: Dictionary) -> void:
	if not is_active or player == null or player.hp <= 0:
		return
	var echo_facing: int = int(entry["facing"])
	var echo_dmg: int = int(entry["damage"])
	var echo_kb: Vector2 = entry["knockback"] as Vector2
	var echo_gdmg: float = float(entry["guard_damage"])

	_stand_lunge_timer = 0.14
	_stand_lunge_facing = echo_facing
	if _stand_ghost != null and is_instance_valid(_stand_ghost):
		var anim_name: StringName = entry["anim"] as StringName
		if _stand_ghost.sprite_frames != null and _stand_ghost.sprite_frames.has_animation(anim_name):
			_stand_ghost.play(anim_name)

	var hit_info: Dictionary = {
		"direction": echo_facing,
		"attacker": player,
		"is_projectile": false,
		"is_stand_echo": true,
		"knockback": echo_kb,
		"guard_knockback_ratio": 0.4,
		"guard_damage": echo_gdmg,
		"causes_knockdown": false,
		"hitstop_duration": 0.032,
	}

	for node: Node in player.get_tree().get_nodes_in_group("players"):
		if not (node is PlayerController):
			continue
		var target: PlayerController = node as PlayerController
		if target == player or target.hp <= 0 or target.is_invulnerable or target.state == PlayerController.State.THROWN:
			continue
		var gap: Vector2 = target.global_position - player.global_position
		var forward_dx: float = gap.x * float(echo_facing)
		if forward_dx >= -18.0 and forward_dx <= echo_reach_x and absf(gap.y) <= player.depth_hit_tolerance and absf(target.z_pos - player.z_pos) <= 95.0:
			target.take_damage(echo_dmg, hit_info)


func _trigger_stand_break(hit_dir: int) -> void:
	deactivate(true)
	if player == null:
		return
	player._set_charge_aura(false)
	player.state = PlayerController.State.STUNNED
	player._stun_timer = break_stun_duration
	player._stun_shake_time = 0.0
	player._knockback_velocity = Vector2(float(hit_dir) * 260.0, 0.0)
	player._hit_flash_timer = 0.16
	player._hit_flash_color = Color(2.2, 0.72, 2.2, 1.0)
	player._trigger_impact_juice(0.095, 9.5)
	player._play_sfx(PlayerController.SFX_HIT_HEAVY)
	player._spawn_ground_vfx(PlayerController.BLOCK_SPARK_SCENE, Vector2(0.0, -52.0))
	player._spawn_floating_text("STAND BRISÉ !", Color(1.0, 0.34, 0.86, 1.0), 1.4)
	player._play_anim(&"hit")


func try_finisher() -> bool:
	if not is_active or not finisher_enabled or _awaken_must_release or player == null or player.get_parent() == null:
		return false
	if player.character_data == null:
		return false
	var cid: String = player.character_data.id
	if cid != "hikari" and cid != "jay":
		return false

	player._sync_facing_from_input()
	player._set_charge_aura(false)
	# Consomme tout le temps restant de l'Éveil
	deactivate(true)

	player.state = PlayerController.State.ATTACK
	player.combo_step = 0
	player.combo_queued = false
	player.velocity = Vector2.ZERO
	player.is_running = false
	player._invuln_timer = maxf(player._invuln_timer, 0.38)
	player._hit_flash_timer = 0.14
	player._play_anim_fallback(&"stand_finisher", &"stand_sword_cast")
	player.attack_started.emit("stand_finisher")
	player._play_sfx(PlayerController.SFX_SPECIAL)
	player._trigger_impact_juice(finisher_hitstop, finisher_shake)
	player.awakening_flash_requested.emit(0.54, 0.65)

	var strike_pos: Vector2 = player.position + Vector2(float(player.facing) * finisher_offset_x, 2.0)
	var lock_target: PlayerController = _find_finisher_target()
	if lock_target != null:
		strike_pos = Vector2(
			clampf(lock_target.global_position.x, player.global_position.x - 240.0, player.global_position.x + 240.0),
			clampf(lock_target.global_position.y, 330.0, 675.0)
		)

	if cid == "jay":
		player._hit_flash_color = Color(2.1, 0.72, 1.75, 1.0)
		player._spawn_floating_text("SINGULARITÉ !", Color(1.0, 0.32, 0.72, 1.0), 1.48)
		var sing: Node2D = GRAVITY_SINGULARITY_SCRIPT.new() as Node2D
		sing.set("caster", player)
		sing.set("total_damage", finisher_damage)
		sing.set("side_damage", finisher_side_damage)
		sing.position = strike_pos
		player.get_parent().add_child(sing)
		return true

	player._hit_flash_color = Color(2.2, 1.88, 1.05, 1.0)
	player._spawn_floating_text("PLUIE D'ÉPÉES !", Color(1.0, 0.92, 0.38, 1.0), 1.45)
	var strike: Node2D = LIGHT_SWORD_STRIKE_SCRIPT.new() as Node2D
	strike.set("caster", player)
	strike.set("total_damage", finisher_damage)
	strike.set("side_damage", finisher_side_damage)
	strike.position = strike_pos
	player.get_parent().add_child(strike)
	return true


func cast_jay_gravity_pull() -> bool:
	if not is_active or player == null or player.get_parent() == null or player.character_data == null or player.character_data.id != "jay":
		return false
	if player.mp < jay_pull_mp_cost:
		return false

	player._sync_facing_from_input()
	player._set_charge_aura(false)
	player.state = PlayerController.State.ATTACK
	player.combo_step = 0
	player.combo_queued = false
	player.velocity = Vector2.ZERO
	player.is_running = false
	player.mp -= jay_pull_mp_cost
	player.mana_changed.emit(player.mp, player.max_mp)

	var vortex: Node2D = GRAVITY_PULL_SCRIPT.new() as Node2D
	vortex.set("caster", player)
	vortex.set("facing", player.facing)
	vortex.set("pull_speed", jay_pull_speed)
	vortex.set("damage", jay_pull_damage)
	vortex.set("guard_damage", jay_pull_guard_damage)
	vortex.position = player.position + Vector2(float(player.facing) * 125.0, 0.0)
	player.get_parent().add_child(vortex)

	player._play_anim_fallback(&"stand_pull", &"special")
	player.attack_started.emit("stand_pull")
	player._play_sfx(PlayerController.SFX_SPECIAL)
	player._spawn_floating_text("ATTRACTION !", Color(1.0, 0.34, 0.76, 1.0), 1.15)
	return true


func cast_jay_gravity_crush() -> bool:
	if not is_active or player == null or player.get_parent() == null or player.character_data == null or player.character_data.id != "jay":
		return false
	if player.mp < jay_crush_mp_cost:
		return false

	player._sync_facing_from_input()
	player._set_charge_aura(false)
	player.state = PlayerController.State.ATTACK
	player.combo_step = 0
	player.combo_queued = false
	player.velocity = Vector2.ZERO
	player.is_running = false
	player.mp -= jay_crush_mp_cost
	player.mana_changed.emit(player.mp, player.max_mp)

	var crush_pos: Vector2 = player.position + Vector2(float(player.facing) * 135.0, 2.0)
	var lock_target: PlayerController = _find_finisher_target()
	if lock_target != null:
		crush_pos = Vector2(
			clampf(lock_target.global_position.x, player.global_position.x - 240.0, player.global_position.x + 240.0),
			clampf(lock_target.global_position.y, 330.0, 675.0)
		)

	var zone: Node2D = GRAVITY_CRUSH_SCRIPT.new() as Node2D
	zone.set("caster", player)
	zone.set("damage", jay_crush_damage)
	zone.set("guard_damage", jay_crush_guard_damage)
	zone.position = crush_pos
	player.get_parent().add_child(zone)

	player._play_anim_fallback(&"stand_crush", &"special")
	player.attack_started.emit("stand_crush")
	player._play_sfx(PlayerController.SFX_SPECIAL)
	player._spawn_floating_text("ÉCRASEMENT !", Color(0.88, 0.28, 1.0, 1.0), 1.2)
	return true


func _find_finisher_target() -> PlayerController:
	if player == null:
		return null
	var best: PlayerController
	var best_dist: float = 280.0
	for node: Node in player.get_tree().get_nodes_in_group("players"):
		if not (node is PlayerController):
			continue
		var cand: PlayerController = node as PlayerController
		if cand == player or cand.hp <= 0 or cand.state == PlayerController.State.KO:
			continue
		var dx: float = (cand.global_position.x - player.global_position.x) * float(player.facing)
		if dx < -20.0 or dx > 280.0:
			continue
		var d: float = player.global_position.distance_to(cand.global_position)
		if d < best_dist:
			best_dist = d
			best = cand
	return best


func get_orbit_sword_count() -> int:
	if _orbit_swords == null or not is_instance_valid(_orbit_swords):
		return 0
	return int(_orbit_swords.call("get_sword_count"))


func summon_orbit_swords() -> bool:
	if not is_active or not is_supported() or player == null:
		return false
	var ring: Node2D = _ensure_orbit_swords()
	if ring == null:
		return false
	if int(ring.call("get_sword_count")) >= orbit_sword_count:
		return false
	if player.mp < orbit_summon_mp_cost:
		return false

	player._sync_facing_from_input()
	player._set_charge_aura(false)
	player.state = PlayerController.State.ATTACK
	player.combo_step = 0
	player.combo_queued = false
	player.velocity = Vector2.ZERO
	player.is_running = false
	player.mp -= orbit_summon_mp_cost
	player.mana_changed.emit(player.mp, player.max_mp)

	ring.set("max_swords", orbit_sword_count)
	ring.set("sword_damage", orbit_sword_damage)
	ring.set("sword_guard_damage", orbit_sword_guard_damage)
	ring.set("sword_hit_cooldown", orbit_hit_cooldown)
	ring.call("summon_swords", orbit_sword_count)

	player._play_anim_fallback(&"stand_sword_cast", &"special")
	player.attack_started.emit("stand_sword_cast")
	player._play_sfx(PlayerController.SFX_SPECIAL)
	player._spawn_floating_text("ÉPÉES DE LUMIÈRE !", Color(1.0, 0.90, 0.36, 1.0), 1.15)
	return true


func launch_homing_sword() -> bool:
	if not is_active or not is_supported() or player == null or player.get_parent() == null:
		return false
	var has_orbit: bool = get_orbit_sword_count() > 0
	var cost: int = homing_sword_mp_cost if has_orbit else homing_direct_mp_cost
	if player.mp < cost:
		return false

	player._sync_facing_from_input()
	player._set_charge_aura(false)
	player.state = PlayerController.State.ATTACK
	player.combo_step = 0
	player.combo_queued = false
	player.velocity = Vector2.ZERO
	player.is_running = false
	player.mp -= cost
	player.mana_changed.emit(player.mp, player.max_mp)

	var spawn_ground: Vector2 = player.global_position + Vector2(float(player.facing) * 44.0, 0.0)
	var spawn_height: float = 54.0 + player.z_pos
	if has_orbit and _orbit_swords != null and is_instance_valid(_orbit_swords):
		var popped: Dictionary = _orbit_swords.call("pop_launch_position", player.facing) as Dictionary
		if popped.has("ground_pos"):
			spawn_ground = popped["ground_pos"] as Vector2
		if popped.has("height"):
			spawn_height = float(popped["height"])

	var sword: Node2D = HOMING_SWORD_SCRIPT.new() as Node2D
	sword.set("shooter", player)
	sword.set("direction", player.facing)
	sword.set("speed", homing_sword_speed)
	sword.set("turn_rate", homing_sword_turn_rate)
	sword.set("damage", homing_sword_damage)
	sword.set("guard_damage", homing_sword_guard_damage)
	sword.set("max_lifetime", homing_sword_lifetime)
	sword.position = spawn_ground
	sword.set("origin_y", spawn_ground.y)
	sword.set("height", spawn_height)
	player.get_parent().add_child(sword)

	player._play_anim_fallback(&"stand_light_attack", &"stand_sword_cast")
	player.attack_started.emit("stand_light_attack")
	player._play_sfx(PlayerController.SFX_SPECIAL)
	return true


func _ensure_orbit_swords() -> Node2D:
	if player == null or player.visual_root == null:
		return null
	if _orbit_swords == null or not is_instance_valid(_orbit_swords):
		_orbit_swords = ORBIT_SWORDS_SCRIPT.new() as Node2D
		_orbit_swords.name = "OrbitingLightSwords"
		_orbit_swords.set("owner_player", player)
		player.visual_root.add_child(_orbit_swords)
	return _orbit_swords


func deactivate(emit_signal: bool = true) -> void:
	var was_active: bool = is_active
	is_active = false
	is_channeling = false
	_awaken_must_release = false
	_hold_timer = 0.0
	time_remaining = 0.0
	_pending_echoes.clear()
	_stand_lunge_timer = 0.0
	_reset_break_tracker()
	if player != null and player.state == PlayerController.State.STAND_ACTIVATE:
		player.state = PlayerController.State.NORMAL
		player.animated_sprite.modulate = Color.WHITE
	if _stand_ghost != null:
		_stand_ghost.visible = false
	if _halo_vfx != null:
		_halo_vfx.visible = false
	if _orbit_swords != null and is_instance_valid(_orbit_swords):
		_orbit_swords.call("clear_swords")
	if emit_signal and was_active:
		awakening_changed.emit(gauge, gauge_max)
		awakening_state_changed.emit(false, "", 0.0, 0.0)


func _ensure_stand_visuals() -> void:
	if player == null or player.visual_root == null:
		return
	if _stand_ghost == null or not is_instance_valid(_stand_ghost):
		_stand_ghost = AnimatedSprite2D.new()
		_stand_ghost.name = "StandGhost"
		_stand_ghost.z_index = -1
		_stand_ghost.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_stand_ghost.offset = player.animated_sprite.offset
		player.visual_root.add_child(_stand_ghost)
		player.visual_root.move_child(_stand_ghost, 0)
	_stand_ghost.sprite_frames = player.animated_sprite.sprite_frames
	_stand_ghost.scale = stand_scale
	_stand_ghost.modulate = _get_effective_stand_tint()

	var cid: String = player.character_data.id if player.character_data != null else ""
	if _halo_vfx != null and is_instance_valid(_halo_vfx) and _halo_char_id != cid:
		_halo_vfx.queue_free()
		_halo_vfx = null
	if show_halo_vfx and (_halo_vfx == null or not is_instance_valid(_halo_vfx)):
		var aura_script: GDScript = GRAVITY_AURA_VFX_SCRIPT if cid == "jay" else HALO_VFX_SCRIPT
		var halo_inst: Node2D = aura_script.new() as Node2D
		_halo_vfx = halo_inst
		_halo_char_id = cid
		_halo_vfx.z_index = -2
		player.effects.add_child(_halo_vfx)
	if _halo_vfx != null and player.character_data != null and _halo_vfx.has_method("set_stand_color"):
		_halo_vfx.call("set_stand_color", player.character_data.stand_color)


func _sync_stand_visual(delta: float, snap: bool) -> void:
	if _stand_ghost == null or not is_instance_valid(_stand_ghost) or player == null:
		return
	if _stand_ghost.sprite_frames != player.animated_sprite.sprite_frames:
		_stand_ghost.sprite_frames = player.animated_sprite.sprite_frames
	var target_pos: Vector2 = Vector2(float(player.facing) * stand_offset.x, stand_offset.y)
	if _stand_lunge_timer > 0.0:
		target_pos = Vector2(float(_stand_lunge_facing) * 26.0, stand_offset.y - 4.0)
	if snap:
		_stand_ghost.position = target_pos
	else:
		var spd: float = stand_follow_speed * (1.8 if _stand_lunge_timer > 0.0 else 1.0)
		_stand_ghost.position = _stand_ghost.position.lerp(target_pos, clampf(spd * delta, 0.0, 1.0))
	_stand_ghost.scale = stand_scale * (1.06 if _stand_lunge_timer > 0.0 else 1.0)
	_stand_ghost.flip_h = player.animated_sprite.flip_h

	# Léger scintillement HDR bloom aux couleurs du Stand et avertissement sur la dernière seconde
	var base_tint: Color = _get_effective_stand_tint()
	var blink: float = 1.0
	if time_remaining <= 1.2:
		blink = 0.45 + 0.55 * absf(sin(time_remaining * 18.0))
	if _stand_lunge_timer > 0.0:
		_stand_ghost.modulate = Color(base_tint.r * 1.35, base_tint.g * 1.35, base_tint.b * 1.25, minf(0.92, base_tint.a * 1.3))
	else:
		_stand_ghost.modulate = Color(base_tint.r, base_tint.g, base_tint.b, base_tint.a * blink)

	if _stand_lunge_timer <= 0.0:
		var anim: StringName = player.animated_sprite.animation
		if _stand_ghost.sprite_frames != null and _stand_ghost.sprite_frames.has_animation(anim):
			if _stand_ghost.animation != anim:
				_stand_ghost.play(anim)
			_stand_ghost.frame = player.animated_sprite.frame


func _emit_push_wave() -> void:
	if player == null or player.get_parent() == null:
		return
	var is_jay: bool = player.character_data != null and player.character_data.id == "jay"
	var wave_path: String = ORB_FRAMES_PATH if is_jay else NOVA_FRAMES_PATH
	var wave_anim: StringName = &"orb" if is_jay else &"nova"
	var frames_res: Resource = load(wave_path)
	if frames_res is SpriteFrames:
		var wave_vfx: AnimatedSprite2D = AnimatedSprite2D.new()
		var add_mat: CanvasItemMaterial = CanvasItemMaterial.new()
		add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		wave_vfx.material = add_mat
		wave_vfx.sprite_frames = frames_res as SpriteFrames
		wave_vfx.position = player.position + Vector2(0.0, -44.0)
		wave_vfx.scale = Vector2(1.4, 1.4)
		wave_vfx.modulate = Color(1.5, 0.5, 1.1, 1.0) if is_jay else Color(1.45, 1.25, 0.72, 1.0)
		wave_vfx.animation_finished.connect(wave_vfx.queue_free)
		player.get_parent().add_child(wave_vfx)
		wave_vfx.play(wave_anim)

	for node: Node in player.get_tree().get_nodes_in_group("players"):
		if not (node is PlayerController):
			continue
		var target: PlayerController = node as PlayerController
		if target == player or target.hp <= 0 or target.is_invulnerable:
			continue
		var gap: Vector2 = target.global_position - player.global_position
		if absf(gap.x) <= push_wave_radius and absf(gap.y) <= push_wave_depth and target.z_pos < 120.0:
			var away: int = 1 if gap.x >= 0.0 else -1
			if absf(gap.x) < 6.0:
				away = player.facing
			target.apply_repulsion(away, push_wave_force)
