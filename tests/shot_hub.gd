extends Node
## 화면 확인용: 거점 정령 보관소 마당 · 진화 비교 화면 PNG (SHOT_DIR)

func _ready() -> void:
	var ph := Node.new()
	get_tree().root.add_child.call_deferred(ph)
	await get_tree().process_frame
	get_tree().current_scene = ph
	var out := OS.get_environment("SHOT_DIR")
	GameState.new_game("테스트", "water")
	for sid in ["emberbean", "pebble", "breezebird", "whirlmouse", "ashfox", "mossturtle", "dewdrop"]:
		GameState.party.append(Spirit.create(sid, 4))
	(GameState.party[1] as Spirit).level = 9
	get_tree().change_scene_to_file("res://scenes/hub.tscn")
	for i in 60:
		await get_tree().process_frame
	_shot(out, "h1_yard")
	var hub := get_tree().current_scene
	hub._select(GameState.party[1])
	for i in 20:
		await get_tree().process_frame
	_shot(out, "h2_evolve")
	(GameState.party[1] as Spirit).affinity = 80
	hub._open_evolve_window()
	for i in 10:
		await get_tree().process_frame
	_shot(out, "h2e_evowin")
	for c in hub.get_children():
		if c is ColorRect:
			c.queue_free()
	for sid in ["emberbean", "blazebean", "ashfox", "cindernewt", "torchimp", "lanternfairy", "goldlion", "glowfairy"]:
		GameState.see_spirit(sid, sid != "torchimp")
	var dx := DexScreen.open(hub)
	for i in 5:
		await get_tree().process_frame
	dx._pick("goldlion")
	for i in 8:
		await get_tree().process_frame
	_shot(out, "h7_dex")
	dx._close()
	GameState.add_item("herb_potion", 2)
	GameState.summoner.items = ["herb_potion", "wood_wand", ""]
	hub._select(GameState.summoner)
	for i in 10:
		await get_tree().process_frame
	var eds := hub.find_children("*", "EquipEditor", true, false)
	if not eds.is_empty():
		eds[0]._toggle(0)
	for i in 10:
		await get_tree().process_frame
	_shot(out, "h2b_picker")
	GameState.add_item("hawk_bead")
	if not eds.is_empty():
		eds[0]._pick_preview("hawk_bead")
	for i in 10:
		await get_tree().process_frame
	_shot(out, "h2c_preview")
	hub._on_back()
	for i in 5:
		await get_tree().process_frame
	for iid in ["herb", "herb", "fire_flower", "iron_ore", "twig", "oak_twig", "rough_ore", "steel_sword", "brass_ring", "fire_crystal", "sleep_powder", "red_berry"]:
		GameState.add_item(iid)
	GameState.known_recipes = [0, 4, 30, 50]
	var cw := CraftScreen.open(hub)
	for i in 5:
		await get_tree().process_frame
	cw._pick("fire_crystal")
	cw._pick("brass_ring")
	for i in 8:
		await get_tree().process_frame
	_shot(out, "h3_craft")
	cw._open_book()
	for i in 8:
		await get_tree().process_frame
	_shot(out, "h4_book")
	GameState.gold = 600
	get_tree().change_scene_to_file("res://scenes/world_map.tscn")
	for i in 40:
		await get_tree().process_frame
	var wm := get_tree().current_scene
	var shop: Dictionary = GameData.find_node("2-shop")["node"]
	wm._open_shop(shop)
	for i in 5:
		await get_tree().process_frame
	wm._shop_select(str(wm._shop_stock()[0]))
	for i in 8:
		await get_tree().process_frame
	_shot(out, "h5_shop")
	wm._close_overlay()
	GameState.cleared_stages = ["1-1", "1-2", "1-3", "1-4", "1-5", "1-6", "2-1", "2-e1", "2-2", "2-shop", "2-town", "2-3", "2-e2", "2-4"]
	wm.chapter = 1
	wm.selected = wm._nodes().size() - 1
	wm._rebuild_panel()
	wm.queue_redraw()
	for i in 10:
		await get_tree().process_frame
	_shot(out, "h6_map")
	get_tree().quit()


func _shot(out: String, name: String) -> void:
	get_viewport().get_texture().get_image().save_png(out.path_join(name + ".png"))
	print("SHOT ", name)
