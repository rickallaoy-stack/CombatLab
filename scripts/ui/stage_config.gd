class_name StageConfig
extends RefCounted

const STAGE_DOJO: String = "dojo_sunset"
const STAGE_STREET: String = "street_night"

static var selected_stage_id: String = STAGE_DOJO

static var stages: Array[Dictionary] = [
	{
		"id": STAGE_DOJO,
		"label": "Dojo Crépuscule",
		"texture": "res://assets/environments/arena_dojo_sunset.png",
	},
	{
		"id": STAGE_STREET,
		"label": "Ruelle Nocturne",
		"texture": "res://assets/environments/arena_street_night.png",
	},
]


static func get_stage_index(stage_id: String) -> int:
	for i: int in range(stages.size()):
		if String(stages[i]["id"]) == stage_id:
			return i
	return 0


static func get_selected_stage() -> Dictionary:
	return stages[get_stage_index(selected_stage_id)]
