extends CharacterBody3D

signal attack_landed
signal defeated

@export var move_speed := 2.8
@export var max_health := 3
@export var attack_range := 1.45
@export var attack_interval := 1.0
@export var attack_animation_duration := 0.3
@export var gravity := 22.0
@export var wound_duration := 4.0
@export var wound_damage_bonus := 0.10

var health := 3.0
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
var body_visual: MeshInstance3D
var wound_time_left := 0.0
var base_body_color := Color("a84d79")


func _ready() -> void:
	health = max_health
	left_arm = get_node_or_null("LeftArmPivot") as Node3D
	right_arm = get_node_or_null("RightArmPivot") as Node3D
	left_leg = get_node_or_null("LeftLegPivot") as Node3D
	right_leg = get_node_or_null("RightLegPivot") as Node3D
	attack_sound = get_node_or_null("AttackSound") as AudioStreamPlayer3D
	hit_sound = get_node_or_null("HitSound") as AudioStreamPlayer3D
	body_visual = get_node_or_null("Body") as MeshInstance3D


func _process(delta: float) -> void:
	if wound_time_left > 0.0:
		wound_time_left = maxf(0.0, wound_time_left - delta)
		if body_visual != null:
			var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 90.0)
			var body_material := body_visual.material_override as StandardMaterial3D
			if body_material != null:
				body_material.albedo_color = base_body_color.lerp(Color("ff5a4f"), 0.25 + pulse * 0.25)
	else:
		_set_body_color(base_body_color)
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


func take_hit(damage: float, applies_wound: bool = false) -> float:
	if is_defeated:
		return 0.0
	if hit_sound != null:
		hit_sound.play()
	var damage_multiplier := 1.0 + wound_damage_bonus if wound_time_left > 0.0 else 1.0
	var actual_damage := minf(health, damage * damage_multiplier)
	health = maxf(0.0, health - actual_damage)
	if applies_wound:
		wound_time_left = wound_duration
	if health <= 0.0:
		is_defeated = true
		defeated.emit()
		queue_free()
	return actual_damage


func is_wounded() -> bool:
	return wound_time_left > 0.0


func _set_body_color(color: Color) -> void:
	if body_visual != null and body_visual.material_override is StandardMaterial3D:
		(body_visual.material_override as StandardMaterial3D).albedo_color = color
