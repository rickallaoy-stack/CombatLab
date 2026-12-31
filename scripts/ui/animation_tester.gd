class_name AnimationTester
extends Control

@export var p2_palette_material: ShaderMaterial
@export var dust_vfx_scene: PackedScene
@export var hit_vfx_scene: PackedScene
@export var block_vfx_scene: PackedScene
@export var ki_vfx_scene: PackedScene
@export var floating_damage_scene: PackedScene
@export var charge_aura_scene: PackedScene
@export var fighter1_frames: SpriteFrames
@export var fighter2_frames: SpriteFrames

@export var walk_speed_x: float = 210.0
@export var walk_speed_y: float = 135.0
@export var run_speed_x: float = 360.0
@export var run_speed_y: float = 190.0
@export var jump_velocity: float = 470.0
@export var gravity_z: float = 1350.0

@onready var stage_preview: Node2D = $StagePreview
@onready var shadow_sprite: Sprite2D = $StagePreview/Shadow
@onready var preview_sprite: AnimatedSprite2D = %PreviewSprite
@onready var anim_buttons_grid: GridContainer = %AnimButtonsGrid
@onready var info_label: Label = %InfoLabel
@onready var speed_label: Label = %SpeedLabel
@onready var mode_button: Button = %ModeButton
@onready var fighter_button: Button = %FighterButton
@onready var vfx_anchor: Node2D = %VfxAnchor
@onready var sfx_player: AudioStreamPlayer = %SfxPlayer

var _speed_scale: float = 1.0
var _use_p2_palette: bool = false
var _using_fighter2: bool = false
var _anim_names: PackedStringArray = PackedStringArray()
var _current_index: int = 0
var _charge_aura_instance: Node2D

var _playable_mode: bool = true
var _facing: int = 1
var _z_pos: float = 0.0
var _z_vel: float = 0.0
var _action_lock_timer: float = 0.0
var _combo_step: int = 0
var _combo_window: float = 0.0
var _was_running: bool = false
var _dust_timer: float = 0.0


func _ready() -> void:
	if preview_sprite.sprite_frames == null:
		return
	_anim_names = preview_sprite.sprite_frames.get_animation_names()
	_build_animation_buttons()
	if _anim_names.size() > 0:
		_play_animation_by_name("idle" if preview_sprite.sprite_frames.has_animation("idle") else String(_anim_names[0]))

	mode_button.pressed.connect(_on_mode_pressed)
	fighter_button.pressed.connect(_on_fighter_pressed)
	(%FlipButton as Button).pressed.connect(_on_flip_pressed)
	(%PaletteButton as Button).pressed.connect(_on_palette_pressed)
	(%SlowerButton as Button).pressed.connect(_on_slower_pressed)
	(%FasterButton as Button).pressed.connect(_on_faster_pressed)
	(%HitVfxButton as Button).pressed.connect(_on_hit_vfx_pressed)
	(%BlockVfxButton as Button).pressed.connect(_on_block_vfx_pressed)
	(%DustVfxButton as Button).pressed.connect(_on_dust_vfx_pressed)
	(%KiVfxButton as Button).pressed.connect(_on_ki_vfx_pressed)
	_update_mode_ui()


func _physics_process(delta: float) -> void:
	if not _playable_mode:
		return

	if _combo_window > 0.0:
		_combo_window = maxf(0.0, _combo_window - delta)
		if _combo_window <= 0.0:
			_combo_step = 0

	# Saut simulé (z_pos) — l'ombre reste au sol !
	if _z_pos > 0.0 or _z_vel > 0.0:
		_z_pos += _z_vel * delta
		_z_vel -= gravity_z * delta
		if _z_pos <= 0.0:
			_z_pos = 0.0
			_z_vel = 0.0
			_spawn_vfx(dust_vfx_scene, Vector2.ZERO, "")
			if _action_lock_timer <= 0.0:
				_play_if_changed("idle")

	preview_sprite.position.y = -_z_pos
	var shadow_scale: float = clampf(2.0 - (_z_pos / 240.0), 1.0, 2.0)
	shadow_sprite.scale = Vector2(shadow_scale, shadow_scale)

	if _action_lock_timer > 0.0:
		_action_lock_timer -= delta
		if _action_lock_timer <= 0.0 and _z_pos <= 0.0:
			_play_if_changed("idle")
		return

	# Charge d'énergie (touche C maintenue)
	if Input.is_key_pressed(KEY_C) and _z_pos <= 0.0:
		_set_charge_aura_visible(true)
		if preview_sprite.animation != &"charge" and preview_sprite.animation != &"charge_start":
			_play_animation_by_name("charge_start")
		elif preview_sprite.animation == &"charge_start" and not preview_sprite.is_playing():
			_play_animation_by_name("charge")
		return
	else:
		_set_charge_aura_visible(false)

	# Défense (touche G maintenue)
	if Input.is_action_pressed("defend_p1") and _z_pos <= 0.0:
		_play_if_changed("defend")
		return

	# Déplacement X/Y (Z/Q/S/D) + Course (Shift)
	var input_vec: Vector2 = Vector2(
		Input.get_axis("move_left_p1", "move_right_p1"),
		Input.get_axis("move_up_p1", "move_down_p1")
	)
	var is_running: bool = Input.is_key_pressed(KEY_SHIFT) and input_vec.length_squared() > 0.01
	var sx: float = run_speed_x if is_running else walk_speed_x
	var sy: float = run_speed_y if is_running else walk_speed_y

	if input_vec.x > 0.05:
		_facing = 1
		preview_sprite.flip_h = false
	elif input_vec.x < -0.05:
		_facing = -1
		preview_sprite.flip_h = true

	var next_pos: Vector2 = stage_preview.position + Vector2(input_vec.x * sx, input_vec.y * sy) * delta
	next_pos.x = clampf(next_pos.x, 70.0, 810.0)
	next_pos.y = clampf(next_pos.y, 410.0, 675.0)
	stage_preview.position = next_pos

	if _z_pos > 0.0:
		if _z_vel > 0.0:
			_play_if_changed("jump_rise")
		else:
			_play_if_changed("jump_fall")
	elif input_vec.length_squared() > 0.01:
		if is_running:
			_play_if_changed("run")
			_dust_timer -= delta
			if not _was_running or _dust_timer <= 0.0:
				_spawn_vfx(dust_vfx_scene, Vector2(-18.0 * float(_facing), 0.0), "")
				_dust_timer = 0.24
		else:
			_play_if_changed("walk")
	else:
		_play_if_changed("idle")

	_was_running = is_running


func _unhandled_input(event: InputEvent) -> void:
	if _playable_mode:
		if event.is_action_pressed("jump_p1") and _z_pos <= 0.0 and _action_lock_timer <= 0.0:
			_z_vel = jump_velocity
			_z_pos = 1.0
			_set_charge_aura_visible(false)
			_play_animation_by_name("jump_rise")
			_spawn_vfx(dust_vfx_scene, Vector2.ZERO, "res://assets/sounds/jump.wav")
			return
		if event.is_action_pressed("attack_p1") and _action_lock_timer <= 0.05:
			_set_charge_aura_visible(false)
			if _z_pos > 0.0:
				_play_animation_by_name("jump_attack")
				_spawn_vfx(hit_vfx_scene, Vector2(56.0 * float(_facing), -_z_pos - 70.0), "res://assets/sounds/punch_light.wav")
				_action_lock_timer = 0.24
			else:
				_combo_step = (_combo_step % 3) + 1
				_combo_window = 0.75
				var atk_name: String = "attack_%d" % _combo_step
				_play_animation_by_name(atk_name)
				var sfx: String = "res://assets/sounds/hit_heavy.wav" if _combo_step == 3 else "res://assets/sounds/punch_light.wav"
				_spawn_vfx(hit_vfx_scene, Vector2(65.0 * float(_facing), -86.0), sfx)
				_action_lock_timer = 0.26 if _combo_step < 3 else 0.36
			return
		if event.is_action_pressed("special_p1") and _z_pos <= 0.0 and _action_lock_timer <= 0.0:
			_set_charge_aura_visible(false)
			_play_animation_by_name("special")
			_action_lock_timer = 0.42
			_fire_ki_projectile()
			return

	if event is InputEventKey:
		var key_event: InputEventKey = event as InputEventKey
		if key_event.pressed and not key_event.echo:
			if key_event.keycode == KEY_RIGHT:
				_step_animation(1)
			elif key_event.keycode == KEY_LEFT:
				_step_animation(-1)
			elif key_event.keycode == KEY_SPACE:
				preview_sprite.frame = 0
				preview_sprite.play()


func _play_if_changed(anim_name: String) -> void:
	if preview_sprite.animation != StringName(anim_name) or not preview_sprite.is_playing():
		_play_animation_by_name(anim_name)


func _fire_ki_projectile() -> void:
	if ki_vfx_scene != null:
		var ki: Node = ki_vfx_scene.instantiate()
		if ki is Node2D:
			var n2d: Node2D = ki as Node2D
			n2d.position = Vector2(66.0 * float(_facing), -86.0)
			vfx_anchor.add_child(n2d)
			if n2d.has_method("set_facing"):
				n2d.call("set_facing", _facing)
			var tween: Tween = create_tween()
			tween.tween_property(n2d, "position:x", 320.0 * float(_facing), 0.42)
			tween.tween_callback(func() -> void:
				if is_instance_valid(n2d) and n2d.has_method("play_impact_and_free"):
					n2d.call("play_impact_and_free")
			)
	_spawn_vfx(null, Vector2.ZERO, "res://assets/sounds/special_cast.wav")


func _build_animation_buttons() -> void:
	for child: Node in anim_buttons_grid.get_children():
		child.queue_free()
	for anim_name: String in _anim_names:
		var btn: Button = Button.new()
		btn.text = anim_name
		btn.custom_minimum_size = Vector2(118, 34)
		btn.pressed.connect(_on_manual_anim_clicked.bind(anim_name))
		anim_buttons_grid.add_child(btn)


func _on_manual_anim_clicked(anim_name: String) -> void:
	_playable_mode = false
	_z_pos = 0.0
	_z_vel = 0.0
	preview_sprite.position.y = 0.0
	shadow_sprite.scale = Vector2(2.0, 2.0)
	_update_mode_ui()
	_play_animation_by_name(anim_name)


func _on_mode_pressed() -> void:
	_playable_mode = not _playable_mode
	_z_pos = 0.0
	_z_vel = 0.0
	preview_sprite.position.y = 0.0
	shadow_sprite.scale = Vector2(2.0, 2.0)
	_update_mode_ui()


func _on_fighter_pressed() -> void:
	_using_fighter2 = not _using_fighter2
	var target_frames: SpriteFrames = fighter2_frames if _using_fighter2 else fighter1_frames
	if target_frames != null:
		preview_sprite.sprite_frames = target_frames
		_anim_names = preview_sprite.sprite_frames.get_animation_names()
		_build_animation_buttons()
		if preview_sprite.sprite_frames.has_animation("combo") and _using_fighter2:
			_on_manual_anim_clicked("combo")
		elif preview_sprite.sprite_frames.has_animation("idle"):
			_play_animation_by_name("idle")
	fighter_button.text = "Perso : FIGHTER 2 (Veo)" if _using_fighter2 else "Perso : RYUJI (Fighter 1)"


func _update_mode_ui() -> void:
	if _playable_mode:
		mode_button.text = "Mode : JOUABLE (Z/Q/S/D)"
		info_label.text = "Z/Q/S/D: Bouger | Shift: Courir | E: Saut | F: Combo | G: Garde | C: Charge | H: Spécial"
	else:
		mode_button.text = "Mode : INSPECTION FIXE"


func _step_animation(delta_index: int) -> void:
	if _anim_names.is_empty():
		return
	_playable_mode = false
	_update_mode_ui()
	_current_index = posmod(_current_index + delta_index, _anim_names.size())
	_play_animation_by_name(String(_anim_names[_current_index]))


func _play_animation_by_name(anim_name: String) -> void:
	if not preview_sprite.sprite_frames.has_animation(anim_name):
		return
	_current_index = _anim_names.find(anim_name)
	if anim_name == "projectile" or anim_name == "impact":
		preview_sprite.offset = Vector2.ZERO
	else:
		preview_sprite.offset = Vector2(0, -47)
	preview_sprite.speed_scale = _speed_scale
	preview_sprite.frame = 0
	preview_sprite.play(anim_name)
	_set_charge_aura_visible(anim_name == "charge" or anim_name == "charge_start")
	if not _playable_mode:
		var frames_count: int = preview_sprite.sprite_frames.get_frame_count(anim_name)
		var fps: float = preview_sprite.sprite_frames.get_animation_speed(anim_name)
		var is_loop: bool = preview_sprite.sprite_frames.get_animation_loop(anim_name)
		info_label.text = "Anim : %s  |  %d frames  |  %.0f FPS  |  Loop: %s" % [anim_name, frames_count, fps, "Oui" if is_loop else "Non"]


func _set_charge_aura_visible(show_aura: bool) -> void:
	if show_aura:
		if _charge_aura_instance == null and charge_aura_scene != null:
			var inst: Node = charge_aura_scene.instantiate()
			if inst is Node2D:
				_charge_aura_instance = inst as Node2D
				_charge_aura_instance.scale = Vector2(2.0, 2.0)
				vfx_anchor.add_child(_charge_aura_instance)
		if _charge_aura_instance != null:
			_charge_aura_instance.visible = true
	else:
		if _charge_aura_instance != null:
			_charge_aura_instance.visible = false


func _on_flip_pressed() -> void:
	_facing = -_facing
	preview_sprite.flip_h = _facing < 0


func _on_palette_pressed() -> void:
	_use_p2_palette = not _use_p2_palette
	preview_sprite.material = p2_palette_material if _use_p2_palette else null


func _on_slower_pressed() -> void:
	_speed_scale = maxf(0.25, _speed_scale - 0.25)
	preview_sprite.speed_scale = _speed_scale
	speed_label.text = "Vitesse : %.2fx" % _speed_scale


func _on_faster_pressed() -> void:
	_speed_scale = minf(2.0, _speed_scale + 0.25)
	preview_sprite.speed_scale = _speed_scale
	speed_label.text = "Vitesse : %.2fx" % _speed_scale


func _spawn_vfx(scene: PackedScene, local_offset: Vector2, sfx_path: String) -> void:
	if scene != null:
		var inst: Node = scene.instantiate()
		if inst is Node2D:
			var n2d: Node2D = inst as Node2D
			n2d.position = local_offset
			vfx_anchor.add_child(n2d)
	if not sfx_path.is_empty() and ResourceLoader.exists(sfx_path):
		var stream: Resource = load(sfx_path)
		if stream is AudioStream:
			sfx_player.stream = stream as AudioStream
			sfx_player.play()


func _on_hit_vfx_pressed() -> void:
	_spawn_vfx(hit_vfx_scene, Vector2(60.0 * float(_facing), -90.0), "res://assets/sounds/hit_heavy.wav")
	if floating_damage_scene != null:
		var dmg: Node = floating_damage_scene.instantiate()
		if dmg is Node2D:
			(dmg as Node2D).position = Vector2(60.0 * float(_facing), -140.0)
			vfx_anchor.add_child(dmg)
			if dmg.has_method("setup"):
				dmg.call("setup", "-18", Color(1.0, 0.86, 0.28, 1.0))


func _on_block_vfx_pressed() -> void:
	_spawn_vfx(block_vfx_scene, Vector2(45.0 * float(_facing), -90.0), "res://assets/sounds/guard_block.wav")
	if floating_damage_scene != null:
		var dmg: Node = floating_damage_scene.instantiate()
		if dmg is Node2D:
			(dmg as Node2D).position = Vector2(45.0 * float(_facing), -140.0)
			vfx_anchor.add_child(dmg)
			if dmg.has_method("setup"):
				dmg.call("setup", "BLOCK!", Color(0.45, 0.86, 1.0, 1.0))


func _on_dust_vfx_pressed() -> void:
	_spawn_vfx(dust_vfx_scene, Vector2.ZERO, "res://assets/sounds/jump.wav")


func _on_ki_vfx_pressed() -> void:
	_fire_ki_projectile()
