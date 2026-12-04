extends Node3D
## Headlights sweep the stair mouth; below the hatch their presence is only heard.

var beam := SpotLight3D.new()
var elapsed := 0.0
var called := false

func _ready() -> void:
	name = "StreetPatrol"
	add_child(beam)
	beam.position = Vector3(-2.6,5.15,29.2)
	beam.light_color = Color("#ecf0cd")
	beam.light_energy = 6.0
	beam.spot_angle = 19
	beam.spot_range = 20
	beam.spot_attenuation = 0.6
	beam.shadow_enabled = false
	Run.restored.connect(_reset)
	_reset()

func _reset() -> void:
	elapsed = 0.0
	called = false
	beam.hide()

func _process(delta: float) -> void:
	beam.visible = Run.mode == "play" and Run.chapter == 1 and Run.target() == "hatch"
	if not beam.visible: return
	elapsed += delta
	var sweep := sin(elapsed * 0.57)
	beam.look_at(Vector3(sweep * 4.7,1.45,19.8 + 1.7 * cos(elapsed * 0.33)))
	beam.light_energy = 4.7 + 1.7 * sweep
	if elapsed > 3.8 and not called:
		called = true
		Run.sfx("threat",Vector3(3,4.2,29))
		Run.say("Above the stairs", "Running feet. A beam rolls over the rail and starts back.")
