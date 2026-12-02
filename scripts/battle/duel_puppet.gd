class_name DuelPuppet
extends Node
## Gemini V4. 스프링은 원화가 보는 방향에서 계산하고 화면 이동만 마지막에 반전한다.
const DEFORM_SHADER := preload("res://shaders/spirit_deform.gdshader")
enum PoseState { IDLE, WINDUP, ATTACK, RECOIL, HIT, DODGE }

var mat := ShaderMaterial.new()
var facing := 1.0
var stiffness := 190.0
var damping := 16.0
var state := PoseState.IDLE
var elapsed := 0.0
var settle_after := 0.0
var frozen := false
var recoil_delay := 0.26
var use_skill_motion := true
var sync_impact := true
var action_motions: Dictionary = {}
var _physics_speed := 1.0
var _travel_scale := Vector2.ONE
var _dodge_scale := Vector2.ONE
var _pose_scale := Vector3.ONE
var _hover_px := 0.0
var _hover_frequency := 3.0
var _rim_strength := 1.0
var _attack_drop := 0.0
var _portrait_facing := 1.0

var travel := Vector2.ZERO
var velocity := Vector2.ZERO
var travel_goal := Vector2.ZERO
# x = 상체 기울기, y = 스쿼시, z = 꼬리 회전
var pose := Vector3.ZERO
var pose_velocity := Vector3.ZERO
var pose_goal := Vector3.ZERO
var flash := 0.0
var rim := 0.0
var rim_goal := 0.0


func attach(sprite: TextureRect, profile: Dictionary) -> void:
	_portrait_facing = -1.0 if profile.get("portrait_faces_left", false) else 1.0
	facing = (-1.0 if sprite.flip_h else 1.0) * _portrait_facing
	mat.shader = DEFORM_SHADER
	sprite.material = mat
	sprite.add_child(self)
	mat.set_shader_parameter("quad_size", sprite.size)
	for key in ["chest_center", "foot_uv", "breath_amp", "breath_freq", "tail_root", "tail_tip", "tail_radius",
		"tail_wave_amp", "tail_wave_freq", "deform_strength", "deform_region", "protect_region", "protect_region_2"]:
		if profile.has(key):
			mat.set_shader_parameter(key, profile[key])
	var tail_enabled := bool(profile.get("tail_enabled", profile.has("tail_root") and profile.has("tail_tip")))
	mat.set_shader_parameter("tail_enabled", tail_enabled)
	stiffness = float(profile.get("spring_stiffness", 190.0))
	damping = float(profile.get("spring_damping", 16.0))
	_physics_speed = maxf(0.01, float(profile.get("physics_speed", 1.0)))
	recoil_delay = float(profile.get("recoil_delay", 0.26))
	use_skill_motion = bool(profile.get("use_skill_motion", true))
	sync_impact = bool(profile.get("sync_impact", true))
	action_motions = profile.get("action_motions", {})
	_travel_scale = profile.get("travel_scale", Vector2.ONE)
	_dodge_scale = profile.get("dodge_scale", Vector2.ONE)
	_pose_scale = profile.get("pose_scale", Vector3.ONE)
	_hover_px = float(profile.get("hover_px", 0.0))
	_hover_frequency = float(profile.get("hover_frequency", 3.0))
	_rim_strength = float(profile.get("rim_strength", 1.0))
	reset_immediate()


func play_windup() -> void:
	state = PoseState.WINDUP
	settle_after = 0.0
	travel_goal = Vector2(-14, 8) * _travel_scale
	pose_goal = Vector3(-0.14, -0.14, -0.27)
	pose_velocity += Vector3(0, -1.1, -1.8)
	rim_goal = 0.85


func play_attack(melee: bool, behavior: Dictionary = {}) -> void:
	state = PoseState.ATTACK
	var attack_scale: Vector2 = behavior.get("attack_scale", Vector2.ONE)
	travel_goal = (Vector2(48, -6) if melee else Vector2(24, -3)) * _travel_scale * attack_scale
	travel_goal.y += float(behavior.get("attack_lift", 0.0)) * _travel_scale.y
	settle_after = float(behavior.get("drop_after", 0.0))
	_attack_drop = float(behavior.get("attack_drop", 0.0)) * _travel_scale.y
	pose_goal = Vector3(0.18 if melee else 0.14, 0.10, 0.29)
	velocity.x += (380.0 if melee else 210.0) * _travel_scale.x * attack_scale.x
	pose_velocity += Vector3(1.6, 1.3, 2.6)
	rim_goal = 0.35


func play_recoil() -> void:
	state = PoseState.RECOIL
	settle_after = 0.22
	travel_goal = Vector2(-18, 4) * _travel_scale
	pose_goal = Vector3(-0.12, -0.09, -0.24)
	velocity.x = -260.0 * _travel_scale.x
	pose_velocity.x = -1.4
	pose_velocity.z = -2.3
	rim_goal = 0.0


func play_hit(strength: float) -> void:
	state = PoseState.HIT
	settle_after = 0.19
	travel_goal = Vector2(-26, 5) * strength * _travel_scale
	pose_goal = Vector3(-0.17, -0.15, -0.28) * strength
	velocity = Vector2(-320, 0) * strength * _travel_scale
	pose_velocity = Vector3(-2.0, -1.4, -2.0) * strength
	rim_goal = 0.0
	flash = 0.85
	_sync_visuals()


func play_dodge() -> void:
	state = PoseState.DODGE
	settle_after = 0.18
	var dodge_motion := _travel_scale * _dodge_scale
	travel_goal = Vector2(-34, -14) * dodge_motion
	pose_goal = Vector3(-0.15, 0.10, 0.28)
	velocity = Vector2(-340, -190) * dodge_motion
	pose_velocity = Vector3(0, 1.2, 2.4)
	rim_goal = 0.0


func set_idle() -> void:
	state = PoseState.IDLE
	settle_after = 0.0
	travel_goal = Vector2.ZERO
	pose_goal = Vector3.ZERO
	rim_goal = 0.0


func reset_immediate() -> void:
	set_idle()
	frozen = false
	travel = Vector2.ZERO
	velocity = Vector2.ZERO
	pose = Vector3.ZERO
	pose_velocity = Vector3.ZERO
	flash = 0.0
	rim = 0.0
	_sync_visuals(true)


func _process(delta: float) -> void:
	if frozen:
		return
	elapsed += delta
	# Godot delta already includes battle speed. Integrate all scaled time in stable small steps.
	var simulated := delta * _physics_speed
	var steps := maxi(1, ceili(simulated * 120.0))
	var dt := simulated / steps
	for i in steps:
		if settle_after > 0.0:
			settle_after -= dt
			if settle_after <= 0.0:
				if state == PoseState.ATTACK:
					travel_goal.y = _attack_drop
				else:
					set_idle()
		velocity += ((travel_goal - travel) * Vector2(1, 1.1) * stiffness - velocity * damping) * dt
		travel += velocity * dt
		pose_velocity += ((pose_goal - pose) * Vector3(0.95, 1.2, 0.55) * stiffness
			- pose_velocity * Vector3(0.9, 0.95, 0.65) * damping) * dt
		pose += pose_velocity * dt
	flash = maxf(0.0, flash - delta * 3.8)
	rim = lerpf(rim, rim_goal, 1.0 - exp(-10.0 * delta))
	_sync_visuals()


func _sync_visuals(reset: bool = false) -> void:
	var hover_y := 0.0 if reset else sin(elapsed * _hover_frequency) * _hover_px
	mat.set_shader_parameter("time_sec", elapsed)
	mat.set_shader_parameter("travel_px", Vector2(travel.x * facing, travel.y + hover_y))
	mat.set_shader_parameter("lean_x", clampf(pose.x * _pose_scale.x * _portrait_facing, -0.21, 0.21))
	mat.set_shader_parameter("squash_y", clampf(pose.y * _pose_scale.y, -0.19, 0.15))
	mat.set_shader_parameter("tail_angle", clampf(pose.z * _pose_scale.z, -0.38, 0.38))
	mat.set_shader_parameter("flash_amount", flash)
	mat.set_shader_parameter("rim_amount", clampf(rim * _rim_strength, 0.0, 1.0))
