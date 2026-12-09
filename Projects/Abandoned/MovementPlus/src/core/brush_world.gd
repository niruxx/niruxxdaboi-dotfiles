class_name BrushWorld
extends RefCounted
## Source-style collision: swept axis-aligned boxes against convex brushes.
##
## This is the same approach as Source's CM_BoxTrace / Quake's CM_ClipBoxToBrush:
## each brush plane is pushed out by the box's extent along the plane normal,
## then a line is clipped against the expanded planes. Axial and edge bevel
## planes are added per brush (like vbsp/q3map do) so boxes don't snag on the
## rounded-off "phantom" corners of sloped brushes. Working directly on brushes
## instead of a physics engine is what makes surf ramps behave like CS.

## Source's DIST_EPSILON. Traces stop this far in front of a plane.
const DIST_EPSILON := 0.03125
const GRID_CELL := 512.0
## Map planes arrive as 32-bit floats, so corners far from the origin carry
## a few hundredths of a unit of error. qbsp uses a similar ON_EPSILON.
const VERTEX_EPSILON := 0.1
const BEVEL_EPSILON := 0.1


class Brush:
	var normals := PackedVector3Array()
	var dists := PackedFloat64Array()
	var mins := Vector3.ZERO
	var maxs := Vector3.ZERO
	## Entity key/values, used by trigger brushes.
	var props := {}


class Trace:
	var fraction := 1.0
	var endpos := Vector3.ZERO
	var normal := Vector3.ZERO
	var hit := false
	var startsolid := false
	var allsolid := false


var brushes: Array[Brush] = []
var _grid := {}
var _query_marks := PackedInt32Array()
var _query_id := 0


## Adds a convex brush described by outward-facing planes in Source units.
## Returns null for degenerate brushes.
func add_brush(planes: Array[Plane], props := {}) -> Brush:
	var brush := _make_brush(planes)
	if brush == null:
		return null
	brush.props = props
	var index := brushes.size()
	brushes.append(brush)
	_query_marks.append(0)
	var lo := _cell(brush.mins)
	var hi := _cell(brush.maxs)
	for x in range(lo.x, hi.x + 1):
		for y in range(lo.y, hi.y + 1):
			for z in range(lo.z, hi.z + 1):
				var key := Vector3i(x, y, z)
				if not _grid.has(key):
					_grid[key] = PackedInt32Array()
				_grid[key].append(index)
	return brush


## Sweeps a box (mins/maxs relative to the origin) from start to end.
func trace(start: Vector3, end: Vector3, mins: Vector3, maxs: Vector3) -> Trace:
	var tr := Trace.new()
	var lo := start.min(end) + mins - Vector3.ONE
	var hi := start.max(end) + maxs + Vector3.ONE
	for index in _query(lo, hi):
		var brush := brushes[index]
		if brush.mins.x > hi.x or brush.maxs.x < lo.x \
				or brush.mins.y > hi.y or brush.maxs.y < lo.y \
				or brush.mins.z > hi.z or brush.maxs.z < lo.z:
			continue
		_clip_box_to_brush(brush, start, end, mins, maxs, tr)
		if tr.allsolid:
			break
	if tr.allsolid:
		tr.endpos = start
	elif tr.fraction == 1.0:
		tr.endpos = end
	else:
		tr.endpos = start + (end - start) * tr.fraction
	return tr


## Brushes that a box at origin overlaps (used for trigger volumes).
func touching(origin: Vector3, mins: Vector3, maxs: Vector3) -> Array[Brush]:
	var out: Array[Brush] = []
	for index in _query(origin + mins, origin + maxs):
		var brush := brushes[index]
		if _box_inside(brush, origin, mins, maxs):
			out.append(brush)
	return out


func _clip_box_to_brush(brush: Brush, start: Vector3, end: Vector3, mins: Vector3, maxs: Vector3, tr: Trace) -> void:
	var enterfrac := -1.0
	var leavefrac := 1.0
	var clip_plane := -1
	var getout := false
	var startout := false
	var normals := brush.normals
	var dists := brush.dists

	for i in normals.size():
		var n := normals[i]
		# Corner of the box that reaches furthest into the plane.
		var ofs := Vector3(
			maxs.x if n.x < 0.0 else mins.x,
			maxs.y if n.y < 0.0 else mins.y,
			maxs.z if n.z < 0.0 else mins.z)
		var dist := dists[i] - n.dot(ofs)
		var d1 := start.dot(n) - dist
		var d2 := end.dot(n) - dist

		if d2 > 0.0:
			getout = true
		if d1 > 0.0:
			startout = true
		# Completely in front of this plane, so the brush can't be hit.
		if d1 > 0.0 and d2 >= d1:
			return
		if d1 <= 0.0 and d2 <= 0.0:
			continue
		if d1 > d2:
			var f := (d1 - DIST_EPSILON) / (d1 - d2)
			if f > enterfrac:
				enterfrac = f
				clip_plane = i
		else:
			var f := (d1 + DIST_EPSILON) / (d1 - d2)
			if f < leavefrac:
				leavefrac = f

	if not startout:
		tr.startsolid = true
		if not getout:
			tr.allsolid = true
			tr.fraction = 0.0
		return

	if enterfrac < leavefrac and enterfrac > -1.0 and enterfrac < tr.fraction:
		tr.fraction = maxf(enterfrac, 0.0)
		tr.normal = normals[clip_plane]
		tr.hit = true


func _box_inside(brush: Brush, origin: Vector3, mins: Vector3, maxs: Vector3) -> bool:
	for i in brush.normals.size():
		var n := brush.normals[i]
		var ofs := Vector3(
			maxs.x if n.x < 0.0 else mins.x,
			maxs.y if n.y < 0.0 else mins.y,
			maxs.z if n.z < 0.0 else mins.z)
		if origin.dot(n) - (brush.dists[i] - n.dot(ofs)) > 0.0:
			return false
	return true


func _query(lo: Vector3, hi: Vector3) -> PackedInt32Array:
	_query_id += 1
	var out := PackedInt32Array()
	var clo := _cell(lo)
	var chi := _cell(hi)
	for x in range(clo.x, chi.x + 1):
		for y in range(clo.y, chi.y + 1):
			for z in range(clo.z, chi.z + 1):
				var cell: Variant = _grid.get(Vector3i(x, y, z))
				if cell == null:
					continue
				for index in cell:
					if _query_marks[index] != _query_id:
						_query_marks[index] = _query_id
						out.append(index)
	return out


static func _cell(p: Vector3) -> Vector3i:
	return Vector3i(floori(p.x / GRID_CELL), floori(p.y / GRID_CELL), floori(p.z / GRID_CELL))


static func _make_brush(planes: Array[Plane]) -> Brush:
	var count := planes.size()
	if count < 4:
		return null

	# Brush corners are the intersections of every plane triple that lie inside
	# all planes. Done in double precision: Plane/Vector3 math is 32-bit and
	# loses corners of long brushes far from the origin.
	var verts := PackedVector3Array()
	for i in count:
		for j in range(i + 1, count):
			for k in range(j + 1, count):
				var hit: Variant = _intersect(planes[i], planes[j], planes[k])
				if hit == null:
					continue
				var v: Array = hit
				var inside := true
				for p in planes:
					if _distance(p, v) > VERTEX_EPSILON:
						inside = false
						break
				var corner := Vector3(v[0], v[1], v[2])
				if inside and not _has_point(verts, corner):
					verts.append(corner)
	if verts.size() < 4:
		return null

	var brush := Brush.new()
	brush.mins = verts[0]
	brush.maxs = verts[0]
	for v in verts:
		brush.mins = brush.mins.min(v)
		brush.maxs = brush.maxs.max(v)
	for p in planes:
		if not _has_normal(brush.normals, p.normal):
			brush.normals.append(p.normal)
			brush.dists.append(p.d)

	# Axial bevels.
	for axis in 3:
		for sign in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[axis] = sign
			if not _has_normal(brush.normals, n):
				brush.normals.append(n)
				brush.dists.append(brush.maxs[axis] if sign > 0.0 else -brush.mins[axis])

	# Edge bevels: for every brush edge, planes containing the edge and an axis
	# that every vertex lies behind.
	for i in count:
		for j in range(i + 1, count):
			var on_edge := PackedVector3Array()
			for v in verts:
				if absf(planes[i].distance_to(v)) < VERTEX_EPSILON and absf(planes[j].distance_to(v)) < VERTEX_EPSILON:
					on_edge.append(v)
			if on_edge.size() < 2:
				continue
			var edge := on_edge[1] - on_edge[0]
			if edge.length() < 0.5:
				continue
			edge = edge.normalized()
			for axis in 3:
				for sign in [-1.0, 1.0]:
					var a := Vector3.ZERO
					a[axis] = sign
					var n := edge.cross(a)
					if n.length() < 0.5:
						continue
					n = n.normalized()
					if _has_normal(brush.normals, n):
						continue
					var d := n.dot(on_edge[0])
					var behind := true
					for v in verts:
						if n.dot(v) - d > BEVEL_EPSILON:
							behind = false
							break
					if behind:
						brush.normals.append(n)
						brush.dists.append(d)
	return brush


## Intersection of three planes as [x, y, z] doubles, or null if they don't meet at a point.
static func _intersect(a: Plane, b: Plane, c: Plane) -> Variant:
	var ax := float(a.normal.x)
	var ay := float(a.normal.y)
	var az := float(a.normal.z)
	var bx := float(b.normal.x)
	var by := float(b.normal.y)
	var bz := float(b.normal.z)
	var cx := float(c.normal.x)
	var cy := float(c.normal.y)
	var cz := float(c.normal.z)
	# Cross products b x c, c x a, a x b.
	var bc_x := by * cz - bz * cy
	var bc_y := bz * cx - bx * cz
	var bc_z := bx * cy - by * cx
	var ca_x := cy * az - cz * ay
	var ca_y := cz * ax - cx * az
	var ca_z := cx * ay - cy * ax
	var ab_x := ay * bz - az * by
	var ab_y := az * bx - ax * bz
	var ab_z := ax * by - ay * bx
	var det := ax * bc_x + ay * bc_y + az * bc_z
	if absf(det) < 1e-9:
		return null
	var ad := float(a.d)
	var bd := float(b.d)
	var cd := float(c.d)
	return [(ad * bc_x + bd * ca_x + cd * ab_x) / det,
		(ad * bc_y + bd * ca_y + cd * ab_y) / det,
		(ad * bc_z + bd * ca_z + cd * ab_z) / det]


static func _distance(p: Plane, v: Array) -> float:
	return float(p.normal.x) * v[0] + float(p.normal.y) * v[1] + float(p.normal.z) * v[2] - float(p.d)


static func _has_point(points: PackedVector3Array, p: Vector3) -> bool:
	for q in points:
		if q.distance_squared_to(p) < VERTEX_EPSILON * VERTEX_EPSILON:
			return true
	return false


static func _has_normal(normals: PackedVector3Array, n: Vector3) -> bool:
	for m in normals:
		if m.dot(n) > 0.99999:
			return true
	return false
