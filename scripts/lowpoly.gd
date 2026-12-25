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


# ถนนใต้น้ำ: ท่อกระจกทรงกระบอกวางบนพื้นทรายใต้ทะเล (กระจกโปร่งใสเป็นพื้นผิวที่ 3) มีโดมกระจกที่ทางแยก/ปลายทาง ซี่โครงโลหะ และไฟรางเรืองแสง
static func _road_tube(st: SurfaceTool, win: SurfaceTool, glass: SurfaceTool, mask: int, space: bool = false) -> void:
	var sand := Color(0.75, 0.69, 0.50)
	var asph := Color(0.19, 0.25, 0.32)
	var rib := Color(0.78, 0.84, 0.90)
	var gcol := Color(0.45, 0.80, 1.0, 0.26)
	if space:   # ท่อแคปซูลอวกาศ: ฐานโลหะเข้ม พื้นเทา โครงขาว กระจกฟ้าใส
		sand = Color(0.20, 0.22, 0.30)
		asph = Color(0.30, 0.33, 0.42)
		rib = Color(0.93, 0.95, 0.99)
		gcol = Color(0.55, 0.85, 1.0, 0.22)
	var rx := 0.34
	var ry := 0.30
	var y0 := 0.05
	var n := (mask & 1) != 0
	var e := (mask & 2) != 0
	var s := (mask & 4) != 0
	var w := (mask & 8) != 0
	box(st, Vector3(0, 0.02, 0), Vector3(1.0, 0.04, 1.0), sand)               # พื้นทรายใต้ทะเล
	box(st, Vector3(0, 0.045, 0), Vector3(0.64, 0.03, 0.64), asph)             # พื้นถนนในท่อ
	var dirs := [[n, 0.0, -1.0], [e, 1.0, 0.0], [s, 0.0, 1.0], [w, -1.0, 0.0]]
	var arms := 0
	for d in dirs:
		if not d[0]:
			continue
		arms += 1
		var along_z: bool = d[1] == 0.0
		var cx: float = d[1] * 0.25
		var cz: float = d[2] * 0.25
		box(st, Vector3(d[1] * 0.405, 0.045, d[2] * 0.405), Vector3(0.64 if along_z else 0.19, 0.03, 0.19 if along_z else 0.64), asph)
		box(st, Vector3(cx, 0.062, cz), Vector3(0.03 if along_z else 0.26, 0.008, 0.26 if along_z else 0.03), Color(0.85, 0.95, 1.0))   # เส้นกลาง
		for sd in [-0.27, 0.27]:   # ไฟรางข้างท่อ (เรืองแสง)
			box(win, Vector3(cx + (sd if along_z else 0.0), 0.075, cz + (0.0 if along_z else sd)), Vector3(0.025 if along_z else 0.3, 0.02, 0.3 if along_z else 0.025), Color.WHITE)
		for k in 8:   # ผนังกระจกครึ่งทรงกระบอก
			var a0 := PI * k / 8.0
			var a1 := PI * (k + 1) / 8.0
			var am := (a0 + a1) * 0.5
			var p0 := Vector3(cos(a0) * rx, y0 + sin(a0) * ry, 0.0)
			var p1 := Vector3(cos(a1) * rx, y0 + sin(a1) * ry, 0.0)
			if along_z:
				_quad(glass, Vector3(p0.x, p0.y, d[2] * 0.5), Vector3(p1.x, p1.y, d[2] * 0.5), Vector3(p1.x, p1.y, 0.0), Vector3(p0.x, p0.y, 0.0), gcol, Vector3(cos(am), sin(am), 0.0))
			else:
				_quad(glass, Vector3(d[1] * 0.5, p0.y, p0.x), Vector3(d[1] * 0.5, p1.y, p1.x), Vector3(0.0, p1.y, p1.x), Vector3(0.0, p0.y, p0.x), gcol, Vector3(0.0, sin(am), cos(am)))
		for k in 6:   # ซี่โครงโลหะที่ขอบช่อง
			var a := PI * (k + 0.5) / 6.0
			var rp := Vector3(cos(a) * rx, y0 + sin(a) * ry, 0.0)
			if along_z:
				box(st, Vector3(rp.x, rp.y, d[2] * 0.47), Vector3(0.045, 0.045, 0.045), rib)
			else:
				box(st, Vector3(d[1] * 0.47, rp.y, rp.x), Vector3(0.045, 0.045, 0.045), rib)
		for sd in [-rx, rx]:   # รางล่าง
			box(st, Vector3(cx + (sd if along_z else 0.0), 0.07, cz + (0.0 if along_z else sd)), Vector3(0.04 if along_z else 0.5, 0.04, 0.5 if along_z else 0.04), rib)
	var straight := arms == 2 and ((n and s) or (e and w))
	if not straight:   # โดมกระจกกลางช่อง (ทางแยก โค้ง ปลายตัน)
		for j in 3:
			var ph0 := (PI * 0.5) * j / 3.0
			var ph1 := (PI * 0.5) * (j + 1) / 3.0
			var pm := (ph0 + ph1) * 0.5
			for k in 10:
				var t0 := TAU * k / 10.0
				var t1 := TAU * (k + 1) / 10.0
				var tm := (t0 + t1) * 0.5
				var q00 := Vector3(cos(ph0) * cos(t0) * rx, y0 + sin(ph0) * ry, cos(ph0) * sin(t0) * rx)
				var q01 := Vector3(cos(ph0) * cos(t1) * rx, y0 + sin(ph0) * ry, cos(ph0) * sin(t1) * rx)
				var q11 := Vector3(cos(ph1) * cos(t1) * rx, y0 + sin(ph1) * ry, cos(ph1) * sin(t1) * rx)
				var q10 := Vector3(cos(ph1) * cos(t0) * rx, y0 + sin(ph1) * ry, cos(ph1) * sin(t0) * rx)
				_quad(glass, q00, q01, q11, q10, gcol, Vector3(cos(pm) * cos(tm), sin(pm), cos(pm) * sin(tm)))
		box(win, Vector3(0, 0.075, 0), Vector3(0.1, 0.02, 0.1), Color.WHITE)


# ถนนมาตรฐานที่รู้ว่าต่อกับช่องข้างเคียงด้านไหน: ขอบทาง/ไหล่ทาง + ผิวถนน + เส้นแบ่งเลน + ทางม้าลายที่สี่แยก
# style = ชั้น: 1 พื้นดิน (ทางเท้า) 0 ใต้ดิน (อุโมงค์หินโคมไฟสีส้ม) 3 ใต้น้ำ (พื้นทรายโคมไฟฟ้า) คืนค่า true ถ้ามีโคมไฟ (พื้นผิวเรืองแสง)
static func _road_std(st: SurfaceTool, win: SurfaceTool, mask: int, style: int, lamp: bool) -> bool:
	var side := Color(0.74, 0.74, 0.71)
	var asph := Color(0.27, 0.28, 0.32)
	var line := Color(0.95, 0.88, 0.52)
	var zebra := Color(0.93, 0.93, 0.9)
	var lamp_col := Color.WHITE
	if style == 0:
		side = Color(0.30, 0.25, 0.22)
		asph = Color(0.20, 0.21, 0.25)
		line = Color(0.97, 0.76, 0.26)
		zebra = Color(0.97, 0.76, 0.26)
	elif style == 3:
		side = Color(0.75, 0.69, 0.50)
		asph = Color(0.21, 0.29, 0.37)
		line = Color(0.80, 0.95, 1.0)
		zebra = Color(0.85, 0.97, 1.0)
	var n := (mask & 1) != 0
	var e := (mask & 2) != 0
	var s := (mask & 4) != 0
	var w := (mask & 8) != 0
	var arms := int(n) + int(e) + int(s) + int(w)
	box(st, Vector3(0, 0.025, 0), Vector3(1.0, 0.05, 1.0), side)                  # ไหล่ทาง/ทางเท้า
	box(st, Vector3(0, 0.03, 0), Vector3(0.62, 0.06, 0.62), asph)                 # ผิวถนนตรงกลาง
	var dirs := [[n, 0.0, -1.0], [e, 1.0, 0.0], [s, 0.0, 1.0], [w, -1.0, 0.0]]
	for d in dirs:
		if d[0]:
			var cx: float = d[1] * 0.405
			var cz: float = d[2] * 0.405
			box(st, Vector3(cx, 0.03, cz), Vector3(0.62 if d[1] == 0.0 else 0.19, 0.06, 0.62 if d[2] == 0.0 else 0.19), asph)
	var straight_ns := n and s and not e and not w
	var straight_ew := e and w and not n and not s
	if straight_ns:
		box(st, Vector3(0, 0.065, 0), Vector3(0.035, 0.012, 0.42), line)
	elif straight_ew:
		box(st, Vector3(0, 0.065, 0), Vector3(0.42, 0.012, 0.035), line)
	elif arms >= 3:
		for d in dirs:   # ทางม้าลายที่ทางแยก
			if d[0]:
				for k in [-0.225, -0.075, 0.075, 0.225]:
					var bx: float = d[1] * 0.4 + (k if d[1] == 0.0 else 0.0)
					var bz: float = d[2] * 0.4 + (k if d[2] == 0.0 else 0.0)
					box(st, Vector3(bx, 0.065, bz), Vector3(0.06 if d[1] == 0.0 else 0.1, 0.012, 0.06 if d[2] == 0.0 else 0.1), zebra)
		if style == 1:   # เสาไฟแดงที่มุมทางแยก
			for cpos in [Vector2(-0.42, -0.42), Vector2(0.42, 0.42)]:
				box(st, Vector3(cpos.x, 0.14, cpos.y), Vector3(0.032, 0.24, 0.032), Color("#1e293b"))
				box(st, Vector3(cpos.x, 0.28, cpos.y), Vector3(0.055, 0.11, 0.055), Color("#0f172a"))
				box(st, Vector3(cpos.x, 0.315, cpos.y), Vector3(0.062, 0.025, 0.062), Color("#ef4444"))
				box(st, Vector3(cpos.x, 0.28, cpos.y), Vector3(0.062, 0.025, 0.062), Color("#facc15"))
				box(st, Vector3(cpos.x, 0.245, cpos.y), Vector3(0.062, 0.025, 0.062), Color("#22c55e"))
	elif arms >= 1:   # ปลายตัน/โค้ง: เส้นกลางสั้นๆ ตามแขนที่ต่อ
		for d in dirs:
			if d[0]:
				box(st, Vector3(d[1] * 0.3, 0.065, d[2] * 0.3), Vector3(0.035 if d[1] == 0.0 else 0.3, 0.012, 0.035 if d[2] == 0.0 else 0.3), line)
	if not lamp:
		return false
	if style == 1:
		box(st, Vector3(0.43, 0.1, 0.43), Vector3(0.04, 0.2, 0.04), Color(0.3, 0.3, 0.33))
		box(st, Vector3(0.43, 0.22, 0.43), Vector3(0.1, 0.03, 0.1), Color(0.35, 0.35, 0.38))
		box(win, Vector3(0.43, 0.2, 0.43), Vector3(0.07, 0.03, 0.07), lamp_col)
	else:   # อุโมงค์/ใต้น้ำ: ไฟฝังข้างทาง
		box(win, Vector3(0.44, 0.065, 0.44), Vector3(0.07, 0.03, 0.07), lamp_col)
		box(win, Vector3(-0.44, 0.065, -0.44), Vector3(0.07, 0.03, 0.07), lamp_col)
	return true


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
static func ground(n: int, kind: int = 1, terr: PackedByteArray = PackedByteArray(), region: String = "coastal") -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7 + kind
	for z in n:
		for x in n:
			var chk := 0.035 if (x + z) % 2 == 0 else 0.0   # ลายหมากรุกจางๆ ให้เห็นช่องกริด
			if kind == 5:
				# ชั้นบรรยากาศ: ตารางกระจกใส (ไม่ใช่พื้นดิน) พื้นจางมาก เส้นกริดเรืองฟ้า
				_quad(st, Vector3(x, 0, z), Vector3(x + 1, 0, z), Vector3(x + 1, 0, z + 1), Vector3(x, 0, z + 1), Color(0.70, 0.88, 1.0, 0.07 + chk), Vector3.UP)
				var lc := Color(0.78, 0.94, 1.0, 0.55)
				_quad(st, Vector3(x, 0.004, z), Vector3(x + 1, 0.004, z), Vector3(x + 1, 0.004, z + 0.04), Vector3(x, 0.004, z + 0.04), lc, Vector3.UP)
				_quad(st, Vector3(x, 0.004, z), Vector3(x + 0.04, 0.004, z), Vector3(x + 0.04, 0.004, z + 1), Vector3(x, 0.004, z + 1), lc, Vector3.UP)
				continue
			var col: Color
			if kind == 0:
				col = Color(0.27 + chk, 0.24 + chk, 0.22 + chk) * (0.92 + rng.randf() * 0.08)
			elif kind == 2:
				col = (Color(0.34 + chk, 0.60 + chk, 0.82 + chk) if region == "arctic" else Color(0.12 + chk, 0.46 + chk, 0.74 + chk)) * (0.93 + rng.randf() * 0.1)   # ผิวทะเล
			else:
				if region == "arctic":
					col = Color(0.88 + chk * 0.8, 0.93 + chk * 0.6, 0.98 + chk * 0.2) * (0.96 + rng.randf() * 0.04)   # หิมะขาวล้วน
				else:
					col = Color(0.24 + chk, 0.42 + chk + rng.randf() * 0.05, 0.20 + chk * 0.5)
			if kind == 4:
				if terr.size() == n * n and terr[z * n + x] == Defs.T_DOME:
					col = Color(0.70 + chk, 0.73 + chk, 0.78 + chk) * (0.97 + rng.randf() * 0.03)   # พื้นปูใต้โดม
				else:
					col = Color(0.47 + chk, 0.46 + chk, 0.48 + chk) * (0.9 + rng.randf() * 0.12)   # ผิวฝุ่นดวงจันทร์
			if kind == 3:
				col = (Color(0.14 + chk, 0.36 + chk, 0.56 + chk) if region == "arctic" else Color(0.10 + chk, 0.30 + chk, 0.48 + chk)) * (0.93 + rng.randf() * 0.1)   # พื้นทะเลลึก
			if kind == 1 and terr.size() == n * n and terr[z * n + x] == Defs.T_SAND:
				if region == "arctic":
					col = Color(0.84 + chk * 0.6, 0.90 + chk * 0.5, 0.96 + chk * 0.2) * (0.95 + rng.randf() * 0.05)   # หิมะอัดแน่นริมฝั่ง
				else:
					col = Color(0.86 + chk, 0.78 + chk, 0.55 + chk * 0.6) * (0.95 + rng.randf() * 0.05)   # ชายหาด
			if kind == 3 and terr.size() == n * n and terr[z * n + x] == Defs.T_LAND:
				col = Color(0.36 + chk, 0.29 + chk, 0.2 + chk) * (0.92 + rng.randf() * 0.08)   # ใต้แผ่นดิน
			elif terr.size() == n * n and terr[z * n + x] == Defs.T_WATER:
				if region == "arctic":
					col = Color(0.64 + chk * 0.9, 0.83 + chk * 0.6, 0.96) * (0.94 + rng.randf() * 0.06)   # ผิวน้ำแข็ง
				else:
					col = Color(0.13 + chk, 0.40 + chk, 0.70 + chk) * (0.93 + rng.randf() * 0.1)
			if terr.size() == n * n and terr[z * n + x] == Defs.T_LAND:
				continue   # ช่องที่ไม่ใช่โซนของชั้นนี้ (ใต้ดินใต้ผืนน้ำ / ใต้น้ำใต้แผ่นดิน)
			_quad(st, Vector3(x, 0, z), Vector3(x + 1, 0, z), Vector3(x + 1, 0, z + 1), Vector3(x, 0, z + 1), col, Vector3.UP)
			if kind == 4 and terr.size() == n * n and terr[z * n + x] == Defs.T_GRASS and rng.randf() < 0.1:
				var cp := Vector3(x + rng.randf_range(0.3, 0.7), 0.004, z + rng.randf_range(0.3, 0.7))
				var cr := rng.randf_range(0.18, 0.36)
				cylinder(st, cp, cr, 0.012, col.darkened(0.22), 9)       # หลุมอุกกาบาต
				cylinder(st, cp, cr * 0.55, 0.02, col.darkened(0.34), 9)
				if rng.randf() < 0.6:
					pyramid(st, cp + Vector3(cr * 0.9, 0, 0), 0.12, 0.1, 0.1, col.lightened(0.12))
			if kind == 1 and region == "arctic" and terr.size() == n * n and terr[z * n + x] == Defs.T_WATER and rng.randf() < 0.22:
				# ลายประกาย/รอยแตกน้ำแข็งบางๆ บนผิวน้ำแข็ง
				var ip := Vector3(x + rng.randf_range(0.12, 0.7), 0.004, z + rng.randf_range(0.12, 0.7))
				var iw := rng.randf_range(0.18, 0.34)
				_quad(st, ip, ip + Vector3(iw, 0, 0.02), ip + Vector3(iw, 0, 0.06), ip + Vector3(0, 0, 0.04), Color(0.88, 0.96, 1.0), Vector3.UP)
			if kind == 1 and region == "arctic" and terr.size() == n * n and terr[z * n + x] == Defs.T_GRASS and rng.randf() < 0.16:
				# เนินหิมะเล็กๆ / ก้อนน้ำแข็ง แทนกอหญ้าและดอกไม้
				var sp := Vector3(x + rng.randf_range(0.18, 0.82), 0, z + rng.randf_range(0.18, 0.82))
				if rng.randf() < 0.65:
					pyramid(st, sp, 0.18, 0.14, rng.randf_range(0.05, 0.09), Color(0.95, 0.98, 1.0))
				else:
					pyramid(st, sp, 0.13, 0.11, rng.randf_range(0.06, 0.10), Color(0.72, 0.82, 0.91))
			elif kind == 1 and terr.size() == n * n and terr[z * n + x] == Defs.T_GRASS and rng.randf() < 0.24:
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
	var base_col := Color(0.56, 0.65, 0.75) if (region == "arctic" and kind == 1) else Color(0.45, 0.33, 0.24)
	if kind == 3:
		base_col = Color(0.07, 0.14, 0.22)
	elif kind == 0:
		base_col = Color(0.16, 0.14, 0.13)
	elif kind == 2:
		base_col = Color(0.06, 0.2, 0.36)
	elif kind == 4:
		base_col = Color(0.10, 0.11, 0.17)
	if kind != 3 and kind != 5:   # ชั้นใต้น้ำใช้ฐานเดียวกับชั้นใต้ดิน (ระดับเดียวกัน)
		box(st, Vector3(n * 0.5, -0.32, n * 0.5), Vector3(n + 0.2, 0.6, n + 0.2), base_col)
	if kind == 99:   # (เลิกใช้: เกาะลอยฟ้าใต้พื้นเป็นหินคว่ำ ตอนนี้ชั้น 2 เป็นทะเล)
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
static func _tree(st: SurfaceTool, p: Vector3, sc: float, rng: RandomNumberGenerator, arctic: bool = false) -> void:
	var trunk := Color("#6b4a32") * rng.randf_range(0.85, 1.1)
	trunk.a = 1.0
	if arctic:   # สนขั้วโลกคลุมหิมะขาว
		var sp := Color(0.20 + rng.randf() * 0.05, 0.35 + rng.randf() * 0.05, 0.40 + rng.randf() * 0.05)
		box(st, p + Vector3(0, 0.07 * sc, 0), Vector3(0.07 * sc, 0.14 * sc, 0.07 * sc), trunk.darkened(0.15))
		pyramid(st, p + Vector3(0, 0.1 * sc, 0), 0.4 * sc, 0.4 * sc, 0.28 * sc, sp)
		pyramid(st, p + Vector3(0, 0.25 * sc, 0), 0.3 * sc, 0.3 * sc, 0.26 * sc, Color(0.62, 0.76, 0.84))
		pyramid(st, p + Vector3(0, 0.39 * sc, 0), 0.22 * sc, 0.22 * sc, 0.24 * sc, Color(0.93, 0.97, 1.0))
		return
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
static func terrain_mesh(terr: PackedByteArray, types: PackedInt32Array, n: int, kind: int, planted: PackedByteArray = PackedByteArray(), region: String = "coastal", x0: int = 0, z0: int = 0, x1: int = -1, z1: int = -1) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var win := SurfaceTool.new()
	win.begin(Mesh.PRIMITIVE_TRIANGLES)
	var any := false
	var has_win := false
	var rng := RandomNumberGenerator.new()
	var xe := n if x1 < 0 else mini(n, x1)
	var ze := n if z1 < 0 else mini(n, z1)
	for z in range(maxi(0, z0), ze):
		for x in range(maxi(0, x0), xe):
			var i := z * n + x
			var tr := terr[i]
			if tr == Defs.T_GRASS or tr == Defs.T_WATER or tr == Defs.T_LAND or tr == Defs.T_SAND or tr == Defs.T_DOME:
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
						_tree(st, p, rng.randf_range(0.8, 1.25), rng, region == "arctic")
					if planted.size() == n * n and planted[i] == 1:
						# ต้นไม้ที่ผู้เล่นปลูก: มีดอกไม้ที่โคนต้น
						for k in 3:
							var fp := c + Vector3(rng.randf_range(-0.4, 0.4), 0.03, rng.randf_range(-0.4, 0.4))
							box(st, fp, Vector3(0.06, 0.06, 0.06), [Color("#f06292"), Color("#ffd54f"), Color("#fafafa")][k])
				Defs.T_MOUNTAIN:
					var h := rng.randf_range(0.7, 1.5)
					var is_arc := region == "arctic"
					var rock := (Color(0.62, 0.70, 0.80) if is_arc else Color(0.46, 0.43, 0.41)) * rng.randf_range(0.85, 1.1)
					rock.a = 1.0
					pyramid(st, c, 1.06, 1.06, h, rock)
					pyramid(st, c + Vector3(rng.randf_range(-0.2, 0.2), 0, rng.randf_range(-0.2, 0.2)), 0.6, 0.6, h * 0.55, rock.darkened(0.12))
					if is_arc:
						pyramid(st, c + Vector3(0, h * 0.48, 0), 1.06 * 0.52, 1.06 * 0.52, h * 0.52, Color(0.93, 0.97, 1.0))
					elif h > 1.1:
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
					elif kind == 4:   # แร่หายากบนดวงจันทร์: ก้อนหินมืด + ผลึกม่วง/ฟ้าเรืองแสง
						pyramid(st, c, 0.9, 0.9, rng.randf_range(0.3, 0.5), Color(0.3, 0.29, 0.33))
						for k in 5:
							var ch := rng.randf_range(0.2, 0.5)
							box(win, c + Vector3(rng.randf_range(-0.3, 0.3), 0.1 + ch * 0.5, rng.randf_range(-0.3, 0.3)), Vector3(0.1, ch, 0.1), Color(0.8, 0.65, 1.0) if k % 2 == 0 else Color(0.55, 0.95, 1.0))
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


static func taxi() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	box(st, Vector3(0, 0.06, 0), Vector3(0.15, 0.08, 0.31), Color("#f6c24a"))
	box(st, Vector3(0, 0.125, -0.02), Vector3(0.12, 0.05, 0.14), Color("#fde68a"))
	box(st, Vector3(0, 0.16, -0.01), Vector3(0.06, 0.025, 0.04), Color("#1e293b"))
	return st.commit()


static func suv(col: Color = Color("#3b82f6")) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	box(st, Vector3(0, 0.075, 0), Vector3(0.17, 0.10, 0.34), col)
	box(st, Vector3(0, 0.15, -0.03), Vector3(0.15, 0.065, 0.21), col.lightened(0.28))
	box(st, Vector3(0, 0.188, -0.04), Vector3(0.11, 0.015, 0.14), Color("#334155"))
	box(st, Vector3(0, 0.085, -0.18), Vector3(0.08, 0.08, 0.03), Color("#1e293b"))
	return st.commit()


static func sports(col: Color = Color("#ef4444")) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	box(st, Vector3(0, 0.048, 0), Vector3(0.16, 0.06, 0.34), col)
	box(st, Vector3(0, 0.095, -0.02), Vector3(0.12, 0.04, 0.13), Color("#93c5fd"))
	box(st, Vector3(0, 0.095, -0.15), Vector3(0.15, 0.015, 0.04), col.darkened(0.2))
	return st.commit()


static func van() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	box(st, Vector3(0, 0.09, -0.02), Vector3(0.17, 0.14, 0.34), Color("#f1f5f9"))
	box(st, Vector3(0, 0.09, 0.11), Vector3(0.15, 0.06, 0.09), Color("#38bdf8"))
	box(st, Vector3(0, 0.04, 0), Vector3(0.18, 0.03, 0.35), Color("#475569"))
	return st.commit()


static func semi() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	box(st, Vector3(0, 0.11, 0.16), Vector3(0.18, 0.16, 0.15), Color("#2563eb"))
	box(st, Vector3(0, 0.13, 0.235), Vector3(0.15, 0.06, 0.02), Color("#bae6fd"))
	box(st, Vector3(0, 0.12, -0.12), Vector3(0.19, 0.18, 0.40), Color("#e2e8f0"))
	box(st, Vector3(0, 0.04, -0.04), Vector3(0.17, 0.04, 0.56), Color("#334155"))
	return st.commit()


static func police() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	box(st, Vector3(0, 0.06, 0), Vector3(0.15, 0.08, 0.32), Color("#1e293b"))
	box(st, Vector3(0, 0.06, 0.0), Vector3(0.155, 0.075, 0.14), Color("#f8fafc"))
	box(st, Vector3(0, 0.125, -0.02), Vector3(0.12, 0.05, 0.14), Color("#f8fafc"))
	box(st, Vector3(-0.03, 0.16, -0.02), Vector3(0.05, 0.022, 0.04), Color("#ef4444"))
	box(st, Vector3(0.03, 0.16, -0.02), Vector3(0.05, 0.022, 0.04), Color("#3b82f6"))
	return st.commit()


static func firetruck() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	box(st, Vector3(0, 0.10, 0), Vector3(0.18, 0.15, 0.42), Color("#da3832"))
	box(st, Vector3(0, 0.13, 0.16), Vector3(0.16, 0.06, 0.09), Color("#bae6fd"))
	box(st, Vector3(0, 0.185, -0.06), Vector3(0.07, 0.025, 0.28), Color("#e2e8f0"))
	box(st, Vector3(0, 0.185, 0.14), Vector3(0.08, 0.025, 0.04), Color("#38bdf8"))
	return st.commit()


static func armored() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	box(st, Vector3(0, 0.09, 0), Vector3(0.19, 0.12, 0.38), Color("#4b5d46"))
	box(st, Vector3(0, 0.165, -0.02), Vector3(0.13, 0.05, 0.18), Color("#3b4a37"))
	box(st, Vector3(0, 0.11, 0.19), Vector3(0.14, 0.05, 0.03), Color("#93c5fd"))
	return st.commit()


static func tuktuk() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	box(st, Vector3(0, 0.05, -0.02), Vector3(0.14, 0.07, 0.22), Color("#2563eb"))
	box(st, Vector3(0, 0.06, 0.11), Vector3(0.08, 0.08, 0.07), Color("#facc15"))
	box(st, Vector3(0, 0.14, -0.02), Vector3(0.14, 0.025, 0.22), Color("#dc2626"))
	for sx in [-0.06, 0.06]:
		box(st, Vector3(sx, 0.095, -0.10), Vector3(0.015, 0.08, 0.015), Color("#cbd5e1"))
	box(st, Vector3(0, 0.02, 0.12), Vector3(0.03, 0.04, 0.04), Color("#1e293b"))
	box(st, Vector3(-0.06, 0.02, -0.09), Vector3(0.025, 0.04, 0.04), Color("#1e293b"))
	box(st, Vector3(0.06, 0.02, -0.09), Vector3(0.025, 0.04, 0.04), Color("#1e293b"))
	return st.commit()


static func songthaew() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	box(st, Vector3(0, 0.075, 0.10), Vector3(0.15, 0.09, 0.11), Color("#dc2626"))
	box(st, Vector3(0, 0.09, 0.155), Vector3(0.13, 0.04, 0.02), Color("#bae6fd"))
	box(st, Vector3(0, 0.07, -0.08), Vector3(0.16, 0.07, 0.24), Color("#b91c1c"))
	box(st, Vector3(0, 0.155, -0.08), Vector3(0.16, 0.02, 0.24), Color("#f8fafc"))
	for sx in [-0.07, 0.07]:
		box(st, Vector3(sx, 0.12, -0.18), Vector3(0.018, 0.08, 0.018), Color("#e2e8f0"))
		box(st, Vector3(sx, 0.12, 0.02), Vector3(0.018, 0.08, 0.018), Color("#e2e8f0"))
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


static func penguin() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	box(st, Vector3(0, 0.09, -0.01), Vector3(0.09, 0.14, 0.075), Color("#1e293b"))
	box(st, Vector3(0, 0.085, 0.024), Vector3(0.068, 0.115, 0.04), Color("#f8fafc"))
	box(st, Vector3(0, 0.18, 0.0), Vector3(0.072, 0.065, 0.07), Color("#1e293b"))
	box(st, Vector3(0, 0.175, 0.045), Vector3(0.032, 0.022, 0.04), Color("#f97316"))
	box(st, Vector3(-0.055, 0.09, -0.005), Vector3(0.022, 0.09, 0.04), Color("#1e293b"))
	box(st, Vector3(0.055, 0.09, -0.005), Vector3(0.022, 0.09, 0.04), Color("#1e293b"))
	box(st, Vector3(-0.024, 0.012, 0.018), Vector3(0.03, 0.022, 0.05), Color("#f97316"))
	box(st, Vector3(0.024, 0.012, 0.018), Vector3(0.03, 0.022, 0.05), Color("#f97316"))
	return st.commit()


static func polar_bear() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	box(st, Vector3(0, 0.14, 0), Vector3(0.16, 0.13, 0.30), Color("#f1f5f9"))
	box(st, Vector3(0, 0.18, 0.17), Vector3(0.11, 0.10, 0.12), Color("#f8fafc"))
	box(st, Vector3(0, 0.165, 0.24), Vector3(0.07, 0.055, 0.05), Color("#f1f5f9"))
	box(st, Vector3(0, 0.175, 0.268), Vector3(0.03, 0.022, 0.015), Color("#1e293b"))
	box(st, Vector3(-0.042, 0.238, 0.14), Vector3(0.032, 0.028, 0.024), Color("#e2e8f0"))
	box(st, Vector3(0.042, 0.238, 0.14), Vector3(0.032, 0.028, 0.024), Color("#e2e8f0"))
	box(st, Vector3(0, 0.16, -0.16), Vector3(0.04, 0.04, 0.04), Color("#e2e8f0"))
	for sx in [-0.052, 0.052]:
		for sz in [-0.095, 0.095]:
			box(st, Vector3(sx, 0.045, sz), Vector3(0.048, 0.09, 0.048), Color("#e2e8f0"))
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


# เรือหางยาวไทย: ลำเรียวยาวหัวเชิด หลังคาผ้าใบหลากสี
static func longtail_boat() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	box(st, Vector3(0, 0.04, 0), Vector3(0.56, 0.07, 0.14), Color("#78350f"))
	box(st, Vector3(0.32, 0.07, 0), Vector3(0.14, 0.06, 0.08), Color("#facc15"))
	box(st, Vector3(-0.04, 0.12, 0), Vector3(0.28, 0.025, 0.14), Color("#2563eb"))
	box(st, Vector3(-0.32, 0.06, 0), Vector3(0.18, 0.02, 0.02), Color("#94a3b8"))
	return st.commit()


# เรือด่วนเจ้าพระยา: เรือโดยสารสีขาว-ส้มหลังคายาว
static func river_ferry() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	box(st, Vector3(0, 0.05, 0), Vector3(0.72, 0.09, 0.22), Color("#f8fafc"))
	box(st, Vector3(0, 0.13, 0), Vector3(0.52, 0.08, 0.18), Color("#f97316"))
	box(st, Vector3(0, 0.18, 0), Vector3(0.56, 0.025, 0.20), Color("#e2e8f0"))
	box(st, Vector3(0.28, 0.12, 0), Vector3(0.10, 0.07, 0.16), Color("#38bdf8"))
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


static func person(col: Color, variant: int = 0) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var skins := [Color("#f5d0ab"), Color("#e8b88d"), Color("#c68b59"), Color("#fce0c8"), Color("#a66e46"), Color("#f2c29b")]
	var hairs := [Color("#1e293b"), Color("#3b2a20"), Color("#6b4423"), Color("#d4a359"), Color("#9ca3af"), Color("#7c2d12")]
	var pants_cols := [Color("#3a3f55"), Color("#1e293b"), Color("#475569"), Color("#57534e"), Color("#312e81"), Color("#3f3f46")]
	var skin: Color = skins[variant % skins.size()]
	var hair: Color = hairs[(variant / 3) % hairs.size()]
	var role := variant % 16
	var pants: Color = pants_cols[(variant / 5) % pants_cols.size()] if role != 4 else col.darkened(0.15)
	if role == 6:
		pants = Color("#1e293b"); col = Color("#1e3a8a")
	elif role == 7:
		pants = Color("#cbd5e1"); col = Color("#f8fafc")
	elif role == 2:
		pants = Color("#334155"); col = Color("#f59e0b")
	elif role == 8:
		pants = Color("#1e293b"); col = Color("#ffffff")
	elif role == 11:
		pants = Color("#3f4d36"); col = Color("#4b5d46")
	elif role == 14:
		pants = Color("#334155"); col = Color("#10b981")
	box(st, Vector3(0, 0.05, 0), Vector3(0.075 if role == 4 else 0.07, 0.1, 0.055 if role == 4 else 0.05), pants)
	box(st, Vector3(0, 0.15, 0), Vector3(0.1, 0.1, 0.06), col)
	box(st, Vector3(0, 0.235, 0), Vector3(0.06, 0.06, 0.06), skin)
	box(st, Vector3(0, 0.272, 0), Vector3(0.066, 0.022, 0.066), hair)
	match role:
		0:   # กระเป๋าเอกสาร
			box(st, Vector3(0.065, 0.08, 0.01), Vector3(0.02, 0.05, 0.06), Color("#78350f"))
		1:   # เป้สะพายหลัง
			box(st, Vector3(0, 0.15, -0.045), Vector3(0.075, 0.09, 0.03), col.darkened(0.3))
		2:   # หมวกเซฟตี้
			box(st, Vector3(0, 0.28, 0.005), Vector3(0.076, 0.024, 0.082), Color("#facc15"))
		3:   # หมวกปีกกว้างนักท่องเที่ยว
			box(st, Vector3(0, 0.282, 0), Vector3(0.105, 0.012, 0.105), Color("#fde68a"))
			box(st, Vector3(0, 0.295, 0), Vector3(0.065, 0.022, 0.065), Color("#f59e0b"))
		4:   # ผมยาว
			box(st, Vector3(0, 0.22, -0.032), Vector3(0.068, 0.075, 0.02), hair)
		5:   # หมวกแก๊ปนักกีฬา
			box(st, Vector3(0, 0.28, 0.02), Vector3(0.068, 0.015, 0.085), col.lightened(0.2))
		6:   # หมวกตำรวจ
			box(st, Vector3(0, 0.285, 0.005), Vector3(0.074, 0.024, 0.078), Color("#1e293b"))
		7:   # กระเป๋าพยาบาล
			box(st, Vector3(-0.065, 0.08, 0.01), Vector3(0.022, 0.045, 0.055), Color("#ef4444"))
		8:   # หมวกเชฟทรงสูง
			box(st, Vector3(0, 0.295, 0), Vector3(0.062, 0.05, 0.062), Color("#ffffff"))
		9:   # ผ้ากันเปื้อนพ่อค้า/แม่ค้า
			box(st, Vector3(0, 0.13, 0.033), Vector3(0.078, 0.11, 0.012), Color("#fef3c7"))
		10:  # หมวกเบเร่ต์ศิลปิน + กระเป๋าสะพายข้าง
			box(st, Vector3(-0.01, 0.285, 0), Vector3(0.075, 0.022, 0.075), Color("#be123c"))
			box(st, Vector3(0.06, 0.11, 0), Vector3(0.022, 0.06, 0.055), Color("#92400e"))
		11:  # หมวกเหล็กทหาร
			box(st, Vector3(0, 0.28, 0), Vector3(0.078, 0.03, 0.078), Color("#365314"))
		12:  # งอบชาวนาไทย
			pyramid(st, Vector3(0, 0.275, 0), 0.125, 0.045, 0.125, Color("#d97706"))
		13:  # สะพายกีตาร์
			box(st, Vector3(0, 0.16, -0.04), Vector3(0.045, 0.13, 0.025), Color("#b45309"))
		14:  # กล่องส่งอาหาร/พัสดุหลัง
			box(st, Vector3(0, 0.165, -0.055), Vector3(0.08, 0.085, 0.06), Color("#10b981"))
		15:  # ถือร่ม/ไม้เท้า
			box(st, Vector3(0.06, 0.09, 0.02), Vector3(0.016, 0.16, 0.016), Color("#475569"))
	return st.commit()


# ท่อแคปซูลทางเดินบนสถานีอวกาศ (โดมใส) mask: 1 = เหนือ(z-), 2 = ตะวันออก(x+), 4 = ใต้(z+), 8 = ตะวันตก(x-)
static func capsule(mask: int) -> ArrayMesh:
	# ท่อกระจกใสบนสถานีอวกาศ: เห็นยานและนักบินอวกาศที่วิ่งอยู่ข้างใน (พื้นผิว 0 ตัวโครง 1 ไฟ 2 กระจก)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var win := SurfaceTool.new()
	win.begin(Mesh.PRIMITIVE_TRIANGLES)
	var glass := SurfaceTool.new()
	glass.begin(Mesh.PRIMITIVE_TRIANGLES)
	_road_tube(st, win, glass, mask, true)
	var mesh := st.commit()
	win.commit(mesh)
	glass.commit(mesh)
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


# ยานส่วนตัว (คล่องตัว กะทัดรัด ปีกลู่)
static func space_private(col: Color = Color("#38bdf8")) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	box(st, Vector3(0, 0, 0.02), Vector3(0.16, 0.11, 0.48), col)
	box(st, Vector3(0, 0.01, 0.30), Vector3(0.10, 0.07, 0.12), col.lightened(0.18))
	box(st, Vector3(0, 0.075, 0.08), Vector3(0.12, 0.055, 0.22), Color("#9be8ff"))
	box(st, Vector3(0.20, -0.01, -0.08), Vector3(0.26, 0.025, 0.18), Color("#e2e8f0"))
	box(st, Vector3(-0.20, -0.01, -0.08), Vector3(0.26, 0.025, 0.18), Color("#e2e8f0"))
	box(st, Vector3(0, 0, -0.24), Vector3(0.11, 0.07, 0.05), Color("#5ef2ff"))
	return st.commit()


# ยานส่งของขนาดกลาง (ห้องขับหน้า + ตู้สินค้าส้ม/เทา)
static func space_cargo() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	box(st, Vector3(0, 0.02, 0.28), Vector3(0.24, 0.18, 0.20), Color("#e2e8f0"))
	box(st, Vector3(0, 0.07, 0.37), Vector3(0.18, 0.07, 0.05), Color("#38d9f5"))
	box(st, Vector3(0, 0.03, -0.06), Vector3(0.30, 0.24, 0.46), Color("#f59e0b"))
	box(st, Vector3(0, 0.03, -0.06), Vector3(0.32, 0.06, 0.36), Color("#475569"))
	box(st, Vector3(0.22, 0.0, -0.18), Vector3(0.12, 0.10, 0.26), Color("#64748b"))
	box(st, Vector3(-0.22, 0.0, -0.18), Vector3(0.12, 0.10, 0.26), Color("#64748b"))
	box(st, Vector3(0.22, 0.0, -0.32), Vector3(0.09, 0.08, 0.04), Color("#ffb84d"))
	box(st, Vector3(-0.22, 0.0, -0.32), Vector3(0.09, 0.08, 0.04), Color("#ffb84d"))
	return st.commit()


# ยานส่งของขนาดใหญ่ (ลำตัวคู่ 4 ตู้คอนเทนเนอร์ + เครื่องยนต์ใหญ่)
static func space_heavy_cargo() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	box(st, Vector3(0, 0.08, 0.42), Vector3(0.30, 0.18, 0.22), Color("#cbd5e1"))
	box(st, Vector3(0, 0.12, 0.52), Vector3(0.24, 0.07, 0.05), Color("#f6c24a"))
	box(st, Vector3(0, 0.0, -0.04), Vector3(0.18, 0.12, 0.86), Color("#334155"))
	var c_cols := [Color("#3b82f6"), Color("#f97316"), Color("#10b981"), Color("#eab308")]
	for k in 4:
		var sx := -0.19 if (k % 2) == 0 else 0.19
		var sz := 0.12 if k < 2 else -0.22
		box(st, Vector3(sx, 0.04, sz), Vector3(0.22, 0.20, 0.28), c_cols[k])
	for sx in [-0.28, 0.28]:
		box(st, Vector3(sx, 0.02, -0.44), Vector3(0.14, 0.14, 0.24), Color("#475569"))
		box(st, Vector3(sx, 0.02, -0.57), Vector3(0.11, 0.11, 0.05), Color("#ff8c42"))
	return st.commit()


# ยานกองทัพ (ลำเลียงพล VTOL หุ้มเกราะเขียวมะกอก/เทาเข้ม)
static func space_military() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	box(st, Vector3(0, 0.02, 0.0), Vector3(0.32, 0.22, 0.68), Color("#4b5d46"))
	box(st, Vector3(0, 0.05, 0.34), Vector3(0.24, 0.14, 0.18), Color("#3b4a37"))
	box(st, Vector3(0, 0.09, 0.40), Vector3(0.18, 0.07, 0.08), Color("#93c5fd"))
	box(st, Vector3(0, 0.15, -0.05), Vector3(0.18, 0.06, 0.36), Color("#2f3a2c"))
	for sx in [-0.28, 0.28]:
		box(st, Vector3(sx, 0.06, 0.08), Vector3(0.18, 0.06, 0.16), Color("#374151"))
		box(st, Vector3(sx * 1.15, 0.08, 0.08), Vector3(0.14, 0.14, 0.24), Color("#1f2937"))
		box(st, Vector3(sx * 1.15, 0.08, -0.05), Vector3(0.10, 0.10, 0.04), Color("#f6c24a"))
	box(st, Vector3(0, 0.14, -0.32), Vector3(0.28, 0.04, 0.14), Color("#4b5d46"))
	return st.commit()


# ยานรบ (เครื่องบินขับไล่ปีกสามเหลี่ยมความเร็วสูง)
static func space_fighter() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	box(st, Vector3(0, 0, 0.04), Vector3(0.14, 0.10, 0.62), Color("#1e293b"))
	box(st, Vector3(0, -0.01, 0.40), Vector3(0.08, 0.06, 0.16), Color("#da3832"))
	box(st, Vector3(0, 0.07, 0.14), Vector3(0.09, 0.06, 0.22), Color("#f6c24a"))
	box(st, Vector3(0.24, -0.01, -0.08), Vector3(0.38, 0.025, 0.28), Color("#334155"))
	box(st, Vector3(-0.24, -0.01, -0.08), Vector3(0.38, 0.025, 0.28), Color("#334155"))
	box(st, Vector3(0.34, 0.02, -0.14), Vector3(0.14, 0.025, 0.14), Color("#da3832"))
	box(st, Vector3(-0.34, 0.02, -0.14), Vector3(0.14, 0.025, 0.14), Color("#da3832"))
	box(st, Vector3(0.08, 0.10, -0.24), Vector3(0.025, 0.14, 0.14), Color("#475569"))
	box(st, Vector3(-0.08, 0.10, -0.24), Vector3(0.025, 0.14, 0.14), Color("#475569"))
	box(st, Vector3(0.045, 0, -0.30), Vector3(0.05, 0.05, 0.05), Color("#38bdf8"))
	box(st, Vector3(-0.045, 0, -0.30), Vector3(0.05, 0.05, 0.05), Color("#38bdf8"))
	return st.commit()


# เฮลิคอปเตอร์ (ลำตัวขาว/ฟ้า ห้องนักบินกระจก ใบพัดบน-หาง และขาตั้ง)
static func helicopter() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	box(st, Vector3(0, 0.06, 0.02), Vector3(0.18, 0.14, 0.34), Color("#f8fafc"))
	box(st, Vector3(0, 0.08, 0.16), Vector3(0.15, 0.10, 0.14), Color("#38d9f5"))
	box(st, Vector3(0, 0.05, 0.02), Vector3(0.19, 0.035, 0.30), Color("#2563eb"))
	box(st, Vector3(0, 0.08, -0.26), Vector3(0.06, 0.06, 0.28), Color("#e2e8f0"))
	box(st, Vector3(0, 0.14, -0.38), Vector3(0.03, 0.10, 0.07), Color("#ef4444"))
	box(st, Vector3(0, 0.15, 0.0), Vector3(0.04, 0.05, 0.04), Color("#334155"))
	box(st, Vector3(0, 0.18, 0.0), Vector3(0.56, 0.015, 0.045), Color("#1e293b"))
	box(st, Vector3(0, 0.18, 0.0), Vector3(0.045, 0.015, 0.56), Color("#1e293b"))
	for sx in [-0.09, 0.09]:
		box(st, Vector3(sx, -0.02, 0.02), Vector3(0.02, 0.02, 0.28), Color("#475569"))
	return st.commit()


# เครื่องบินโดยสาร/ขนส่ง (ลำตัวยาว ปีกเฉียง เครื่องยนต์ใต้ปีก และหางตั้ง)
static func airplane() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	box(st, Vector3(0, 0.04, 0.0), Vector3(0.16, 0.15, 0.72), Color("#f8fafc"))
	box(st, Vector3(0, 0.05, 0.0), Vector3(0.165, 0.035, 0.62), Color("#2563eb"))
	box(st, Vector3(0, 0.03, 0.38), Vector3(0.11, 0.10, 0.14), Color("#f1f5f9"))
	box(st, Vector3(0, 0.07, 0.34), Vector3(0.12, 0.045, 0.09), Color("#38d9f5"))
	box(st, Vector3(0.32, 0.02, -0.02), Vector3(0.54, 0.025, 0.20), Color("#cbd5e1"))
	box(st, Vector3(-0.32, 0.02, -0.02), Vector3(0.54, 0.025, 0.20), Color("#cbd5e1"))
	for sx in [-0.22, 0.22]:
		box(st, Vector3(sx, -0.02, 0.03), Vector3(0.07, 0.07, 0.15), Color("#475569"))
		box(st, Vector3(sx, -0.02, -0.05), Vector3(0.05, 0.05, 0.03), Color("#f6c24a"))
	box(st, Vector3(0, 0.16, -0.30), Vector3(0.03, 0.16, 0.14), Color("#2563eb"))
	box(st, Vector3(0, 0.06, -0.32), Vector3(0.26, 0.02, 0.10), Color("#cbd5e1"))
	return st.commit()


# เครื่องบินขับไล่ F-22 Raptor (เทาสเตลท์ ปีกสี่เหลี่ยมคางหมู หางคู่เอียง ห้องนักบินทอง ท่อไอพ่นคู่)
static func jet_f22() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	box(st, Vector3(0, 0.01, 0.02), Vector3(0.18, 0.08, 0.62), Color("#64748b"))
	box(st, Vector3(0, 0.0, 0.39), Vector3(0.09, 0.055, 0.16), Color("#475569"))
	box(st, Vector3(0, 0.06, 0.16), Vector3(0.09, 0.05, 0.20), Color("#eab308"))
	box(st, Vector3(0.24, 0.0, -0.05), Vector3(0.42, 0.022, 0.28), Color("#94a3b8"))
	box(st, Vector3(-0.24, 0.0, -0.05), Vector3(0.42, 0.022, 0.28), Color("#94a3b8"))
	box(st, Vector3(0.15, 0.0, -0.28), Vector3(0.22, 0.02, 0.13), Color("#64748b"))
	box(st, Vector3(-0.15, 0.0, -0.28), Vector3(0.22, 0.02, 0.13), Color("#64748b"))
	box(st, Vector3(0.09, 0.09, -0.25), Vector3(0.025, 0.14, 0.15), Color("#475569"))
	box(st, Vector3(-0.09, 0.09, -0.25), Vector3(0.025, 0.14, 0.15), Color("#475569"))
	box(st, Vector3(0.05, 0.005, -0.31), Vector3(0.055, 0.045, 0.05), Color("#38bdf8"))
	box(st, Vector3(-0.05, 0.005, -0.31), Vector3(0.055, 0.045, 0.05), Color("#38bdf8"))
	return st.commit()


# เครื่องบินขับไล่ F-16 Fighting Falcon (เพรียวบาง หางเดี่ยวสูง ท่อไอพ่นเดี่ยว)
static func jet_f16() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	box(st, Vector3(0, 0.01, 0.0), Vector3(0.13, 0.085, 0.60), Color("#cbd5e1"))
	box(st, Vector3(0, 0.005, 0.36), Vector3(0.075, 0.055, 0.15), Color("#334155"))
	box(st, Vector3(0, 0.065, 0.14), Vector3(0.08, 0.055, 0.18), Color("#7dd3fc"))
	box(st, Vector3(0.22, 0.0, -0.04), Vector3(0.36, 0.02, 0.24), Color("#94a3b8"))
	box(st, Vector3(-0.22, 0.0, -0.04), Vector3(0.36, 0.02, 0.24), Color("#94a3b8"))
	box(st, Vector3(0.13, 0.0, -0.26), Vector3(0.18, 0.018, 0.10), Color("#94a3b8"))
	box(st, Vector3(-0.13, 0.0, -0.26), Vector3(0.18, 0.018, 0.10), Color("#94a3b8"))
	box(st, Vector3(0, 0.11, -0.24), Vector3(0.025, 0.16, 0.15), Color("#475569"))
	box(st, Vector3(0, 0.01, -0.32), Vector3(0.065, 0.065, 0.06), Color("#f97316"))
	return st.commit()


# ตัวละครนายกเมือง: สูทน้ำเงิน เนคไททอง
static func mayor_avatar() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	box(st, Vector3(-0.04, 0.08, 0), Vector3(0.055, 0.16, 0.06), Color("#1e293b"))
	box(st, Vector3(0.04, 0.08, 0), Vector3(0.055, 0.16, 0.06), Color("#1e293b"))
	box(st, Vector3(0, 0.24, 0), Vector3(0.16, 0.18, 0.09), Color("#1d4ed8"))
	box(st, Vector3(0, 0.24, 0.046), Vector3(0.035, 0.13, 0.015), Color("#f6c24a"))
	box(st, Vector3(0, 0.39, 0), Vector3(0.11, 0.11, 0.11), Color("#f5cfa8"))
	box(st, Vector3(0, 0.445, -0.01), Vector3(0.115, 0.045, 0.115), Color("#1e293b"))
	return st.commit()


# พระสงฆ์: จีวรสีส้ม-ทอง + บาตร
static func monk() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	box(st, Vector3(0, 0.09, 0), Vector3(0.085, 0.16, 0.065), Color("#ea580c"))
	box(st, Vector3(0, 0.18, 0), Vector3(0.095, 0.08, 0.07), Color("#f59e0b"))
	box(st, Vector3(0, 0.25, 0), Vector3(0.068, 0.068, 0.068), Color("#f5cfa8"))
	box(st, Vector3(0, 0.175, 0.048), Vector3(0.045, 0.038, 0.045), Color("#334155"))
	return st.commit()


# ซอมบี้: ผิวเขียวหม่น เสื้อผ้าขาด ยื่นแขนไปข้างหน้า
static func zombie() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	box(st, Vector3(0, 0.08, 0), Vector3(0.07, 0.14, 0.055), Color("#334155"))
	box(st, Vector3(0, 0.18, 0), Vector3(0.085, 0.10, 0.06), Color("#475569"))
	box(st, Vector3(0, 0.26, 0.01), Vector3(0.072, 0.072, 0.072), Color("#65a30d"))
	box(st, Vector3(-0.045, 0.19, 0.065), Vector3(0.025, 0.028, 0.10), Color("#65a30d"))
	box(st, Vector3(0.045, 0.19, 0.065), Vector3(0.025, 0.028, 0.10), Color("#65a30d"))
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


# ================================================================ ตัวสร้างโมเดลสิ่งปลูกสร้างเสริม (catalog.gd) แบบพารามิเตอร์
# แต่ละชั้นมีชุดสีและฐานต่างกัน แต่ละชนิดมีรูปทรง (motif) ที่ต่างกันตามลำดับในกลุ่มชั้น+ชนิด
const TH := {
	1: {"walls": ["#f3e9d2", "#cfe3f1", "#f3cfd0", "#e8c88f", "#d9e2c5", "#f1f1f1"], "roofs": ["#b5523b", "#5b6b7a", "#8a4a2d", "#4f7a4a", "#6a4b3a"], "acc": ["#e0463a", "#3a7ad1", "#f0b429", "#2fa36b", "#9b59b6"]},
	2: {"walls": ["#ffffff", "#e6f4ff", "#fff3e0", "#e8f7f1"], "roofs": ["#e8573c", "#2c7fb8", "#f2a93b", "#1f9d8a"], "acc": ["#ff7a59", "#ffd166", "#4dd0e1", "#9ee493"]},
	0: {"walls": ["#6a5f55", "#7a6c5e", "#5a524c", "#85705a"], "roofs": ["#3d3631", "#4a3f36", "#2f2b28"], "acc": ["#ffb347", "#ff8a3d", "#ffd27a", "#d9a05b"]},
	3: {"walls": ["#eaf7f5", "#cfeff0", "#f0e6d6", "#d8e8f7"], "roofs": ["#3fb6b0", "#5aa9d6", "#e07a8f", "#f0b45a"], "acc": ["#ff7a8a", "#ffd166", "#4dd0e1", "#a5d6a7"]},
	5: {"walls": ["#ffffff", "#eaf6ff", "#fdeff7", "#f1f9e8"], "roofs": ["#8fd3ff", "#c9a8ff", "#ffc2d9", "#ffe08a"], "acc": ["#4dd0e1", "#ff8fb1", "#ffd166", "#a5e6a0"]},
	4: {"walls": ["#e6e6ea", "#d4d6dc", "#c4c8d2", "#efe9dc"], "roofs": ["#5a6278", "#7a8196", "#4a5166", "#9aa0b0"], "acc": ["#ff8a3d", "#4dc3ff", "#ffd166", "#b58cff"]},
}
const WHITE_LIGHT := Color(1, 1, 1)


static func _pc(th: Dictionary, key: String, n: int) -> Color:
	var a: Array = th[key]
	return Color.html(a[n % a.size()])


# โดมกระจกครึ่งทรงกลม (พื้นผิวกระจกโปร่งใส) ครอบอาคารใต้น้ำ/อวกาศ
static func _glass_dome(glass: SurfaceTool, r: float, h: float, col: Color, y0: float = 0.04) -> void:
	for j in 3:
		var ph0 := (PI * 0.5) * j / 3.0
		var ph1 := (PI * 0.5) * (j + 1) / 3.0
		var pm := (ph0 + ph1) * 0.5
		for k in 10:
			var t0 := TAU * k / 10.0
			var t1 := TAU * (k + 1) / 10.0
			var tm := (t0 + t1) * 0.5
			var q00 := Vector3(cos(ph0) * cos(t0) * r, y0 + sin(ph0) * h, cos(ph0) * sin(t0) * r)
			var q01 := Vector3(cos(ph0) * cos(t1) * r, y0 + sin(ph0) * h, cos(ph0) * sin(t1) * r)
			var q11 := Vector3(cos(ph1) * cos(t1) * r, y0 + sin(ph1) * h, cos(ph1) * sin(t1) * r)
			var q10 := Vector3(cos(ph1) * cos(t0) * r, y0 + sin(ph1) * h, cos(ph1) * sin(t0) * r)
			_quad(glass, q00, q01, q11, q10, col, Vector3(cos(pm) * cos(tm), sin(pm), cos(pm) * sin(tm)))


# พืชตามชั้น: ต้นไม้ / เห็ด / ปะการังสาหร่าย / ต้นไม้โดม
static func _plant(st: SurfaceTool, p: Vector3, sc: float, layer: int, rng: RandomNumberGenerator) -> void:
	if layer == 0:
		cylinder(st, p, 0.025 * sc, 0.1 * sc, Color("#e8dcc4"), 5)
		cone(st, p + Vector3(0, 0.1 * sc, 0), 0.09 * sc, 0.07 * sc, Color.from_hsv(rng.randf_range(0.0, 0.12), 0.5, 0.85), 6, true)
	elif layer == 3:
		var cc := Color.from_hsv(rng.randf_range(0.9, 1.05) - floorf(rng.randf_range(0.9, 1.05)), 0.55, 0.95)
		cone(st, p, 0.06 * sc, 0.26 * sc, cc, 5, true)
		cone(st, p + Vector3(0.07 * sc, 0, 0.03 * sc), 0.04 * sc, 0.16 * sc, cc.lightened(0.15), 5, true)
	elif layer == 4:
		cylinder(st, p, 0.02 * sc, 0.08 * sc, Color("#7a5a3a"), 5)
		cone(st, p + Vector3(0, 0.07 * sc, 0), 0.12 * sc, 0.16 * sc, Color("#49c46b"), 6, true)
	else:
		_tree(st, p, sc * 0.8, rng)


static func _cat_base(st: SurfaceTool, win: SurfaceTool, layer: int, wide: bool = true) -> void:
	if layer == 2:      # เกาะลอย: จานลอยสีขาว + ท้องกรวยสีฟ้า + ไฟท้อง
		cylinder(st, Vector3(0, 0, 0), 0.47, 0.06, Color("#f2f6fa"), 10)
		cone(st, Vector3(0, 0, 0), 0.4, 0.2, Color("#7fd4e6"), 10, false)
		box(win, Vector3(0, -0.12, 0), Vector3(0.1, 0.03, 0.1), WHITE_LIGHT)
	elif layer == 0:    # ถ้ำ: แท่นหิน + ไฟสีส้มที่ขอบ
		box(st, Vector3(0, 0.03, 0), Vector3(0.98, 0.06, 0.98), Color("#3a3430"))
		box(win, Vector3(0, 0.065, 0.47), Vector3(0.7, 0.012, 0.03), WHITE_LIGHT)
	elif layer == 3:    # พื้นทะเล: แท่นทราย
		box(st, Vector3(0, 0.02, 0), Vector3(0.98, 0.04, 0.98), Color("#c9b98a"))
	elif layer == 4:    # ดวงจันทร์: ฐานโมดูล Sci-Fi ขาตั้ง 4 มุม + แท่นปรับความดัน + แถบไฟขอบ
		box(st, Vector3(0, 0.014, 0), Vector3(0.96, 0.028, 0.96), Color("#5c6370"))
		box(st, Vector3(0, 0.042, 0), Vector3(0.84, 0.034, 0.84), Color("#d4dde8"))
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				box(st, Vector3(sx * 0.44, 0.03, sz * 0.44), Vector3(0.11, 0.06, 0.11), Color("#3b4454"))
				box(st, Vector3(sx * 0.44, 0.062, sz * 0.44), Vector3(0.06, 0.01, 0.06), Color("#7fd6cf"))
		box(win, Vector3(0, 0.061, 0.415), Vector3(0.68, 0.012, 0.024), WHITE_LIGHT)
		box(win, Vector3(0, 0.061, -0.415), Vector3(0.68, 0.012, 0.024), WHITE_LIGHT)
	elif layer == 5:    # บรรยากาศ: แท่นลอยฟ้า + ใบพัด/ไอพ่น 4 มุมให้เห็นชัดเจนว่าลอยอยู่
		cylinder(st, Vector3(0, 0.01, 0), 0.44, 0.07, Color("#dce7f5"), 10)
		cone(st, Vector3(0, -0.02, 0), 0.34, 0.18, Color("#56708c"), 10, false)
		cone(win, Vector3(0, -0.18, 0), 0.14, 0.14, WHITE_LIGHT, 8, false)
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				var pp := Vector3(sx * 0.38, 0.01, sz * 0.38)
				cylinder(st, pp, 0.11, 0.06, Color("#3a4b63"), 8)
				box(st, pp + Vector3(0, 0.055, 0), Vector3(0.18, 0.014, 0.032), Color("#9fd8ff"))
				box(st, pp + Vector3(0, 0.055, 0), Vector3(0.032, 0.014, 0.18), Color("#9fd8ff"))
				cone(win, pp + Vector3(0, -0.07, 0), 0.065, 0.12, WHITE_LIGHT, 6, false)
	else:               # พื้นดิน: ลานปูนบางๆ
		box(st, Vector3(0, 0.012, 0), Vector3(0.94, 0.024, 0.94), Color("#cfcdc3"))


# แถบหน้าต่างเรืองแสงตามชั้น (หน้า +z และ +x)
static func _win_strips(win: SurfaceTool, w: float, d: float, y0: float, fh: float, floors: int) -> void:
	for f in floors:
		var y := y0 + fh * (f + 0.55)
		box(win, Vector3(0, y, d * 0.5 + 0.004), Vector3(w * 0.78, fh * 0.34, 0.012), WHITE_LIGHT)
		box(win, Vector3(w * 0.5 + 0.004, y, 0), Vector3(0.012, fh * 0.34, d * 0.78), WHITE_LIGHT)


static func _cat_home(st: SurfaceTool, win: SurfaceTool, glass: SurfaceTool, d: Dictionary, th: Dictionary) -> void:
	var layer: int = d["layer"]
	var n: int = d["n"]
	var s: float = float(d["stat"])
	var f := clampi(int(1.0 + log(maxf(s, 1.0) / 1.5) * 1.6), 1, 14)
	var maxh := 0.5 if layer == 3 else (1.35 if layer == 4 else (0.8 if layer == 0 else 1.9))
	var fh := minf(0.19, maxh / f)
	var w := clampf(0.78 - f * 0.03, 0.42, 0.78)
	var dd := clampf(w * (0.8 + 0.1 * (n % 3)), 0.4, 0.8)
	var wall := _pc(th, "walls", n)
	var roof := _pc(th, "roofs", n * 3 + 1)
	var acc := _pc(th, "acc", n)
	var y := 0.05
	var tiers := 1 if f <= 5 else (2 if f <= 9 else 3)
	var per := int(ceil(float(f) / tiers))
	var fl_left := f
	var tw := w
	var tdp := dd
	for t in tiers:
		var fc := mini(per, fl_left)
		if fc <= 0:
			break
		box(st, Vector3(0, y + fc * fh * 0.5, 0), Vector3(tw, fc * fh, tdp), wall.darkened(0.04 * t))
		_win_strips(win, tw, tdp, y, fh, fc)
		if n % 3 == 0 and fc >= 2:   # ระเบียง
			for q in range(1, fc, 2):
				box(st, Vector3(0, y + fh * q, tdp * 0.5 + 0.03), Vector3(tw * 0.9, 0.025, 0.06), acc)
		y += fc * fh
		fl_left -= fc
		tw *= 0.74
		tdp *= 0.74
	# หลังคา
	var rt := n % 5
	var topw := tw / 0.74
	var topd := tdp / 0.74
	if layer == 4:   # ดวงจันทร์: โดมปรับความดัน + แผงโซลาร์/เสาสัญญาณ Sci-Fi
		var dr := minf(topw, topd) * 0.52
		cylinder(st, Vector3(0, y, 0), dr, 0.04, Color("#607087"), 8)
		cone(st, Vector3(0, y + 0.04, 0), dr * 0.92, 0.13 + 0.02 * mini(f, 3), Color("#e6eef8"), 8, true)
		cylinder(st, Vector3(dr * 0.45, y + 0.04, 0), 0.014, 0.16, Color("#b9c7da"), 4)
		box(win, Vector3(dr * 0.45, y + 0.21, 0), Vector3(0.04, 0.04, 0.04), WHITE_LIGHT)
		box(st, Vector3(-dr * 0.42, y + 0.08, 0), Vector3(0.16, 0.015, 0.22), Color("#264c8f"))
	elif rt == 0:
		box(st, Vector3(0, y + 0.02, 0), Vector3(topw + 0.04, 0.04, topd + 0.04), roof)
	elif rt == 1:
		pyramid(st, Vector3(0, y, 0), topw + 0.06, topd + 0.06, 0.16 + 0.02 * mini(f, 4), roof)
	elif rt == 2:
		pyramid(st, Vector3(0, y, 0), topw + 0.08, topd + 0.08, 0.1, roof)
		box(st, Vector3(0, y + 0.02, 0), Vector3(topw, 0.04, topd), wall)
	elif rt == 3:
		cone(st, Vector3(0, y, 0), minf(topw, topd) * 0.55, 0.16, roof, 8, true)
	else:
		box(st, Vector3(0, y + 0.02, 0), Vector3(topw + 0.04, 0.04, topd + 0.04), roof)
		cylinder(st, Vector3(topw * 0.25, y + 0.04, 0), 0.03, 0.12, acc, 5)
	if layer == 2 and f >= 3:   # เสาอากาศ
		cylinder(st, Vector3(0, y, 0), 0.012, 0.2, Color("#cfd8e6"), 4)
		box(win, Vector3(0, y + 0.21, 0), Vector3(0.04, 0.04, 0.04), WHITE_LIGHT)
	if layer == 0:   # ท่อระบายอากาศ
		cylinder(st, Vector3(-w * 0.3, y, dd * 0.2), 0.04, 0.12, Color("#55504b"), 5)
	if layer == 4:   # ประตู airlock โลหะพร้อมแถบไฟ
		box(st, Vector3(0, 0.095, dd * 0.5 + 0.02), Vector3(0.16, 0.10, 0.05), Color("#8c9cb2"))
		box(win, Vector3(0, 0.115, dd * 0.5 + 0.048), Vector3(0.10, 0.035, 0.01), WHITE_LIGHT)
	else:
		box(st, Vector3(0, 0.09, dd * 0.5 + 0.005), Vector3(0.12, 0.08, 0.012), Color("#5a4636"))   # ประตู
	if layer == 3:
		_glass_dome(glass, 0.47, minf(0.95, maxh + 0.25), Color(0.55, 0.85, 1.0, 0.11))


static func _cat_shop(st: SurfaceTool, win: SurfaceTool, glass: SurfaceTool, d: Dictionary, th: Dictionary) -> void:
	var layer: int = d["layer"]
	var n: int = d["n"]
	var s: float = float(d["stat"])
	var big := s >= 2.5
	var w := 0.82 if big else 0.7
	var dd := 0.62 if big else 0.5
	var h := 0.55 if big else (0.28 + 0.06 * minf(s, 2.0))
	if layer == 3 or layer == 4:
		h = minf(h, 0.38)
	var wall := _pc(th, "walls", n + 1)
	var acc := _pc(th, "acc", n)
	var acc2 := _pc(th, "acc", n + 2)
	box(st, Vector3(0, 0.05 + h * 0.5, -0.04), Vector3(w, h, dd), wall)
	box(st, Vector3(0, 0.05 + h + 0.015, -0.04), Vector3(w + 0.05, 0.03, dd + 0.05), _pc(th, "roofs", n))
	if layer == 4:   # ดวงจันทร์: กันสาดโลหะนีออน + ลังคาร์โก้ Sci-Fi
		box(st, Vector3(0, 0.05 + h * 0.64, dd * 0.5 + 0.05), Vector3(w + 0.04, 0.035, 0.18), Color("#6d7e96"))
		box(win, Vector3(0, 0.05 + h * 0.64, dd * 0.5 + 0.145), Vector3(w, 0.016, 0.016), WHITE_LIGHT)
	else:
		for k in 4:   # ผ้าใบกันสาดลายสลับสี
			box(st, Vector3(-w * 0.375 + w * 0.25 * k, 0.05 + h * 0.62, dd * 0.5 - 0.02 + 0.07), Vector3(w * 0.25, 0.03, 0.18), acc if k % 2 == 0 else acc2)
	box(win, Vector3(0, 0.05 + h * 0.3, dd * 0.5 - 0.04 + 0.006), Vector3(w * 0.7, h * 0.25, 0.012), WHITE_LIGHT)
	box(st, Vector3(0, 0.05 + h + 0.1, -0.04), Vector3(w * 0.5, 0.1, 0.05), acc)   # ป้ายร้าน
	box(win, Vector3(0, 0.05 + h + 0.1, -0.04 + 0.027), Vector3(w * 0.4, 0.05, 0.01), WHITE_LIGHT)
	if big:
		box(st, Vector3(w * 0.3, 0.05 + h + 0.2, -0.04), Vector3(0.1, 0.3, 0.1), _pc(th, "roofs", n + 2))
	if n % 2 == 0:
		if layer == 4:
			box(st, Vector3(w * 0.40, 0.10, dd * 0.5 + 0.06), Vector3(0.10, 0.09, 0.10), Color("#dbe5f0"))
			box(st, Vector3(w * 0.40, 0.145, dd * 0.5 + 0.06), Vector3(0.105, 0.018, 0.105), Color("#ff9d3b"))
		else:
			cylinder(st, Vector3(w * 0.42, 0.05, dd * 0.5 + 0.06), 0.045, 0.12, Color("#8a5a2b"), 5)   # โต๊ะ/ถัง
	if layer == 3:
		_glass_dome(glass, 0.47, 0.6, Color(0.55, 0.85, 1.0, 0.11))


static func _cat_tour(st: SurfaceTool, win: SurfaceTool, glass: SurfaceTool, d: Dictionary, th: Dictionary) -> void:
	var layer: int = d["layer"]
	var n: int = d["n"]
	var m: int = (d["motif"] + n) % 8
	var wall := _pc(th, "walls", n)
	var roof := _pc(th, "roofs", n + 2)
	var acc := _pc(th, "acc", n)
	var acc2 := _pc(th, "acc", n + 1)
	match m:
		0:   # ชิงช้าสวรรค์
			cylinder(st, Vector3(0, 0.05, 0), 0.03, 0.5, Color("#8d9099"), 5)
			for k in 12:
				var a := TAU * k / 12.0
				box(st, Vector3(cos(a) * 0.32, 0.55 + sin(a) * 0.32, 0), Vector3(0.07, 0.07, 0.05), acc if k % 2 == 0 else acc2)
			box(st, Vector3(0, 0.55, 0), Vector3(0.64, 0.025, 0.025), Color("#cfd3da"))
			box(st, Vector3(0, 0.55, 0), Vector3(0.025, 0.64, 0.025), Color("#cfd3da"))
			box(win, Vector3(0, 0.55, 0.03), Vector3(0.06, 0.06, 0.02), WHITE_LIGHT)
		1:   # เจดีย์/หอซ้อนชั้น
			for k in 4:
				var wd := 0.6 - 0.12 * k
				box(st, Vector3(0, 0.12 + 0.2 * k, 0), Vector3(wd, 0.14, wd), wall)
				pyramid(st, Vector3(0, 0.19 + 0.2 * k, 0), wd + 0.16, wd + 0.16, 0.09, roof)
			cylinder(st, Vector3(0, 0.95, 0), 0.015, 0.14, Color("#f0c040"), 4)
			box(win, Vector3(0, 0.12, 0.31), Vector3(0.14, 0.1, 0.012), WHITE_LIGHT)
		2:   # อาคารโดม
			box(st, Vector3(0, 0.2, 0), Vector3(0.7, 0.3, 0.7), wall)
			cone(st, Vector3(0, 0.35, 0), 0.34, 0.3, roof, 10, true)
			cylinder(st, Vector3(0, 0.65, 0), 0.012, 0.18, acc, 4)
			box(win, Vector3(0, 0.2, 0.355), Vector3(0.4, 0.12, 0.012), WHITE_LIGHT)
		3:   # หอคอยสูง
			cone(st, Vector3(0, 0.05, 0), 0.2, 0.55, wall, 6, true)
			cylinder(st, Vector3(0, 0.6, 0), 0.22, 0.09, acc, 8)
			cone(st, Vector3(0, 0.69, 0), 0.14, 0.4, roof, 6, true)
			box(win, Vector3(0, 0.645, 0), Vector3(0.46, 0.03, 0.46), WHITE_LIGHT)
		4:   # ซุ้มประตู + รูปปั้น
			for sx in [-0.3, 0.3]:
				box(st, Vector3(sx, 0.3, 0), Vector3(0.14, 0.5, 0.2), wall)
			box(st, Vector3(0, 0.6, 0), Vector3(0.8, 0.12, 0.24), roof)
			cylinder(st, Vector3(0, 0.66, 0), 0.05, 0.22, acc, 6)
			cone(st, Vector3(0, 0.88, 0), 0.07, 0.1, acc2, 6, true)
			box(win, Vector3(0, 0.12, 0), Vector3(0.4, 0.02, 0.02), WHITE_LIGHT)
		5:   # เต็นท์การแสดง
			pyramid(st, Vector3(0, 0.3, 0), 0.8, 0.8, 0.4, acc)
			pyramid(st, Vector3(0, 0.3, 0), 0.82, 0.82, 0.2, acc2)
			box(st, Vector3(0, 0.17, 0), Vector3(0.7, 0.26, 0.7), wall)
			for sx in [-0.36, 0.36]:
				cylinder(st, Vector3(sx, 0.05, 0.36), 0.012, 0.32, Color("#e8e8e8"), 4)
				box(st, Vector3(sx, 0.4, 0.36), Vector3(0.1, 0.06, 0.012), acc)
			box(win, Vector3(0, 0.15, 0.355), Vector3(0.3, 0.18, 0.012), WHITE_LIGHT)
		6:   # พิพิธภัณฑ์ขั้นบันได + เสา
			box(st, Vector3(0, 0.1, 0), Vector3(0.9, 0.1, 0.7), Color("#d9d4c8"))
			box(st, Vector3(0, 0.2, 0), Vector3(0.74, 0.12, 0.56), wall)
			for k in 4:
				cylinder(st, Vector3(-0.27 + 0.18 * k, 0.26, 0.2), 0.035, 0.3, Color("#f4f1ea"), 6)
			pyramid(st, Vector3(0, 0.56, 0.1), 0.8, 0.34, 0.2, roof)
			box(win, Vector3(0, 0.3, 0.1), Vector3(0.5, 0.1, 0.012), WHITE_LIGHT)
		_:   # ลานน้ำพุ/สระ
			box(st, Vector3(0, 0.06, 0), Vector3(0.88, 0.07, 0.88), wall)
			box(st, Vector3(0, 0.1, 0), Vector3(0.72, 0.03, 0.72), Color("#4aa8e0"))
			cylinder(st, Vector3(0, 0.1, 0), 0.07, 0.2, Color("#cfd3da"), 6)
			cone(st, Vector3(0, 0.3, 0), 0.1, 0.12, Color("#a9e0ff"), 6, true)
			for k in 4:
				var a := TAU * k / 4.0 + 0.4
				box(st, Vector3(cos(a) * 0.36, 0.13, sin(a) * 0.36), Vector3(0.08, 0.08, 0.08), acc)
	if layer == 3:
		_glass_dome(glass, 0.48, 0.95, Color(0.55, 0.85, 1.0, 0.1))


static func _cat_svc(st: SurfaceTool, win: SurfaceTool, glass: SurfaceTool, d: Dictionary, th: Dictionary) -> void:
	var layer: int = d["layer"]
	var n: int = d["n"]
	var m: int = (d["motif"] + n) % 6
	var wall := _pc(th, "walls", n)
	var acc := _pc(th, "acc", n)
	match m:
		0:   # โรงพยาบาล: ตัวตึกขาว + กากบาทแดง
			box(st, Vector3(0, 0.3, 0), Vector3(0.8, 0.5, 0.6), Color("#f4f6f8"))
			box(st, Vector3(0.36, 0.55, 0), Vector3(0.18, 0.3, 0.5), Color("#dfe6ef"))
			box(st, Vector3(0, 0.3, 0.305), Vector3(0.22, 0.07, 0.012), Color("#e0463a"))
			box(st, Vector3(0, 0.3, 0.305), Vector3(0.07, 0.22, 0.012), Color("#e0463a"))
			box(win, Vector3(-0.22, 0.3, 0.305), Vector3(0.22, 0.2, 0.012), WHITE_LIGHT)
			box(win, Vector3(0.22, 0.3, 0.305), Vector3(0.18, 0.2, 0.012), WHITE_LIGHT)
		1:   # สถานีตำรวจ: ตัวตึกน้ำเงิน + ไฟวับ
			box(st, Vector3(0, 0.22, 0), Vector3(0.8, 0.34, 0.6), Color("#3a5fa8"))
			box(st, Vector3(0, 0.42, 0), Vector3(0.84, 0.06, 0.64), Color("#2a3f6f"))
			box(st, Vector3(0, 0.5, 0), Vector3(0.1, 0.08, 0.1), Color("#e0463a"))
			box(win, Vector3(0, 0.56, 0), Vector3(0.07, 0.05, 0.07), WHITE_LIGHT)
			box(win, Vector3(0, 0.22, 0.305), Vector3(0.5, 0.12, 0.012), WHITE_LIGHT)
		2:   # ห้องสมุด/ศูนย์ความรู้: เสา + หน้าจั่ว
			box(st, Vector3(0, 0.12, 0), Vector3(0.84, 0.14, 0.64), Color("#d9d4c8"))
			box(st, Vector3(0, 0.3, -0.04), Vector3(0.66, 0.26, 0.5), wall)
			for k in 5:
				cylinder(st, Vector3(-0.28 + 0.14 * k, 0.19, 0.24), 0.028, 0.3, Color("#f4f1ea"), 6)
			pyramid(st, Vector3(0, 0.5, 0.1), 0.8, 0.5, 0.18, acc)
			box(win, Vector3(0, 0.32, 0.215), Vector3(0.4, 0.1, 0.012), WHITE_LIGHT)
		3:   # สถานีกู้ภัย: ตัวตึกแดง + หอสูง
			box(st, Vector3(-0.08, 0.24, 0), Vector3(0.62, 0.38, 0.6), Color("#c8372d"))
			box(st, Vector3(0.34, 0.45, 0), Vector3(0.2, 0.8, 0.2), Color("#a52b23"))
			for k in 2:
				box(st, Vector3(-0.26 + 0.3 * k, 0.17, 0.305), Vector3(0.22, 0.22, 0.012), Color("#e8e8e8"))
			box(win, Vector3(0.34, 0.88, 0), Vector3(0.14, 0.05, 0.14), WHITE_LIGHT)
		4:   # ศูนย์ชุมชน: อาคารต่ำกว้าง + โดมเล็ก
			box(st, Vector3(0, 0.2, 0), Vector3(0.86, 0.26, 0.6), wall)
			cone(st, Vector3(0, 0.33, 0), 0.24, 0.22, acc, 8, true)
			box(st, Vector3(0, 0.34, 0), Vector3(0.9, 0.04, 0.64), _pc(th, "roofs", n))
			box(win, Vector3(0, 0.2, 0.305), Vector3(0.6, 0.12, 0.012), WHITE_LIGHT)
		_:   # ศูนย์ควบคุม: หอ + จานดาวเทียม
			box(st, Vector3(0, 0.15, 0), Vector3(0.7, 0.2, 0.6), wall)
			cylinder(st, Vector3(0, 0.25, 0), 0.1, 0.6, Color("#cfd8e6"), 6)
			cone(st, Vector3(0.0, 0.85, 0), 0.22, 0.16, Color("#e8ecf4"), 10, false)
			cylinder(st, Vector3(0, 0.85, 0), 0.015, 0.2, acc, 4)
			box(win, Vector3(0, 0.15, 0.305), Vector3(0.5, 0.1, 0.012), WHITE_LIGHT)
	if layer == 3:
		_glass_dome(glass, 0.48, 0.95, Color(0.55, 0.85, 1.0, 0.1))


static func _cat_eco(st: SurfaceTool, win: SurfaceTool, glass: SurfaceTool, d: Dictionary, th: Dictionary, rng: RandomNumberGenerator) -> void:
	var layer: int = d["layer"]
	var n: int = d["n"]
	var m: int = (d["motif"] + n) % 5
	var acc := _pc(th, "acc", n)
	var base_c := Color("#4f9a43") if layer == 1 else (Color("#6aa860") if layer == 2 else (Color("#4a4034") if layer == 0 else (Color("#c9b98a") if layer == 3 else Color("#2b3350"))))
	box(st, Vector3(0, 0.02, 0), Vector3(0.96, 0.04, 0.96), base_c)
	match m:
		0:   # แปลงปลูก
			for r in 3:
				box(st, Vector3(0, 0.07, -0.3 + 0.3 * r), Vector3(0.8, 0.06, 0.16), Color("#6b4a2f") if layer != 3 else Color("#3d7a6a"))
				for k in 5:
					_plant(st, Vector3(-0.32 + 0.16 * k, 0.1, -0.3 + 0.3 * r), 0.5, layer, rng)
		1:   # ป่า/กลุ่มต้นไม้
			for k in 7:
				_plant(st, Vector3(rng.randf_range(-0.34, 0.34), 0.04, rng.randf_range(-0.34, 0.34)), rng.randf_range(0.8, 1.3), layer, rng)
		2:   # บึง/บ่อ
			box(st, Vector3(0, 0.05, 0), Vector3(0.62, 0.03, 0.62), Color("#4aa8e0"))
			for k in 6:
				var a := TAU * k / 6.0
				_plant(st, Vector3(cos(a) * 0.4, 0.04, sin(a) * 0.4), 0.9, layer, rng)
			box(st, Vector3(0, 0.07, 0), Vector3(0.12, 0.03, 0.12), acc)
		3:   # เรือนกระจก
			box(st, Vector3(0, 0.08, 0), Vector3(0.74, 0.08, 0.58), Color("#d9d4c8"))
			box(glass, Vector3(0, 0.3, 0), Vector3(0.7, 0.34, 0.54), Color(0.6, 0.9, 1.0, 0.28))
			pyramid(glass, Vector3(0, 0.47, 0), 0.72, 0.56, 0.14, Color(0.6, 0.9, 1.0, 0.28))
			for k in 4:
				_plant(st, Vector3(-0.24 + 0.16 * k, 0.12, 0.0), 0.7, layer, rng)
		_:   # สวนขั้นบันได
			for k in 3:
				var wd := 0.9 - 0.25 * k
				box(st, Vector3(0, 0.07 + 0.09 * k, 0), Vector3(wd, 0.08, wd), Color("#5a8a40") if layer == 1 else base_c.lightened(0.1 * k))
				_plant(st, Vector3(0.1 * k, 0.12 + 0.09 * k, 0.1), 0.8, layer, rng)
	box(win, Vector3(0.44, 0.06, 0.44), Vector3(0.05, 0.05, 0.05), WHITE_LIGHT)
	if layer == 3:
		_glass_dome(glass, 0.47, 0.55, Color(0.55, 0.85, 1.0, 0.1))


static func _cat_hub(st: SurfaceTool, win: SurfaceTool, glass: SurfaceTool, d: Dictionary, th: Dictionary) -> void:
	var layer: int = d["layer"]
	var n: int = d["n"]
	var m: int = (d["motif"] + n) % 3
	var acc := _pc(th, "acc", n)
	var wall := _pc(th, "walls", n)
	match m:
		0:   # คลังสินค้า + เครน
			box(st, Vector3(-0.1, 0.22, -0.12), Vector3(0.6, 0.32, 0.5), wall)
			box(st, Vector3(-0.1, 0.4, -0.12), Vector3(0.64, 0.04, 0.54), _pc(th, "roofs", n))
			box(st, Vector3(0.34, 0.4, 0.15), Vector3(0.06, 0.7, 0.06), acc)
			box(st, Vector3(0.1, 0.75, 0.15), Vector3(0.6, 0.05, 0.06), acc)
			box(win, Vector3(-0.1, 0.22, 0.14), Vector3(0.4, 0.1, 0.012), WHITE_LIGHT)
		1:   # ลานตู้คอนเทนเนอร์
			for r in 3:
				for k in 3:
					if (r + k) % 4 == 3:
						continue
					box(st, Vector3(-0.28 + 0.28 * k, 0.1 + 0.12 * (r % 2), -0.28 + 0.28 * r), Vector3(0.24, 0.1, 0.12), Color.from_hsv(float((n * 3 + r * 2 + k) % 10) / 10.0, 0.55, 0.85))
			box(st, Vector3(0.38, 0.35, 0.38), Vector3(0.05, 0.6, 0.05), Color("#e0a030"))
			box(win, Vector3(0.38, 0.66, 0.38), Vector3(0.06, 0.05, 0.06), WHITE_LIGHT)
		_:   # ท่าเทียบ/จอดยานขนส่ง
			cylinder(st, Vector3(0, 0.05, 0), 0.4, 0.06, Color("#6a7480"), 10)
			cylinder(st, Vector3(0, 0.11, 0), 0.28, 0.02, acc, 10)
			box(st, Vector3(-0.3, 0.2, -0.3), Vector3(0.2, 0.28, 0.2), wall)
			box(win, Vector3(0, 0.125, 0), Vector3(0.18, 0.01, 0.18), WHITE_LIGHT)
	if layer == 2:   # เสาผูกเรือเหาะ
		cylinder(st, Vector3(-0.4, 0.05, 0.4), 0.02, 0.7, Color("#cfd8e6"), 4)
	if layer == 3:
		_glass_dome(glass, 0.48, 0.95, Color(0.55, 0.85, 1.0, 0.1))


static func _cat_work(st: SurfaceTool, win: SurfaceTool, glass: SurfaceTool, d: Dictionary, th: Dictionary) -> void:
	var layer: int = d["layer"]
	var n: int = d["n"]
	var m: int = (d["motif"] + n) % 7
	var wall := _pc(th, "walls", n)
	var acc := _pc(th, "acc", n)
	var s: float = float(d["stat"])
	var maxh := 0.5 if layer == 3 else (1.3 if layer == 4 else (0.75 if layer == 0 else 1.5))
	match m:
		0:   # ตึกสำนักงานกระจก
			var f := clampi(int(2.0 + s / 40.0), 2, 8)
			var fh := minf(0.17, maxh / f)
			box(st, Vector3(0, 0.05 + f * fh * 0.5, 0), Vector3(0.6, f * fh, 0.5), wall)
			_win_strips(win, 0.6, 0.5, 0.05, fh, f)
			box(st, Vector3(0, 0.05 + f * fh + 0.02, 0), Vector3(0.64, 0.04, 0.54), acc)
		1:   # ห้องแล็บ: อาคาร + โดม + ถัง
			box(st, Vector3(-0.1, 0.2, 0), Vector3(0.55, 0.3, 0.55), wall)
			cone(st, Vector3(-0.1, 0.35, 0), 0.24, 0.2, acc, 10, true)
			for k in 2:
				cylinder(st, Vector3(0.3, 0.05, -0.18 + 0.36 * k), 0.09, 0.3, Color("#cfd8e6"), 8)
			box(win, Vector3(-0.1, 0.2, 0.28), Vector3(0.4, 0.1, 0.012), WHITE_LIGHT)
		2:   # โรงงาน: หลังคาฟันเลื่อย + ปล่อง
			box(st, Vector3(0, 0.2, 0), Vector3(0.8, 0.28, 0.6), wall)
			for k in 3:
				pyramid(st, Vector3(-0.27 + 0.27 * k, 0.34, 0.0), 0.26, 0.62, 0.12, _pc(th, "roofs", n + k))
			cylinder(st, Vector3(0.32, 0.34, -0.2), 0.05, 0.5, Color("#6a6460"), 6)
			cylinder(st, Vector3(0.1, 0.34, -0.2), 0.04, 0.38, Color("#6a6460"), 6)
			box(win, Vector3(0, 0.2, 0.305), Vector3(0.6, 0.08, 0.012), WHITE_LIGHT)
		3:   # ศูนย์ข้อมูล: แถวตู้เซิร์ฟเวอร์ + ไฟสีฟ้า
			box(st, Vector3(0, 0.18, 0), Vector3(0.82, 0.24, 0.6), Color("#3a4152"))
			for k in 5:
				box(win, Vector3(-0.32 + 0.16 * k, 0.2, 0.305), Vector3(0.08, 0.14, 0.012), WHITE_LIGHT)
			for k in 2:
				cylinder(st, Vector3(-0.2 + 0.4 * k, 0.3, -0.1), 0.1, 0.12, Color("#cfd8e6"), 8)
		4:   # อู่ต่อ/เครนใหญ่
			box(st, Vector3(-0.15, 0.17, 0), Vector3(0.55, 0.24, 0.6), wall)
			box(st, Vector3(0.3, 0.45, 0.2), Vector3(0.06, 0.8, 0.06), acc)
			box(st, Vector3(0.05, 0.85, 0.2), Vector3(0.6, 0.05, 0.06), acc)
			box(st, Vector3(-0.1, 0.78, 0.2), Vector3(0.05, 0.2, 0.05), Color("#e0a030"))
			box(win, Vector3(-0.15, 0.17, 0.305), Vector3(0.4, 0.08, 0.012), WHITE_LIGHT)
		5:   # เครื่องปฏิกรณ์ฟิวชัน: วงแหวน + แกนเรืองแสง
			cylinder(st, Vector3(0, 0.05, 0), 0.38, 0.05, Color("#6a7480"), 10)
			for k in 12:
				var a := TAU * k / 12.0
				box(st, Vector3(cos(a) * 0.28, 0.24, sin(a) * 0.28), Vector3(0.1, 0.1, 0.1), acc if k % 3 == 0 else wall)
			cylinder(st, Vector3(0, 0.1, 0), 0.09, 0.3, Color("#cfd8e6"), 8)
			box(win, Vector3(0, 0.42, 0), Vector3(0.08, 0.06, 0.08), WHITE_LIGHT)
		_:   # สำนักงานใหญ่: หอสูงขั้นบันได
			var fh2 := minf(0.16, maxh / 9.0)
			for k in 3:
				var wd := 0.7 - 0.18 * k
				box(st, Vector3(0, 0.05 + fh2 * 3 * k + fh2 * 1.5, 0), Vector3(wd, fh2 * 3, wd * 0.8), wall.darkened(0.05 * k))
				_win_strips(win, wd, wd * 0.8, 0.05 + fh2 * 3 * k, fh2, 3)
			cylinder(st, Vector3(0, 0.05 + fh2 * 9, 0), 0.012, 0.2, acc, 4)
	if layer == 2:
		cylinder(st, Vector3(0.4, 0.06, 0.4), 0.012, 0.3, Color("#cfd8e6"), 4)
	if layer == 3:
		_glass_dome(glass, 0.48, 0.95, Color(0.55, 0.85, 1.0, 0.1))



# โดมทรงกลมกลางแมพดวงจันทร์: ซีกทรงกลมกระจกโปร่งใส (พื้นผิว 1) + ซี่โครงเส้นลองจิจูด (พื้นผิว 0)
static func dome_shell(cx: float, cz: float, r: float, h: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var gl := SurfaceTool.new()
	gl.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := 7
	var segs := 28
	var gcol := Color(0.62, 0.85, 1.0, 0.07)
	for j in rings:
		var p0 := (PI * 0.5) * j / rings
		var p1 := (PI * 0.5) * (j + 1) / rings
		for k in segs:
			var t0 := TAU * k / segs
			var t1 := TAU * (k + 1) / segs
			var a := Vector3(cx + cos(p0) * cos(t0) * r, sin(p0) * h, cz + cos(p0) * sin(t0) * r)
			var b := Vector3(cx + cos(p0) * cos(t1) * r, sin(p0) * h, cz + cos(p0) * sin(t1) * r)
			var c := Vector3(cx + cos(p1) * cos(t1) * r, sin(p1) * h, cz + cos(p1) * sin(t1) * r)
			var d := Vector3(cx + cos(p1) * cos(t0) * r, sin(p1) * h, cz + cos(p1) * sin(t0) * r)
			_quad(gl, a, b, c, d, gcol, Vector3(cos((t0 + t1) * 0.5), 0.6, sin((t0 + t1) * 0.5)))
	for m in 12:   # ซี่โครงลองจิจูด 12 เส้นจากฐานถึงยอด
		var tm := TAU * m / 12.0
		for j in rings * 2:
			var p0 := (PI * 0.5) * j / (rings * 2)
			var p1 := (PI * 0.5) * (j + 1) / (rings * 2)
			var q0 := Vector3(cx + cos(p0) * cos(tm) * r, sin(p0) * h + 0.02, cz + cos(p0) * sin(tm) * r)
			var q1 := Vector3(cx + cos(p1) * cos(tm) * r, sin(p1) * h + 0.02, cz + cos(p1) * sin(tm) * r)
			ribbon(st, q0, q1, 0.2, Color("#e9eef5"))
	for j in [2, 4]:   # วงแหวนละติจูด
		var pr: float = (PI * 0.5) * j / rings
		for k in segs:
			var t0 := TAU * k / segs
			var t1 := TAU * (k + 1) / segs
			ribbon(st, Vector3(cx + cos(pr) * cos(t0) * r, sin(pr) * h + 0.02, cz + cos(pr) * sin(t0) * r), Vector3(cx + cos(pr) * cos(t1) * r, sin(pr) * h + 0.02, cz + cos(pr) * sin(t1) * r), 0.14, Color("#dfe6ef"))
	var mesh := st.commit()
	gl.commit(mesh)
	return mesh


# วงกำแพงขอบโดม: เสาโลหะ + แผ่นกระจกเตี้ย เห็นได้ทุกระยะซูม
static func dome_wall(cx: float, cz: float, r: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var gl := SurfaceTool.new()
	gl.begin(Mesh.PRIMITIVE_TRIANGLES)
	var posts := int(TAU * r / 3.0)
	for k in posts:
		var t0 := TAU * k / posts
		var t1 := TAU * (k + 1) / posts
		var p0 := Vector3(cx + cos(t0) * r, 0, cz + sin(t0) * r)
		var p1 := Vector3(cx + cos(t1) * r, 0, cz + sin(t1) * r)
		box(st, p0 + Vector3(0, 0.7, 0), Vector3(0.14, 1.4, 0.14), Color("#e9eef5"))
		box(st, p0 + Vector3(0, 1.45, 0), Vector3(0.22, 0.1, 0.22), Color("#4dc3ff"))
		_quad(gl, p0 + Vector3(0, 0.05, 0), p1 + Vector3(0, 0.05, 0), p1 + Vector3(0, 1.35, 0), p0 + Vector3(0, 1.35, 0), Color(0.62, 0.85, 1.0, 0.16), Vector3(cos(t0), 0, sin(t0)))
		ribbon(st, p0 + Vector3(0, 0.05, 0), p1 + Vector3(0, 0.05, 0), 0.26, Color("#b8c2d0"))
	var mesh := st.commit()
	gl.commit(mesh)
	return mesh



# สร้างโมเดลของรายการในแคตตาล็อก คืนค่า bit0 = มีพื้นผิวไฟ (เสมอ) bit1 = มีกระจก
static func _cat_build(st: SurfaceTool, win: SurfaceTool, glass: SurfaceTool, t: int, rng: RandomNumberGenerator) -> int:
	var d: Dictionary = Defs.CAT[t]
	var layer: int = d["layer"]
	var th: Dictionary = TH[layer]
	_cat_base(st, win, layer)
	box(win, Vector3(0, 0.003, 0), Vector3(0.01, 0.006, 0.01), WHITE_LIGHT)   # ให้มีพื้นผิวเรืองแสงเสมอ (ลำดับพื้นผิวคงที่)
	if d["name"] == "วัดไทย":
		box(st, Vector3(0, 0.03, 0), Vector3(0.88, 0.05, 0.88), Color("#e2e8f0"))
		box(st, Vector3(-0.14, 0.16, 0.0), Vector3(0.42, 0.22, 0.56), Color("#f8fafc"))
		pyramid(st, Vector3(-0.14, 0.27, 0.0), 0.48, 0.16, 0.62, Color("#dc2626"))
		pyramid(st, Vector3(-0.14, 0.36, 0.0), 0.34, 0.14, 0.44, Color("#f59e0b"))
		box(st, Vector3(-0.14, 0.47, 0.24), Vector3(0.03, 0.12, 0.03), Color("#facc15"))
		box(st, Vector3(-0.14, 0.47, -0.24), Vector3(0.03, 0.12, 0.03), Color("#facc15"))
		box(st, Vector3(0.24, 0.14, -0.14), Vector3(0.24, 0.18, 0.24), Color("#eab308"))
		pyramid(st, Vector3(0.24, 0.23, -0.14), 0.22, 0.28, 0.22, Color("#facc15"))
		box(win, Vector3(-0.14, 0.17, 0.285), Vector3(0.10, 0.12, 0.02), WHITE_LIGHT)
		return 1
	if d["name"] == "ศาลหลักเมือง":
		box(st, Vector3(0, 0.04, 0), Vector3(0.76, 0.08, 0.76), Color("#f1f5f9"))
		box(st, Vector3(0, 0.18, 0), Vector3(0.42, 0.22, 0.42), Color("#f8fafc"))
		pyramid(st, Vector3(0, 0.29, 0), 0.48, 0.14, 0.48, Color("#dc2626"))
		pyramid(st, Vector3(0, 0.38, 0), 0.30, 0.26, 0.30, Color("#facc15"))
		box(win, Vector3(0, 0.18, 0.215), Vector3(0.12, 0.12, 0.02), WHITE_LIGHT)
		return 1
	if d["name"] == "ตลาดนัดไทย":
		var tcols := [Color("#ef4444"), Color("#3b82f6"), Color("#f59e0b"), Color("#10b981")]
		for k in 4:
			var tx := -0.20 if (k % 2) == 0 else 0.20
			var tz := -0.20 if k < 2 else 0.20
			box(st, Vector3(tx, 0.08, tz), Vector3(0.26, 0.10, 0.26), Color("#e2e8f0"))
			pyramid(st, Vector3(tx, 0.13, tz), 0.32, 0.10, 0.32, tcols[k])
		return 1
	if d["name"] == "พระปรางค์วัดอรุณ":
		box(st, Vector3(0, 0.04, 0), Vector3(0.84, 0.08, 0.84), Color("#e2e8f0"))
		box(st, Vector3(0, 0.15, 0), Vector3(0.54, 0.14, 0.54), Color("#f8fafc"))
		box(st, Vector3(0, 0.28, 0), Vector3(0.36, 0.14, 0.36), Color("#f1f5f9"))
		pyramid(st, Vector3(0, 0.35, 0), 0.32, 0.42, 0.32, Color("#facc15"))
		for sx in [-0.28, 0.28]:
			for sz in [-0.28, 0.28]:
				pyramid(st, Vector3(sx, 0.14, sz), 0.14, 0.22, 0.14, Color("#e2e8f0"))
		box(win, Vector3(0, 0.16, 0.275), Vector3(0.10, 0.08, 0.02), WHITE_LIGHT)
		return 1
	if d["name"] == "ตลาดน้ำไทย":
		box(st, Vector3(0, 0.03, 0), Vector3(0.86, 0.04, 0.86), Color("#92400e"))
		for k in 3:
			var bx := -0.24 + 0.24 * k
			box(st, Vector3(bx, 0.10, -0.14), Vector3(0.20, 0.10, 0.26), Color("#f8fafc"))
			pyramid(st, Vector3(bx, 0.15, -0.14), 0.24, 0.09, 0.30, [Color("#ef4444"), Color("#f59e0b"), Color("#3b82f6")][k])
		for sx in [-0.22, 0.18]:
			box(st, Vector3(sx, 0.065, 0.24), Vector3(0.22, 0.04, 0.09), Color("#b45309"))
		box(win, Vector3(0, 0.12, -0.01), Vector3(0.08, 0.04, 0.02), WHITE_LIGHT)
		return 1
	if d["name"] == "พระบรมมหาราชวัง":
		box(st, Vector3(0, 0.03, 0), Vector3(0.92, 0.06, 0.92), Color("#f1f5f9"))
		box(st, Vector3(0, 0.16, -0.04), Vector3(0.68, 0.22, 0.46), Color("#f8fafc"))
		pyramid(st, Vector3(0, 0.27, -0.04), 0.72, 0.14, 0.50, Color("#dc2626"))
		pyramid(st, Vector3(0, 0.35, -0.04), 0.40, 0.28, 0.34, Color("#facc15"))
		box(st, Vector3(0, 0.12, 0.34), Vector3(0.84, 0.12, 0.08), Color("#f8fafc"))
		for wx in [-0.20, 0.0, 0.20]:
			box(win, Vector3(wx, 0.17, 0.195), Vector3(0.08, 0.10, 0.02), WHITE_LIGHT)
		return 1
	if d["name"] == "ปางช้างไทย":
		box(st, Vector3(0, 0.02, 0), Vector3(0.88, 0.04, 0.88), Color("#4d7c0f"))
		box(st, Vector3(-0.20, 0.10, -0.18), Vector3(0.32, 0.12, 0.26), Color("#92400e"))
		pyramid(st, Vector3(-0.20, 0.16, -0.18), 0.38, 0.11, 0.32, Color("#d97706"))
		for ex in [0.12, -0.08]:
			box(st, Vector3(ex, 0.09, 0.16), Vector3(0.14, 0.12, 0.20), Color("#64748b"))
			box(st, Vector3(ex, 0.11, 0.28), Vector3(0.10, 0.09, 0.09), Color("#64748b"))
			box(st, Vector3(ex, 0.06, 0.34), Vector3(0.035, 0.08, 0.035), Color("#94a3b8"))
		box(win, Vector3(-0.20, 0.11, -0.05), Vector3(0.06, 0.05, 0.02), WHITE_LIGHT)
		return 1
	if d["name"] == "สนามมวยไทย":
		box(st, Vector3(0, 0.03, 0), Vector3(0.90, 0.06, 0.90), Color("#e2e8f0"))
		box(st, Vector3(0, 0.14, 0), Vector3(0.76, 0.16, 0.76), Color("#dc2626"))
		box(st, Vector3(0, 0.16, 0), Vector3(0.56, 0.16, 0.56), Color("#334155"))
		box(st, Vector3(0, 0.24, 0), Vector3(0.36, 0.05, 0.36), Color("#f8fafc"))
		box(st, Vector3(-0.14, 0.28, -0.14), Vector3(0.04, 0.07, 0.04), Color("#dc2626"))
		box(st, Vector3(0.14, 0.28, 0.14), Vector3(0.04, 0.07, 0.04), Color("#2563eb"))
		for lx in [-0.34, 0.34]:
			for lz in [-0.34, 0.34]:
				box(st, Vector3(lx, 0.30, lz), Vector3(0.04, 0.16, 0.04), Color("#cbd5e1"))
				box(win, Vector3(lx, 0.39, lz), Vector3(0.06, 0.04, 0.06), WHITE_LIGHT)
		return 1
	if d["name"] == "นาข้าว":
		box(st, Vector3(0, 0.02, 0), Vector3(0.92, 0.04, 0.92), Color("#65a30d"))
		box(st, Vector3(0, 0.042, 0.06), Vector3(0.82, 0.015, 0.12), Color("#38bdf8"))
		for k in 3:
			var rz := -0.26 + 0.26 * k
			box(st, Vector3(-0.12, 0.055, rz), Vector3(0.54, 0.03, 0.16), [Color("#84cc16"), Color("#a3e635"), Color("#eab308")][k])
		box(st, Vector3(0.26, 0.10, -0.22), Vector3(0.24, 0.10, 0.24), Color("#92400e"))
		pyramid(st, Vector3(0.26, 0.15, -0.22), 0.30, 0.10, 0.30, Color("#d97706"))
		return 1
	match d["kind"]:
		"home": _cat_home(st, win, glass, d, th)
		"shop": _cat_shop(st, win, glass, d, th)
		"tour": _cat_tour(st, win, glass, d, th)
		"svc": _cat_svc(st, win, glass, d, th)
		"eco": _cat_eco(st, win, glass, d, th, rng)
		"hub": _cat_hub(st, win, glass, d, th)
		"work": _cat_work(st, win, glass, d, th)
	var gl := 0
	if layer == 3 or (d["kind"] == "eco" and d["motif"] % 5 == 3):
		gl = 2
	return 1 | gl


static var _build_cache := {}


static func build(t: int, seed_value: int, level: int = 1) -> ArrayMesh:
	var cache_key := "%d:%d:%d" % [t, level, seed_value]
	if _build_cache.has(cache_key):
		return _build_cache[cache_key]
	var built := _build_uncached(t, seed_value, level)
	_build_cache[cache_key] = built
	return built


static func _build_uncached(t: int, seed_value: int, level: int = 1) -> ArrayMesh:
	if t == Defs.POLE:
		return _cabinet(level)
	if t == Defs.WIRE:
		return _wire_icon(false)
	if t == Defs.COMMWIRE:
		return _wire_icon(true)
	if t == Defs.FIBER:
		return _fiber_mesh(seed_value, level)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	# พื้นผิวที่ 2 = หน้าต่าง/โคมไฟ (เรืองแสงตอนกลางคืน)
	var win := SurfaceTool.new()
	win.begin(Mesh.PRIMITIVE_TRIANGLES)
	var has_win := false
	var glass := SurfaceTool.new()   # พื้นผิวที่ 3 = กระจกโปร่งใส (ท่อถนนใต้น้ำ)
	glass.begin(Mesh.PRIMITIVE_TRIANGLES)
	var has_glass := false
	if Defs.is_cat(t):   # สิ่งปลูกสร้างจากแคตตาล็อก: ตัวสร้างแบบพารามิเตอร์
		var fl := _cat_build(st, win, glass, t, rng)
		var cm := st.commit()
		win.commit(cm)
		if (fl & 2) != 0:
			glass.commit(cm)
		return cm
	match t:
		Defs.ROAD:   # seed: bit0-3 = ทิศที่ต่อ, bit4-6 = ชั้น (ดู main._mesh_seed)
			if ((seed_value >> 4) & 7) == 3:
				_road_tube(st, win, glass, seed_value & 15)
				has_win = true
				has_glass = true
			else:
				has_win = _road_std(st, win, seed_value & 15, (seed_value >> 4) & 7, rng.randi() % 3 == 0)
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
		Defs.SEWER:   # ท่อน้ำเสีย: จานน้ำตาลเล็กกว่าและสูงกว่าท่อน้ำ ซ้อนช่องเดียวกันแล้วยังเห็นทั้งคู่
			cylinder(st, Vector3(0, 0, 0), 0.11, 0.08, Color("#8b5a2b"), 8)
			cylinder(st, Vector3(0, 0.08, 0), 0.06, 0.03, Color("#5c3a1a"), 8)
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
			var sv := Defs.shop_variant(seed_value)   # 0 ซูเปอร์/ของใช้  1 ร้านอาหาร  2 ร้านเครื่องมือ  3 ร้านแฟชั่น/ไอที
			if sv == 0:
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
			elif sv == 1:   # ร้านอาหาร: ผนังอุ่น กันสาดแดงขาว ปล่องควัน โต๊ะร่มหน้าร้าน
				box(st, Vector3(0, 0.26, -0.04), Vector3(0.82, 0.52, 0.62), Color("#f3c98b"))
				box(st, Vector3(0, 0.535, -0.04), Vector3(0.86, 0.04, 0.66), Color("#8c4a35"))
				for k in 6:
					box(st, Vector3(-0.35 + 0.14 * k, 0.42, 0.34), Vector3(0.14, 0.05, 0.22), Color("#d94a3d") if k % 2 == 0 else Color("#ffffff"))
				box(st, Vector3(0.28, 0.66, -0.2), Vector3(0.1, 0.24, 0.1), Color("#8c4a35"))   # ปล่องครัว
				box(st, Vector3(-0.1, 0.62, 0.0), Vector3(0.34, 0.14, 0.08), Color("#fff1e0"))   # ป้ายเมนู
				box(st, Vector3(-0.1, 0.62, 0.045), Vector3(0.26, 0.07, 0.01), Color("#d94a3d"))
				box(st, Vector3(0, 0.15, 0.272), Vector3(0.14, 0.3, 0.02), Color("#6b3b2a"))
				cylinder(st, Vector3(-0.3, 0.0, 0.5), 0.015, 0.22, Color("#d8d8d8"))   # ร่มหน้าร้าน
				cylinder(st, Vector3(-0.3, 0.22, 0.5), 0.2, 0.04, Color("#e86a5c"))
				cylinder(st, Vector3(0.28, 0.0, 0.5), 0.015, 0.22, Color("#d8d8d8"))
				cylinder(st, Vector3(0.28, 0.22, 0.5), 0.2, 0.04, Color("#f2b84b"))
				box(win, Vector3(-0.27, 0.24, 0.272), Vector3(0.22, 0.18, 0.02), Color.WHITE)
				box(win, Vector3(0.27, 0.24, 0.272), Vector3(0.22, 0.18, 0.02), Color.WHITE)
			elif sv == 2:   # ร้านเครื่องมือ/วัสดุ: โกดังเขียวเทา ประตูม้วนใหญ่ ลังไม้ บันได
				box(st, Vector3(0, 0.24, 0), Vector3(0.86, 0.48, 0.72), Color("#8fa89a"))
				for k in 4:   # หลังคาฟันเลื่อย
					pyramid(st, Vector3(-0.3 + 0.2 * k, 0.48, 0), 0.2, 0.72, 0.14, Color("#5f6f68"))
				box(st, Vector3(0, 0.2, 0.37), Vector3(0.42, 0.34, 0.02), Color("#c9ccd2"))   # ประตูม้วน
				for k in 4:
					box(st, Vector3(0, 0.07 + 0.08 * k, 0.385), Vector3(0.42, 0.012, 0.01), Color("#9a9ea8"))
				box(st, Vector3(0, 0.56, 0.37), Vector3(0.5, 0.1, 0.03), Color("#f0b429"))   # ป้ายเหลือง
				box(st, Vector3(-0.34, 0.08, 0.5), Vector3(0.16, 0.16, 0.16), Color("#b98a54"))
				box(st, Vector3(-0.18, 0.06, 0.52), Vector3(0.12, 0.12, 0.12), Color("#c8955a"))
				box(st, Vector3(-0.34, 0.24, 0.5), Vector3(0.12, 0.12, 0.12), Color("#d4a76a"))
				box(st, Vector3(0.38, 0.22, 0.46), Vector3(0.03, 0.44, 0.03), Color("#c9ccd2"))   # บันไดพิง
				box(st, Vector3(0.46, 0.22, 0.46), Vector3(0.03, 0.44, 0.03), Color("#c9ccd2"))
				for k in 4:
					box(st, Vector3(0.42, 0.08 + 0.1 * k, 0.46), Vector3(0.1, 0.015, 0.02), Color("#c9ccd2"))
				box(win, Vector3(0.3, 0.3, 0.365), Vector3(0.16, 0.12, 0.02), Color.WHITE)
			else:   # ร้านแฟชั่น/ไอที: หน้าร้านกระจกใส ป้ายสูงสีชมพู
				box(st, Vector3(0, 0.25, 0), Vector3(0.8, 0.5, 0.66), Color("#f0e8ff"))
				box(st, Vector3(0, 0.515, 0), Vector3(0.84, 0.03, 0.7), Color("#6a4c93"))
				box(st, Vector3(0, 0.1, 0.34), Vector3(0.8, 0.2, 0.02), Color("#6a4c93"))
				box(win, Vector3(-0.2, 0.3, 0.335), Vector3(0.3, 0.3, 0.02), Color.WHITE)   # ตู้โชว์กระจกใหญ่
				box(win, Vector3(0.22, 0.3, 0.335), Vector3(0.3, 0.3, 0.02), Color.WHITE)
				box(st, Vector3(0.36, 0.72, 0.1), Vector3(0.06, 0.5, 0.2), Color("#ec4f8f"))   # ป้ายสูงข้างร้าน
				box(st, Vector3(0.36, 0.72, 0.205), Vector3(0.04, 0.38, 0.01), Color("#ffe0ef"))
				box(st, Vector3(-0.2, 0.17, 0.38), Vector3(0.05, 0.3, 0.05), Color("#f4a8c8"))   # หุ่นโชว์เสื้อ
				box(st, Vector3(-0.2, 0.34, 0.38), Vector3(0.12, 0.12, 0.05), Color("#ec4f8f"))
				box(st, Vector3(0.22, 0.2, 0.4), Vector3(0.14, 0.1, 0.06), Color("#3d4a68"))   # จอ/แล็ปท็อปโชว์
				box(st, Vector3(0.22, 0.27, 0.37), Vector3(0.14, 0.1, 0.01), Color("#8fd3ff"))
				box(st, Vector3(-0.25, 0.57, -0.1), Vector3(0.2, 0.1, 0.2), Color("#c9ccd2"))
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
			# ลิฟต์ขนาดใหญ่: พื้นรับน้ำหนักเต็มช่อง เสาโครงสี่มุม หลังคา และแท่นกลางสำหรับรถ รถบัส รถบรรทุก และคน (เปิดด้านข้างให้เห็นรถ)
			box(st, Vector3(0, 0.03, 0), Vector3(0.98, 0.06, 0.98), Color("#8d9099"))
			box(st, Vector3(0, 0.07, 0), Vector3(0.8, 0.02, 0.8), Color("#3a3f4a"))
			for lx in [-0.44, 0.44]:
				for lz in [-0.44, 0.44]:
					box(st, Vector3(lx, 0.52, lz), Vector3(0.09, 1.0, 0.09), Color("#6fb7b0"))
			box(st, Vector3(0, 1.0, 0), Vector3(0.98, 0.08, 0.98), Color("#8d9099"))
			for lx in [-0.44, 0.44]:
				box(st, Vector3(lx, 0.55, 0), Vector3(0.05, 0.05, 0.8), Color("#cfd3da"))
				box(st, Vector3(0, 0.55, lx), Vector3(0.8, 0.05, 0.05), Color("#cfd3da"))
			box(win, Vector3(0, 0.95, 0), Vector3(0.6, 0.03, 0.6), Color.WHITE)
			for lx in [-0.44, 0.44]:
				box(win, Vector3(lx, 0.08, 0), Vector3(0.03, 0.02, 0.7), Color.WHITE)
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
		Defs.RADAR:
			box(st, Vector3(0, 0.04, 0), Vector3(0.94, 0.08, 0.94), Color("#6d7580"))
			box(st, Vector3(0, 0.18, 0.18), Vector3(0.46, 0.2, 0.34), Color("#b9c2ce"))
			cylinder(st, Vector3(0, 0.08, -0.1), 0.12, 0.42, Color("#dde3ea"), 8)
			cylinder(st, Vector3(0, 0.50, -0.1), 0.30, 0.07, Color("#f2f6fa"), 10)
			cone(st, Vector3(0, 0.57, -0.1), 0.08, 0.18, Color("#3a86ff"), 6, true)
			cylinder(win, Vector3(0, 0.72, -0.1), 0.045, 0.06, Color.WHITE, 6)
			box(win, Vector3(0, 0.20, 0.355), Vector3(0.28, 0.06, 0.01), Color.WHITE)
			has_win = true
		Defs.SAM:
			box(st, Vector3(0, 0.04, 0), Vector3(0.92, 0.08, 0.92), Color("#5c6368"))
			cylinder(st, Vector3(0, 0.12, 0), 0.28, 0.18, Color("#4b5f4a"), 8)
			box(st, Vector3(-0.16, 0.32, 0.0), Vector3(0.14, 0.16, 0.44), Color("#6f856d"))
			box(st, Vector3(0.16, 0.32, 0.0), Vector3(0.14, 0.16, 0.44), Color("#6f856d"))
			cylinder(st, Vector3(-0.16, 0.36, -0.22), 0.045, 0.22, Color("#f5f5f5"), 6)
			cylinder(st, Vector3(0.16, 0.36, -0.22), 0.045, 0.22, Color("#f5f5f5"), 6)
			cone(st, Vector3(-0.16, 0.48, -0.22), 0.045, 0.1, Color("#e63946"), 6, true)
			cone(st, Vector3(0.16, 0.48, -0.22), 0.045, 0.1, Color("#e63946"), 6, true)
			box(win, Vector3(0, 0.24, 0.27), Vector3(0.18, 0.05, 0.02), Color.WHITE)
			has_win = true
		Defs.MISSILE_BASE:
			box(st, Vector3(0, 0.04, 0), Vector3(0.96, 0.08, 0.96), Color("#4a4e54"))
			cylinder(st, Vector3(0, 0.08, 0), 0.30, 0.12, Color("#f4a261"), 10)
			cylinder(st, Vector3(0, 0.20, 0), 0.12, 0.68, Color("#f1f5f9"), 8)
			cone(st, Vector3(0, 0.88, 0), 0.12, 0.28, Color("#e63946"), 8, true)
			box(st, Vector3(-0.22, 0.26, 0), Vector3(0.06, 0.42, 0.06), Color("#6c757d"))
			box(st, Vector3(0.22, 0.26, 0), Vector3(0.06, 0.42, 0.06), Color("#6c757d"))
			box(st, Vector3(0.26, 0.16, 0.26), Vector3(0.22, 0.16, 0.22), Color("#343a40"))
			cylinder(win, Vector3(0, 0.16, 0.375), 0.04, 0.04, Color.WHITE, 6)
			has_win = true
		Defs.EMBASSY:
			box(st, Vector3(0, 0.04, 0), Vector3(0.94, 0.08, 0.94), Color("#d8dde4"))
			box(st, Vector3(0, 0.30, -0.05), Vector3(0.74, 0.44, 0.54), Color("#f6f1e7"))
			box(st, Vector3(0, 0.56, -0.05), Vector3(0.80, 0.08, 0.60), Color("#3a6ea5"))
			for k in 4:
				cylinder(st, Vector3(-0.27 + 0.18 * k, 0.08, 0.26), 0.038, 0.44, Color("#ffffff"), 6)
			box(st, Vector3(-0.34, 0.08, 0.36), Vector3(0.02, 0.55, 0.02), Color("#cbd5e1"))
			box(st, Vector3(0.34, 0.08, 0.36), Vector3(0.02, 0.55, 0.02), Color("#cbd5e1"))
			box(st, Vector3(-0.29, 0.58, 0.36), Vector3(0.11, 0.07, 0.01), Color("#2a9d8f"))
			box(st, Vector3(0.29, 0.58, 0.36), Vector3(0.11, 0.07, 0.01), Color("#e9c46a"))
			for k in 3:
				box(win, Vector3(-0.20 + 0.20 * k, 0.34, 0.225), Vector3(0.10, 0.18, 0.01), Color.WHITE)
			has_win = true
		Defs.MAYOR_HOUSE:
			box(st, Vector3(0, 0.02, 0), Vector3(0.92, 0.04, 0.92), Color("#5ba85a"))
			box(st, Vector3(0, 0.042, 0.26), Vector3(0.24, 0.01, 0.38), Color("#d6cfc2"))
			box(st, Vector3(0, 0.20, -0.06), Vector3(0.66, 0.28, 0.46), Color("#f8fafc"))
			box(st, Vector3(0, 0.40, -0.06), Vector3(0.46, 0.16, 0.34), Color("#f1f5f9"))
			pyramid(st, Vector3(0, 0.48, -0.06), 0.52, 0.18, 0.40, Color("#1e3a8a"))
			box(st, Vector3(0, 0.14, 0.20), Vector3(0.26, 0.04, 0.12), Color("#cbd5e1"))
			for sx in [-0.10, 0.10]:
				box(st, Vector3(sx, 0.22, 0.22), Vector3(0.035, 0.18, 0.035), Color("#f8fafc"))
			box(st, Vector3(0.32, 0.26, 0.28), Vector3(0.02, 0.46, 0.02), Color("#cbd5e1"))
			box(st, Vector3(0.38, 0.44, 0.28), Vector3(0.11, 0.07, 0.015), Color("#f6c24a"))
			for wx in [-0.18, 0.18]:
				box(win, Vector3(wx, 0.22, 0.175), Vector3(0.10, 0.08, 0.02), WHITE_LIGHT)
				box(win, Vector3(wx, 0.40, 0.115), Vector3(0.09, 0.07, 0.02), WHITE_LIGHT)
			has_win = true
		Defs.WATCHTOWER:
			box(st, Vector3(0, 0.03, 0), Vector3(0.70, 0.06, 0.70), Color("#475569"))
			for lx in [-0.18, 0.18]:
				for lz in [-0.18, 0.18]:
					box(st, Vector3(lx, 0.28, lz), Vector3(0.05, 0.46, 0.05), Color("#78350f"))
			box(st, Vector3(0, 0.52, 0), Vector3(0.48, 0.06, 0.48), Color("#92400e"))
			box(st, Vector3(0, 0.62, 0), Vector3(0.36, 0.14, 0.36), Color("#4b5d46"))
			pyramid(st, Vector3(0, 0.69, 0), 0.44, 0.14, 0.44, Color("#334155"))
			box(win, Vector3(0, 0.62, 0.19), Vector3(0.14, 0.06, 0.02), WHITE_LIGHT)
			has_win = true
		Defs.CITY_WALL:
			var wmask := seed_value & 15
			var wlayer := (seed_value >> 4) & 7
			var stone := Color("#64748b")
			var stone_dk := Color("#475569")
			var trim := Color("#94a3b8")
			var glow := Color("#fef3c7")
			match wlayer:
				0:   # ใต้ดิน: กำแพงบังเกอร์คอนกรีตเสริมเหล็ก + แถบเตือนส้ม
					stone = Color("#57534e"); stone_dk = Color("#292524"); trim = Color("#ea580c"); glow = Color("#fb923c")
				2:   # ชั้นฟ้า: กำแพงลอยฟ้าสีขาว-ทอง + แนวฟ้าเรืองแสง
					stone = Color("#e2e8f0"); stone_dk = Color("#94a3b8"); trim = Color("#eab308"); glow = Color("#38bdf8")
				3:   # ใต้น้ำ: กำแพงกันแรงดันน้ำสีเขียวน้ำทะเล + กระจกใส
					stone = Color("#0f766e"); stone_dk = Color("#134e4a"); trim = Color("#2dd4bf"); glow = Color("#5eead4")
				4:   # ดวงจันทร์: กำแพงไทเทเนียม + แถบเหลืองเตือน + พลังงานฟ้า
					stone = Color("#e4e9f2"); stone_dk = Color("#475569"); trim = Color("#facc15"); glow = Color("#6ce6ff")
				5:   # บรรยากาศ: กำแพงอัลลอยเบาฟ้า-เงิน
					stone = Color("#cbd5e1"); stone_dk = Color("#3b82f6"); trim = Color("#bae6fd"); glow = Color("#93c5fd")
			# เสาป้อมกลาง + ฐาน (รูปทรงต่างกันตามโซน)
			box(st, Vector3(0, 0.025, 0), Vector3(0.46, 0.05, 0.46), stone_dk)
			box(st, Vector3(0, 0.24, 0), Vector3(0.36, 0.42, 0.36), stone)
			box(st, Vector3(0, 0.46, 0), Vector3(0.42, 0.04, 0.42), trim)
			if wlayer == 0:
				box(st, Vector3(0, 0.49, 0), Vector3(0.38, 0.04, 0.38), stone_dk)   # หลังคาบังเกอร์เรียบทึบ
			elif wlayer == 4:
				pyramid(st, Vector3(0, 0.48, 0), 0.38, 0.14, 0.38, stone_dk)       # ยอดเสาเรดาร์อวกาศ
			elif wlayer == 3:
				box(glass, Vector3(0, 0.32, 0), Vector3(0.39, 0.10, 0.39), Color(0.45, 0.90, 1.0, 0.45))
			else:
				for cx in [-0.15, 0.15]:
					for cz in [-0.15, 0.15]:
						box(st, Vector3(cx, 0.52, cz), Vector3(0.08, 0.08, 0.08), stone)
			if wmask == 0:
				box(st, Vector3(0, 0.18, 0), Vector3(0.68, 0.32, 0.26), stone)
				box(st, Vector3(-0.28, 0.37, 0), Vector3(0.08, 0.06, 0.24), trim)
				box(st, Vector3(0.28, 0.37, 0), Vector3(0.08, 0.06, 0.24), trim)
			if (wmask & 1) != 0:   # N (-Z)
				box(st, Vector3(0, 0.19, -0.32), Vector3(0.26, 0.38, 0.36), stone)
				box(st, Vector3(0, 0.39, -0.32), Vector3(0.30, 0.03, 0.36), trim)
				if wlayer == 3:
					box(glass, Vector3(0, 0.24, -0.32), Vector3(0.28, 0.10, 0.22), Color(0.45, 0.90, 1.0, 0.45))
				elif wlayer == 4 or wlayer == 2:
					box(win, Vector3(0, 0.34, -0.32), Vector3(0.28, 0.04, 0.34), glow)
				else:
					box(st, Vector3(-0.11, 0.43, -0.32), Vector3(0.06, 0.06, 0.32), stone_dk)
					box(st, Vector3(0.11, 0.43, -0.32), Vector3(0.06, 0.06, 0.32), stone_dk)
			if (wmask & 2) != 0:   # E (+X)
				box(st, Vector3(0.32, 0.19, 0), Vector3(0.36, 0.38, 0.26), stone)
				box(st, Vector3(0.32, 0.39, 0), Vector3(0.36, 0.03, 0.30), trim)
				if wlayer == 3:
					box(glass, Vector3(0.32, 0.24, 0), Vector3(0.22, 0.10, 0.28), Color(0.45, 0.90, 1.0, 0.45))
				elif wlayer == 4 or wlayer == 2:
					box(win, Vector3(0.32, 0.34, 0), Vector3(0.34, 0.04, 0.28), glow)
				else:
					box(st, Vector3(0.32, 0.43, -0.11), Vector3(0.32, 0.06, 0.06), stone_dk)
					box(st, Vector3(0.32, 0.43, 0.11), Vector3(0.32, 0.06, 0.06), stone_dk)
			if (wmask & 4) != 0:   # S (+Z)
				box(st, Vector3(0, 0.19, 0.32), Vector3(0.26, 0.38, 0.36), stone)
				box(st, Vector3(0, 0.39, 0.32), Vector3(0.30, 0.03, 0.36), trim)
				if wlayer == 3:
					box(glass, Vector3(0, 0.24, 0.32), Vector3(0.28, 0.10, 0.22), Color(0.45, 0.90, 1.0, 0.45))
				elif wlayer == 4 or wlayer == 2:
					box(win, Vector3(0, 0.34, 0.32), Vector3(0.28, 0.04, 0.34), glow)
				else:
					box(st, Vector3(-0.11, 0.43, 0.32), Vector3(0.06, 0.06, 0.32), stone_dk)
					box(st, Vector3(0.11, 0.43, 0.32), Vector3(0.06, 0.06, 0.32), stone_dk)
			if (wmask & 8) != 0:   # W (-X)
				box(st, Vector3(-0.32, 0.19, 0), Vector3(0.36, 0.38, 0.26), stone)
				box(st, Vector3(-0.32, 0.39, 0), Vector3(0.36, 0.03, 0.30), trim)
				if wlayer == 3:
					box(glass, Vector3(-0.32, 0.24, 0), Vector3(0.22, 0.10, 0.28), Color(0.45, 0.90, 1.0, 0.45))
				elif wlayer == 4 or wlayer == 2:
					box(win, Vector3(-0.32, 0.34, 0), Vector3(0.34, 0.04, 0.28), glow)
				else:
					box(st, Vector3(-0.32, 0.43, -0.11), Vector3(0.32, 0.06, 0.06), stone_dk)
					box(st, Vector3(-0.32, 0.43, 0.11), Vector3(0.32, 0.06, 0.06), stone_dk)
			box(win, Vector3(0, 0.48, 0.19), Vector3(0.07, 0.05, 0.02), glow)
			has_win = true
		Defs.CAR_GATE:
			var cmask := seed_value & 15
			var along_x := ((cmask & 10) != 0) and ((cmask & 5) == 0)
			var dark_deck := Color("#363d4a")
			var hull := Color("#e4e9f2")
			var trim := Color("#5d6a80")
			var warn := Color("#f2b632")
			var cyan := Color("#6ce6ff")
			box(st, Vector3(0, 0.025, 0), Vector3(1.0, 0.05, 1.0), dark_deck)
			if along_x:
				# Road runs E-W, pylons on N & S sides
				box(st, Vector3(-0.42, 0.055, 0), Vector3(0.10, 0.02, 0.56), warn)
				box(st, Vector3(0.42, 0.055, 0), Vector3(0.10, 0.02, 0.56), warn)
				box(st, Vector3(0, 0.34, -0.37), Vector3(0.76, 0.58, 0.22), hull)
				box(st, Vector3(0, 0.34, 0.37), Vector3(0.76, 0.58, 0.22), hull)
				box(st, Vector3(0, 0.68, 0), Vector3(0.84, 0.16, 0.96), hull)
				box(st, Vector3(0, 0.78, 0), Vector3(0.62, 0.06, 0.72), trim)
				box(st, Vector3(-0.36, 0.34, -0.25), Vector3(0.08, 0.52, 0.06), trim)
				box(st, Vector3(0.36, 0.34, -0.25), Vector3(0.08, 0.52, 0.06), trim)
				box(st, Vector3(-0.36, 0.34, 0.25), Vector3(0.08, 0.52, 0.06), trim)
				box(st, Vector3(0.36, 0.34, 0.25), Vector3(0.08, 0.52, 0.06), trim)
				box(win, Vector3(-0.39, 0.68, 0), Vector3(0.03, 0.07, 0.54), cyan)
				box(win, Vector3(0.39, 0.68, 0), Vector3(0.03, 0.07, 0.54), cyan)
				box(glass, Vector3(0, 0.34, 0), Vector3(0.04, 0.52, 0.50), Color(0.55, 0.92, 1.0, 0.42))
			else:
				# Road runs N-S, pylons on W & E sides
				box(st, Vector3(0, 0.055, -0.42), Vector3(0.56, 0.02, 0.10), warn)
				box(st, Vector3(0, 0.055, 0.42), Vector3(0.56, 0.02, 0.10), warn)
				box(st, Vector3(-0.37, 0.34, 0), Vector3(0.22, 0.58, 0.76), hull)
				box(st, Vector3(0.37, 0.34, 0), Vector3(0.22, 0.58, 0.76), hull)
				box(st, Vector3(0, 0.68, 0), Vector3(0.96, 0.16, 0.84), hull)
				box(st, Vector3(0, 0.78, 0), Vector3(0.72, 0.06, 0.62), trim)
				box(st, Vector3(-0.25, 0.34, -0.36), Vector3(0.06, 0.52, 0.08), trim)
				box(st, Vector3(-0.25, 0.34, 0.36), Vector3(0.06, 0.52, 0.08), trim)
				box(st, Vector3(0.25, 0.34, -0.36), Vector3(0.06, 0.52, 0.08), trim)
				box(st, Vector3(0.25, 0.34, 0.36), Vector3(0.06, 0.52, 0.08), trim)
				box(win, Vector3(0, 0.68, -0.39), Vector3(0.54, 0.07, 0.03), cyan)
				box(win, Vector3(0, 0.68, 0.39), Vector3(0.54, 0.07, 0.03), cyan)
				box(glass, Vector3(0, 0.34, 0), Vector3(0.50, 0.52, 0.04), Color(0.55, 0.92, 1.0, 0.42))
			cylinder(win, Vector3(0, 0.85, 0), 0.06, 0.08, cyan, 8)
			has_win = true
			has_glass = true
		Defs.GOV_CENTER, Defs.MINISTRY, Defs.PM_OFFICE, Defs.MILITARY_CAMP, Defs.PARLIAMENT, Defs.COURT, Defs.COMMAND_HQ:
			var lk: int = ((seed_value >> 16) & 7) if (seed_value & 0x80000) != 0 else 1
			_civic_military(st, win, glass, t, lk, rng)
			has_win = true
			if lk == 3:
				has_glass = true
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
		Defs.CELLTOWER:   # เสาสัญญาณ: เสาโครงสามเหลี่ยม แผงเสาอากาศ 3 ทิศ ไฟสัญญาณแดง
			box(st, Vector3(0, 0.03, 0), Vector3(0.5, 0.06, 0.5), Color("#8d95a3"))
			pyramid(st, Vector3(0, 0.06, 0), 0.34, 0.34, 0.62, Color("#c9ced8"))
			pyramid(st, Vector3(0, 0.06, 0), 0.2, 0.2, 0.62, Color("#e8ebf0"))
			cylinder(st, Vector3(0, 0.66, 0), 0.03, 0.5, Color("#9aa3b2"), 6)
			for a in 3:
				var an := TAU * a / 3.0
				box(st, Vector3(cos(an) * 0.07, 0.98, sin(an) * 0.07), Vector3(0.07, 0.2, 0.035), Color("#f4f6fa"))
			box(st, Vector3(0, 1.2, 0), Vector3(0.05, 0.05, 0.05), Color("#ff3b3b"))
			box(win, Vector3(0, 1.2, 0), Vector3(0.06, 0.06, 0.06), Color.WHITE)
			box(st, Vector3(0.3, 0.1, 0.3), Vector3(0.14, 0.12, 0.1), Color("#2f8cff"))   # ตู้อุปกรณ์เชื่อมสาย
			has_win = true
		Defs.BASESTATION:   # สถานีรับส่งสัญญาณ: ตู้เครื่อง เสาแผงสี่ทิศ จานไมโครเวฟ
			box(st, Vector3(0, 0.03, 0), Vector3(0.95, 0.06, 0.95), Color("#8d95a3"))
			box(st, Vector3(-0.22, 0.2, 0.2), Vector3(0.44, 0.28, 0.36), Color("#dfe3ea"))
			box(st, Vector3(-0.22, 0.36, 0.2), Vector3(0.48, 0.04, 0.4), Color("#7b8497"))
			box(st, Vector3(-0.22, 0.2, 0.385), Vector3(0.16, 0.2, 0.01), Color("#2f8cff"))
			cylinder(st, Vector3(0.22, 0.06, -0.15), 0.045, 0.95, Color("#b5bcc8"), 6)
			for a in 4:
				var an2 := TAU * a / 4.0 + 0.4
				box(st, Vector3(0.22 + cos(an2) * 0.09, 0.84, -0.15 + sin(an2) * 0.09), Vector3(0.08, 0.22, 0.035), Color("#f4f6fa"))
			cylinder(st, Vector3(0.22, 0.52, -0.15), 0.1, 0.03, Color("#f2f4f8"), 10)
			cylinder(st, Vector3(0.22, 0.66, -0.15), 0.1, 0.03, Color("#f2f4f8"), 10)
			box(st, Vector3(0.22, 0.98, -0.15), Vector3(0.05, 0.05, 0.05), Color("#ff3b3b"))
			box(win, Vector3(0.22, 0.98, -0.15), Vector3(0.06, 0.06, 0.06), Color.WHITE)
			box(win, Vector3(-0.22, 0.22, 0.392), Vector3(0.1, 0.05, 0.01), Color.WHITE)
			has_win = true
		Defs.TELCO:   # บริษัทโทรศัพท์: อาคารสำนักงานสีน้ำเงิน ป้ายโลโก้ส้ม เสาอากาศบนหลังคา
			box(st, Vector3(0, 0.03, 0), Vector3(0.98, 0.06, 0.98), Color("#8d95a3"))
			box(st, Vector3(0, 0.34, 0), Vector3(0.76, 0.56, 0.62), Color("#3d6fb6"))
			box(st, Vector3(0, 0.64, 0), Vector3(0.8, 0.05, 0.66), Color("#dfe6f2"))
			box(st, Vector3(0, 0.22, 0.316), Vector3(0.76, 0.045, 0.01), Color("#ffffff"))
			for r2 in 2:
				for c2 in 3:
					box(win, Vector3(-0.24 + 0.24 * c2, 0.3 + 0.2 * r2, 0.318), Vector3(0.12, 0.1, 0.01), Color.WHITE)
			cylinder(st, Vector3(0, 0.665, 0.1), 0.13, 0.03, Color("#ff8a3d"), 10)   # โลโก้โทรศัพท์
			box(st, Vector3(0, 0.7, 0.1), Vector3(0.1, 0.012, 0.03), Color("#ffffff"))
			cylinder(st, Vector3(-0.25, 0.665, -0.1), 0.03, 0.42, Color("#b5bcc8"), 6)
			box(st, Vector3(-0.25, 1.1, -0.1), Vector3(0.05, 0.05, 0.05), Color("#ff3b3b"))
			box(win, Vector3(-0.25, 1.1, -0.1), Vector3(0.06, 0.06, 0.06), Color.WHITE)
			box(st, Vector3(0.36, 0.1, 0.36), Vector3(0.14, 0.14, 0.1), Color("#27c4d8"))   # จุดรวมสาย Fiber
			has_win = true
		Defs.SATSTATION:   # สถานีดาวเทียม: จานใหญ่ ตัวดาวเทียมลอยเหนือจาน อาคารควบคุม
			box(st, Vector3(0, 0.03, 0), Vector3(1.0, 0.06, 1.0), Color("#8d95a3"))
			box(st, Vector3(0.32, 0.2, 0.3), Vector3(0.3, 0.26, 0.26), Color("#dfe3ea"))
			box(st, Vector3(0.32, 0.35, 0.3), Vector3(0.34, 0.04, 0.3), Color("#7b8497"))
			box(win, Vector3(0.32, 0.2, 0.432), Vector3(0.16, 0.08, 0.01), Color.WHITE)
			cylinder(st, Vector3(-0.1, 0.06, -0.1), 0.06, 0.34, Color("#9aa3b2"), 6)
			cylinder(st, Vector3(-0.1, 0.4, -0.1), 0.34, 0.035, Color("#f2f4f8"), 14)
			cylinder(st, Vector3(-0.1, 0.435, -0.1), 0.24, 0.03, Color("#d7dce5"), 14)
			cylinder(st, Vector3(-0.1, 0.465, -0.1), 0.12, 0.03, Color("#c3cad6"), 14)
			cylinder(st, Vector3(-0.1, 0.495, -0.1), 0.02, 0.24, Color("#6b7385"), 6)
			box(st, Vector3(-0.1, 0.74, -0.1), Vector3(0.06, 0.06, 0.06), Color("#ff9f1c"))
			box(st, Vector3(-0.1, 1.15, -0.1), Vector3(0.16, 0.11, 0.11), Color("#d4a92b"))   # ตัวดาวเทียม
			box(st, Vector3(-0.1, 1.15, -0.1), Vector3(0.1, 0.13, 0.13), Color("#b88f1f"))
			box(st, Vector3(-0.34, 1.15, -0.1), Vector3(0.28, 0.012, 0.13), Color("#2a4f9a"))
			box(st, Vector3(0.14, 1.15, -0.1), Vector3(0.28, 0.012, 0.13), Color("#2a4f9a"))
			box(win, Vector3(-0.1, 1.23, -0.1), Vector3(0.04, 0.04, 0.04), Color.WHITE)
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
	if level >= 2 and Defs.upgradable(t):
		_upgrade_extras(st, level)
	var mesh := st.commit()
	if has_win:
		win.commit(mesh)
	if has_glass:
		glass.commit(mesh)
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


# ปลาทะเลตัวเล็ก หัวชี้ +Z
static func fish(col: Color) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	box(st, Vector3(0, 0, 0.05), Vector3(0.18, 0.22, 0.5), col)
	box(st, Vector3(0, -0.04, 0.12), Vector3(0.19, 0.12, 0.3), col.lightened(0.45))
	box(st, Vector3(0, 0, 0.36), Vector3(0.14, 0.16, 0.14), col)
	box(st, Vector3(0, 0, -0.34), Vector3(0.04, 0.2, 0.2), col.darkened(0.15))
	box(st, Vector3(0, 0.15, 0.0), Vector3(0.03, 0.12, 0.2), col.darkened(0.15))
	box(st, Vector3(0.07, 0.05, 0.4), Vector3(0.03, 0.04, 0.02), Color.WHITE)
	box(st, Vector3(-0.07, 0.05, 0.4), Vector3(0.03, 0.04, 0.02), Color.WHITE)
	return st.commit()


# เมฆฉากหลังชั้นบรรยากาศ: ก้อนกล่องซ้อนกันรูปทรงสุ่มตามเมล็ดพันธุ์
static func cloud(seed_v: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	for i in rng.randi_range(5, 9):
		var w := rng.randf_range(2.5, 6.0)
		var h := rng.randf_range(1.0, 2.4)
		var d := rng.randf_range(2.0, 4.5)
		var c := Vector3(rng.randf_range(-5.0, 5.0), rng.randf_range(0.0, 1.3), rng.randf_range(-2.5, 2.5))
		var col := Color(1, 1, 1).lerp(Color("#d9e8f7"), rng.randf() * 0.4)
		box(st, c, Vector3(w, h, d), col)
		pyramid(st, Vector3(c.x, c.y + h * 0.5, c.z), w * 0.8, d * 0.8, h * 0.8, Color(1, 1, 1))
	return st.commit()


# เครื่องหมายอัปเกรด: ระดับ 2 = แผ่นฐานทอง + เสาทองมุมแปลง, ระดับ 3 = เสาสูงขึ้น + ยอดแหลมเรืองแสงสีฟ้า
static func _upgrade_extras(st: SurfaceTool, level: int) -> void:
	var gold := Color("#f2c14e")
	var gold_d := Color("#c9962b")
	box(st, Vector3(0, 0.012, 0), Vector3(1.0, 0.024, 1.0), gold_d)
	var h := 0.26 if level == 2 else 0.42
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			box(st, Vector3(0.46 * sx, h * 0.5, 0.46 * sz), Vector3(0.07, h, 0.07), gold)
			box(st, Vector3(0.46 * sx, h + 0.025, 0.46 * sz), Vector3(0.1, 0.05, 0.1), Color("#fff1b8"))
	if level >= 3:
		pyramid(st, Vector3(-0.46, h + 0.05, -0.46), 0.1, 0.1, 0.55, Color("#7fe8ff"))
		pyramid(st, Vector3(0.46, h + 0.05, 0.46), 0.1, 0.1, 0.55, Color("#7fe8ff"))
		box(st, Vector3(0, 0.03, 0.5), Vector3(0.5, 0.03, 0.04), Color("#fff1b8"))


# เสาไฟที่ฝังแล้ว: เหลือแค่ฝาบ่อสายไฟเรียบกับพื้น (ไม่มีเสา)
# ตู้ไฟ/สื่อสารบนดิน (ปลายสายใต้ดิน): ระดับ 1 ตู้เตี้ย, ระดับ 2 ตู้สูงมีแถบฟ้า, ระดับ 3 ตู้คู่มีเสาอากาศ
static func _cabinet(level: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var h := 0.42 + 0.1 * float(level - 1)
	box(st, Vector3(0, 0.04, 0), Vector3(0.46, 0.08, 0.34), Color("#5b606a"))
	box(st, Vector3(0, 0.08 + h * 0.5, 0), Vector3(0.38, h, 0.28), Color("#9aa3ad"))
	box(st, Vector3(0, 0.08 + h + 0.02, 0), Vector3(0.42, 0.04, 0.32), Color("#3c4350"))
	box(st, Vector3(0, 0.08 + h * 0.5, 0.145), Vector3(0.3, h * 0.82, 0.012), Color("#7c8590"))
	box(st, Vector3(0, 0.08 + h * 0.7, 0.152), Vector3(0.3, 0.035, 0.01), Color("#f2c14e"))
	box(st, Vector3(0.09, 0.08 + h * 0.45, 0.152), Vector3(0.05, 0.05, 0.01), Color("#2c3442"))
	if level >= 2:
		box(st, Vector3(0, 0.08 + h * 0.3, 0.152), Vector3(0.3, 0.03, 0.01), Color("#e0453a"))
	if level >= 3:
		box(st, Vector3(-0.27, 0.08 + h * 0.4, 0), Vector3(0.14, h * 0.8, 0.26), Color("#8791a0"))
		cylinder(st, Vector3(0.12, 0.08 + h + 0.04, 0), 0.012, 0.3, Color("#3c4350"), 5)
		box(st, Vector3(0.12, 0.08 + h + 0.34, 0), Vector3(0.05, 0.03, 0.05), Color("#ff5d5d"))
	return st.commit()


# ไอคอนเครื่องมือสายใต้ดิน: แผ่นตารางเล็กกับเส้นไฟ (เหลือง) และสื่อสาร (แดง) ทับกัน
static func _wire_icon(comm: bool) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	box(st, Vector3(0, 0.02, 0), Vector3(0.9, 0.04, 0.9), Color("#cfd8e3"))
	box(st, Vector3(0, 0.06, 0), Vector3(0.84, 0.03, 0.06), Color("#e0453a") if comm else Color("#f2c14e"))
	box(st, Vector3(-0.34, 0.14, -0.34), Vector3(0.14, 0.2, 0.14), Color("#9aa3ad"))
	box(st, Vector3(0.34, 0.14, 0.34), Vector3(0.14, 0.2, 0.14), Color("#9aa3ad"))
	return st.commit()


# โมดูลสื่อสารติดข้างตู้: กล่องแดงพร้อมไฟสถานะ (variant บิต 2 = มีอาคารสื่อสารติดตู้ ไฟเป็นสีส้ม)
static func _fiber_mesh(variant: int, _level: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var teal := Color("#e0453a")
	box(st, Vector3(0.27, 0.3, 0), Vector3(0.1, 0.34, 0.24), Color("#8a2a24"))
	box(st, Vector3(0.325, 0.3, 0), Vector3(0.012, 0.28, 0.18), teal)
	box(st, Vector3(0.33, 0.43, 0.06), Vector3(0.012, 0.03, 0.03), Color("#ff9f1c") if (variant & 2) != 0 else Color("#9dfcb0"))
	return st.commit()


# สิ่งปลูกสร้างราชการและทหาร 7 แบบ พร้อมหน้าตาเฉพาะตัวทั้ง 6 โซน (0 ใต้ดิน, 1 พื้นดิน, 2 พื้นน้ำ, 3 ใต้น้ำ, 4 ดวงจันทร์, 5 บรรยากาศ)
static func _civic_military(st: SurfaceTool, win: SurfaceTool, glass: SurfaceTool, t: int, lk: int, _rng: RandomNumberGenerator) -> void:
	var is_mil := (t == Defs.MILITARY_CAMP or t == Defs.COMMAND_HQ)
	# ชุดสีตามโซน
	var base_c := Color("#9aa3b2")
	var wall := Color("#f4efe4")
	var roof := Color("#3a6ea5")
	var acc := Color("#d9a938")
	var trim := Color("#e8e2d5")
	match lk:
		0:   # ใต้ดิน: บังเกอร์หินเข้ม & ทองเหลือง
			base_c = Color("#3a3530")
			wall = Color("#57514b") if not is_mil else Color("#42493f")
			roof = Color("#2d2925")
			acc = Color("#d99a3a")
			trim = Color("#787067")
		1:   # พื้นดิน: นีโอคลาสสิก/ไทย ครีมทอง (ค่ายทหาร=เขียวมะกอก)
			base_c = Color("#c9ced6")
			wall = Color("#f7f1e3") if not is_mil else Color("#55664c")
			roof = Color("#2d5f9a") if not is_mil else Color("#3b4636")
			acc = Color("#e0b03c") if not is_mil else Color("#d9534f")
			trim = Color("#ffffff") if not is_mil else Color("#8a9680")
		2:   # พื้นน้ำ: โป๊ะเรือ/นาวี ฟ้าขาว
			base_c = Color("#7b8fa3")
			wall = Color("#eef6fc") if not is_mil else Color("#526d82")
			roof = Color("#1f6f9e") if not is_mil else Color("#2c3e50")
			acc = Color("#38bdf8")
			trim = Color("#cfe8f7")
		3:   # ใต้น้ำ: อัลลอยเทอร์ควอยซ์ + โดมกระจก
			base_c = Color("#2c5a6e")
			wall = Color("#b8e8eb") if not is_mil else Color("#3e6e78")
			roof = Color("#1c8a8a")
			acc = Color("#5eead4")
			trim = Color("#e0f7fa")
		4:   # ดวงจันทร์: ไทเทเนียมโมโนลิธ + ฟอยล์ทอง
			base_c = Color("#5e6472")
			wall = Color("#d8dde6") if not is_mil else Color("#4f5666")
			roof = Color("#3c4252")
			acc = Color("#f2c14e")
			trim = Color("#eef1f7")
		5:   # บรรยากาศ: ป้อมเวหา ขาวฟ้า + ไอพ่นเรืองแสง
			base_c = Color("#dcebf7")
			wall = Color("#f7fbff") if not is_mil else Color("#647c99")
			roof = Color("#0ea5e9") if not is_mil else Color("#1e3a5f")
			acc = Color("#67e8f9")
			trim = Color("#ffffff")

	# ฐานเฉพาะแต่ละโซน
	if lk == 2:
		box(st, Vector3(0, 0.04, 0), Vector3(0.98, 0.08, 0.98), base_c)
		for px in [-0.4, 0.4]:
			for pz in [-0.4, 0.4]:
				cylinder(st, Vector3(px, 0.0, pz), 0.07, 0.08, Color("#e2e8f0"), 6)
	elif lk == 5:
		cylinder(st, Vector3(0, 0.02, 0), 0.48, 0.06, base_c, 12)
		cone(st, Vector3(0, 0.02, 0), 0.4, 0.18, roof, 10, false)
		for k in 4:
			var a := TAU * float(k) / 4.0 + 0.78
			cone(win, Vector3(cos(a) * 0.3, 0.0, sin(a) * 0.3), 0.06, 0.14, Color.WHITE, 6, false)
	else:
		box(st, Vector3(0, 0.04, 0), Vector3(0.96, 0.08, 0.96), base_c)

	# รูปทรงเฉพาะแต่ละอาคาร (7 แบบ)
	match t:
		Defs.GOV_CENTER:
			box(st, Vector3(0, 0.24, -0.04), Vector3(0.78, 0.32, 0.56), wall)
			box(st, Vector3(0, 0.42, -0.04), Vector3(0.84, 0.05, 0.62), roof)
			for k in 4:
				cylinder(st, Vector3(-0.27 + 0.18 * k, 0.08, 0.25), 0.035, 0.34, trim, 6)
			box(st, Vector3(0, 0.50, -0.04), Vector3(0.32, 0.12, 0.28), wall)
			pyramid(st, Vector3(0, 0.56, -0.04), 0.38, 0.34, 0.18, acc)
			for k in 3:
				box(win, Vector3(-0.22 + 0.22 * k, 0.26, 0.245), Vector3(0.11, 0.12, 0.015), Color.WHITE)
		Defs.COURT:
			box(st, Vector3(0, 0.12, 0), Vector3(0.88, 0.08, 0.68), trim)
			box(st, Vector3(0, 0.28, -0.04), Vector3(0.72, 0.26, 0.48), wall)
			for k in 5:
				cylinder(st, Vector3(-0.30 + 0.15 * k, 0.16, 0.22), 0.032, 0.28, trim, 6)
			pyramid(st, Vector3(0, 0.41, 0.04), 0.80, 0.42, 0.20, roof)
			box(st, Vector3(0, 0.60, 0.04), Vector3(0.06, 0.12, 0.06), acc)
			box(st, Vector3(0, 0.64, 0.04), Vector3(0.24, 0.025, 0.025), acc)
			box(win, Vector3(0, 0.26, 0.205), Vector3(0.46, 0.1, 0.015), Color.WHITE)
		Defs.MINISTRY:
			box(st, Vector3(0, 0.24, 0.0), Vector3(0.82, 0.32, 0.56), wall)
			box(st, Vector3(-0.26, 0.46, -0.08), Vector3(0.26, 0.26, 0.36), wall)
			box(st, Vector3(0.26, 0.46, -0.08), Vector3(0.26, 0.26, 0.36), wall)
			box(st, Vector3(0, 0.62, -0.08), Vector3(0.84, 0.06, 0.42), roof)
			pyramid(st, Vector3(0, 0.65, -0.08), 0.34, 0.34, 0.22, acc)
			for k in 3:
				box(win, Vector3(-0.26 + 0.26 * k, 0.26, 0.285), Vector3(0.14, 0.12, 0.015), Color.WHITE)
			box(win, Vector3(-0.26, 0.50, 0.105), Vector3(0.12, 0.09, 0.015), Color.WHITE)
			box(win, Vector3(0.26, 0.50, 0.105), Vector3(0.12, 0.09, 0.015), Color.WHITE)
		Defs.PARLIAMENT:
			cylinder(st, Vector3(0, 0.08, 0), 0.40, 0.18, trim, 12)
			cylinder(st, Vector3(0, 0.26, 0), 0.34, 0.18, wall, 12)
			cone(st, Vector3(0, 0.44, 0), 0.35, 0.26, roof, 12, true)
			cylinder(st, Vector3(0, 0.66, 0), 0.08, 0.12, acc, 8)
			cone(st, Vector3(0, 0.78, 0), 0.06, 0.16, acc, 8, true)
			for k in 6:
				var a2 := TAU * float(k) / 6.0
				box(win, Vector3(cos(a2) * 0.34, 0.34, sin(a2) * 0.34), Vector3(0.08, 0.09, 0.08), Color.WHITE)
		Defs.PM_OFFICE:
			box(st, Vector3(0, 0.20, 0), Vector3(0.88, 0.24, 0.64), wall)
			box(st, Vector3(0, 0.34, 0), Vector3(0.92, 0.04, 0.68), acc)
			box(st, Vector3(0, 0.48, -0.06), Vector3(0.58, 0.24, 0.46), wall)
			box(st, Vector3(0, 0.62, -0.06), Vector3(0.64, 0.05, 0.52), roof)
			cylinder(st, Vector3(0, 0.64, -0.06), 0.18, 0.10, trim, 10)
			cone(st, Vector3(0, 0.74, -0.06), 0.16, 0.28, acc, 10, true)
			box(st, Vector3(0.36, 0.08, 0.36), Vector3(0.02, 0.54, 0.02), trim)
			box(st, Vector3(0.42, 0.56, 0.36), Vector3(0.12, 0.08, 0.015), acc)
			for k in 4:
				box(win, Vector3(-0.30 + 0.20 * k, 0.22, 0.325), Vector3(0.10, 0.10, 0.015), Color.WHITE)
			box(win, Vector3(0, 0.48, 0.175), Vector3(0.34, 0.09, 0.015), Color.WHITE)
		Defs.MILITARY_CAMP:
			box(st, Vector3(-0.22, 0.20, -0.14), Vector3(0.42, 0.24, 0.38), wall)
			box(st, Vector3(0.24, 0.18, -0.18), Vector3(0.34, 0.20, 0.30), wall)
			box(st, Vector3(-0.22, 0.33, -0.14), Vector3(0.46, 0.04, 0.42), roof)
			box(st, Vector3(0.24, 0.29, -0.18), Vector3(0.38, 0.04, 0.34), roof)
			box(st, Vector3(0.32, 0.36, 0.28), Vector3(0.16, 0.52, 0.16), roof)
			box(st, Vector3(0.32, 0.64, 0.28), Vector3(0.22, 0.06, 0.22), acc)
			box(st, Vector3(-0.22, 0.10, 0.28), Vector3(0.34, 0.05, 0.18), trim)
			box(win, Vector3(0.32, 0.54, 0.365), Vector3(0.12, 0.06, 0.015), Color.WHITE)
			box(win, Vector3(-0.22, 0.22, 0.055), Vector3(0.24, 0.08, 0.015), Color.WHITE)
		Defs.COMMAND_HQ:
			box(st, Vector3(0, 0.24, -0.02), Vector3(0.86, 0.32, 0.70), wall)
			box(st, Vector3(0, 0.43, -0.02), Vector3(0.68, 0.10, 0.54), roof)
			cylinder(st, Vector3(-0.18, 0.48, -0.02), 0.10, 0.36, trim, 8)
			cone(st, Vector3(-0.18, 0.84, -0.02), 0.12, 0.16, acc, 8, true)
			cylinder(st, Vector3(0.22, 0.48, -0.02), 0.14, 0.20, Color("#e2e8f0"), 10)
			box(st, Vector3(0, 0.20, 0.34), Vector3(0.46, 0.04, 0.02), acc)
			box(win, Vector3(-0.18, 0.78, -0.02), Vector3(0.12, 0.05, 0.12), Color.WHITE)
			for k in 3:
				box(win, Vector3(-0.26 + 0.26 * k, 0.28, 0.335), Vector3(0.12, 0.09, 0.015), Color.WHITE)

	if lk == 3:
		_glass_dome(glass, 0.48, 0.96, Color(0.55, 0.88, 1.0, 0.13))


