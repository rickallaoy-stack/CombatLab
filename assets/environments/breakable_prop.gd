class_name BreakableProp
extends StaticBody2D

signal prop_hit(remaining_hp: int)
signal prop_broken(world_position: Vector2)

@export var max_hp: int = 3
@export var intact_texture: Texture2D
@export var damaged_texture: Texture2D
@export var depth_tolerance: float = 32.0

@onready var sprite: Sprite2D = $Sprite2D
@onready var shadow: Sprite2D = $Shadow
@onready var ground_collision: CollisionShape2D = $CollisionShape2D
@onready var hurtbox: Area2D = $Hurtbox
@onready var splinters: CPUParticles2D = $Splinters
@onready var hit_sfx: AudioStreamPlayer = $HitSfx
@onready var break_sfx: AudioStreamPlayer = $BreakSfx

var hp: int = 3
var _is_broken: bool = false
var _base_sprite_pos: Vector2 = Vector2.ZERO
var _base_tint: Color = Color.WHITE
var _hit_cooldown: float = 0.0


func _ready() -> void:
	hp = max_hp
	_base_sprite_pos = sprite.position
	if intact_texture != null:
		sprite.texture = intact_texture
	hurtbox.area_entered.connect(_on_hurtbox_area_entered)
	hurtbox.body_entered.connect(_on_hurtbox_body_entered)


func _process(delta: float) -> void:
	if _hit_cooldown > 0.0:
		_hit_cooldown = maxf(0.0, _hit_cooldown - delta)


func _on_hurtbox_area_entered(area: Area2D) -> void:
	if _is_broken or _hit_cooldown > 0.0:
		return
	var owner_node: Node = area.owner if area.owner != null else area.get_parent()
	if owner_node is Node2D:
		var attacker_y: float = (owner_node as Node2D).global_position.y
		if absf(attacker_y - global_position.y) > depth_tolerance:
			return
	take_hit(1)


func _on_hurtbox_body_entered(body: Node2D) -> void:
	if _is_broken or _hit_cooldown > 0.0:
		return
	# Déclenche une légère secousse / choc si un projectile ou un joueur fonce dedans
	if body.is_in_group("projectiles") or body.name.to_lower().contains("proj"):
		take_hit(1)


func take_hit(amount: int = 1) -> void:
	if _is_broken:
		return
	_hit_cooldown = 0.14
	hp = maxi(0, hp - amount)
	splinters.emitting = true

	if hp <= 0:
		_break_prop()
		return

	prop_hit.emit(hp)
	if hp <= 1 and damaged_texture != null:
		sprite.texture = damaged_texture
	if hit_sfx.stream != null:
		hit_sfx.play()
	_play_shake_flash()


func _play_shake_flash() -> void:
	sprite.modulate = Color(1.6, 1.5, 1.4, 1.0)
	var tween: Tween = create_tween()
	tween.tween_property(sprite, "position:x", _base_sprite_pos.x + 6.0, 0.04)
	tween.tween_property(sprite, "position:x", _base_sprite_pos.x - 5.0, 0.04)
	tween.tween_property(sprite, "position:x", _base_sprite_pos.x + 3.0, 0.04)
	tween.tween_property(sprite, "position:x", _base_sprite_pos.x, 0.04)
	tween.parallel().tween_property(sprite, "modulate", _base_tint, 0.14)


func _break_prop() -> void:
	_is_broken = true
	prop_broken.emit(global_position)
	if break_sfx.stream != null:
		break_sfx.play()
	ground_collision.set_deferred("disabled", true)
	hurtbox.set_deferred("monitoring", false)
	hurtbox.set_deferred("monitorable", false)
	sprite.visible = false
	shadow.visible = false
	splinters.amount = 18
	splinters.emitting = true

	var skull_script: GDScript = preload("res://scripts/combat/skull_item.gd")
	var skull: Node2D = skull_script.new() as Node2D
	skull.position = position
	if get_parent() != null:
		get_parent().add_child.call_deferred(skull)


func reset_prop() -> void:
	_is_broken = false
	hp = max_hp
	if intact_texture != null:
		sprite.texture = intact_texture
	sprite.visible = true
	shadow.visible = true
	sprite.modulate = _base_tint
	sprite.position = _base_sprite_pos
	ground_collision.disabled = false
	hurtbox.monitoring = true
	hurtbox.monitorable = true


func apply_stage_style(hit_stream: AudioStream, break_stream: AudioStream, tint: Color, debris_color: Color) -> void:
	_base_tint = tint
	if sprite != null:
		sprite.modulate = tint
	if hit_sfx != null and hit_stream != null:
		hit_sfx.stream = hit_stream
	if break_sfx != null and break_stream != null:
		break_sfx.stream = break_stream
	if splinters != null:
		splinters.color = debris_color
