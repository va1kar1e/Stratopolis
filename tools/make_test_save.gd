extends SceneTree
# สร้างเซฟ Sandbox สำหรับทดสอบโหมด "ใต้ผิว": ถนน บ้าน ไฟ น้ำ รางรถไฟ+สถานี สายไฟฝัง Fiber ฝัง/ไม่ฝัง เสาสัญญาณ บริษัทโทรศัพท์
# ใช้: godot --headless --path . -s tools/make_test_save.gd -- <โฟลเดอร์ปลายทาง> [ช่อง 1-5]
# ได้ไฟล์ slotN.json และ slotN.meta.json ในโฟลเดอร์ปลายทาง

const City = preload("res://scripts/city.gd")
const Defs = preload("res://scripts/defs.gd")
const K := 1   # ชั้นพื้นดิน

var c: City


func P(t: int, x: int, z: int) -> void:
	var e := c.place(t, x, z, K)
	if e != "":
		print("  ! วาง type %d ที่ (%d,%d) ไม่ได้: %s" % [t, x, z, e])


func e_up(city: City, x: int) -> void:
	var e := city.upgrade(city.idx(x, 48, K))
	print("อัปเกรดตู้ x=%d: " % x, "ok" if e == "" else e)


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir: String = args[0] if args.size() > 0 else "/tmp"
	var slot: int = int(args[1]) if args.size() > 1 else 1
	c = City.new()
	c.sandbox = true
	c.money = 1000000.0
	c.generate(20260101)
	# เคลียร์พื้นที่ทดสอบให้โล่ง (กลางแผนที่โล่งอยู่แล้ว แต่กันพลาด)
	for x in range(34, 66):
		for z in range(44, 62):
			c.terrain[c.idx(x, z, K)] = Defs.T_GRASS
	# ถนน + บ้าน
	for x in range(40, 61):
		P(Defs.ROAD, x, 50)
	for x in [41, 49, 57, 59]:
		P(Defs.HOUSE, x, 49)
	P(Defs.SHOP, 43, 49)
	P(Defs.SHOP, 51, 49)
	P(Defs.POWER, 37, 47)
	c.terrain[c.idx(36, 49, K)] = Defs.T_WATER   # ปั๊มน้ำและโรงบำบัดต้องวางติดผืนน้ำ
	P(Defs.WATER, 37, 49)
	P(Defs.LANDFILL, 46, 51)
	P(Defs.LANDFILL, 56, 51)
	# ตู้ไฟ/สื่อสารบนดิน: C ติดโรงไฟฟ้า, A/B/D ติดบ้าน; ลากสายใต้ดิน C-A-B-D (ช่องใต้ดินระหว่างตู้ 3 / 7 / 7 ช่อง)
	var cab := {"C": 38, "A": 42, "B": 50, "D": 58}
	for n in cab:
		P(Defs.POLE, cab[n], 48)
	var links := [["C", "A"], ["A", "B"], ["B", "D"]]
	if args.size() > 2 and args[2] == "skipBD":   # ทดสอบเชิงลบ: ไม่ลากสาย B-D แล้วตู้ D ต้องไม่มีไฟ
		links.pop_back()
	for l in links:
		var path := []
		for x in range(cab[l[0]], cab[l[1]] + 1):
			path.append(c.idx(x, 48, K))
		var we := c.place_wire(path, 0)   # สายไฟ
		var we2 := c.place_wire(path, 1)   # สายสื่อสาร ทับช่องเดียวกัน
		var we3 := c.place_wire(path, 0)   # ซ้ำชนิดเดิม ต้องถูกปฏิเสธ
		print("สาย %s-%s: ไฟ=%s  สื่อสาร=%s  ไฟซ้ำ(ต้องปฏิเสธ)=%s" % [l[0], l[1], "ok" if we == "" else we, "ok" if we2 == "" else we2, we3])
	var too_long := []
	for x in range(38, 59):
		too_long.append(c.idx(x, 48, K))
	print("ทดสอบสายยาวเกินระยะ (ต้องถูกปฏิเสธ): ", c.wire_error(too_long))
	for n in cab:
		P(Defs.FIBER, cab[n], 48)
	e_up(c, 42)
	# ท่อน้ำ (แยกจากสายไฟ) วิ่งใต้แนวตู้
	for x in range(38, 60):
		P(Defs.PIPE, x, 48)
	# บำบัดน้ำเสีย + ท่อน้ำเสียทับแนวท่อน้ำ/สายเดียวกัน (ต่อถึงบ้านทุกหลังที่ z=49)
	P(Defs.WASTEWATER, 36, 48)
	for x in range(37, 60):
		if args.size() > 2 and args[2] == "nosewer":   # ทดสอบเชิงลบ: ไม่มีท่อน้ำเสีย บ้านต้องไม่ถูกบำบัด
			break
		P(Defs.SEWER, x, 48)
	# รางรถไฟฟ้าใต้ผิว + สถานี 2 แห่ง
	P(Defs.STATION, 41, 53)
	P(Defs.STATION, 59, 53)
	for x in range(42, 59):
		P(Defs.TRACK, x, 53)
	# เสาสัญญาณ + บริษัทโทรศัพท์ ติดตู้ D ที่มีโมดูลสื่อสาร
	P(Defs.CELLTOWER, 59, 47)
	P(Defs.TELCO, 57, 47)
	# ตู้โดดเดี่ยวที่ยังไม่ต่อสาย (ดูรูปตู้ระดับ 1)
	P(Defs.POLE, 46, 56)
	for i in 40:
		c.tick(true)
	c.peak_pop = maxi(c.peak_pop, int(c.stats.get("pop", 0)))
	var d := c.to_dict()
	d["day_t"] = 0.4
	d["disasters_on"] = false
	d["weird_on"] = false
	d["pop_now"] = int(c.stats.get("pop", 0))
	DirAccess.make_dir_recursive_absolute(out_dir)
	var f := FileAccess.open("%s/slot%d.json" % [out_dir, slot], FileAccess.WRITE)
	f.store_string(JSON.stringify(d))
	f.close()
	var m := {"sandbox": true, "pop": d["pop_now"], "peak": c.peak_pop, "money": int(c.money), "ver": int(d["version"]), "saved": "ทดสอบ ใต้ผิว"}
	var fm := FileAccess.open("%s/slot%d.meta.json" % [out_dir, slot], FileAccess.WRITE)
	fm.store_string(JSON.stringify(m))
	fm.close()
	var pw := []
	for x in [41, 43, 49, 51, 57, 59]:
		pw.append("%d:%d" % [x, c.power_ok[c.idx(x, 49, K)]])
	print("ไฟถึงอาคาร (x:1=มีไฟ): ", " ".join(pw))
	var sw := []
	for x in [41, 43, 49, 51, 57, 59]:
		sw.append("%d:w%d/s%d" % [x, c.water_ok[c.idx(x, 49, K)], c.sewage_ok[c.idx(x, 49, K)]])
	print("น้ำ/น้ำเสียบำบัด (w=น้ำ s=บำบัด): ", " ".join(sw), "  มลพิษ=%.2f" % c.pollution)
	var mods := 0
	for i in City.CELLS:
		if c.fiber[i] > 0: mods += 1
	print("เสร็จ: pop=%d  สาย=%d  โมดูลสื่อสาร=%d  ไฟ %d/%d  สัญญาณ %d%%  สมาชิก %d  → %s/slot%d.json" % [d["pop_now"], c.wires.size(), mods, int(c.stats.get("pw_dem", 0)), int(c.stats.get("pw_cap", 0)), int(float(c.stats.get("signal", 0.0)) * 100.0), int(c.stats.get("subs", 0)), out_dir, slot])
	quit()
