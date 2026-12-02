class_name MeshKit
extends RefCounted
## Builds chunky "toy" meshes in code: chamfered boxes, cylinders, spheres, wedges, all with vertex colour
## (rgb = colour, a = baked ambient occlusion: darker toward the bottom and in creases). One surface per material.

var st := SurfaceTool.new()
var ao_bottom := 0.62
var count := 0                  # vertices added since the last commit

func _init() -> void:
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

func commit(into: ArrayMesh = null) -> ArrayMesh:
	var m := st.commit(into)
	count = 0
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return m

func _ao(y: float, y0: float, y1: float) -> float:
	if y1 - y0 < 0.001:
		return 1.0
	return lerpf(ao_bottom, 1.0, clampf((y - y0) / (y1 - y0), 0.0, 1.0))

var _center := Vector3.ZERO     # centre of the convex part being built (outward normals point away from it)

func _tri(a: Vector3, b: Vector3, c: Vector3, col: Color, y0: float, y1: float, xf: Transform3D) -> void:
	var pa := xf * a
	var pb := xf * b
	var pc := xf * c
	var n := (pb - pa).cross(pc - pa)
	if n.length_squared() < 1e-12:
		return
	n = n.normalized()
	if n.dot((pa + pb + pc) / 3.0 - _center) < 0.0:
		n = -n
		var t := pb
		pb = pc
		pc = t
	# Godot's front faces are clockwise seen from outside: emit a, c, b.
	count += 3
	for p: Vector3 in [pa, pc, pb]:
		st.set_normal(n)
		var cc := col
		cc.a = _ao(p.y, y0, y1)
		st.set_color(cc)
		st.add_vertex(p)

func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, y0: float, y1: float, xf: Transform3D) -> void:
	_tri(a, b, c, col, y0, y1, xf)
	_tri(a, c, d, col, y0, y1, xf)

## Chamfered box centred at `c` with full size `s` and bevel `b`. Faces wind counter-clockwise seen from outside.
func box(c: Vector3, s: Vector3, col: Color, b := 0.08, xf := Transform3D.IDENTITY) -> void:
	var h := s * 0.5
	_center = xf * c
	b = minf(b, minf(h.x, minf(h.y, h.z)) * 0.45)
	var y0 := (xf * (c - Vector3(0, h.y, 0))).y
	var y1 := (xf * (c + Vector3(0, h.y, 0))).y
	if b < 0.045:
		# tiny bevels are invisible on a phone: a plain box is 12 triangles instead of 44
		_plain_box(c, h, col, y0, y1, xf)
		return
	# p(sx, sy, sz, k): corner point pushed out along axis k
	var P := func(sx: float, sy: float, sz: float, k: int) -> Vector3:
		var v := Vector3(sx * (h.x - b), sy * (h.y - b), sz * (h.z - b))
		if k == 0:
			v.x = sx * h.x
		elif k == 1:
			v.y = sy * h.y
		else:
			v.z = sz * h.z
		return c + v
	# main faces
	for sx: float in [-1.0, 1.0]:
		var a: Vector3 = P.call(sx, -1, -1, 0)
		var bb: Vector3 = P.call(sx, 1, -1, 0)
		var cc: Vector3 = P.call(sx, 1, 1, 0)
		var d: Vector3 = P.call(sx, -1, 1, 0)
		if sx > 0: _quad(a, bb, cc, d, col, y0, y1, xf)
		else: _quad(d, cc, bb, a, col, y0, y1, xf)
	for sy: float in [-1.0, 1.0]:
		var a: Vector3 = P.call(-1, sy, -1, 1)
		var bb: Vector3 = P.call(-1, sy, 1, 1)
		var cc: Vector3 = P.call(1, sy, 1, 1)
		var d: Vector3 = P.call(1, sy, -1, 1)
		if sy > 0: _quad(a, bb, cc, d, col, y0, y1, xf)
		else: _quad(d, cc, bb, a, col, y0, y1, xf)
	for sz: float in [-1.0, 1.0]:
		var a: Vector3 = P.call(-1, -1, sz, 2)
		var bb: Vector3 = P.call(1, -1, sz, 2)
		var cc: Vector3 = P.call(1, 1, sz, 2)
		var d: Vector3 = P.call(-1, 1, sz, 2)
		if sz > 0: _quad(a, bb, cc, d, col, y0, y1, xf)
		else: _quad(d, cc, bb, a, col, y0, y1, xf)
	# edges along x (between y-face and z-face)
	for sy: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var a: Vector3 = P.call(-1, sy, sz, 1)
			var bb: Vector3 = P.call(1, sy, sz, 1)
			var cc: Vector3 = P.call(1, sy, sz, 2)
			var d: Vector3 = P.call(-1, sy, sz, 2)
			if sy * sz > 0: _quad(a, d, cc, bb, col, y0, y1, xf)
			else: _quad(a, bb, cc, d, col, y0, y1, xf)
	# edges along y (between x-face and z-face)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var a: Vector3 = P.call(sx, -1, sz, 0)
			var bb: Vector3 = P.call(sx, 1, sz, 0)
			var cc: Vector3 = P.call(sx, 1, sz, 2)
			var d: Vector3 = P.call(sx, -1, sz, 2)
			if sx * sz > 0: _quad(a, bb, cc, d, col, y0, y1, xf)
			else: _quad(a, d, cc, bb, col, y0, y1, xf)
	# edges along z (between x-face and y-face)
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			var a: Vector3 = P.call(sx, sy, -1, 0)
			var bb: Vector3 = P.call(sx, sy, 1, 0)
			var cc: Vector3 = P.call(sx, sy, 1, 1)
			var d: Vector3 = P.call(sx, sy, -1, 1)
			if sx * sy > 0: _quad(a, d, cc, bb, col, y0, y1, xf)
			else: _quad(a, bb, cc, d, col, y0, y1, xf)
	# corner triangles
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				var a: Vector3 = P.call(sx, sy, sz, 0)
				var bb: Vector3 = P.call(sx, sy, sz, 1)
				var cc: Vector3 = P.call(sx, sy, sz, 2)
				if sx * sy * sz > 0: _tri(a, bb, cc, col, y0, y1, xf)
				else: _tri(a, cc, bb, col, y0, y1, xf)

func _plain_box(c: Vector3, h: Vector3, col: Color, y0: float, y1: float, xf: Transform3D) -> void:
	var v := func(x: float, y: float, z: float) -> Vector3: return c + Vector3(x * h.x, y * h.y, z * h.z)
	_quad(v.call(1, -1, -1), v.call(1, 1, -1), v.call(1, 1, 1), v.call(1, -1, 1), col, y0, y1, xf)
	_quad(v.call(-1, -1, 1), v.call(-1, 1, 1), v.call(-1, 1, -1), v.call(-1, -1, -1), col, y0, y1, xf)
	_quad(v.call(-1, 1, -1), v.call(-1, 1, 1), v.call(1, 1, 1), v.call(1, 1, -1), col, y0, y1, xf)
	_quad(v.call(1, -1, -1), v.call(1, -1, 1), v.call(-1, -1, 1), v.call(-1, -1, -1), col, y0, y1, xf)
	_quad(v.call(-1, -1, 1), v.call(1, -1, 1), v.call(1, 1, 1), v.call(-1, 1, 1), col, y0, y1, xf)
	_quad(v.call(-1, 1, -1), v.call(1, 1, -1), v.call(1, -1, -1), v.call(-1, -1, -1), col, y0, y1, xf)

## Cylinder along Y (or along `axis` via xf), optional caps.
func cylinder(c: Vector3, r: float, height: float, col: Color, seg := 12, caps := true, xf := Transform3D.IDENTITY, r_top := -1.0) -> void:
	if r_top < 0.0:
		r_top = r
	_center = xf * c
	var y0 := (xf * (c - Vector3(0, height * 0.5, 0))).y
	var y1 := (xf * (c + Vector3(0, height * 0.5, 0))).y
	var lo := minf(y0, y1)
	var hi := maxf(y0, y1)
	for i in seg:
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		var p0 := c + Vector3(cos(a0) * r, -height * 0.5, sin(a0) * r)
		var p1 := c + Vector3(cos(a1) * r, -height * 0.5, sin(a1) * r)
		var q0 := c + Vector3(cos(a0) * r_top, height * 0.5, sin(a0) * r_top)
		var q1 := c + Vector3(cos(a1) * r_top, height * 0.5, sin(a1) * r_top)
		_quad(p0, q0, q1, p1, col, lo, hi, xf)
		if caps:
			_tri(c + Vector3(0, height * 0.5, 0), q1, q0, col, lo, hi, xf)
			_tri(c - Vector3(0, height * 0.5, 0), p0, p1, col, lo, hi, xf)

func sphere(c: Vector3, r: Vector3, col: Color, seg := 12, rings := 8, xf := Transform3D.IDENTITY) -> void:
	_center = xf * c
	var y0 := (xf * (c - Vector3(0, r.y, 0))).y
	var y1 := (xf * (c + Vector3(0, r.y, 0))).y
	for j in rings:
		var t0 := PI * j / rings
		var t1 := PI * (j + 1) / rings
		for i in seg:
			var a0 := TAU * i / seg
			var a1 := TAU * (i + 1) / seg
			var p := func(t: float, a: float) -> Vector3: return c + Vector3(sin(t) * cos(a) * r.x, cos(t) * r.y, sin(t) * sin(a) * r.z)
			var a: Vector3 = p.call(t0, a0)
			var b: Vector3 = p.call(t0, a1)
			var cc: Vector3 = p.call(t1, a1)
			var d: Vector3 = p.call(t1, a0)
			if j == 0:
				_tri(a, cc, d, col, y0, y1, xf)
			elif j == rings - 1:
				_tri(a, b, d, col, y0, y1, xf)
			else:
				_quad(a, b, cc, d, col, y0, y1, xf)

## Wedge rising along -Z from height 0 (near, +Z end) to `h` (far end): a ramp.
func wedge(c: Vector3, w: float, h: float, l: float, col: Color, xf := Transform3D.IDENTITY) -> void:
	_center = xf * (c + Vector3(0, h * 0.3, -l * 0.15))
	var x0 := c.x - w * 0.5
	var x1 := c.x + w * 0.5
	var zn := c.z + l * 0.5
	var zf := c.z - l * 0.5
	var y := c.y
	var a := Vector3(x0, y, zn)
	var b := Vector3(x1, y, zn)
	var cc := Vector3(x1, y + h, zf)
	var d := Vector3(x0, y + h, zf)
	var e := Vector3(x1, y, zf)
	var f := Vector3(x0, y, zf)
	_quad(a, b, cc, d, col, y, y + h, xf)        # slope
	_quad(f, d, cc, e, col, y, y + h, xf)        # back
	_tri(b, e, cc, col, y, y + h, xf)            # right side
	_tri(a, d, f, col, y, y + h, xf)             # left side


## Smooth-shaded ellipsoid (characters, fruit, bubbles). `xf` places it; normals stay smooth.
func blob(c: Vector3, r: Vector3, col: Color, seg := 16, rings := 10, xf := Transform3D.IDENTITY, ao_low := -1.0) -> void:
	var lo := ao_bottom if ao_low < 0.0 else ao_low
	var verts: Array = []
	for j in rings + 1:
		var t := PI * j / rings
		var row: Array = []
		for i in seg + 1:
			var a := TAU * i / seg
			var unit := Vector3(sin(t) * cos(a), cos(t), sin(t) * sin(a))
			var p := c + unit * r
			var n := Vector3(unit.x / r.x, unit.y / r.y, unit.z / r.z).normalized()
			row.append([xf * p, (xf.basis * n).normalized(), lerpf(lo, 1.0, (unit.y + 1.0) * 0.5)])
		verts.append(row)
	for j in rings:
		for i in seg:
			var a: Array = verts[j][i]
			var b: Array = verts[j][i + 1]
			var cc: Array = verts[j + 1][i + 1]
			var d: Array = verts[j + 1][i]
			_smooth_tri(a, cc, b, col)
			_smooth_tri(a, d, cc, col)

func _smooth_tri(a: Array, b: Array, c: Array, col: Color) -> void:
	var pa: Vector3 = a[0]
	var pb: Vector3 = b[0]
	var pc: Vector3 = c[0]
	if (pb - pa).cross(pc - pa).length_squared() < 1e-14:
		return
	# winding check against the averaged normal; Godot front faces are clockwise from outside
	var n: Vector3 = (a[1] as Vector3) + (b[1] as Vector3) + (c[1] as Vector3)
	var order: Array = [a, b, c]
	if (pb - pa).cross(pc - pa).dot(n) > 0.0:
		order = [a, c, b]
	count += 3
	for v: Array in order:
		st.set_normal(v[1])
		var cc := col
		cc.a = v[2]
		st.set_color(cc)
		st.add_vertex(v[0])

## Smooth capsule-like limb between two points (an ellipsoid stretched along the segment).
func limb(p0: Vector3, p1: Vector3, radius: float, col: Color, seg := 12, rings := 8) -> void:
	var mid := (p0 + p1) * 0.5
	var axis := p1 - p0
	var length := axis.length()
	var up := axis.normalized() if length > 0.0001 else Vector3.UP
	var basis := Basis()
	var side := up.cross(Vector3.FORWARD if absf(up.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
	var fwd := side.cross(up).normalized()
	basis = Basis(side, up, fwd)
	blob(Vector3.ZERO, Vector3(radius, length * 0.5 + radius, radius), col, seg, rings, Transform3D(basis, mid))
