extends CharacterBody3D

@export var move_speed := 6.0
@export var acceleration := 24.0
@export var gravity := 22.0
@export var melee_animation_duration := 0.32

var left_arm: Node3D
var right_arm: Node3D
var left_leg: Node3D
var right_leg: Node3D
var footstep_sound: AudioStreamPlayer3D
var melee_sound: AudioStreamPlayer3D
var hit_sound: AudioStreamPlayer3D
var pickup_sound: AudioStreamPlayer3D
var drop_sound: AudioStreamPlayer3D
var walk_time := 0.0
var attack_time := 0.0
var footstep_timer := 0.0
var is_attacking := false


func _ready() -> void:
	left_arm = get_node_or_null("LeftArmPivot") as Node3D
	right_arm = get_node_or_null("RightArmPivot") as Node3D
	left_leg = get_node_or_null("LeftLegPivot") as Node3D
	right_leg = get_node_or_null("RightLegPivot") as Node3D
	footstep_sound = get_node_or_null("FootstepSound") as AudioStreamPlayer3D
	melee_sound = get_node_or_null("MeleeSound") as AudioStreamPlayer3D
	hit_sound = get_node_or_null("HitSound") as AudioStreamPlayer3D
	pickup_sound = get_node_or_null("PickupSound") as AudioStreamPlayer3D
	drop_sound = get_node_or_null("DropSound") as AudioStreamPlayer3D


func play_pickup() -> void:
	if pickup_sound != null:
		pickup_sound.play()


func play_drop() -> void:
	if drop_sound != null:
		drop_sound.play()


func play_melee_attack() -> void:
	attack_time = 0.0
	is_attacking = true
	if melee_sound != null:
		melee_sound.play()


func play_hurt() -> void:
	if hit_sound != null:
		hit_sound.play()


func _process(delta: float) -> void:
	var movement_amount := clampf(Vector2(velocity.x, velocity.z).length() / move_speed, 0.0, 1.0)
	walk_time += delta * 9.0
	var gait := sin(walk_time) * movement_amount
	if movement_amount > 0.15 and not is_attacking:
		footstep_timer -= delta
		if footstep_timer <= 0.0 and footstep_sound != null:
			footstep_sound.play()
			footstep_timer = 0.34
	else:
		footstep_timer = minf(footstep_timer, 0.08)

	if is_attacking:
		attack_time += delta
		var attack_progress := clampf(attack_time / melee_animation_duration, 0.0, 1.0)
		var swing := sin(attack_progress * PI)
		if right_arm != null:
			right_arm.rotation.x = swing * 1.55
		if left_arm != null:
			left_arm.rotation.x = -swing * 0.35
		if attack_progress >= 1.0:
			is_attacking = false
	else:
		if left_arm != null:
			left_arm.rotation.x = gait * 0.42
		if right_arm != null:
			right_arm.rotation.x = -gait * 0.42

	if left_leg != null:
		left_leg.rotation.x = -gait * 0.56
	if right_leg != null:
		right_leg.rotation.x = gait * 0.56


func _physics_process(delta: float) -> void:
	var input_vector := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var camera := get_viewport().get_camera_3d()
	var right := Vector3.RIGHT
	var forward := Vector3.FORWARD
	if camera != null:
		var camera_basis := camera.global_transform.basis
		right = camera_basis.x
		right.y = 0.0
		right = right.normalized()
		forward = -camera_basis.z
		forward.y = 0.0
		forward = forward.normalized()

	var direction := right * input_vector.x + forward * -input_vector.y
	if direction.length_squared() > 1.0:
		direction = direction.normalized()

	var horizontal_velocity := Vector3(velocity.x, 0.0, velocity.z)
	horizontal_velocity = horizontal_velocity.move_toward(direction * move_speed, acceleration * delta)
	velocity.x = horizontal_velocity.x
	velocity.z = horizontal_velocity.z
	if direction.length_squared() > 0.01:
		look_at(global_position + direction, Vector3.UP)

	if is_on_floor():
		velocity.y = 0.0
	else:
		velocity.y -= gravity * delta

	move_and_slide()
