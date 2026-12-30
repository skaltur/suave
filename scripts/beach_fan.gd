extends CharacterBody3D

signal attack_landed
signal defeated

@export var move_speed := 2.8
@export var max_health := 3
@export var attack_range := 1.45
@export var attack_interval := 1.0
@export var gravity := 22.0

var health := 5
var target: CharacterBody3D
var attack_timer := 0.0
var is_defeated := false


func _ready() -> void:
	health = max_health


func _physics_process(delta: float) -> void:
	if is_defeated or not is_instance_valid(target):
		return

	attack_timer = maxf(0.0, attack_timer - delta)
	var to_target := target.global_position - global_position
	to_target.y = 0.0
	var distance := to_target.length()

	if distance > attack_range:
		var direction := to_target.normalized()
		velocity.x = direction.x * move_speed
		velocity.z = direction.z * move_speed
	else:
		velocity.x = 0.0
		velocity.z = 0.0
		if attack_timer == 0.0:
			attack_landed.emit()
			attack_timer = attack_interval

	if is_on_floor():
		velocity.y = 0.0
	else:
		velocity.y -= gravity * delta
	move_and_slide()


func take_hit(damage: int) -> void:
	if is_defeated:
		return
	health = maxi(0, health - damage)
	if health == 0:
		is_defeated = true
		defeated.emit()
		queue_free()
