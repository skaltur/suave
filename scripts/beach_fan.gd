extends CharacterBody3D

signal attack_landed
signal defeated

@export var move_speed := 2.8
@export var max_health := 3
@export var attack_range := 1.45
@export var attack_interval := 1.0
@export var attack_animation_duration := 0.3
@export var gravity := 22.0

var health := 3
var target: CharacterBody3D
var attack_timer := 0.0
var attack_time := 0.0
var walk_time := 0.0
var is_attacking := false
var is_defeated := false
var left_arm: Node3D
var right_arm: Node3D
var left_leg: Node3D
var right_leg: Node3D
var attack_sound: AudioStreamPlayer3D
var hit_sound: AudioStreamPlayer3D


func _ready() -> void:
	health = max_health
	left_arm = get_node_or_null("LeftArmPivot") as Node3D
	right_arm = get_node_or_null("RightArmPivot") as Node3D
	left_leg = get_node_or_null("LeftLegPivot") as Node3D
	right_leg = get_node_or_null("RightLegPivot") as Node3D
	attack_sound = get_node_or_null("AttackSound") as AudioStreamPlayer3D
	hit_sound = get_node_or_null("HitSound") as AudioStreamPlayer3D


func _process(delta: float) -> void:
	var movement_amount := clampf(Vector2(velocity.x, velocity.z).length() / move_speed, 0.0, 1.0)
	walk_time += delta * 8.0
	var gait := sin(walk_time) * movement_amount

	if is_attacking:
		var attack_progress := clampf(attack_time / attack_animation_duration, 0.0, 1.0)
		var swing := sin(attack_progress * PI)
		if right_arm != null:
			right_arm.rotation.x = swing * 1.45
		if left_arm != null:
			left_arm.rotation.x = -swing * 0.25
	else:
		if left_arm != null:
			left_arm.rotation.x = gait * 0.3
		if right_arm != null:
			right_arm.rotation.x = -gait * 0.3

	if left_leg != null:
		left_leg.rotation.x = -gait * 0.45
	if right_leg != null:
		right_leg.rotation.x = gait * 0.45


func _physics_process(delta: float) -> void:
	if is_defeated or not is_instance_valid(target):
		return

	attack_timer = maxf(0.0, attack_timer - delta)
	var to_target := target.global_position - global_position
	to_target.y = 0.0
	var distance := to_target.length()

	if distance > attack_range:
		is_attacking = false
		var direction := to_target.normalized()
		velocity.x = direction.x * move_speed
		velocity.z = direction.z * move_speed
		look_at(global_position + direction, Vector3.UP)
	else:
		velocity.x = 0.0
		velocity.z = 0.0
		if not is_attacking and attack_timer == 0.0:
			is_attacking = true
			attack_time = 0.0
			attack_timer = attack_interval
			if attack_sound != null:
				attack_sound.play()
		if is_attacking:
			attack_time += delta
			if attack_time >= attack_animation_duration:
				is_attacking = false
				attack_landed.emit()

	if is_on_floor():
		velocity.y = 0.0
	else:
		velocity.y -= gravity * delta
	move_and_slide()


func take_hit(damage: int) -> void:
	if is_defeated:
		return
	if hit_sound != null:
		hit_sound.play()
	health = maxi(0, health - damage)
	if health == 0:
		is_defeated = true
		defeated.emit()
		queue_free()
