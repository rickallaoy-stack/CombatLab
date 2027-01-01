extends Node2D

# Crâne à boulet : au sol -> porté -> lancé -> cassé
enum Mode { GROUND, CARRIED, THROWN, BROKEN }

const DIR: String = "res://assets/effects/skull/"
const SPEED: float = 520.0
const DAMAGE: int = 15
const HIT_RANGE: Vector2 = Vector2(40.0, 28.0) # x = largeur, y = même ligne

var mode: Mode = Mode.GROUND
var holder: PlayerController
var direction: int = 1
var travelled: float = 0.0
var sprite: AnimatedSprite2D


func _ready() -> void:
	var frames: SpriteFrames = SpriteFrames.new()
	var anims: Dictionary = {
		&"idle": ["idle_0", "idle_1", "idle_2", "idle_3"],
		&"fly": ["fly_0", "fly_1"],
		&"break": ["break"],
	}
	for anim_name: StringName in anims:
		frames.add_animation(anim_name)
		frames.set_animation_speed(anim_name, 8.0)
		var file_list: Array = anims[anim_name] as Array
		for file_name: Variant in file_list:
			var tex: Resource = load(DIR + String(file_name) + ".png")
			if tex is Texture2D:
				frames.add_frame(anim_name, tex as Texture2D)

	sprite = AnimatedSprite2D.new()
	sprite.sprite_frames = frames
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.scale = Vector2(0.8, 0.8)
	sprite.position.y = -30.0
	add_child(sprite)
	sprite.play(&"idle")

	var shadow: Polygon2D = Polygon2D.new()
	var points: PackedVector2Array = PackedVector2Array()
	for i: int in range(16):
		points.append(Vector2(cos(float(i) * TAU / 16.0) * 18.0, sin(float(i) * TAU / 16.0) * 5.0))
	shadow.polygon = points
	shadow.color = Color(0.0, 0.0, 0.0, 0.35)
	add_child(shadow)
	move_child(shadow, 0)


func _physics_process(delta: float) -> void:
	match mode:
		Mode.GROUND:
			for node: Node in get_tree().get_nodes_in_group("players"):
				if not (node is PlayerController):
					continue
				var player: PlayerController = node as PlayerController
				if player.carried_item == null and player.hp > 0 and player.z_pos <= 0.0 and _touches(player):
					holder = player
					player.carried_item = self
					mode = Mode.CARRIED
					break
		Mode.CARRIED:
			if not is_instance_valid(holder) or holder.hp <= 0:
				_break()
				return
			# 1 pixel devant pour être dessiné par-dessus le porteur
			position = holder.position + Vector2(0.0, 1.0)
			sprite.position.y = -110.0 - holder.z_pos
		Mode.THROWN:
			position.x += float(direction) * SPEED * delta
			travelled += SPEED * delta
			if ProjectileRules.check(self, global_position.y):
				return
			for node: Node in get_tree().get_nodes_in_group("players"):
				if not (node is PlayerController):
					continue
				var player: PlayerController = node as PlayerController
				if player != holder and player.hp > 0 and not player.is_invulnerable and _touches(player):
					player.take_damage(DAMAGE, {"direction": direction, "causes_knockdown": true})
					_break()
					return
			if travelled > 900.0:
				_break()


func _touches(player: Node2D) -> bool:
	var gap: Vector2 = player.global_position - global_position
	return absf(gap.x) <= HIT_RANGE.x and absf(gap.y) <= HIT_RANGE.y


func throw_from(player: PlayerController) -> void:
	mode = Mode.THROWN
	add_to_group("projectiles")
	direction = player.facing
	player.carried_item = null
	position = player.position + Vector2(float(direction) * 40.0, 0.0)
	sprite.position.y = -45.0 - player.z_pos
	sprite.flip_h = direction < 0
	sprite.play(&"fly")


func _break() -> void:
	mode = Mode.BROKEN
	if is_instance_valid(holder) and holder.carried_item == self:
		holder.carried_item = null
	sprite.play(&"break")
	var tween: Tween = create_tween()
	tween.tween_property(self, "modulate:a", 0.0, 0.4)
	tween.tween_callback(queue_free)
