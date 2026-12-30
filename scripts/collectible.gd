extends Area3D

signal collected

var bob_time := 0.0
var starting_height := 0.0


func _ready() -> void:
	starting_height = position.y
	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	bob_time += delta
	position.y = starting_height + sin(bob_time * 2.4) * 0.08
	rotation.y += delta * 0.75


func _on_body_entered(body: Node3D) -> void:
	if body is CharacterBody3D and body.name == "Player":
		collected.emit()
		queue_free()
