extends SceneTree
# สร้างเซฟพร้อมทดสอบระบบ การค้าระหว่างประเทศ · การทูต · ป้องกันประเทศ · เควสต์ · อัปเกรด
# ใช้: godot --headless --path . -s tools/make_diplo_test_save.gd -- <โฟลเดอร์ปลายทาง> [ช่อง 1-5]
# ค่าเริ่มต้นใช้ช่อง 5 (จะได้ไม่ทับเซฟช่อง 1 ของผู้เล่น) โหมดปกติ เงิน $35,000

const City = preload("res://scripts/city.gd")
const Defs = preload("res://scripts/defs.gd")
const K := 1   # ชั้นพื้นดิน

var c: City


func P(t: int, x: int, z: int) -> void:
	var e := c.place(t, x, z, K)
	if e != "":
		print("  ! วาง type %d ที่ (%d,%d) ไม่ได้: %s" % [t, x, z, e])


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir: String = args[0] if args.size() > 0 else "/tmp"
	var slot: int = int(args[1]) if args.size() > 1 else 5
	c = City.new()
	c.sandbox = false
	c.money = 80000.0
	c.peak_pop = 140
	c.generate(20261221)
	# เคลียร์พื้นที่ทดสอบกลางแผนที่ให้โล่ง
	for x in range(34, 68):
		for z in range(42, 62):
			c.terrain[c.idx(x, z, K)] = Defs.T_GRASS
	# ปลดล็อกอาคารพื้นฐาน + 4 อาคารใหม่ (EMBASSY/RADAR/SAM/MISSILE_BASE)
	for t in [Defs.EMBASSY, Defs.RADAR, Defs.SAM, Defs.MISSILE_BASE, Defs.SOLAR, Defs.PARK, Defs.FIRESTATION, Defs.WARNCENTER]:
		if not c.unlocked.has(t):
			c.unlocked.append(t)
	# ถนนหลัก 2 แนว
	for x in range(39, 63):
		P(Defs.ROAD, x, 50)
		P(Defs.ROAD, x, 54)
	for z in range(50, 55):
		P(Defs.ROAD, 45, z)
		P(Defs.ROAD, 55, z)
	# บ้าน & ร้านค้าให้ประชากรเกิน 120 และรายได้ดี
	for x in [40, 41, 42, 43, 46, 47, 48, 49, 51, 52, 53, 56, 57, 58]:
		P(Defs.HOUSE, x, 49)
		P(Defs.HOUSE, x, 55)
	for x in [44, 50, 54, 59]:
		P(Defs.SHOP, x, 49)
		P(Defs.SHOP, x, 55)
	# สาธารณูปโภค
	P(Defs.POWER, 37, 47)
	P(Defs.POWER, 37, 52)
	P(Defs.SOLAR, 37, 55)
	c.terrain[c.idx(36, 49, K)] = Defs.T_WATER
	P(Defs.WATER, 37, 49)
	P(Defs.WASTEWATER, 36, 48)
	P(Defs.LANDFILL, 46, 51)
	P(Defs.LANDFILL, 56, 51)
	P(Defs.PARK, 48, 52)
	P(Defs.PARK, 52, 52)
	P(Defs.FIRESTATION, 50, 52)
	# ตู้ไฟ & สายไฟใต้ดิน
	var cab := [38, 44, 50, 56, 61]
	for cx in cab:
		P(Defs.POLE, cx, 48)
	for k in cab.size() - 1:
		var path := []
		for x in range(cab[k], cab[k + 1] + 1):
			path.append(c.idx(x, 48, K))
		c.place_wire(path, 0)
	# ท่อน้ำและท่อน้ำเสีย
	for x in range(38, 62):
		P(Defs.PIPE, x, 48)
		P(Defs.SEWER, x, 48)
	# อาคารใหม่ทั้ง 4 หลัง (ระดับ 1 พร้อมให้ลองอัปเกรดเป็น 2/3)
	P(Defs.EMBASSY, 60, 49)
	P(Defs.RADAR, 61, 49)
	P(Defs.SAM, 60, 55)
	P(Defs.MISSILE_BASE, 61, 55)
	# ตั้งค่าความสัมพันธ์ประเทศให้พร้อมทดสอบทุกปุ่มทันที
	c._init_nations()
	for n in c.nations:
		match str(n["id"]):
			"arura":
				n["rel"] = 40; n["trade"] = true
			"solaris":
				n["rel"] = 25; n["trade"] = false   # กด 'เปิดการค้า' เพื่อจบเควสต์ tu_trade2 ได้ทันที
			"borea":
				n["rel"] = 5; n["trade"] = false
			"aura":
				n["rel"] = -30; n["trade"] = false
			"kronos":
				n["rel"] = -60; n["trade"] = false; n["strength"] = 90   # พร้อมกด 'จำลองการโจมตี'
	# เดินเกมให้ระบบนิ่งแล้วเติมจรวดให้เต็ม 3 ลูก
	for _i in 20:
		c.tick(false)
	c.missile_stock = 3
	c.money = 35000.0
	c.peak_pop = maxi(c.peak_pop, maxi(140, int(c.stats.get("pop", 0))))
	var d := c.to_dict()
	d["day_t"] = 0.42
	d["disasters_on"] = false
	d["weird_on"] = false
	d["pop_now"] = int(c.stats.get("pop", 0))
	DirAccess.make_dir_recursive_absolute(out_dir)
	var f := FileAccess.open("%s/slot%d.json" % [out_dir, slot], FileAccess.WRITE)
	f.store_string(JSON.stringify(d))
	f.close()
	var m := {
		"sandbox": false,
		"pop": d["pop_now"],
		"peak": c.peak_pop,
		"money": int(c.money),
		"ver": int(d["version"]),
		"saved": "ทดสอบ การทูต/จรวด",
	}
	var fm := FileAccess.open("%s/slot%d.meta.json" % [out_dir, slot], FileAccess.WRITE)
	fm.store_string(JSON.stringify(m))
	fm.close()
	print("สร้างเซฟพร้อมทดสอบแล้ว: %s/slot%d.json  (pop=%d, money=$%d, missiles=%d, intercept=%d%%)" % [
		out_dir, slot, d["pop_now"], int(c.money), c.missile_stock, int(c.stats.get("intercept_pct", 0))
	])
	quit()
