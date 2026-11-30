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
	facing = -1.0 if sprite.flip_h else 1.0
	mat.shader = DEFORM_SHADER
	sprite.material = mat
	sprite.add_child(self)
	mat.set_shader_parameter("quad_size", sprite.size)
	for key in ["chest_center", "tail_root", "tail_tip", "tail_radius", "breath_amp", "breath_freq", "tail_wave_amp", "tail_wave_freq"]:
		mat.set_shader_parameter(key, profile[key])
	stiffness = profile["spring_stiffness"]
	damping = profile["spring_damping"]
	reset_immediate()


func play_windup() -> void:
	state = PoseState.WINDUP
	settle_after = 0.0
	travel_goal = Vector2(-14, 8)
	pose_goal = Vector3(-0.14, -0.14, -0.27)
	pose_velocity += Vector3(0, -1.1, -1.8)
	rim_goal = 0.85


func play_attack(melee: bool) -> void:
	state = PoseState.ATTACK
	travel_goal = Vector2(48, -6) if melee else Vector2(24, -3)
	pose_goal = Vector3(0.18 if melee else 0.14, 0.10, 0.29)
	velocity.x += 380.0 if melee else 210.0
	pose_velocity += Vector3(1.6, 1.3, 2.6)
	rim_goal = 0.35


func play_recoil() -> void:
	state = PoseState.RECOIL
	settle_after = 0.22
	travel_goal = Vector2(-18, 4)
	pose_goal = Vector3(-0.12, -0.09, -0.24)
	velocity.x = -260.0
	pose_velocity.x = -1.4
	pose_velocity.z = -2.3
	rim_goal = 0.0


func play_hit(strength: float) -> void:
	state = PoseState.HIT
	settle_after = 0.19
	travel_goal = Vector2(-26, 5) * strength
	pose_goal = Vector3(-0.17, -0.15, -0.28) * strength
	velocity = Vector2(-320, 0) * strength
	pose_velocity = Vector3(-2.0, -1.4, -2.0) * strength
	rim_goal = 0.0
	flash = 0.85
	_sync_visuals()


func play_dodge() -> void:
	state = PoseState.DODGE
	settle_after = 0.18
	travel_goal = Vector2(-34, -14)
	pose_goal = Vector3(-0.15, 0.10, 0.28)
	velocity = Vector2(-340, -190)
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
	_sync_visuals()


func _process(delta: float) -> void:
	if frozen:
		return
	elapsed += delta
	# Godot delta already includes battle speed. Integrate all scaled time in stable small steps.
	var steps := maxi(1, ceili(delta * 120.0))
	var dt := delta / steps
	for i in steps:
		if settle_after > 0.0:
			settle_after -= dt
			if settle_after <= 0.0:
				set_idle()
		velocity += ((travel_goal - travel) * Vector2(1, 1.1) * stiffness - velocity * damping) * dt
		travel += velocity * dt
		pose_velocity += ((pose_goal - pose) * Vector3(0.95, 1.2, 0.55) * stiffness
			- pose_velocity * Vector3(0.9, 0.95, 0.65) * damping) * dt
		pose += pose_velocity * dt
	flash = maxf(0.0, flash - delta * 3.8)
	rim = lerpf(rim, rim_goal, 1.0 - exp(-10.0 * delta))
	_sync_visuals()


func _sync_visuals() -> void:
	mat.set_shader_parameter("time_sec", elapsed)
	mat.set_shader_parameter("travel_px", Vector2(travel.x * facing, travel.y))
	mat.set_shader_parameter("lean_x", clampf(pose.x, -0.21, 0.21))
	mat.set_shader_parameter("squash_y", clampf(pose.y, -0.19, 0.15))
	mat.set_shader_parameter("tail_angle", clampf(pose.z, -0.38, 0.38))
	mat.set_shader_parameter("flash_amount", flash)
	mat.set_shader_parameter("rim_amount", rim)
