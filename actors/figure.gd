extends Node3D
## Actor presentation. Local +Z is forward.

const CharacterVisual := preload("res://actors/character_visual.gd")
const MODELS := {
	"mara": preload("res://actors/art/mara.glb"),
	"ivo": preload("res://actors/art/ivo.glb"),
	"human": preload("res://actors/art/intruder.glb"),
	"shade": preload("res://actors/art/shade.glb"),
}

var _visual := CharacterVisual.new()


func build(kind: String) -> void:
	add_child(_visual)
	_visual.build(MODELS[kind], kind)


func animate(delta: float, pace: float, action: String, blend := 0.0, snap := false) -> void:
	_visual.animate(delta, pace, action, blend, snap)


func show_tool(value: bool) -> void:
	_visual.show_tool(value)


func recoil() -> void:
	_visual.recoil()
