@tool
extends Node3D
class_name BreakableVoronoiWall

## Wall width (X) and height (Y), in meters. Also controls the editor preview and shard boundaries.
@export var wall_size := Vector2(4.0, 3.5)
## Wall depth along local Z, in meters. The generated shards use the same thickness.
@export_range(0.05, 0.5, 0.01) var wall_thickness := 0.18
## Number of Voronoi fragments spawned when the wall breaks. Higher values create smaller shards.
@export_range(4, 100, 1) var shard_count := 28
## When enabled, pressing Space during gameplay breaks this wall.
@export var break_on_space := true
## When enabled, a physics body entering the wall's impact area breaks it.
@export var break_on_body_impact := true
## Initial impulse strength applied to the shards when the wall breaks. Set to 0 for no outward push.
@export_range(0.0, 15.0, 0.1) var break_impulse := 3.5
## Controls the repeatable Voronoi fracture pattern. A value of 0 chooses a new random pattern each run.
@export var random_seed := 0
## Surface material used by the intact wall and all spawned shards.
@export var wall_material: Material
## Adds a decorative 3D frame that stays intact when the wall breaks.
@export var frame_enabled := false
## Width of each frame rail around the wall, in meters.
@export_range(0.05, 0.5, 0.01) var frame_width := 0.22
## Depth of the frame rails along local Z, in meters.
@export_range(0.05, 0.5, 0.01) var frame_depth := 0.24
## Material used by the frame rails and decorative details.
@export var frame_material: Material

var _broken := false
var _rng := RandomNumberGenerator.new()
var _wall_material: Material
var _wall_body: StaticBody3D
var _impact_area: Area3D
var _frame_body: StaticBody3D
var _editor_preview: MeshInstance3D
var _editor_frame_preview: Node3D
var _preview_frame_enabled := false
var _preview_frame_width := -1.0
var _preview_frame_depth := -1.0
var _preview_frame_material: Material


func _ready() -> void:
	if Engine.is_editor_hint():
		_update_editor_preview()
		set_process(true)
		return

	set_process(false)
	if random_seed == 0:
		_rng.randomize()
	else:
		_rng.seed = random_seed

	_wall_material = wall_material
	_build_intact_wall()
	if frame_enabled:
		_build_runtime_frame()


func _process(_delta: float) -> void:
	if not Engine.is_editor_hint():
		return

	var refresh_preview := false
	var expected_size := Vector3(wall_size.x, wall_size.y, wall_thickness)
	var preview_box: BoxMesh
	if is_instance_valid(_editor_preview):
		preview_box = _editor_preview.mesh as BoxMesh
		refresh_preview = preview_box == null or preview_box.size != expected_size or _editor_preview.material_override != wall_material
	else:
		refresh_preview = true

	if is_instance_valid(_editor_frame_preview):
		refresh_preview = refresh_preview or _preview_frame_enabled != frame_enabled
		refresh_preview = refresh_preview or _preview_frame_width != frame_width
		refresh_preview = refresh_preview or _preview_frame_depth != frame_depth
		refresh_preview = refresh_preview or _preview_frame_material != frame_material
	else:
		refresh_preview = true

	if refresh_preview:
		_update_editor_preview()


func _update_editor_preview() -> void:
	var preview_node := get_node_or_null("EditorWallPreview")
	if preview_node is MeshInstance3D:
		_editor_preview = preview_node as MeshInstance3D
	else:
		_editor_preview = MeshInstance3D.new()
		_editor_preview.name = "EditorWallPreview"
		add_child(_editor_preview)

	var preview_box := BoxMesh.new()
	preview_box.size = Vector3(wall_size.x, wall_size.y, wall_thickness)
	_editor_preview.mesh = preview_box
	_editor_preview.material_override = wall_material

	var frame_preview_node := get_node_or_null("EditorFramePreview")
	if frame_preview_node is Node3D:
		frame_preview_node.free()
	_editor_frame_preview = Node3D.new()
	_editor_frame_preview.name = "EditorFramePreview"
	add_child(_editor_frame_preview)

	if frame_enabled:
		_add_frame_geometry(_editor_frame_preview, false)

	_preview_frame_enabled = frame_enabled
	_preview_frame_width = frame_width
	_preview_frame_depth = frame_depth
	_preview_frame_material = frame_material


func _unhandled_input(event: InputEvent) -> void:
	if Engine.is_editor_hint():
		return
	if break_on_space and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_SPACE:
		break_wall()


func break_wall() -> void:
	if Engine.is_editor_hint() or _broken:
		return
	_broken = true

	if is_instance_valid(_wall_body):
		_wall_body.queue_free()
	if is_instance_valid(_impact_area):
		_impact_area.queue_free()

	var sites: Array[Vector2] = []
	for i in range(shard_count):
		sites.append(Vector2(
			_rng.randf_range(-wall_size.x * 0.5, wall_size.x * 0.5),
			_rng.randf_range(-wall_size.y * 0.5, wall_size.y * 0.5)
		))

	for i in range(sites.size()):
		var polygon := _make_voronoi_cell(sites, i)
		if polygon.size() >= 3:
			_spawn_shard(polygon)


func _build_intact_wall() -> void:
	_wall_body = StaticBody3D.new()
	_wall_body.name = "IntactWall"
	add_child(_wall_body)

	var mesh_instance := MeshInstance3D.new()
	var box_mesh := BoxMesh.new()
	box_mesh.size = Vector3(wall_size.x, wall_size.y, wall_thickness)
	mesh_instance.mesh = box_mesh
	mesh_instance.material_override = _wall_material
	_wall_body.add_child(mesh_instance)

	var collision := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = box_mesh.size
	collision.shape = box_shape
	_wall_body.add_child(collision)

	if break_on_body_impact:
		_impact_area = Area3D.new()
		_impact_area.name = "BreakOnImpact"
		_impact_area.position.y = 0.06
		_impact_area.collision_layer = 0
		_impact_area.collision_mask = 1
		add_child(_impact_area)

		var area_collision := CollisionShape3D.new()
		var area_shape := BoxShape3D.new()
		area_shape.size = Vector3(wall_size.x + 0.1, wall_size.y + 0.1, wall_thickness + 0.5)
		area_collision.shape = area_shape
		_impact_area.add_child(area_collision)
		_impact_area.body_entered.connect(_on_impact_body_entered)


func _build_runtime_frame() -> void:
	_frame_body = StaticBody3D.new()
	_frame_body.name = "WallFrame"
	add_child(_frame_body)
	_add_frame_geometry(_frame_body, true)


func _add_frame_geometry(parent: Node3D, add_collision: bool) -> void:
	var half_frame_width := frame_width * 0.5
	var half_wall_width := wall_size.x * 0.5
	var half_wall_height := wall_size.y * 0.5
	var rail_z := wall_thickness * 0.5 + frame_depth * 0.5
	var side_size := Vector3(frame_width, wall_size.y + frame_width * 2.0, frame_depth)
	var top_size := Vector3(wall_size.x + frame_width * 2.0, frame_width, frame_depth)
	var side_x := half_wall_width + half_frame_width
	var top_y := half_wall_height + half_frame_width

	_add_frame_box(parent, side_size, Vector3(-side_x, 0.0, rail_z), add_collision)
	_add_frame_box(parent, side_size, Vector3(side_x, 0.0, rail_z), add_collision)
	_add_frame_box(parent, top_size, Vector3(0.0, -top_y, rail_z), add_collision)
	_add_frame_box(parent, top_size, Vector3(0.0, top_y, rail_z), add_collision)

	var trim_width := minf(frame_width * 0.12, 0.025)
	var trim_depth := minf(frame_depth * 0.15, 0.035)
	var trim_z := wall_thickness * 0.5 + frame_depth + trim_depth * 0.5
	var inner_x := half_wall_width + trim_width * 0.5
	var inner_y := half_wall_height + trim_width * 0.5
	var outer_x := half_wall_width + frame_width - trim_width * 0.5
	var outer_y := half_wall_height + frame_width - trim_width * 0.5
	var trim_front_size := Vector3(wall_size.x, trim_width, trim_depth)
	var trim_side_size := Vector3(trim_width, wall_size.y, trim_depth)
	var outer_front_size := Vector3(wall_size.x + frame_width * 2.0, trim_width, trim_depth)
	var outer_side_size := Vector3(trim_width, wall_size.y + frame_width * 2.0, trim_depth)

	for side in [-1.0, 1.0]:
		_add_frame_box(parent, trim_front_size, Vector3(0.0, side * inner_y, trim_z), false)
		_add_frame_box(parent, trim_side_size, Vector3(side * inner_x, 0.0, trim_z), false)
		_add_frame_box(parent, outer_front_size, Vector3(0.0, side * outer_y, trim_z), false)
		_add_frame_box(parent, outer_side_size, Vector3(side * outer_x, 0.0, trim_z), false)

	var ornament := SphereMesh.new()
	ornament.radius = frame_width * 0.18
	ornament.height = frame_width * 0.36
	for side_x_sign in [-1.0, 1.0]:
		for side_y_sign in [-1.0, 1.0]:
			var ornament_instance := MeshInstance3D.new()
			ornament_instance.mesh = ornament
			ornament_instance.material_override = frame_material
			ornament_instance.position = Vector3(
				side_x_sign * side_x,
				side_y_sign * top_y,
				wall_thickness * 0.5 + frame_depth + ornament.radius * 0.45
			)
			parent.add_child(ornament_instance)


func _add_frame_box(parent: Node3D, box_size: Vector3, box_position: Vector3, add_collision: bool) -> void:
	var mesh_instance := MeshInstance3D.new()
	var box_mesh := BoxMesh.new()
	box_mesh.size = box_size
	mesh_instance.mesh = box_mesh
	mesh_instance.material_override = frame_material
	mesh_instance.position = box_position
	parent.add_child(mesh_instance)

	if add_collision:
		var collision := CollisionShape3D.new()
		var box_shape := BoxShape3D.new()
		box_shape.size = box_size
		collision.shape = box_shape
		collision.position = box_position
		parent.add_child(collision)


func _on_impact_body_entered(body: Node3D) -> void:
	if body == _wall_body or body == _frame_body:
		return
	break_wall()


func _make_voronoi_cell(sites: Array[Vector2], site_index: int) -> Array[Vector2]:
	var half_width := wall_size.x * 0.5
	var half_height := wall_size.y * 0.5
	var polygon: Array[Vector2] = [
		Vector2(-half_width, -half_height),
		Vector2(half_width, -half_height),
		Vector2(half_width, half_height),
		Vector2(-half_width, half_height)
	]
	var site := sites[site_index]

	for other_index in range(sites.size()):
		if other_index == site_index:
			continue
		var other := sites[other_index]
		var normal := other - site
		var limit := (other.length_squared() - site.length_squared()) * 0.5
		polygon = _clip_polygon(polygon, normal, limit)
		if polygon.is_empty():
			break

	return polygon


func _clip_polygon(polygon: Array[Vector2], normal: Vector2, limit: float) -> Array[Vector2]:
	var clipped: Array[Vector2] = []
	if polygon.is_empty():
		return clipped

	for i in range(polygon.size()):
		var current := polygon[i]
		var next := polygon[(i + 1) % polygon.size()]
		var current_distance := normal.dot(current) - limit
		var next_distance := normal.dot(next) - limit
		var current_inside := current_distance <= 0.00001
		var next_inside := next_distance <= 0.00001

		if current_inside:
			clipped.append(current)
		if current_inside != next_inside:
			var t := current_distance / (current_distance - next_distance)
			clipped.append(current.lerp(next, t))

	return clipped


func _spawn_shard(polygon: Array[Vector2]) -> void:
	var center := Vector2.ZERO
	for point in polygon:
		center += point
	center /= polygon.size()

	var body := RigidBody3D.new()
	body.name = "WallShard"
	body.position = Vector3(center.x, center.y, 0.0)
	body.mass = maxf(0.1, _polygon_area(polygon) * wall_thickness * 2.0)
	add_child(body)

	var mesh_instance := MeshInstance3D.new()
	mesh_instance.mesh = _build_shard_mesh(polygon, center)
	mesh_instance.material_override = _wall_material
	body.add_child(mesh_instance)

	var points := PackedVector3Array()
	var half_depth := wall_thickness * 0.5
	for point in polygon:
		var local_point := point - center
		points.append(Vector3(local_point.x, local_point.y, -half_depth))
		points.append(Vector3(local_point.x, local_point.y, half_depth))

	var collision := CollisionShape3D.new()
	var convex_shape := ConvexPolygonShape3D.new()
	convex_shape.points = points
	collision.shape = convex_shape
	body.add_child(collision)

	var offset := Vector3(center.x / wall_size.x, center.y / wall_size.y, 0.0)
	var impulse_direction := Vector3(
		offset.x * 0.8 + _rng.randf_range(-0.35, 0.35),
		0.55 + absf(offset.y) * 0.4 + _rng.randf_range(0.0, 0.3),
		_rng.randf_range(-0.7, 0.7)
	).normalized()
	body.apply_central_impulse(global_transform.basis * impulse_direction * _rng.randf_range(break_impulse * 0.55, break_impulse))
	body.apply_torque_impulse(Vector3(
		_rng.randf_range(-0.8, 0.8),
		_rng.randf_range(-0.8, 0.8),
		_rng.randf_range(-0.8, 0.8)
	))


func _build_shard_mesh(polygon: Array[Vector2], center: Vector2) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(_wall_material)
	var half_depth := wall_thickness * 0.5
	var first := polygon[0] - center

	for i in range(1, polygon.size() - 1):
		var second := polygon[i] - center
		var third := polygon[i + 1] - center
		_add_triangle(surface, Vector3(first.x, first.y, half_depth), Vector3(second.x, second.y, half_depth), Vector3(third.x, third.y, half_depth))
		_add_triangle(surface, Vector3(first.x, first.y, -half_depth), Vector3(third.x, third.y, -half_depth), Vector3(second.x, second.y, -half_depth))

	for i in range(polygon.size()):
		var a := polygon[i] - center
		var b := polygon[(i + 1) % polygon.size()] - center
		var front_a := Vector3(a.x, a.y, half_depth)
		var front_b := Vector3(b.x, b.y, half_depth)
		var back_a := Vector3(a.x, a.y, -half_depth)
		var back_b := Vector3(b.x, b.y, -half_depth)
		_add_triangle(surface, front_a, back_a, back_b)
		_add_triangle(surface, front_a, back_b, front_b)

	surface.generate_normals()
	return surface.commit()


func _add_triangle(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	surface.add_vertex(a)
	surface.add_vertex(b)
	surface.add_vertex(c)


func _polygon_area(polygon: Array[Vector2]) -> float:
	var twice_area := 0.0
	for i in range(polygon.size()):
		var current := polygon[i]
		var next := polygon[(i + 1) % polygon.size()]
		twice_area += current.x * next.y - next.x * current.y
	return absf(twice_area) * 0.5
