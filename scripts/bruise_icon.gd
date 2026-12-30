extends Control


func _draw() -> void:
	var center := Vector2(size.x * 0.5, size.y * 0.5)
	draw_circle(center, 11.0, Color("302649"))
	draw_circle(center + Vector2(-3.0, -2.0), 6.0, Color("714b91"))
	draw_circle(center + Vector2(4.0, -3.0), 5.0, Color("a362a4"))
	draw_circle(center + Vector2(2.0, 4.0), 5.5, Color("854b88"))
	draw_circle(center + Vector2(-5.0, 4.0), 3.5, Color("c17b8b"))
	draw_arc(center, 11.0, 0.0, TAU, 24, Color("fff0b2"), 1.5)
