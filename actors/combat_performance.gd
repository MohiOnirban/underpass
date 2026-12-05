extends RefCounted
## Game-specific Mixamo performances are baked locally and distributed in the game pack.

static var _libraries: Dictionary[String, AnimationLibrary] = {}

static func install(player: AnimationPlayer, role: String) -> bool:
	if not _libraries.has(role):
		var path := "res://actors/baked_performance/%s.res" % role
		if not ResourceLoader.exists(path):
			return false
		var captures := load(path) as AnimationLibrary
		if captures == null or not player.has_animation_library(&""):
			push_error("Could not install performances for " + role)
			return false
		var base := player.get_animation_library(&"")
		var combined := AnimationLibrary.new()
		for clip in base.get_animation_list():
			if not captures.has_animation(clip):
				combined.add_animation(clip, base.get_animation(clip))
		for clip in captures.get_animation_list():
			var animation := captures.get_animation(clip)
			animation.set_meta(&"captured_performance", true)
			combined.add_animation(clip, animation)
		_libraries[role] = combined
	player.remove_animation_library(&"")
	return player.add_animation_library(&"", _libraries[role]) == OK
