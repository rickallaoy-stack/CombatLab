extends Control

const FRAMES := preload("res://assets/characters/fighter/fighter_frames.tres")
const FIGHT := "res://scenes/main/main.tscn"
# Change ici les noms et les couleurs
const FIGHTERS := [
	{"name": "KAITO", "color": Color.WHITE},
	{"name": "REN", "color": Color(1.0, 0.5, 0.5)},
	{"name": "SORA", "color": Color(0.5, 0.7, 1.0)},
]
const CARDS := 9
const FIRST := 3  # position de la première carte jouable
const CARD := Vector2(100, 140)

var index := [0, 1]
var locked := [false, false]
var time_left := 30.0
var cards: Array[Panel] = []
var portraits: Array[AnimatedSprite2D] = []
var names: Array[Label] = []
var cursors: Array[Label] = []
var timer_label: Label


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var screen := get_viewport_rect().size
	var background := ColorRect.new()
	background.color = Color(0.05, 0.18, 0.35)
	background.size = screen
	add_child(background)

	for p in 2:
		var x := screen.x * (0.22 if p == 0 else 0.78)
		var sprite := AnimatedSprite2D.new()
		sprite.sprite_frames = FRAMES
		sprite.position = Vector2(x, screen.y * 0.36)
		sprite.scale = Vector2.ONE * (screen.y / 170.0)
		sprite.flip_h = p == 1
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(sprite)
		sprite.play(&"idle")
		portraits.append(sprite)
		_text("JOUEUR %d" % (p + 1), Vector2(x - 180, 10), 26)
		names.append(_text("", Vector2(x - 180, screen.y * 0.57), 48))

	for i in CARDS:
		var d := i - (CARDS - 1) / 2.0
		var card := Panel.new()
		card.size = CARD
		card.pivot_offset = CARD / 2.0
		card.position = Vector2(screen.x / 2.0 + d * 108.0, screen.y * 0.79 - d * d * 4.0) - CARD / 2.0
		card.rotation = -d * 0.07
		add_child(card)
		cards.append(card)

		var f := i - FIRST
		if f >= 0 and f < FIGHTERS.size():
			var picture := TextureRect.new()
			picture.texture = FRAMES.get_frame_texture(&"idle", 0)
			picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			picture.size = CARD
			picture.modulate = FIGHTERS[f].color
			card.add_child(picture)
		else:
			card.modulate = Color(0.45, 0.55, 0.8)
			var mark := _text("?", Vector2.ZERO, 56, card)
			mark.size = CARD

	for p in 2:
		cursors.append(_text("%dP" % (p + 1), Vector2.ZERO, 32))
		cursors[p].size.x = 100
		cursors[p].modulate = Color(1, 0.35, 0.35) if p == 0 else Color(0.35, 0.8, 1)

	timer_label = _text("", Vector2(screen.x - 340, screen.y - 70), 40)
	_refresh()


func _text(content: String, pos: Vector2, font_size: int, parent: Node = self) -> Label:
	var label := Label.new()
	label.text = content
	label.position = pos
	label.size = Vector2(360, 60)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_constant_override("outline_size", 8)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	parent.add_child(label)
	return label


func _process(delta: float) -> void:
	time_left -= delta
	timer_label.text = "TEMPS %d" % ceili(maxf(time_left, 0.0))

	for p in 2:
		if locked[p]:
			continue
		var s := "_p%d" % (p + 1)
		var step := 0
		if Input.is_action_just_pressed("move_left" + s):
			step = -1
		if Input.is_action_just_pressed("move_right" + s):
			step = 1
		if step != 0:
			index[p] = posmod(index[p] + step, FIGHTERS.size())
			_refresh()
		if Input.is_action_just_pressed("attack" + s) or time_left <= 0.0:
			locked[p] = true
			Selection.colors[p] = FIGHTERS[index[p]].color
			_refresh()

	if locked[0] and locked[1]:
		set_process(false)
		await get_tree().create_timer(0.8).timeout
		get_tree().change_scene_to_file(FIGHT)


func _refresh() -> void:
	for p in 2:
		var fighter: Dictionary = FIGHTERS[index[p]]
		portraits[p].modulate = fighter.color
		names[p].text = fighter.name + ("  OK !" if locked[p] else "")
		var card: Panel = cards[FIRST + index[p]]
		var offset_y := -55.0 if p == 0 else CARD.y - 5.0
		cursors[p].position = card.position + Vector2(0, offset_y)
