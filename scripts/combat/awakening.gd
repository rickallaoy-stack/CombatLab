class_name AwakeningComponent
extends Node

# Composant autonome de mode « Éveil » avec Stand (Hikari uniquement pour l'instant).
# Étape 1 : activation par maintien 0,6 s + arrêt sur image, assombrissement, nom du Stand,
# onde répulsive et Stand visuel derrière Hikari pendant 8 s.

signal awakening_changed(current: float, maximum: float)
signal awakening_state_changed(active: bool, stand_name: String, dim_alpha: float, dim_duration: float)

const HALO_VFX_SCRIPT: GDScript = preload("res://scripts/combat/light_halo_vfx.gd")
const NOVA_FRAMES_PATH: String = "res://assets/effects/light_nova/nova_frames.tres"

@export_group("Activation & Durée")
@export var allowed_character_id: String = "hikari"
@export var hold_duration: float = 0.6
@export var stand_duration: float = 8.0
@export var activation_hitstop: float = 0.12
@export var activation_shake: float = 9.0
@export var screen_dim_alpha: float = 0.48
@export var screen_dim_duration: float = 0.42
@export var push_wave_radius: float = 175.0
@export var push_wave_depth: float = 60.0
@export var push_wave_force: Vector2 = Vector2(540.0, 180.0)

@export_group("Stand Visuel")
@export var stand_scale: Vector2 = Vector2(1.22, 1.22)
@export var stand_offset: Vector2 = Vector2(-28.0, -8.0)
@export var stand_tint: Color = Color(1.18, 0.92, 0.30, 0.62)
@export var stand_follow_speed: float = 14.0
@export var show_halo_vfx: bool = true

@export_group("Jauge d'Éveil (Étape 2)")
@export var gauge_max: float = 100.0
@export var gain_on_hit_dealt: float = 8.0
@export var gain_on_hit_taken: float = 13.0
@export var low_hp_threshold_ratio: float = 0.35
@export var low_hp_cost_ratio: float = 0.5
@export var cancel_gauge_loss_ratio: float = 0.5
@export var require_gauge_for_activation: bool = false

@export_group("Écho d'Attaques & Brise-Stand (Étape 3)")
@export var echo_delay: float = 0.16
@export var echo_damage_ratio: float = 0.45
@export var break_combo_hits: int = 3
@export var break_combo_damage: int = 28
@export var break_combo_window: float = 2.0
@export var break_stun_duration: float = 1.1

@export_group("Coup Final (Étape 4)")
@export var finisher_damage: int = 26
@export var finisher_side_damage: int = 18

var player: PlayerController
var gauge: float = 0.0
var is_active: bool = false
var is_channeling: bool = false
var time_remaining: float = 0.0
var low_hp_discount_used: bool = false

var _hold_timer: float = 0.0
var _stand_ghost: AnimatedSprite2D
var _halo_vfx: Node2D


func setup(owner_player: PlayerController) -> void:
	player = owner_player
	reset_for_round()


func is_supported() -> bool:
	if player == null or player.character_data == null:
		return false
	return player.character_data.id == allowed_character_id


func reset_for_round() -> void:
	deactivate(false)
	is_channeling = false
	_hold_timer = 0.0
	low_hp_discount_used = false
	gauge = gauge_max if (is_supported() and not require_gauge_for_activation) else 0.0
	awakening_changed.emit(gauge, gauge_max)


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
	if not require_gauge_for_activation:
		return true
	var required: float = gauge_max
	if not low_hp_discount_used and player.max_hp > 0 and float(player.hp) <= float(player.max_hp) * low_hp_threshold_ratio:
		required = gauge_max * low_hp_cost_ratio
	return gauge >= required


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
			player.animated_sprite.modulate = Color(1.0 + 0.45 * ratio, 1.0 + 0.35 * ratio, 1.0 - 0.15 * ratio, 1.0)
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


func _activate() -> void:
	is_channeling = false
	_hold_timer = 0.0
	is_active = true
	time_remaining = stand_duration

	if require_gauge_for_activation:
		var used_discount: bool = (not low_hp_discount_used) and player.max_hp > 0 and float(player.hp) <= float(player.max_hp) * low_hp_threshold_ratio and gauge < gauge_max
		if used_discount:
			low_hp_discount_used = true
		gauge = 0.0
		awakening_changed.emit(gauge, gauge_max)

	player.state = PlayerController.State.NORMAL
	player.animated_sprite.modulate = Color.WHITE
	player._invuln_timer = maxf(player._invuln_timer, 0.35)
	player._hit_flash_timer = 0.14
	player._hit_flash_color = Color(1.9, 1.72, 1.1, 1.0)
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


func _update_active_stand(delta: float) -> void:
	time_remaining = maxf(0.0, time_remaining - delta)
	_sync_stand_visual(delta, false)
	if time_remaining <= 0.0:
		deactivate(true)


func deactivate(emit_signal: bool = true) -> void:
	var was_active: bool = is_active
	is_active = false
	is_channeling = false
	_hold_timer = 0.0
	time_remaining = 0.0
	if player != null and player.state == PlayerController.State.STAND_ACTIVATE:
		player.state = PlayerController.State.NORMAL
		player.animated_sprite.modulate = Color.WHITE
	if _stand_ghost != null:
		_stand_ghost.visible = false
	if _halo_vfx != null:
		_halo_vfx.visible = false
	if emit_signal and was_active:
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
	_stand_ghost.modulate = stand_tint

	if show_halo_vfx and (_halo_vfx == null or not is_instance_valid(_halo_vfx)):
		var halo_inst: Node2D = HALO_VFX_SCRIPT.new() as Node2D
		_halo_vfx = halo_inst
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
	if snap:
		_stand_ghost.position = target_pos
	else:
		_stand_ghost.position = _stand_ghost.position.lerp(target_pos, clampf(stand_follow_speed * delta, 0.0, 1.0))
	_stand_ghost.scale = stand_scale
	_stand_ghost.flip_h = player.animated_sprite.flip_h
	# Léger scintillement doré et avertissement sur la dernière seconde
	var blink: float = 1.0
	if time_remaining <= 1.2:
		blink = 0.45 + 0.55 * absf(sin(time_remaining * 18.0))
	_stand_ghost.modulate = Color(stand_tint.r, stand_tint.g, stand_tint.b, stand_tint.a * blink)

	var anim: StringName = player.animated_sprite.animation
	if _stand_ghost.sprite_frames != null and _stand_ghost.sprite_frames.has_animation(anim):
		if _stand_ghost.animation != anim:
			_stand_ghost.play(anim)
		_stand_ghost.frame = player.animated_sprite.frame


func _emit_push_wave() -> void:
	if player == null or player.get_parent() == null:
		return
	# Onde visuelle dorée autour d'Hikari
	var frames_res: Resource = load(NOVA_FRAMES_PATH)
	if frames_res is SpriteFrames:
		var wave_vfx: AnimatedSprite2D = AnimatedSprite2D.new()
		var add_mat: CanvasItemMaterial = CanvasItemMaterial.new()
		add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		wave_vfx.material = add_mat
		wave_vfx.sprite_frames = frames_res as SpriteFrames
		wave_vfx.position = player.position + Vector2(0.0, -44.0)
		wave_vfx.scale = Vector2(1.35, 1.35)
		wave_vfx.animation_finished.connect(wave_vfx.queue_free)
		player.get_parent().add_child(wave_vfx)
		wave_vfx.play(&"nova")

	# Repousse les adversaires proches sans leur infliger de dégâts létaux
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
