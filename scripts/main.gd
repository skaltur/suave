extends Node3D

const PlayerScript = preload("res://scripts/player.gd")
const CollectibleScript = preload("res://scripts/collectible.gd")
const BeachFanScript = preload("res://scripts/beach_fan.gd")
const RockProjectileScript = preload("res://scripts/rock_projectile.gd")
const BruiseIconScript = preload("res://scripts/bruise_icon.gd")
const SandStepSound = preload("res://assets/audio/sand_step.wav")
const MeleeSwooshSound = preload("res://assets/audio/melee_swoosh.wav")
const ImpactSound = preload("res://assets/audio/impact.wav")
const PickupSound = preload("res://assets/audio/pickup_chime.wav")
const DropSound = preload("res://assets/audio/drop_clack.wav")

const PICKUP_COUNT := 3
const BEACH_FAN_HEALTH := 3
const CAMERA_ZOOM_STEP := 1.5
const CAMERA_ZOOM_MIN := 8.0
const CAMERA_ZOOM_MAX := 34.0
const CAMERA_DEFAULT_SIZE := 18.0
const CAMERA_OFFSET := Vector3(11.0, 15.0, 11.0)
const VIBECODE_DROPS_PER_HIT := 2.0 / 3.0
const STARTING_HEALTH := 10
const MELEE_COOLDOWN := 0.38
const ROCK_CHARGE_TIME := 1.0
const ROCK_NORMAL_DAMAGE := 1.0
const ROCK_SPECIAL_DAMAGE := 2.0
const ROCK_RANGE := 8.0
const WEAPON_DATA := {
	"bare_hands": {"name": "Bare Hands", "slot": 1, "kind": "melee", "normal_damage": 1.0, "normal_cooldown": 0.42, "normal_range": 2.4, "special_damage": 2.0, "special_cooldown": 1.0, "special_range": 2.5},
	"flipflop": {"name": "Flipflop", "slot": 1, "kind": "melee", "normal_damage": 1.0, "normal_cooldown": 0.28, "normal_range": 1.9, "special_damage": 1.0, "special_cooldown": 0.65, "special_range": 1.9},
	"small_rock": {"name": "Small Rock", "slot": 2, "kind": "ranged", "normal_damage": ROCK_NORMAL_DAMAGE, "normal_cooldown": 0.32, "normal_range": ROCK_RANGE, "special_damage": ROCK_SPECIAL_DAMAGE, "special_cooldown": 1.5, "special_range": ROCK_RANGE},
}

var collected_count := 0
var hit_drop_progress := 0.0
var player_health := STARTING_HEALTH
var beach_fan_health: float = BEACH_FAN_HEALTH
var collectible_serial := 0
var attack_cooldown := 0.0
var primary_weapon_id := "bare_hands"
var secondary_weapon_id := ""
var selected_weapon_slot := 1
var inventory: Array[String] = []
var charging_rock_special := false
var rock_charge_left := 0.0
var run_over := false
var is_paused := false
var counter_label: Label
var health_label: Label
var fan_health_label: Label
var message_label: Label
var weapon_label: Label
var inventory_label: Label
var hud_layer: CanvasLayer
var held_flipflop: Node3D
var held_rock: Node3D
var popup_serial := 0
var wound_indicator: PanelContainer
var wound_timer_label: Label
var displayed_player_health := float(STARTING_HEALTH)
var displayed_fan_health := float(BEACH_FAN_HEALTH)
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
	_build_weapon_pickups()
	_build_hud()


func _process(delta: float) -> void:
	attack_cooldown = maxf(0.0, attack_cooldown - delta)
	if charging_rock_special and not is_paused:
		rock_charge_left -= delta
		if rock_charge_left <= 0.0:
			charging_rock_special = false
			_fire_rock(ROCK_SPECIAL_DAMAGE)
	_update_weapon_hud()
	_update_camera_focus(delta)
	_update_world_health_bars(delta)
	_update_wound_indicator()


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
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_1:
			_select_weapon_slot(1)
			get_viewport().set_input_as_handled()
			return
		if event.keycode == KEY_2:
			_select_weapon_slot(2)
			get_viewport().set_input_as_handled()
			return

	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom_camera(-CAMERA_ZOOM_STEP)
			get_viewport().set_input_as_handled()
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom_camera(CAMERA_ZOOM_STEP)
			get_viewport().set_input_as_handled()
		elif event.button_index == MOUSE_BUTTON_LEFT:
			_normal_attack()
			get_viewport().set_input_as_handled()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			_special_attack()
			get_viewport().set_input_as_handled()


func _normal_attack() -> void:
	_attack_with_selected_weapon(false)


func _special_attack() -> void:
	if selected_weapon_slot == 2 and secondary_weapon_id == "small_rock":
		if not charging_rock_special and attack_cooldown <= 0.0:
			charging_rock_special = true
			rock_charge_left = ROCK_CHARGE_TIME
			message_label.text = "Charging the aimed rock throw. It fires after 1 second."
		return
	_attack_with_selected_weapon(true)


func _attack_with_selected_weapon(special: bool) -> void:
	if run_over or attack_cooldown > 0.0 or charging_rock_special:
		return
	var weapon_id := primary_weapon_id if selected_weapon_slot == 1 else secondary_weapon_id
	if weapon_id.is_empty():
		message_label.text = "No weapon equipped in slot %d." % selected_weapon_slot
		return
	var weapon: Dictionary = WEAPON_DATA[weapon_id]
	if weapon["kind"] == "ranged":
		_fire_rock(float(weapon["special_damage"] if special else weapon["normal_damage"]))
		return
	var target_point := _get_mouse_aim_point()
	var facing_point := Vector3(target_point.x, player.global_position.y, target_point.z)
	if player.global_position.distance_squared_to(facing_point) > 0.01:
		player.look_at(facing_point, Vector3.UP)
	player.call("play_melee_attack")
	attack_cooldown = float(weapon["special_cooldown"] if special else weapon["normal_cooldown"])
	if not is_instance_valid(beach_fan):
		return
	var to_fan := beach_fan.global_position - player.global_position
	to_fan.y = 0.0
	var aim_direction := facing_point - player.global_position
	aim_direction.y = 0.0
	if to_fan.length() > float(weapon["special_range"] if special else weapon["normal_range"]):
		return
	if aim_direction.length_squared() == 0.0 or aim_direction.normalized().dot(to_fan.normalized()) < 0.72:
		return
	var applies_wound := special and weapon_id == "flipflop"
	var actual_damage := float(beach_fan.call("take_hit", float(weapon["special_damage"] if special else weapon["normal_damage"]), applies_wound))
	_sync_fan_health()
	_update_fan_health()
	if applies_wound and beach_fan_health > 0.0:
		message_label.text = "The fan is wounded: it takes 10% more damage for 4 seconds."
	_spawn_combat_number(beach_fan, actual_damage, false)


func _fire_rock(damage: float) -> void:
	if run_over or attack_cooldown > 0.0:
		return
	attack_cooldown = 0.32 if damage <= ROCK_NORMAL_DAMAGE else 1.5
	var aim_point := _get_mouse_aim_point()
	var shot_origin := player.global_position + Vector3.UP * 0.75
	var shot_target := Vector3(aim_point.x, shot_origin.y, aim_point.z)
	var direction := shot_target - shot_origin
	if direction.length_squared() < 0.01:
		return
	direction = direction.normalized()
	player.look_at(Vector3(shot_target.x, player.global_position.y, shot_target.z), Vector3.UP)
	player.call("play_melee_attack")
	var projectile := Area3D.new()
	projectile.name = "ThrownRock"
	projectile.set_script(RockProjectileScript)
	projectile.set("direction", direction)
	projectile.set("speed", 15.0)
	projectile.set("max_distance", ROCK_RANGE)
	projectile.collision_layer = 2
	projectile.collision_mask = 1
	projectile.global_position = shot_origin + direction * 0.75
	var collision := CollisionShape3D.new()
	var shape := SphereShape3D.new()
	shape.radius = 0.2
	collision.shape = shape
	projectile.add_child(collision)
	var rock_mesh := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.2
	sphere.height = 0.4
	rock_mesh.mesh = sphere
	rock_mesh.material_override = _material(Color("696967"))
	projectile.add_child(rock_mesh)
	projectile.hit_target.connect(_on_projectile_hit.bind(damage))
	add_child(projectile)
	message_label.text = "Charged rock thrown!" if damage > ROCK_NORMAL_DAMAGE else "Rock thrown!"


func _on_projectile_hit(target: Node3D, damage: float) -> void:
	if target == beach_fan and is_instance_valid(beach_fan):
		var actual_damage := float(beach_fan.call("take_hit", damage, false))
		_sync_fan_health()
		_update_fan_health()
		_spawn_combat_number(beach_fan, actual_damage, false)


func _sync_fan_health() -> void:
	if is_instance_valid(beach_fan):
		beach_fan_health = float(beach_fan.get("health"))
	else:
		beach_fan_health = 0.0


func _get_mouse_aim_point() -> Vector3:
	var mouse_position := get_viewport().get_mouse_position()
	var ray_origin := gameplay_camera.project_ray_origin(mouse_position)
	var ray_direction := gameplay_camera.project_ray_normal(mouse_position)
	var intersection: Variant = Plane(Vector3.UP, 0.0).intersects_ray(ray_origin, ray_direction)
	if intersection is Vector3:
		return intersection
	return player.global_position + Vector3.FORWARD * 5.0


func _select_weapon_slot(slot: int) -> void:
	selected_weapon_slot = slot
	_update_weapon_hud()


func _update_weapon_hud() -> void:
	if weapon_label == null or inventory_label == null:
		return
	var primary_name := str(WEAPON_DATA[primary_weapon_id]["name"])
	var secondary_name := "Empty" if secondary_weapon_id.is_empty() else str(WEAPON_DATA[secondary_weapon_id]["name"])
	var charge_text := "  |  Charging: %.1fs" % maxf(0.0, ROCK_CHARGE_TIME - rock_charge_left) if charging_rock_special else ""
	weapon_label.text = "[1] Primary: %s    [2] Secondary: %s%s" % [primary_name, secondary_name, charge_text]
	weapon_label.text += "  |  Selected: %s" % (primary_name if selected_weapon_slot == 1 else secondary_name)
	var inventory_names := PackedStringArray()
	for inventory_weapon_id in inventory:
		inventory_names.append(str(WEAPON_DATA[inventory_weapon_id]["name"]))
	var inventory_text := ", ".join(inventory_names) if not inventory_names.is_empty() else "empty"
	inventory_label.text = "Inventory: %s" % inventory_text
	_update_held_weapon_visual()


func _update_held_weapon_visual() -> void:
	if held_flipflop != null:
		held_flipflop.visible = selected_weapon_slot == 1 and primary_weapon_id == "flipflop"
	if held_rock != null:
		held_rock.visible = selected_weapon_slot == 2 and secondary_weapon_id == "small_rock"


func _spawn_combat_number(target: Node3D, amount: float, is_healing: bool) -> void:
	if hud_layer == null or not is_instance_valid(target):
		return
	var popup := Label.new()
	popup.name = "CombatNumber%d" % popup_serial
	popup_serial += 1
	var amount_text := str(int(round(amount))) if is_equal_approx(amount, round(amount)) else "%.1f" % amount
	popup.text = "+%s" % amount_text if is_healing else "-%s" % amount_text
	popup.add_theme_font_size_override("font_size", 26)
	popup.add_theme_color_override("font_color", Color("77ed8a") if is_healing else Color("fff0b2"))
	popup.add_theme_color_override("font_shadow_color", Color("352b2b"))
	popup.add_theme_constant_override("shadow_offset_x", 2)
	popup.add_theme_constant_override("shadow_offset_y", 2)
	popup.mouse_filter = Control.MOUSE_FILTER_IGNORE
	popup.z_index = 20
	hud_layer.add_child(popup)
	var stack_offset := Vector2(float((popup_serial % 3) - 1) * 16.0, -float(popup_serial % 2) * 10.0)
	popup.position = gameplay_camera.unproject_position(target.global_position + Vector3.UP * 3.0) + stack_offset
	var tween := popup.create_tween()
	tween.set_parallel(true)
	tween.tween_property(popup, "position", popup.position + Vector2(0.0, -42.0), 0.85).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(popup, "modulate:a", 0.0, 0.85).set_delay(0.12)
	tween.tween_property(popup, "scale", Vector2(1.18, 1.18), 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_callback(Callable(popup, "queue_free")).set_delay(0.86)


func _on_weapon_pickup_body_entered(body: Node3D, weapon_id: String, pickup: Area3D) -> void:
	if body != player:
		return
	var weapon: Dictionary = WEAPON_DATA[weapon_id]
	var slot := int(weapon["slot"])
	if slot == 1 and primary_weapon_id == "bare_hands":
		primary_weapon_id = weapon_id
		selected_weapon_slot = 1
		message_label.text = "%s equipped as your primary weapon." % weapon["name"]
	elif slot == 2 and secondary_weapon_id.is_empty():
		secondary_weapon_id = weapon_id
		selected_weapon_slot = 2
		message_label.text = "%s equipped as your secondary weapon." % weapon["name"]
	else:
		inventory.append(weapon_id)
		message_label.text = "%s stored in your inventory." % weapon["name"]
	pickup.queue_free()
	player.call("play_pickup")
	_update_weapon_hud()


func _spawn_weapon_pickup(weapon_id: String, location: Vector3) -> void:
	var pickup := Area3D.new()
	pickup.name = "%sPickup" % weapon_id
	pickup.position = location + Vector3.UP * 0.38
	pickup.collision_layer = 0
	pickup.collision_mask = 1
	var collision := CollisionShape3D.new()
	var shape := SphereShape3D.new()
	shape.radius = 0.7
	collision.shape = shape
	pickup.add_child(collision)
	if weapon_id == "flipflop":
		var sole := MeshInstance3D.new()
		var sole_mesh := BoxMesh.new()
		sole_mesh.size = Vector3(0.36, 0.08, 0.72)
		sole.mesh = sole_mesh
		sole.material_override = _material(Color("e5a65f"))
		pickup.add_child(sole)
		var strap := MeshInstance3D.new()
		var strap_mesh := BoxMesh.new()
		strap_mesh.size = Vector3(0.3, 0.07, 0.08)
		strap.mesh = strap_mesh
		strap.position = Vector3(0.0, 0.08, -0.13)
		strap.material_override = _material(Color("513d37"))
		pickup.add_child(strap)
	else:
		var rock := MeshInstance3D.new()
		var rock_mesh := SphereMesh.new()
		rock_mesh.radius = 0.3
		rock_mesh.height = 0.55
		rock.mesh = rock_mesh
		rock.material_override = _material(Color("696967"))
		pickup.add_child(rock)
	pickup.body_entered.connect(_on_weapon_pickup_body_entered.bind(weapon_id, pickup))
	add_child(pickup)


func _on_fan_attack_landed() -> void:
	if run_over:
		return
	player.call("play_hurt")
	player_health = maxi(0, player_health - 1)
	_spawn_combat_number(player, 1.0, false)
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
	_build_held_weapon_models()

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


func _build_held_weapon_models() -> void:
	var right_arm := player.get_node("RightArmPivot") as Node3D
	held_flipflop = Node3D.new()
	held_flipflop.name = "HeldFlipflop"
	held_flipflop.position = Vector3(0.0, -0.62, -0.04)
	held_flipflop.visible = false
	right_arm.add_child(held_flipflop)
	var sole := MeshInstance3D.new()
	var sole_mesh := BoxMesh.new()
	sole_mesh.size = Vector3(0.18, 0.06, 0.5)
	sole.mesh = sole_mesh
	sole.rotation_degrees.x = 90.0
	sole.material_override = _material(Color("e5a65f"))
	held_flipflop.add_child(sole)
	var strap := MeshInstance3D.new()
	var strap_mesh := BoxMesh.new()
	strap_mesh.size = Vector3(0.22, 0.08, 0.07)
	strap.mesh = strap_mesh
	strap.position.y = 0.08
	strap.material_override = _material(Color("513d37"))
	held_flipflop.add_child(strap)

	held_rock = Node3D.new()
	held_rock.name = "HeldSmallRock"
	held_rock.position = Vector3(0.0, -0.62, -0.04)
	held_rock.visible = false
	right_arm.add_child(held_rock)
	var rock_mesh := MeshInstance3D.new()
	var rock_sphere := SphereMesh.new()
	rock_sphere.radius = 0.18
	rock_sphere.height = 0.34
	rock_mesh.mesh = rock_sphere
	rock_mesh.material_override = _material(Color("696967"))
	held_rock.add_child(rock_mesh)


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
	body.name = "Body"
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


func _build_weapon_pickups() -> void:
	_spawn_weapon_pickup("flipflop", Vector3(-5.0, 0.0, 5.5))
	_spawn_weapon_pickup("small_rock", Vector3(5.0, 0.0, 4.0))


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
	hud_layer = CanvasLayer.new()
	add_child(hud_layer)

	var panel := PanelContainer.new()
	panel.position = Vector2(22.0, 20.0)
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.96, 0.91, 0.78, 0.94)
	panel_style.border_color = Color("6c5037")
	panel_style.set_border_width_all(2)
	panel_style.set_corner_radius_all(8)
	panel.add_theme_stylebox_override("panel", panel_style)
	hud_layer.add_child(panel)

	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 4)
	panel.add_child(stack)

	counter_label = Label.new()
	counter_label.add_theme_color_override("font_color", Color("30271e"))
	counter_label.add_theme_font_size_override("font_size", 26)
	stack.add_child(counter_label)

	health_label = Label.new()
	health_label.add_theme_color_override("font_color", Color("8d342d"))
	health_label.add_theme_font_size_override("font_size", 23)
	stack.add_child(health_label)

	fan_health_label = Label.new()
	fan_health_label.add_theme_color_override("font_color", Color("56345e"))
	fan_health_label.add_theme_font_size_override("font_size", 22)
	stack.add_child(fan_health_label)

	weapon_label = Label.new()
	weapon_label.add_theme_color_override("font_color", Color("30271e"))
	weapon_label.add_theme_font_size_override("font_size", 20)
	stack.add_child(weapon_label)

	inventory_label = Label.new()
	inventory_label.add_theme_color_override("font_color", Color("403426"))
	inventory_label.add_theme_font_size_override("font_size", 18)
	stack.add_child(inventory_label)

	message_label = Label.new()
	message_label.text = "WASD: move   •   1/2: weapon   •   Left click: normal   •   Right click: special"
	message_label.add_theme_color_override("font_color", Color("403426"))
	message_label.add_theme_font_size_override("font_size", 18)
	stack.add_child(message_label)

	player_health_bar = _make_world_health_bar(Color("66c86f"))
	hud_layer.add_child(player_health_bar)
	fan_health_bar = _make_world_health_bar(Color("e66a68"))
	hud_layer.add_child(fan_health_bar)
	_build_wound_indicator()
	_build_pause_menu(hud_layer)
	_update_counter()
	_update_health()
	_update_fan_health()
	_update_weapon_hud()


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
	if beach_fan_health <= 0.0:
		fan_health_label.text = "Little fan: defeated"
	else:
		fan_health_label.text = "Little fan: %d / %d" % [int(ceil(beach_fan_health)), BEACH_FAN_HEALTH]


func _make_world_health_bar(fill_color: Color) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(120.0, 20.0)
	bar.size = Vector2(120.0, 20.0)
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
	var value_label := Label.new()
	value_label.name = "ValueLabel"
	value_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	value_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	value_label.add_theme_font_size_override("font_size", 12)
	value_label.add_theme_color_override("font_color", Color("fffdf4"))
	value_label.add_theme_color_override("font_shadow_color", Color("1e1a18"))
	value_label.add_theme_constant_override("shadow_offset_x", 1)
	value_label.add_theme_constant_override("shadow_offset_y", 1)
	value_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(value_label)
	return bar


func _build_wound_indicator() -> void:
	wound_indicator = PanelContainer.new()
	wound_indicator.name = "WoundIndicator"
	wound_indicator.custom_minimum_size = Vector2(72.0, 30.0)
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.12, 0.09, 0.17, 0.94)
	panel_style.border_color = Color("b477b8")
	panel_style.set_border_width_all(1)
	panel_style.set_corner_radius_all(8)
	panel_style.content_margin_left = 4.0
	panel_style.content_margin_right = 4.0
	panel_style.content_margin_top = 2.0
	panel_style.content_margin_bottom = 2.0
	wound_indicator.add_theme_stylebox_override("panel", panel_style)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 3)
	wound_indicator.add_child(row)
	var icon := Control.new()
	icon.name = "BruiseIcon"
	icon.custom_minimum_size = Vector2(25.0, 25.0)
	icon.size = Vector2(25.0, 25.0)
	icon.set_script(BruiseIconScript)
	row.add_child(icon)
	wound_timer_label = Label.new()
	wound_timer_label.add_theme_font_size_override("font_size", 14)
	wound_timer_label.add_theme_color_override("font_color", Color("fff4dc"))
	wound_timer_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	wound_timer_label.text = "4.0s"
	row.add_child(wound_timer_label)
	hud_layer.add_child(wound_indicator)
	wound_indicator.visible = false


func _update_world_health_bars(delta: float) -> void:
	if gameplay_camera == null or player_health_bar == null or fan_health_bar == null:
		return
	displayed_player_health = move_toward(displayed_player_health, float(player_health), delta * 18.0)
	player_health_bar.value = displayed_player_health / float(STARTING_HEALTH) * 100.0
	var player_value_label := player_health_bar.get_node("ValueLabel") as Label
	player_value_label.text = "%d / %d" % [player_health, STARTING_HEALTH]
	var player_bar_point := player.global_position + Vector3.UP * 2.2
	player_health_bar.visible = not gameplay_camera.is_position_behind(player_bar_point)
	player_health_bar.position = gameplay_camera.unproject_position(player_bar_point) - Vector2(60.0, 24.0)
	if is_instance_valid(beach_fan):
		displayed_fan_health = move_toward(displayed_fan_health, beach_fan_health, delta * 8.0)
		fan_health_bar.value = displayed_fan_health / float(BEACH_FAN_HEALTH) * 100.0
		var fan_value_label := fan_health_bar.get_node("ValueLabel") as Label
		fan_value_label.text = "%s / %d" % [_format_health_value(beach_fan_health), BEACH_FAN_HEALTH]
		var fan_bar_point := beach_fan.global_position + Vector3.UP * 2.2
		fan_health_bar.visible = not gameplay_camera.is_position_behind(fan_bar_point)
		fan_health_bar.position = gameplay_camera.unproject_position(fan_bar_point) - Vector2(60.0, 24.0)
	else:
		fan_health_bar.visible = false
		wound_indicator.visible = false


func _update_wound_indicator() -> void:
	if wound_indicator == null or not is_instance_valid(beach_fan):
		return
	var is_wounded := bool(beach_fan.call("is_wounded"))
	wound_indicator.visible = is_wounded and fan_health_bar.visible
	if is_wounded:
		wound_timer_label.text = "%.1fs" % float(beach_fan.get("wound_time_left"))
		wound_indicator.position = fan_health_bar.position + Vector2(24.0, -34.0)


func _format_health_value(value: float) -> String:
	if is_equal_approx(value, round(value)):
		return str(int(round(value)))
	return "%.1f" % value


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
