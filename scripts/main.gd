extends Node3D

const MOVE_SPEED: float = 8.0
const JUMP_SPEED: float = 7.8
const LOOK_SENSITIVITY: float = 0.0032
const GRAVITY: float = 24.0
const SCAN_RANGE: float = 34.0
const JOYSTICK_RADIUS: float = 88.0

const TARGET_POSITIONS: Array[Vector3] = [
	Vector3(0.0, 1.9, -9.0),
	Vector3(-11.0, 2.0, -13.0),
	Vector3(11.0, 2.0, -13.0),
	Vector3(-17.0, 1.9, 2.0),
	Vector3(17.0, 1.9, 2.0),
	Vector3(-10.0, 2.0, 15.0),
	Vector3(10.0, 2.0, 15.0),
	Vector3(0.0, 2.0, 20.0)
]

var player: CharacterBody3D
var camera: Camera3D
var score_label: Label
var status_label: Label
var scan_button: Button
var jump_button: Button
var hud_layer: CanvasLayer

var target_bodies: Array[StaticBody3D] = []
var mobile_move: Vector2 = Vector2.ZERO
var move_touch_index: int = -1
var look_touch_index: int = -1
var move_touch_origin: Vector2 = Vector2.ZERO
var last_look_position: Vector2 = Vector2.ZERO
var jump_requested: bool = false
var scan_cooldown: float = 0.0
var fire_cooldown: float = 0.0
var blade_cooldown: float = 0.0
var skin_index: int = 0
var blade_button: Button
var skin_button: Button
var weapon_root: Node3D
var muzzle_flash: MeshInstance3D
var status_time: float = 0.0
var score: int = 0


func _ready() -> void:
	randomize()
	_build_world()
	_build_arena()
	_create_player()
	_build_weapon()
	_spawn_targets()
	_build_hud()
	if not OS.has_feature("android"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _build_world() -> void:
	var world := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.006, 0.012, 0.035, 1.0)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.24, 0.42, 0.62, 1.0)
	environment.ambient_light_energy = 0.72
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	world.environment = environment
	add_child(world)

	var key_light := DirectionalLight3D.new()
	key_light.name = "SoftArenaKeyLight"
	key_light.rotation_degrees = Vector3(-48.0, -28.0, 0.0)
	key_light.light_color = Color(0.68, 0.82, 1.0, 1.0)
	key_light.light_energy = 0.9
	key_light.shadow_enabled = true
	add_child(key_light)

	_add_omni_light(Vector3(0.0, 5.0, 0.0), Color(0.12, 0.72, 1.0), 1.7, 18.0)
	_add_omni_light(Vector3(-17.0, 4.5, -17.0), Color(0.12, 0.42, 1.0), 1.2, 13.0)
	_add_omni_light(Vector3(17.0, 4.5, -17.0), Color(0.1, 0.9, 0.9), 1.2, 13.0)
	_add_omni_light(Vector3(-17.0, 4.5, 17.0), Color(0.25, 0.34, 1.0), 1.0, 13.0)
	_add_omni_light(Vector3(17.0, 4.5, 17.0), Color(0.1, 0.78, 0.72), 1.0, 13.0)


func _add_omni_light(light_position: Vector3, tint: Color, energy: float, radius: float) -> void:
	var light := OmniLight3D.new()
	light.position = light_position
	light.light_color = tint
	light.light_energy = energy
	light.omni_range = radius
	light.shadow_enabled = false
	add_child(light)


func _make_material(
	albedo: Color,
	metallic: float = 0.0,
	roughness: float = 0.8,
	emission_color: Color = Color.BLACK,
	emission_energy: float = 0.0
) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = albedo
	material.metallic = metallic
	material.roughness = roughness
	if emission_energy > 0.0:
		material.emission_enabled = true
		material.emission = emission_color
		material.emission_energy_multiplier = emission_energy
	return material


func _add_box(
	parent: Node3D,
	box_name: String,
	box_position: Vector3,
	box_size: Vector3,
	material: Material,
	with_collision: bool = true
) -> MeshInstance3D:
	var visual := MeshInstance3D.new()
	visual.name = box_name
	var box_mesh := BoxMesh.new()
	box_mesh.size = box_size
	visual.mesh = box_mesh
	visual.material_override = material
	visual.position = box_position
	parent.add_child(visual)

	if with_collision:
		var body := StaticBody3D.new()
		body.name = box_name + "_Collision"
		body.position = box_position
		var collision := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = box_size
		collision.shape = shape
		body.add_child(collision)
		parent.add_child(body)

	return visual


func _build_arena() -> void:
	var floor_material := _make_material(Color(0.025, 0.045, 0.085), 0.38, 0.48)
	var wall_material := _make_material(Color(0.035, 0.065, 0.12), 0.48, 0.42)
	var trim_material := _make_material(Color(0.025, 0.3, 0.38), 0.25, 0.35, Color(0.02, 0.66, 0.9), 1.4)
	var grid_material := _make_material(Color(0.025, 0.15, 0.2), 0.1, 0.5, Color(0.02, 0.22, 0.32), 0.45)
	var dark_material := _make_material(Color(0.012, 0.022, 0.045), 0.62, 0.32)
	var violet_material := _make_material(Color(0.15, 0.06, 0.34), 0.32, 0.38, Color(0.16, 0.04, 0.7), 1.15)

	_add_box(self, "ArenaFloor", Vector3(0.0, -0.25, 0.0), Vector3(52.0, 0.5, 52.0), floor_material)

	for grid_index in range(-24, 25, 2):
		var line_position := float(grid_index)
		_add_box(self, "GridLineX_" + str(grid_index), Vector3(line_position, 0.012, 0.0), Vector3(0.025, 0.012, 49.0), grid_material, false)
		_add_box(self, "GridLineZ_" + str(grid_index), Vector3(0.0, 0.014, line_position), Vector3(49.0, 0.012, 0.025), grid_material, false)

	_add_box(self, "NorthWall", Vector3(0.0, 2.8, -25.5), Vector3(52.0, 5.6, 1.0), wall_material)
	_add_box(self, "SouthWall", Vector3(0.0, 2.8, 25.5), Vector3(52.0, 5.6, 1.0), wall_material)
	_add_box(self, "WestWall", Vector3(-25.5, 2.8, 0.0), Vector3(1.0, 5.6, 52.0), wall_material)
	_add_box(self, "EastWall", Vector3(25.5, 2.8, 0.0), Vector3(1.0, 5.6, 52.0), wall_material)

	_add_box(self, "NorthWallLight", Vector3(0.0, 5.3, -24.92), Vector3(47.0, 0.08, 0.08), trim_material, false)
	_add_box(self, "SouthWallLight", Vector3(0.0, 5.3, 24.92), Vector3(47.0, 0.08, 0.08), trim_material, false)
	_add_box(self, "WestWallLight", Vector3(-24.92, 5.3, 0.0), Vector3(0.08, 0.08, 47.0), trim_material, false)
	_add_box(self, "EastWallLight", Vector3(24.92, 5.3, 0.0), Vector3(0.08, 0.08, 47.0), trim_material, false)

	var pillar_positions: Array[Vector3] = [
		Vector3(-22.5, 3.2, -22.5),
		Vector3(22.5, 3.2, -22.5),
		Vector3(-22.5, 3.2, 22.5),
		Vector3(22.5, 3.2, 22.5)
	]
	for index in range(pillar_positions.size()):
		var pillar_position: Vector3 = pillar_positions[index]
		_add_box(self, "CornerPillar_" + str(index), pillar_position, Vector3(1.8, 6.4, 1.8), dark_material)
		_add_box(
			self,
			"CornerPillarStrip_" + str(index),
			pillar_position + Vector3(0.0, 0.0, -0.93),
			Vector3(0.16, 5.8, 0.08),
			trim_material,
			false
		)
		_add_box(
			self,
			"CornerPillarCap_" + str(index),
			pillar_position + Vector3(0.0, 3.28, 0.0),
			Vector3(2.15, 0.18, 2.15),
			violet_material,
			false
		)

	_add_box(self, "CentralDaisBase", Vector3(0.0, 0.12, 0.0), Vector3(8.8, 0.24, 8.8), dark_material, false)
	_add_box(self, "CentralDaisTop", Vector3(0.0, 0.255, 0.0), Vector3(7.9, 0.05, 7.9), trim_material, false)

	var center_ring := MeshInstance3D.new()
	center_ring.name = "CentralEnergyRing"
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 4.4
	ring_mesh.outer_radius = 4.56
	ring_mesh.rings = 64
	ring_mesh.ring_segments = 12
	center_ring.mesh = ring_mesh
	center_ring.material_override = trim_material
	center_ring.position = Vector3(0.0, 0.34, 0.0)
	center_ring.rotation.x = PI * 0.5
	add_child(center_ring)

	for panel_index in range(6):
		var angle := TAU * float(panel_index) / 6.0
		var panel_position := Vector3(cos(angle) * 18.5, 1.5, sin(angle) * 18.5)
		var panel_rotation := Vector3(0.0, -angle, 0.0)
		var panel := _add_box(
			self,
			"PerimeterPanel_" + str(panel_index),
			panel_position,
			Vector3(3.0, 3.0, 0.45),
			dark_material,
			false
		)
		panel.rotation = panel_rotation
		var panel_strip := _add_box(
			self,
			"PerimeterPanelGlow_" + str(panel_index),
			panel_position + Vector3(0.0, 1.42, 0.0),
			Vector3(2.5, 0.07, 0.52),
			violet_material if panel_index % 2 == 0 else trim_material,
			false
		)
		panel_strip.rotation = panel_rotation


func _create_player() -> void:
	player = CharacterBody3D.new()
	player.name = "FirstPersonPlayer"
	player.position = Vector3(0.0, 0.0, 18.0)
	add_child(player)

	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.42
	capsule.height = 1.85
	var collision := CollisionShape3D.new()
	collision.name = "PlayerCollider"
	collision.shape = capsule
	collision.position = Vector3(0.0, 0.94, 0.0)
	player.add_child(collision)

	camera = Camera3D.new()
	camera.name = "FirstPersonCamera"
	camera.position = Vector3(0.0, 1.58, 0.0)
	camera.current = true
	camera.fov = 82.0
	camera.near = 0.06
	camera.far = 115.0
	player.add_child(camera)


func _spawn_targets() -> void:
	var orb_material := _make_material(Color(0.12, 0.86, 1.0), 0.28, 0.22, Color(0.05, 0.82, 1.0), 2.1)
	var ring_material := _make_material(Color(0.2, 0.42, 0.95), 0.35, 0.28, Color(0.18, 0.34, 1.0), 1.8)
	var label_color := Color(0.58, 0.93, 1.0, 1.0)

	for index in range(TARGET_POSITIONS.size()):
		var target := StaticBody3D.new()
		target.name = "ScanNode_" + str(index + 1)
		target.add_to_group("scan_nodes")
		target.position = TARGET_POSITIONS[index]
		target.set_meta("base_y", TARGET_POSITIONS[index].y)
		target.set_meta("phase", float(index) * 0.91)
		target.set_meta("origin", TARGET_POSITIONS[index])
		target.set_meta("patrol_radius", 0.4 + float(index % 3) * 0.35)
		target.set_meta("health", 3)
		target.add_to_group("drones")

		var collision := CollisionShape3D.new()
		var sphere_shape := SphereShape3D.new()
		sphere_shape.radius = 0.92
		collision.shape = sphere_shape
		target.add_child(collision)

		var orb := MeshInstance3D.new()
		var sphere_mesh := SphereMesh.new()
		sphere_mesh.radius = 0.52
		sphere_mesh.height = 1.04
		sphere_mesh.radial_segments = 24
		sphere_mesh.rings = 12
		orb.mesh = sphere_mesh
		orb.material_override = orb_material
		target.add_child(orb)
		var eye := MeshInstance3D.new()
		var eye_mesh := SphereMesh.new()
		eye_mesh.radius = 0.2
		eye.mesh = eye_mesh
		eye.material_override = orb_material
		eye.position = Vector3(0.0, 0.0, -0.48)
		target.add_child(eye)
		for side in [-1.0, 1.0]:
			var wing := MeshInstance3D.new()
			var wing_mesh := BoxMesh.new()
			wing_mesh.size = Vector3(0.75, 0.12, 0.28)
			wing.mesh = wing_mesh
			wing.material_override = ring_material
			wing.position.x = side * 0.65
			target.add_child(wing)

		var halo := MeshInstance3D.new()
		var halo_mesh := TorusMesh.new()
		halo_mesh.inner_radius = 0.68
		halo_mesh.outer_radius = 0.76
		halo_mesh.rings = 36
		halo_mesh.ring_segments = 8
		halo.mesh = halo_mesh
		halo.material_override = ring_material
		halo.rotation.x = PI * 0.5
		target.add_child(halo)

		var label := Label3D.new()
		label.text = "PATROL DRONE  %02d" % (index + 1)
		label.position = Vector3(0.0, 1.18, 0.0)
		label.font_size = 36
		label.modulate = label_color
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.no_depth_test = true
		target.add_child(label)

		add_child(target)
		target_bodies.append(target)


func _build_hud() -> void:
	var viewport_size := get_viewport().get_visible_rect().size
	hud_layer = CanvasLayer.new()
	hud_layer.name = "HUDLayer"
	hud_layer.layer = 10
	add_child(hud_layer)

	score_label = _make_hud_label(
		"ScoreLabel",
		"SCORE  00000",
		Vector2(28.0, 24.0),
		Vector2(320.0, 46.0),
		26,
		Color(0.5, 0.94, 1.0)
	)
	status_label = _make_hud_label(
		"StatusLabel",
		"NEON RANGE  /  SCAN THE DATA NODES",
		Vector2(30.0, 74.0),
		Vector2(660.0, 40.0),
		17,
		Color(0.78, 0.88, 1.0)
	)

	var crosshair := _make_hud_label(
		"Reticle",
		"+",
		viewport_size * 0.5 - Vector2(16.0, 27.0),
		Vector2(32.0, 54.0),
		38,
		Color(0.45, 0.96, 1.0)
	)
	crosshair.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	crosshair.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	var hint := _make_hud_label(
		"ControlHint",
		"LEFT DRAG  /  MOVE     RIGHT DRAG  /  LOOK",
		Vector2(28.0, viewport_size.y - 48.0),
		Vector2(580.0, 28.0),
		15,
		Color(0.56, 0.7, 0.82)
	)

	var pad := Panel.new()
	pad.name = "MovePadVisual"
	pad.position = Vector2(28.0, viewport_size.y - 196.0)
	pad.size = Vector2(132.0, 132.0)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pad_style := StyleBoxFlat.new()
	pad_style.bg_color = Color(0.02, 0.12, 0.2, 0.34)
	pad_style.border_color = Color(0.18, 0.72, 0.92, 0.66)
	pad_style.set_border_width_all(2)
	pad_style.set_corner_radius_all(66)
	pad.add_theme_stylebox_override("panel", pad_style)
	hud_layer.add_child(pad)

	var pad_label := Label.new()
	pad_label.text = "MOVE"
	pad_label.position = Vector2(28.0, viewport_size.y - 151.0)
	pad_label.size = Vector2(132.0, 28.0)
	pad_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pad_label.add_theme_font_size_override("font_size", 17)
	pad_label.add_theme_color_override("font_color", Color(0.66, 0.91, 1.0))
	pad_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_layer.add_child(pad_label)

	var button_width := clampf(viewport_size.x * 0.115, 112.0, 148.0)
	var button_height := 82.0
	scan_button = _make_action_button(
		"FIRE",
		Vector2(viewport_size.x - button_width * 2.0 - 30.0, viewport_size.y - button_height - 22.0),
		Vector2(button_width, button_height),
		Color(0.02, 0.34, 0.48),
		Color(0.2, 0.9, 1.0)
	)
	scan_button.pressed.connect(_fire)
	jump_button = _make_action_button(
		"JUMP",
		Vector2(viewport_size.x - button_width - 18.0, viewport_size.y - button_height - 22.0),
		Vector2(button_width, button_height),
		Color(0.16, 0.16, 0.42),
		Color(0.6, 0.58, 1.0)
	)
	jump_button.pressed.connect(_request_jump)
	blade_button = _make_action_button("BLADE", Vector2(viewport_size.x - button_width * 2.0 - 30.0, viewport_size.y - button_height * 2.0 - 32.0), Vector2(button_width, 58.0), Color(0.18, 0.1, 0.38), Color(0.72, 0.38, 1.0))
	blade_button.pressed.connect(_melee)
	skin_button = _make_action_button("SKIN", Vector2(viewport_size.x - button_width - 18.0, 24.0), Vector2(button_width, 48.0), Color(0.12, 0.14, 0.28), Color(0.7, 0.6, 1.0))
	skin_button.pressed.connect(_cycle_skin)

	if not OS.has_feature("android"):
		hint.text = "WASD MOVE  /  MOUSE LOOK  /  SPACE JUMP  /  E SCAN"
		pad.visible = false
		pad_label.visible = false


func _make_hud_label(
	label_name: String,
	label_text: String,
	label_position: Vector2,
	label_size: Vector2,
	font_size: int,
	font_color: Color
) -> Label:
	var label := Label.new()
	label.name = label_name
	label.text = label_text
	label.position = label_position
	label.size = label_size
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", font_color)
	label.add_theme_color_override("font_outline_color", Color(0.0, 0.02, 0.08, 0.9))
	label.add_theme_constant_override("outline_size", 3)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_layer.add_child(label)
	return label


func _make_action_button(
	button_text: String,
	button_position: Vector2,
	button_size: Vector2,
	base_color: Color,
	border_color: Color
) -> Button:
	var button := Button.new()
	button.text = button_text
	button.position = button_position
	button.size = button_size
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 21)
	button.add_theme_color_override("font_color", Color(0.88, 0.97, 1.0))
	button.add_theme_color_override("font_pressed_color", Color.WHITE)

	var normal_style := StyleBoxFlat.new()
	normal_style.bg_color = base_color
	normal_style.border_color = border_color
	normal_style.set_border_width_all(2)
	normal_style.set_corner_radius_all(18)
	normal_style.content_margin_left = 12.0
	normal_style.content_margin_right = 12.0
	normal_style.content_margin_top = 8.0
	normal_style.content_margin_bottom = 8.0

	var pressed_style := normal_style.duplicate() as StyleBoxFlat
	pressed_style.bg_color = base_color.lightened(0.18)
	button.add_theme_stylebox_override("normal", normal_style)
	button.add_theme_stylebox_override("hover", pressed_style)
	button.add_theme_stylebox_override("pressed", pressed_style)
	hud_layer.add_child(button)
	return button


func _process(delta: float) -> void:
	if fire_cooldown > 0.0:
		fire_cooldown = maxf(0.0, fire_cooldown - delta)
	if blade_cooldown > 0.0:
		blade_cooldown = maxf(0.0, blade_cooldown - delta)
	if scan_cooldown > 0.0:
		scan_cooldown = maxf(0.0, scan_cooldown - delta)

	if status_time > 0.0:
		status_time -= delta
		if status_time <= 0.0 and status_label != null:
			status_label.text = "OBJECTIVE  /  SCAN THE FLOATING DATA NODES"

	var clock := float(Time.get_ticks_msec()) * 0.001
	for target in target_bodies:
		if is_instance_valid(target):
			var base_y := float(target.get_meta("base_y"))
			var phase := float(target.get_meta("phase"))
			var origin: Vector3 = target.get_meta("origin", target.position)
			var radius := 1.0 + float(target.get_meta("patrol_radius", 0.0))
			target.position = origin + Vector3(cos(clock * 0.7 + phase) * radius, sin(clock * 1.5 + phase) * 0.35, sin(clock * 0.7 + phase) * radius)
			target.rotate_y(delta * 0.72)


func _physics_process(delta: float) -> void:
	if player == null or camera == null:
		return

	var movement_axis := Vector2.ZERO
	if OS.has_feature("android"):
		movement_axis = mobile_move
	else:
		if Input.is_key_pressed(KEY_A):
			movement_axis.x -= 1.0
		if Input.is_key_pressed(KEY_D):
			movement_axis.x += 1.0
		if Input.is_key_pressed(KEY_W):
			movement_axis.y -= 1.0
		if Input.is_key_pressed(KEY_S):
			movement_axis.y += 1.0

	if movement_axis.length_squared() > 1.0:
		movement_axis = movement_axis.normalized()

	var forward := -camera.global_transform.basis.z
	forward.y = 0.0
	forward = forward.normalized()
	var right := camera.global_transform.basis.x
	right.y = 0.0
	right = right.normalized()
	var move_direction := right * movement_axis.x + forward * -movement_axis.y
	if move_direction.length_squared() > 1.0:
		move_direction = move_direction.normalized()

	player.velocity.x = move_direction.x * MOVE_SPEED
	player.velocity.z = move_direction.z * MOVE_SPEED

	if not player.is_on_floor():
		player.velocity.y -= GRAVITY * delta
	elif player.velocity.y < 0.0:
		player.velocity.y = 0.0

	if jump_requested:
		if player.is_on_floor():
			player.velocity.y = JUMP_SPEED
		jump_requested = false

	player.move_and_slide()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		var viewport_size := get_viewport().get_visible_rect().size
		if touch.pressed:
			if touch.position.x < viewport_size.x * 0.46 and touch.position.y > viewport_size.y * 0.25:
				move_touch_index = touch.index
				move_touch_origin = touch.position
				mobile_move = Vector2.ZERO
			elif touch.position.x >= viewport_size.x * 0.46:
				look_touch_index = touch.index
				last_look_position = touch.position
		else:
			if touch.index == move_touch_index:
				move_touch_index = -1
				mobile_move = Vector2.ZERO
			if touch.index == look_touch_index:
				look_touch_index = -1

	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.index == move_touch_index:
			var drag_delta := (drag.position - move_touch_origin) / JOYSTICK_RADIUS
			mobile_move = drag_delta.limit_length(1.0)
		elif drag.index == look_touch_index:
			var look_delta := drag.position - last_look_position
			_apply_look(look_delta)
			last_look_position = drag.position

	elif event is InputEventMouseMotion:
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			var mouse_motion := event as InputEventMouseMotion
			_apply_look(mouse_motion.relative)

	elif event is InputEventMouseButton:
		var mouse_button := event as InputEventMouseButton
		if mouse_button.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	elif event is InputEventKey:
		var key_event := event as InputEventKey
		if key_event.pressed and not key_event.echo:
			if key_event.keycode == KEY_ESCAPE and not OS.has_feature("android"):
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			elif key_event.keycode == KEY_SPACE:
				_request_jump()
			elif key_event.keycode == KEY_E:
				_scan()


func _apply_look(relative_motion: Vector2) -> void:
	if player == null or camera == null:
		return
	player.rotate_y(-relative_motion.x * LOOK_SENSITIVITY)
	camera.rotation.x = clampf(
		camera.rotation.x - relative_motion.y * LOOK_SENSITIVITY,
		deg_to_rad(-78.0),
		deg_to_rad(78.0)
	)


func _request_jump() -> void:
	jump_requested = true


func _scan() -> void:
	if scan_cooldown > 0.0 or camera == null or player == null:
		return
	scan_cooldown = 0.32

	var ray_start := camera.global_position
	var ray_end := ray_start + (-camera.global_transform.basis.z * SCAN_RANGE)
	var query := PhysicsRayQueryParameters3D.create(ray_start, ray_end)
	query.exclude = [player.get_rid()]
	query.collide_with_bodies = true
	query.collide_with_areas = false

	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		_set_status("NO NODE IN RETICLE  /  ADJUST YOUR AIM", 1.1)
		return

	var hit_node := hit.get("collider") as Node
	if hit_node != null and hit_node.is_in_group("scan_nodes"):
		var target := hit_node as StaticBody3D
		if target != null:
			_activate_target(target)
	else:
		_set_status("SURFACE DETECTED  /  FIND A DATA NODE", 1.1)


func _activate_target(target: StaticBody3D) -> void:
	score += 100
	if score_label != null:
		score_label.text = "SCORE  %05d" % score

	var next_position := TARGET_POSITIONS[randi_range(0, TARGET_POSITIONS.size() - 1)]
	target.position = next_position
	target.set_meta("base_y", next_position.y)
	target.set_meta("phase", randf_range(0.0, TAU))
	_set_status("NODE LINKED  /  +100 POINTS", 1.5)


func _set_status(message: String, duration: float) -> void:
	if status_label != null:
		status_label.text = message
	status_time = duration


func _build_weapon() -> void:
	weapon_root = Node3D.new()
	weapon_root.position = Vector3(0.28, -0.24, -0.55)
	camera.add_child(weapon_root)
	var body := _make_material(Color(0.04, 0.08, 0.16), 0.8, 0.25)
	var glow := _make_material(Color(0.1, 0.8, 1.0), 0.2, 0.2, Color(0.1, 0.8, 1.0), 3.0)
	_add_box(weapon_root, "EnergyCasterBody", Vector3.ZERO, Vector3(0.2, 0.16, 0.48), body, false)
	_add_box(weapon_root, "EnergyCasterGlow", Vector3(0.11, 0.0, 0.0), Vector3(0.025, 0.09, 0.28), glow, false)
	muzzle_flash = MeshInstance3D.new()
	var flash := SphereMesh.new()
	flash.radius = 0.12
	muzzle_flash.mesh = flash
	muzzle_flash.material_override = glow
	muzzle_flash.position = Vector3(0.0, 0.0, -0.4)
	muzzle_flash.visible = false
	weapon_root.add_child(muzzle_flash)

func _fire() -> void:
	if fire_cooldown > 0.0 or camera == null:
		return
	fire_cooldown = 0.2
	muzzle_flash.visible = true
	var tween := create_tween()
	tween.tween_interval(0.06)
	tween.tween_callback(func(): muzzle_flash.visible = false)
	var start := camera.global_position
	var finish := start + (-camera.global_transform.basis.z * SCAN_RANGE)
	var query := PhysicsRayQueryParameters3D.create(start, finish)
	query.exclude = [player.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		_set_status("ENERGY PULSE / NO CONTACT", 0.6)
		return
	var node := hit.get("collider") as Node
	if node != null and node.is_in_group("drones"):
		var hp := int(node.get_meta("health", 3)) - 1
		node.set_meta("health", hp)
		score += 25
		if hp <= 0:
			node.set_meta("health", 3)
			var origin: Vector3 = node.get_meta("origin")
			node.position = origin + Vector3(randf_range(-2.0, 2.0), 0.5, randf_range(-2.0, 2.0))
			score += 75
			_set_status("DRONE DISABLED / +100", 1.0)
		else:
			_set_status("DRONE HIT / %d LEFT" % hp, 0.7)
		if score_label != null:
			score_label.text = "SCORE  %05d" % score
	else:
		_set_status("ENERGY PULSE / SURFACE HIT", 0.6)

func _melee() -> void:
	if blade_cooldown > 0.0 or camera == null:
		return
	blade_cooldown = 0.5
	var start := camera.global_position
	var finish := start + (-camera.global_transform.basis.z * 4.0)
	var query := PhysicsRayQueryParameters3D.create(start, finish)
	query.exclude = [player.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		var node := hit.get("collider") as Node
		if node != null and node.is_in_group("drones"):
			var hp := int(node.get_meta("health", 3)) - 2
			node.set_meta("health", hp)
			if hp <= 0:
				node.set_meta("health", 3)
				var origin: Vector3 = node.get_meta("origin")
				node.position = origin + Vector3(1.0, 0.5, -1.0)
				score += 100
				score_label.text = "SCORE  %05d" % score
		_set_status("ENERGY BLADE SWING", 0.6)

func _cycle_skin() -> void:
	skin_index = (skin_index + 1) % 4
	var colors: Array[Color] = [Color(0.1, 0.8, 1.0), Color(0.72, 0.25, 1.0), Color(1.0, 0.35, 0.12), Color(0.2, 1.0, 0.48)]
	var tint: Color = colors[skin_index]
	if muzzle_flash != null:
		muzzle_flash.material_override = _make_material(tint, 0.2, 0.18, tint, 3.0)
	_set_status("ENERGY SKIN %d EQUIPPED" % (skin_index + 1), 0.9)
