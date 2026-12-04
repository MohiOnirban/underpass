extends RefCounted
## Ivo notices winning lines, blocks immediate threats, then prefers the middle.
const LINES := [[0,1,2],[3,4,5],[6,7,8],[0,3,6],[1,4,7],[2,5,8],[0,4,8],[2,4,6]]

static func result(cells: Array) -> String:
	for row in LINES:
		if cells[row[0]] != "" and cells[row[0]] == cells[row[1]] and cells[row[1]] == cells[row[2]]:
			return str(cells[row[0]])
	return "" if cells.has("") else "draw"

static func reply(cells: Array, rounds: int) -> int:
	for mark in ["O", "X"]:
		for i in range(9):
			if cells[i] != "": continue
			var probe := cells.duplicate()
			probe[i] = mark
			if result(probe) == mark: return i
	var preferred := [4,0,8,2,6,1,3,5,7] if rounds % 2 == 0 else [0,4,6,2,8,7,5,3,1]
	for i in preferred:
		if cells[i] == "": return i
	return -1
