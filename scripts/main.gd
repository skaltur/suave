extends Node3D

const PlayerScript = preload("res://scripts/player.gd")
const CollectibleScript = preload("res://scripts/collectible.gd")
const BeachFanScript = preload("res://scripts/beach_fan.gd")
const SandStepSound = preload("res://assets/audio/sand_step.wav")
const MeleeSwooshSound = preload("res://assets/audio/melee_swoosh.wav")
const ImpactSound = preload("res://assets/audio/impact.wav")
const PickupSound = preload("res://assets/audio/pickup_chime.wav")
const DropSound = preload("res://assets/audio/drop_clack.wav")

const PICKUP_COUNT := 3
const BEACH_FAN_HEALTH := 3
const CAMERA_ZOOM_STEP := 1.5
const CAMERA_ZOOM_MIN := 9.0
const CAMERA_ZOOM_MAX := 34.0
const CAMERA_DEFAULT_SIZE := 21.0
const CAMERA_OFFSET := Vector3(11.0, 15.0, 11.0)
const VIBECODE_DROPS_PER_HIT := 2.0 / 3.0
const STARTING_HEALTH := 10
const MELEE_RANGE := 2.35
const MELEE_COOLDOWN := 0.38

var collected_count := 0
var hit_drop_progress := 0.0
var player_health := STARTING_HEALTH
var beach_fan_health := BEACH_FAN_HEALTH
var collectible_serial := 0
var attack_cooldown := 0.0
var run_over := false
var is_paused := false
var counter_label: Label
var health_label: Label
var fan_health_label: Label
var message_label: Label
var player_health_bar: ProgressBar
var fan_health_bar: ProgressBar
var pause_overlay: Control
var gameplay_camera: Camera3D
var player: CharacterBody3D
var beach_fan: CharacterBody3D
var camera_focus := Vector3.ZERO


func _ready() -> void:
	# Keep this controller alive while the game world is paused.
	process_mode = Node.PROCESS_MODE_ALWAYS
	_install_input_actions()
	_build_environment()
	_build_beach()
	_build_player()
	_build_obstacle()
	_build_beach_fan()
	_build_collectibles()
	_build_hud()


func _process(delta: float) -> void:
	attack_cooldown = maxf(0.0, attack_cooldown - delta)
	_update_camera_focus(delta)
	_update_world_health_bars()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE and not run_over:
		_set_paused(not is_paused)
		get_viewport().set_input_as_handled()
		return

	if is_paused:
		return

	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_R and run_over:
		get_tree().reload_current_scene()
		return

	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom_camera(-CAMERA_ZOOM_STEP)
			get_viewport().set_input_as_handled()
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom_camera(CAMERA_ZOOM_STEP)
			get_viewport().set_input_as_handled()
		elif event.button_index == MOUSE_BUTTON_LEFT:
			_melee_attack()
			get_viewport().set_input_as_handled()


func _melee_attack() -> void:
	if run_over or attack_cooldown > 0.0 or not is_instance_valid(beach_fan):
		return
	attack_cooldown = MELEE_COOLDOWN
	player.look_at(beach_fan.global_position, Vector3.UP)
	player.call("play_melee_attack")
	if player.global_position.distance_to(beach_fan.global_position) > MELEE_RANGE:
		return
	beach_fan_health = maxi(0, beach_fan_health - 1)
	_update_fan_health()
	beach_fan.call("take_hit", 1)


func _on_fan_attack_landed() -> void:
	if run_over:
		return
	player.call("play_hurt")
	player_health = maxi(0, player_health - 1)
	var dropped_piece := false
	if collected_count > 0:
		hit_drop_progress += VIBECODE_DROPS_PER_HIT
		if hit_drop_progress >= 1.0:
			hit_drop_progress -= 1.0
			collected_count -= 1
			player.call("play_drop")
			var away_from_fan := player.global_position - beach_fan.global_position
			away_from_fan.y = 0.0
			if away_from_fan.length_squared() > 0.0:
				away_from_fan = away_from_fan.normalized() * 1.2
			_spawn_collectible(player.global_position + away_from_fan)
			dropped_piece = true
	if dropped_piece:
		message_label.text = "Ouch! You dropped a vibecode. Pick it back up!"
	elif collected_count > 0:
		message_label.text = "Ouch! You lost 1 HP, but kept your vibecodes."
	else:
		message_label.text = "Ouch! You lost 1 HP."
	_update_counter()
	_update_health()
	if player_health == 0:
		run_over = true
		player.set_physics_process(false)
		if is_instance_valid(beach_fan):
			beach_fan.set_physics_process(false)
		message_label.text = "You lost this run. Press R to try again."


func _on_fan_defeated() -> void:
	beach_fan_health = 0
	_update_fan_health()
	message_label.text = "The little fan is down. Keep cleaning the beach!"


func _zoom_camera(amount: float) -> void:
	if gameplay_camera == null:
		return
	gameplay_camera.size = clampf(gameplay_camera.size + amount, CAMERA_ZOOM_MIN, CAMERA_ZOOM_MAX)


func _update_camera_focus(delta: float) -> void:
	if gameplay_camera == null or not is_instance_valid(player):
		return
	var zoom_amount := clampf((CAMERA_DEFAULT_SIZE - gameplay_camera.size) / (CAMERA_DEFAULT_SIZE - CAMERA_ZOOM_MIN), 0.0, 1.0)
	var desired_focus := player.global_position * zoom_amount
	camera_focus = camera_focus.lerp(desired_focus, minf(delta * 7.0, 1.0))
	gameplay_camera.global_position = camera_focus + CAMERA_OFFSET
	gameplay_camera.look_at(camera_focus, Vector3.UP)


func _install_input_actions() -> void:
	_add_key_action("move_left", KEY_A)
	_add_key_action("move_left", KEY_LEFT)
	_add_key_action("move_right", KEY_D)
	_add_key_action("move_right", KEY_RIGHT)
	_add_key_action("move_forward", KEY_W)
	_add_key_action("move_forward", KEY_UP)
	_add_key_action("move_back", KEY_S)
	_add_key_action("move_back", KEY_DOWN)


func _add_key_action(action: StringName, key: Key) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	var event := InputEventKey.new()
	event.physical_keycode = key
	InputMap.action_add_event(action, event)


func _build_environment() -> void:
	var world := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("8fd3df")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("fff2d2")
	environment.ambient_light_energy = 0.8
	world.environment = environment
	add_child(world)

	var sunlight := DirectionalLight3D.new()
	sunlight.rotation_degrees = Vector3(-52.0, -28.0, 0.0)
	sunlight.light_color = Color("fff1d3")
	sunlight.light_energy = 1.2
	add_child(sunlight)

	gameplay_camera = Camera3D.new()
	gameplay_camera.name = "PrototypeCamera"
	gameplay_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	gameplay_camera.size = CAMERA_DEFAULT_SIZE
	gameplay_camera.position = CAMERA_OFFSET
	add_child(gameplay_camera)
	gameplay_camera.look_at(Vector3.ZERO, Vector3.UP)
	gameplay_camera.current = true


func _build_beach() -> void:
	var sand_material := _material(Color("e8c47e"))
	_add_box_body("Sand", Vector3(0.0, -0.25, 0.0), Vector3(26.0, 0.5, 26.0), sand_material)

	var water := MeshInstance3D.new()
	water.name = "Ocean"
	var water_mesh := BoxMesh.new()
	water_mesh.size = Vector3(26.0, 0.12, 4.5)
	water.mesh = water_mesh
	water.material_override = _material(Color("398fae"))
	water.position = Vector3(0.0, -0.04, -15.0)
	add_child(water)

	# A simple shoreline stripe helps read the beach edge from the high camera.
	var shore := MeshInstance3D.new()
	shore.name = "Shoreline"
	var shore_mesh := BoxMesh.new()
	shore_mesh.size = Vector3(26.0, 0.04, 0.35)
	shore.mesh = shore_mesh
	shore.material_override = _material(Color("f5dfaa"))
	shore.position = Vector3(0.0, 0.04, -12.7)
	add_child(shore)


func _build_player() -> void:
	player = CharacterBody3D.new()
	player.name = "Player"
	player.set_script(PlayerScript)
	player.position = Vector3(0.0, 0.0, 5.0)
	player.process_mode = Node.PROCESS_MODE_PAUSABLE

	var collision := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.42
	capsule.height = 1.5
	collision.shape = capsule
	collision.position.y = 0.75
	player.add_child(collision)

	var body := MeshInstance3D.new()
	var body_mesh := CapsuleMesh.new()
	body_mesh.radius = 0.42
	body_mesh.height = 1.15
	body.mesh = body_mesh
	body.material_override = _material(Color("3b718b"))
	body.position.y = 1.08
	player.add_child(body)

	var head := MeshInstance3D.new()
	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.3
	head_mesh.height = 0.6
	head.mesh = head_mesh
	head.material_override = _material(Color("f1c28c"))
	head.position = Vector3(0.0, 1.68, 0.0)
	player.add_child(head)

	var nose := MeshInstance3D.new()
	var nose_mesh := BoxMesh.new()
	nose_mesh.size = Vector3(0.18, 0.16, 0.3)
	nose.mesh = nose_mesh
	nose.material_override = _material(Color("f3df93"))
	nose.position = Vector3(0.0, 1.68, -0.28)
	player.add_child(nose)

	_add_capsule_limb(player, "LeftArmPivot", Vector3(-0.46, 1.35, 0.0), 0.13, 0.76, _material(Color("3b718b")))
	_add_capsule_limb(player, "RightArmPivot", Vector3(0.46, 1.35, 0.0), 0.13, 0.76, _material(Color("3b718b")))
	_add_capsule_limb(player, "LeftLegPivot", Vector3(-0.23, 0.72, 0.0), 0.15, 0.76, _material(Color("514638")))
	_add_capsule_limb(player, "RightLegPivot", Vector3(0.23, 0.72, 0.0), 0.15, 0.76, _material(Color("514638")))

	var footsteps := AudioStreamPlayer3D.new()
	footsteps.name = "FootstepSound"
	footsteps.stream = SandStepSound
	footsteps.volume_db = -2.0
	footsteps.unit_size = 24.0
	footsteps.max_distance = 80.0
	player.add_child(footsteps)

	var melee_sound := AudioStreamPlayer3D.new()
	melee_sound.name = "MeleeSound"
	melee_sound.stream = MeleeSwooshSound
	melee_sound.volume_db = -9.0
	melee_sound.unit_size = 24.0
	melee_sound.max_distance = 80.0
	player.add_child(melee_sound)

	var player_hit_sound := AudioStreamPlayer3D.new()
	player_hit_sound.name = "HitSound"
	player_hit_sound.stream = ImpactSound
	player_hit_sound.volume_db = -8.0
	player_hit_sound.unit_size = 24.0
	player_hit_sound.max_distance = 80.0
	player.add_child(player_hit_sound)

	var pickup_sound := AudioStreamPlayer3D.new()
	pickup_sound.name = "PickupSound"
	pickup_sound.stream = PickupSound
	pickup_sound.volume_db = -5.0
	pickup_sound.unit_size = 24.0
	pickup_sound.max_distance = 80.0
	player.add_child(pickup_sound)

	var drop_sound := AudioStreamPlayer3D.new()
	drop_sound.name = "DropSound"
	drop_sound.stream = DropSound
	drop_sound.volume_db = -3.0
	drop_sound.unit_size = 24.0
	drop_sound.max_distance = 80.0
	player.add_child(drop_sound)
	add_child(player)


func _build_obstacle() -> void:
	# A chunky beach cooler gives the player something solid to walk around.
	_add_box_body("BeachCooler", Vector3(2.6, 0.55, 2.0), Vector3(1.5, 1.1, 1.2), _material(Color("df7654")))


func _build_beach_fan() -> void:
	beach_fan = CharacterBody3D.new()
	beach_fan.name = "LittleStreamerFan"
	beach_fan.set_script(BeachFanScript)
	beach_fan.position = Vector3(0.0, 0.0, -7.0)
	beach_fan.process_mode = Node.PROCESS_MODE_PAUSABLE
	beach_fan.set("target", player)
	beach_fan.connect("attack_landed", Callable(self, "_on_fan_attack_landed"))
	beach_fan.connect("defeated", Callable(self, "_on_fan_defeated"))

	var collision := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.42
	capsule.height = 1.5
	collision.shape = capsule
	collision.position.y = 0.75
	beach_fan.add_child(collision)

	var body := MeshInstance3D.new()
	var body_mesh := CapsuleMesh.new()
	body_mesh.radius = 0.42
	body_mesh.height = 1.15
	body.mesh = body_mesh
	body.material_override = _material(Color("a84d79"))
	body.position.y = 1.08
	beach_fan.add_child(body)

	var head := MeshInstance3D.new()
	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.3
	head_mesh.height = 0.6
	head.mesh = head_mesh
	head.material_override = _material(Color("efbd86"))
	head.position = Vector3(0.0, 1.68, 0.0)
	beach_fan.add_child(head)

	var cap := MeshInstance3D.new()
	var cap_mesh := CylinderMesh.new()
	cap_mesh.top_radius = 0.32
	cap_mesh.bottom_radius = 0.4
	cap_mesh.height = 0.16
	cap.mesh = cap_mesh
	cap.material_override = _material(Color("533b76"))
	cap.position = Vector3(0.0, 1.99, 0.0)
	beach_fan.add_child(cap)

	_add_capsule_limb(beach_fan, "LeftArmPivot", Vector3(-0.46, 1.35, 0.0), 0.13, 0.76, _material(Color("a84d79")))
	_add_capsule_limb(beach_fan, "RightArmPivot", Vector3(0.46, 1.35, 0.0), 0.13, 0.76, _material(Color("a84d79")))
	_add_capsule_limb(beach_fan, "LeftLegPivot", Vector3(-0.23, 0.72, 0.0), 0.15, 0.76, _material(Color("392e45")))
	_add_capsule_limb(beach_fan, "RightLegPivot", Vector3(0.23, 0.72, 0.0), 0.15, 0.76, _material(Color("392e45")))

	var fan_attack_sound := AudioStreamPlayer3D.new()
	fan_attack_sound.name = "AttackSound"
	fan_attack_sound.stream = MeleeSwooshSound
	fan_attack_sound.volume_db = -11.0
	fan_attack_sound.unit_size = 24.0
	fan_attack_sound.max_distance = 80.0
	beach_fan.add_child(fan_attack_sound)

	var fan_hit_sound := AudioStreamPlayer3D.new()
	fan_hit_sound.name = "HitSound"
	fan_hit_sound.stream = ImpactSound
	fan_hit_sound.volume_db = -8.0
	fan_hit_sound.unit_size = 24.0
	fan_hit_sound.max_distance = 80.0
	beach_fan.add_child(fan_hit_sound)
	add_child(beach_fan)


func _add_capsule_limb(parent: Node3D, limb_name: String, pivot_position: Vector3, radius: float, height: float, material: Material) -> void:
	var pivot := Node3D.new()
	pivot.name = limb_name
	pivot.position = pivot_position
	parent.add_child(pivot)

	var mesh_instance := MeshInstance3D.new()
	var capsule_mesh := CapsuleMesh.new()
	capsule_mesh.radius = radius
	capsule_mesh.height = height
	mesh_instance.mesh = capsule_mesh
	mesh_instance.material_override = material
	mesh_instance.position.y = -height * 0.36
	pivot.add_child(mesh_instance)


func _build_collectibles() -> void:
	var locations: Array[Vector3] = [
		Vector3(-4.0, 0.0, 3.0),
		Vector3(4.5, 0.0, -1.0),
		Vector3(-3.0, 0.0, -6.0),
	]
	for index in range(locations.size()):
		_spawn_collectible(locations[index])


func _spawn_collectible(location: Vector3) -> void:
	collectible_serial += 1
	var pickup := Area3D.new()
	pickup.name = "VibecodePiece%d" % collectible_serial
	pickup.set_script(CollectibleScript)
	pickup.position = location + Vector3.UP * 0.48
	pickup.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(pickup)

	var collision := CollisionShape3D.new()
	var shape := SphereShape3D.new()
	shape.radius = 0.58
	collision.shape = shape
	pickup.add_child(collision)

	var fragment := MeshInstance3D.new()
	fragment.name = "Fragment"
	var fragment_mesh := BoxMesh.new()
	fragment_mesh.size = Vector3(0.56, 0.42, 0.56)
	fragment.mesh = fragment_mesh
	fragment.material_override = _material(Color("5b4db7"))
	fragment.rotation_degrees = Vector3(16.0, 28.0, 12.0)
	pickup.add_child(fragment)
	pickup.collected.connect(_on_piece_collected)


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)

	var panel := PanelContainer.new()
	panel.position = Vector2(22.0, 20.0)
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.96, 0.91, 0.78, 0.94)
	panel_style.border_color = Color("6c5037")
	panel_style.set_border_width_all(2)
	panel_style.set_corner_radius_all(8)
	panel.add_theme_stylebox_override("panel", panel_style)
	layer.add_child(panel)

	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 4)
	panel.add_child(stack)

	counter_label = Label.new()
	counter_label.add_theme_color_override("font_color", Color("30271e"))
	counter_label.add_theme_font_size_override("font_size", 22)
	stack.add_child(counter_label)

	health_label = Label.new()
	health_label.add_theme_color_override("font_color", Color("8d342d"))
	health_label.add_theme_font_size_override("font_size", 19)
	stack.add_child(health_label)

	fan_health_label = Label.new()
	fan_health_label.add_theme_color_override("font_color", Color("56345e"))
	fan_health_label.add_theme_font_size_override("font_size", 18)
	stack.add_child(fan_health_label)

	message_label = Label.new()
	message_label.text = "WASD: move   •   Left click: melee   •   Mouse wheel: zoom   •   Pick up fragments"
	message_label.add_theme_color_override("font_color", Color("403426"))
	message_label.add_theme_font_size_override("font_size", 15)
	stack.add_child(message_label)

	player_health_bar = _make_world_health_bar(Color("66c86f"))
	layer.add_child(player_health_bar)
	fan_health_bar = _make_world_health_bar(Color("e66a68"))
	layer.add_child(fan_health_bar)
	_build_pause_menu(layer)
	_update_counter()
	_update_health()
	_update_fan_health()


func _build_pause_menu(layer: CanvasLayer) -> void:
	pause_overlay = ColorRect.new()
	pause_overlay.name = "PauseMenu"
	pause_overlay.color = Color(0.025, 0.035, 0.06, 0.76)
	pause_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pause_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	pause_overlay.process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	layer.add_child(pause_overlay)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_PASS
	pause_overlay.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(350.0, 0.0)
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color("e9d8b4")
	panel_style.border_color = Color("493a2c")
	panel_style.set_border_width_all(2)
	panel_style.set_corner_radius_all(10)
	panel_style.content_margin_left = 28.0
	panel_style.content_margin_right = 28.0
	panel_style.content_margin_top = 24.0
	panel_style.content_margin_bottom = 24.0
	panel.add_theme_stylebox_override("panel", panel_style)
	center.add_child(panel)

	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 18)
	panel.add_child(stack)

	var title := Label.new()
	title.text = "Paused"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", Color("30271e"))
	title.add_theme_font_size_override("font_size", 30)
	stack.add_child(title)

	var resume_button := Button.new()
	resume_button.text = "Resume Game"
	resume_button.custom_minimum_size = Vector2(230.0, 46.0)
	resume_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	resume_button.pressed.connect(_resume_game)
	stack.add_child(resume_button)

	pause_overlay.visible = false


func _set_paused(should_pause: bool) -> void:
	is_paused = should_pause
	get_tree().paused = should_pause
	if pause_overlay != null:
		pause_overlay.visible = should_pause
	if should_pause:
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func _resume_game() -> void:
	_set_paused(false)


func _on_piece_collected() -> void:
	collected_count += 1
	player.call("play_pickup")
	_update_counter()
	if collected_count == PICKUP_COUNT:
		message_label.text = "Beach test complete! The boss encounter comes next."


func _update_counter() -> void:
	counter_label.text = "Vibecodes cleaned: %d / %d" % [collected_count, PICKUP_COUNT]


func _update_health() -> void:
	health_label.text = "Health: %d / %d" % [player_health, STARTING_HEALTH]


func _update_fan_health() -> void:
	if beach_fan_health == 0:
		fan_health_label.text = "Little fan: defeated"
	else:
		fan_health_label.text = "Little fan: %d / %d" % [beach_fan_health, BEACH_FAN_HEALTH]
	if fan_health_bar != null:
		fan_health_bar.value = beach_fan_health


func _make_world_health_bar(fill_color: Color) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(88.0, 11.0)
	bar.size = Vector2(88.0, 11.0)
	bar.min_value = 0.0
	bar.max_value = 100.0
	bar.show_percentage = false
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var background := StyleBoxFlat.new()
	background.bg_color = Color("352b2b")
	background.set_border_width_all(1)
	background.border_color = Color("fff2d2")
	background.set_corner_radius_all(3)
	bar.add_theme_stylebox_override("background", background)
	var fill := StyleBoxFlat.new()
	fill.bg_color = fill_color
	fill.set_corner_radius_all(2)
	bar.add_theme_stylebox_override("fill", fill)
	return bar


func _update_world_health_bars() -> void:
	if gameplay_camera == null or player_health_bar == null or fan_health_bar == null:
		return
	player_health_bar.value = float(player_health) / float(STARTING_HEALTH) * 100.0
	var player_bar_point := player.global_position + Vector3.UP * 2.2
	player_health_bar.visible = not gameplay_camera.is_position_behind(player_bar_point)
	player_health_bar.position = gameplay_camera.unproject_position(player_bar_point) - Vector2(44.0, 15.0)
	if is_instance_valid(beach_fan):
		fan_health_bar.value = float(beach_fan_health) / float(BEACH_FAN_HEALTH) * 100.0
		var fan_bar_point := beach_fan.global_position + Vector3.UP * 2.2
		fan_health_bar.visible = not gameplay_camera.is_position_behind(fan_bar_point)
		fan_health_bar.position = gameplay_camera.unproject_position(fan_bar_point) - Vector2(44.0, 15.0)
	else:
		fan_health_bar.visible = false


func _add_box_body(node_name: String, center: Vector3, size: Vector3, material: Material) -> void:
	var body := StaticBody3D.new()
	body.name = node_name
	body.position = center
	add_child(body)

	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	body.add_child(collision)

	var mesh_instance := MeshInstance3D.new()
	var box_mesh := BoxMesh.new()
	box_mesh.size = size
	mesh_instance.mesh = box_mesh
	mesh_instance.material_override = material
	body.add_child(mesh_instance)


func _material(color: Color) -> StandardMaterial3D:
	var result := StandardMaterial3D.new()
	result.albedo_color = color
	result.roughness = 1.0
	return result
