class_name CameraVistaZone
extends Area3D

@export var vista_offset: Vector3 = Vector3(0.0, 10.6, 15.6)
@export var vista_look_offset: Vector3 = Vector3(0.0, -2.2, -7.2)
@export var vista_fov: float = 46.0

var _camera: FollowCamera = null


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func bind_camera(cam: FollowCamera) -> void:
	_camera = cam


func _on_body_entered(body: Node3D) -> void:
	if body is PlayerController and _camera != null:
		_camera.enter_vista(vista_offset, vista_look_offset, vista_fov)


func _on_body_exited(body: Node3D) -> void:
	if body is PlayerController and _camera != null:
		_camera.exit_vista()
