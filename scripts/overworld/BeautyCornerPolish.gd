@tool
extends Node3D
## Editor + Runtime lookdev & Scheme D Occlusion Setup for BeautyCornerDemo.tscn.

@export var cobble_normal_scale: float = 0.44
@export var wall_normal_scale: float = 0.50
@export var roof_normal_scale: float = 0.58


func _ready() -> void:
	_sync_editor_dof_visibility()
	Hd2dOcclusionSetup.apply_to_scene(self, cobble_normal_scale, wall_normal_scale, roof_normal_scale)


func _sync_editor_dof_visibility() -> void:
	var dof_quad := get_node_or_null("OverworldCamera/DepthDofQuad") as MeshInstance3D
	if dof_quad != null:
		dof_quad.visible = not Engine.is_editor_hint()
	if Engine.is_editor_hint():
		RenderingServer.global_shader_parameter_set(&"hd2d_player_screen_depth", Vector4(0.5, 0.5, 0.0, 0.0))
