class_name SceneTransition
extends CanvasLayer

@export var fade_duration: float = 0.25

@onready var overlay: ColorRect = $Overlay


func _ready() -> void:
	overlay.modulate.a = 0.0
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE


func fade_to_scene(scene_path: String) -> void:
	if not ResourceLoader.exists(scene_path):
		return
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	var tween_out: Tween = create_tween()
	tween_out.tween_property(overlay, "modulate:a", 1.0, fade_duration)
	await tween_out.finished
	get_tree().change_scene_to_file(scene_path)
	var tween_in: Tween = create_tween()
	tween_in.tween_property(overlay, "modulate:a", 0.0, fade_duration)
	await tween_in.finished
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
