extends CharacterBody3D

@export var move_speed: float = 5.0
@export var mouse_sensitivity: float = 0.002
@export var gravity: float = 20.0

@onready var camera_pivot: Node3D = $CameraPivot

var camera_pitch: float = 0.0


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		camera_pivot.rotation.y -= event.relative.x * mouse_sensitivity
		camera_pitch = clampf(camera_pitch - event.relative.y * mouse_sensitivity, deg_to_rad(-85.0), deg_to_rad(85.0))
		camera_pivot.rotation.x = camera_pitch
	elif event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.pressed and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _physics_process(delta: float) -> void:
	var previous_position := global_position
	var input_vector := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var camera_basis := camera_pivot.global_basis
	var move_direction := camera_basis.x * input_vector.x + camera_basis.z * input_vector.y
	move_direction.y = 0.0
	move_direction = move_direction.normalized()

	velocity.x = move_direction.x * move_speed
	velocity.z = move_direction.z * move_speed
	if not is_on_floor():
		velocity.y -= gravity * delta
	else:
		velocity.y = 0.0

	move_and_slide()

	var wrapped_position := global_position
	if absf(wrapped_position.x) > 50.0 and absf(previous_position.x) <= 50.0:
		wrapped_position.x *= -1.0
	if absf(wrapped_position.z) > 50.0 and absf(previous_position.z) <= 50.0:
		wrapped_position.z *= -1.0
	global_position = wrapped_position
