class_name ProjectileRules
extends RefCounted

# Règles communes : barrières (colonne, orbe) et collisions entre projectiles
const CLASH_X: float = 40.0      # distance gauche / droite
const CLASH_DEPTH: float = 30.0  # même ligne (haut / bas de l'arène)
const CLASH_HEIGHT: float = 45.0 # hauteur en l'air
const SMOKE_PATH: String = "res://assets/effects/smoke/smoke_frames.tres"


# Renvoie true si le projectile "me" vient d'être détruit
static func check(me: Node2D, ground_y: float) -> bool:
	if me == null or not is_instance_valid(me) or me.get_tree() == null:
		return false

	for barrier_node: Node in me.get_tree().get_nodes_in_group("barriers"):
		if not (barrier_node is Node2D) or barrier_node.is_queued_for_deletion():
			continue
		var barrier: Node2D = barrier_node as Node2D
		if not barrier.has_meta("block"):
			continue
		var size: Vector2 = barrier.get_meta("block") as Vector2
		if absf(barrier.global_position.x - me.global_position.x) <= size.x \
				and absf(barrier.global_position.y - ground_y) <= size.y:
			_smoke(me)
			_cancel(me)
			return true

	for other_node: Node in me.get_tree().get_nodes_in_group("projectiles"):
		if not (other_node is Node2D) or other_node == me or other_node.is_queued_for_deletion():
			continue
		var other: Node2D = other_node as Node2D
		if absf(other.global_position.x - me.global_position.x) <= CLASH_X \
				and absf(_ground(other) - ground_y) <= CLASH_DEPTH \
				and absf(_height(other) - _height(me)) <= CLASH_HEIGHT:
			_smoke(me)
			_cancel(other)
			_cancel(me)
			return true
	return false


static func _smoke(me: Node2D) -> void:
	if me.get_parent() == null:
		return
	var frames_res: Resource = load(SMOKE_PATH)
	if not (frames_res is SpriteFrames):
		return
	var puff: AnimatedSprite2D = AnimatedSprite2D.new()
	puff.sprite_frames = frames_res as SpriteFrames
	var y_off: float = -_height(me) if me.get("height") != null else _visual_offset(me)
	puff.position = me.position + Vector2(0.0, y_off)
	puff.z_index = 10
	me.get_parent().add_child(puff)
	puff.animation_finished.connect(puff.queue_free)
	puff.play(&"smoke")


# La boule et le crâne dessinent leur image plus haut que leur nœud
static func _visual_offset(me: Node2D) -> float:
	var spr: Variant = me.get("sprite")
	if spr is Node2D:
		return (spr as Node2D).position.y
	return 0.0


static func _ground(node: Node2D) -> float:
	var origin: Variant = node.get("origin_y")
	if origin is float or origin is int:
		return float(origin)
	return node.global_position.y


static func _height(node: Node2D) -> float:
	var h: Variant = node.get("height")
	if h is float or h is int:
		return float(h)
	return 48.0


static func _cancel(node: Node2D) -> void:
	node.remove_from_group("projectiles")
	if node.has_method("_explode"):
		node.call("_explode") # foudre
	elif node.has_method("_break"):
		node.call("_break")   # crâne
	else:
		node.queue_free()     # boule / vague
