class_name Board
extends RefCounted
## The rules of the table, with no pictures: a 6 by 6 grid, groups of touching relics, what appears
## after a merge. Used by the game, the daily recipe and the tests.

const N := Catalog.SIZE
const CELLS := N * N
const EMPTY := -1

var cell := PackedInt32Array()       # tier, Catalog.WILD for a wildcard, EMPTY for nothing
var rng := RandomNumberGenerator.new()
var level := 1                       # the player's level sets how full the table is
var fresh := PackedInt32Array()      # cells filled by the last action


func _init() -> void:
	cell.resize(CELLS)
	cell.fill(EMPTY)
	rng.randomize()


static func at(x: int, y: int) -> int:
	return y * N + x if x >= 0 and y >= 0 and x < N and y < N else -1


static func near(i: int, r := 1) -> PackedInt32Array:
	var o := PackedInt32Array()
	for y in range(maxi(0, i / N - r), mini(N, i / N + r + 1)):
		for x in range(maxi(0, i % N - r), mini(N, i % N + r + 1)):
			if y * N + x != i:
				o.append(y * N + x)
	return o


static func touching(a: int, b: int) -> bool:
	return a != b and absi(a % N - b % N) <= 1 and absi(a / N - b / N) <= 1


func empties() -> PackedInt32Array:
	var o := PackedInt32Array()
	for i in CELLS:
		if cell[i] == EMPTY:
			o.append(i)
	return o


func count() -> int:
	return CELLS - cell.count(EMPTY)


func highest() -> int:
	var h := 1
	for t in cell:
		h = maxi(h, t)
	return h


func lowest() -> int:
	var l := 999
	for t in cell:
		if t > 0:
			l = mini(l, t)
	return 1 if l == 999 else l


# ------------------------------------------------------------------ groups
## Everything that touches this cell and can merge with it, closest first. Wildcards join in.
func group(from: int, base := 0) -> PackedInt32Array:
	var o := PackedInt32Array()
	if from < 0 or cell[from] == EMPTY:
		return o
	if base == 0:
		base = cell[from]
	if base == Catalog.WILD:
		return PackedInt32Array([from])
	o.append(from)
	var i := 0
	while i < o.size():
		for n in near(o[i]):
			if (cell[n] == base or cell[n] == Catalog.WILD) and not o.has(n):
				o.append(n)
		i += 1
	return o


func base_of(cells: PackedInt32Array) -> int:
	for c in cells:
		if cell[c] > 0:
			return cell[c]
	return 0


## 0 when these can't merge, or the tier they become.
func result(cells: PackedInt32Array, pair_ok := false) -> int:
	var b := base_of(cells)
	if b == 0 or b >= Catalog.TIERS or cells.size() < (2 if pair_ok else 3):
		return 0
	for c in cells:
		if cell[c] != b and cell[c] != Catalog.WILD:
			return 0
	return mini(b + 1 + maxi(0, cells.size() - 3) / 2, Catalog.TIERS)


func best_group(least := 3) -> PackedInt32Array:
	var best := PackedInt32Array()
	var top := -1.0
	for i in CELLS:
		if cell[i] > 0 and cell[i] < Catalog.TIERS:
			var g := group(i)
			var s := g.size() * 10.0 + cell[i] * 0.1
			if g.size() >= least and s > top:
				top = s
				best = g
	return best


## True when three alike are on the table at all: with any gap, they can be dragged together.
func can_gather() -> bool:
	var n := {}
	for t in cell:
		if t > 0 and t < Catalog.TIERS:
			n[t] = int(n.get(t, cell.count(Catalog.WILD))) + 1
			if n[t] >= 3:
				return true
	return false


# ------------------------------------------------------------------ changes
func start() -> void:
	cell.fill(EMPTY)
	for i in [at(2, 2), at(2, 3), at(3, 3)]:
		cell[i] = 1
	fresh.clear()
	for i in 3:
		fresh.append([at(2, 2), at(2, 3), at(3, 3)][i])
	_fill(12)
	_populate()
	ensure()


## Merges these cells onto `to`. Returns the new tier, or 0 when it isn't allowed.
func merge(cells: PackedInt32Array, to: int, pair_ok := false) -> int:
	var t := result(cells, pair_ok)
	if t == 0 or not cells.has(to):
		return 0
	var cx := 0
	var cy := 0
	for c in cells:
		cx += c % N
		cy += c / N
		cell[c] = EMPTY
	cell[to] = t
	fresh.clear()
	return t


## What appears after a merge around that spot.
func refill(around: int) -> void:
	fresh.clear()
	if rng.randf() < clampf(0.6 + 0.05 * (level - 1), 0.6, 0.9):
		var want := (2 if level > 1 else 1) + rng.randi_range(0, 2 if level > 2 else 1)
		var local := PackedInt32Array()
		for n in near(around, 2):
			if cell[n] == EMPTY:
				local.append(n)
		_shuffle(local)
		for i in mini(want, local.size()):
			if count() < 30:                # keep room to move things around
				_put(local[i], ambient())
	_populate()
	ensure()


func target() -> int:
	return clampi(18 + (level - 1) * 4, 18, 30)


func _populate() -> void:
	_fill(target() - count())
	var l := lowest()
	_match(l, mini(3 - cell.count(l), CELLS - 4 - count()))


## New relics: tiers 1 to 4 for beginners, later one to four below the best one on the table.
func ambient() -> int:
	return rng.randi_range(1, 4) if level <= 3 else maxi(1, highest() - rng.randi_range(1, 4))


func _put(i: int, t: int) -> void:
	cell[i] = t
	fresh.append(i)


func _shuffle(a: PackedInt32Array) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var k := a[i]
		a[i] = a[j]
		a[j] = k


func _fill(n: int) -> void:
	var e := empties()
	_shuffle(e)
	for i in mini(n, e.size()):
		_put(e[i], ambient())


## Puts up to n relics of one tier in free cells. (1.0 kept calling itself here on a full table until it crashed.)
func _match(t: int, n: int) -> void:
	var e := empties()
	_shuffle(e)
	for i in clampi(n, 0, e.size()):
		_put(e[i], t)


## The promise of 2.0: there is always a merge on the table. When nothing three-in-touch is left, the
## cheapest spot is made to match: first free cells, then relics that just appeared, and only then
## older ones, which are lifted and never lowered.
func ensure() -> void:
	if best_group().size() >= 3:
		return
	var best := []
	var top := INF
	var hi := highest()
	for a in CELLS:
		var t := cell[a]
		if t <= 0 or t >= Catalog.TIERS:
			continue
		var opt: Array = []
		for n in near(a):
			var c := 0.0
			if cell[n] == t or cell[n] == Catalog.WILD:
				c = 0.0
			elif cell[n] == EMPTY:
				c = 1.0 if count() < CELLS - 5 else 2.2
			elif fresh.has(n):
				c = 1.6
			elif cell[n] < t:
				c = 6.0 + (t - cell[n])
			else:
				continue
			opt.append([c + rng.randf() * 0.4, n])
		if opt.size() < 2:
			continue
		opt.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
		var s: float = opt[0][0] + opt[1][0] + (2.0 if t == hi and level > 3 else 0.0)
		if s < top:
			top = s
			best = [t, opt[0][1], opt[1][1]]
	if best.is_empty():                   # nothing to build on: three starters in a corner of the free space
		var e := empties()
		for i in e:
			var g := PackedInt32Array([i])
			for n in near(i):
				if cell[n] == EMPTY and g.size() < 3:
					g.append(n)
			if g.size() == 3:
				for c in g:
					_put(c, mini(lowest(), Catalog.TIERS - 1))
				return
		return
	for i in [1, 2]:
		var c: int = best[i]
		if cell[c] != best[0] and cell[c] != Catalog.WILD:
			cell[c] = best[0]
			if not fresh.has(c):
				fresh.append(c)


func move(a: int, b: int) -> bool:
	if a < 0 or b < 0 or a == b or cell[a] == EMPTY or cell[b] != EMPTY:
		return false
	cell[b] = cell[a]
	cell[a] = EMPTY
	return true


func summon(n: int) -> bool:
	if empties().is_empty():
		return false
	fresh.clear()
	_match(lowest(), n)
	ensure()
	return true


func duplicate_at(i: int) -> int:
	if cell[i] <= 0:
		return -1
	var e := PackedInt32Array()
	for n in near(i):
		if cell[n] == EMPTY:
			e.append(n)
	if e.is_empty():
		e = empties()
	if e.is_empty():
		return -1
	fresh.clear()
	var to := e[rng.randi_range(0, e.size() - 1)]
	_put(to, cell[i])
	return to


## New places for everything. Returns where each cell's relic went.
func shuffle() -> Dictionary:
	var from := PackedInt32Array()
	for i in CELLS:
		if cell[i] != EMPTY:
			from.append(i)
	var best_to := PackedInt32Array()
	for tries in 12:
		var to := PackedInt32Array(range(CELLS))
		_shuffle(to)
		var old := cell.duplicate()
		cell.fill(EMPTY)
		for i in from.size():
			cell[to[i]] = old[from[i]]
		best_to = to
		if best_group().size() >= 3 or tries == 11:
			break
		cell = old
	var o := {}
	for i in from.size():
		o[from[i]] = best_to[i]
	fresh.clear()
	ensure()
	return o


func clear_area(i: int, r: int) -> PackedInt32Array:
	var gone := PackedInt32Array()
	for n in PackedInt32Array([i]) + (near(i, r) if r > 0 else PackedInt32Array()):
		if cell[n] != EMPTY:
			gone.append(n)
			cell[n] = EMPTY
	fresh.clear()
	return gone
