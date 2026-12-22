@tool
extends Node3D

const MIRROR_SHADER := preload("res://mirror_surface.gdshader")
const FRAME_BORDER := 0.08
const FRAME_DEPTH := 0.12
const FRAME_OVERLAP := 0.01
const VIEWPORT_LONG_EDGE := 1024
const VIEWPORT_MIN_EDGE := 128

@export_node_path("Camera3D") var source_camera_path: NodePath
@export_range(0.1, 10.0, 0.05, "or_greater") var mirror_width: float = 0.9:
	set(value):
		mirror_width = maxf(value, 0.1)
		_geometry_dirty = true
		_update_geometry()
@export_range(0.1, 10.0, 0.05, "or_greater") var mirror_height: float = 1.8:
	set(value):
		mirror_height = maxf(value, 0.1)
		_geometry_dirty = true
		_update_geometry()

var _geometry_dirty := true
var _last_applied_width := -1.0
var _last_applied_height := -1.0

var source_camera: Camera3D
var reflection_viewport: SubViewport
var reflection_camera: Camera3D
var mirror_surface: MeshInstance3D


func _enter_tree() -> void:
	if Engine.is_editor_hint():
		set_process(true)


func _ready() -> void:
	_update_geometry()
	if Engine.is_editor_hint():
		return

	source_camera = get_node_or_null(source_camera_path) as Camera3D
	reflection_viewport = $ReflectionViewport
	reflection_camera = $ReflectionViewport/ReflectionCamera
	mirror_surface = $MirrorSurface

	if source_camera == null:
		push_error("Mirror source_camera_path must point to a Camera3D.")
		return

	var main_viewport := get_viewport()
	reflection_viewport.world_3d = main_viewport.world_3d
	reflection_camera.cull_mask = 1
	reflection_camera.fov = source_camera.fov
	reflection_camera.make_current()

	var mirror_material := ShaderMaterial.new()
	mirror_material.shader = MIRROR_SHADER
	mirror_material.set_shader_parameter("reflection_texture", reflection_viewport.get_texture())
	mirror_surface.material_override = mirror_material


func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		if _geometry_dirty or not is_equal_approx(mirror_width, _last_applied_width) or not is_equal_approx(mirror_height, _last_applied_height):
			_update_geometry()
		return
	if source_camera == null or reflection_camera == null:
		return

	var plane_basis := global_basis
	var plane_origin := global_position
	var source_position_local := plane_basis.inverse() * (source_camera.global_position - plane_origin)
	source_position_local.z = -source_position_local.z
	reflection_camera.global_position = plane_origin + plane_basis * source_position_local

	var source_target := source_camera.global_position - source_camera.global_basis.z * 10.0
	var target_local := plane_basis.inverse() * (source_target - plane_origin)
	target_local.z = -target_local.z
	var reflected_target := plane_origin + plane_basis * target_local
	var up_local := plane_basis.inverse() * source_camera.global_basis.y
	up_local.z = -up_local.z
	var reflected_up := (plane_basis * up_local).normalized()
	if reflection_camera.global_position.distance_squared_to(reflected_target) > 0.001:
		reflection_camera.look_at(reflected_target, reflected_up)


func _update_geometry() -> void:
	var surface_node := get_node_or_null("MirrorSurface") as MeshInstance3D
	var left_frame := get_node_or_null("MirrorFrameLeft") as MeshInstance3D
	var right_frame := get_node_or_null("MirrorFrameRight") as MeshInstance3D
	var top_frame := get_node_or_null("MirrorFrameTop") as MeshInstance3D
	var bottom_frame := get_node_or_null("MirrorFrameBottom") as MeshInstance3D
	var collision := get_node_or_null("MirrorBody/MirrorCollision") as CollisionShape3D
	var viewport := get_node_or_null("ReflectionViewport") as SubViewport
	if surface_node == null or left_frame == null or right_frame == null or top_frame == null or bottom_frame == null or collision == null or viewport == null:
		return

	var outer_width := mirror_width + FRAME_BORDER * 2.0 - FRAME_OVERLAP * 2.0
	var outer_height := mirror_height + FRAME_BORDER * 2.0
	var center_y := mirror_height * 0.5 + FRAME_BORDER

	var surface_mesh := surface_node.mesh as QuadMesh
	if surface_mesh != null:
		surface_mesh.size = Vector2(mirror_width, mirror_height)
	surface_node.position = Vector3(0.0, center_y, 0.0)
	surface_node.layers = 2

	var vertical_mesh := left_frame.mesh as BoxMesh
	if vertical_mesh != null:
		vertical_mesh.size = Vector3(FRAME_BORDER, outer_height, FRAME_DEPTH)
	left_frame.position = Vector3(-(mirror_width * 0.5 + FRAME_BORDER * 0.5 - FRAME_OVERLAP), center_y, 0.0)
	right_frame.position = Vector3(mirror_width * 0.5 + FRAME_BORDER * 0.5 - FRAME_OVERLAP, center_y, 0.0)

	var horizontal_mesh := top_frame.mesh as BoxMesh
	if horizontal_mesh != null:
		horizontal_mesh.size = Vector3(outer_width, FRAME_BORDER, FRAME_DEPTH)
	top_frame.position = Vector3(0.0, mirror_height + FRAME_BORDER * 1.5, 0.0)
	bottom_frame.position = Vector3(0.0, FRAME_BORDER * 0.5, 0.0)

	var collision_shape := collision.shape as BoxShape3D
	if collision_shape != null:
		collision_shape.size = Vector3(outer_width, outer_height, FRAME_DEPTH)
	collision.position = Vector3(0.0, center_y, 0.0)

	var aspect_ratio := mirror_width / mirror_height
	var viewport_width := VIEWPORT_LONG_EDGE
	var viewport_height := VIEWPORT_LONG_EDGE
	if aspect_ratio < 1.0:
		viewport_width = int(VIEWPORT_LONG_EDGE * aspect_ratio)
		if viewport_width < VIEWPORT_MIN_EDGE:
			viewport_width = VIEWPORT_MIN_EDGE
	else:
		viewport_height = int(VIEWPORT_LONG_EDGE / aspect_ratio)
		if viewport_height < VIEWPORT_MIN_EDGE:
			viewport_height = VIEWPORT_MIN_EDGE
	viewport.size = Vector2i(viewport_width, viewport_height)
	_last_applied_width = mirror_width
	_last_applied_height = mirror_height
	_geometry_dirty = false
