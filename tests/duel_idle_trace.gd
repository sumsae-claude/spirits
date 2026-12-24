extends Node
## 전투 팝업 대기 모션 추적 (리안 대 이안 = 정령사 대 정령사, 정령사 대 V4 정령).
## 실제 전투 흐름의 팝업 세 가지에서 매 프레임 양쪽 그림의 실제 텍스처·프레임·V4 퍼펫 대기 시계·위치를 기록한다.
##  1) 공격 선택 창 (_show_attack_confirm → _compare_card)
##  2) 방어 선택 창 (_ask_response, 적의 공격에 반격·방어 고르기 → _compare_card)
##  3) 전투 연출 창 (_perform → MP·공격·피격·반격·여운·종료, DuelView) — 1·2·3배속과 탭 스킵
## 팝업이 떠 있는 동안 대기 모션(걷기 프레임·퍼펫 대기·흔들림)이 바뀌면 실패. 공격 동작(DuelView의 자세·이동)은 세지 않는다.
## 실행: godot --path . res://tests/duel_idle_trace.tscn          (-- --hold 로 화면 녹화용 대기 시간 늘림, -- --video --hold 로 비교 영상용 3장면만)
## 결과: IDLE_TRACE <장면> ... changes=<대기 변화 수> → 마지막 줄 IDLE_TRACE_PASS / IDLE_TRACE_FAIL

var board: Node = null
var failures := 0
var _duel: DuelView = null
var _duel_changes := 0
var _duel_frames := 0
var _duel_last: Array = [null, null]
var _duel_last_puppet: Array = [-1.0, -1.0]
var _duel_pix: Array = [0, 0]
var _duel_pix_changes := 0
var _attack_seen := false


## 연출 창 안에서 공격 연출이 진행 중인가 (공격·피격·여운 동안은 화면이 바뀌는 게 정상)
func _duel_attacking() -> bool:
	if _duel == null:
		return false
	for c in _duel._field.get_children():
		if c is Control and (c as Control).clip_contents and c.get_child_count() > 0:
			return true    # attack()이 만든 연출 층
	return _duel._tails > 0 or not _duel._sprites[0].position.is_equal_approx(_duel._home[0]) or not _duel._sprites[1].position.is_equal_approx(_duel._home[1])


func _ready() -> void:
	call_deferred("_run")


func _hold() -> float:
	return 2.5 if "--hold" in OS.get_cmdline_user_args() else 1.2


func _run() -> void:
	var placeholder := Node.new()
	get_tree().root.add_child(placeholder)
	get_tree().current_scene = placeholder
	GameState.new_game("리안", "fire")
	GameState.flags["battle_anim"] = true
	GameState.flags["response_mode"] = "counter"
	GameState.cleared_stages = ["1-1", "1-2"]
	GameState.start_stage(GameData.find_node("1-3")["node"])
	for frame in 90:
		await get_tree().process_frame
	board = get_tree().current_scene
	board.tut_queue.clear()
	board._show_next_tutorial()
	if "--dump" in OS.get_cmdline_user_args():
		await _scenario_duel("spirit", 1, false)
		get_tree().quit()
		return
	if "--video" in OS.get_cmdline_user_args():
		# 비교 영상용: 리안 대 이안만, 공격 선택 창 → 방어 선택 창 → 전투 연출 창 (1배속)
		await _scenario_confirm("summoner", 1)
		await _scenario_ask("summoner", 1)
		await _scenario_duel("summoner", 1, false)
		print("IDLE_TRACE_VIDEO_DONE fail=%d" % failures)
		get_tree().quit()
		return
	for opponent in ["summoner", "spirit"]:
		for speed in [1, 2, 3]:
			await _scenario_confirm(opponent, speed)
			await _scenario_ask(opponent, speed)
			await _scenario_duel(opponent, speed, false)
		await _scenario_duel(opponent, 1, true)
	await _verify_intro()
	print("IDLE_TRACE_PASS" if failures == 0 else "IDLE_TRACE_FAIL %d" % failures)
	get_tree().quit()


func _verify_intro() -> void:
	for speed in [1, 2, 3]:
		var duel := _intro_fixture()
		Engine.time_scale = float(speed)
		await get_tree().process_frame
		var frames_before := Engine.get_process_frames()
		var tick := get_process_delta_time()
		await duel.intro()
		var waited := (Engine.get_process_frames() - frames_before) * tick
		assert(absf(waited - 0.5) < tick + 0.001)
		assert(duel._idle_paused == [true, true])
		print("DUEL_INTRO_PASS x%d seconds=%.3f" % [speed, waited / speed])
		duel.queue_free()
		await get_tree().process_frame
	Engine.time_scale = 1.0
	var duel := _intro_fixture()
	var frames_before := Engine.get_process_frames()
	get_tree().create_timer(0.1).timeout.connect(func():
		var tap := InputEventScreenTouch.new()
		tap.pressed = true
		duel._input(tap))
	await duel.intro()
	assert(duel.skip and (Engine.get_process_frames() - frames_before) * get_process_delta_time() < 0.2)
	await duel.finish()
	print("DUEL_INTRO_SKIP_PASS")


func _intro_fixture() -> DuelView:
	var pair := _setup("summoner")
	return DuelView.open(board.ui_root, pair[0].spirit, pair[1].spirit, null, Color.WHITE, Color.WHITE)


## 리안(아군 정령사)과 상대(이안 정령사 또는 홍련여우)를 나란히 세운다
func _setup(opponent: String) -> Array:
	var actor: BattleUnit = board.summoner_unit
	actor.spirit = GameState.summoner
	actor.spirit.hp = actor.spirit.max_hp()
	actor.spirit.mp = actor.spirit.max_mp()
	var target: BattleUnit = board.stage_enemy_units[0] if not board.stage_enemy_units.is_empty() else board.enemy_summoner_unit
	target.spirit = Summoner.create_summoner("이안", "water", 5) if opponent == "summoner" else Spirit.create("crimsonfox", 8)
	target.team = 1
	target.status = ""
	actor.status = ""
	for c in board.grid.neighbors(actor.cell):
		if board.grid.is_walkable(c) and not board._occupied(target).has(c):
			target.cell = c
			target.draw_pos = board.grid.to_pixel(c)
			break
	return [actor, target]


# 창의 실제 캡처 해상도와 논리 UI 좌표가 다를 때도 같은 아이콘만 비교한다.
func _pixel_rect(item: Control, shot: Image) -> Rect2i:
	var transform := item.get_viewport().get_final_transform() * item.get_global_transform_with_canvas()
	var rect := Rect2i(transform * Rect2(Vector2.ZERO, item.size))
	return rect.intersection(Rect2i(Vector2i.ZERO, shot.get_size()))


## 팝업 안 그림들의 대기 모션 상태 (걷기 프레임·텍스처, 퍼펫 대기 시계, 위치)
func _snapshot(root: Node) -> Array:
	var out := []
	var shot := get_viewport().get_texture().get_image()
	for tr in root.find_children("*", "TextureRect", true, false):
		var t: TextureRect = tr
		if t.texture == null or t.size.x < 40.0:
			continue
		var frame := -1
		if t.texture is AnimatedTexture:
			frame = (t.texture as AnimatedTexture).current_frame
		var puppet_t := -1.0
		for ch in t.get_children():
			if ch is DuelPuppet:
				puppet_t = (ch as DuelPuppet).elapsed
		var r := _pixel_rect(t, shot)
		var pix := hash(shot.get_region(r).get_data()) if r.has_area() else 0
		out.append([t.get_instance_id(), t.texture.get_rid().get_id(), frame, puppet_t, t.position, pix])
	return out


func _trace(root: Node, seconds: float) -> Array:
	var changes := 0
	var frames := 0
	var prev := _snapshot(root)
	var waited := 0.0     # 게임 시간(배속 제외) 기준 — 녹화(--fixed-fps)에서도 같은 길이
	var kinds := {}
	while waited < seconds and is_instance_valid(root):
		await get_tree().process_frame
		waited += get_process_delta_time() / maxf(0.01, Engine.time_scale)
		if not is_instance_valid(root):
			break
		var cur := _snapshot(root)
		frames += 1
		for i in mini(cur.size(), prev.size()):
			if cur[i][1] != prev[i][1]:
				kinds["texture"] = true
				changes += 1
			elif cur[i][2] != prev[i][2]:
				kinds["walk_frame"] = true
				changes += 1
			elif not is_equal_approx(cur[i][3], prev[i][3]):
				kinds["puppet_idle"] = true
				changes += 1
			elif not (cur[i][4] as Vector2).is_equal_approx(prev[i][4]):
				kinds["bob"] = true
				changes += 1
			elif cur[i][5] != prev[i][5]:
				kinds["screen_pixels"] = true    # 텍스처는 같아도 화면에 그려진 그림이 바뀜
				changes += 1
		prev = cur
	return [frames, changes, kinds.keys(), prev.size()]


func _report(name: String, res: Array) -> void:
	var ok: bool = res[1] == 0 and res[3] >= 2
	if not ok:
		failures += 1
	print("IDLE_TRACE %s frames=%d icons=%d changes=%d kinds=%s %s" % [name, res[0], res[3], res[1], str(res[2]), "OK" if ok else "FAIL"])


func _scenario_confirm(opponent: String, speed: int) -> void:
	var pair := _setup(opponent)
	Engine.time_scale = float(speed)
	board.active = pair[0]
	board.choose_target = pair[1]
	board.confirm_pick = 0
	board._show_attack_confirm()
	await get_tree().process_frame
	_report("confirm/%s/x%d" % [opponent, speed], await _trace(board.attack_confirm, _hold()))
	board._close_attack_confirm()
	Engine.time_scale = 1.0
	await get_tree().process_frame


func _scenario_ask(opponent: String, speed: int) -> void:
	var pair := _setup(opponent)
	Engine.time_scale = float(speed)
	var before: int = board.ui_root.get_child_count()
	board._ask_response(pair[1], pair[0], {"type": "attack"}, true)   # 상대가 리안을 공격 → 반격/방어 고르기
	await get_tree().process_frame
	var overlay: Node = board.ui_root.get_child(board.ui_root.get_child_count() - 1)
	assert(board.ui_root.get_child_count() > before)
	_report("ask/%s/x%d" % [opponent, speed], await _trace(overlay, _hold()))
	for b in overlay.find_children("*", "Button", true, false):
		if "확인" in (b as Button).text or "결정" in (b as Button).text:
			(b as Button).pressed.emit()
			break
	for i in 10:
		await get_tree().process_frame
	if is_instance_valid(overlay) and not overlay.is_queued_for_deletion():
		overlay.queue_free()
	Engine.time_scale = 1.0
	await get_tree().process_frame


## 전투 연출 창: 양쪽 걷기 프레임·퍼펫 대기 시계는 공격 시작(양쪽 정지)부터 종료까지 바뀌면 안 됨
func _scenario_duel(opponent: String, speed: int, skip: bool) -> void:
	var pair := _setup(opponent)
	Engine.time_scale = float(speed)
	board.rng.seed = 1
	_duel = null
	_duel_changes = 0
	_duel_frames = 0
	_duel_pix = [0, 0]
	_duel_pix_changes = 0
	_attack_seen = false
	set_process(true)
	if skip:
		get_tree().create_timer(0.9 * speed).timeout.connect(func():
			if _duel != null and is_instance_valid(_duel):
				_duel.skip = true)
	await board._perform(pair[0], {"type": "attack"}, pair[1])
	while _duel != null and is_instance_valid(_duel):
		await get_tree().process_frame
	set_process(false)
	Engine.time_scale = 1.0
	_report("duel/%s/x%d%s" % [opponent, speed, "/skip" if skip else ""], [_duel_frames, _duel_changes, (["screen_pixels"] if _duel_pix_changes > 0 else []) + (["duel_idle"] if _duel_changes > _duel_pix_changes else []), 2])
	await get_tree().process_frame


func _process(_d: float) -> void:
	if board == null:
		return
	if _duel == null or not is_instance_valid(_duel):
		_duel = null
		for c in board.ui_root.get_children():
			if c is DuelView and not c.is_queued_for_deletion():
				_duel = c
				_duel_last = [null, null]
				_duel_last_puppet = [-1.0, -1.0]
	if _duel == null:
		return
	_duel_frames += 1
	# 실제 화면 픽셀 검사: 공격 전(MP 표시·연출 전 대기) 구간에 양쪽 그림 영역의 화면이 바뀌면 대기 모션이 보이는 것
	# (텍스처 객체가 같아도 GL Compatibility에서 AnimatedTexture 공유 프레임은 화면이 바뀔 수 있어 텍스처 비교만으로는 부족)
	# 공격이 한 번 시작된 뒤에는 피격 플래시·숫자 등으로 화면이 바뀌는 게 정상 → 화면 검사는 공격 전 구간(창이 뜬 3프레임 뒤 ~ 첫 공격)만
	if _duel_attacking():
		_attack_seen = true
	if _duel._idle_paused[0] and not _attack_seen and _duel_frames > 3:
		var shot := get_viewport().get_texture().get_image()
		for side in 2:
			var spr: TextureRect = _duel._sprites[side]
			var r := _pixel_rect(spr, shot)
			if not r.has_area():
				push_error("Empty duel capture region")
				failures += 1
				continue
			var h := hash(shot.get_region(r).get_data())
			if _duel_pix[side] != 0 and h != _duel_pix[side]:
				_duel_changes += 1
				_duel_pix_changes += 1
				if "--dump" in OS.get_cmdline_user_args() and _duel_pix_changes <= 12:
					shot.get_region(r).save_png("user://pixdiff_%02d_s%d.png" % [_duel_pix_changes, side])
					print("PIXDIFF ", _duel_pix_changes, " side=", side, " frame=", _duel_frames, " paused=", _duel._idle_paused, " tex=", _duel._sprites[side].texture)
			_duel_pix[side] = h
	else:
		_duel_pix = [0, 0]
	for side in 2:
		var spr: TextureRect = _duel._sprites[side]
		var puppet_t := -1.0
		if _duel._puppets[side] != null:
			puppet_t = _duel._puppets[side].elapsed
		# 연출 창이 떠 있는 동안 내내 (공격 전 MP 표시·연출 전 대기 포함) 정지해 있어야 함
		if not _duel._idle_paused[side] and not _duel.skip and not _duel.is_queued_for_deletion():   # 창이 닫히는 프레임은 제외
			_duel_changes += 1
			if "--dump" in OS.get_cmdline_user_args(): print("UNHELD side=", side, " frame=", _duel_frames)
		if true:
			if _duel_last[side] != null and spr.texture != _duel_last[side]:
				_duel_changes += 1
			if _duel_last_puppet[side] >= 0.0 and puppet_t >= 0.0 and not is_equal_approx(puppet_t, _duel_last_puppet[side]):
				_duel_changes += 1
				if "--dump" in OS.get_cmdline_user_args(): print("PUPPET side=", side, " frame=", _duel_frames, " ", _duel_last_puppet[side], "->", puppet_t, " state=", _duel._puppets[side].state)
		_duel_last[side] = spr.texture
		_duel_last_puppet[side] = puppet_t
