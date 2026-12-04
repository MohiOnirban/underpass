extends Node
## Small independent checks complement the full physical routes.
const GRID := preload("res://core/grid.gd")
var checks := 0
var failures := 0

func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func _ready() -> void:
	if OS.get_environment("UNDERPASS_DATA_DIR").is_empty():
		push_error("Use a new isolated UNDERPASS_DATA_DIR")
		get_tree().quit(2)
		return
	var empty := ["","","","","","","","",""]
	for mark in ["X","O"]:
		for line: Array in [[0,1,2],[3,4,5],[6,7,8],[0,3,6],[1,4,7],[2,5,8],[0,4,8],[2,4,6]]:
			var board: Array = empty.duplicate()
			for i: int in line: board[i] = mark
			expect(GRID.result(board) == mark,"Recognizes line "+str(line))
	expect(GRID.result(["X","O","X","X","O","O","O","X","X"]) == "draw","Full drawn board")
	expect(GRID.reply(["X","X","","O","O","","","",""],0) == 5,"Takes own winning square")
	expect(GRID.reply(["X","X","","O","","","","",""],0) == 2,"Blocks immediate threat")
	expect(not Run.has_save(),"Independent profile starts empty")
	Run.start_new()
	expect(Run.has_save(),"New game checkpoint written")
	Run.advance_dialogue()
	while Run.mode == "dialogue": Run.advance_dialogue()
	Run.hurt(100)
	expect(Run.health == 0 and Run.mode == "dead","Lethal damage triggers death")
	Run.retry()
	expect(Run.health == 100 and Run.chapter == 1 and Run.target() == "hatch","Retry restores live chapter")
	var path := OS.get_environment("UNDERPASS_DATA_DIR").path_join("chapter.cfg")
	var broken := ConfigFile.new()
	broken.set_value("run","version",7)
	expect(broken.save(path) == OK and not Run.has_save(),"Future slot version rejected")
	broken.set_value("run","version",1)
	expect(broken.save(path) == OK and not Run.has_save(),"Incomplete slot rejected")
	Run.start_new()
	var config := ConfigFile.new()
	config.load(path)
	config.set_value("run","chapter",7)
	expect(config.save(path) == OK and not Run.has_save(),"Inconsistent chapter and beat rejected")
	Run.start_new()
	config.load(path)
	config.set_value("run","inventory",{"food":"one","cell":1,"ammo":0,"dressings":0})
	expect(config.save(path) == OK and not Run.has_save(),"Broken inventory types rejected")
	for invalid: Array in [["health","oops"],["health",0.0],["power",120.0],["remaining",-1],["lamp","yes"],["anchor","exit"],["games",-1]]:
		Run.start_new()
		config.load(path)
		config.set_value("run",invalid[0],invalid[1])
		expect(config.save(path) == OK and not Run.has_save(),"Rejects corrupt field "+str(invalid[0]))
	if failures == 0: print("PASS contracts | %d checks" % checks)
	get_tree().quit(1 if failures else 0)
