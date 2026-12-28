class_name DuelView
extends Control
## '전투 중' 연출 창 (원작처럼): 공격할 때마다 두 유닛을 작은 전장에 띄워 공격 → 피격 → 반격을 보여 준다.
## 화면을 누르면 남은 연출을 건너뛴다. '?' 도움말에서 연출 자체를 끌 수 있다 (flags.battle_anim).

signal attack_idle_changed(side: int, paused: bool)

const W := 680.0
const FIELD_H := 278.0
const Sequence = preload("res://scripts/battle/duel_sequence.gd")
const Profiles = preload("res://scripts/battle/duel_profiles.gd")

var skip := false
var _fighters: Array[Spirit] = []
var _panel: PanelContainer
var _field: Control
var _sprites := [null, null]      # 0 = 왼쪽(공격), 1 = 오른쪽(방어)
var _puppets: Array[DuelPuppet] = [null, null]
var _walk_sheets: Array[AnimatedTexture] = [null, null]
var _walk_phase := [0.0, 0.0]
var _idle_paused := [false, false]
var _bars := [null, null]
var _hp_labels := [null, null]
var _heads := [null, null]
var _home := [Vector2.ZERO, Vector2.ZERO]
var _max_hp := [1, 1]
var _mp_bars := [null, null]
var _mp_labels := [null, null]
var _max_mp := [1, 1]
var _prof := [{}, {}]            # 각 쪽이 마지막으로 쓴 모션 프로파일 (피격 반응은 '때린 쪽' 프로파일을 따른다)
var _shake_tw: Tween = null
var _reacted := ["", ""]         # 폭발 순간에 이미 보여 준 피격 반응 ("hit" / "miss") → show_hit·show_miss가 겹쳐 하지 않게
var _tails := 0                  # 뒤에서 아직 재생 중인 폭발·연기 여운 수 (finish가 기다림)
var _shake_base := Vector2.ZERO
var _sample_layers: Array[Control] = [null, null]
var _hit_textures: Array[Texture2D] = [null, null]
var _hit_tweens: Array[Tween] = [null, null]


static func open(parent: Control, left: Spirit, right: Spirit, bg: Texture2D, left_col: Color, right_col: Color,
		tip: String = "화면을 누르면 넘김 · '?'에서 연출 끄기") -> DuelView:
	var d := DuelView.new()
	parent.add_child(d)
	d._build(left, right, bg, left_col, right_col, tip)
	return d


func _build(left: Spirit, right: Spirit, bg: Texture2D, left_col: Color, right_col: Color, tip: String) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_panel = PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.1, 0.11, 0.16, 0.97)
	st.border_color = UIKit.GOLD.darkened(0.2)
	st.set_border_width_all(3)
	st.set_corner_radius_all(12)
	st.content_margin_left = 10
	st.content_margin_right = 10
	st.content_margin_top = 8
	st.content_margin_bottom = 8
	_panel.add_theme_stylebox_override("panel", st)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.custom_minimum_size = Vector2(W, 0)
	_panel.position = Vector2((720.0 - W) * 0.5, 300.0)
	add_child(_panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(vb)
	vb.add_child(UIKit.label("전투 중", 20, UIKit.GOLD))
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	vb.add_child(head)
	for i in 2:
		var l := UIKit.label("", 19, Color.WHITE)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if i == 0 else HORIZONTAL_ALIGNMENT_RIGHT
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		head.add_child(l)
		_heads[i] = l
	_field = Control.new()
	_field.custom_minimum_size = Vector2(W - 20.0, FIELD_H)
	_field.clip_contents = true
	_field.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(_field)
	var back := TextureRect.new() if bg != null else null
	if back != null:
		back.texture = bg
		back.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		back.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		back.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		back.modulate = Color(0.85, 0.85, 0.85)
		_field.add_child(back)
	else:
		var cr := ColorRect.new()
		cr.color = Color(0.25, 0.4, 0.22)
		cr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_field.add_child(cr)
	_fighters.assign([left, right])
	var cols := [left_col, right_col]
	for i in 2:
		var s: Spirit = _fighters[i]
		var rig := Profiles.puppet_for(s)
		var tr := TextureRect.new()
		tr.texture = GameData.battle_sprite_for(s) if s is Summoner else GameData.portrait_for(s)
		_walk_sheets[i] = tr.texture as AnimatedTexture
		if _walk_sheets[i] != null:
			tr.texture = GameData.summoner_still(_walk_sheets[i], 0)   # AnimatedTexture와 공유하지 않는 프레임
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.size = Vector2(112, 112)
		tr.pivot_offset = Vector2(56, 56)
		tr.flip_h = (i == 1) != bool(rig.get("portrait_faces_left", false))
		var home := Vector2(110.0 if i == 0 else W - 20.0 - 110.0 - 112.0, 65.0)
		tr.position = home
		var stage_idle := GameData.spirit_preview_duel_idle(s)
		if not stage_idle.is_empty():
			var idle_texture := GameData.spirit_preview_texture(s, "duel_idle")
			if idle_texture != null:
				var anchor := home + tr.pivot_offset
				var offset := Vector2(float(stage_idle["offset_x"]), float(stage_idle["offset_y"]))
				tr.texture = idle_texture
				tr.flip_h = i == 1
				tr.size = idle_texture.get_size()
				if tr.flip_h:
					offset.x = -offset.x - tr.size.x
				tr.position = anchor + offset
				tr.pivot_offset = -offset
				if not rig.is_empty():
					rig["deform_strength"] = 0.0
					rig["portrait_faces_left"] = false
		var fit := GameData.spirit_size(s)
		if not fit.is_empty():
			# 크기 등급: 발밑을 고정하고 배율만 바꾼다
			var k := float(fit["scale"])
			var from_anchor := -tr.pivot_offset * k + Vector2(0.0, float(fit["foot"]) * (1.0 - k) + float(fit.get("ground", 0.0)))
			tr.position += tr.pivot_offset + from_anchor
			tr.size *= k
			tr.pivot_offset = -from_anchor
		_home[i] = tr.position
		_field.add_child(tr)
		_sprites[i] = tr
		if not rig.is_empty():
			_puppets[i] = DuelPuppet.new()
			_puppets[i].attach(tr, rig)
		# HP 막대
		var bar_bg := ColorRect.new()
		bar_bg.color = Color(0, 0, 0, 0.7)
		bar_bg.size = Vector2(170, 14)
		bar_bg.position = Vector2(home.x - 29.0, FIELD_H - 44.0)
		_field.add_child(bar_bg)
		var bar := ColorRect.new()
		bar.color = Color(0.4, 0.9, 0.45)
		bar.size = Vector2(170, 14)
		bar.position = bar_bg.position
		_field.add_child(bar)
		_bars[i] = bar
		var hl := _lbl("", 16, cols[i])
		hl.position = Vector2(home.x - 29.0, FIELD_H - 68.0)
		_field.add_child(hl)
		_hp_labels[i] = hl
		_max_hp[i] = maxi(1, s.max_hp())
		_set_hp(i, s.hp)
		# MP 막대 (스킬을 쓰면 줄어든다)
		var mbg := ColorRect.new()
		mbg.color = Color(0, 0, 0, 0.7)
		mbg.size = Vector2(170, 10)
		mbg.position = Vector2(home.x - 29.0, FIELD_H - 26.0)
		_field.add_child(mbg)
		var mbar := ColorRect.new()
		mbar.color = Color(0.45, 0.65, 1.0)
		mbar.size = Vector2(170, 10)
		mbar.position = mbg.position
		_field.add_child(mbar)
		_mp_bars[i] = mbar
		var ml := _lbl("", 14, Color(0.7, 0.8, 1.0))
		ml.position = Vector2(home.x + 146.0, FIELD_H - 32.0)
		_field.add_child(ml)
		_mp_labels[i] = ml
		_max_mp[i] = maxi(1, s.max_mp())
		_set_mp(i, s.mp)
	vb.add_child(UIKit.label(tip, 15, UIKit.MUTED))
	# 창이 뜨는 순간부터 닫힐 때까지 양쪽 대기 모션(제자리 걷기·퍼펫 대기)을 멈춘다 (MP 표시·연출 전 대기·공격·반격·여운 모두)
	for side in 2:
		_hold_idle(side, true)


func _process(delta: float) -> void:
	for side in 2:
		var sheet := _walk_sheets[side]
		if sheet != null and not _idle_paused[side] and not skip:
			var previous := floori(_walk_phase[side])
			_walk_phase[side] = fposmod(_walk_phase[side] + delta * GameData.WALK_FPS, sheet.frames)
			var frame := floori(_walk_phase[side])
			if frame != previous:
				_sprites[side].texture = GameData.summoner_still(sheet, frame)


## 전투 연출 창이 뜬 뒤 첫 공격 전에 두 캐릭터가 마주 보고 서 있는 시간.
## 이때도 양쪽 대기 모션(제자리 걷기·퍼펫 대기)은 멈춘 채다 (_build에서 정지, 사용자 요청: 연출 창 안에서는 제자리걸음 없음).
## 배속(Engine.time_scale)을 따르고, 탭하면 바로 넘어간다.
const INTRO_SEC := 0.5


func intro() -> void:
	var elapsed := 0.0
	while elapsed + 0.00001 < INTRO_SEC and not skip and is_inside_tree():
		await get_tree().process_frame
		elapsed += get_process_delta_time()


func _hold_idle(side: int, hold: bool) -> void:
	if _idle_paused[side] == hold:
		return
	_idle_paused[side] = hold
	if _puppets[side] != null:
		_puppets[side].idle_paused = hold
	attack_idle_changed.emit(side, hold)


static func _lbl(text: String, size: int, col: Color) -> Label:
	var l := UIKit.label(text, size, col)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	return l


func set_header(left_text: String, right_text: String) -> void:
	_heads[0].text = left_text
	_heads[1].text = right_text


func _set_hp(i: int, hp: int) -> void:
	var r := clampf(float(hp) / float(_max_hp[i]), 0.0, 1.0)
	(_bars[i] as ColorRect).size.x = 170.0 * r
	(_bars[i] as ColorRect).color = Color(0.4, 0.9, 0.45) if r > 0.5 else (Color(1.0, 0.8, 0.3) if r > 0.25 else Color(1.0, 0.35, 0.3))
	(_hp_labels[i] as Label).text = "HP %d/%d" % [maxi(0, hp), _max_hp[i]]


func _set_mp(i: int, mp: int) -> void:
	(_mp_bars[i] as ColorRect).size.x = 170.0 * clampf(float(mp) / float(_max_mp[i]), 0.0, 1.0)
	(_mp_labels[i] as Label).text = "MP %d" % maxi(0, mp)


## 스킬 MP 소비: 이전 값에서 줄어드는 모습 + "MP-5"
func spend_mp(side: int, before: int, after: int) -> void:
	_set_mp(side, before)
	if skip:
		_set_mp(side, after)
		return
	var bar: ColorRect = _mp_bars[side]
	var tw := create_tween()
	tw.tween_property(bar, "size:x", 170.0 * clampf(float(after) / float(_max_mp[side]), 0.0, 1.0), 0.3)
	_float(side, "MP-%d" % (before - after), Color(0.55, 0.75, 1.0), 24, 40.0)
	await _wait(0.3)
	_set_mp(side, after)


func _input(event: InputEvent) -> void:
	if (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed) or (event is InputEventScreenTouch and event.pressed):
		skip = true
		_reset_puppets()
		get_viewport().set_input_as_handled()


func _reset_puppets() -> void:
	for side in 2:
		_close_sample(side)
		_restore_hit_texture(side)
		_hold_idle(side, false)
	for puppet in _puppets:
		if puppet != null:
			puppet.reset_immediate()
			puppet.set_process(false)


func _wait(sec: float) -> void:
	if skip or not is_inside_tree():
		return
	await get_tree().create_timer(sec).timeout


func _anchor(side: int) -> Vector2:
	# 전용 대기 이미지의 여백은 캐릭터별로 다르므로 각자 자신의 피벗으로 복원한다.
	return _home[side] + _sprites[side].pivot_offset


## hit: 이 공격이 명중하는가 (전투가 연출 전에 판정한 값). 프로파일 sync_hit이면 폭발 순간에 피격 반응을 맞춘다.
func attack(side: int, action: Dictionary, col: Color, element_fx: String = "", title: String = "", hit: bool = true) -> void:
	var prof := Profiles.resolve(_fighters[side], action)
	_prof[side] = prof
	if skip:
		return
	for sample_side in 2:
		_close_sample(sample_side)
	_restore_hit_texture(side)
	# 공격 시작부터 반격·피격·회피·여운까지 양쪽의 대기 위상만 정지한다.
	# 스프링과 이펙트는 계속 처리하며 finish/skip에서 정지를 해제한다.
	for idle_side in 2:
		_hold_idle(idle_side, true)
	var sprite: TextureRect = _sprites[side]
	var fx := Sequence.new()
	# HP·MP 줄 위 영역만 사용한다.
	fx.size = Vector2(W - 20, FIELD_H - 70)
	fx.configure(_fighters[side], action, _anchor(side),
		_anchor(1 - side), col, element_fx, prof)
	fx.hit = hit
	var puppet := _puppets[side]
	var defender := _puppets[1 - side]
	var sheet_sync := bool(prof["sync_hit"])
	var kind: String = action["type"]
	var basic := kind == "attack"
	var damaging_skill: bool = kind == "skill" or (
		kind == "sskill" and GameData.summoner_skills[action["skill_id"]]["type"] == "attack")
	var puppet_sync := (basic or damaging_skill) and (
		(puppet != null and puppet.sync_impact) or (defender != null and defender.sync_impact))
	var sample_sync := fx.sample_atlas != null and bool(fx.sample.get("sync_hit", false))
	var sync := sheet_sync or puppet_sync or sample_sync
	var damaging := damaging_skill or (basic and (sample_sync or puppet_sync or (sheet_sync and puppet != null)))
	if puppet_sync and not sheet_sync and not sample_sync:
		fx.sync_puppet_impact()
	var layer := Control.new()
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.size = fx.size
	if fx.sheet != null and fx.sample_atlas == null:
		layer.size.y = FIELD_H   # 발밑 마법진이 HP 줄 높이에서 직선으로 잘리지 않게 한다
	layer.clip_contents = true
	_field.add_child(layer)
	layer.add_child(fx)
	if fx.sample_atlas != null:
		_sample_layers[side] = layer
		sprite.hide()
	# 시트 연출: 기를 모으는 동안(마법진·꼬리 불꽃)은 캐릭터 아래에 그리고, 발사하면 위로 올린다
	var under := fx.sheet != null and fx.sample_atlas == null
	if under:
		_field.move_child(layer, _sprites[0].get_index())
	if title != "":
		_skill_title(title, col)
	var impact_shown := false
	var elapsed := 0.0
	var hold := 0.0          # 히트스톱 남은 시간: 이 동안은 연출 진행을 멈춘다 (배속이면 같이 빨라짐, 탭하면 바로 끝)
	var ghosts := 0
	var ghost_clock := 0.0
	var behavior: Dictionary = {}
	var recoil_at := 0.0
	if puppet != null:
		var motion := str(prof.get("puppet_action", ""))
		if motion.is_empty() and puppet.use_skill_motion:
			motion = puppet.action_motions.get(fx.motion, fx.motion)
		behavior = Profiles.PUPPET_ACTIONS.get(motion, {})
		var delay := float(behavior.get("recoil_delay", puppet.recoil_delay))
		recoil_at = fx.release_start * fx.seconds + minf(delay, (fx.impact_time - fx.release_start) * fx.seconds)
		puppet.play_windup(behavior)
	while elapsed < fx.seconds and not skip:
		var t := elapsed / fx.seconds
		fx.advance(t)
		if under and t >= fx.release_start:
			_field.move_child(layer, -1)
			under = false
		if puppet == null:
			_pose(sprite, side, fx, t, prof)
		else:
			if puppet.state == DuelPuppet.PoseState.WINDUP and t >= fx.release_start:
				puppet.play_attack(basic, behavior)
			if puppet.state == DuelPuppet.PoseState.ATTACK and elapsed >= recoil_at:
				puppet.play_recoil()
		if sample_sync and not hit and not impact_shown and t >= fx.impact_time - 0.16 / fx.seconds:
			if _reacted[1 - side] != "miss":
				_react_miss(1 - side)
		if damaging and not impact_shown and t >= fx.impact_time:
			impact_shown = true
			if not sync:
				_shake_field(float(prof["shake"]), float(prof["shake_time"]))
				hold = float(prof["hitstop"])
			elif hit:
				# 명중: 창 전체 흰 번쩍 + 강한 흔들림 + 히트스톱 + 대상이 폭발과 함께 밀리며 붉게
				_field_flash(float(prof["field_flash"]))
				_shake_field(float(prof["shake"]), float(prof["shake_time"]))
				hold = float(prof["hitstop"])
				if sample_sync or sheet_sync or defender != null:
					_react_hit(1 - side, prof)
			else:
				# 빗나감: 뒤쪽 땅에서 작은 폭발, 약한 흔들림, 히트스톱 없음, 대상은 피한다
				_shake_field(Profiles.SHAKE_NORMAL * 0.6, 0.2)
				if (sample_sync or sheet_sync or defender != null) and _reacted[1 - side] != "miss":
					_react_miss(1 - side)
		if puppet != null:
			puppet.frozen = hold > 0.0
		if sync and impact_shown and hold <= 0.0:
			# 폭발·연기 여운은 뒤에서 이어 재생하고, 전투는 바로 피격 숫자·HP를 보여 준다 (폭발과 같은 순간)
			_play_tail(fx, layer, sprite, side, elapsed)
			return
		await get_tree().process_frame
		var dt := get_process_delta_time()
		# 돌진하는 동안 잔상
		if not skip and ghosts < int(prof["afterimage"]) and _dash_amount(fx, t) > 0.25:
			ghost_clock += dt
			if ghost_clock >= 0.035:
				ghost_clock = 0.0
				ghosts += 1
				_ghost(sprite, prof["ghost_col"])
		if hold > 0.0:
			hold -= dt
		else:
			elapsed += dt
	sprite.position = _home[side]
	sprite.rotation = 0.0
	sprite.scale = Vector2.ONE
	sprite.modulate = Color.WHITE
	if skip:
		_stop_shake()
	if _sample_layers[side] == layer:
		_close_sample(side)
	layer.hide()
	layer.queue_free()


## 프로파일의 돌진 정도 (0 → 1 → 0): 발사 구간 앞쪽에서 튀어나갔다가 돌아온다
func _dash_amount(fx: Sequence, t: float) -> float:
	var a := fx.release_start
	var span := fx.impact_time - a
	return smoothstep(a, a + span * 0.16, t) * (1.0 - smoothstep(a + span * 0.3, a + span * 0.62, t))


func _pose(sprite: TextureRect, side: int, fx: Sequence, t: float, prof: Dictionary = {}) -> void:
	var charge := sin(PI * clampf(t / fx.release_start, 0, 1))
	var release := smoothstep(fx.release_start, fx.impact_time, t) * (1.0 - smoothstep(fx.impact_time, 1.0, t))
	var lunge := Vector2(15 * fx.facing, -7)
	match fx.motion:
		"dive", "roll", "sweep", "scissor", "thrust":
			# 원거리 창·화살은 발사하고, 기본 근접·돌진은 몸도 따라간다.
			if fx.motion != "thrust" or fx.glyph not in ["spear", "thorn", "feather", "arrow"]:
				lunge = (_anchor(1 - side) - _anchor(side)) * 0.76
		"chant", "spiral": lunge = Vector2(0, -26)
	var lift := -sin(release * PI) * (38 if fx.motion == "dive" else 12)
	if str(prof.get("name", "")) == "":
		# 기본 연출 (예전 그대로)
		sprite.position = _home[side] + Vector2(-12 * fx.facing * charge, lift) + lunge * release
		sprite.rotation = fx.facing * (-0.13 * charge + release * 0.18)
		if fx.motion == "roll":
			sprite.rotation += fx.facing * TAU * smoothstep(fx.release_start, fx.impact_time, t)
		sprite.scale = Vector2(1.0 + charge * 0.07, 1.0 - charge * 0.07)
		return
	# 프로파일 연출: 웅크림(스쿼시)·발광 → 돌진(늘어남) → 반동 → 제자리
	var crouch := float(prof["crouch"])
	var dash := _dash_amount(fx, t)
	var span := fx.impact_time - fx.release_start
	var rec := sin(PI * clampf((t - (fx.release_start + span * 0.16)) / (span * 0.3), 0.0, 1.0))
	var toward: Vector2 = (_anchor(1 - side) - _anchor(side)) * maxf(0.0, float(prof["dash"]))
	var pos: Vector2 = _home[side] + Vector2(-14 * fx.facing * charge, charge * float(prof["crouch_drop"]))
	pos += toward * dash + Vector2(-fx.facing * float(prof["recoil"]) * rec, lift * 0.6 - 10.0 * dash)
	sprite.position = pos
	sprite.rotation = fx.facing * (-0.1 * charge + 0.16 * dash - 0.08 * rec)
	sprite.scale = Vector2(1.0 + charge * crouch + dash * 0.14, 1.0 - charge * crouch - dash * 0.08)
	var glow := charge * float(prof["charge_glow"]) if t < fx.release_start else dash * float(prof["charge_glow"]) * 0.5
	sprite.modulate = Color.WHITE.lerp(prof["glow_col"], glow)


## 돌진 잔상: 지금 모습을 복사해 붉게 물들이고 금방 사라지게
func _ghost(sprite: TextureRect, col: Color) -> void:
	var g := TextureRect.new()
	g.texture = sprite.texture
	g.texture_filter = sprite.texture_filter
	g.expand_mode = sprite.expand_mode
	g.stretch_mode = sprite.stretch_mode
	g.flip_h = sprite.flip_h
	if sprite.material != null:
		g.material = sprite.material.duplicate()  # 잔상 생성 시점의 자세·발광을 고정
	g.size = sprite.size
	g.pivot_offset = sprite.pivot_offset
	g.position = sprite.position
	g.rotation = sprite.rotation
	g.scale = sprite.scale
	g.modulate = col
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_field.add_child(g)
	_field.move_child(g, sprite.get_index())
	var tw := g.create_tween()
	tw.tween_property(g, "modulate:a", 0.0, 0.22)
	tw.tween_callback(g.queue_free)


func _skill_title(text: String, col: Color) -> void:
	var band := ColorRect.new()
	band.color = Color(col.darkened(0.5), 0.75)
	band.size = Vector2(_field.custom_minimum_size.x, 46)
	band.position = Vector2(0, 8)
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_field.add_child(band)
	_field.move_child(band, 1)   # 배경 바로 위: 기술 이름 띠가 정령과 효과를 가려 잘린 것처럼 보이지 않게 한다
	var l := _lbl(text, 34, col.lightened(0.55))
	l.add_theme_constant_override("outline_size", 8)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.95))
	l.size = Vector2(_field.custom_minimum_size.x, 46)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.position = Vector2(-80, 8)
	l.modulate.a = 0.0
	_field.add_child(l)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(l, "position:x", 0.0, 0.25).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tw.tween_property(l, "modulate:a", 1.0, 0.2)
	tw.chain().tween_interval(0.42)
	tw.chain().tween_property(l, "modulate:a", 0.0, 0.3)
	tw.parallel().tween_property(band, "modulate:a", 0.0, 0.3)
	tw.chain().tween_callback(l.queue_free)
	tw.chain().tween_callback(band.queue_free)


## 폭발 뒤 여운: 공격자는 제자리로 돌아오고, 폭발·연기는 끝까지 재생된 뒤 사라진다 (탭하면 바로 정리)
func _play_tail(fx: Sequence, layer: Control, sprite: TextureRect, side: int, elapsed: float) -> void:
	_tails += 1
	var back: Tween
	if _puppets[side] == null:
		back = create_tween()
		back.tween_property(sprite, "position", _home[side], 0.16).set_ease(Tween.EASE_OUT)
		back.parallel().tween_property(sprite, "rotation", 0.0, 0.16)
		back.parallel().tween_property(sprite, "scale", Vector2.ONE, 0.16)
		back.parallel().tween_property(sprite, "modulate", Color.WHITE, 0.16)
	while elapsed < fx.seconds and not skip and is_inside_tree() and layer.visible:
		fx.advance(elapsed / fx.seconds)
		await get_tree().process_frame
		elapsed += get_process_delta_time()
	if skip and is_instance_valid(sprite):
		if back != null:
			back.kill()
		sprite.position = _home[side]
		sprite.rotation = 0.0
		sprite.scale = Vector2.ONE
		sprite.modulate = Color.WHITE
		_stop_shake()
	if is_instance_valid(layer):
		if _sample_layers[side] == layer:
			_close_sample(side)
		layer.queue_free()
	_tails -= 1


func _close_sample(side: int) -> void:
	var layer := _sample_layers[side]
	if not is_instance_valid(layer):
		return
	layer.hide()
	_sample_layers[side] = null
	_sprites[side].show()


func _restore_hit_texture(side: int) -> void:
	if _hit_tweens[side] != null:
		_hit_tweens[side].kill()
		_hit_tweens[side] = null
	if _hit_textures[side] != null:
		_sprites[side].texture = _hit_textures[side]
		_hit_textures[side] = null


## 명중 순간 창 전체가 하얗게 번쩍
func _field_flash(strength: float) -> void:
	if strength <= 0.0:
		return
	var f := ColorRect.new()
	f.color = Color(1.0, 0.95, 0.8, strength)
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	f.size = _field.custom_minimum_size
	_field.add_child(f)
	var tw := f.create_tween()
	tw.tween_property(f, "color:a", 0.0, 0.22).set_ease(Tween.EASE_OUT)
	tw.tween_callback(f.queue_free)


## 폭발 순간의 피격 반응 (프로파일의 밀림·플래시). show_hit은 숫자·HP만 보여 준다.
func _react_hit(side: int, prof: Dictionary) -> void:
	_reacted[side] = "hit"
	_close_sample(side)
	var hit_texture := GameData.spirit_preview_texture(_fighters[side], "hit")
	if hit_texture != null:
		_restore_hit_texture(side)
		_hit_textures[side] = _sprites[side].texture
		_sprites[side].texture = hit_texture
		var recovery := create_tween()
		_hit_tweens[side] = recovery
		recovery.tween_interval(0.24)
		recovery.tween_callback(_restore_hit_texture.bind(side))
	if _puppets[side] != null:
		_puppets[side].play_hit(clampf(float(prof.get("knock", 16.0)) / 24.0, 0.65, 1.15))
		return
	var spr: TextureRect = _sprites[side]
	spr.modulate = prof.get("flash", Color(1.0, 0.4, 0.4))
	var away := Vector2(1.0 if side == 1 else -1.0, 0.0)
	var knock := float(prof["knock"])
	var sh := create_tween()
	sh.tween_property(spr, "position", _home[side] + away * knock + Vector2(0, -4), 0.05).set_ease(Tween.EASE_OUT)
	sh.parallel().tween_property(spr, "rotation", away.x * 0.16, 0.05)
	sh.tween_property(spr, "position", _home[side] + away * knock * 0.35, 0.07)
	sh.tween_property(spr, "position", _home[side] + away * knock * 0.6, 0.05)
	sh.tween_property(spr, "position", _home[side], 0.12).set_ease(Tween.EASE_OUT)
	sh.parallel().tween_property(spr, "rotation", 0.0, 0.12)
	sh.parallel().tween_property(spr, "modulate", Color.WHITE, 0.35)


## 폭발 순간 회피: 위·뒤로 훌쩍 피했다 돌아온다
func _react_miss(side: int) -> void:
	_reacted[side] = "miss"
	if _puppets[side] != null:
		_puppets[side].play_dodge()
		return
	var spr: TextureRect = _sprites[side]
	var away := Vector2(1.0 if side == 1 else -1.0, 0.0)
	var dodge := create_tween()
	dodge.tween_property(spr, "position", _home[side] + away * 18.0 + Vector2(0, -34), 0.1).set_ease(Tween.EASE_OUT)
	dodge.tween_property(spr, "position", _home[side], 0.16).set_ease(Tween.EASE_IN)


## 연출 창 전체가 흔들린다. amp = 처음 세기(px), 이후 빠르게 줄어든다.
## 일반 흔들림 = Profiles.SHAKE_NORMAL, 강한 흔들림(폭발·강타) = Profiles.SHAKE_STRONG
func _shake_field(amp: float = Profiles.SHAKE_NORMAL, dur: float = 0.28) -> void:
	_stop_shake()
	_shake_base = _field.position
	var n := maxi(5, int(dur / 0.035))
	_shake_tw = create_tween()
	for i in n:
		var k := 1.0 - float(i) / n
		k *= k   # 빠른 감쇠
		var dir := 1.0 if i % 2 == 0 else -1.0
		_shake_tw.tween_property(_field, "position", _shake_base + Vector2(dir * amp * k, (0.5 if i % 3 == 0 else -0.4) * amp * k), dur / n)
	_shake_tw.tween_property(_field, "position", _shake_base, 0.03)


func _stop_shake() -> void:
	if _shake_tw != null and _shake_tw.is_valid():
		_shake_tw.kill()
		_field.position = _shake_base
	_shake_tw = null


func _float(side: int, text: String, col: Color, size: int = 34, dy: float = 0.0) -> void:
	var l := _lbl(text, size, col)
	l.add_theme_constant_override("outline_size", 6)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	l.position = _home[side] + Vector2(20, -10 + dy)
	_field.add_child(l)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(l, "position:y", l.position.y - 30.0, 0.6)
	tw.tween_property(l, "modulate:a", 0.0, 0.6).set_delay(0.3)
	tw.chain().tween_callback(l.queue_free)


func show_hit(side: int, dmg: int, hp: int) -> void:
	var spr: TextureRect = _sprites[side]
	_set_hp(side, hp)
	if skip:
		return
	_float(side, str(dmg), Color(1.0, 0.95, 0.6))
	if _puppets[side] != null and _reacted[side] != "hit":
		_react_hit(side, _prof[1 - side])
	if _reacted[side] == "hit":
		# 폭발 순간에 밀림·플래시를 이미 보여 줌 → 숫자·HP만
		_reacted[side] = ""
		if hp <= 0:
			var fade := create_tween()
			fade.tween_interval(0.25)
			fade.tween_property(spr, "modulate:a", 0.0, 0.35)
		await _wait(0.45)
		return
	var prof: Dictionary = _prof[1 - side]   # 때린 쪽 프로파일
	spr.modulate = prof.get("flash", Color(1.0, 0.4, 0.4))
	var sh := create_tween()
	if str(prof.get("name", "")) == "":
		sh.tween_property(spr, "position", _home[side] + Vector2(8, 0), 0.04)
		sh.tween_property(spr, "position", _home[side] + Vector2(-8, 0), 0.05)
		sh.tween_property(spr, "position", _home[side], 0.04)
	else:
		# 강한 피격: 맞은 반대쪽으로 크게 밀리며 기울었다가 흔들리며 돌아온다
		var away := Vector2(1.0 if side == 1 else -1.0, 0.0)
		var knock := float(prof["knock"])
		sh.tween_property(spr, "position", _home[side] + away * knock + Vector2(0, -4), 0.05).set_ease(Tween.EASE_OUT)
		sh.parallel().tween_property(spr, "rotation", away.x * 0.16, 0.05)
		sh.tween_property(spr, "position", _home[side] + away * knock * 0.35, 0.07)
		sh.tween_property(spr, "position", _home[side] + away * knock * 0.6, 0.05)
		sh.tween_property(spr, "position", _home[side], 0.1).set_ease(Tween.EASE_OUT)
		sh.parallel().tween_property(spr, "rotation", 0.0, 0.1)
	sh.parallel().tween_property(spr, "modulate", Color.WHITE, 0.3)
	if hp <= 0:
		sh.tween_property(spr, "modulate:a", 0.0, 0.35)
	await _wait(0.45)


func show_miss(side: int) -> void:
	if skip:
		return
	_float(side, "빗나감", Color(0.8, 0.85, 0.95), 28)
	if _puppets[side] != null and _reacted[side] != "miss":
		_react_miss(side)
	if _reacted[side] == "miss":
		_reacted[side] = ""   # 폭발 순간에 이미 피함
		await _wait(0.4)
		return
	var spr: TextureRect = _sprites[side]
	var dodge := create_tween()
	dodge.tween_property(spr, "position", _home[side] + Vector2(0 if side == 0 else 0, -26), 0.1)
	dodge.tween_property(spr, "position", _home[side], 0.12)
	await _wait(0.4)


func show_text(side: int, text: String, col: Color) -> void:
	if skip:
		return
	_float(side, text, col, 26)
	await _wait(0.3)


## 가운데 큰 글자 (반격! 등)
func banner(text: String, col: Color) -> void:
	if skip:
		return
	var l := _lbl(text, 46, col)
	l.add_theme_constant_override("outline_size", 8)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	l.size = Vector2(W - 20.0, 60)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.position = Vector2(0, FIELD_H * 0.5 - 40.0)
	_field.add_child(l)
	var tw := create_tween()
	tw.tween_property(l, "scale", Vector2(1.08, 1.08), 0.15)
	tw.tween_property(l, "modulate:a", 0.0, 0.3).set_delay(0.25)
	tw.tween_callback(l.queue_free)
	await _wait(0.5)


## 디스펠: side(0/1)에서 상대에게 금빛 실이 뻗는다
func thread(side: int) -> void:
	if skip:
		return
	var a: TextureRect = _sprites[side]
	var b: TextureRect = _sprites[1 - side]
	var from := a.position + Vector2(56, 50)
	var to := b.position + Vector2(56, 56)
	var hop := create_tween()
	hop.tween_property(a, "position", _home[side] + Vector2(0, -14), 0.1)
	hop.tween_property(a, "position", _home[side], 0.1)
	await hop.finished
	var line := Line2D.new()
	line.width = 4.0
	line.default_color = Color(1.0, 0.85, 0.4)
	line.points = PackedVector2Array([from, from])
	_field.add_child(line)
	var steps := 10
	for k in steps:
		if skip:
			break
		var t := float(k + 1) / steps
		var p := from.lerp(to, t) + Vector2(0, sin(t * PI * 3.0) * 10.0 * (1.0 - t))
		line.add_point(p)
		await _wait(0.03)
	_thread_line = line
	await _wait(0.15)


var _thread_line: Line2D = null


## 디스펠 성공: 금빛 고리로 감싸며 사라지고 "GET!"
func seal(side: int) -> void:
	var spr: TextureRect = _sprites[side]
	if skip:
		spr.modulate.a = 0.0
		return
	var ring := Line2D.new()
	ring.width = 5.0
	ring.default_color = Color(1.0, 0.85, 0.4)
	var c := spr.position + Vector2(56, 60)
	var pts := PackedVector2Array()
	for k in 25:
		var ang := TAU * k / 24.0
		pts.append(c + Vector2(cos(ang) * 64.0, sin(ang) * 28.0))
	ring.points = pts
	_field.add_child(ring)
	var tw := create_tween()
	tw.tween_property(ring, "scale", Vector2(0.9, 0.9), 0.0)
	tw.parallel().tween_property(spr, "modulate", Color(1.0, 0.9, 0.5, 1.0), 0.2)
	tw.tween_property(spr, "scale", Vector2(0.2, 0.2), 0.35)
	tw.parallel().tween_property(spr, "modulate:a", 0.0, 0.35)
	tw.parallel().tween_property(ring, "modulate:a", 0.0, 0.45)
	if _thread_line != null:
		tw.parallel().tween_property(_thread_line, "modulate:a", 0.0, 0.3)
	await banner("GET!", Color(1.0, 0.88, 0.4))
	await _wait(0.2)


## 디스펠 실패: 실이 끊기고 "저항!"
func resist(side: int) -> void:
	if skip:
		return
	if _thread_line != null:
		var tw := create_tween()
		tw.tween_property(_thread_line, "modulate", Color(1, 1, 1, 0), 0.25)
	var spr: TextureRect = _sprites[side]
	var sh := create_tween()
	sh.tween_property(spr, "position", _home[side] + Vector2(10, 0), 0.05)
	sh.tween_property(spr, "position", _home[side] + Vector2(-10, 0), 0.06)
	sh.tween_property(spr, "position", _home[side], 0.05)
	await banner("저항!", Color(0.6, 0.9, 1.0))


func finish() -> void:
	await _wait(0.35)
	# 폭발·연기 여운이 끝날 때까지 (탭하면 바로)
	while _tails > 0 and not skip and is_inside_tree():
		await get_tree().process_frame
	_reset_puppets()
	queue_free()
