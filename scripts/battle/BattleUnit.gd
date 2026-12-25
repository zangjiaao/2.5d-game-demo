class_name BattleUnit
extends Node3D

var actor: BattleEngine.BattleActor
var home_position: Vector3 = Vector3.ZERO

var _anim_t: float = 0.0
var _vfx_playing: bool = false
var _vfx_t: float = 0.0
var _selected: bool = false

@onready var sprite: Sprite3D = $Sprite3D
@onready var vfx_sprite: Sprite3D = $VfxSprite
@onready var hp_label: Label3D = $HpLabel
@onready var target_arrow: Label3D = $TargetArrow

const VFX_TEXTURES := {
	SkillData.VfxType.SLASH: "res://assets/sprites/vfx/vfx_slash.png",
	SkillData.VfxType.EMBER: "res://assets/sprites/vfx/vfx_ember.png",
	SkillData.VfxType.HEAL: "res://assets/sprites/vfx/vfx_heal.png",
}


func setup(p_actor: BattleEngine.BattleActor, p_home: Vector3) -> void:
	actor = p_actor
	home_position = p_home
	position = p_home

	if sprite != null and actor.data != null:
		if actor.data.sprite_texture != null:
			sprite.texture = actor.data.sprite_texture
		sprite.hframes = maxi(1, actor.data.hframes)
		sprite.vframes = maxi(1, actor.data.vframes)
		sprite.flip_h = actor.data.flip_h_in_battle
		var row := clampi(actor.data.battle_row, 0, sprite.vframes - 1)
		sprite.frame = row * sprite.hframes
	if vfx_sprite != null:
		vfx_sprite.visible = false
	if target_arrow != null:
		target_arrow.visible = false
	refresh_status()


func _process(delta: float) -> void:
	if actor == null or not actor.is_alive():
		return
	if sprite != null and actor.data != null:
		var cols := maxi(1, sprite.hframes)
		var row := clampi(actor.data.battle_row, 0, maxi(1, sprite.vframes) - 1)
		# Gentle breathing idle: cycle 4 frames for slime, or subtle 2-frame bob for 8-frame walk sheets
		_anim_t += delta * (5.0 if cols <= 4 else 4.0)
		if cols <= 4:
			sprite.frame = row * cols + (int(floor(_anim_t)) % cols)
		else:
			var step_idx := 0 if (int(floor(_anim_t)) % 2 == 0) else 4
			sprite.frame = row * cols + step_idx
	if _vfx_playing and vfx_sprite != null:
		_vfx_t += delta * 14.0
		var f := int(floor(_vfx_t))
		if f >= vfx_sprite.hframes:
			_vfx_playing = false
			vfx_sprite.visible = false
		else:
			vfx_sprite.frame = f
	if target_arrow != null and _selected:
		target_arrow.position.y = 2.05 + sin(Time.get_ticks_msec() * 0.008) * 0.09


func refresh_status() -> void:
	if hp_label == null or actor == null:
		return
	if actor.is_player:
		hp_label.visible = false
		return
	hp_label.visible = actor.is_alive()
	var def_tag := " [防御]" if actor.is_defending else ""
	hp_label.text = "%s\nHP %d/%d%s" % [actor.display_name, actor.hp, actor.max_hp, def_tag]


func set_selected(sel: bool) -> void:
	_selected = sel and actor != null and actor.is_alive()
	if target_arrow != null:
		target_arrow.visible = _selected


func play_dash_to(target_pos: Vector3) -> void:
	var dir := (target_pos - home_position).normalized()
	var strike_pos := target_pos - dir * 1.15
	strike_pos.y = home_position.y
	var tw := create_tween()
	tw.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(self, "position", strike_pos, 0.16)
	await tw.finished


func play_return_home() -> void:
	var tw := create_tween()
	tw.set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(self, "position", home_position, 0.18)
	await tw.finished


func play_hit_flash(is_crit: bool = false) -> void:
	if sprite == null:
		return
	var knock_x := 0.25 if actor.is_player else -0.25
	var orig := position
	sprite.modulate = Color(2.5, 2.2, 1.8, 1.0) if is_crit else Color(2.2, 1.2, 1.2, 1.0)
	var tw := create_tween()
	tw.tween_property(self, "position", orig + Vector3(knock_x, 0.0, 0.0), 0.06)
	tw.tween_property(self, "position", orig, 0.10)
	tw.parallel().tween_property(sprite, "modulate", Color.WHITE, 0.16)
	await tw.finished


func play_vfx(vfx_type: SkillData.VfxType) -> void:
	if vfx_sprite == null:
		return
	var path: String = VFX_TEXTURES.get(vfx_type, VFX_TEXTURES[SkillData.VfxType.SLASH])
	if ResourceLoader.exists(path):
		vfx_sprite.texture = load(path)
	vfx_sprite.hframes = 4
	vfx_sprite.frame = 0
	vfx_sprite.visible = true
	_vfx_t = 0.0
	_vfx_playing = true


func play_defend_pulse() -> void:
	if sprite == null:
		return
	var tw := create_tween()
	tw.tween_property(sprite, "modulate", Color(0.75, 0.9, 1.4, 1.0), 0.12)
	tw.tween_property(sprite, "modulate", Color.WHITE, 0.18)
	await tw.finished


func play_death() -> void:
	set_selected(false)
	if hp_label != null:
		hp_label.visible = false
	if sprite == null:
		return
	var tw := create_tween()
	tw.tween_property(sprite, "modulate", Color(1.0, 0.3, 0.3, 0.0), 0.35)
	await tw.finished
	visible = false
