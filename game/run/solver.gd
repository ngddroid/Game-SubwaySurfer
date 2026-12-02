class_name Solver
extends RefCounted
## Reachability over obstacle rows (docs/MASTER_GAME_PLAN.md §5.4-5.5).
## A state is `lane * 2 + level`: level 0 = on the ground, 1 = on a pod roof.
## The real-time physics (sim.gd) is tuned so that everything this model allows is possible with normal play:
## tests/validate.gd runs a bot that follows solver paths through thousands of metres without a crash.

const BLOCKERS := "PMXZ"
const NONE := 0
const JUMP := 1
const ROLL := 2

static func blocks(c: String) -> bool:
	return BLOCKERS.contains(c)

## Level after meeting cell `c` at `level`, or -1 when that is a crash.
static func pass_cell(level: int, c: String) -> int:
	if level == 0:
		match c:
			".", "B", "J", "K", "R", "H", "E":
				return 0
			"/":
				return 1
		return -1
	match c:
		"P":
			return 1
		".", "B":
			return 0
	return -1

## What the player has to do at a cell.
static func action(level: int, c: String) -> int:
	if level != 0:
		return NONE
	match c:
		"J", "K", "E":
			return JUMP
		"R", "H":
			return ROLL
	return NONE

## Level when arriving in lane `to` at row b after changing lane between rows a and b, or -1 if the way is blocked.
## The player changes lane just after passing row a (pods "P"/"M" run on past it; stacks "X"/"Z" are short).
static func shift(a: PackedStringArray, b: PackedStringArray, from: int, level: int, to: int) -> int:
	if from == to:
		return level
	var step := 1 if to > from else -1
	var roof_hop := level == 1 and a[to] == "P"
	var l := from + step
	while l != to:
		if roof_hop:
			if a[l] != "P":
				return -1
		elif a[l] == "P" or a[l] == "M" or b[l] == "P" or b[l] == "M":
			return -1
		l += step
	if roof_hop:
		return 1
	var ca := a[to]
	if ca == "P" or ca == "M":
		return -1
	if ca == "/" and level == 1 and b[to] == "P":
		return 1
	return 0

## States after row b from `states` after row a. Returns {state: [parent states]}.
static func advance(states: Dictionary, a: PackedStringArray, b: PackedStringArray, m: int) -> Dictionary:
	var out := {}
	for s: int in states:
		var lane := s >> 1
		var lev := s & 1
		for k in [0, -1, 1, -2, 2]:
			if absi(k) > m:
				continue
			var to: int = lane + k
			if to < 0 or to > 2:
				continue
			var lv := shift(a, b, lane, lev, to)
			if lv < 0:
				continue
			var nl := pass_cell(lv, b[to])
			if nl < 0:
				continue
			var ns := to * 2 + nl
			if out.has(ns):
				(out[ns] as Array).append(s)
			else:
				out[ns] = [s]
	return out

## Forward layers from `entry` (states after `prev`) through `rows`. layers[i] = states after rows[i].
static func layers(entry: Dictionary, prev: PackedStringArray, rows: Array, shifts: PackedInt32Array) -> Array:
	var out: Array = []
	var cur := entry
	var a := prev
	for i in rows.size():
		var b: PackedStringArray = rows[i]
		cur = advance(cur, a, b, shifts[i])
		out.append(cur)
		if cur.is_empty():
			break
		a = b
	return out

## True when every state in `entry` can get through all `rows`.
static func all_survive(entry: Dictionary, prev: PackedStringArray, rows: Array, shifts: PackedInt32Array) -> bool:
	for s: int in entry:
		var ls := layers({s: []}, prev, rows, shifts)
		if ls.size() < rows.size() or (ls[ls.size() - 1] as Dictionary).is_empty():
			return false
	return true

## One survivable path of states (one per row) from `start`, chosen with `rng`; empty if none.
static func path(start: int, prev: PackedStringArray, rows: Array, shifts: PackedInt32Array, rng: RandomNumberGenerator, prefer_roof := true) -> PackedInt32Array:
	var ls := layers({start: []}, prev, rows, shifts)
	if ls.size() < rows.size() or (ls[ls.size() - 1] as Dictionary).is_empty():
		return PackedInt32Array()
	var res := PackedInt32Array()
	res.resize(rows.size())
	var last: Dictionary = ls[ls.size() - 1]
	var ends: Array = last.keys()
	var cur: int = ends[rng.randi() % ends.size()]
	if prefer_roof:
		for e: int in ends:
			if e & 1 == 1 and rng.randf() < 0.7:
				cur = e
	for i in range(rows.size() - 1, -1, -1):
		res[i] = cur
		var parents: Array = (ls[i] as Dictionary)[cur]
		if i == 0:
			break
		# prefer the parent in the same lane (fewer lane changes look more natural)
		var pick: int = parents[0]
		for p: int in parents:
			if p >> 1 == cur >> 1 and rng.randf() < 0.75:
				pick = p
		cur = pick
	return res
