class_name PlayerController
extends CharacterBody2D

signal health_changed(current: int, maximum: int)
signal mana_changed(current: int, maximum: int)
signal guard_changed(current: float, maximum: float)
signal awakening_changed(current: float, maximum: float)
signal stand_changed(active: bool, stand_name: String)
signal awakening_flash_requested(dim_alpha: float, dim_duration: float)
signal attack_started(attack_name: String)
signal player_damaged(amount: int)
signal player_knocked_out(player_id: int)

const PROJECTILE: PackedScene = preload("res://scenes/pojectile.tscn")
const CHARGE_AURA_SCENE: PackedScene = preload("res://assets/effects/charge_aura.tscn")
const DUST_PUFF_SCENE: PackedScene = preload("res://assets/effects/dust_puff.tscn")
const HIT_SPARK_SCENE: PackedScene = preload("res://assets/effects/hit_spark.tscn")
const BLOCK_SPARK_SCENE: PackedScene = preload("res://assets/effects/block_spark.tscn")
const FLOATING_DAMAGE_SCENE: PackedScene = preload("res://assets/effects/floating_damage.tscn")

const SFX_JUMP: AudioStream = preload("res://assets/sounds/jump.wav")
const SFX_JUMP_BOOST: AudioStream = preload("res://assets/sounds/jump_boost.wav")
const SFX_PUNCH_LIGHT: AudioStream = preload("res://assets/sounds/punch_light.wav")
const SFX_HIT_HEAVY: AudioStream = preload("res://assets/sounds/hit_heavy.wav")
const SFX_GUARD: AudioStream = preload("res://assets/sounds/guard_block.wav")
const SFX_SPECIAL: AudioStream = preload("res://assets/sounds/special_cast.wav")
const SFX_KO: AudioStream = preload("res://assets/sounds/ko_impact.wav")

enum State { NORMAL, ATTACK, CHARGE, HIT, KNOCKDOWN, GETUP, KO, GUARD, STUNNED, GRAB, GRAB_WHIFF, THROW, THROWN, COUNTER_STANCE, STAND_ACTIVATE }
enum CounterKind { NONE, PHYSICAL_FIRE, BLAST_REFLECT, GRAB_COUNTER }

@export var player_id: int = 1
@export var character_data: CharacterData
@export var max_hp: int = 100
@export var max_mp: int = 100

@export_group("Mouvement")
@export var walk_speed: float = 260.0
@export var run_multiplier: float = 1.7
@export var dash_speed: float = 760.0
@export var dash_duration: float = 0.16
@export var dash_cooldown: float = 0.45
@export var dash_double_tap_window: float = 0.28
@export var depth_speed: float = 180.0
@export var acceleration: float = 2200.0
@export var friction: float = 2600.0
@export var jump_velocity: float = 520.0
@export var gravity: float = 1700.0
@export var leap_speed: float = 900.0
@export var leap_height: float = 400.0
@export var leap_cost: int = 10
@export var depth_hit_tolerance: float = 30.0
@export var knockback_friction: float = 950.0
@export var default_knockdown_duration: float = 0.75
@export var getup_invuln_duration: float = 0.6

@export_group("Garde Semi-Auto")
@export var guard_max: float = 100.0
@export var guard_regen_delay: float = 1.5
@export var guard_regen_rate: float = 28.0
@export var guard_break_stun_duration: float = 1.0
@export var guard_blockstun_duration: float = 0.22

@export_group("Grab & Projection")
@export var grab_range: float = 68.0
@export var grab_depth_tolerance: float = 28.0
@export var grab_damage: int = 12
@export var grab_hold_duration: float = 0.35
@export var grab_whiff_recovery: float = 0.5
@export var grab_throw_recovery: float = 0.25
@export var grab_throw_force: Vector2 = Vector2(460.0, 290.0)
@export var grab_knockdown_duration: float = 0.85
@export var combo_input_tolerance: float = 0.10

@export_group("Contre-Attaque (Issa)")
@export var counter_stance_duration: float = 0.85
@export var counter_fire_spawn_delay: float = 0.09

@export_group("Dash-Kick Solaire (Hikari)")
@export var solar_dash_speed: float = 720.0
@export var solar_dash_delay: float = 0.065
@export var solar_dash_duration: float = 0.34

@onready var shadow: Sprite2D = $Shadow
@onready var visual_root: Node2D = $VisualRoot
@onready var animated_sprite: AnimatedSprite2D = $VisualRoot/AnimatedSprite2D
@onready var effects: Node2D = $VisualRoot/Effects
@onready var hurtbox: Area2D = $Hurtbox
@onready var attack_pivot: Node2D = $AttackPivot
@onready var hitbox: Area2D = $AttackPivot/Hitbox
@onready var state_machine: Node = $StateMachine
@onready var awakening: AwakeningComponent = get_node_or_null("Awakening") as AwakeningComponent

var hp: int = 100
var mp: int = 100
var guard_gauge: float = 100.0
var z_pos: float = 0.0
var facing: int = 1

var is_attacking: bool:
	get:
		return state in [
			State.ATTACK, State.HIT, State.KNOCKDOWN, State.GETUP, State.KO,
			State.GUARD, State.STUNNED, State.GRAB, State.GRAB_WHIFF, State.THROW, State.THROWN,
			State.COUNTER_STANCE, State.STAND_ACTIVATE
		]

var is_invulnerable: bool:
	get:
		return state in [State.KNOCKDOWN, State.GETUP, State.KO] or _invuln_timer > 0.0

var is_charging: bool:
	get:
		return state == State.CHARGE

var z_velocity: float = 0.0
var charge_time: float = 0.0
var is_running: bool = false
var _charge_recent_timer: float = 0.0
var _awaken_recent_timer: float = 0.0
var _pending_grab_timer: float = 0.0
var state: State = State.NORMAL
var is_leaping: bool = false
var controls_locked: bool = false

# Étape du combo (système Personne A)
var combo_step: int = 0
var combo_queued: bool = false

var _sfx_player: AudioStreamPlayer
var _charge_aura: Node2D
var _was_running: bool = false
var _dust_cooldown: float = 0.0
var _run_tap_timer: float = 0.0
var _dash_timer: float = 0.0
var _dash_cooldown_timer: float = 0.0
var _dash_dir: int = 1
var _knockback_velocity: Vector2 = Vector2.ZERO
var _knockdown_timer: float = 0.0
var _invuln_timer: float = 0.0
var _invuln_blink_time: float = 0.0
var _hit_flash_timer: float = 0.0
var _hit_flash_color: Color = Color(2.3, 2.3, 2.3, 1.0)

var _guard_blockstun_timer: float = 0.0
var _guard_regen_delay_timer: float = 0.0
var _stun_timer: float = 0.0
var _stun_shake_time: float = 0.0

var _grab_timer: float = 0.0
var carried_item: Node2D
var fire_pillar: Node2D
var _holding_fire_pose: bool = false
var _counter_kind: CounterKind = CounterKind.NONE
var _counter_timer: float = 0.0
var _counter_pulse_time: float = 0.0
var _pending_counter_atk: AttackData
var _fire_spawn_timer: float = 0.0
var _dash_kick_delay: float = 0.0
var _dash_kick_timer: float = 0.0
var _dash_kick_atk: AttackData
var _dash_kick_hit_targets: Array[Node] = []
var stand_active: bool:
	get:
		return awakening != null and awakening.is_active
var _grab_target: PlayerController
var _grabber: PlayerController


func _ready() -> void:
	if character_data != null:
		_load_stats_from_character_data(character_data)
	hp = max_hp
	mp = max_mp
	guard_gauge = guard_max
	facing = 1 if player_id == 1 else -1
	_apply_facing()
	animated_sprite.modulate = Color.WHITE
	animated_sprite.animation_finished.connect(_on_animation_finished)
	add_to_group("players")

	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.volume_db = -3.0
	add_child(_sfx_player)

	_ensure_awakening_component()

	health_changed.emit(hp, max_hp)
	mana_changed.emit(mp, max_mp)
	guard_changed.emit(guard_gauge, guard_max)


func _ensure_awakening_component() -> void:
	if awakening == null:
		awakening = AwakeningComponent.new()
		awakening.name = "Awakening"
		add_child(awakening)
	if not awakening.awakening_changed.is_connected(_on_awakening_changed):
		awakening.awakening_changed.connect(_on_awakening_changed)
	if not awakening.awakening_state_changed.is_connected(_on_awakening_state_changed):
		awakening.awakening_state_changed.connect(_on_awakening_state_changed)
	awakening.setup(self)


func _on_awakening_changed(current: float, maximum: float) -> void:
	awakening_changed.emit(current, maximum)


func _on_awakening_state_changed(active: bool, stand_name: String, dim_alpha: float, dim_duration: float) -> void:
	stand_changed.emit(active, stand_name)
	if active and dim_alpha > 0.0:
		awakening_flash_requested.emit(dim_alpha, dim_duration)


func reset_for_round() -> void:
	if awakening != null:
		awakening.reset_for_round()


func apply_repulsion(push_dir: int, force: Vector2) -> void:
	if hp <= 0 or is_invulnerable or state == State.THROWN:
		return
	_release_held_target_if_any()
	_set_charge_aura(false)
	_holding_fire_pose = false
	_dash_kick_delay = 0.0
	_dash_kick_timer = 0.0
	_dash_kick_hit_targets.clear()
	var dir: int = push_dir if push_dir != 0 else -facing
	_knockback_velocity = Vector2(float(dir) * force.x, 0.0)
	if force.y > 0.0:
		z_velocity = maxf(z_velocity, force.y)
	state = State.HIT
	_hit_flash_timer = 0.07
	_hit_flash_color = Color(1.9, 1.75, 1.15, 1.0)
	_spawn_ground_vfx(BLOCK_SPARK_SCENE, Vector2(0.0, -48.0))
	_play_anim(&"hit")


func apply_character_data(data: CharacterData) -> void:
	if data == null:
		return
	character_data = data
	_load_stats_from_character_data(data)
	if awakening != null:
		awakening.reset_for_round()
	hp = max_hp
	mp = max_mp
	guard_gauge = guard_max
	if data.sprite_frames != null and animated_sprite != null:
		animated_sprite.sprite_frames = data.sprite_frames
		_play_anim(&"idle")
	if _charge_aura != null and _charge_aura.has_method("set_aura_color"):
		_charge_aura.call("set_aura_color", data.aura_color)
	health_changed.emit(hp, max_hp)
	mana_changed.emit(mp, max_mp)
	guard_changed.emit(guard_gauge, guard_max)


func _load_stats_from_character_data(data: CharacterData) -> void:
	max_hp = data.max_hp
	max_mp = data.max_mp
	walk_speed = data.walk_speed
	run_multiplier = data.run_multiplier
	depth_speed = data.depth_speed
	jump_velocity = data.jump_velocity
	leap_speed = data.leap_speed
	leap_height = data.leap_height
	leap_cost = data.leap_cost
	knockback_friction = data.knockback_friction
	default_knockdown_duration = data.default_knockdown_duration
	getup_invuln_duration = data.getup_invuln_duration
	guard_max = data.guard_max
	guard_regen_delay = data.guard_regen_delay
	guard_regen_rate = data.guard_regen_rate
	guard_break_stun_duration = data.guard_break_stun_duration
	guard_blockstun_duration = data.guard_blockstun_duration
	grab_range = data.grab_range
	grab_depth_tolerance = data.grab_depth_tolerance
	grab_damage = data.grab_damage
	grab_hold_duration = data.grab_hold_duration
	grab_whiff_recovery = data.grab_whiff_recovery
	grab_throw_recovery = data.grab_throw_recovery
	grab_throw_force = data.grab_throw_force
	grab_knockdown_duration = data.grab_knockdown_duration


func set_controls_locked(locked: bool) -> void:
	controls_locked = locked
	if locked:
		_set_charge_aura(false)
		_holding_fire_pose = false
		_counter_kind = CounterKind.NONE
		_counter_timer = 0.0
		_fire_spawn_timer = 0.0
		_dash_kick_delay = 0.0
		_dash_kick_timer = 0.0
		_dash_kick_hit_targets.clear()
		_charge_recent_timer = 0.0
		_awaken_recent_timer = 0.0
		_pending_grab_timer = 0.0
		_run_tap_timer = 0.0
		_dash_timer = 0.0
		_dash_cooldown_timer = 0.0
		if state in [State.CHARGE, State.GUARD, State.COUNTER_STANCE]:
			state = State.NORMAL
			animated_sprite.modulate = Color.WHITE
		velocity = Vector2.ZERO
		is_running = false
		_play_anim(&"idle")


func _physics_process(delta: float) -> void:
	hitbox.monitoring = true
	if _dust_cooldown > 0.0:
		_dust_cooldown = maxf(0.0, _dust_cooldown - delta)
	_update_guard_and_stun(delta)
	_update_grab_states(delta)
	_update_counter_state(delta)
	if awakening != null:
		awakening.process_step(delta)
	_update_solar_dash(delta)
	_update_knockdown_and_invuln(delta)
	if _holding_fire_pose and _fire_spawn_timer <= 0.0 and not is_instance_valid(fire_pillar):
		_holding_fire_pose = false
		if state == State.ATTACK and not animated_sprite.is_playing():
			state = State.NORMAL
	if controls_locked:
		velocity = Vector2.ZERO
		move_and_slide()
		return
	_move(delta)
	_jump(delta)
	_charge(delta)
	_attack(delta)
	_update_animation()


func _update_guard_and_stun(delta: float) -> void:
	if state == State.GUARD:
		_guard_blockstun_timer = maxf(0.0, _guard_blockstun_timer - delta)
		if _guard_blockstun_timer <= 0.0:
			state = State.NORMAL

	if state == State.STUNNED:
		_stun_timer = maxf(0.0, _stun_timer - delta)
		_stun_shake_time += delta
		visual_root.position.x = sin(_stun_shake_time * 42.0) * 3.5
		if _hit_flash_timer <= 0.0:
			var pulse: float = 0.72 + 0.28 * sin(_stun_shake_time * 18.0)
			animated_sprite.modulate = Color(1.0, pulse, 1.0, 1.0)
		if _stun_timer <= 0.0:
			visual_root.position.x = 0.0
			animated_sprite.modulate = Color.WHITE
			guard_gauge = guard_max
			guard_changed.emit(guard_gauge, guard_max)
			state = State.NORMAL
		return

	if _guard_regen_delay_timer > 0.0:
		_guard_regen_delay_timer = maxf(0.0, _guard_regen_delay_timer - delta)
	elif guard_gauge < guard_max and state != State.KO:
		guard_gauge = minf(guard_max, guard_gauge + guard_regen_rate * delta)
		guard_changed.emit(guard_gauge, guard_max)


func _update_grab_states(delta: float) -> void:
	if state == State.GRAB:
		_grab_timer = maxf(0.0, _grab_timer - delta)
		# Permet de choisir la direction de projection (Gauche / Droite) pendant la saisie
		var steer_x: float = Input.get_axis(get_input_action("move_left"), get_input_action("move_right"))
		if steer_x < -0.25 and facing != -1:
			facing = -1
			_apply_facing()
		elif steer_x > 0.25 and facing != 1:
			facing = 1
			_apply_facing()

		if _grab_target != null and is_instance_valid(_grab_target) and _grab_target.state == State.THROWN:
			_grab_target.facing = -facing
			_grab_target._apply_facing()
			_grab_target.global_position = global_position + Vector2(float(facing) * 46.0, 0.0)
		else:
			_grab_target = null
			state = State.NORMAL
			return
		if _grab_timer <= 0.0:
			_execute_throw()
	elif state == State.GRAB_WHIFF:
		_grab_timer = maxf(0.0, _grab_timer - delta)
		if _grab_timer <= 0.0:
			state = State.NORMAL
	elif state == State.THROW:
		_grab_timer = maxf(0.0, _grab_timer - delta)
		if _grab_timer <= 0.0:
			state = State.NORMAL
	elif state == State.THROWN:
		if _grabber == null or not is_instance_valid(_grabber) or _grabber.state != State.GRAB:
			_grabber = null
			state = State.NORMAL


func _update_counter_state(delta: float) -> void:
	if _fire_spawn_timer > 0.0:
		_fire_spawn_timer = maxf(0.0, _fire_spawn_timer - delta)
		if _fire_spawn_timer <= 0.0 and state == State.ATTACK and _holding_fire_pose:
			_spawn_issa_fire_pillar(_pending_counter_atk)
	if state != State.COUNTER_STANCE:
		return
	_counter_timer = maxf(0.0, _counter_timer - delta)
	_counter_pulse_time += delta
	if _hit_flash_timer <= 0.0:
		var glow: float = 1.0 + 0.3 * absf(sin(_counter_pulse_time * 14.0))
		if _counter_kind == CounterKind.BLAST_REFLECT:
			animated_sprite.modulate = Color(0.85, glow * 1.12, glow * 1.25, 1.0)
		else:
			animated_sprite.modulate = Color(glow * 1.15, 0.88, 0.85, 1.0)
	if _counter_timer <= 0.0:
		animated_sprite.modulate = Color.WHITE
		_counter_kind = CounterKind.NONE
		state = State.NORMAL


func _update_solar_dash(delta: float) -> void:
	if _dash_kick_delay <= 0.0 and _dash_kick_timer <= 0.0:
		return
	if state != State.ATTACK:
		_dash_kick_delay = 0.0
		_dash_kick_timer = 0.0
		_dash_kick_hit_targets.clear()
		return
	if _dash_kick_delay > 0.0:
		_dash_kick_delay = maxf(0.0, _dash_kick_delay - delta)
		if _dash_kick_delay <= 0.0:
			_spawn_ground_vfx(DUST_PUFF_SCENE, Vector2(-18.0 * float(facing), 0.0))
		return
	_dash_kick_timer = maxf(0.0, _dash_kick_timer - delta)
	var dash_spd: float = _dash_kick_atk.projectile_speed if (_dash_kick_atk != null and _dash_kick_atk.projectile_speed > 100.0) else solar_dash_speed
	velocity = Vector2(float(facing) * dash_spd, 0.0)
	move_and_slide()
	if _dust_cooldown <= 0.0:
		_spawn_ground_vfx(DUST_PUFF_SCENE, Vector2(-22.0 * float(facing), 0.0))
		_dust_cooldown = 0.09
	_check_solar_dash_hits()
	if _dash_kick_timer <= 0.0:
		velocity = Vector2.ZERO
		_dash_kick_hit_targets.clear()


func _check_solar_dash_hits() -> void:
	var dmg: int = _dash_kick_atk.damage if _dash_kick_atk != null else 14
	var hit_info: Dictionary = {
		"direction": facing,
		"attacker": self,
		"is_projectile": false,
		"knockback": _dash_kick_atk.knockback if _dash_kick_atk != null else Vector2(480.0, 220.0),
		"guard_knockback_ratio": _dash_kick_atk.guard_knockback_ratio if _dash_kick_atk != null else 0.55,
		"guard_damage": _dash_kick_atk.guard_damage if _dash_kick_atk != null else 38.0,
		"causes_knockdown": _dash_kick_atk.causes_knockdown if _dash_kick_atk != null else true,
		"knockdown_duration": _dash_kick_atk.knockdown_duration if _dash_kick_atk != null else 0.8,
		"hitstop_duration": _dash_kick_atk.hitstop_duration if _dash_kick_atk != null else 0.07,
	}
	for node: Node in get_tree().get_nodes_in_group("players"):
		if not (node is PlayerController):
			continue
		var target: PlayerController = node as PlayerController
		if target == self or target in _dash_kick_hit_targets or target.hp <= 0 or target.is_invulnerable:
			continue
		var gap: Vector2 = target.global_position - global_position
		if absf(gap.x) <= 62.0 and absf(gap.y) <= depth_hit_tolerance and absf(target.z_pos - z_pos) <= 95.0:
			_dash_kick_hit_targets.append(target)
			target.take_damage(dmg, hit_info)
	for area: Area2D in hitbox.get_overlapping_areas():
		var prop: Node = area.get_parent()
		if prop == null or prop == self or prop in _dash_kick_hit_targets:
			continue
		if prop.has_method("take_hit"):
			_dash_kick_hit_targets.append(prop)
			prop.call("take_hit", 2)


func _update_knockdown_and_invuln(delta: float) -> void:
	if state == State.KNOCKDOWN and z_pos <= 0.0:
		_knockdown_timer = maxf(0.0, _knockdown_timer - delta)
		if _knockdown_timer <= 0.0:
			_start_getup()

	if _hit_flash_timer > 0.0:
		_hit_flash_timer = maxf(0.0, _hit_flash_timer - delta)
		animated_sprite.modulate = _hit_flash_color
		if _hit_flash_timer <= 0.0 and _invuln_timer <= 0.0 and state != State.STUNNED:
			animated_sprite.modulate = Color.WHITE
		return

	if _invuln_timer > 0.0:
		_invuln_timer = maxf(0.0, _invuln_timer - delta)
		_invuln_blink_time += delta
		var alpha: float = 0.42 if int(_invuln_blink_time * 22.0) % 2 == 0 else 1.0
		animated_sprite.modulate = Color(1.0, 1.0, 1.0, alpha)
		if _invuln_timer <= 0.0:
			animated_sprite.modulate = Color.WHITE
			_invuln_blink_time = 0.0


func _start_getup() -> void:
	state = State.GETUP
	_knockback_velocity = Vector2.ZERO
	if animated_sprite.sprite_frames != null and animated_sprite.sprite_frames.has_animation(&"getup"):
		_play_anim(&"getup")
	else:
		_finish_getup()


func _finish_getup() -> void:
	state = State.NORMAL
	_invuln_timer = getup_invuln_duration
	_invuln_blink_time = 0.0


func _move(delta: float) -> void:
	if state in [State.GRAB, State.GRAB_WHIFF, State.THROW, State.THROWN, State.COUNTER_STANCE, State.STAND_ACTIVATE]:
		velocity = Vector2.ZERO
		is_running = false
		_was_running = false
		if state != State.THROWN:
			move_and_slide()
		return

	if _dash_kick_delay > 0.0 or _dash_kick_timer > 0.0:
		is_running = false
		_was_running = false
		return

	# Applique le recul (knockback) pendant HIT / KNOCKDOWN / GETUP / KO / STUNNED / GUARD
	if state in [State.HIT, State.KNOCKDOWN, State.GETUP, State.KO, State.STUNNED]:
		_knockback_velocity = _knockback_velocity.move_toward(Vector2.ZERO, knockback_friction * delta)
		velocity = _knockback_velocity
		move_and_slide()
		is_running = false
		_was_running = false
		return

	if state == State.GUARD:
		_knockback_velocity = _knockback_velocity.move_toward(Vector2.ZERO, knockback_friction * 1.4 * delta)
		velocity = _knockback_velocity
		move_and_slide()
		is_running = false
		_was_running = false
		return

	var direction: Vector2 = Input.get_vector(
		get_input_action("move_left"), get_input_action("move_right"),
		get_input_action("move_up"), get_input_action("move_down")
	)

	if is_charging:
		direction = Vector2.ZERO

	if is_instance_valid(fire_pillar) or _holding_fire_pose:
		direction = Vector2.ZERO

	var target: Vector2 = direction * Vector2(walk_speed, depth_speed)

	var joy_dev: int = ControlsConfig.get_player_device(player_id)
	var stick: Vector2 = Vector2.ZERO
	var pads: PackedInt32Array = Input.get_connected_joypads()
	var pad: int = joy_dev
	if not pads.has(pad) and pads.size() >= player_id:
		pad = pads[player_id - 1]
	if pads.has(pad):
		stick = Vector2(
			Input.get_joy_axis(pad, JOY_AXIS_LEFT_X),
			Input.get_joy_axis(pad, JOY_AXIS_LEFT_Y)
		)
	var run_action: StringName = get_input_action("run")
	if _run_tap_timer > 0.0:
		_run_tap_timer = maxf(0.0, _run_tap_timer - delta)
	if _dash_cooldown_timer > 0.0:
		_dash_cooldown_timer = maxf(0.0, _dash_cooldown_timer - delta)

	# Double pression sur Course (double R2 manette / double Shift J1 / double I J2) -> Dash avant rapide
	if InputMap.has_action(run_action) and Input.is_action_just_pressed(run_action):
		var can_dash: bool = state == State.NORMAL and not is_attacking and not is_charging and not _holding_fire_pose and not is_instance_valid(fire_pillar)
		if can_dash and _run_tap_timer > 0.0 and _dash_cooldown_timer <= 0.0:
			_run_tap_timer = 0.0
			_sync_facing_from_input()
			_dash_dir = facing
			_dash_timer = dash_duration
			_dash_cooldown_timer = dash_cooldown
			is_running = true
			_play_sfx(SFX_JUMP_BOOST)
			_spawn_ground_vfx(DUST_PUFF_SCENE, Vector2(-18.0 * float(_dash_dir), -z_pos))
			_spawn_dash_afterimage()
		else:
			_run_tap_timer = dash_double_tap_window

	if _dash_timer > 0.0:
		if state != State.NORMAL or is_attacking or is_charging:
			_dash_timer = 0.0
		else:
			_dash_timer = maxf(0.0, _dash_timer - delta)
			is_running = true
			velocity = Vector2(float(_dash_dir) * dash_speed, direction.y * depth_speed * 0.45)
			move_and_slide()
			if _dust_cooldown <= 0.0:
				_spawn_ground_vfx(DUST_PUFF_SCENE, Vector2(-18.0 * float(_dash_dir), -z_pos))
				_spawn_dash_afterimage()
				_dust_cooldown = 0.075
			_was_running = true
			return

	var run_pressed: bool = InputMap.has_action(run_action) and Input.is_action_pressed(run_action)
	is_running = direction != Vector2.ZERO and (stick.length() > 0.8 or run_pressed)
	if is_running:
		target *= run_multiplier
		if z_pos == 0.0 and (not _was_running or _dust_cooldown <= 0.0):
			_spawn_ground_vfx(DUST_PUFF_SCENE, Vector2(-14.0 * float(facing), 0.0))
			_dust_cooldown = 0.25

	if is_leaping:
		target.x = float(facing) * leap_speed
		velocity.x = target.x

	var rate: float = friction if direction == Vector2.ZERO else acceleration
	velocity = velocity.move_toward(target, rate * delta)
	move_and_slide()

	if direction.x != 0.0 and not is_attacking:
		facing = 1 if direction.x > 0.0 else -1
		_apply_facing()

	_was_running = is_running


# Saut simulé + Saut boosté (système Personne A)
func _jump(delta: float) -> void:
	if not is_attacking and not is_instance_valid(fire_pillar) and not _holding_fire_pose and Input.is_action_just_pressed(get_input_action("jump")):
		if z_pos == 0.0:
			z_velocity = jump_velocity
			_play_sfx(SFX_JUMP)
			_spawn_ground_vfx(DUST_PUFF_SCENE, Vector2.ZERO)
		elif not is_leaping and mp >= leap_cost:
			mp -= leap_cost
			mana_changed.emit(mp, max_mp)
			is_leaping = true
			z_velocity = leap_height
			_play_sfx(SFX_JUMP_BOOST)
			_spawn_ground_vfx(DUST_PUFF_SCENE, Vector2(-12.0 * float(facing), -z_pos))

	if z_pos > 0.0 or z_velocity > 0.0:
		z_velocity -= gravity * delta
		z_pos = maxf(z_pos + z_velocity * delta, 0.0)
		if z_pos == 0.0:
			z_velocity = 0.0
			is_leaping = false
			_spawn_ground_vfx(DUST_PUFF_SCENE, Vector2.ZERO)

	visual_root.position.y = -z_pos
	var shadow_scale: float = clampf(1.0 - (z_pos / 320.0), 0.45, 1.0)
	shadow.scale = Vector2(shadow_scale, shadow_scale)


# Charge d'énergie + VFX ChargeAura
func _charge(delta: float) -> void:
	var charge_action: StringName = get_input_action("charge")
	var wants_charge: bool = InputMap.has_action(charge_action) and Input.is_action_pressed(charge_action) and z_pos == 0.0
	if wants_charge and state == State.NORMAL:
		state = State.CHARGE
		_set_charge_aura(true)
	elif not wants_charge and state == State.CHARGE:
		state = State.NORMAL
		_set_charge_aura(false)

	if state != State.CHARGE:
		charge_time = 0.0
		return

	charge_time += delta
	if charge_time >= 0.1:
		charge_time = 0.0
		mp = mini(mp + 2, max_mp)
		mana_changed.emit(mp, max_mp)


# Attaque combo 3 coups + Grab (Bas + Attaque) + Techniques Spé par combinaison (Charge + [Direction] + Attaque)
# Les combinaisons à 3 touches sont prioritaires sur Bas + Attaque avec une tolérance de combo_input_tolerance (~0,1 s).
func _attack(delta: float) -> void:
	var sp_atk: AttackData = character_data.get_primary_special() if character_data != null else null
	var sp_cost: int = sp_atk.mana_cost if sp_atk != null else 25
	var sp_anim: StringName = sp_atk.animation_name if sp_atk != null else &"special"
	var sp_sfx: AudioStream = sp_atk.sfx if (sp_atk != null and sp_atk.sfx != null) else SFX_SPECIAL

	var charge_action: StringName = get_input_action("charge")
	var awaken_action: StringName = get_input_action("awaken")
	var charge_held: bool = InputMap.has_action(charge_action) and Input.is_action_pressed(charge_action)
	var awaken_held: bool = InputMap.has_action(awaken_action) and Input.is_action_pressed(awaken_action)

	if charge_held:
		_charge_recent_timer = combo_input_tolerance
	else:
		_charge_recent_timer = maxf(0.0, _charge_recent_timer - delta)

	if awaken_held:
		_awaken_recent_timer = combo_input_tolerance
	else:
		_awaken_recent_timer = maxf(0.0, _awaken_recent_timer - delta)

	# Résolution du Grab différé (0,1 s) : si Charge ou Éveil arrive dans la fenêtre, la combinaison à 3 touches gagne !
	if _pending_grab_timer > 0.0:
		if not (state in [State.NORMAL, State.CHARGE]) or z_pos > 0.0:
			_pending_grab_timer = 0.0
		elif charge_held:
			_pending_grab_timer = 0.0
			var late_dir: Vector2 = Input.get_vector(
				get_input_action("move_left"), get_input_action("move_right"),
				get_input_action("move_up"), get_input_action("move_down")
			)
			if late_dir.y <= 0.35 and absf(late_dir.x) <= 0.35:
				late_dir.y = 1.0
			_execute_special_combo(sp_atk, sp_cost, sp_anim, sp_sfx, late_dir)
			return
		elif stand_active and awaken_held and awakening != null and awakening.try_finisher():
			_pending_grab_timer = 0.0
			return
		else:
			_pending_grab_timer = maxf(0.0, _pending_grab_timer - delta)
			if _pending_grab_timer <= 0.0:
				_sync_facing_from_input()
				_try_grab()
				return

	if not Input.is_action_just_pressed(get_input_action("attack")):
		return

	if carried_item != null and is_instance_valid(carried_item) and not is_attacking:
		_pending_grab_timer = 0.0
		_sync_facing_from_input()
		state = State.ATTACK
		combo_step = 0
		combo_queued = false
		_play_anim(&"attack1")
		carried_item.call("throw_from", self)
		return

	if state == State.ATTACK:
		combo_queued = combo_step > 0
		return

	if is_attacking:
		return

	# Priorité 1 : Coup final pendant l'Éveil (awaken + Attaque, tolérance 0,1 s)
	if stand_active and (awaken_held or _awaken_recent_timer > 0.0):
		_pending_grab_timer = 0.0
		if awakening != null and awakening.try_finisher():
			return

	# Priorité 2 : Techniques Spé par combinaison (Charge + [Direction] + Attaque, prioritaire sur Grab)
	if charge_held or _charge_recent_timer > 0.0:
		_pending_grab_timer = 0.0
		var dir_input: Vector2 = Input.get_vector(
			get_input_action("move_left"), get_input_action("move_right"),
			get_input_action("move_up"), get_input_action("move_down")
		)
		_execute_special_combo(sp_atk, sp_cost, sp_anim, sp_sfx, dir_input)
		return

	# Priorité 3 : Grab (Bas + Attaque au sol) avec fenêtre 0,1 s pour laisser passer une combinaison 3 touches
	var holding_down: bool = Input.is_action_pressed(get_input_action("move_down"))
	if holding_down and state == State.NORMAL and z_pos <= 0.0:
		if combo_input_tolerance > 0.0:
			_pending_grab_timer = combo_input_tolerance
		else:
			_sync_facing_from_input()
			_try_grab()
		return

	# Priorité 4 : Combo de base (Coup 1)
	_sync_facing_from_input()
	_set_charge_aura(false)
	state = State.ATTACK
	combo_queued = false
	combo_step = 1
	var atk1: AttackData = character_data.get_combo_attack(1) if character_data != null else null
	var anim1: StringName = atk1.animation_name if atk1 != null else &"attack1"
	var dmg1: int = atk1.damage if atk1 != null else 8
	var sfx1: AudioStream = atk1.sfx if (atk1 != null and atk1.sfx != null) else SFX_PUNCH_LIGHT
	_play_anim(anim1)
	attack_started.emit(String(anim1))
	_play_sfx(sfx1)
	_punch(atk1, dmg1)


func _execute_special_combo(sp_atk: AttackData, sp_cost: int, sp_anim: StringName, sp_sfx: AudioStream, dir_input: Vector2) -> void:
	var is_horizontal: bool = absf(dir_input.x) > 0.35 and absf(dir_input.x) >= absf(dir_input.y)
	var is_down: bool = (not is_horizontal) and dir_input.y > 0.35
	var is_up: bool = (not is_horizontal) and dir_input.y < -0.35

	# Issa : Posture Feu = Spécial Neutre uniquement ; Contre-Blast = Avant ; Bas & Haut libres
	if character_data != null and character_data.id == "issa":
		if is_down or is_up:
			return
		if mp < sp_cost:
			return
		_sync_facing_from_input()
		_set_charge_aura(false)
		combo_queued = false
		combo_step = 0
		mp -= sp_cost
		mana_changed.emit(mp, max_mp)
		var kind: CounterKind = CounterKind.BLAST_REFLECT if is_horizontal else CounterKind.PHYSICAL_FIRE
		_enter_issa_counter_stance(sp_atk, kind)
		return

	# Hikari : en mode Éveil (Aura Lumineuse), Haut = Épées Orbitales, Avant = Épée Téléguidée, Neutre = Dash-Kick Solaire
	if character_data != null and character_data.id == "hikari":
		if is_up:
			if stand_active and awakening != null:
				awakening.summon_orbit_swords()
			return
		if is_horizontal and stand_active and awakening != null:
			awakening.launch_homing_sword()
			return
		if is_down:
			return
		if mp < sp_cost:
			return
		_sync_facing_from_input()
		_set_charge_aura(false)
		state = State.ATTACK
		combo_queued = false
		combo_step = 0
		mp -= sp_cost
		mana_changed.emit(mp, max_mp)
		_play_anim(sp_anim)
		attack_started.emit(String(sp_anim))
		_play_sfx(sp_sfx)
		_shoot(sp_atk)
		return

	# Jay : en mode Éveil (Singularité), Avant = Attraction Gravitationnelle, Haut = Écrasement Gravitationnel, Neutre = Orbe de Répulsion
	if character_data != null and character_data.id == "jay":
		if is_up:
			if stand_active and awakening != null:
				awakening.cast_jay_gravity_crush()
			return
		if is_horizontal and stand_active and awakening != null:
			awakening.cast_jay_gravity_pull()
			return
		if is_down:
			return
		if mp < sp_cost:
			return
		_sync_facing_from_input()
		_set_charge_aura(false)
		state = State.ATTACK
		combo_queued = false
		combo_step = 0
		mp -= sp_cost
		mana_changed.emit(mp, max_mp)
		_play_anim(sp_anim)
		attack_started.emit(String(sp_anim))
		_play_sfx(sp_sfx)
		_shoot(sp_atk)
		return

	# Autres personnages : Spécial Bas et Spécial Haut restent libres (ne déclenchent pas Grab)
	if is_down or is_up:
		return
	if mp < sp_cost:
		return
	_sync_facing_from_input()
	_set_charge_aura(false)
	state = State.ATTACK
	combo_queued = false
	combo_step = 0
	mp -= sp_cost
	mana_changed.emit(mp, max_mp)
	_play_anim(sp_anim)
	attack_started.emit(String(sp_anim))
	_play_sfx(sp_sfx)
	_shoot(sp_atk)


func _try_grab() -> void:
	_set_charge_aura(false)
	combo_step = 0
	combo_queued = false
	is_running = false
	velocity = Vector2.ZERO

	var target: PlayerController = _find_grab_target()
	if target == null:
		state = State.GRAB_WHIFF
		_grab_timer = grab_whiff_recovery
		_play_anim_fallback(&"grab_whiff", &"attack1")
		attack_started.emit("grab_whiff")
		_play_sfx(SFX_PUNCH_LIGHT)
		_spawn_floating_text("MISS", Color(0.75, 0.78, 0.86, 0.9), 0.88)
		return

	_grab_target = target
	state = State.GRAB
	_grab_timer = grab_hold_duration
	_play_anim_fallback(&"grab", &"attack1")
	attack_started.emit("grab")
	_play_sfx(SFX_PUNCH_LIGHT)
	_spawn_floating_text("GRAB!", Color(1.0, 0.68, 0.24, 1.0), 1.15)
	target.enter_thrown_state(self)


func _find_grab_target() -> PlayerController:
	var best_target: PlayerController
	var best_dist: float = INF
	for node: Node in get_tree().get_nodes_in_group("players"):
		if node == self or not (node is PlayerController):
			continue
		var cand: PlayerController = node as PlayerController
		if cand.hp <= 0 or cand.is_invulnerable or cand.state == State.THROWN:
			continue
		if cand.z_pos > 36.0:
			continue
		var dy: float = absf(cand.global_position.y - global_position.y)
		if dy > grab_depth_tolerance:
			continue
		var forward_dx: float = (cand.global_position.x - global_position.x) * float(facing)
		if forward_dx < -14.0 or forward_dx > grab_range:
			continue
		if absf(forward_dx) < best_dist:
			best_dist = absf(forward_dx)
			best_target = cand
	return best_target


func _execute_throw() -> void:
	var target: PlayerController = _grab_target
	_grab_target = null
	state = State.THROW
	_grab_timer = grab_throw_recovery
	_play_anim_fallback(&"throw", &"attack3")
	attack_started.emit("throw")
	_play_sfx(SFX_HIT_HEAVY)

	if target != null and is_instance_valid(target):
		target.release_from_throw(grab_damage, facing, grab_throw_force, grab_knockdown_duration)


func enter_thrown_state(grabber_node: PlayerController) -> void:
	_release_held_target_if_any()
	_set_charge_aura(false)
	_grabber = grabber_node
	state = State.THROWN
	is_running = false
	is_leaping = false
	combo_step = 0
	combo_queued = false
	velocity = Vector2.ZERO
	_knockback_velocity = Vector2.ZERO
	z_pos = 0.0
	z_velocity = 0.0
	visual_root.position = Vector2.ZERO
	facing = -grabber_node.facing
	_apply_facing()
	global_position = grabber_node.global_position + Vector2(float(grabber_node.facing) * 46.0, 0.0)
	_play_anim_fallback(&"thrown", &"hit")


func _sync_facing_from_input() -> void:
	var dir_x: float = Input.get_axis(get_input_action("move_left"), get_input_action("move_right"))
	if dir_x < -0.2:
		facing = -1
		_apply_facing()
	elif dir_x > 0.2:
		facing = 1
		_apply_facing()


func release_from_throw(damage_amount: int, throw_dir: int, force: Vector2, kd_dur: float) -> void:
	_grabber = null
	state = State.NORMAL
	var hit_info: Dictionary = {
		"direction": throw_dir,
		"knockback": force,
		"causes_knockdown": true,
		"knockdown_duration": kd_dur,
		"hitstop_duration": 0.06,
		"unblockable": true,
	}
	take_damage(damage_amount, hit_info)


func _release_held_target_if_any() -> void:
	if _grab_target != null and is_instance_valid(_grab_target):
		if _grab_target.state == State.THROWN:
			_grab_target._grabber = null
			_grab_target.state = State.NORMAL
	_grab_target = null


# Garde semi-auto sans bouton :
# Au sol + tourné vers l'attaquant + immobile / recul / marche lente (pas course, attaque, saut, charge, hit, au sol, étourdi)
func _can_auto_guard(hit_dir: int) -> bool:
	if z_pos > 0.0:
		return false
	if is_running:
		return false
	if guard_gauge <= 0.0:
		return false
	if state != State.NORMAL and state != State.GUARD:
		return false
	# hit_dir = sens dans lequel le coup voyage : +1 vers la droite -> défenseur doit regarder à gauche (-1)
	return hit_dir == -facing


# Gestion des dégâts, garde semi-auto, brise-garde, recul (knockback), mise au sol, VFX et KO
func take_damage(amount: int, hit_info: Dictionary = {}) -> void:
	if hp <= 0 or is_invulnerable or state == State.THROWN:
		return

	_release_held_target_if_any()

	var hit_dir: int = int(hit_info.get("direction", -facing))
	if hit_dir == 0:
		hit_dir = -facing
	var kb: Vector2 = hit_info.get("knockback", Vector2(140.0, 0.0)) as Vector2
	var guard_kb_ratio: float = float(hit_info.get("guard_knockback_ratio", 0.45))
	var guard_dmg: float = float(hit_info.get("guard_damage", 20.0))
	var causes_kd: bool = bool(hit_info.get("causes_knockdown", false))
	var kd_duration: float = float(hit_info.get("knockdown_duration", default_knockdown_duration))
	var hitstop_dur: float = float(hit_info.get("hitstop_duration", 0.045))
	var unblockable: bool = bool(hit_info.get("unblockable", false))

	# Postures de Contre-Attaque d'Issa :
	# - PHYSICAL_FIRE : touché au corps-à-corps -> frappe au sol + Colonne de Feu accroupie
	# - BLAST_REFLECT : touché par un blast -> renvoi force ×2 et vitesse ×2 !
	var is_proj: bool = bool(hit_info.get("is_projectile", false))
	if state == State.COUNTER_STANCE:
		if _counter_kind == CounterKind.PHYSICAL_FIRE and not is_proj:
			_trigger_issa_fire_counter(hit_dir)
			return
		elif _counter_kind == CounterKind.BLAST_REFLECT and is_proj:
			var proj_node: Node = hit_info.get("projectile", null) as Node
			_trigger_issa_blast_reflect(hit_dir, proj_node)
			return

	var attacker_node: Node = hit_info.get("attacker", null) as Node
	var attacker_player: PlayerController = attacker_node as PlayerController if (attacker_node is PlayerController) else null
	var is_stand_echo: bool = bool(hit_info.get("is_stand_echo", false))

	var blocked: bool = (not unblockable) and _can_auto_guard(hit_dir)
	if blocked:
		if attacker_player != null and attacker_player != self and attacker_player.awakening != null:
			attacker_player.awakening.on_hit_dealt(amount, true, is_stand_echo)
		if awakening != null:
			awakening.on_hit_taken(amount, true, hit_dir)
		_guard_regen_delay_timer = guard_regen_delay
		guard_gauge = maxf(0.0, guard_gauge - guard_dmg)
		guard_changed.emit(guard_gauge, guard_max)

		# Jauge à zéro -> GARDE BRISÉE (étourdi 1 s)
		if guard_gauge <= 0.0:
			_set_charge_aura(false)
			state = State.STUNNED
			_stun_timer = guard_break_stun_duration
			_stun_shake_time = 0.0
			_knockback_velocity = Vector2(float(hit_dir) * kb.x * 0.7, 0.0)
			_hit_flash_timer = 0.14
			_hit_flash_color = Color(2.2, 0.65, 2.2, 1.0)
			_trigger_impact_juice(0.085, 8.2)
			_play_sfx(SFX_HIT_HEAVY)
			_spawn_ground_vfx(BLOCK_SPARK_SCENE, Vector2(18.0 * float(facing), -48.0))
			_spawn_floating_text("GUARD BREAK!", Color(1.0, 0.32, 0.86, 1.0), 1.35)
			_play_anim(&"hit")
			return

		# Blocage réussi
		var chip_dmg: int = maxi(1, int(round(float(amount) * 0.2)))
		hp = maxi(hp - chip_dmg, 1) # Un blocage réussi ne met jamais K.O. tant que la garde tient
		health_changed.emit(hp, max_hp)
		state = State.GUARD
		_guard_blockstun_timer = guard_blockstun_duration
		_knockback_velocity = Vector2(float(hit_dir) * kb.x * guard_kb_ratio, 0.0)
		_hit_flash_timer = 0.055
		_hit_flash_color = Color(0.75, 1.35, 1.75, 1.0)
		_trigger_impact_juice(minf(hitstop_dur * 0.65, 0.032), 2.8)
		_play_sfx(SFX_GUARD)
		_play_anim(&"guard")
		_spawn_ground_vfx(BLOCK_SPARK_SCENE, Vector2(18.0 * float(facing), -48.0))
		_spawn_floating_text("BLOCK!", Color(0.45, 0.88, 1.0, 1.0), 1.08)
		return

	# Coup non bloqué
	if attacker_player != null and attacker_player != self and attacker_player.awakening != null:
		attacker_player.awakening.on_hit_dealt(amount, false, is_stand_echo)
	_holding_fire_pose = false
	_counter_kind = CounterKind.NONE
	_counter_timer = 0.0
	_fire_spawn_timer = 0.0
	_dash_kick_delay = 0.0
	_dash_kick_timer = 0.0
	_dash_kick_hit_targets.clear()
	_dash_timer = 0.0
	_run_tap_timer = 0.0
	visual_root.position.x = 0.0
	hp = maxi(hp - amount, 0)
	health_changed.emit(hp, max_hp)
	player_damaged.emit(amount)

	var stand_broke: bool = false
	if hp > 0 and awakening != null:
		stand_broke = awakening.on_hit_taken(amount, false, hit_dir)

	_set_charge_aura(false)
	if stand_broke:
		_spawn_ground_vfx(HIT_SPARK_SCENE, Vector2(0.0, -48.0))
		return
	_hit_flash_timer = 0.075
	_hit_flash_color = Color(2.3, 2.3, 2.3, 1.0)
	_knockback_velocity = Vector2(float(hit_dir) * kb.x, 0.0)
	if kb.y > 0.0:
		z_velocity = maxf(z_velocity, kb.y)
	_spawn_ground_vfx(HIT_SPARK_SCENE, Vector2(0.0, -48.0))
	if hp == 0:
		_spawn_floating_text("K.O.!", Color(1.0, 0.28, 0.24, 1.0), 1.45)
	elif causes_kd or amount >= 12:
		_spawn_floating_text("-%d!" % amount, Color(1.0, 0.56, 0.2, 1.0), 1.3)
	else:
		_spawn_floating_text("-%d" % amount, Color(1.0, 0.88, 0.3, 1.0), 1.05)

	if hp == 0:
		if awakening != null:
			awakening.deactivate(true)
		state = State.KO
		is_leaping = false
		_set_charge_aura(false)
		_knockback_velocity = Vector2(float(hit_dir) * maxf(kb.x, 320.0), 0.0)
		z_velocity = maxf(z_velocity, maxf(kb.y, 180.0))
		_play_sfx(SFX_KO)
		_play_anim(&"knockdown")
		player_knocked_out.emit(player_id)
	else:
		is_leaping = false
		var shake_amp: float = 6.8 if (causes_kd or amount >= 12) else 4.2
		_trigger_impact_juice(hitstop_dur, shake_amp)
		if causes_kd:
			state = State.KNOCKDOWN
			_knockdown_timer = kd_duration
			_play_sfx(SFX_HIT_HEAVY)
			_play_anim(&"knockdown")
		else:
			state = State.HIT
			_play_sfx(SFX_HIT_HEAVY if amount >= 10 else SFX_PUNCH_LIGHT)
			_play_anim(&"hit")


func _trigger_impact_juice(hitstop_dur: float, shake_amp: float) -> void:
	var cam: Camera2D = get_viewport().get_camera_2d()
	if cam != null and cam.has_method("trigger_hitstop"):
		cam.call("trigger_hitstop", hitstop_dur, shake_amp)


func _punch(atk_data: AttackData, fallback_damage: int) -> void:
	var damage_amount: int = atk_data.damage if atk_data != null else fallback_damage
	var hit_info: Dictionary = {
		"direction": facing,
		"attacker": self,
		"is_projectile": false,
		"knockback": atk_data.knockback if atk_data != null else Vector2(140.0, 0.0),
		"guard_knockback_ratio": atk_data.guard_knockback_ratio if atk_data != null else 0.45,
		"guard_damage": atk_data.guard_damage if atk_data != null else (35.0 if combo_step >= 3 else 20.0),
		"causes_knockdown": atk_data.causes_knockdown if atk_data != null else (combo_step >= 3),
		"knockdown_duration": atk_data.knockdown_duration if atk_data != null else default_knockdown_duration,
		"hitstop_duration": atk_data.hitstop_duration if atk_data != null else (0.06 if combo_step >= 3 else 0.045),
	}
	var hit_targets: Array[Node] = []
	for area: Area2D in hitbox.get_overlapping_areas():
		var target: Node = area.get_parent()
		if target == null or target == self or target in hit_targets:
			continue
		if target is Node2D:
			var target_y: float = (target as Node2D).global_position.y
			if absf(target_y - global_position.y) > depth_hit_tolerance:
				continue
		hit_targets.append(target)
		if target.has_method("take_damage"):
			target.call("take_damage", damage_amount, hit_info)
		elif target.has_method("take_hit"):
			target.call("take_hit", 1)

	if awakening != null and awakening.is_active:
		awakening.queue_attack_echo(atk_data, damage_amount, facing)


func _update_animation() -> void:
	if is_charging:
		if animated_sprite.animation != &"charge":
			_play_anim(&"charge")
		return
	if is_attacking:
		return

	var animation: StringName = &"idle"
	if z_pos > 0.0:
		if z_velocity > 40.0 and animated_sprite.sprite_frames != null and animated_sprite.sprite_frames.has_animation(&"jump_rise"):
			animation = &"jump_rise"
		elif z_velocity <= 40.0 and animated_sprite.sprite_frames != null and animated_sprite.sprite_frames.has_animation(&"jump_fall"):
			animation = &"jump_fall"
		else:
			animation = &"jump"
	elif velocity.length() > 10.0:
		animation = &"run" if is_running else &"walk"
	elif stand_active and animated_sprite.sprite_frames != null and animated_sprite.sprite_frames.has_animation(&"stand_idle"):
		animation = &"stand_idle"

	if animated_sprite.animation != animation:
		_play_anim(animation)


func _play_anim(anim_name: StringName) -> void:
	if animated_sprite.sprite_frames != null and animated_sprite.sprite_frames.has_animation(anim_name):
		animated_sprite.play(anim_name)


func _play_anim_fallback(primary: StringName, fallback: StringName) -> void:
	if animated_sprite.sprite_frames != null and animated_sprite.sprite_frames.has_animation(primary):
		animated_sprite.play(primary)
	elif animated_sprite.sprite_frames != null and animated_sprite.sprite_frames.has_animation(fallback):
		animated_sprite.play(fallback)


func get_input_action(base_name: String) -> StringName:
	return StringName("%s_p%d" % [base_name, player_id])


func _apply_facing() -> void:
	attack_pivot.scale.x = float(facing)
	animated_sprite.flip_h = facing < 0


func _on_animation_finished() -> void:
	if state in [State.KO, State.GUARD, State.KNOCKDOWN, State.STUNNED, State.GRAB, State.GRAB_WHIFF, State.THROW, State.THROWN, State.COUNTER_STANCE, State.STAND_ACTIVATE]:
		return
	if state == State.GETUP:
		_finish_getup()
		return
	if state == State.ATTACK and _holding_fire_pose and (_fire_spawn_timer > 0.0 or is_instance_valid(fire_pillar)):
		return
	var max_combo: int = character_data.combo_attacks.size() if (character_data != null and not character_data.combo_attacks.is_empty()) else 3
	if state == State.ATTACK and combo_queued and combo_step < max_combo:
		combo_queued = false
		combo_step += 1
		var atk: AttackData = character_data.get_combo_attack(combo_step) if character_data != null else null
		var anim_name: StringName = atk.animation_name if atk != null else StringName("attack%d" % combo_step)
		var dmg: int = atk.damage if atk != null else (14 if combo_step == 3 else 10)
		var default_sfx: AudioStream = SFX_HIT_HEAVY if combo_step == max_combo else SFX_PUNCH_LIGHT
		var sfx: AudioStream = atk.sfx if (atk != null and atk.sfx != null) else default_sfx
		_play_anim(anim_name)
		attack_started.emit(String(anim_name))
		_play_sfx(sfx)
		_punch(atk, dmg)
	else:
		state = State.NORMAL


func _enter_issa_counter_stance(sp_atk: AttackData, chosen_kind: CounterKind = CounterKind.PHYSICAL_FIRE) -> void:
	state = State.COUNTER_STANCE
	_counter_kind = chosen_kind
	_counter_timer = counter_stance_duration
	_counter_pulse_time = 0.0
	_pending_counter_atk = sp_atk
	velocity = Vector2.ZERO
	is_running = false
	_play_sfx(SFX_GUARD)
	if chosen_kind == CounterKind.BLAST_REFLECT:
		_play_anim_fallback(&"counter_blast_stance", &"guard")
		_spawn_floating_text("PARADE BLAST!", Color(0.42, 0.92, 1.0, 1.0), 1.05)
	else:
		_play_anim_fallback(&"counter_stance", &"guard")
		_spawn_floating_text("POSTURE FEU!", Color(1.0, 0.42, 0.22, 1.0), 1.05)


func _trigger_issa_fire_counter(incoming_hit_dir: int) -> void:
	_counter_timer = 0.0
	_counter_kind = CounterKind.NONE
	animated_sprite.modulate = Color.WHITE
	facing = -incoming_hit_dir
	_apply_facing()
	state = State.ATTACK
	combo_step = 0
	combo_queued = false
	_holding_fire_pose = true
	_fire_spawn_timer = counter_fire_spawn_delay
	_invuln_timer = maxf(_invuln_timer, 0.28)
	var sp_sfx: AudioStream = _pending_counter_atk.sfx if (_pending_counter_atk != null and _pending_counter_atk.sfx != null) else SFX_SPECIAL
	_play_anim(&"special")
	attack_started.emit("special")
	_play_sfx(sp_sfx)
	_trigger_impact_juice(0.075, 6.2)
	_spawn_ground_vfx(BLOCK_SPARK_SCENE, Vector2(18.0 * float(facing), -46.0))
	_spawn_floating_text("COUNTER!", Color(1.0, 0.34, 0.14, 1.0), 1.4)


func _trigger_issa_blast_reflect(incoming_hit_dir: int, proj_node: Node) -> void:
	_counter_timer = 0.0
	_counter_kind = CounterKind.NONE
	animated_sprite.modulate = Color.WHITE
	facing = -incoming_hit_dir
	_apply_facing()
	state = State.ATTACK
	combo_step = 0
	combo_queued = false
	_holding_fire_pose = false
	_invuln_timer = maxf(_invuln_timer, 0.22)
	if proj_node != null and is_instance_valid(proj_node) and proj_node.has_method("reflect_by"):
		var reflect_tint: Color = character_data.ki_color if character_data != null else Color(1.0, 0.36, 0.14, 1.0)
		proj_node.call("reflect_by", self, 2.0, 2.0, reflect_tint)
	var sp_sfx: AudioStream = _pending_counter_atk.sfx if (_pending_counter_atk != null and _pending_counter_atk.sfx != null) else SFX_SPECIAL
	_play_anim_fallback(&"counter_blast_reflect", &"special")
	attack_started.emit("counter_blast_reflect")
	_play_sfx(sp_sfx)
	_trigger_impact_juice(0.085, 7.5)
	_spawn_ground_vfx(BLOCK_SPARK_SCENE, Vector2(28.0 * float(facing), -48.0))
	_spawn_floating_text("REFLECT x2!", Color(1.0, 0.72, 0.18, 1.0), 1.45)


func _spawn_issa_fire_pillar(sp_atk: AttackData = null) -> void:
	if get_parent() == null:
		return
	var pillar_script: GDScript = preload("res://scripts/combat/fire_pillar.gd")
	var pillar: Node2D = pillar_script.new() as Node2D
	fire_pillar = pillar
	_holding_fire_pose = true
	pillar.position = position + Vector2(float(facing) * 65.0, 1.0)
	pillar.set("caster", self)
	pillar.set("direction", facing)
	if sp_atk != null:
		pillar.set("damage", sp_atk.damage)
	get_parent().add_child(pillar)


func _shoot(sp_atk: AttackData = null) -> void:
	if get_parent() == null:
		return

	if character_data != null and character_data.id == "jay":
		var orb_script: GDScript = preload("res://scripts/combat/repulsion_orb.gd")
		var orb: Node2D = orb_script.new() as Node2D
		fire_pillar = orb
		orb.position = position + Vector2(0.0, 1.0)
		orb.set("caster", self)
		if sp_atk != null:
			orb.set("damage", sp_atk.damage)
		get_parent().add_child(orb)
		return

	if character_data != null and character_data.id == "issa":
		_pending_counter_atk = sp_atk
		_holding_fire_pose = true
		_fire_spawn_timer = counter_fire_spawn_delay
		return

	if character_data != null and character_data.id == "hikari":
		_dash_kick_atk = sp_atk
		_dash_kick_delay = solar_dash_delay
		_dash_kick_timer = solar_dash_duration
		_dash_kick_hit_targets.clear()
		velocity = Vector2.ZERO
		return

	var ball: Node = PROJECTILE.instantiate()
	if ball is Node2D:
		var n2d: Node2D = ball as Node2D
		n2d.position = position + Vector2(float(facing) * 44.0, -48.0)
		n2d.set("direction", facing)
		n2d.set("shooter", self)
		n2d.set("origin_y", global_position.y)
		if sp_atk != null:
			n2d.set("damage", sp_atk.damage)
			n2d.set("speed", sp_atk.projectile_speed)
			n2d.set("knockback", sp_atk.knockback)
			n2d.set("guard_knockback_ratio", sp_atk.guard_knockback_ratio)
			n2d.set("guard_damage", sp_atk.guard_damage)
			n2d.set("causes_knockdown", sp_atk.causes_knockdown)
			n2d.set("knockdown_duration", sp_atk.knockdown_duration)
			n2d.set("hitstop_duration", sp_atk.hitstop_duration)
		if character_data != null:
			n2d.set("ki_tint", character_data.ki_color)
		get_parent().add_child(n2d)


func _play_sfx(stream: AudioStream) -> void:
	if _sfx_player != null and stream != null:
		_sfx_player.stream = stream
		_sfx_player.play()


func _set_charge_aura(active: bool) -> void:
	if active:
		if _charge_aura == null:
			var inst: Node = CHARGE_AURA_SCENE.instantiate()
			if inst is Node2D:
				_charge_aura = inst as Node2D
				effects.add_child(_charge_aura)
		if _charge_aura != null:
			if character_data != null and _charge_aura.has_method("set_aura_color"):
				_charge_aura.call("set_aura_color", character_data.aura_color)
			for node: Node in _charge_aura.find_children("*", "CPUParticles2D", true, false):
				var particles: CPUParticles2D = node as CPUParticles2D
				particles.local_coords = true
				particles.restart()
			_charge_aura.visible = true
	else:
		if _charge_aura != null:
			_charge_aura.visible = false


func _spawn_ground_vfx(scene: PackedScene, offset_pos: Vector2) -> void:
	if scene == null or get_parent() == null:
		return
	var inst: Node = scene.instantiate()
	if inst is Node2D:
		(inst as Node2D).global_position = global_position + offset_pos
		get_parent().add_child(inst)


func _spawn_dash_afterimage() -> void:
	if get_parent() == null or animated_sprite == null or animated_sprite.sprite_frames == null:
		return
	var anim: StringName = animated_sprite.animation
	if not animated_sprite.sprite_frames.has_animation(anim):
		return
	var tex: Texture2D = animated_sprite.sprite_frames.get_frame_texture(anim, animated_sprite.frame)
	if tex == null:
		return
	var ghost: Sprite2D = Sprite2D.new()
	ghost.texture = tex
	ghost.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ghost.flip_h = animated_sprite.flip_h
	ghost.offset = animated_sprite.offset
	ghost.scale = animated_sprite.scale
	ghost.global_position = animated_sprite.global_position
	ghost.z_index = z_index - 1
	var tint: Color = character_data.aura_color if character_data != null else Color(0.65, 0.88, 1.0, 1.0)
	ghost.modulate = Color(tint.r * 1.15, tint.g * 1.15, tint.b * 1.15, 0.55)
	get_parent().add_child(ghost)
	var tw: Tween = ghost.create_tween()
	tw.tween_property(ghost, "modulate:a", 0.0, 0.16)
	tw.tween_callback(ghost.queue_free)


func _spawn_floating_text(text_value: String, tint: Color, pop_scale: float = 1.0) -> void:
	if get_parent() == null:
		return
	var inst: Node = FLOATING_DAMAGE_SCENE.instantiate()
	if inst is Node2D:
		(inst as Node2D).global_position = global_position + Vector2(0.0, -96.0)
		get_parent().add_child(inst)
		if inst.has_method("setup"):
			inst.call("setup", text_value, tint, pop_scale)
