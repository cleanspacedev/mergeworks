class_name Recipe
extends RefCounted
## The daily recipe: one table a day, the same for everyone. Make the wanted relic before the merges
## run out. It costs no energy. The next relics are shown, and they come in a fixed order.
## A cautious helper plays the table first, and the limit is what the helper needed plus a few, so it can always be won.

const SPARE := 3
const SHORTEST := 8
const LONGEST := 24

var board := Board.new()
var day := 0
var deal := 0                         # which deal of the day this is; see today()
var goal := 7
var limit := 20
var used := 0
var queue := PackedInt32Array()      # what comes next
var drawn := 0
var won := false


static func today(d: int) -> Recipe:
	var r := Recipe.new()
	r.day = d
	r.goal = 6 + d % 2
	while true:                      # deal again until the helper wins in a sensible number of merges
		r._deal()
		var n := r._play_through()
		if (r.won and n >= SHORTEST and n <= LONGEST) or r.deal > 60:
			r._deal()
			r.limit = n + SPARE
			return r
		r.deal += 1
	return r


func _deal() -> void:
	board = Board.new()
	board.rng.seed = hash("mergeworks %d %d" % [day, deal])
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


## The helper: fives before threes, the highest tier first. Makes one merge; false when it can't.
func help() -> bool:
	for need in [5, 3]:
		for t in range(goal - 1, 0, -1):
			if board.cell.count(t) < need or t + (need - 1) / 2 > goal:
				continue
			var g := PackedInt32Array()
			for i in Board.CELLS:
				if board.cell[i] == t and g.size() < need:
					g.append(i)
			merge(g, g[0])            # dragging brings them together, so where they lie doesn't matter
			return true
	return false


func _play_through() -> int:
	while not won and used <= LONGEST and help():
		pass
	return used


func pack() -> Dictionary:
	return {"day": day, "deal": deal, "goal": goal, "limit": limit, "used": used, "drawn": drawn, "won": won, "cell": Array(board.cell), "rng": str(board.rng.state)}


static func unpack(d: Dictionary) -> Recipe:
	var r := Recipe.new()
	r.day = int(d.day)
	r.deal = int(d.get("deal", 0))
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
