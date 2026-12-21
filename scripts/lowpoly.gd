extends RefCounted
# สร้างโมเดล Low-Poly (flat shading + vertex color) ด้วยโค้ดทั้งหมด ไม่ต้องใช้ไฟล์ asset

const Defs = preload("res://scripts/defs.gd")


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, out: Vector3) -> void:
	var p := [a, b, c, d]
	if (b - a).cross(c - a).dot(out) > 0.0:
		p = [d, c, b, a]   # Godot: หน้าหน้า = ตามเข็มนาฬิกา
	var nrm: Vector3 = -(p[1] - p[0]).cross(p[2] - p[0]).normalized()
	for k in [0, 1, 2, 0, 2, 3]:
		st.set_color(col)
		st.set_normal(nrm)
		st.add_vertex(p[k])


static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, col: Color, out: Vector3) -> void:
	var p := [a, b, c]
	if (b - a).cross(c - a).dot(out) > 0.0:
		p = [c, b, a]
	var nrm: Vector3 = -(p[1] - p[0]).cross(p[2] - p[0]).normalized()
	for k in 3:
		st.set_color(col)
		st.set_normal(nrm)
		st.add_vertex(p[k])


static func box(st: SurfaceTool, c: Vector3, s: Vector3, col: Color) -> void:
	var h := s * 0.5
	var x0 := c.x - h.x; var x1 := c.x + h.x
	var y0 := c.y - h.y; var y1 := c.y + h.y
	var z0 := c.z - h.z; var z1 := c.z + h.z
	var p000 := Vector3(x0, y0, z0); var p100 := Vector3(x1, y0, z0)
	var p010 := Vector3(x0, y1, z0); var p110 := Vector3(x1, y1, z0)
	var p001 := Vector3(x0, y0, z1); var p101 := Vector3(x1, y0, z1)
	var p011 := Vector3(x0, y1, z1); var p111 := Vector3(x1, y1, z1)
	_quad(st, p100, p110, p111, p101, col, Vector3.RIGHT)
	_quad(st, p000, p010, p011, p001, col, Vector3.LEFT)
	_quad(st, p010, p110, p111, p011, col, Vector3.UP)
	_quad(st, p001, p101, p111, p011, col, Vector3.BACK)
	_quad(st, p000, p100, p110, p010, col, Vector3.FORWARD)


# พีระมิดฐานสี่เหลี่ยม (ใช้ทำหลังคา/กองขยะ) base = จุดกลางฐาน
static func pyramid(st: SurfaceTool, base: Vector3, sx: float, sz: float, height: float, col: Color) -> void:
	var hx := sx * 0.5
	var hz := sz * 0.5
	var a := base + Vector3(-hx, 0, -hz)
	var b := base + Vector3(hx, 0, -hz)
	var c := base + Vector3(hx, 0, hz)
	var d := base + Vector3(-hx, 0, hz)
	var apex := base + Vector3(0, height, 0)
	var corners := [a, b, c, d]
	for k in 4:
		var p: Vector3 = corners[k]
		var q: Vector3 = corners[(k + 1) % 4]
		var out := ((p + q) * 0.5 - base) + Vector3(0, 0.3, 0)
		_tri(st, p, q, apex, col, out)


# แผ่นวงแหวนโค้ง (ส่วนของวงกลมรอบ pivot) ใช้ทำถนนโค้ง
static func _arc_ring(st: SurfaceTool, pivot: Vector3, r0: float, r1: float, a0: float, a1: float, y: float, col: Color, segs: int = 6) -> void:
	for k in segs:
		var t0 := lerpf(a0, a1, float(k) / segs)
		var t1 := lerpf(a0, a1, float(k + 1) / segs)
		var d0 := Vector3(cos(t0), 0, sin(t0))
		var d1 := Vector3(cos(t1), 0, sin(t1))
		var yy := Vector3(0, y, 0)
		_quad(st, pivot + d0 * r0 + yy, pivot + d0 * r1 + yy, pivot + d1 * r1 + yy, pivot + d1 * r0 + yy, col, Vector3.UP)


# ถนนทุกแบบใช้ mask เพื่อดูว่าต่อกับช่องข้างเคียงด้านไหน: bit0=N(-z) bit1=E(+x) bit2=S(+z) bit3=W(-x)
static func _road_curve(st: SurfaceTool, mask: int) -> void:
	var asph := Color(0.30, 0.31, 0.36)
	var curb := Color(0.86, 0.86, 0.80)
	var w := 0.46
	var n := (mask & 1) != 0
	var e := (mask & 2) != 0
	var s := (mask & 4) != 0
	var wv := (mask & 8) != 0
	var nb := int(n) + int(e) + int(s) + int(wv)
	if nb == 2 and (n != s) and (e != wv):
		# มุมโค้ง: วงแหวนรอบมุมช่อง รัศมีกลาง 0.5
		var sx := 1.0 if e else -1.0
		var sz := 1.0 if s else -1.0
		var pivot := Vector3(sx * 0.5, 0, sz * 0.5)
		var a0 := atan2(-sz * 0.5, 0.0)
		var a1 := atan2(0.0, -sx * 0.5)
		var dl := wrapf(a1 - a0, -PI, PI)
		_arc_ring(st, pivot, 0.5 - w * 0.5 - 0.03, 0.5 - w * 0.5, a0, a0 + dl, 0.07, curb)
		_arc_ring(st, pivot, 0.5 + w * 0.5, 0.5 + w * 0.5 + 0.03, a0, a0 + dl, 0.07, curb)
		_arc_ring(st, pivot, 0.5 - w * 0.5, 0.5 + w * 0.5, a0, a0 + dl, 0.065, asph, 7)
		_arc_ring(st, pivot, 0.495, 0.505, a0, a0 + dl, 0.072, Color(0.95, 0.85, 0.3), 7)
		box(st, Vector3(sx * 0.4, 0.07, sz * 0.4), Vector3(0.12, 0.12, 0.12), Color(0.36, 0.62, 0.34))   # ต้นไม้ในโค้ง
		pyramid(st, Vector3(sx * 0.4, 0.13, sz * 0.4), 0.2, 0.2, 0.22, Color(0.2, 0.5, 0.28))
		return
	if (n and s and not e and not wv) or (e and wv and not n and not s):
		var along := Vector3(w, 0.06, 1.0) if n else Vector3(1.0, 0.06, w)
		box(st, Vector3(0, 0.03, 0), along, asph)
		var cs := Vector3(w + 0.06, 0.065, 1.0) if n else Vector3(1.0, 0.065, w + 0.06)
		box(st, Vector3(0, 0.025, 0), cs, curb)
		for k in [-0.3, 0.0, 0.3]:
			var dp := Vector3(0.03, 0.01, 0.14) if n else Vector3(0.14, 0.01, 0.03)
			box(st, Vector3(0, 0.07, k) if n else Vector3(k, 0.07, 0), dp, Color(0.95, 0.85, 0.3))
		return
	var arms := [[n, Vector3(0, 0.03, -0.25), Vector3(w, 0.06, 0.5)], [e, Vector3(0.25, 0.03, 0), Vector3(0.5, 0.06, w)],
		[s, Vector3(0, 0.03, 0.25), Vector3(w, 0.06, 0.5)], [wv, Vector3(-0.25, 0.03, 0), Vector3(0.5, 0.06, w)]]
	for a in arms:
		if a[0]:
			box(st, a[1], a[2], asph)
	cylinder(st, Vector3(0, 0, 0), 0.3, 0.06, asph, 10)
	cylinder(st, Vector3(0, 0.06, 0), 0.07, 0.012, Color(0.95, 0.85, 0.3), 6)


static func _road_wide(st: SurfaceTool, mask: int, elevated: bool) -> void:
	var horiz := ((mask & 10) != 0) and ((mask & 5) == 0)
	var cross_ := ((mask & 10) != 0) and ((mask & 5) != 0)
	var asph := Color(0.22, 0.23, 0.27) if not elevated else Color(0.30, 0.31, 0.35)
	var yel := Color(0.96, 0.82, 0.22)
	var wht := Color(0.92, 0.92, 0.9)
	var dsz := Vector3(1.0, 0.06, 0.98) if horiz else Vector3(0.98, 0.06, 1.0)
	if not elevated:
		box(st, Vector3(0, 0.03, 0), dsz, asph)
		if cross_ or mask == 0:
			box(st, Vector3(0, 0.065, 0), Vector3(0.2, 0.012, 0.2), yel)
			return
		for sd in [-0.43, 0.43]:   # เส้นขอบทาง + ราวกันกระแทก
			box(st, Vector3(0, 0.07, sd) if horiz else Vector3(sd, 0.07, 0), Vector3(1.0, 0.012, 0.03) if horiz else Vector3(0.03, 0.012, 1.0), wht)
			box(st, Vector3(0, 0.12, sd * 1.09) if horiz else Vector3(sd * 1.09, 0.12, 0), Vector3(1.0, 0.07, 0.025) if horiz else Vector3(0.025, 0.07, 1.0), Color(0.70, 0.72, 0.76))
		for sd in [-0.025, 0.025]:   # เส้นเหลืองคู่กลางทาง
			box(st, Vector3(0, 0.07, sd) if horiz else Vector3(sd, 0.07, 0), Vector3(1.0, 0.012, 0.02) if horiz else Vector3(0.02, 0.012, 1.0), yel)
		for k in [-0.25, 0.25]:   # เส้นแบ่งเลนประ
			box(st, Vector3(k, 0.07, 0.2) if horiz else Vector3(0.2, 0.07, k), Vector3(0.18, 0.012, 0.015) if horiz else Vector3(0.015, 0.012, 0.18), wht)
			box(st, Vector3(k, 0.07, -0.2) if horiz else Vector3(-0.2, 0.07, k), Vector3(0.18, 0.012, 0.015) if horiz else Vector3(0.015, 0.012, 0.18), wht)
		return
	# ทางด่วนยกระดับ: แผ่นทางลอย + เสา + กำแพงกันตก
	var top := 0.34
	var deck := Vector3(1.0, 0.07, 0.86) if horiz else Vector3(0.86, 0.07, 1.0)
	if cross_ or mask == 0:
		deck = Vector3(0.9, 0.07, 0.9)
	box(st, Vector3(0, top - 0.035, 0), deck, asph)
	box(st, Vector3(0, top - 0.075, 0), deck * Vector3(0.96, 0.5, 0.96), Color(0.55, 0.56, 0.60))
	box(st, Vector3(0, (top - 0.07) * 0.5, 0), Vector3(0.12, top - 0.07, 0.12), Color(0.62, 0.63, 0.66))   # เสา
	if cross_ or mask == 0:
		box(st, Vector3(0, top + 0.002, 0), Vector3(0.2, 0.012, 0.2), yel)
		return
	for sd in [-0.4, 0.4]:
		box(st, Vector3(0, top + 0.03, sd) if horiz else Vector3(sd, top + 0.03, 0), Vector3(1.0, 0.06, 0.04) if horiz else Vector3(0.04, 0.06, 1.0), Color(0.72, 0.74, 0.78))
	for k in [-0.3, 0.0, 0.3]:
		box(st, Vector3(k, top + 0.002, 0) if horiz else Vector3(0, top + 0.002, k), Vector3(0.16, 0.012, 0.02) if horiz else Vector3(0.02, 0.012, 0.16), wht)
	for sd in [-0.4, 0.4]:   # โคมไฟข้างทาง
		box(st, Vector3(0.38, top + 0.12, sd * 0.97) if horiz else Vector3(sd * 0.97, top + 0.12, 0.38), Vector3(0.03, 0.15, 0.03), Color(0.3, 0.3, 0.33))


static func cylinder(st: SurfaceTool, base: Vector3, r: float, h: float, col: Color, sides: int = 6) -> void:
	var top := base + Vector3(0, h, 0)
	for k in sides:
		var a0 := TAU * k / sides
		var a1 := TAU * (k + 1) / sides
		var d0 := Vector3(cos(a0), 0, sin(a0)) * r
		var d1 := Vector3(cos(a1), 0, sin(a1)) * r
		var mid := (d0 + d1) * 0.5
		_quad(st, base + d0, base + d1, top + d1, top + d0, col, mid)
		_tri(st, top, top + d0, top + d1, col, Vector3.UP)


# kind: 0 = พื้นถ้ำใต้ดิน, 1 = พื้นดิน, 2 = เกาะลอยฟ้า
static func ground(n: int, kind: int = 1, terr: PackedByteArray = PackedByteArray()) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7 + kind
	for z in n:
		for x in n:
			var chk := 0.035 if (x + z) % 2 == 0 else 0.0   # ลายหมากรุกจางๆ ให้เห็นช่องกริด
			var col: Color
			if kind == 0:
				col = Color(0.27 + chk, 0.24 + chk, 0.22 + chk) * (0.92 + rng.randf() * 0.08)
			elif kind == 2:
				col = Color(0.66 + chk, 0.80 + chk, 0.72 + chk) * (0.95 + rng.randf() * 0.05)
			else:
				col = Color(0.24 + chk, 0.42 + chk + rng.randf() * 0.05, 0.20 + chk * 0.5)
			if kind == 4:
				col = Color(0.20 + chk * 1.4, 0.22 + chk * 1.4, 0.32 + chk * 1.6) * (0.96 + rng.randf() * 0.04)   # แผ่นโครงสถานีอวกาศ
			if kind == 3:
				col = Color(0.10 + chk, 0.30 + chk, 0.48 + chk) * (0.93 + rng.randf() * 0.1)   # พื้นทะเลลึก
			if kind == 3 and terr.size() == n * n and terr[z * n + x] == Defs.T_LAND:
				col = Color(0.36 + chk, 0.29 + chk, 0.2 + chk) * (0.92 + rng.randf() * 0.08)   # ใต้แผ่นดิน
			elif terr.size() == n * n and terr[z * n + x] == Defs.T_WATER:
				col = Color(0.13 + chk, 0.40 + chk, 0.70 + chk) * (0.93 + rng.randf() * 0.1)
			if terr.size() == n * n and terr[z * n + x] == Defs.T_LAND:
				continue   # ช่องที่ไม่ใช่โซนของชั้นนี้ (ใต้ดินใต้ผืนน้ำ / ใต้น้ำใต้แผ่นดิน)
			_quad(st, Vector3(x, 0, z), Vector3(x + 1, 0, z), Vector3(x + 1, 0, z + 1), Vector3(x, 0, z + 1), col, Vector3.UP)
			if kind == 1 and terr.size() == n * n and terr[z * n + x] == Defs.T_GRASS and rng.randf() < 0.24:
				var gp := Vector3(x + rng.randf_range(0.15, 0.85), 0, z + rng.randf_range(0.15, 0.85))
				var gr := rng.randf()
				if gr < 0.6:   # กอหญ้า
					var gc := col.lightened(0.18)
					gc.a = 1.0
					pyramid(st, gp, 0.1, 0.1, rng.randf_range(0.09, 0.16), gc)
					if rng.randf() < 0.4:
						pyramid(st, gp + Vector3(0.05, 0, 0.02), 0.07, 0.07, rng.randf_range(0.07, 0.12), gc.darkened(0.1))
				elif gr < 0.85:   # ดอกไม้ป่า
					box(st, gp + Vector3(0, 0.04, 0), Vector3(0.015, 0.08, 0.015), Color("#4d8f4a"))
					box(st, gp + Vector3(0, 0.09, 0), Vector3(0.05, 0.03, 0.05), [Color("#f6e27a"), Color("#f4f4f0"), Color("#e987b0"), Color("#b79af0")][rng.randi() % 4])
				else:   # ก้อนหินเล็ก
					pyramid(st, gp, 0.12, 0.1, 0.07, Color(0.55, 0.54, 0.52) * rng.randf_range(0.9, 1.1))
	# ฐานต้องต่ำกว่าพื้นเล็กน้อย ไม่งั้นหน้าบนซ้อนกับพื้น (z-fighting)
	var base_col := Color(0.45, 0.33, 0.24)
	if kind == 3:
		base_col = Color(0.07, 0.14, 0.22)
	elif kind == 0:
		base_col = Color(0.16, 0.14, 0.13)
	elif kind == 2:
		base_col = Color(0.85, 0.88, 0.92)
	elif kind == 4:
		base_col = Color(0.10, 0.11, 0.17)
	if kind != 3:   # ชั้นใต้น้ำใช้ฐานเดียวกับชั้นใต้ดิน (ระดับเดียวกัน)
		box(st, Vector3(n * 0.5, -0.32, n * 0.5), Vector3(n + 0.2, 0.6, n + 0.2), base_col)
	if kind == 2:
		# ใต้เกาะลอยฟ้า: ก้อนหินคว่ำเป็นพีระมิดกลับหัว
		var h := n * 0.22
		var apex := Vector3(n * 0.5, -0.62 - h, n * 0.5)
		var hw := n * 0.5 + 0.1
		var cs := [Vector3(n * 0.5 - hw, -0.62, n * 0.5 - hw), Vector3(n * 0.5 + hw, -0.62, n * 0.5 - hw),
			Vector3(n * 0.5 + hw, -0.62, n * 0.5 + hw), Vector3(n * 0.5 - hw, -0.62, n * 0.5 + hw)]
		for k in 4:
			var p: Vector3 = cs[k]
			var q: Vector3 = cs[(k + 1) % 4]
			var out := ((p + q) * 0.5 - Vector3(n * 0.5, -0.62, n * 0.5)) + Vector3(0, -0.5, 0)
			_tri(st, p, q, apex, Color(0.52, 0.47, 0.44) if k % 2 == 0 else Color(0.46, 0.42, 0.40), out)
	return st.commit()


# ต้นไม้ low-poly: ลำต้น + กรวยสองชั้น
static func _tree(st: SurfaceTool, p: Vector3, sc: float, rng: RandomNumberGenerator) -> void:
	var trunk := Color("#6b4a32") * rng.randf_range(0.85, 1.1)
	trunk.a = 1.0
	var g := Color(0.16 + rng.randf() * 0.08, 0.42 + rng.randf() * 0.14, 0.2 + rng.randf() * 0.06)
	var kind := rng.randi() % 6
	if kind == 5:   # ใบไม้ผลัดสี (ส้ม/เหลือง) ให้ป่าไม่เขียวจืดเป็นสีเดียว
		g = [Color(0.86, 0.52, 0.16), Color(0.9, 0.72, 0.2), Color(0.72, 0.3, 0.18)][rng.randi() % 3]
	if kind <= 2:   # สน 3 ชั้น
		box(st, p + Vector3(0, 0.07 * sc, 0), Vector3(0.07 * sc, 0.14 * sc, 0.07 * sc), trunk)
		pyramid(st, p + Vector3(0, 0.1 * sc, 0), 0.4 * sc, 0.4 * sc, 0.28 * sc, g.darkened(0.06))
		pyramid(st, p + Vector3(0, 0.25 * sc, 0), 0.3 * sc, 0.3 * sc, 0.26 * sc, g)
		pyramid(st, p + Vector3(0, 0.39 * sc, 0), 0.2 * sc, 0.2 * sc, 0.24 * sc, g.lightened(0.14))
	elif kind <= 4:   # ไม้ใบกว้าง: ลำต้นสูง + พุ่มกลม (สองกรวยประกบ)
		box(st, p + Vector3(0, 0.11 * sc, 0), Vector3(0.08 * sc, 0.22 * sc, 0.08 * sc), trunk)
		cone(st, p + Vector3(0, 0.2 * sc, 0), 0.22 * sc, 0.22 * sc, g, 6, true)
		cone(st, p + Vector3(0, 0.2 * sc, 0), 0.22 * sc, 0.15 * sc, g.darkened(0.12), 6, false)
	else:   # ต้นผลัดสี (พุ่มกลมเตี้ย)
		box(st, p + Vector3(0, 0.08 * sc, 0), Vector3(0.07 * sc, 0.16 * sc, 0.07 * sc), trunk)
		cone(st, p + Vector3(0, 0.14 * sc, 0), 0.2 * sc, 0.2 * sc, g, 6, true)
		cone(st, p + Vector3(0, 0.14 * sc, 0), 0.2 * sc, 0.13 * sc, g.darkened(0.15), 6, false)


# ภูมิประเทศทั้งชั้นรวมเป็นเมชเดียว: ต้นไม้ ภูเขา แหล่งแร่ (น้ำ = สีของพื้น)
# terr/types = ข้อมูลของชั้นนั้น (n*n) kind = ชั้น (0 ใต้ดิน) ผิวที่ 2 = ผลึกแร่เรืองแสง
static func terrain_mesh(terr: PackedByteArray, types: PackedInt32Array, n: int, kind: int, planted: PackedByteArray = PackedByteArray()) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var win := SurfaceTool.new()
	win.begin(Mesh.PRIMITIVE_TRIANGLES)
	var any := false
	var has_win := false
	var rng := RandomNumberGenerator.new()
	for z in n:
		for x in n:
			var i := z * n + x
			var tr := terr[i]
			if tr == Defs.T_GRASS or tr == Defs.T_WATER or tr == Defs.T_LAND:
				continue
			if types[i] != Defs.NONE:
				continue   # มีสิ่งก่อสร้างอยู่ (เช่นเหมืองบนแร่) ไม่ต้องวาดภูมิประเทศทับ
			rng.seed = x * 73856093 + z * 19349663 + kind * 83492791
			var c := Vector3(x + 0.5, 0, z + 0.5)
			any = true
			match tr:
				Defs.T_TREES:
					for k in 3:
						var p := c + Vector3(rng.randf_range(-0.28, 0.28), 0, rng.randf_range(-0.28, 0.28))
						_tree(st, p, rng.randf_range(0.8, 1.25), rng)
					if planted.size() == n * n and planted[i] == 1:
						# ต้นไม้ที่ผู้เล่นปลูก: มีดอกไม้ที่โคนต้น
						for k in 3:
							var fp := c + Vector3(rng.randf_range(-0.4, 0.4), 0.03, rng.randf_range(-0.4, 0.4))
							box(st, fp, Vector3(0.06, 0.06, 0.06), [Color("#f06292"), Color("#ffd54f"), Color("#fafafa")][k])
				Defs.T_MOUNTAIN:
					var h := rng.randf_range(0.7, 1.5)
					var rock := Color(0.46, 0.43, 0.41) * rng.randf_range(0.85, 1.1)
					rock.a = 1.0
					pyramid(st, c, 1.06, 1.06, h, rock)
					pyramid(st, c + Vector3(rng.randf_range(-0.2, 0.2), 0, rng.randf_range(-0.2, 0.2)), 0.6, 0.6, h * 0.55, rock.darkened(0.12))
					if h > 1.1:
						pyramid(st, c + Vector3(0, h * 0.66, 0), 1.06 * 0.34, 1.06 * 0.34, h * 0.34, Color(0.94, 0.96, 1.0))
					for k in 2:   # ก้อนหินกระจายที่เชิงเขา
						var bp := c + Vector3(rng.randf_range(-0.4, 0.4), 0, rng.randf_range(-0.4, 0.4))
						var bs := rng.randf_range(0.1, 0.2)
						pyramid(st, bp, bs * 1.6, bs * 1.4, bs * 1.1, rock.lightened(0.08))
				Defs.T_OIL:
					cylinder(st, c, 0.4, 0.05, Color(0.08, 0.07, 0.07), 8)
					cylinder(st, c + Vector3(0.1, 0.05, 0.05), 0.2, 0.03, Color(0.15, 0.12, 0.1), 7)
					for k in 3:
						cone(st, c + Vector3(rng.randf_range(-0.25, 0.25), 0.05, rng.randf_range(-0.25, 0.25)), 0.05, 0.12, Color(0.2, 0.17, 0.14), 5, true)
				Defs.T_GAS:
					cylinder(st, c, 0.38, 0.04, Color(0.45, 0.48, 0.4), 8)
					for k in 5:
						var bp := c + Vector3(rng.randf_range(-0.3, 0.3), 0.1 + rng.randf() * 0.5, rng.randf_range(-0.3, 0.3))
						box(win, bp, Vector3(0.09, 0.09, 0.09), Color.WHITE)
					has_win = true
				Defs.T_SCHOOL:
					for k in 4:
						var fp := c + Vector3(rng.randf_range(-0.3, 0.3), 0.25 + rng.randf() * 0.35, rng.randf_range(-0.3, 0.3))
						var fc: Color = [Color("#c9dbe8"), Color("#8fc4e0"), Color("#f2c86b"), Color("#e8a0a0")][k]
						box(st, fp, Vector3(0.16, 0.07, 0.06), fc)
						box(st, fp + Vector3(-0.11, 0, 0), Vector3(0.06, 0.1, 0.02), fc.darkened(0.15))
				Defs.T_ORE:
					if kind == 0 or kind == 3:
						box(st, c + Vector3(0, 0.05, 0), Vector3(0.8, 0.1, 0.8), Color(0.2, 0.18, 0.17))
						for k in 5:
							var ch := rng.randf_range(0.2, 0.55)
							box(win, c + Vector3(rng.randf_range(-0.28, 0.28), 0.1 + ch * 0.5, rng.randf_range(-0.28, 0.28)), Vector3(0.1, ch, 0.1), Color.WHITE)
					else:
						pyramid(st, c, 1.0, 1.0, rng.randf_range(0.5, 0.75), Color(0.37, 0.34, 0.33))
						for k in 4:
							var ch := rng.randf_range(0.15, 0.3)
							box(win, c + Vector3(rng.randf_range(-0.3, 0.3), 0.12 + ch * 0.5, rng.randf_range(-0.3, 0.3)), Vector3(0.09, ch, 0.09), Color.WHITE)
					has_win = true
	if not any:
		return null
	var mesh := st.commit()
	if has_win:
		win.commit(mesh)
	return mesh


# แถบสายไฟ/ท่อ: ริบบิ้นสองแผ่นตัดกัน (แนวนอน+แนวตั้ง) มองเห็นได้ทุกมุม
static func ribbon(st: SurfaceTool, a: Vector3, b: Vector3, w: float, col: Color) -> void:
	var d := b - a
	if d.length() < 0.01:
		return
	var p := d.cross(Vector3.UP).normalized() * w * 0.5
	var q := Vector3.UP * w * 0.5
	_quad(st, a - p, a + p, b + p, b - p, col, Vector3.UP)
	_quad(st, a - p, a + p, b + p, b - p, col, Vector3.DOWN)
	_quad(st, a - q, a + q, b + q, b - q, col, p)
	_quad(st, a - q, a + q, b + q, b - q, col, -p)


static func car(col: Color) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	box(st, Vector3(0, 0.06, 0), Vector3(0.15, 0.08, 0.3), col)
	box(st, Vector3(0, 0.125, -0.02), Vector3(0.12, 0.05, 0.14), col.lightened(0.35))
	return st.commit()


static func animal(col: Color) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	box(st, Vector3(0, 0.09, 0), Vector3(0.12, 0.09, 0.2), col)
	box(st, Vector3(0, 0.13, 0.12), Vector3(0.07, 0.07, 0.07), col)
	box(st, Vector3(0, 0.14, 0.158), Vector3(0.05, 0.03, 0.02), Color("#e8b4a8"))
	box(st, Vector3(-0.04, 0.03, 0.07), Vector3(0.025, 0.06, 0.025), Color("#3b2a20"))
	box(st, Vector3(0.04, 0.03, 0.07), Vector3(0.025, 0.06, 0.025), Color("#3b2a20"))
	box(st, Vector3(-0.04, 0.03, -0.07), Vector3(0.025, 0.06, 0.025), Color("#3b2a20"))
	box(st, Vector3(0.04, 0.03, -0.07), Vector3(0.025, 0.06, 0.025), Color("#3b2a20"))
	box(st, Vector3(0.0, 0.12, -0.02), Vector3(0.125, 0.05, 0.07), Color("#3b2a20") if col.v > 0.8 else col.lightened(0.5))
	return st.commit()


static func maglev() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 4:
		var z := -0.45 + 0.3 * k
		box(st, Vector3(0, 0.1, z), Vector3(0.2, 0.12, 0.27), Color("#f4f6f9"))
		box(st, Vector3(0, 0.1, z), Vector3(0.206, 0.03, 0.27), Color("#2fd0e0"))
		box(st, Vector3(0, 0.17, z), Vector3(0.16, 0.02, 0.25), Color("#dfe8f2"))
	box(st, Vector3(0, 0.09, 0.64), Vector3(0.16, 0.09, 0.08), Color("#f4f6f9"))
	return st.commit()


# กรวยปลายแหลมชี้ขึ้น (up=true) หรือชี้ลง (up=false) ใช้ทำหัวจรวดและเปลวไอพ่น
static func cone(st: SurfaceTool, base: Vector3, r: float, h: float, col: Color, sides: int = 8, up: bool = true) -> void:
	var apex := base + Vector3(0, h if up else -h, 0)
	for k in sides:
		var a0 := TAU * k / sides
		var a1 := TAU * (k + 1) / sides
		var p0 := base + Vector3(cos(a0), 0, sin(a0)) * r
		var p1 := base + Vector3(cos(a1), 0, sin(a1)) * r
		var mid := (p0 + p1) * 0.5 - base
		_tri(st, p0, p1, apex, col, mid + Vector3(0, 0.4 if up else -0.4, 0))


# จรวดที่อยู่อาศัย: ลำตัวกลม หัวแหลม ครีบสามด้าน ไอพ่นเรืองแสงใต้ฐาน (ลอยเหนือแท่นจอด)
static func _rocket(st: SurfaceTool, win: SurfaceTool, c: Vector3, r: float, h: float, body: Color, accent: Color) -> void:
	cylinder(st, c, r, h, body, 8)
	cone(st, c + Vector3(0, h, 0), r, h * 0.35, accent, 8, true)
	cylinder(st, c + Vector3(0, h * 0.62, 0), r * 1.04, h * 0.07, accent, 8)
	for k in 3:
		var a := TAU * k / 3.0 + 0.5
		var d := Vector3(cos(a), 0, sin(a))
		var fin_c := c + d * (r + 0.07) + Vector3(0, 0.1, 0)
		box(st, fin_c, Vector3(0.05 + absf(d.z) * 0.1, 0.22, 0.05 + absf(d.x) * 0.1), accent)
	for k in 4:
		var y := h * (0.2 + 0.2 * k)
		var a2 := 0.4 + k * 1.1
		box(win, c + Vector3(cos(a2), 0, sin(a2)) * (r + 0.005) + Vector3(0, y, 0), Vector3(0.06, 0.06, 0.06), Color.WHITE)
	# ไอพ่น (พื้นผิวเรืองแสง: ดับเมื่ออาคารไม่ทำงาน)
	cone(win, c, r * 0.8, 0.26, Color.WHITE, 8, false)


# เรือบรรทุกสินค้า (หัวเรือไปทาง +X)
static func ship() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	box(st, Vector3(0, 0.06, 0), Vector3(1.1, 0.14, 0.4), Color("#2f4a73"))
	box(st, Vector3(0.0, 0.14, 0), Vector3(1.1, 0.03, 0.4), Color("#c9453a"))
	pyramid(st, Vector3(0.62, 0.0, 0), 0.22, 0.4, 0.14, Color("#2f4a73"))
	box(st, Vector3(-0.38, 0.3, 0), Vector3(0.24, 0.26, 0.32), Color("#f1efe8"))
	box(st, Vector3(-0.38, 0.45, 0), Vector3(0.28, 0.04, 0.36), Color("#5b6678"))
	box(st, Vector3(-0.46, 0.55, 0), Vector3(0.05, 0.16, 0.05), Color("#d9d9d9"))
	var cc := [Color("#e86a5c"), Color("#3d86b8"), Color("#f2b84b"), Color("#5fb36a")]
	for k in 3:
		box(st, Vector3(-0.05 + 0.24 * k, 0.24, -0.09), Vector3(0.2, 0.12, 0.14), cc[k % 4])
		box(st, Vector3(-0.05 + 0.24 * k, 0.24, 0.09), Vector3(0.2, 0.12, 0.14), cc[(k + 2) % 4])
	return st.commit()


# เรือประมงลำเล็ก
static func boat() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	box(st, Vector3(0, 0.05, 0), Vector3(0.5, 0.1, 0.2), Color("#a8794a"))
	pyramid(st, Vector3(0.3, 0.0, 0), 0.12, 0.2, 0.1, Color("#a8794a"))
	box(st, Vector3(-0.12, 0.17, 0), Vector3(0.14, 0.14, 0.14), Color("#f1efe8"))
	box(st, Vector3(0.08, 0.3, 0), Vector3(0.02, 0.4, 0.02), Color("#6b4a32"))
	box(st, Vector3(0.08, 0.38, 0.06), Vector3(0.02, 0.22, 0.1), Color("#f4f1ea"))
	return st.commit()


# ---- เหตุการณ์แปลกประหลาด ----
# จานบิน: ตัวจาน โดมกระจก ไฟรอบขอบ
static func ufo() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	cylinder(st, Vector3(0, 0.0, 0), 1.0, 0.16, Color("#aeb7c4"), 10)
	cone(st, Vector3(0, 0.0, 0), 0.62, 0.22, Color("#6f7a8c"), 10, false)
	cone(st, Vector3(0, 0.16, 0), 0.5, 0.42, Color("#7fe3d4"), 10, true)
	cone(st, Vector3(0, 0.58, 0), 0.06, 0.18, Color("#e8ecf2"), 6, true)
	for k in 8:
		var a := TAU * float(k) / 8.0
		var col := Color("#ffd84a") if k % 2 == 0 else Color("#7dff8a")
		box(st, Vector3(cos(a) * 0.9, 0.09, sin(a) * 0.9), Vector3(0.12, 0.08, 0.12), col)
	return st.commit()


# แสงดูดของจานบิน (กรวยสูง 6 ฐานกว้างที่พื้น ใช้กับวัสดุโปร่งใส)
static func beam() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	cone(st, Vector3(0, -6.0, 0), 1.3, 6.0, Color(0.6, 1.0, 0.75, 1.0), 10, true)
	return st.commit()


# อุกกาบาต: ก้อนหินร้อนแดง หางไฟชี้ขึ้น (แกน +Y ย้อนทิศที่ตก)
static func meteor() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	cone(st, Vector3(0, 0.0, 0), 0.34, 0.4, Color("#8a4a2a"), 6, true)
	cone(st, Vector3(0, 0.0, 0), 0.34, 0.34, Color("#5a3220"), 6, false)
	cone(st, Vector3(0, 0.4, 0), 0.4, 1.8, Color("#ff7a1c"), 6, true)
	cone(st, Vector3(0, 0.4, 0), 0.24, 2.8, Color("#ffd24a"), 6, true)
	return st.commit()


# หนวดสัตว์ประหลาดใต้ทะเล: ท่อนทรงกระบอกเรียวโค้งงอ
static func tentacles() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var offs := [Vector2(-0.45, -0.2), Vector2(0.4, -0.3), Vector2(0.0, 0.45), Vector2(-0.1, -0.55)]
	for j in offs.size():
		var o: Vector2 = offs[j]
		var bend := 1.0 if j % 2 == 0 else -1.0
		for s in 7:
			var f := float(s) / 6.0
			var r := lerpf(0.2, 0.05, f)
			var x := o.x + bend * f * f * 0.5
			var col := Color("#8a3fb0") if s % 2 == 0 else Color("#a456cc")
			cylinder(st, Vector3(x, 0.45 * s, o.y), r, 0.46, col, 6)
			if s < 6:
				box(st, Vector3(x + r * 0.9, 0.45 * s + 0.2, o.y), Vector3(0.06, 0.06, 0.06), Color("#f6c3e8"))
		cone(st, Vector3(o.x + bend * 0.5, 2.7, o.y), 0.05, 0.3, Color("#8a3fb0"), 6, true)
	return st.commit()


# แสงเหนือ: ริบบิ้นแสงเขียว-ม่วงโค้งเป็นลอน (ใช้กับวัสดุโปร่งใส)
static func aurora() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for band in 3:
		for s in 26:
			var x := -13.0 + s
			var z := -4.0 + band * 4.0 + sin(float(s) * 0.45 + band) * 1.6
			box(st, Vector3(x, 0.0, z), Vector3(1.0, 2.4, 0.08), Color(0.3, 1.0, 0.55, 0.32))
			box(st, Vector3(x, 2.0, z + 0.2), Vector3(1.0, 2.0, 0.08), Color(0.6, 0.4, 1.0, 0.22))
			box(st, Vector3(x, 3.6, z + 0.4), Vector3(1.0, 1.2, 0.08), Color(0.9, 0.6, 1.0, 0.12))
	return st.commit()


# วาฬเป็นมิตร: ลำตัวต่อเป็นท่อน หางสองแฉก (หัวไปทาง +X)
static func whale() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := [[1.8, 0.95, 0.9], [1.0, 1.1, 1.05], [0.0, 1.1, 1.05], [-1.0, 0.9, 0.85], [-1.8, 0.65, 0.6], [-2.5, 0.4, 0.4]]
	for e in segs:
		box(st, Vector3(e[0], 0.0, 0.0), Vector3(0.95, e[1], e[2]), Color("#5d7a9a"))
		box(st, Vector3(e[0], -e[1] * 0.28, 0.0), Vector3(0.96, e[1] * 0.45, e[2] * 0.9), Color("#cfdceb"))
	box(st, Vector3(-3.0, 0.25, 0.4), Vector3(0.6, 0.12, 0.7), Color("#4a6684"))
	box(st, Vector3(-3.0, 0.25, -0.4), Vector3(0.6, 0.12, 0.7), Color("#4a6684"))
	box(st, Vector3(0.6, -0.5, 0.7), Vector3(0.8, 0.1, 0.4), Color("#4a6684"))
	box(st, Vector3(0.6, -0.5, -0.7), Vector3(0.8, 0.1, 0.4), Color("#4a6684"))
	box(st, Vector3(2.2, 0.2, 0.5), Vector3(0.12, 0.12, 0.04), Color.WHITE)
	box(st, Vector3(2.2, 0.2, -0.5), Vector3(0.12, 0.12, 0.04), Color.WHITE)
	return st.commit()


# ดาวหาง: หัวเรืองแสง หางชี้ขึ้น (แกน +Y ย้อนทิศเคลื่อนที่)
static func comet() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	cone(st, Vector3(0, 0.0, 0), 0.5, 0.5, Color("#f4fbff"), 6, true)
	cone(st, Vector3(0, 0.0, 0), 0.5, 0.5, Color("#cfe9ff"), 6, false)
	cone(st, Vector3(0, 0.5, 0), 0.62, 7.0, Color("#7fd0ff"), 6, true)
	cone(st, Vector3(0, 0.5, 0), 0.34, 11.0, Color("#d8f2ff"), 6, true)
	return st.commit()


# วงพืชปริศนา: วงแหวนซ้อนบนพื้นหญ้า
static func cropcircle() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	cylinder(st, Vector3(0, 0.02, 0), 2.1, 0.02, Color("#c9d86a"), 12)
	cylinder(st, Vector3(0, 0.04, 0), 1.8, 0.02, Color("#4f8a38"), 12)
	cylinder(st, Vector3(0, 0.06, 0), 1.45, 0.02, Color("#c9d86a"), 12)
	cylinder(st, Vector3(0, 0.08, 0), 1.15, 0.02, Color("#4f8a38"), 12)
	cylinder(st, Vector3(0, 0.10, 0), 0.6, 0.02, Color("#e8ef9a"), 12)
	return st.commit()


# ของที่ตกลงมาจากฟ้า: ปลา หรือเหรียญทอง
static func pickup(kind: String) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if kind == "fish":
		box(st, Vector3(0, 0.0, 0), Vector3(0.4, 0.16, 0.12), Color("#7fb6e8"))
		pyramid(st, Vector3(0.22, -0.06, 0), 0.2, 0.2, 0.0, Color("#4f8ad0")) if false else null
		box(st, Vector3(0.26, 0.0, 0), Vector3(0.1, 0.22, 0.05), Color("#4f8ad0"))
		box(st, Vector3(-0.14, 0.03, 0.065), Vector3(0.05, 0.05, 0.02), Color.WHITE)
	else:
		cylinder(st, Vector3(0, -0.02, 0), 0.2, 0.05, Color("#ffd23a"), 8)
		cylinder(st, Vector3(0, 0.03, 0), 0.12, 0.02, Color("#ffeb8a"), 8)
	return st.commit()


# ซากอาคาร: เศษปูนและผนังไหม้
static func ruin(seed_value: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	box(st, Vector3(0, 0.03, 0), Vector3(0.9, 0.06, 0.9), Color(0.18, 0.17, 0.17))
	for k in 7:
		var h := rng.randf_range(0.1, 0.42)
		var sz := Vector3(rng.randf_range(0.14, 0.3), h, rng.randf_range(0.14, 0.3))
		var c := Vector3(rng.randf_range(-0.3, 0.3), 0.06 + h * 0.5, rng.randf_range(-0.3, 0.3))
		var g := rng.randf_range(0.25, 0.5)
		box(st, c, sz, Color(g, g * 0.95, g * 0.9))
	box(st, Vector3(0.12, 0.3, -0.1), Vector3(0.05, 0.5, 0.05), Color(0.1, 0.1, 0.1))
	return st.commit()


static func flame() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	cone(st, Vector3(0, 0.0, 0), 0.3, 0.7, Color("#ff7a1a"), 6, true)
	cone(st, Vector3(0.08, 0.0, 0.05), 0.17, 0.5, Color("#ffd23a"), 5, true)
	cone(st, Vector3(-0.15, 0.0, -0.08), 0.12, 0.38, Color("#ff5a1a"), 5, true)
	return st.commit()


static func floodpad() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	box(st, Vector3(0, 0.07, 0), Vector3(0.98, 0.14, 0.98), Color(0.25, 0.55, 0.9))
	box(st, Vector3(0, 0.15, 0), Vector3(0.7, 0.02, 0.7), Color(0.55, 0.8, 1.0))
	return st.commit()


static func person(col: Color) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	box(st, Vector3(0, 0.05, 0), Vector3(0.07, 0.1, 0.05), Color("#3a3f55"))
	box(st, Vector3(0, 0.15, 0), Vector3(0.1, 0.1, 0.06), col)
	box(st, Vector3(0, 0.235, 0), Vector3(0.06, 0.06, 0.06), Color("#f0c8a0"))
	box(st, Vector3(0, 0.272, 0), Vector3(0.066, 0.02, 0.066), Color("#3b2a20"))
	return st.commit()


# ท่อแคปซูลทางเดินบนสถานีอวกาศ (โดมใส) mask: 1 = เหนือ(z-), 2 = ตะวันออก(x+), 4 = ใต้(z+), 8 = ตะวันตก(x-)
static func capsule(mask: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var win := SurfaceTool.new()
	win.begin(Mesh.PRIMITIVE_TRIANGLES)
	var glass := Color(0.40, 0.74, 0.95)
	var frame := Color(0.93, 0.95, 0.99)
	var floor_c := Color(0.30, 0.33, 0.42)
	box(st, Vector3(0, 0.02, 0), Vector3(0.64, 0.04, 0.64), floor_c)
	cylinder(st, Vector3(0, 0.04, 0), 0.33, 0.2, glass, 8)
	cone(st, Vector3(0, 0.24, 0), 0.33, 0.16, frame, 8, true)
	cylinder(win, Vector3(0, 0.12, 0), 0.335, 0.05, Color.WHITE, 8)
	var dirs := [Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(-1, 0, 0)]
	for d in 4:
		if (mask & (1 << d)) == 0:
			continue
		var dir: Vector3 = dirs[d]
		var along := Vector3(absf(dir.x), 0, absf(dir.z))
		var perp := Vector3(absf(dir.z), 0, absf(dir.x))
		var mid := dir * 0.42
		box(st, mid + Vector3(0, 0.02, 0), along * 0.3 + perp * 0.5 + Vector3(0, 0.04, 0), floor_c)
		for sgn in [-1.0, 1.0]:
			box(st, mid + perp * 0.26 * sgn + Vector3(0, 0.17, 0), along * 0.3 + perp * 0.03 + Vector3(0, 0.26, 0), glass)
			box(win, mid + perp * 0.277 * sgn + Vector3(0, 0.2, 0), along * 0.24 + perp * 0.012 + Vector3(0, 0.06, 0), Color.WHITE)
			box(st, dir * 0.5 + perp * 0.27 * sgn + Vector3(0, 0.17, 0), along * 0.04 + perp * 0.05 + Vector3(0, 0.28, 0), frame)
		box(st, mid + Vector3(0, 0.31, 0), along * 0.3 + perp * 0.56 + Vector3(0, 0.04, 0), frame)
	var mesh := st.commit()
	win.commit(mesh)
	return mesh


# ทางเดินลอยฟ้า (สะพานมีราวกันตก) ใช้ได้ทั้งคนและยาน mask เหมือน capsule
static func skywalk(mask: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var deck := Color(0.52, 0.56, 0.66)
	var rail := Color(0.92, 0.94, 0.98)
	var under := Color(0.34, 0.37, 0.46)
	box(st, Vector3(0, 0.03, 0), Vector3(0.62, 0.06, 0.62), deck)
	box(st, Vector3(0, -0.02, 0), Vector3(0.4, 0.05, 0.4), under)
	box(st, Vector3(0, 0.061, 0), Vector3(0.06, 0.004, 0.06), Color(1.0, 0.85, 0.35))
	var dirs := [Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(-1, 0, 0)]
	for d in 4:
		var dir: Vector3 = dirs[d]
		var along := Vector3(absf(dir.x), 0, absf(dir.z))
		var perp := Vector3(absf(dir.z), 0, absf(dir.x))
		if (mask & (1 << d)) != 0:
			box(st, dir * 0.42 + Vector3(0, 0.03, 0), along * 0.3 + perp * 0.62 + Vector3(0, 0.06, 0), deck)
			for sgn in [-1.0, 1.0]:
				box(st, dir * 0.42 + perp * 0.29 * sgn + Vector3(0, 0.13, 0), along * 0.3 + perp * 0.02 + Vector3(0, 0.03, 0), rail)
				box(st, dir * 0.5 + perp * 0.29 * sgn + Vector3(0, 0.11, 0), along * 0.03 + perp * 0.03 + Vector3(0, 0.1, 0), rail)
		else:
			box(st, dir * 0.29 + Vector3(0, 0.13, 0), along * 0.03 + perp * 0.62 + Vector3(0, 0.03, 0), rail)
			box(st, dir * 0.29 + perp * 0.29 + Vector3(0, 0.11, 0), Vector3(0.03, 0.1, 0.03), rail)
			box(st, dir * 0.29 - perp * 0.29 + Vector3(0, 0.11, 0), Vector3(0.03, 0.1, 0.03), rail)
	return st.commit()


# ยานอวกาศรับส่งผู้โดยสาร
static func shuttle() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	box(st, Vector3(0, 0, 0), Vector3(0.22, 0.2, 0.7), Color("#f2f4f8"))
	box(st, Vector3(0, 0.02, 0.36), Vector3(0.14, 0.12, 0.14), Color("#e86a5c"))
	box(st, Vector3(0, 0.07, 0.22), Vector3(0.16, 0.06, 0.2), Color("#4fc3f7"))
	box(st, Vector3(0.26, -0.03, -0.12), Vector3(0.34, 0.03, 0.26), Color("#c9ced8"))
	box(st, Vector3(-0.26, -0.03, -0.12), Vector3(0.34, 0.03, 0.26), Color("#c9ced8"))
	box(st, Vector3(0, 0.14, -0.26), Vector3(0.03, 0.16, 0.16), Color("#e86a5c"))
	box(st, Vector3(0, 0, -0.38), Vector3(0.14, 0.12, 0.06), Color("#ffb84d"))
	return st.commit()


# นักบินอวกาศ: ชุดสีขาว หมวกกระจกสีทอง กระเป๋าออกซิเจน
static func astronaut(accent: Color) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	box(st, Vector3(0, 0.07, 0), Vector3(0.07, 0.1, 0.05), Color("#f2f4f8"))
	box(st, Vector3(0, 0.15, 0), Vector3(0.09, 0.09, 0.06), Color("#f2f4f8"))
	box(st, Vector3(0, 0.2, 0.0), Vector3(0.08, 0.07, 0.07), Color("#f2f4f8"))
	box(st, Vector3(0, 0.2, 0.034), Vector3(0.06, 0.045, 0.012), Color("#e8b84a"))
	box(st, Vector3(0, 0.155, -0.045), Vector3(0.07, 0.09, 0.03), Color("#aeb6c4"))
	box(st, Vector3(0, 0.15, 0.032), Vector3(0.04, 0.03, 0.012), accent)
	return st.commit()


# ยานโพดลอยตัว (แทนรถยนต์บนสถานีอวกาศ)
static func pod(col: Color) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	box(st, Vector3(0, 0.07, 0), Vector3(0.16, 0.06, 0.32), col)
	box(st, Vector3(0, 0.115, -0.02), Vector3(0.12, 0.04, 0.16), Color("#9fd8ef"))
	box(st, Vector3(0, 0.03, 0), Vector3(0.1, 0.02, 0.26), Color("#5a6178"))
	box(st, Vector3(0, 0.012, 0), Vector3(0.08, 0.012, 0.2), Color("#7fd6ff"))
	return st.commit()


# ยานขนส่งสินค้าอวกาศ
static func hauler() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	box(st, Vector3(0, 0.1, 0.22), Vector3(0.17, 0.12, 0.16), Color("#f2c04a"))
	box(st, Vector3(0, 0.115, 0.3), Vector3(0.15, 0.05, 0.02), Color("#9fd8ef"))
	for k in 2:
		box(st, Vector3(0, 0.12, -0.04 - 0.22 * k), Vector3(0.2, 0.18, 0.2), [Color("#cfd3da"), Color("#e86a5c")][k])
	box(st, Vector3(0, 0.03, -0.1), Vector3(0.12, 0.02, 0.62), Color("#5a6178"))
	box(st, Vector3(0, 0.012, -0.1), Vector3(0.1, 0.012, 0.5), Color("#7fd6ff"))
	return st.commit()


static func bus() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	box(st, Vector3(0, 0.1, 0), Vector3(0.17, 0.15, 0.62), Color("#f2b84b"))
	box(st, Vector3(0, 0.125, 0), Vector3(0.178, 0.05, 0.5), Color("#4b5d78"))
	box(st, Vector3(0, 0.185, 0), Vector3(0.15, 0.02, 0.58), Color("#e6e9ef"))
	return st.commit()


static func truck() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	box(st, Vector3(0, 0.1, 0.2), Vector3(0.17, 0.14, 0.18), Color("#e86a5c"))
	box(st, Vector3(0, 0.12, 0.29), Vector3(0.15, 0.05, 0.02), Color("#4b5d78"))
	box(st, Vector3(0, 0.13, -0.1), Vector3(0.19, 0.19, 0.38), Color("#cfd3da"))
	return st.commit()


static func train() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 3:
		var z := -0.33 + 0.33 * k
		box(st, Vector3(0, 0.14, z), Vector3(0.22, 0.16, 0.3), Color("#3d86b8"))
		box(st, Vector3(0, 0.16, z), Vector3(0.226, 0.05, 0.25), Color("#e6eef6"))
		box(st, Vector3(0, 0.23, z), Vector3(0.18, 0.02, 0.26), Color("#e6e9ef"))
	box(st, Vector3(0, 0.14, 0.5), Vector3(0.2, 0.14, 0.04), Color("#d9534f"))
	return st.commit()


static func build(t: int, seed_value: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	# พื้นผิวที่ 2 = หน้าต่าง/โคมไฟ (เรืองแสงตอนกลางคืน)
	var win := SurfaceTool.new()
	win.begin(Mesh.PRIMITIVE_TRIANGLES)
	var has_win := false
	match t:
		Defs.ROAD:
			box(st, Vector3(0, 0.03, 0), Vector3(0.98, 0.06, 0.98), Color(0.34, 0.35, 0.40))
			box(st, Vector3(0, 0.065, 0), Vector3(0.12, 0.015, 0.12), Color(0.85, 0.85, 0.7))
			if rng.randi() % 3 == 0:
				box(st, Vector3(0.4, 0.14, 0.4), Vector3(0.03, 0.2, 0.03), Color(0.2, 0.2, 0.22))
				box(win, Vector3(0.4, 0.27, 0.4), Vector3(0.08, 0.05, 0.08), Color.WHITE)
				has_win = true
		Defs.LANE:   # ถนนลูกรัง: ดินแดงขรุขระ มีรอยล้อ ก้อนหินเล็กๆ
			var dirt := Color(0.58, 0.42, 0.27) * rng.randf_range(0.92, 1.08)
			dirt.a = 1.0
			box(st, Vector3(0, 0.02, 0), Vector3(0.98, 0.04, 0.98), dirt)
			for k in 3:
				box(st, Vector3(rng.randf_range(-0.35, 0.35), 0.045, rng.randf_range(-0.35, 0.35)), Vector3(rng.randf_range(0.14, 0.3), 0.012, rng.randf_range(0.1, 0.22)), dirt.darkened(0.14))
			for k in 4:
				var sp := Vector3(rng.randf_range(-0.4, 0.4), 0.05, rng.randf_range(-0.4, 0.4))
				pyramid(st, sp, 0.07, 0.06, 0.05, Color(0.62, 0.6, 0.57))
			box(st, Vector3(-0.2, 0.046, 0), Vector3(0.05, 0.008, 0.98), dirt.darkened(0.25))   # รอยล้อ
			box(st, Vector3(0.2, 0.046, 0), Vector3(0.05, 0.008, 0.98), dirt.darkened(0.25))
		Defs.CURVE:
			_road_curve(st, seed_value & 15)
		Defs.HIGHWAY:
			_road_wide(st, seed_value & 15, false)
		Defs.EXPRESSWAY:
			_road_wide(st, seed_value & 15, true)
		Defs.POLE:
			cylinder(st, Vector3(0, 0, 0), 0.04, 0.62, Color("#7a5a3a"), 5)
			box(st, Vector3(0, 0.6, 0), Vector3(0.26, 0.035, 0.05), Color("#5c4328"))
			box(st, Vector3(-0.1, 0.64, 0), Vector3(0.03, 0.05, 0.03), Color("#cfd4dc"))
			box(st, Vector3(0.1, 0.64, 0), Vector3(0.03, 0.05, 0.03), Color("#cfd4dc"))
		Defs.PIPE:
			cylinder(st, Vector3(0, 0, 0), 0.16, 0.05, Color("#6fa8cf"), 8)
			cylinder(st, Vector3(0, 0.05, 0), 0.09, 0.03, Color("#3f78a0"), 8)
		Defs.HOUSE:
			var walls := [Color("#f2e6c9"), Color("#f4c7a1"), Color("#cfe3d4"), Color("#e9d1e8")]
			var roofs := [Color("#c8553d"), Color("#8a4b3a"), Color("#5f7fa3"), Color("#6f8f5a"), Color("#a35d7e")]
			var h := 0.35 + 0.15 * rng.randi_range(0, 2)
			var wall: Color = walls[rng.randi() % walls.size()]
			var roof: Color = roofs[rng.randi() % roofs.size()]
			box(st, Vector3(0, h * 0.5, 0), Vector3(0.6, h, 0.55), wall)
			box(st, Vector3(0, 0.03, 0), Vector3(0.64, 0.06, 0.59), wall.darkened(0.25))   # ฐานราก
			pyramid(st, Vector3(0, h, 0), 0.78, 0.72, 0.3, roof)
			pyramid(st, Vector3(0, h - 0.02, 0), 0.84, 0.78, 0.04, roof.darkened(0.3))   # ชายคา
			box(st, Vector3(0.2, h + 0.16, -0.1), Vector3(0.09, 0.2, 0.09), Color("#8c5a4a"))   # ปล่องไฟ
			box(st, Vector3(0.2, h + 0.27, -0.1), Vector3(0.12, 0.03, 0.12), Color("#5d3d33"))
			box(st, Vector3(0, 0.11, 0.285), Vector3(0.16, 0.22, 0.02), Color("#f3eee0"))   # วงกบประตู
			box(st, Vector3(0, 0.1, 0.298), Vector3(0.11, 0.2, 0.02), Color("#6b4a32"))
			box(st, Vector3(0, 0.015, 0.36), Vector3(0.22, 0.03, 0.1), Color("#b9b4a8"))   # ขั้นบันได
			box(st, Vector3(-0.2, 0.06, 0.34), Vector3(0.12, 0.12, 0.1), Color("#3f8f4a"))   # พุ่มไม้หน้าบ้าน
			box(st, Vector3(0.2, 0.05, 0.34), Vector3(0.1, 0.1, 0.09), Color("#4da05a"))
			for sx in [-0.14, 0.14]:
				box(win, Vector3(sx, h * 0.55, 0.278), Vector3(0.1, 0.1, 0.02), Color.WHITE)
				box(st, Vector3(sx, h * 0.55 - 0.07, 0.285), Vector3(0.13, 0.02, 0.04), Color("#f3eee0"))   # ขอบหน้าต่าง
				box(st, Vector3(sx - 0.075, h * 0.55, 0.285), Vector3(0.02, 0.11, 0.025), Color("#5b6b7a"))   # บานเกล็ด
				box(st, Vector3(sx + 0.075, h * 0.55, 0.285), Vector3(0.02, 0.11, 0.025), Color("#5b6b7a"))
			has_win = true
		Defs.SHOP:
			box(st, Vector3(0, 0.25, 0), Vector3(0.84, 0.5, 0.7), Color("#9ec5e8"))
			box(st, Vector3(0, 0.515, 0), Vector3(0.88, 0.03, 0.74), Color("#4b5d78"))
			for k in 6:   # กันสาดลายทางสลับสี
				box(st, Vector3(-0.35 + 0.14 * k, 0.40, 0.4), Vector3(0.14, 0.06, 0.2), Color("#f2b84b") if k % 2 == 0 else Color("#fff6e0"))
			box(st, Vector3(0, 0.62, 0), Vector3(0.4, 0.18, 0.1), Color("#e86a5c"))   # ป้ายร้าน
			box(st, Vector3(0, 0.62, 0.055), Vector3(0.32, 0.1, 0.01), Color("#fff1e0"))
			box(st, Vector3(0, 0.15, 0.356), Vector3(0.14, 0.3, 0.02), Color("#4b5d78"))   # ประตูกลาง
			box(st, Vector3(0, 0.03, 0.46), Vector3(0.84, 0.06, 0.1), Color("#b9b4a8"))   # ทางเท้าหน้าร้าน
			box(st, Vector3(0.3, 0.57, -0.15), Vector3(0.2, 0.1, 0.2), Color("#c9ccd2"))   # หน่วยแอร์บนหลังคา
			box(st, Vector3(-0.36, 0.08, 0.45), Vector3(0.1, 0.1, 0.1), Color("#c8955a"))   # ลังสินค้า
			box(st, Vector3(-0.36, 0.17, 0.45), Vector3(0.08, 0.08, 0.08), Color("#d4a76a"))
			box(win, Vector3(-0.28, 0.24, 0.355), Vector3(0.22, 0.2, 0.02), Color.WHITE)
			box(win, Vector3(0.28, 0.24, 0.355), Vector3(0.22, 0.2, 0.02), Color.WHITE)
			has_win = true
		Defs.POWER:
			box(st, Vector3(0, 0.16, 0), Vector3(0.88, 0.32, 0.82), Color("#8d9099"))
			box(st, Vector3(-0.15, 0.4, 0.05), Vector3(0.4, 0.16, 0.5), Color("#a9adb8"))
			cylinder(st, Vector3(0.22, 0.32, -0.15), 0.09, 0.55, Color("#6e7078"))
			cylinder(st, Vector3(0.22, 0.32, 0.15), 0.09, 0.45, Color("#6e7078"))
			box(st, Vector3(0, 0.17, 0.42), Vector3(0.88, 0.06, 0.02), Color("#f2b84b"))
		Defs.WATER:
			cylinder(st, Vector3(0, 0, 0), 0.42, 0.1, Color("#9aa2ac"), 8)
			cylinder(st, Vector3(0, 0.1, 0), 0.3, 0.5, Color("#4aa3df"), 8)
			pyramid(st, Vector3(0, 0.6, 0), 0.62, 0.62, 0.18, Color("#2f7fb8"))
			box(st, Vector3(0.38, 0.12, 0), Vector3(0.2, 0.06, 0.1), Color("#6b7380"))
		Defs.LANDFILL:
			pyramid(st, Vector3(0, 0, 0), 0.92, 0.92, 0.38, Color("#7a5b3e"))
			pyramid(st, Vector3(0.2, 0, -0.2), 0.5, 0.5, 0.3, Color("#8a6a48"))
			for k in 5:
				var jc := Color.from_hsv(rng.randf(), 0.5, 0.9)
				box(st, Vector3(rng.randf_range(-0.3, 0.3), 0.3 + rng.randf() * 0.05, rng.randf_range(-0.3, 0.3)), Vector3(0.08, 0.05, 0.08), jc)
		Defs.LIFT:
			cylinder(st, Vector3(0, 0, 0), 0.4, 0.1, Color("#8d9099"), 8)
			cylinder(st, Vector3(0, 0.1, 0), 0.3, 0.9, Color("#6fb7b0"), 8)
			cylinder(st, Vector3(0, 1.0, 0), 0.36, 0.08, Color("#8d9099"), 8)
			box(win, Vector3(0, 0.55, 0), Vector3(0.1, 0.7, 0.62), Color.WHITE)
			box(win, Vector3(0, 0.55, 0), Vector3(0.62, 0.7, 0.1), Color.WHITE)
			has_win = true
		Defs.STATION:
			box(st, Vector3(0, 0.05, 0), Vector3(0.98, 0.1, 0.98), Color("#c9ced8"))
			for sx in [-0.38, 0.38]:
				for sz in [-0.38, 0.38]:
					box(st, Vector3(sx, 0.33, sz), Vector3(0.06, 0.46, 0.06), Color("#4b5d78"))
			box(st, Vector3(0, 0.6, 0), Vector3(0.92, 0.07, 0.92), Color("#3d86b8"))
			box(st, Vector3(0, 0.2, 0), Vector3(0.5, 0.2, 0.2), Color("#e9edf3"))
			box(win, Vector3(0, 0.72, 0), Vector3(0.5, 0.1, 0.1), Color.WHITE)
			has_win = true
		Defs.LUMBER:
			box(st, Vector3(0, 0.2, -0.1), Vector3(0.8, 0.4, 0.5), Color("#b07a4a"))
			pyramid(st, Vector3(0, 0.4, -0.1), 0.92, 0.62, 0.22, Color("#5c4328"))
			box(st, Vector3(0.25, 0.08, 0.32), Vector3(0.3, 0.16, 0.2), Color("#8a5a2b"))
			box(st, Vector3(0.25, 0.22, 0.32), Vector3(0.26, 0.12, 0.18), Color("#9a6a3b"))
			box(st, Vector3(-0.28, 0.1, 0.32), Vector3(0.22, 0.2, 0.22), Color("#7a5232"))
			box(st, Vector3(-0.28, 0.3, 0.32), Vector3(0.03, 0.2, 0.03), Color("#9ea3ad"))
			box(win, Vector3(0, 0.22, 0.16), Vector3(0.3, 0.12, 0.02), Color.WHITE)
			has_win = true
		Defs.FISHERY:
			box(st, Vector3(0, 0.15, 0), Vector3(0.95, 0.05, 0.6), Color("#a8794a"))
			for lx in [-0.4, 0.4]:
				for lz in [-0.25, 0.25]:
					box(st, Vector3(lx, 0.07, lz), Vector3(0.05, 0.14, 0.05), Color("#6b4a32"))
			box(st, Vector3(-0.2, 0.32, 0), Vector3(0.36, 0.28, 0.36), Color("#e6d8b8"))
			pyramid(st, Vector3(-0.2, 0.46, 0), 0.5, 0.5, 0.2, Color("#3d86b8"))
			box(st, Vector3(0.28, 0.2, 0.1), Vector3(0.3, 0.07, 0.16), Color("#d9534f"))
			box(st, Vector3(0.28, 0.34, 0.1), Vector3(0.025, 0.22, 0.025), Color("#cfd3da"))
			box(win, Vector3(-0.2, 0.33, 0.185), Vector3(0.14, 0.12, 0.02), Color.WHITE)
			has_win = true
		Defs.MINE:
			pyramid(st, Vector3(0, 0, -0.1), 0.98, 0.7, 0.55, Color("#6b6560"))
			box(st, Vector3(0, 0.17, 0.27), Vector3(0.4, 0.34, 0.06), Color("#15151a"))
			box(st, Vector3(-0.24, 0.18, 0.27), Vector3(0.06, 0.36, 0.08), Color("#7a5232"))
			box(st, Vector3(0.24, 0.18, 0.27), Vector3(0.06, 0.36, 0.08), Color("#7a5232"))
			box(st, Vector3(0, 0.37, 0.27), Vector3(0.56, 0.06, 0.08), Color("#7a5232"))
			box(st, Vector3(0.32, 0.38, -0.2), Vector3(0.08, 0.76, 0.08), Color("#5a5f6b"))
			box(st, Vector3(0.32, 0.78, -0.2), Vector3(0.22, 0.06, 0.1), Color("#5a5f6b"))
			box(st, Vector3(-0.3, 0.06, 0.38), Vector3(0.2, 0.1, 0.14), Color("#8d9099"))
			box(win, Vector3(0, 0.45, 0.31), Vector3(0.1, 0.07, 0.04), Color.WHITE)
			has_win = true
		Defs.SOLAR:
			box(st, Vector3(0, 0.05, 0), Vector3(0.9, 0.1, 0.9), Color("#9aa2ac"))
			for px in [-0.22, 0.22]:
				for pz in [-0.22, 0.22]:
					var c0 := Vector3(px, 0, pz)
					var a := c0 + Vector3(-0.2, 0.24, 0.2)
					var b := c0 + Vector3(0.2, 0.24, 0.2)
					var c := c0 + Vector3(0.2, 0.44, -0.2)
					var d := c0 + Vector3(-0.2, 0.44, -0.2)
					_quad(st, a, b, c, d, Color("#1f3f8a"), Vector3(0, 1, 0.9))
					_quad(st, a + Vector3(0, -0.01, 0), b + Vector3(0, -0.01, 0), c + Vector3(0, -0.01, 0), d + Vector3(0, -0.01, 0), Color("#cfd3da"), Vector3(0, -1, -0.9))
					box(st, c0 + Vector3(0, 0.12, 0), Vector3(0.04, 0.24, 0.04), Color("#8d9099"))
			box(st, Vector3(0, 0.12, 0.0), Vector3(0.03, 0.03, 0.9), Color("#2c5db3"))
		Defs.WASTEWATER:
			box(st, Vector3(0, 0.04, 0), Vector3(0.96, 0.08, 0.96), Color("#9ba3ad"))
			box(st, Vector3(0, 0.085, 0.25), Vector3(0.84, 0.02, 0.34), Color("#3f9aa8"))
			cylinder(st, Vector3(-0.22, 0.08, -0.22), 0.22, 0.26, Color("#6aa6a0"), 8)
			cylinder(st, Vector3(0.24, 0.08, -0.22), 0.18, 0.2, Color("#7fb8a0"), 8)
			box(st, Vector3(-0.22, 0.36, -0.22), Vector3(0.1, 0.06, 0.1), Color("#8d9099"))
			box(st, Vector3(0.0, 0.14, -0.05), Vector3(0.5, 0.05, 0.05), Color("#6fa8cf"))
			box(win, Vector3(0.24, 0.2, -0.22), Vector3(0.08, 0.06, 0.08), Color.WHITE)
			has_win = true
		Defs.PARK:
			box(st, Vector3(0, 0.02, 0), Vector3(0.98, 0.04, 0.98), Color("#7cc46a") * rng.randf_range(0.92, 1.05))
			box(st, Vector3(0, 0.045, 0), Vector3(0.12, 0.012, 0.98), Color("#e8dcc0"))
			box(st, Vector3(0, 0.046, 0), Vector3(0.98, 0.012, 0.12), Color("#e8dcc0"))
			cylinder(st, Vector3(0, 0.05, 0), 0.14, 0.06, Color("#cfd3da"), 8)
			cylinder(st, Vector3(0, 0.11, 0), 0.1, 0.01, Color("#4aa3df"), 8)
			for pos in [Vector3(-0.3, 0, -0.3), Vector3(0.3, 0, -0.3), Vector3(-0.3, 0, 0.3)]:
				_tree(st, pos, rng.randf_range(0.85, 1.15), rng)
			box(st, Vector3(0.3, 0.07, 0.3), Vector3(0.2, 0.03, 0.07), Color("#8a5a2b"))
			box(st, Vector3(0.3, 0.1, 0.34), Vector3(0.2, 0.06, 0.02), Color("#8a5a2b"))
		Defs.FARM:
			box(st, Vector3(0, 0.02, 0), Vector3(0.98, 0.04, 0.98), Color("#8fcf6f"))
			box(st, Vector3(-0.1, 0.17, -0.3), Vector3(0.55, 0.28, 0.32), Color("#c8553d"))
			pyramid(st, Vector3(-0.1, 0.31, -0.3), 0.64, 0.42, 0.2, Color("#7a3b2c"))
			box(st, Vector3(-0.1, 0.12, -0.135), Vector3(0.2, 0.18, 0.02), Color("#f2e6c9"))
			box(st, Vector3(0.28, 0.2, -0.32), Vector3(0.14, 0.4, 0.14), Color("#c8cdd6"))
			cylinder(st, Vector3(0.28, 0.4, -0.32), 0.09, 0.05, Color("#9aa2ac"), 6)
			for fx in range(-4, 5):
				box(st, Vector3(fx * 0.11, 0.07, 0.46), Vector3(0.03, 0.12, 0.03), Color("#8a5a2b"))
				box(st, Vector3(fx * 0.11, 0.07, -0.46), Vector3(0.03, 0.12, 0.03), Color("#8a5a2b"))
			for fz in range(-3, 4):
				box(st, Vector3(-0.46, 0.07, fz * 0.13), Vector3(0.03, 0.12, 0.03), Color("#8a5a2b"))
				box(st, Vector3(0.46, 0.07, fz * 0.13), Vector3(0.03, 0.12, 0.03), Color("#8a5a2b"))
			box(st, Vector3(0, 0.1, 0.46), Vector3(0.98, 0.025, 0.02), Color("#a8794a"))
			box(win, Vector3(-0.1, 0.22, -0.135), Vector3(0.12, 0.06, 0.02), Color.WHITE)
			has_win = true
		Defs.PORT:
			# ท่าเรือ: ดาดฟ้าไม้บนน้ำ เครนสีแดง ตู้คอนเทนเนอร์ เสาผูกเรือ
			box(st, Vector3(0, 0.06, 0), Vector3(0.98, 0.1, 0.98), Color("#8a6a45"))
			for k in 6:
				box(st, Vector3(-0.42 + 0.17 * k, 0.115, 0), Vector3(0.02, 0.012, 0.96), Color("#5b4630"))
			var pcc := [Color("#e86a5c"), Color("#3d86b8"), Color("#f2b84b"), Color("#5fb36a")]
			for k in 3:
				box(st, Vector3(0.28, 0.2 + 0.14 * (k % 2), -0.3 + 0.28 * k), Vector3(0.3, 0.13, 0.22), pcc[(k + rng.randi()) % 4])
			box(st, Vector3(-0.3, 0.45, -0.32), Vector3(0.07, 0.7, 0.07), Color("#e86a5c"))
			box(st, Vector3(-0.3, 0.78, -0.32), Vector3(0.07, 0.07, 0.7), Color("#e86a5c"))
			box(st, Vector3(-0.3, 0.7, 0.18), Vector3(0.03, 0.18, 0.03), Color("#444444"))
			for k in 4:
				cylinder(st, Vector3(-0.44 + 0.29 * k, 0.11, 0.44), 0.035, 0.09, Color("#2b2f38"), 6)
		Defs.EXPORT:
			box(st, Vector3(0, 0.03, 0), Vector3(0.98, 0.06, 0.98), Color("#7d838f"))
			box(st, Vector3(-0.15, 0.25, -0.22), Vector3(0.62, 0.38, 0.5), Color("#a9b4c4"))
			box(st, Vector3(-0.15, 0.46, -0.22), Vector3(0.66, 0.04, 0.54), Color("#5b6678"))
			var cc := [Color("#e86a5c"), Color("#3d86b8"), Color("#f2b84b"), Color("#5fb36a")]
			for k in 3:
				box(st, Vector3(0.3, 0.1 + 0.14 * (k % 2), -0.3 + 0.28 * k), Vector3(0.22, 0.12, 0.24), cc[(k + rng.randi()) % 4])
			box(st, Vector3(0.3, 0.52, 0.3), Vector3(0.05, 0.6, 0.05), Color("#e86a5c"))
			box(st, Vector3(0.0, 0.8, 0.3), Vector3(0.7, 0.05, 0.05), Color("#e86a5c"))
			box(win, Vector3(-0.15, 0.3, 0.04), Vector3(0.3, 0.1, 0.02), Color.WHITE)
			has_win = true
		Defs.MSTATION:
			for sx in [-0.4, 0.4]:
				for sz in [-0.4, 0.4]:
					box(st, Vector3(sx, 0.16, sz), Vector3(0.08, 0.32, 0.08), Color("#c9ced8"))
			box(st, Vector3(0, 0.34, 0), Vector3(0.98, 0.07, 0.98), Color("#eef2f7"))
			box(st, Vector3(0, 0.4, 0), Vector3(0.24, 0.05, 0.98), Color("#dfe6ee"))
			box(st, Vector3(0, 0.72, 0), Vector3(0.92, 0.05, 0.6), Color("#bfe3f5"))
			for sx in [-0.4, 0.4]:
				box(st, Vector3(sx, 0.55, -0.2), Vector3(0.04, 0.34, 0.04), Color("#8d9099"))
				box(st, Vector3(sx, 0.55, 0.2), Vector3(0.04, 0.34, 0.04), Color("#8d9099"))
			box(win, Vector3(0, 0.76, 0.31), Vector3(0.7, 0.04, 0.02), Color.WHITE)
			box(win, Vector3(0, 0.37, 0.0), Vector3(0.02, 0.02, 0.9), Color.WHITE)
			has_win = true
		Defs.MTRACK:
			var ax := seed_value != 2
			var az := seed_value != 1
			box(st, Vector3(0, 0.15, 0), Vector3(0.1, 0.3, 0.1), Color("#c9ced8"))
			if ax:
				box(st, Vector3(0, 0.34, 0), Vector3(0.98, 0.07, 0.24), Color("#eef2f7"))
				box(win, Vector3(0, 0.38, 0), Vector3(0.98, 0.015, 0.03), Color.WHITE)
				has_win = true
			if az:
				box(st, Vector3(0, 0.34, 0), Vector3(0.24, 0.07, 0.98), Color("#eef2f7"))
				box(win, Vector3(0, 0.38, 0), Vector3(0.03, 0.015, 0.98), Color.WHITE)
				has_win = true
		Defs.SEADOME:
			cylinder(st, Vector3(0, 0.0, 0), 0.44, 0.06, Color("#3d5a73"), 10)
			cone(st, Vector3(0, 0.06, 0), 0.4, 0.42, Color("#9fe3f2"), 10, true)
			cone(st, Vector3(0, 0.06, 0), 0.3, 0.3, Color("#f4f6f9"), 10, true)
			box(st, Vector3(0.34, 0.1, 0.0), Vector3(0.12, 0.12, 0.1), Color("#c9ced8"))
			for k in 4:
				var a := 0.5 + k * 1.6
				box(win, Vector3(cos(a), 0, sin(a)) * 0.26 + Vector3(0, 0.2, 0), Vector3(0.07, 0.08, 0.07), Color.WHITE)
			has_win = true
		Defs.TIDAL:
			cylinder(st, Vector3(0, 0.0, 0), 0.3, 0.05, Color("#3d5a73"), 8)
			cylinder(st, Vector3(0, 0.05, 0), 0.05, 0.5, Color("#c9ced8"), 6)
			for k in 3:
				var a := TAU * k / 3.0 + 0.4
				var d := Vector3(cos(a), 0, sin(a))
				box(st, Vector3(0, 0.55, 0) + d * 0.18, Vector3(0.06 + absf(d.x) * 0.3, 0.05, 0.06 + absf(d.z) * 0.3), Color("#2fa8d8"))
			cylinder(win, Vector3(0, 0.5, 0), 0.07, 0.07, Color.WHITE, 6)
			has_win = true
		Defs.SEAFARM:
			cylinder(st, Vector3(0, 0.0, 0), 0.46, 0.04, Color("#3d5a73"), 10)
			for k in 6:
				var a := TAU * k / 6.0
				box(st, Vector3(cos(a), 0, sin(a)) * 0.36 + Vector3(0, 0.13, 0), Vector3(0.04, 0.2, 0.04), Color("#8a5a2b"))
				for m in 3:
					var gx := Vector3(cos(a + 0.4), 0, sin(a + 0.4)) * (0.12 + m * 0.07) + Vector3(0, 0.06, 0)
					cone(st, gx, 0.05, 0.22 + 0.06 * m, Color("#2e9b5a"), 5, true)
			box(win, Vector3(0, 0.09, 0), Vector3(0.12, 0.05, 0.12), Color.WHITE)
			has_win = true
		Defs.DESAL:
			cylinder(st, Vector3(0, 0.0, 0), 0.46, 0.05, Color("#3d5a73"), 10)
			cylinder(st, Vector3(-0.12, 0.05, 0), 0.22, 0.4, Color("#9fe3f2"), 8)
			cylinder(st, Vector3(0.24, 0.05, 0.1), 0.13, 0.5, Color("#c9ced8"), 8)
			box(st, Vector3(0.05, 0.3, 0.34), Vector3(0.4, 0.05, 0.05), Color("#3a9bdc"))
			cylinder(win, Vector3(-0.12, 0.3, 0), 0.225, 0.05, Color.WHITE, 8)
			has_win = true
		Defs.OILRIG:
			cylinder(st, Vector3(0, 0.0, 0), 0.44, 0.05, Color("#2a3440"), 10)
			cylinder(st, Vector3(0, 0.05, 0), 0.2, 0.16, Color("#e8a23a"), 8)
			for k in 4:
				var a := TAU * k / 4.0 + 0.78
				box(st, Vector3(cos(a), 0, sin(a)) * 0.13 + Vector3(0, 0.46, 0), Vector3(0.03, 0.6, 0.03), Color("#c9ced8"))
			box(st, Vector3(0, 0.5, 0), Vector3(0.34, 0.03, 0.34), Color("#c9ced8"))
			box(st, Vector3(0, 0.78, 0), Vector3(0.2, 0.03, 0.2), Color("#e86a5c"))
			pyramid(st, Vector3(0, 0.8, 0), 0.2, 0.2, 0.18, Color("#e86a5c"))
			box(st, Vector3(0.3, 0.12, 0.0), Vector3(0.16, 0.12, 0.3), Color("#8a93a6"))
			box(win, Vector3(0.3, 0.14, 0.16), Vector3(0.1, 0.05, 0.01), Color.WHITE)
			box(win, Vector3(0, 0.07, 0.205), Vector3(0.14, 0.05, 0.01), Color.WHITE)
			has_win = true
		Defs.GASRIG:
			cylinder(st, Vector3(0, 0.0, 0), 0.44, 0.05, Color("#2a3440"), 10)
			cylinder(st, Vector3(-0.15, 0.05, -0.05), 0.2, 0.36, Color("#dfe6ee"), 8)
			cone(st, Vector3(-0.15, 0.41, -0.05), 0.2, 0.12, Color("#c9ced8"), 8, true)
			cylinder(st, Vector3(0.22, 0.05, 0.12), 0.1, 0.7, Color("#8a93a6"), 6)
			cone(st, Vector3(0.22, 0.75, 0.12), 0.06, 0.1, Color("#e86a3a"), 5, true)
			box(st, Vector3(0.04, 0.22, 0.16), Vector3(0.32, 0.04, 0.04), Color("#e8a23a"))
			box(win, Vector3(0.22, 0.88, 0.12), Vector3(0.07, 0.1, 0.07), Color.WHITE)
			box(win, Vector3(-0.15, 0.2, 0.15), Vector3(0.1, 0.05, 0.01), Color.WHITE)
			has_win = true
		Defs.DEEPFISH:
			cylinder(st, Vector3(0, 0.0, 0), 0.44, 0.04, Color("#2a3440"), 10)
			box(st, Vector3(0, 0.2, 0), Vector3(0.62, 0.2, 0.28), Color("#e8a23a"))
			box(st, Vector3(-0.35, 0.2, 0), Vector3(0.12, 0.14, 0.2), Color("#c06a2e"))
			box(st, Vector3(0.05, 0.34, 0), Vector3(0.14, 0.12, 0.14), Color("#e8a23a"))
			cone(st, Vector3(0.36, 0.2, 0), 0.1, 0.12, Color("#c9ced8"), 6, true)
			for k in 3:
				box(st, Vector3(-0.2 + 0.2 * k, 0.07, 0.3), Vector3(0.14, 0.12, 0.02), Color("#7fc3e8"))
			box(win, Vector3(0.15, 0.22, 0.145), Vector3(0.08, 0.06, 0.01), Color.WHITE)
			box(win, Vector3(0.05, 0.36, 0.075), Vector3(0.08, 0.05, 0.01), Color.WHITE)
			has_win = true
		Defs.FIRESTATION:
			box(st, Vector3(0, 0.03, 0), Vector3(0.96, 0.06, 0.96), Color("#7d838f"))
			box(st, Vector3(-0.08, 0.23, 0.05), Vector3(0.7, 0.34, 0.55), Color("#d8453b"))
			box(st, Vector3(-0.08, 0.41, 0.05), Vector3(0.74, 0.04, 0.59), Color("#f4f6f9"))
			box(st, Vector3(-0.08, 0.17, 0.335), Vector3(0.5, 0.22, 0.02), Color("#3d4250"))
			for k in 3:
				box(st, Vector3(-0.08, 0.1 + 0.07 * k, 0.345), Vector3(0.5, 0.015, 0.01), Color("#8a93a6"))
			box(st, Vector3(0.33, 0.35, -0.25), Vector3(0.18, 0.58, 0.18), Color("#c9ced8"))
			box(st, Vector3(0.33, 0.68, -0.25), Vector3(0.22, 0.05, 0.22), Color("#d8453b"))
			cylinder(win, Vector3(0.33, 0.7, -0.25), 0.05, 0.06, Color.WHITE, 6)
			box(win, Vector3(-0.08, 0.46, 0.05), Vector3(0.12, 0.04, 0.12), Color.WHITE)
			has_win = true
		Defs.SCHOOL:
			box(st, Vector3(0, 0.03, 0), Vector3(0.96, 0.06, 0.96), Color("#9aa3b2"))
			box(st, Vector3(0, 0.2, 0.08), Vector3(0.84, 0.28, 0.42), Color("#f0d27a"))
			box(st, Vector3(0, 0.36, 0.08), Vector3(0.88, 0.05, 0.46), Color("#c9553f"))
			box(st, Vector3(0, 0.33, -0.2), Vector3(0.22, 0.5, 0.22), Color("#f4e3a1"))
			pyramid(st, Vector3(0, 0.58, -0.2), 0.3, 0.3, 0.2, Color("#c9553f"))
			box(st, Vector3(0, 0.12, 0.3), Vector3(0.16, 0.2, 0.02), Color("#6b4a2f"))
			cylinder(st, Vector3(0.38, 0.06, 0.4), 0.015, 0.55, Color("#d9dde5"), 4)
			box(st, Vector3(0.45, 0.55, 0.4), Vector3(0.14, 0.08, 0.01), Color("#2fa8d8"))
			for k in 4:
				box(win, Vector3(-0.3 + 0.2 * k, 0.22, 0.295), Vector3(0.1, 0.1, 0.01), Color.WHITE)
			box(win, Vector3(0, 0.45, -0.088), Vector3(0.1, 0.1, 0.01), Color.WHITE)
			has_win = true
		Defs.UNIVERSITY:
			box(st, Vector3(0, 0.03, 0), Vector3(0.96, 0.06, 0.96), Color("#9aa3b2"))
			box(st, Vector3(0, 0.22, 0), Vector3(0.9, 0.32, 0.5), Color("#e9e2d2"))
			box(st, Vector3(0, 0.4, 0), Vector3(0.94, 0.04, 0.54), Color("#b9a98a"))
			for k in 5:
				cylinder(st, Vector3(-0.32 + 0.16 * k, 0.06, 0.3), 0.03, 0.34, Color("#f7f3e8"), 6)
			box(st, Vector3(0, 0.42, 0.3), Vector3(0.7, 0.05, 0.12), Color("#f7f3e8"))
			cylinder(st, Vector3(0, 0.42, -0.02), 0.2, 0.12, Color("#e9e2d2"), 8)
			cone(st, Vector3(0, 0.54, -0.02), 0.2, 0.26, Color("#3d9a8b"), 8, true)
			cylinder(st, Vector3(0, 0.78, -0.02), 0.012, 0.14, Color("#d9dde5"), 4)
			for k in 4:
				box(win, Vector3(-0.3 + 0.2 * k, 0.22, -0.255), Vector3(0.1, 0.12, 0.01), Color.WHITE)
			cylinder(win, Vector3(0, 0.46, 0.18), 0.04, 0.05, Color.WHITE, 6)
			has_win = true
		Defs.WARNCENTER:
			box(st, Vector3(0, 0.03, 0), Vector3(0.96, 0.06, 0.96), Color("#7d838f"))
			box(st, Vector3(0, 0.12, 0.2), Vector3(0.5, 0.12, 0.3), Color("#c9ced8"))
			cylinder(st, Vector3(0, 0.06, -0.08), 0.07, 0.7, Color("#f4f6f9"), 6)
			cone(st, Vector3(0, 0.62, -0.08), 0.2, 0.14, Color("#f2a93b"), 6, true)
			box(st, Vector3(0.12, 0.5, -0.08), Vector3(0.18, 0.04, 0.04), Color("#d8453b"))
			box(st, Vector3(-0.12, 0.5, -0.08), Vector3(0.18, 0.04, 0.04), Color("#d8453b"))
			cylinder(win, Vector3(0, 0.76, -0.08), 0.06, 0.07, Color.WHITE, 6)
			box(win, Vector3(0, 0.15, 0.355), Vector3(0.3, 0.05, 0.01), Color.WHITE)
			has_win = true
		Defs.BEACHRESORT:
			cylinder(st, Vector3(0, 0.0, 0), 0.5, 0.04, Color("#f0dca0"), 10)
			box(st, Vector3(-0.1, 0.2, -0.1), Vector3(0.5, 0.3, 0.3), Color("#fbf3e4"))
			box(st, Vector3(-0.1, 0.38, -0.1), Vector3(0.56, 0.05, 0.36), Color("#e86a5c"))
			box(st, Vector3(0.22, 0.045, 0.2), Vector3(0.28, 0.03, 0.2), Color("#4fc3f7"))
			for k in 2:
				var px := -0.3 + 0.5 * k
				cylinder(st, Vector3(px, 0.04, 0.3), 0.025, 0.3, Color("#8b6b4a"), 5)
				cone(st, Vector3(px, 0.3, 0.3), 0.14, 0.06, Color("#2fa84f"), 6, true)
			cone(st, Vector3(0.32, 0.12, -0.28), 0.12, 0.1, Color("#f2c04a"), 6, true)
			for k in 3:
				box(win, Vector3(-0.28 + 0.18 * k, 0.24, 0.06), Vector3(0.07, 0.09, 0.02), Color.WHITE)
			has_win = true
		Defs.SKIRESORT:
			cylinder(st, Vector3(0, 0.0, 0), 0.5, 0.04, Color("#f4f8ff"), 10)
			box(st, Vector3(-0.15, 0.18, -0.1), Vector3(0.4, 0.24, 0.32), Color("#8b5e3c"))
			pyramid(st, Vector3(-0.15, 0.3, -0.1), 0.52, 0.42, 0.22, Color("#c94a3a"))
			for k in 3:
				var a := TAU * k / 3.0
				cone(st, Vector3(0.28 * cos(a) + 0.12, 0.04, 0.28 * sin(a) + 0.1), 0.12, 0.34, Color("#2f6f4a"), 6, true)
			cylinder(st, Vector3(0.34, 0.04, -0.28), 0.025, 0.5, Color("#6a7080"), 5)
			box(st, Vector3(0.12, 0.5, -0.28), Vector3(0.5, 0.015, 0.015), Color("#2b2f3c"))
			box(st, Vector3(0.12, 0.44, -0.28), Vector3(0.08, 0.06, 0.06), Color("#e86a5c"))
			box(win, Vector3(-0.15, 0.2, 0.07), Vector3(0.1, 0.1, 0.02), Color.WHITE)
			has_win = true
		Defs.HYDRO:
			box(st, Vector3(0, 0.1, 0), Vector3(0.96, 0.22, 0.3), Color("#b8bcc4"))
			box(st, Vector3(0, 0.25, 0), Vector3(0.96, 0.05, 0.36), Color("#9096a0"))
			box(st, Vector3(0, 0.16, 0.2), Vector3(0.5, 0.14, 0.12), Color("#4fa3e0"))
			box(st, Vector3(-0.3, 0.38, 0), Vector3(0.22, 0.22, 0.24), Color("#6f7a8c"))
			cone(st, Vector3(-0.3, 0.49, 0), 0.16, 0.14, Color("#4a5468"), 6, true)
			box(st, Vector3(0.3, 0.38, 0), Vector3(0.05, 0.24, 0.05), Color("#6a7080"))
			box(st, Vector3(0.3, 0.52, 0), Vector3(0.24, 0.03, 0.03), Color("#6a7080"))
			box(win, Vector3(-0.3, 0.4, 0.125), Vector3(0.08, 0.08, 0.02), Color.WHITE)
			has_win = true
		Defs.CRYSTALCAVE:
			cylinder(st, Vector3(0, 0.0, 0), 0.5, 0.05, Color("#3a3430"), 10)
			pyramid(st, Vector3(0, 0.05, 0.05), 0.95, 0.8, 0.52, Color("#5c5048"))
			pyramid(st, Vector3(-0.28, 0.05, -0.22), 0.45, 0.45, 0.38, Color("#4a4038"))
			box(st, Vector3(0, 0.12, 0.34), Vector3(0.22, 0.2, 0.06), Color("#1a1512"))
			for k in 6:
				var ch := 0.2 + 0.1 * (k % 3)
				box(win, Vector3(-0.3 + 0.12 * k, 0.1 + ch * 0.5, -0.26 + 0.07 * (k % 2)), Vector3(0.07, ch, 0.07), Color.WHITE)
			has_win = true
		Defs.AQUARIUM:
			cylinder(st, Vector3(0, 0.0, 0), 0.5, 0.05, Color("#24527a"), 10)
			cylinder(st, Vector3(0, 0.05, 0), 0.4, 0.22, Color("#9fd8ef"), 10)
			cone(st, Vector3(0, 0.27, 0), 0.4, 0.3, Color("#bfe9f8"), 10, true)
			for k in 3:
				var a := TAU * k / 3.0
				box(st, Vector3(0.2 * cos(a), 0.14 + 0.05 * k, 0.2 * sin(a)), Vector3(0.1, 0.05, 0.05), Color("#ff9f43"))
				box(st, Vector3(0.2 * cos(a) - 0.07, 0.14 + 0.05 * k, 0.2 * sin(a)), Vector3(0.04, 0.06, 0.02), Color("#ff9f43"))
			cylinder(win, Vector3(0, 0.12, 0), 0.405, 0.04, Color.WHITE, 10)
			has_win = true
		Defs.OBSERVATORY:
			cylinder(st, Vector3(0, 0.0, 0), 0.46, 0.04, Color("#5a6178"), 10)
			cylinder(st, Vector3(0, 0.04, 0), 0.26, 0.34, Color("#e4e8f0"), 10)
			cone(st, Vector3(0, 0.38, 0), 0.28, 0.22, Color("#c9ced8"), 10, true)
			box(st, Vector3(0.05, 0.54, 0.1), Vector3(0.08, 0.08, 0.34), Color("#4a5468"))
			box(st, Vector3(0.05, 0.6, 0.28), Vector3(0.06, 0.06, 0.1), Color("#4a5468"))
			box(win, Vector3(0, 0.2, 0.265), Vector3(0.1, 0.12, 0.02), Color.WHITE)
			box(win, Vector3(0.05, 0.58, 0.18), Vector3(0.02, 0.1, 0.1), Color.WHITE)
			has_win = true
		Defs.SHUTTLEPORT:
			cylinder(st, Vector3(0, 0.0, 0), 0.5, 0.05, Color("#5a6178"), 12)
			cylinder(st, Vector3(0, 0.05, 0), 0.4, 0.02, Color("#2b2f3c"), 12)
			for k in 4:
				var a := TAU * k / 4.0 + 0.4
				box(win, Vector3(cos(a), 0, sin(a)) * 0.4 + Vector3(0, 0.08, 0), Vector3(0.06, 0.03, 0.06), Color.WHITE)
			box(st, Vector3(0, 0.1, 0), Vector3(0.18, 0.05, 0.3), Color("#e4e8f0"))
			box(st, Vector3(0.32, 0.22, 0.32), Vector3(0.07, 0.34, 0.07), Color("#8793ab"))
			box(st, Vector3(0.32, 0.42, 0.32), Vector3(0.16, 0.06, 0.16), Color("#f2c04a"))
			box(win, Vector3(0.32, 0.47, 0.32), Vector3(0.06, 0.05, 0.06), Color.WHITE)
			has_win = true
		Defs.SPACEHAB:
			# โมดูลสถานีอวกาศ: แกนกลาง + แคปซูลไขว้ + วงแหวนหมุน
			var hull := Color("#dfe4ee")
			cylinder(st, Vector3(0, 0.0, 0), 0.46, 0.04, Color("#5a6178"), 10)
			cylinder(st, Vector3(0, 0.04, 0), 0.18, 0.46, hull, 8)
			cone(st, Vector3(0, 0.5, 0), 0.18, 0.12, Color("#c6ccd9"), 8, true)
			box(st, Vector3(0, 0.26, 0), Vector3(0.84, 0.16, 0.16), Color("#c9ced8"))
			box(st, Vector3(0, 0.26, 0), Vector3(0.16, 0.16, 0.84), Color("#c9ced8"))
			for k in 8:
				var a := TAU * k / 8.0
				box(st, Vector3(cos(a), 0, sin(a)) * 0.34 + Vector3(0, 0.3, 0), Vector3(0.2, 0.05, 0.2), Color("#8793ab"))
			for k in 4:
				var a2 := TAU * k / 4.0
				box(win, Vector3(cos(a2), 0, sin(a2)) * 0.4 + Vector3(0, 0.26, 0), Vector3(0.1, 0.08, 0.1), Color.WHITE)
			box(win, Vector3(0, 0.34, 0), Vector3(0.2, 0.06, 0.2), Color.WHITE)
			has_win = true
		Defs.SOLARARRAY:
			cylinder(st, Vector3(0, 0.0, 0), 0.3, 0.04, Color("#5a6178"), 8)
			cylinder(st, Vector3(0, 0.04, 0), 0.05, 0.36, Color("#c9ced8"), 6)
			for sgn in [-1.0, 1.0]:
				box(st, Vector3(0.5 * sgn, 0.4, 0), Vector3(0.88, 0.025, 0.5), Color("#1b3f8f"))
				for g in 4:
					box(st, Vector3((0.1 + 0.2 * g) * sgn + 0.1 * sgn, 0.42, 0), Vector3(0.018, 0.01, 0.5), Color("#7fb4ff"))
				box(st, Vector3(0.5 * sgn, 0.42, 0), Vector3(0.88, 0.01, 0.02), Color("#7fb4ff"))
			box(st, Vector3(0, 0.4, 0), Vector3(0.12, 0.08, 0.12), Color("#f2c04a"))
		Defs.ICEPLANT:
			cylinder(st, Vector3(0, 0.0, 0), 0.46, 0.04, Color("#5a6178"), 10)
			pyramid(st, Vector3(-0.14, 0.04, 0.05), 0.34, 0.34, 0.62, Color("#bfe6ff"))
			pyramid(st, Vector3(0.16, 0.04, -0.08), 0.28, 0.28, 0.46, Color("#9bd2f5"))
			pyramid(st, Vector3(0.1, 0.04, 0.2), 0.22, 0.22, 0.32, Color("#e4f5ff"))
			cylinder(st, Vector3(-0.28, 0.04, -0.26), 0.1, 0.3, Color("#8793ab"), 8)
			cylinder(win, Vector3(-0.28, 0.16, -0.26), 0.105, 0.04, Color.WHITE, 8)
			has_win = true
		Defs.ASTEROIDMINE:
			cylinder(st, Vector3(0, 0.0, 0), 0.5, 0.05, Color("#5a6178"), 10)
			pyramid(st, Vector3(0.0, 0.05, 0.12), 0.8, 0.7, 0.34, Color("#6e655f"))
			pyramid(st, Vector3(-0.24, 0.05, -0.1), 0.4, 0.4, 0.5, Color("#5c544f"))
			box(st, Vector3(0.2, 0.34, -0.12), Vector3(0.08, 0.5, 0.08), Color("#f2c04a"))
			box(st, Vector3(0.2, 0.62, -0.12), Vector3(0.3, 0.05, 0.06), Color("#f2c04a"))
			cone(st, Vector3(0.38, 0.62, -0.12), 0.05, 0.22, Color("#c9ced8"), 6, false)
			for k in 4:
				box(win, Vector3(rng.randf_range(-0.3, 0.3), 0.3 + rng.randf() * 0.1, rng.randf_range(-0.3, 0.3)), Vector3(0.07, 0.16, 0.07), Color.WHITE)
			has_win = true
		Defs.LAUNCHPAD:
			cylinder(st, Vector3(0, 0.0, 0), 0.5, 0.05, Color("#5a6178"), 12)
			cylinder(st, Vector3(0, 0.05, 0), 0.34, 0.03, Color("#2b2f3c"), 12)
			_rocket(st, win, Vector3(0.0, 0.1, 0), 0.12, 0.62, Color("#f4f6f9"), Color("#e86a5c"))
			box(st, Vector3(-0.3, 0.38, 0), Vector3(0.07, 0.66, 0.07), Color("#f2c04a"))
			box(st, Vector3(-0.2, 0.52, 0), Vector3(0.2, 0.04, 0.04), Color("#f2c04a"))
			box(st, Vector3(-0.2, 0.3, 0), Vector3(0.2, 0.04, 0.04), Color("#f2c04a"))
			has_win = true
		Defs.CONDO:
			cylinder(st, Vector3(0, 0.0, 0), 0.46, 0.05, Color("#8a93a6"), 10)
			var cols := [[Color("#f4f6f9"), Color("#e86a5c")], [Color("#e9eef5"), Color("#2fa8d8")], [Color("#fbf3e4"), Color("#f2a93b")]]
			var cc: Array = cols[seed_value % 3]
			_rocket(st, win, Vector3(0, 0.33, 0), 0.19, 0.42 + 0.14 * (seed_value % 3), cc[0], cc[1])
			has_win = true
		Defs.MALL:
			cylinder(st, Vector3(0, 0.0, 0), 0.5, 0.05, Color("#8a93a6"), 10)
			cylinder(st, Vector3(0, 0.3, 0), 0.44, 0.07, Color("#c9ced8"), 12)
			cylinder(st, Vector3(0, 0.37, 0), 0.4, 0.12, Color("#e86a5c"), 12)
			cylinder(st, Vector3(0, 0.49, 0), 0.3, 0.05, Color("#f4f6f9"), 12)
			cone(st, Vector3(0, 0.54, 0), 0.22, 0.17, Color("#8fd3f0"), 10, true)
			box(st, Vector3(0, 0.76, 0), Vector3(0.03, 0.1, 0.03), Color("#8d9099"))
			for k in 4:
				var a := TAU * k / 4.0 + 0.4
				cone(win, Vector3(cos(a), 0, sin(a)) * 0.28 + Vector3(0, 0.3, 0), 0.07, 0.2, Color.WHITE, 6, false)
			cylinder(win, Vector3(0, 0.425, 0), 0.405, 0.04, Color.WHITE, 12)
			has_win = true
		Defs.HOTEL:
			cylinder(st, Vector3(0, 0.0, 0), 0.5, 0.05, Color("#8a93a6"), 10)
			_rocket(st, win, Vector3(-0.2, 0.33, 0), 0.14, 0.56, Color("#fbf3e4"), Color("#c06ad8"))
			_rocket(st, win, Vector3(0.22, 0.33, 0), 0.14, 0.7, Color("#fbf3e4"), Color("#c06ad8"))
			box(st, Vector3(0.0, 0.62, 0), Vector3(0.3, 0.05, 0.08), Color("#c9ced8"))
			has_win = true
		Defs.HELIPAD:   # ลานจอด ฮ: แท่นกลม ตัว H เฮลิคอปเตอร์ ไฟขอบลาน
			cylinder(st, Vector3(0, 0.0, 0), 0.46, 0.06, Color("#6f7483"), 12)
			cylinder(st, Vector3(0, 0.06, 0), 0.4, 0.012, Color("#3d4250"), 12)
			box(st, Vector3(-0.12, 0.075, 0), Vector3(0.05, 0.012, 0.26), Color("#f4d03f"))
			box(st, Vector3(0.12, 0.075, 0), Vector3(0.05, 0.012, 0.26), Color("#f4d03f"))
			box(st, Vector3(0, 0.075, 0), Vector3(0.24, 0.012, 0.05), Color("#f4d03f"))
			for k in 8:
				var an := TAU * k / 8.0
				box(win, Vector3(cos(an) * 0.42, 0.08, sin(an) * 0.42), Vector3(0.04, 0.04, 0.04), Color.WHITE)
			box(st, Vector3(0.28, 0.14, 0.28), Vector3(0.18, 0.16, 0.16), Color("#c9ced8"))   # หอควบคุมเล็ก
			box(st, Vector3(0.28, 0.25, 0.28), Vector3(0.2, 0.04, 0.18), Color("#8a93a6"))
			box(win, Vector3(0.28, 0.15, 0.362), Vector3(0.12, 0.06, 0.01), Color.WHITE)
			# เฮลิคอปเตอร์ที่จอด
			box(st, Vector3(-0.16, 0.18, -0.16), Vector3(0.22, 0.1, 0.1), Color("#e86a5c"))
			box(st, Vector3(-0.3, 0.2, -0.16), Vector3(0.14, 0.03, 0.03), Color("#e86a5c"))
			box(st, Vector3(-0.16, 0.25, -0.16), Vector3(0.36, 0.012, 0.03), Color("#4b5d78"))
			box(st, Vector3(-0.16, 0.25, -0.16), Vector3(0.03, 0.012, 0.36), Color("#4b5d78"))
			box(st, Vector3(-0.16, 0.22, -0.16), Vector3(0.02, 0.04, 0.02), Color("#4b5d78"))
			box(st, Vector3(-0.16, 0.115, -0.1), Vector3(0.2, 0.012, 0.012), Color("#4b5d78"))
			box(st, Vector3(-0.16, 0.115, -0.22), Vector3(0.2, 0.012, 0.012), Color("#4b5d78"))
			has_win = true
		Defs.AIRFIELD:   # ลานเครื่องบิน: ทางวิ่งยาวทั้งช่อง เส้นกลาง เครื่องบินใบพัดจอด
			box(st, Vector3(0, 0.03, 0), Vector3(0.98, 0.06, 0.98), Color("#8a93a6"))
			box(st, Vector3(0, 0.065, 0.1), Vector3(0.98, 0.012, 0.3), Color("#3d4250"))
			for k in 6:
				box(st, Vector3(-0.4 + 0.16 * k, 0.075, 0.1), Vector3(0.09, 0.008, 0.025), Color("#f2e6c9"))
			box(st, Vector3(-0.47, 0.075, 0.1), Vector3(0.03, 0.008, 0.26), Color("#f2e6c9"))
			box(st, Vector3(0.47, 0.075, 0.1), Vector3(0.03, 0.008, 0.26), Color("#f2e6c9"))
			for k in 4:
				box(win, Vector3(-0.38 + 0.25 * k, 0.07, 0.27), Vector3(0.035, 0.035, 0.035), Color.WHITE)
			box(st, Vector3(-0.28, 0.17, -0.27), Vector3(0.36, 0.09, 0.1), Color("#f4f6f9"))   # ลำตัว
			box(st, Vector3(-0.28, 0.185, -0.27), Vector3(0.1, 0.012, 0.52), Color("#e8ecf2"))   # ปีก
			box(st, Vector3(-0.47, 0.19, -0.27), Vector3(0.02, 0.1, 0.03), Color("#e86a5c"))   # หาง
			box(st, Vector3(-0.47, 0.17, -0.27), Vector3(0.06, 0.012, 0.16), Color("#e86a5c"))
			cone(st, Vector3(-0.1, 0.17, -0.27), 0.04, 0.08, Color("#e86a5c"), 6, false)
			box(st, Vector3(-0.08, 0.17, -0.27), Vector3(0.012, 0.12, 0.012), Color("#4b5d78"))   # ใบพัด
			box(st, Vector3(-0.2, 0.12, -0.27), Vector3(0.04, 0.05, 0.04), Color("#4b5d78"))
			box(st, Vector3(0.3, 0.12, -0.3), Vector3(0.28, 0.12, 0.24), Color("#c9ced8"))   # โรงเก็บเครื่อง
			box(st, Vector3(0.3, 0.2, -0.3), Vector3(0.3, 0.03, 0.26), Color("#8a93a6"))
			box(win, Vector3(0.3, 0.12, -0.172), Vector3(0.2, 0.07, 0.01), Color.WHITE)
			has_win = true
		Defs.AIRPORT:
			cylinder(st, Vector3(0, 0.0, 0), 0.5, 0.06, Color("#8a93a6"), 12)
			box(st, Vector3(0, 0.075, 0), Vector3(0.9, 0.03, 0.22), Color("#3d4250"))
			for k in 7:
				box(st, Vector3(-0.36 + 0.12 * k, 0.095, 0), Vector3(0.06, 0.012, 0.02), Color("#f2e6c9"))
			box(st, Vector3(0.28, 0.22, 0.3), Vector3(0.22, 0.2, 0.2), Color("#c9ced8"))
			box(st, Vector3(0.28, 0.35, 0.3), Vector3(0.12, 0.08, 0.12), Color("#8fd3f0"))
			box(st, Vector3(-0.18, 0.2, -0.28), Vector3(0.34, 0.07, 0.07), Color("#f4f6f9"))
			cone(st, Vector3(-0.35, 0.2, -0.28), 0.04, 0.09, Color("#e86a5c"), 6, true)
			box(st, Vector3(-0.15, 0.2, -0.28), Vector3(0.1, 0.012, 0.3), Color("#c9ced8"))
			box(st, Vector3(0.0, 0.24, -0.28), Vector3(0.04, 0.09, 0.012), Color("#e86a5c"))
			cone(win, Vector3(0.0, 0.2, -0.28), 0.035, 0.12, Color.WHITE, 6, false)
			box(win, Vector3(0.28, 0.24, 0.396), Vector3(0.14, 0.05, 0.01), Color.WHITE)
			has_win = true
		Defs.WIND:
			cylinder(st, Vector3(0, 0.0, 0), 0.3, 0.05, Color("#8a93a6"), 8)
			cylinder(st, Vector3(0, 0.05, 0), 0.05, 0.62, Color("#f4f6f9"), 6)
			box(st, Vector3(0, 0.68, 0.04), Vector3(0.1, 0.1, 0.18), Color("#dfe6ee"))
			for k in 3:
				var a := TAU * k / 3.0 + 0.3
				var dir := Vector3(cos(a), sin(a), 0)
				box(st, Vector3(0, 0.68, 0.14) + dir * 0.18, Vector3(0.05 + absf(dir.x) * 0.3, 0.05 + absf(dir.y) * 0.3, 0.012), Color("#ffffff"))
		Defs.CLOUDWATER:
			cylinder(st, Vector3(0, 0.0, 0), 0.4, 0.05, Color("#8a93a6"), 8)
			cylinder(st, Vector3(0, 0.05, 0), 0.04, 0.55, Color("#9aa2ac"), 6)
			cone(st, Vector3(0, 0.45, 0), 0.4, 0.28, Color("#cfe9f5"), 8, true)
			cone(st, Vector3(0, 0.45, 0), 0.32, 0.22, Color("#7fc3e8"), 8, true)
			cylinder(st, Vector3(0.22, 0.05, 0.22), 0.11, 0.22, Color("#3a9bdc"), 8)
			cylinder(win, Vector3(0.22, 0.12, 0.22), 0.115, 0.04, Color.WHITE, 8)
			has_win = true
		Defs.RECYCLE:
			cylinder(st, Vector3(0, 0.0, 0), 0.46, 0.05, Color("#8a93a6"), 10)
			box(st, Vector3(0, 0.15, 0), Vector3(0.7, 0.18, 0.5), Color("#6fb58a"))
			for k in 3:
				var a := TAU * k / 3.0
				box(st, Vector3(cos(a), 0, sin(a)) * 0.14 + Vector3(0, 0.34, 0), Vector3(0.18, 0.1, 0.1), Color("#2e9b5a"))
			cone(st, Vector3(0, 0.39, 0), 0.12, 0.1, Color("#f4f6f9"), 3, true)
			box(win, Vector3(0, 0.15, 0.255), Vector3(0.4, 0.07, 0.01), Color.WHITE)
			has_win = true
		Defs.BUNKER:
			cylinder(st, Vector3(0, 0.0, 0), 0.42, 0.14, Color("#6b6f7a"), 8)
			cone(st, Vector3(0, 0.14, 0), 0.4, 0.2, Color("#8a8f9c"), 8, true)
			box(st, Vector3(0, 0.1, 0.36), Vector3(0.18, 0.16, 0.08), Color("#4a4f5c"))
			for k in 3:
				var a := 0.4 + k * 1.9
				box(win, Vector3(cos(a), 0, sin(a)) * 0.405 + Vector3(0, 0.1, 0), Vector3(0.07, 0.06, 0.07), Color.WHITE)
			box(win, Vector3(0, 0.1, 0.405), Vector3(0.1, 0.1, 0.01), Color.WHITE)
			has_win = true
		Defs.GEOTHERMAL:
			box(st, Vector3(0, 0.03, 0), Vector3(0.96, 0.06, 0.96), Color("#4a4f5c"))
			cylinder(st, Vector3(-0.15, 0.06, -0.1), 0.26, 0.4, Color("#8a8f9c"), 8)
			cylinder(st, Vector3(0.28, 0.06, 0.2), 0.14, 0.52, Color("#c9ced8"), 8)
			cone(st, Vector3(-0.15, 0.46, -0.1), 0.26, 0.16, Color("#e86a3a"), 8, true)
			box(st, Vector3(0.05, 0.2, 0.25), Vector3(0.4, 0.05, 0.05), Color("#e86a3a"))
			cylinder(win, Vector3(-0.15, 0.2, -0.1), 0.265, 0.07, Color.WHITE, 8)
			cylinder(win, Vector3(0.28, 0.4, 0.2), 0.145, 0.05, Color.WHITE, 8)
			has_win = true
		Defs.FACTORY:
			box(st, Vector3(0, 0.03, 0), Vector3(0.96, 0.06, 0.96), Color("#4a4f5c"))
			box(st, Vector3(-0.1, 0.22, 0.05), Vector3(0.6, 0.32, 0.55), Color("#6b6f7a"))
			box(st, Vector3(-0.1, 0.4, 0.05), Vector3(0.64, 0.04, 0.59), Color("#3d4250"))
			cylinder(st, Vector3(0.3, 0.06, -0.3), 0.09, 0.62, Color("#8a8f9c"), 6)
			cylinder(st, Vector3(0.3, 0.64, -0.3), 0.1, 0.04, Color("#e86a3a"), 6)
			cylinder(st, Vector3(-0.3, 0.06, -0.32), 0.07, 0.46, Color("#8a8f9c"), 6)
			box(win, Vector3(-0.1, 0.2, 0.33), Vector3(0.36, 0.14, 0.02), Color.WHITE)
			cylinder(win, Vector3(0.3, 0.66, -0.3), 0.07, 0.02, Color.WHITE, 6)
			has_win = true
		Defs.TRACK:
			# seed_value = ทิศราง: 0 = ทางแยก/ตัน, 1 = แนวแกน X, 2 = แนวแกน Z
			var ax := seed_value != 2
			var az := seed_value != 1
			box(st, Vector3(0, 0.025, 0), Vector3(0.98, 0.05, 0.98), Color("#5b5b66"))
			if ax:
				box(st, Vector3(0, 0.07, -0.18), Vector3(0.98, 0.04, 0.05), Color("#cfd3da"))
				box(st, Vector3(0, 0.07, 0.18), Vector3(0.98, 0.04, 0.05), Color("#cfd3da"))
				for k in 4:
					box(st, Vector3(-0.375 + 0.25 * k, 0.055, 0), Vector3(0.08, 0.03, 0.5), Color("#7a5a3a"))
			if az:
				box(st, Vector3(-0.18, 0.075, 0), Vector3(0.05, 0.04, 0.98), Color("#cfd3da"))
				box(st, Vector3(0.18, 0.075, 0), Vector3(0.05, 0.04, 0.98), Color("#cfd3da"))
				for k in 4:
					box(st, Vector3(0, 0.06, -0.375 + 0.25 * k), Vector3(0.5, 0.03, 0.08), Color("#7a5a3a"))
	var mesh := st.commit()
	if has_win:
		win.commit(mesh)
	return mesh


# ดาวเคราะห์ (โลก) ใต้สถานีอวกาศ: ทรงกลม low-poly ลายทวีป/มหาสมุทร/ขั้วโลกน้ำแข็ง
static func planet(r: float, seed_value: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nz := FastNoiseLite.new()
	nz.seed = seed_value
	nz.frequency = 1.6
	var lat_n := 14
	var lon_n := 24
	for i in lat_n:
		var la0 := PI * i / lat_n - PI * 0.5
		var la1 := PI * (i + 1) / lat_n - PI * 0.5
		for j in lon_n:
			var lo0 := TAU * j / lon_n
			var lo1 := TAU * (j + 1) / lon_n
			var p00 := Vector3(cos(la0) * cos(lo0), sin(la0), cos(la0) * sin(lo0))
			var p01 := Vector3(cos(la0) * cos(lo1), sin(la0), cos(la0) * sin(lo1))
			var p10 := Vector3(cos(la1) * cos(lo0), sin(la1), cos(la1) * sin(lo0))
			var p11 := Vector3(cos(la1) * cos(lo1), sin(la1), cos(la1) * sin(lo1))
			var cen := (p00 + p01 + p10 + p11).normalized()
			var v := nz.get_noise_3d(cen.x, cen.y, cen.z)
			var col := Color(0.16, 0.40, 0.74)
			if v > 0.12:
				col = Color(0.28, 0.58, 0.30) if v < 0.38 else Color(0.5, 0.45, 0.32)
			if absf(cen.y) > 0.82:
				col = Color(0.93, 0.96, 1.0)
			col *= 0.95 + 0.05 * float((i + j) % 2)
			col.a = 1.0
			_quad(st, p00 * r, p01 * r, p11 * r, p10 * r, col, cen)
	return st.commit()


# ดวงดาวกระจายรอบฉาก (ใช้วัสดุไม่รับแสง)
static func stars(count: int, radius: float, seed_value: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for k in count:
		var d := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1))
		if d.length() < 0.2:
			continue
		var p := d.normalized() * radius * rng.randf_range(0.8, 1.0)
		var sz := rng.randf_range(0.18, 0.5)
		var c := Color(0.8, 0.88, 1.0).lerp(Color(1.0, 0.92, 0.7), rng.randf())
		box(st, p, Vector3(sz, sz, sz), c)
	return st.commit()
