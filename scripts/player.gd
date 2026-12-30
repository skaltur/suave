extends CharacterBody3D

@export var move_speed := 6.0
@export var acceleration := 24.0
@export var gravity := 22.0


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

	if is_on_floor():
		velocity.y = 0.0
	else:
		velocity.y -= gravity * delta

	move_and_slide()
