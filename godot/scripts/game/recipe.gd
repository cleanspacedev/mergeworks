class_name Recipe
extends RefCounted
## The daily recipe: one table a day, the same for everyone. Make the wanted relic before the merges
## run out. It costs no energy. The next relics are shown, and they come in a fixed order.
## A cautious helper plays the table first, and the limit is what the helper needed plus a few, so it can always be won.

const SPARE := 3

var board := Board.new()
var day := 0
var goal := 7
var limit := 20
var used := 0
var queue := PackedInt32Array()      # what comes next
var drawn := 0
var won := false


static func today(d: int) -> Recipe:
	var r := Recipe.new()
	r.day = d
	r.goal = 6 + (d % 7) / 3 + (1 if d % 7 == 6 else 0)       # 6, 6, 6, 7, 7, 7, 9
	r._deal()
	var n := r._play_through()
	r._deal()
	r.limit = n + SPARE
	return r


func _deal() -> void:
	board = Board.new()
	board.rng.seed = hash("mergeworks %d" % day)
	queue.clear()
	for i in 400:
		var p := board.rng.randf()
		queue.append(board.rng.randi_range(1, 2) if p < 0.62 else (board.rng.randi_range(2, 3) if p < 0.9 else 4))
	drawn = 0
	used = 0
	won = false
	var all := PackedInt32Array(range(Board.CELLS))
	board._shuffle(all)
	for i in 20:
		board.cell[all[i]] = queue[_next()]
	board.fresh.clear()


func _next() -> int:
	drawn += 1
	return drawn - 1


func upcoming(n := 5) -> PackedInt32Array:
	return queue.slice(drawn, drawn + n)


func merges_left() -> int:
	return limit - used


func merge(cells: PackedInt32Array, to: int) -> int:
	var t := board.merge(cells, to)
	if t == 0:
		return 0
	used += 1
	if t >= goal:
		won = true
	for i in 3:                          # three new ones after every merge, while there's room
		var e := board.empties()
		if e.size() > 3:
			board._put(e[board.rng.randi_range(0, e.size() - 1)], queue[_next()])
	return t


## The helper: gathers three of the lowest tier that has three. Returns how many merges it took.
func _play_through() -> int:
	while not won and used < 90:
		var pick := 0
		for t in range(1, goal):
			if board.cell.count(t) >= 3:
				pick = t
				break
		if pick == 0:
			break
		var g := PackedInt32Array()
		for i in Board.CELLS:
			if board.cell[i] == pick and g.size() < 3:
				g.append(i)
		merge(g, g[0])                    # dragging brings any three together, so where they lie doesn't matter
	return used


func pack() -> Dictionary:
	return {"day": day, "goal": goal, "limit": limit, "used": used, "drawn": drawn, "won": won, "cell": Array(board.cell), "rng": str(board.rng.state)}


static func unpack(d: Dictionary) -> Recipe:
	var r := Recipe.new()
	r.day = int(d.day)
	r._deal()
	r.goal = int(d.goal)
	r.limit = int(d.limit)
	r.used = int(d.used)
	r.drawn = int(d.drawn)
	r.won = bool(d.won)
	for i in Board.CELLS:
		r.board.cell[i] = int(d.cell[i])
	r.board.rng.state = int(str(d.rng))
	return r
