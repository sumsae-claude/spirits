extends Control
## 같은 홍련여우 두 마리로 좌우 시전, 명중, 회피를 같은 순서로 재현한다.
func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	var left := Spirit.create("crimsonfox", 16)
	var right := Spirit.create("crimsonfox", 16)
	var color := GameData.element_color("fire")
	var duel := DuelView.open(self, left, right, preload("res://assets/battle/bg_grass.png"), Color.WHITE, Color.WHITE)
	duel.set_header("홍련여우", "홍련여우")
	var action := {"type": "skill", "skill_id": "inferno"}
	var skill: Dictionary = GameData.skills["inferno"]
	await get_tree().create_timer(0.75).timeout
	await duel.attack(0, action, color, str(skill.get("fx", "")), skill["name"], true)
	assert(duel._reacted[1] == "hit")
	var damage := BattleLogic.calc_damage(left, right, skill["power"], "fire")
	right.hp -= damage
	await duel.show_hit(1, damage, right.hp)
	await duel.banner("반격!", UIKit.GOLD)
	await duel.attack(1, action, color, str(skill.get("fx", "")), skill["name"], false)
	assert(duel._reacted[0] == "miss")
	await duel.show_miss(0)
	await duel.finish()
	print("홍련여우 명중·회피 재현 완료")
	get_tree().quit()
