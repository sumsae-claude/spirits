extends Control
## Run after tools/animation_inventory.py. -- --focus, --walk, or full popup matrix.
const Arena = preload("res://assets/battle/bg_water.png")
const Preview = preload("res://scripts/ui/field_motion_preview.gd")
const Opponents = ["dewdrop", "swampgator", "glowfairy", "torchimp", "lightdragon", "guardian_fire", "summoner_water"]
var failures := 0
var caption := Label.new()

func unit(id: String) -> Spirit:
	if id.begins_with("summoner_"):
		return Summoner.create_summoner("하린", id.trim_prefix("summoner_"), 30)
	return Spirit.create(id, 1)

func _ready() -> void:
	call_deferred("_run")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var file := FileAccess.open("res://docs/animation_inventory.csv", FileAccess.READ)
	file.get_csv_line()
	var actions := []
	var roster := []
	while not file.eof_reached():
		var row := file.get_csv_line()
		if row.size() < 14 or row[11] in ["", "지원", "계약"]:
			continue
		if row[12] == "basic":
			roster.append(row)
		actions.append(row)
	assert(roster.size() == 98 and actions.size() == 286)
	add_child(caption)
	caption.position = Vector2(24, 190)
	caption.add_theme_font_size_override("font_size", 26)
	if "--walk" in args:
		await walks(roster)
	else:
		if "--focus" in args:
			actions = [actions[0]]
		var n := 0
		for row in actions:
			var ids := Opponents if "--matrix" in args else [Opponents[n % Opponents.size()]]
			if "--focus" in args:
				ids = ["dewdrop","swampgator"]
			for id in ids:
				for hit in [true,false]:
					await popup(row, id, hit)
					n += 1
		print("QA_POPUPS ", n, " errors=", failures)
	get_tree().quit(1 if failures else 0)

func popup(row: PackedStringArray, id: String, hit: bool) -> void:
	var actor := unit(row[0])
	var defender := unit(id)
	var action := {"type":"attack"} if row[12] == "basic" else {"type":"sskill" if actor is Summoner else "skill", "skill_id":row[12]}
	caption.text = "%s · %s\n%s · %s" % [row[1],row[13],defender.display_name(),"명중" if hit else "회피"]
	var duel := DuelView.open(self, actor, defender, Arena, Color.WHITE, Color.WHITE)
	await get_tree().process_frame
	inspect.call_deferred(duel, hit)
	await duel.attack(0, action, GameData.element_color(actor.element()), "", row[13], hit)
	await duel.finish()
	await get_tree().process_frame

func inspect(duel: DuelView, hit: bool) -> void:
	for layer in duel._field.get_children():
		if layer.get_child_count() and layer.get_child(0) is DuelView.Sequence:
			var fx = layer.get_child(0)
			var anchor: Vector2 = duel._home[1] + duel._sprites[1].pivot_offset
			if hit and not fx.target.is_equal_approx(anchor):
				print("QA_OFFSET ", caption.text.replace("\n"," "), " ",fx.target-anchor)
				failures += 1
			return
	failures += 1
	print("QA_NO_SEQUENCE ", caption.text)

func walks(roster: Array) -> void:
	caption.position = Vector2(18, 10)
	for start in range(0, roster.size(), 20):
		var page := Control.new()
		add_child(page)
		var previews := []
		for i in mini(20,roster.size()-start):
			var row: PackedStringArray = roster[start+i]
			var p := Preview.new()
			p.setup(unit(row[0]))
			p.size = Vector2(430,318)
			p.scale = Vector2(0.41,0.41)
			p.position = Vector2(4+179*(i%4),100+236*(i/4))
			p.set_moving(false)
			page.add_child(p)
			previews.append(p)
			var label := Label.new()
			label.text = row[1]+" "+row[3] if row[0].begins_with("summoner_") else row[1]
			label.position = p.position + Vector2(4,134)
			label.add_theme_font_size_override("font_size", 21)
			page.add_child(label)
		caption.text = "제자리 · 5 FPS · %d / 5" % (1+start/20)
		await get_tree().create_timer(16.0).timeout
		for p in previews:
			p.set_moving(true)
		caption.text = "왕복 이동 · %d / 5" % (1+start/20)
		await get_tree().create_timer(5.3).timeout
		page.queue_free()
	print("QA_WALK ",roster.size())
