class_name PlayerController
extends CharacterBody2D

signal health_changed(current: int, maximum: int)
signal mana_changed(current: int, maximum: int)
signal attack_started(attack_name: String)
signal player_damaged(amount: int)
signal player_knocked_out(player_id: int)

const PROJECTILE := preload("res://scenes/pojectile.tscn")
enum State { NORMAL, ATTACK, CHARGE, HIT, KO, GUARD }

@export var player_id: int = 1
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
		return state in [State.ATTACK, State.HIT, State.KO, State.GUARD]

var is_charging: bool:
	get:
		return state == State.CHARGE

var z_velocity: float = 0.0
var charge_time: float = 0.0
var is_running: bool = false
var special_window: float = 0.0
var state: State = State.NORMAL
var is_leaping: bool = false

#etape du combo
var combo_step: int = 0
var combo_queued: bool = false

func _ready() -> void:
	hp = max_hp
	mp = max_mp
	facing = 1 if player_id == 1 else -1
	_apply_facing()
	if player_id == 2:
		animated_sprite.modulate = Color(0.82, 0.9, 1.0, 1.0)
		animated_sprite.modulate = Selection.colors[player_id - 1]
	else:
		animated_sprite.modulate = Color.WHITE
	animated_sprite.animation_finished.connect(_on_animation_finished)
	add_to_group("players")


func _physics_process(delta: float) -> void:
	hitbox.monitoring = true
	_guard()
	_move(delta)
	_jump(delta)
	_charge(delta)
	_attack(delta)
	_update_animation()


func _move(delta: float) -> void:
	run_multiplier = 1.7
	var direction: Vector2 = Input.get_vector(
		get_input_action("move_left"), get_input_action("move_right"),
		get_input_action("move_up"), get_input_action("move_down"))
		
	if is_charging:
		direction = Vector2.ZERO
		
	var target: Vector2 = direction * Vector2(walk_speed, depth_speed)
	
	var stick := Vector2(Input.get_joy_axis(player_id - 1, JOY_AXIS_LEFT_X), Input.get_joy_axis(player_id - 1, JOY_AXIS_LEFT_Y))
	is_running = direction != Vector2.ZERO and (stick.length() > 0.8 or Input.is_action_pressed(get_input_action("run")))
	if is_running:
		target *= run_multiplier
	
	if is_leaping:
		target.x = facing * leap_speed
		velocity.x = target.x
	
	var rate: float = friction if direction == Vector2.ZERO else acceleration
	velocity = velocity.move_toward(target, rate * delta)
	move_and_slide()

	if direction.x != 0.0:
		facing = 1 if direction.x > 0.0 else -1
		_apply_facing()
	
	


# Saut simulé : seul VisualRoot monte, le corps et l'ombre restent au sol.
func _jump(delta: float) -> void:
	if not is_attacking and Input.is_action_just_pressed(get_input_action("jump")):
		if z_pos == 0.0:
			z_velocity = jump_velocity
		elif not is_leaping and mp >= leap_cost:
			mp -= leap_cost
			mana_changed.emit(mp, max_mp)
			is_leaping = true
			z_velocity = leap_height

	if z_pos > 0.0 or z_velocity > 0.0:
		z_velocity -= gravity * delta
		z_pos = maxf(z_pos + z_velocity * delta, 0.0)
		if z_pos == 0.0:
			z_velocity = 0.0
			is_leaping = false

	visual_root.position.y = -z_pos



# charge d'énergie
func _charge(delta: float) -> void:
	var wants_charge: bool = Input.is_action_pressed(get_input_action("charge")) and z_pos == 0.0
	if wants_charge and state == State.NORMAL:
		state = State.CHARGE
	elif not wants_charge and state == State.CHARGE:
		state = State.NORMAL

	if state != State.CHARGE:
		charge_time = 0.0
		return

	charge_time += delta
	if charge_time >= 0.1:
		charge_time = 0.0
		mp = mini(mp + 2, max_mp)
		mana_changed.emit(mp, max_mp)



# attaque combo + kamehameha 
func _attack(delta: float) -> void:
	if is_charging:
		special_window = 2.0
	else:
		special_window = maxf(special_window - delta, 0.0)

	if not Input.is_action_just_pressed(get_input_action("attack")):
		return

	if state == State.ATTACK:
		combo_queued = combo_step > 0
	elif not is_attacking:
		state = State.ATTACK
		combo_queued = false
		if special_window > 0.0 and mp >= 25:
			special_window = 0.0
			combo_step = 0
			mp -= 25
			mana_changed.emit(mp, max_mp)
			animated_sprite.play(&"special")
			_shoot()
		else:
			combo_step = 1
			animated_sprite.play(&"attack1")
			_punch()




func _guard() -> void:
	var wants_guard: bool = Input.is_action_pressed(get_input_action("defend")) and z_pos == 0.0
	if wants_guard and state == State.NORMAL:
		state = State.GUARD
		animated_sprite.play(&"guard")
	elif not wants_guard and state == State.GUARD:
		state = State.NORMAL


# gestion des degat
func take_damage(amount: int) -> void:
	if hp == 0:
		return
	if state == State.GUARD:
		amount = 2 # degat reçu en garde
	hp = maxi(hp - amount, 0)
	health_changed.emit(hp, max_hp)

	if hp == 0:
		state = State.KO
		is_leaping = false
		animated_sprite.play(&"knockdown")
	elif state != State.GUARD:
		state = State.HIT
		animated_sprite.play(&"hit")


func _punch() -> void:
	for area in hitbox.get_overlapping_areas():
		var target := area.get_parent()
		if target != self:
			target.take_damage(3) #modifier la valeur des degats


func _update_animation() -> void:
	if is_charging:
		animated_sprite.play(&"charge")
		return
	if is_attacking:
		return

	var animation: StringName = &"idle"
	if z_pos > 0.0:
		animation = &"jump"
	elif velocity.length() > 10.0:
		animation = &"run" if is_running else &"walk"

	if animated_sprite.animation != animation:
		animated_sprite.play(animation)


func get_input_action(base_name: String) -> StringName:
	return StringName("%s_p%d" % [base_name, player_id])


func _apply_facing() -> void:
	attack_pivot.scale.x = float(facing)
	animated_sprite.flip_h = facing < 0
	


func _on_animation_finished() -> void:
	if state == State.KO or state == State.GUARD:
		return
	if state == State.ATTACK and combo_queued and combo_step < 3:
		combo_queued = false
		combo_step += 1
		animated_sprite.play("attack%d" % combo_step)
		_punch()
	else:
		state = State.NORMAL

func _shoot() -> void:
	var ball := PROJECTILE.instantiate()
	ball.position = position + Vector2(facing * 40, -50)
	ball.direction = facing
	ball.shooter = self
	get_parent().add_child(ball)
