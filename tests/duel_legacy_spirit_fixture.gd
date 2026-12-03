extends Spirit
## A portrait-bearing test spirit without a V4 registration.

func _init() -> void:
	species_id = "npc_grey"
	level = 5
	full_heal()


func species() -> Dictionary:
	return GameData.species["rockfort"]
