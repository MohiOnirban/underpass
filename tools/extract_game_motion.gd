extends SceneTree
## Run in the temporary import project created by prepare_game_motion.sh.

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 3:
		push_error("Expected an imported model, a capture manifest, and an output .res")
		quit(2)
		return
	var model := load(args[0]) as PackedScene
	if model == null:
		quit(1)
		return
	var instance := model.instantiate()
	var player := instance.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var captures := AnimationLibrary.new()
	var source := FileAccess.open(args[1], FileAccess.READ)
	if player == null or source == null:
		push_error("Could not read animation player or clip list")
		instance.free()
		quit(1)
		return
	var manifest = JSON.parse_string(source.get_as_text())
	if not manifest is Dictionary:
		push_error("Invalid performance manifest")
		instance.free()
		quit(1)
		return
	for key: String in manifest:
		var name := StringName(key)
		if not player.has_animation(name):
			push_error("Retargeted donor is missing " + str(name))
			instance.free()
			quit(1)
			return
		var anim := player.get_animation(name)
		if anim.length <= 0.0 or anim.get_track_count() == 0:
			push_error("Empty clip " + str(name))
			instance.free()
			quit(1)
			return
		# Create independent subresources so the packed library never points to the
		# temporary GLB. The imported track paths still resolve on the original rig.
		var embedded := anim.duplicate(true) as Animation
		embedded.resource_path = ""
		embedded.resource_local_to_scene = false
		for field: String in manifest[key]:
			embedded.set_meta(field, manifest[key][field])
		embedded.set_meta(&"captured_performance", true)
		captures.add_animation(name, embedded)
	var count := captures.get_animation_list().size()
	var err := ERR_INVALID_DATA if count == 0 else ResourceSaver.save(captures, args[2], ResourceSaver.FLAG_COMPRESS | ResourceSaver.FLAG_BUNDLE_RESOURCES)
	instance.free()
	if err != OK:
		push_error("Could not save game performances: " + error_string(err))
		quit(1)
		return
	print("Baked ", count, " captured actions for ", args[0])
	quit()
