extends CanvasLayer

func _process(_delta: float) -> void:
	for player in get_tree().get_nodes_in_group("players"):
		if player.hp == 0:
			$Winner.text = "Joueur %d gagne !" % (3 - player.player_id)

		if player.player_id == 1:
			$HP1.value = player.hp
			$MP1.value = player.mp
		else:
			$HP2.value = player.hp
			$MP2.value = player.mp

	if $Winner.text != "" and Input.is_action_just_pressed("ui_accept"):
		get_tree().reload_current_scene()
	
	if $Winner.text != "" and Input.is_action_just_pressed("ui_cancel"):
		get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn")
