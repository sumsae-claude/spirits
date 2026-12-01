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
	# 실제 전투 창에서 고유 FX가 없는 기술에도 퍼펫이 발사 자세까지 진행하는지 확인한다.
	var no_fx := {"type": "skill", "skill_id": "water_lance"}
	var plain := DuelView.open(self, left, right, null, Color.WHITE, Color.WHITE)
	_check_release_and_skip(plain)
	await plain.attack(0, no_fx, color)
	assert(plain.skip and plain._prof[0]["name"] == "")
	await plain.finish()
	print("홍련여우 명중·회피 재현 완료")
	print("V4_NO_FX_PASS")
	get_tree().quit()


func _check_release_and_skip(duel: DuelView) -> void:
	await get_tree().process_frame
	assert(duel._puppets[0].state == DuelPuppet.PoseState.WINDUP)
	for frame in 120:
		await get_tree().process_frame
		if duel._puppets[0].state == DuelPuppet.PoseState.ATTACK:
			break
	assert(duel._puppets[0].state == DuelPuppet.PoseState.ATTACK)
	var tap := InputEventScreenTouch.new()
	tap.pressed = true
	duel._input(tap)
