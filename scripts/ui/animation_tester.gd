class_name AnimationTester
extends Control

@export var p2_palette_material: ShaderMaterial
@export var dust_vfx_scene: PackedScene
@export var hit_vfx_scene: PackedScene
@export var block_vfx_scene: PackedScene
@export var ki_vfx_scene: PackedScene
@export var floating_damage_scene: PackedScene
@export var charge_aura_scene: PackedScene

@onready var preview_sprite: AnimatedSprite2D = %PreviewSprite
@onready var anim_buttons_grid: GridContainer = %AnimButtonsGrid
@onready var info_label: Label = %InfoLabel
@onready var speed_label: Label = %SpeedLabel
@onready var vfx_anchor: Node2D = %VfxAnchor
@onready var sfx_player: AudioStreamPlayer = %SfxPlayer

var _speed_scale: float = 1.0
var _use_p2_palette: bool = false
var _anim_names: PackedStringArray = PackedStringArray()
var _current_index: int = 0
var _charge_aura_instance: Node2D


func _ready() -> void:
	if preview_sprite.sprite_frames == null:
		return
	_anim_names = preview_sprite.sprite_frames.get_animation_names()
	_build_animation_buttons()
	if _anim_names.size() > 0:
		_play_animation_by_name("idle" if preview_sprite.sprite_frames.has_animation("idle") else String(_anim_names[0]))

	(%FlipButton as Button).pressed.connect(_on_flip_pressed)
	(%PaletteButton as Button).pressed.connect(_on_palette_pressed)
	(%SlowerButton as Button).pressed.connect(_on_slower_pressed)
	(%FasterButton as Button).pressed.connect(_on_faster_pressed)
	(%HitVfxButton as Button).pressed.connect(_on_hit_vfx_pressed)
	(%BlockVfxButton as Button).pressed.connect(_on_block_vfx_pressed)
	(%DustVfxButton as Button).pressed.connect(_on_dust_vfx_pressed)
	(%KiVfxButton as Button).pressed.connect(_on_ki_vfx_pressed)


func _unhandled_input(event: InputEvent) -> void:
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


func _build_animation_buttons() -> void:
	for child: Node in anim_buttons_grid.get_children():
		child.queue_free()
	for anim_name: String in _anim_names:
		var btn: Button = Button.new()
		btn.text = anim_name
		btn.custom_minimum_size = Vector2(118, 34)
		btn.pressed.connect(_play_animation_by_name.bind(anim_name))
		anim_buttons_grid.add_child(btn)


func _step_animation(delta_index: int) -> void:
	if _anim_names.is_empty():
		return
	_current_index = posmod(_current_index + delta_index, _anim_names.size())
	_play_animation_by_name(String(_anim_names[_current_index]))


func _play_animation_by_name(anim_name: String) -> void:
	if not preview_sprite.sprite_frames.has_animation(anim_name):
		return
	_current_index = _anim_names.find(anim_name)
	# Projectile & impact sont centrés (LISEZMOI.txt), le perso a les pieds à offset (0, -47)
	if anim_name == "projectile" or anim_name == "impact":
		preview_sprite.offset = Vector2.ZERO
	else:
		preview_sprite.offset = Vector2(0, -47)
	preview_sprite.speed_scale = _speed_scale
	preview_sprite.frame = 0
	preview_sprite.play(anim_name)
	_set_charge_aura_visible(anim_name == "charge" or anim_name == "charge_start")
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
	preview_sprite.flip_h = not preview_sprite.flip_h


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
	_spawn_vfx(hit_vfx_scene, Vector2(60, -90), "res://assets/sounds/hit_heavy.wav")
	if floating_damage_scene != null:
		var dmg: Node = floating_damage_scene.instantiate()
		if dmg is Node2D:
			(dmg as Node2D).position = Vector2(60, -140)
			vfx_anchor.add_child(dmg)
			if dmg.has_method("setup"):
				dmg.call("setup", "-18", Color(1.0, 0.86, 0.28, 1.0))


func _on_block_vfx_pressed() -> void:
	_spawn_vfx(block_vfx_scene, Vector2(45, -90), "res://assets/sounds/guard_block.wav")
	if floating_damage_scene != null:
		var dmg: Node = floating_damage_scene.instantiate()
		if dmg is Node2D:
			(dmg as Node2D).position = Vector2(45, -140)
			vfx_anchor.add_child(dmg)
			if dmg.has_method("setup"):
				dmg.call("setup", "BLOCK!", Color(0.45, 0.86, 1.0, 1.0))


func _on_dust_vfx_pressed() -> void:
	_spawn_vfx(dust_vfx_scene, Vector2(0, 0), "res://assets/sounds/jump.wav")


func _on_ki_vfx_pressed() -> void:
	if ki_vfx_scene != null:
		var ki: Node = ki_vfx_scene.instantiate()
		if ki is Node2D:
			var n2d: Node2D = ki as Node2D
			n2d.position = Vector2(70, -90)
			vfx_anchor.add_child(n2d)
			var tween: Tween = create_tween()
			tween.tween_property(n2d, "position:x", 280.0, 0.45)
			tween.tween_callback(func() -> void:
				if is_instance_valid(n2d) and n2d.has_method("play_impact_and_free"):
					n2d.call("play_impact_and_free")
			)
	_spawn_vfx(null, Vector2.ZERO, "res://assets/sounds/special_cast.wav")
