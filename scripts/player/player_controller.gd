class_name PlayerController
extends CharacterBody2D

signal health_changed(current: int, maximum: int)
signal mana_changed(current: int, maximum: int)
signal attack_started(attack_name: String)
signal player_damaged(amount: int)
signal player_knocked_out(player_id: int)

@export var player_id: int = 1
@export var max_hp: int = 100
@export var max_mp: int = 100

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


func _ready() -> void:
	hp = max_hp
	mp = max_mp
	facing = 1 if player_id == 1 else -1
	_apply_facing()
	if player_id == 2:
		animated_sprite.modulate = Color(0.82, 0.9, 1.0, 1.0)
	else:
		animated_sprite.modulate = Color.WHITE


func get_input_action(base_name: String) -> StringName:
	return StringName("%s_p%d" % [base_name, player_id])


func _apply_facing() -> void:
	attack_pivot.scale.x = float(facing)
	animated_sprite.flip_h = facing < 0
