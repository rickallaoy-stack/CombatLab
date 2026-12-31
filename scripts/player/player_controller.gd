class_name PlayerController
extends CharacterBody2D

signal health_changed(current: int, maximum: int)
signal mana_changed(current: int, maximum: int)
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

enum State { NORMAL, ATTACK, CHARGE, HIT, KNOCKDOWN, GETUP, KO, GUARD }

@export var player_id: int = 1
@export var character_data: CharacterData
@export var max_hp: int = 100
@export var max_mp: int = 100

@export_group("Mouvement")
@export var walk_speed: float = 260.0
@export var run_multiplier: float = 1.7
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

@onready var shadow: Sprite2D = $Shadow
@onready var visual_root: Node2D = $VisualRoot
@onready var animated_sprite: AnimatedSprite2D = $VisualRoot/AnimatedSprite2D
@onready var effects: Node2D = $VisualRoot/Effects
@onready var hurtbox: Area2D = $Hurtbox
@onready var attack_pivot: Node2D = $AttackPivot
@onready var hitbox: Area2D = $AttackPivot/Hitbox
@onready var state_machine: Node = $StateMachine

var hp: int = 100
var mp: int = 100
var z_pos: float = 0.0
var facing: int = 1

var is_attacking: bool:
	get:
		return state in [State.ATTACK, State.HIT, State.KNOCKDOWN, State.GETUP, State.KO, State.GUARD]

var is_invulnerable: bool:
	get:
		return state in [State.KNOCKDOWN, State.GETUP, State.KO] or _invuln_timer > 0.0

var is_charging: bool:
	get:
		return state == State.CHARGE

var z_velocity: float = 0.0
var charge_time: float = 0.0
var is_running: bool = false
var special_window: float = 0.0
var state: State = State.NORMAL
var is_leaping: bool = false

# Étape du combo (système Personne A)
var combo_step: int = 0
var combo_queued: bool = false

var _sfx_player: AudioStreamPlayer
var _charge_aura: Node2D
var _was_running: bool = false
var _dust_cooldown: float = 0.0
var _knockback_velocity: Vector2 = Vector2.ZERO
var _knockdown_timer: float = 0.0
var _invuln_timer: float = 0.0
var _invuln_blink_time: float = 0.0
var _hit_flash_timer: float = 0.0
var _hit_flash_color: Color = Color(2.3, 2.3, 2.3, 1.0)
var controls_locked: bool = false


func _ready() -> void:
	if character_data != null:
		_load_stats_from_character_data(character_data)
	hp = max_hp
	mp = max_mp
	facing = 1 if player_id == 1 else -1
	_apply_facing()
	animated_sprite.modulate = Color.WHITE
	animated_sprite.animation_finished.connect(_on_animation_finished)
	add_to_group("players")

	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.volume_db = -3.0
	add_child(_sfx_player)

	health_changed.emit(hp, max_hp)
	mana_changed.emit(mp, max_mp)


func apply_character_data(data: CharacterData) -> void:
	if data == null:
		return
	character_data = data
	_load_stats_from_character_data(data)
	hp = max_hp
	mp = max_mp
	if data.sprite_frames != null and animated_sprite != null:
		animated_sprite.sprite_frames = data.sprite_frames
		_play_anim(&"idle")
	if _charge_aura != null and _charge_aura.has_method("set_aura_color"):
		_charge_aura.call("set_aura_color", data.aura_color)
	health_changed.emit(hp, max_hp)
	mana_changed.emit(mp, max_mp)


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


func set_controls_locked(locked: bool) -> void:
	controls_locked = locked
	if locked:
		_set_charge_aura(false)
		if state in [State.CHARGE, State.GUARD]:
			state = State.NORMAL
		velocity = Vector2.ZERO
		is_running = false
		_play_anim(&"idle")


func _physics_process(delta: float) -> void:
	hitbox.monitoring = true
	if _dust_cooldown > 0.0:
		_dust_cooldown = maxf(0.0, _dust_cooldown - delta)
	_update_knockdown_and_invuln(delta)
	if controls_locked:
		velocity = Vector2.ZERO
		move_and_slide()
		return
	_guard()
	_move(delta)
	_jump(delta)
	_charge(delta)
	_attack(delta)
	_update_animation()


func _update_knockdown_and_invuln(delta: float) -> void:
	if state == State.KNOCKDOWN and z_pos <= 0.0:
		_knockdown_timer = maxf(0.0, _knockdown_timer - delta)
		if _knockdown_timer <= 0.0:
			_start_getup()

	if _hit_flash_timer > 0.0:
		_hit_flash_timer = maxf(0.0, _hit_flash_timer - delta)
		animated_sprite.modulate = _hit_flash_color
		if _hit_flash_timer <= 0.0 and _invuln_timer <= 0.0:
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
	# Applique le recul (knockback) en priorité pendant HIT / KNOCKDOWN / KO / GUARD / GETUP
	if state in [State.HIT, State.KNOCKDOWN, State.GETUP, State.KO]:
		_knockback_velocity = _knockback_velocity.move_toward(Vector2.ZERO, knockback_friction * delta)
		velocity = _knockback_velocity
		move_and_slide()
		_was_running = false
		return

	if state == State.GUARD:
		_knockback_velocity = _knockback_velocity.move_toward(Vector2.ZERO, knockback_friction * 1.4 * delta)
		velocity = _knockback_velocity
		move_and_slide()
		_was_running = false
		return

	var direction: Vector2 = Input.get_vector(
		get_input_action("move_left"), get_input_action("move_right"),
		get_input_action("move_up"), get_input_action("move_down")
	)

	if is_charging:
		direction = Vector2.ZERO

	var target: Vector2 = direction * Vector2(walk_speed, depth_speed)

	var stick: Vector2 = Vector2(
		Input.get_joy_axis(player_id - 1, JOY_AXIS_LEFT_X),
		Input.get_joy_axis(player_id - 1, JOY_AXIS_LEFT_Y)
	)
	var run_action: StringName = get_input_action("run")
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
	if not is_attacking and Input.is_action_just_pressed(get_input_action("jump")):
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


# Attaque combo 3 coups + Spécial Kamehameha (H direct OU Charge + F)
func _attack(delta: float) -> void:
	if is_charging:
		special_window = 2.0
	else:
		special_window = maxf(special_window - delta, 0.0)

	var sp_atk: AttackData = character_data.get_primary_special() if character_data != null else null
	var sp_cost: int = sp_atk.mana_cost if sp_atk != null else 25
	var sp_anim: StringName = sp_atk.animation_name if sp_atk != null else &"special"
	var sp_sfx: AudioStream = sp_atk.sfx if (sp_atk != null and sp_atk.sfx != null) else SFX_SPECIAL

	var special_action: StringName = get_input_action("special")
	var pressed_special: bool = InputMap.has_action(special_action) and Input.is_action_just_pressed(special_action)
	if pressed_special and not is_attacking and mp >= sp_cost:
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

	if not Input.is_action_just_pressed(get_input_action("attack")):
		return

	if state == State.ATTACK:
		combo_queued = combo_step > 0
	elif not is_attacking:
		_set_charge_aura(false)
		state = State.ATTACK
		combo_queued = false
		if special_window > 0.0 and mp >= sp_cost:
			special_window = 0.0
			combo_step = 0
			mp -= sp_cost
			mana_changed.emit(mp, max_mp)
			_play_anim(sp_anim)
			attack_started.emit(String(sp_anim))
			_play_sfx(sp_sfx)
			_shoot(sp_atk)
		else:
			combo_step = 1
			var atk1: AttackData = character_data.get_combo_attack(1) if character_data != null else null
			var anim1: StringName = atk1.animation_name if atk1 != null else &"attack1"
			var dmg1: int = atk1.damage if atk1 != null else 8
			var sfx1: AudioStream = atk1.sfx if (atk1 != null and atk1.sfx != null) else SFX_PUNCH_LIGHT
			_play_anim(anim1)
			attack_started.emit(String(anim1))
			_play_sfx(sfx1)
			_punch(atk1, dmg1)


func _guard() -> void:
	var wants_guard: bool = Input.is_action_pressed(get_input_action("defend")) and z_pos == 0.0
	if wants_guard and state == State.NORMAL:
		state = State.GUARD
		_play_anim(&"guard")
	elif not wants_guard and state == State.GUARD:
		state = State.NORMAL


# Gestion des dégâts, recul (knockback), mise au sol (knockdown), garde, VFX et KO
func take_damage(amount: int, hit_info: Dictionary = {}) -> void:
	if hp <= 0 or is_invulnerable:
		return
	var blocked: bool = (state == State.GUARD)
	var final_dmg: int = maxi(1, int(round(float(amount) * 0.25))) if blocked else amount
	hp = maxi(hp - final_dmg, 0)
	health_changed.emit(hp, max_hp)
	player_damaged.emit(final_dmg)

	var hit_dir: int = int(hit_info.get("direction", -facing))
	if hit_dir == 0:
		hit_dir = -facing
	var kb: Vector2 = hit_info.get("knockback", Vector2(140.0, 0.0)) as Vector2
	var guard_kb_ratio: float = float(hit_info.get("guard_knockback_ratio", 0.45))
	var causes_kd: bool = bool(hit_info.get("causes_knockdown", false))
	var kd_duration: float = float(hit_info.get("knockdown_duration", default_knockdown_duration))
	var hitstop_dur: float = float(hit_info.get("hitstop_duration", 0.045))

	if blocked:
		_knockback_velocity = Vector2(float(hit_dir) * kb.x * guard_kb_ratio, 0.0)
		_hit_flash_timer = 0.055
		_hit_flash_color = Color(0.75, 1.35, 1.75, 1.0)
		_trigger_impact_juice(minf(hitstop_dur * 0.65, 0.032), 2.8)
		_play_sfx(SFX_GUARD)
		_spawn_ground_vfx(BLOCK_SPARK_SCENE, Vector2(18.0 * float(facing), -48.0))
		_spawn_floating_text("BLOCK!", Color(0.45, 0.88, 1.0, 1.0), 1.08)
	else:
		_set_charge_aura(false)
		_hit_flash_timer = 0.075
		_hit_flash_color = Color(2.3, 2.3, 2.3, 1.0)
		_knockback_velocity = Vector2(float(hit_dir) * kb.x, 0.0)
		if kb.y > 0.0:
			z_velocity = maxf(z_velocity, kb.y)
		_spawn_ground_vfx(HIT_SPARK_SCENE, Vector2(0.0, -48.0))
		if hp == 0:
			_spawn_floating_text("K.O.!", Color(1.0, 0.28, 0.24, 1.0), 1.45)
		elif causes_kd or final_dmg >= 12:
			_spawn_floating_text("-%d!" % final_dmg, Color(1.0, 0.56, 0.2, 1.0), 1.3)
		else:
			_spawn_floating_text("-%d" % final_dmg, Color(1.0, 0.88, 0.3, 1.0), 1.05)

	if hp == 0:
		state = State.KO
		is_leaping = false
		_set_charge_aura(false)
		_knockback_velocity = Vector2(float(hit_dir) * maxf(kb.x, 320.0), 0.0)
		z_velocity = maxf(z_velocity, maxf(kb.y, 180.0))
		_play_sfx(SFX_KO)
		_play_anim(&"knockdown")
		player_knocked_out.emit(player_id)
	elif not blocked:
		is_leaping = false
		var shake_amp: float = 6.8 if (causes_kd or final_dmg >= 12) else 4.2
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
		"knockback": atk_data.knockback if atk_data != null else Vector2(140.0, 0.0),
		"guard_knockback_ratio": atk_data.guard_knockback_ratio if atk_data != null else 0.45,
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

	if animated_sprite.animation != animation:
		_play_anim(animation)


func _play_anim(anim_name: StringName) -> void:
	if animated_sprite.sprite_frames != null and animated_sprite.sprite_frames.has_animation(anim_name):
		animated_sprite.play(anim_name)


func get_input_action(base_name: String) -> StringName:
	return StringName("%s_p%d" % [base_name, player_id])


func _apply_facing() -> void:
	attack_pivot.scale.x = float(facing)
	animated_sprite.flip_h = facing < 0


func _on_animation_finished() -> void:
	if state == State.KO or state == State.GUARD or state == State.KNOCKDOWN:
		return
	if state == State.GETUP:
		_finish_getup()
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


func _shoot(sp_atk: AttackData = null) -> void:
	if get_parent() == null:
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


func _spawn_floating_text(text_value: String, tint: Color, pop_scale: float = 1.0) -> void:
	if get_parent() == null:
		return
	var inst: Node = FLOATING_DAMAGE_SCENE.instantiate()
	if inst is Node2D:
		(inst as Node2D).global_position = global_position + Vector2(0.0, -96.0)
		get_parent().add_child(inst)
		if inst.has_method("setup"):
			inst.call("setup", text_value, tint, pop_scale)
