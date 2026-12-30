extends Area3D

signal hit_target(target: Node3D)

@export var direction := Vector3.FORWARD
@export var speed := 15.0
@export var max_distance := 8.0

var distance_travelled := 0.0


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	var movement := direction.normalized() * speed * delta
	global_position += movement
	distance_travelled += movement.length()
	if distance_travelled >= max_distance:
		queue_free()


func _on_body_entered(body: Node3D) -> void:
	if body.has_method("take_hit"):
		hit_target.emit(body)
	queue_free()
