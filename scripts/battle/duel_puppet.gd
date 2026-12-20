class_name DuelPuppet
extends Node
## Gemini V4. 스프링은 원화가 보는 방향에서 계산하고 화면 이동만 마지막에 반전한다.
const DEFORM_SHADER := preload("res://shaders/spirit_deform.gdshader")
enum PoseState { IDLE, WINDUP, ATTACK, RECOIL, HIT, DODGE }

var mat := ShaderMaterial.new()
var facing: float
var stiffness: float
var damping: float
var state := PoseState.IDLE
var elapsed := 0.0
var settle_after := 0.0
var frozen := false
var idle_paused := false
var recoil_delay: float
var use_skill_motion: bool
var sync_impact: bool
var action_motions: Dictionary
var _physics_speed: float
var _travel_scale: Vector2
var _dodge_scale: Vector2
var _pose_scale: Vector3
var _hover_px: float
var _hover_frequency: float
var _wing_amplitude: float
var _wing_frequency: float
var _rim_strength: float
var _attack_drop := 0.0
var _portrait_facing: float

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


## profile은 DuelProfiles.puppet_for 또는 puppet_profile에서 해석한 결과를 받는다.
func attach(sprite: TextureRect, profile: Dictionary) -> void:
	_portrait_facing = -1.0 if profile["portrait_faces_left"] else 1.0
	facing = (-1.0 if sprite.flip_h else 1.0) * _portrait_facing
	mat.shader = DEFORM_SHADER
	sprite.material = mat
	sprite.add_child(self)
	mat.set_shader_parameter("quad_size", sprite.size)
	for key in ["chest_center", "foot_uv", "breath_amp", "breath_freq", "tail_root", "tail_tip", "tail_radius",
		"tail_wave_amp", "tail_wave_freq", "deform_strength", "deform_region", "protect_region", "protect_region_2",
		"wing_left", "wing_right", "wing_width"]:
		if profile.has(key):
			mat.set_shader_parameter(key, profile[key])
	mat.set_shader_parameter("tail_enabled", profile["tail_enabled"])
	stiffness = profile["spring_stiffness"]
	damping = profile["spring_damping"]
	_physics_speed = maxf(0.01, profile["physics_speed"])
	recoil_delay = profile["recoil_delay"]
	use_skill_motion = profile["use_skill_motion"]
	sync_impact = profile["sync_impact"]
	action_motions = profile["action_motions"]
	_travel_scale = profile["travel_scale"]
	_dodge_scale = profile["dodge_scale"]
	_pose_scale = profile["pose_scale"]
	_hover_px = profile["hover_px"]
	_hover_frequency = profile["hover_frequency"]
	_wing_amplitude = float(profile.get("wing_amplitude", 0.0))
	_wing_frequency = float(profile.get("wing_frequency", 0.0))
	_rim_strength = profile["rim_strength"]
	reset_immediate()


func play_windup(behavior: Dictionary = {}) -> void:
	state = PoseState.WINDUP
	settle_after = 0.0
	var windup_travel: Vector2 = behavior.get("windup_travel", Vector2(-14, 8))
	travel_goal = windup_travel * _travel_scale
	pose_goal = behavior.get("windup_pose", Vector3(-0.14, -0.14, -0.27))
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
	if not idle_paused:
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
	if _wing_amplitude > 0.0:
		# The beat runs during idle. The existing spring adds lift in windup and a downstroke on release.
		var beat := sin(elapsed * TAU * _wing_frequency)
		var angle := clampf(beat * _wing_amplitude + pose.x * 0.8, -0.56, 0.56)
		mat.set_shader_parameter("wing_angle", 0.0 if reset else angle)
	mat.set_shader_parameter("flash_amount", flash)
	mat.set_shader_parameter("rim_amount", clampf(rim * _rim_strength, 0.0, 1.0))
