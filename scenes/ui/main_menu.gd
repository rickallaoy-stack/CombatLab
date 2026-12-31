extends Control

func _ready() -> void:
	$VBoxContainer/Play.pressed.connect(_on_play)
	$VBoxContainer/Quit.pressed.connect(_on_quit)
	$VBoxContainer/Play.grab_focus()

func _on_play() -> void:
	get_tree().change_scene_to_file("res://scenes/ui/character_select.tscn")

func _on_quit() -> void:
	get_tree().quit()
