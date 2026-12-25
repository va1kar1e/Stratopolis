extends RefCounted
# แกนจำลองเมือง: กริด + ไฟฟ้า(ตู้ไฟ+สายใต้ดิน) + ประปา(ท่อ) + ขยะ + จราจร + เศรษฐกิจ (ไม่ยุ่งกับกราฟิก)

const Defs = preload("res://scripts/defs.gd")
const Regions = preload("res://scripts/regions.gd")
const N := 96
const NN := N * N
const LAYERS := 6          # 0 = ใต้ดิน, 1 = พื้นดิน, 2 = ลอยฟ้า, 3 = ใต้น้ำ, 4 = ดวงจันทร์, 5 = ชั้นบรรยากาศ
# ชั้นที่ต่อกันด้วยลิฟต์ (ใต้น้ำต่อขึ้นพื้นดิน)
const VADJ := [[1], [0, 2, 3, 5], [1], [1], [], [1]]   # ลิฟต์ต่อระหว่างชั้น (ดวงจันทร์ไม่มีลิฟต์)
const CELLS := NN * LAYERS

var type := PackedInt32Array()
var level := PackedByteArray()   # ระดับอัปเกรดต่อช่อง (1-3)
var fiber := PackedByteArray()   # โมดูลสื่อสารบนตู้ (ระบบเก่าเรียกสาย Fiber; ชั้นข้อมูลแยกจากอาคาร): 0 ไม่มี 1 มี
var pipe := PackedByteArray()    # ท่อน้ำใต้ผิว (ชั้นข้อมูลแยกจากอาคาร) 0/1
var sewer := PackedByteArray()   # ท่อน้ำเสียใต้ผิว 0/1 (ทับท่อน้ำ/สายได้ ทับรางไม่ได้)
var rail := PackedByteArray()    # รางใต้ผิว 0 ไม่มี 1 รางรถไฟฟ้า 2 รางแม่เหล็ก
var sub_rev := 0                 # นับครั้งที่ท่อ/รางเปลี่ยน (ให้ภาพซิงก์ใหม่)
var fiber_rev := 0               # นับครั้งที่สาย Fiber เปลี่ยน (ให้ภาพซิงก์ใหม่)
var last_upgraded: Array = []
var road_ok := PackedByteArray()
var power_ok := PackedByteArray()
var water_ok := PackedByteArray()
var waste_ok := PackedByteArray()
var active := PackedByteArray()
var traffic := PackedInt32Array()
var money := 5000.0
var sandbox := false     # โหมดอิสระ: เงินไม่จำกัด
var quests_done: Array = []     # id เควสต์ที่สำเร็จแล้ว
var peak_pop := 0                # ประชากรสูงสุดที่เคยมี (ใช้ปลดล็อกสิ่งปลูกสร้าง)
var unlocked: Array = []         # ชนิดอาคารที่ปลดล็อกแล้ว (ไม่ล็อกกลับแม้ประชากรลด)
var zones_unlocked: Array = []   # โซน (ชั้น) ที่ปลดล็อกแล้ว นอกจากพื้นดิน/ใต้ดินที่มีตั้งแต่ต้น
var unlock_events: Array = []    # ข้อความปลดล็อกของรอบนี้ (main อ่านแล้วแสดง)
var migration_note := ""   # ข้อความแจ้งผู้เล่นหลังย้ายเซฟเก่า
# --- การค้าระหว่างประเทศ การทูต และป้องกันประเทศ ---
var nations: Array = []
var missile_stock := 0
var missile_refill := 0.0
var diplo_raid_t := 22
var intercept_n := 0
var retal_n := 0
var diplo_events: Array = []   # ข้อความแจ้งเตือน [{kind, msg}]
var diplo_fx: Array = []       # คิว FX จรวด/สกัดกั้น/ตอบโต้สำหรับ main.gd
var unlock_quiet := false        # โหลดเซฟ: ปลดล็อกเงียบๆ ไม่ขึ้นข้อความ
var quest_events: Array = []    # ข้อความเควสต์สำเร็จของรอบนี้ (main อ่านแล้วแสดง)
var quest_vals := {}
var quest_baseline := false      # เซฟเก่าก่อนมีเควสต์: ทำเครื่องหมายสำเร็จเงียบๆ ไม่แจกเงิน
var stats := {}
var links_power: Array = []   # (เลิกใช้วาดสายแล้ว: สายไฟอยู่ใต้ดินทั้งหมด) เก็บไว้ให้โครงข่ายเดิมทำงาน
# สายใต้ดินระหว่างตู้ 2 ตู้ (ตู้อยู่บนดิน สายอยู่ใต้ดินยาวตามระดับตู้) ชนิด kind: 0=สายไฟ 1=สายสื่อสาร (คนละเส้น ทับช่องเดียวกันได้)
var wires: Array = []        # [ช่องตู้ a, ช่องตู้ b, PackedInt32Array ช่องใต้ดินระหว่างตู้, kind]
var _wire_adj := [{}, {}]   # [สายไฟ, สายสื่อสาร]
var _wire_adj_dirty := true
var links_water: Array = []
var links_sewer: Array = []
var links_vert: Array = []    # Vector2i(ลิฟต์ชั้นล่าง, ลิฟต์ชั้นบน)
var by_metro := PackedByteArray()
var last_placed: Array = []   # ช่องที่เพิ่งวาง/รื้อ (ลิฟต์ทะลุหลายชั้น)
var last_removed: Array = []
var region: String = "coastal"     # ภูมิภาคของเมือง (Regions.DATA)
var terrain := PackedByteArray()   # ภูมิประเทศของแต่ละช่อง (Defs.T_*)
var terrain_dirty := false         # ภูมิประเทศเปลี่ยน -> ให้วาดใหม่
var terrain_dirty_mask := 0        # บิตของชั้นที่ต้องวาดภูมิประเทศใหม่ (วาดเฉพาะชั้นที่เปลี่ยน)
var terrain_dirty_chunks: Array = [{}, {}, {}, {}, {}, {}]   # Vector2i(cx, cz) ต่อชั้น (16x16)


func _td(i: int) -> void:
	var k := lk(i)
	var rem := i % NN
	var cx := (rem % N) >> 4
	var cz := (rem / N) >> 4
	terrain_dirty = true
	terrain_dirty_mask |= 1 << k
	(terrain_dirty_chunks[k] as Dictionary)[Vector2i(cx, cz)] = true

var planted := PackedByteArray()   # ต้นไม้ที่ผู้เล่นปลูก (นับเป็นพื้นที่สีเขียว)
var sewage_ok := PackedByteArray()
var comm_ok := PackedByteArray()
var herd := {}
var insurance := 0       # 0 ไม่มี, 1 พื้นฐาน, 2 พรีเมียม
var tax_res := 9         # ภาษีที่อยู่อาศัย (%)
var tax_com := 9         # ภาษีการค้า/ท่องเที่ยว (%)
var tax_ind := 9         # ภาษีอุตสาหกรรม/ส่งออก (%)
var bud_edu := 100       # งบการศึกษา (% ของปกติ)
var bud_safe := 100      # งบความปลอดภัย (ดับเพลิง/ภัยพิบัติ)
var bud_env := 100       # งบสิ่งแวดล้อม (สวน/ความสะอาด)
var debt := 0.0          # เงินกู้ค้างชำระ
var repaid_total := 0.0
var satisfaction := 60.0
var ins_wait := 0        # รอบที่เหลือก่อนประกันมีผล
var claims_total := 0.0
var ruins := {}          # ช่อง -> ชนิดอาคารเดิมที่พังและรอซ่อม
var fx := {}              # เอฟเฟกต์เหตุการณ์แปลก: ชื่อ -> จำนวนรอบที่เหลือ (solar, comet, circle, tech, abduct)
var weird_n := 0         # จำนวนเหตุการณ์แปลกที่เคยเจอ
var reclaimed_n := 0     # จำนวนซากอาคารที่กู้คืน/ซ่อมแซมแล้ว
var fires := {}          # ช่อง -> จำนวนรอบที่ไฟจะลุกไหม้ต่อ
var floods := {}         # ช่อง -> จำนวนรอบที่น้ำจะท่วมต่อ
var spill_t := 0         # น้ำมันรั่ว: จำนวนรอบที่ยังปนเปื้อน
var last_destroyed := []
var hazard_events := []  # ข้อความเหตุการณ์ภัยพิบัติให้ UI แสดง
var disaster_n := 0
var rng_d := RandomNumberGenerator.new()
var fields := {}   # ปริมาณน้ำมัน/ก๊าซที่เหลือในแต่ละบ่อ (คงอยู่แม้รื้อแท่น)                     # ฟาร์ม -> จำนวนสัตว์
var daylight := 1.0                # ความสว่างแดด 0..1 (ตั้งโดย main) ใช้กับโซลาร์เซลล์
var pollution := 0.0               # สัดส่วนน้ำเสียที่ไม่ได้บำบัด 0..1
var weather := "clear"             # สภาพอากาศปัจจุบัน: clear, rain, snow, sandstorm
var weather_t := 0                 # รอบที่เหลือก่อนเปลี่ยนสภาพอากาศ
var wall_breach_cell := -1         # ช่องกำแพงเมืองที่แตกในด่านซอมบี้ (-1 = ปกติ)
var fp_owner := {}                 # ช่องรอง (FOOTPRINT_PART) -> ช่องหลักของอาคารขนาดใหญ่


func _fp_dict() -> Dictionary:
	var d := {}
	for k in fp_owner:
		d[str(k)] = fp_owner[k]
	return d


func anchor_of(i: int) -> int:
	if i >= 0 and i < CELLS and type[i] == Defs.FOOTPRINT_PART:
		return int(fp_owner.get(i, i))
	return i


func footprint_cells(t: int, x: int, z: int, k: int) -> Array[int]:
	var fp: Vector2i = Defs.footprint(t)
	var res: Array[int] = []
	for dz in fp.y:
		for dx in fp.x:
			if inb(x + dx, z + dz):
				res.append(idx(x + dx, z + dz, k))
	return res


func _init() -> void:
	type.resize(CELLS); traffic.resize(CELLS)
	level.resize(CELLS); level.fill(1)
	fiber.resize(CELLS); fiber.fill(0)
	pipe.resize(CELLS); pipe.fill(0)
	sewer.resize(CELLS); sewer.fill(0)
	rail.resize(CELLS); rail.fill(0)
	road_ok.resize(CELLS); power_ok.resize(CELLS); water_ok.resize(CELLS); comm_ok.resize(CELLS)
	waste_ok.resize(CELLS); active.resize(CELLS); by_metro.resize(CELLS)
	terrain.resize(CELLS); planted.resize(CELLS); sewage_ok.resize(CELLS)
	generate(randi())


func _ruins_dict() -> Dictionary:
	var rd := {}
	for i in ruins:
		rd[str(i)] = ruins[i]
	return rd


func _fields_dict() -> Dictionary:
	var fd := {}
	for i in fields:
		fd[str(i)] = fields[i]
	return fd


func to_dict() -> Dictionary:
	var hd := {}
	for i in herd:
		hd[str(i)] = herd[i]
	return {"fiber": _fiber_dict(), "pipe": _sub_dict(pipe), "sewer": _sub_dict(sewer), "rail": _sub_dict(rail), "version": Defs.SAVE_VERSION, "money": money, "type": Array(type), "terrain": Array(terrain), "planted": Array(planted), "herd": hd, "fields": _fields_dict(), "ruins": _ruins_dict(), "insurance": insurance, "ins_wait": ins_wait, "claims": claims_total, "sandbox": sandbox, "tax": [tax_res, tax_com, tax_ind], "bud": [bud_edu, bud_safe, bud_env], "debt": debt, "repaid": repaid_total, "quests_done": quests_done, "quest_ver": Defs.QUEST_VER, "weird_n": weird_n, "reclaimed_n": reclaimed_n, "peak_pop": peak_pop, "unlocked": unlocked, "zones_unlocked": zones_unlocked, "levels": _levels_dict(), "wires": _wires_list(), "nations": nations, "missile_stock": missile_stock, "diplo_raid_t": diplo_raid_t, "intercept_n": intercept_n, "retal_n": retal_n, "region": region, "weather": weather, "weather_t": weather_t, "wall_breach_cell": wall_breach_cell, "fp_owner": _fp_dict()}


# แปลงลำดับช่องของเซฟ (แผนที่ขนาด n_old, จำนวนชั้น layers_in) เป็นลำดับช่องของแผนที่ปัจจุบัน
# ระบบสื่อสาร: เสาสัญญาณ/สถานีรับส่ง/ดาวเทียม ต้องต่อถึงบริษัทโทรศัพท์ (ผ่านสายสื่อสารใต้ดินระหว่างตู้ หรืออยู่ติดกัน)
# ดาวเทียมไม่ต้องต่อสาย ครอบคลุมทุกชั้นในรัศมี คืน {signal 0..1, subs, rev, towers, online}
func _comm_calc(homes: Array, pop_now: float) -> Dictionary:
	var res := {"signal": 0.0, "subs": 0.0, "rev": 0.0, "towers": 0, "online": 0}
	var nodes_b := []   # อาคารสื่อสาร
	for i in occ:
		if Defs.INFO.has(type[i]) and Defs.INFO[type[i]].has("comm"):
			nodes_b.append(i)
	if nodes_b.is_empty():
		return res
	# union-find: ตู้ที่ติดโมดูลสื่อสารต่อกันด้วยสายสื่อสารใต้ดิน / อาคารติดตู้ (รวมทแยง) หรือติดกันเองต่อกัน
	var par := {}
	var fcells := []
	for i in CELLS:
		if fiber[i] > 0 and type[i] == Defs.POLE:
			fcells.append(i)
	for i in fcells:
		par[i] = i
	for i in nodes_b:
		par[i] = i
	var find := func(a: int) -> int:
		var r := a
		while par[r] != r:
			r = par[r]
		while par[a] != r:
			var nx: int = par[a]
			par[a] = r
			a = nx
		return r
	for i in fcells:   # โมดูลสื่อสารบนตู้ที่ติดกัน หรือต่อกันด้วยสายใต้ดิน (ไฟและสื่อสารไปด้วยกัน)
		var k := lk(i)
		for dz in range(-1, 2):
			for dx in range(-1, 2):
				if dx == 0 and dz == 0:
					continue
				var x := lx(i) + dx
				var z := lz(i) + dz
				if not inb(x, z):
					continue
				var j := idx(x, z, k)
				if j > i and par.has(j):
					var a: int = find.call(i)
					var b: int = find.call(j)
					if a != b:
						par[a] = b
		for j in wire_adj(1).get(i, []):
			if par.has(j):
				var a2: int = find.call(i)
				var b2: int = find.call(j)
				if a2 != b2:
					par[a2] = b2
	var comm_wmap := _wire_cell_map(1)
	for i in nodes_b:   # โรงสื่อสาร (เสา/สถานีรับส่ง/บริษัทโทรศัพท์) ต่อสายสื่อสารตรงได้ไม่ต้องมีตู้
		for j in wire_adj(1).get(i, []):
			if par.has(j):
				var a3: int = find.call(i)
				var b3: int = find.call(j)
				if a3 != b3:
					par[a3] = b3
		if comm_wmap.has(i):
			var ep: int = int(comm_wmap[i])
			if par.has(ep):
				var a4: int = find.call(i)
				var b4: int = find.call(ep)
				if a4 != b4:
					par[a4] = b4
		var bx := lx(i)
		var bz := lz(i)
		var bk := lk(i)
		for dv in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nx: int = bx + dv.x
			var nz: int = bz + dv.y
			if inb(nx, nz):
				var nj := cidx(nx, nz, bk)
				if comm_wmap.has(nj):
					var ep2: int = int(comm_wmap[nj])
					if par.has(ep2):
						var a5: int = find.call(i)
						var b5: int = find.call(ep2)
						if a5 != b5:
							par[a5] = b5
	for i in nodes_b:
		var k := lk(i)
		for dz in range(-1, 2):
			for dx in range(-1, 2):
				if dx == 0 and dz == 0:
					continue
				var x := lx(i) + dx
				var z := lz(i) + dz
				if not inb(x, z):
					continue
				var j := idx(x, z, k)
				if par.has(j):
					var a: int = find.call(i)
					var b: int = find.call(j)
					if a != b:
						par[a] = b
	# ความจุต่อกลุ่ม (บริษัทโทรศัพท์ + สถานีดาวเทียม) และเสาที่ออนไลน์
	var cap := {}
	for i in nodes_b:
		var cm: Dictionary = Defs.INFO[type[i]]["comm"]
		if cm.has("cap"):
			var g: int = find.call(i)
			cap[g] = float(cap.get(g, 0.0)) + float(cm["cap"]) * lvm(i)
	var towers := []   # [i, r, sat, group]
	for i in nodes_b:
		var cm: Dictionary = Defs.INFO[type[i]]["comm"]
		var g: int = find.call(i)
		res["towers"] += 1
		if float(cap.get(g, 0.0)) > 0.0:
			res["online"] += 1
			towers.append([i, float(cm["r"]) * Defs.LV_RADIUS[lv(i) - 1], bool(cm.get("sat", false)), g])
	if towers.is_empty():
		return res
	var demand := {}
	var tot := 0.0
	var home_g := []
	for h in homes:
		var p: float = float(Defs.INFO[type[h]]["pop"]) * lvm(h)
		tot += p
		var got := -1
		for tw in towers:
			var ti: int = tw[0]
			if not tw[2] and lk(ti) != lk(h):
				continue
			var dx2 := lx(ti) - lx(h)
			var dz2 := lz(ti) - lz(h)
			var rr: float = tw[1]
			if float(dx2 * dx2 + dz2 * dz2) <= rr * rr:
				got = tw[3]
				break
		if got >= 0:
			demand[got] = float(demand.get(got, 0.0)) + p
		home_g.append(got)
	var served := 0.0
	for g in demand:
		served += minf(float(demand[g]), float(cap.get(g, 0.0)))
	var fill := 1.0 if tot <= 0.0 else clampf(pop_now / tot, 0.0, 1.0)   # คนอยู่จริงเทียบกับความจุบ้าน
	res["subs"] = served * fill
	res["signal"] = 0.0 if tot <= 0.0 else clampf(served / tot, 0.0, 1.0)
	res["rev"] = served * fill * Defs.TELCO_FEE
	return res


func _sub_dict(a: PackedByteArray) -> Dictionary:
	var r := {}
	for i in CELLS:
		if a[i] > 0:
			r[str(i)] = int(a[i])
	return r


func _fiber_dict() -> Dictionary:
	var r := {}
	for i in CELLS:
		if fiber[i] > 0:
			r[str(i)] = int(fiber[i])
	return r


func _levels_dict() -> Dictionary:
	var r := {}
	for i in CELLS:
		if level[i] > 1 and type[i] != Defs.NONE:
			r[str(i)] = int(level[i])
	return r


func _remap(j: int, n_old: int, layers_in: int) -> int:
	var per := n_old * n_old
	var k := (j / per) if layers_in > 1 else 1
	var l := j % per
	return idx(l % n_old, l / n_old, k)


func from_dict(d: Dictionary) -> bool:
	var arr = d.get("type")
	if typeof(arr) != TYPE_ARRAY:
		return false
	# รองรับเซฟเก่า: แผนที่ 32x32 (พื้นดินอย่างเดียว / 3 ชั้น) จะถูกวางที่มุมของแผนที่ใหม่
	var n_old := N
	var layers_in := LAYERS
	match arr.size():
		CELLS: pass
		1024: n_old = 32; layers_in = 1
		3072: n_old = 32; layers_in = 3
		6912: n_old = 48; layers_in = 3   # เซฟ 3 ชั้น 48x48 (ก่อนมีชั้นใต้น้ำ)
		9216: n_old = 48              # เซฟ 4 ชั้น 48x48
		20736: n_old = 72; layers_in = 4   # เซฟ 4 ชั้น 72x72 (ก่อนมีชั้นอวกาศ)
		25920: n_old = 72                 # เซฟ 5 ชั้น 72x72 (ก่อนขยายเป็น 96x96)
		46080: layers_in = 5              # เซฟ 5 ชั้น 96x96 (ก่อนมีชั้นบรรยากาศ)
		_: return false
	money = float(d.get("money", 5000.0))
	sandbox = bool(d.get("sandbox", false))
	weird_n = int(d.get("weird_n", 0))
	reclaimed_n = int(d.get("reclaimed_n", 0))
	region = str(d.get("region", "coastal"))
	if not Regions.DATA.has(region):
		region = "coastal"
	weather = str(d.get("weather", "clear"))
	if not (weather in ["clear", "rain", "snow", "sandstorm"]):
		weather = "clear"
	weather_t = int(d.get("weather_t", 0))
	wall_breach_cell = int(d.get("wall_breach_cell", -1))
	peak_pop = int(d.get("peak_pop", 0))
	unlocked = []
	var ul = d.get("unlocked")
	if typeof(ul) == TYPE_ARRAY:
		for u in ul:
			unlocked.append(int(u))
	zones_unlocked = []
	var zl = d.get("zones_unlocked")
	if typeof(zl) == TYPE_ARRAY:
		for u in zl:
			zones_unlocked.append(int(u))
	unlock_quiet = true
	fx = {}
	quests_done = []
	var qd = d.get("quests_done")
	if typeof(qd) == TYPE_ARRAY:
		for q in qd:
			quests_done.append(str(q))
		quest_baseline = int(d.get("quest_ver", 1)) < Defs.QUEST_VER
	else:
		quest_baseline = true
	if sandbox:
		money = Defs.SANDBOX_MONEY
	for i in arr.size():
		var t := int(arr[i])
		type[_remap(i, n_old, layers_in)] = t if (t == 0 or t == Defs.FOOTPRINT_PART or Defs.INFO.has(t)) else 0
		_net_dirty = true
	fp_owner = {}
	var fpd = d.get("fp_owner")
	if typeof(fpd) == TYPE_DICTIONARY:
		for fk in fpd:
			var fi := _remap(int(fk), n_old, layers_in)
			var fa := _remap(int(fpd[fk]), n_old, layers_in)
			if type[fi] == Defs.FOOTPRINT_PART:
				fp_owner[fi] = fa
	level.fill(1)
	fiber.fill(0)
	pipe.fill(0)
	sewer.fill(0)
	rail.fill(0)
	var pd = d.get("pipe")
	if typeof(pd) == TYPE_DICTIONARY:
		for k in pd:
			var pi2 := _remap(int(k), n_old, layers_in)
			if pi2 >= 0 and pi2 < CELLS:
				pipe[pi2] = 1
	var sd2 = d.get("sewer")
	if typeof(sd2) == TYPE_DICTIONARY:
		for k in sd2:
			var si2 := _remap(int(k), n_old, layers_in)
			if si2 >= 0 and si2 < CELLS:
				sewer[si2] = 1
	var rd2 = d.get("rail")
	if typeof(rd2) == TYPE_DICTIONARY:
		for k in rd2:
			var ri2 := _remap(int(k), n_old, layers_in)
			if ri2 >= 0 and ri2 < CELLS:
				rail[ri2] = clampi(int(rd2[k]), 1, 2)
	for mi in CELLS:   # เซฟเก่า: ท่อและรางที่เป็น "อาคาร" ย้ายไปเป็นชั้นใต้ผิว
		var tm := type[mi]
		if tm == Defs.PIPE:
			pipe[mi] = 1
			type[mi] = Defs.NONE
		elif tm == Defs.TRACK:
			rail[mi] = 1
			type[mi] = Defs.NONE
		elif tm == Defs.MTRACK:
			rail[mi] = 2
			type[mi] = Defs.NONE
	sub_rev += 1
	var fbd = d.get("fiber")
	if typeof(fbd) == TYPE_DICTIONARY:
		for k in fbd:
			var fi := _remap(int(k), n_old, layers_in)
			if fi >= 0 and fi < CELLS:
				fiber[fi] = clampi(int(fbd[k]), 1, 2)
	fiber_rev += 1
	wires = []
	_wire_adj_dirty = true
	var wl = d.get("wires")
	if typeof(wl) == TYPE_ARRAY and n_old == N:
		for w in wl:
			if typeof(w) == TYPE_ARRAY and w.size() >= 3:
				var wp := PackedInt32Array()
				for c in w[2]:
					wp.append(int(c))
				wires.append([int(w[0]), int(w[1]), wp, (int(w[3]) if w.size() > 3 else 0)])
	var lvd = d.get("levels")
	if typeof(lvd) == TYPE_DICTIONARY:
		for k in lvd:
			var li := _remap(int(k), n_old, layers_in)
			if li >= 0 and li < CELLS and type[li] != Defs.NONE:
				level[li] = clampi(int(lvd[k]), 1, Defs.LV_MAX)
	else:   # เซฟเก่าก่อนมีระบบอัปเกรด: ลิฟต์เดิมเป็นระดับ 2 (ยังใช้ขนรถข้ามชั้นได้เหมือนเดิม)
		for i in CELLS:
			if type[i] == Defs.LIFT:
				level[i] = 2
	migration_note = ""
	if arr.size() == CELLS and int(d.get("version", 1)) < 8:
		_migrate_cabinets()
		var has_ww := false
		for i in CELLS:
			if type[i] == Defs.WASTEWATER:
				has_ww = true
				break
		if has_ww and not d.has("sewer"):
			var snote := "ระบบน้ำเสียใหม่: ต้องต่อท่อน้ำเสียจากโรงบำบัดถึงบ้าน"
			migration_note = (migration_note + "  ·  " + snote) if migration_note != "" else snote
	# ย้ายเซฟเก่า (ก่อนเวอร์ชัน 6): ชั้น 2 เคยเป็นชั้นฟ้า ตอนนี้เป็นพื้นน้ำ -> เอาอาคารที่ชั้นใหม่สร้างไม่ได้ออกพร้อมคืนเงิน
	if arr.size() == CELLS and int(d.get("version", 1)) < Defs.SAVE_VERSION:
		var removed := 0
		var refund := 0.0
		for i in range(2 * NN, 3 * NN):
			var mt := type[i]
			if mt != Defs.NONE and mt != Defs.FOOTPRINT_PART and not Defs.LAYER_ALLOWED[2].has(mt):
				refund += cost_at(mt, 2)
				type[i] = Defs.NONE
				removed += 1
		if removed > 0:
			if not sandbox:
				money += refund
			migration_note = "ชั้นฟ้าเปลี่ยนเป็นพื้นน้ำ: เอาอาคารเดิม %d หลังออกและคืนเงิน $%d" % [removed, int(refund)]
	var tr = d.get("terrain")
	generate(12345)   # ชั้นที่เซฟไม่มี (เช่นชั้นใต้น้ำของเซฟเก่า) ใช้ภูมิประเทศที่สร้างใหม่
	if typeof(tr) == TYPE_ARRAY and tr.size() == arr.size() and n_old == N:
		for i in arr.size():
			terrain[i] = clampi(int(tr[i]), 0, Defs.T_MAX)
	_mark_dome()
	planted.fill(0)
	_trees_dirty = true
	var pl = d.get("planted")
	if typeof(pl) == TYPE_ARRAY and pl.size() == arr.size() and n_old == N:
		for i in arr.size():
			planted[i] = 1 if int(pl[i]) != 0 else 0
	insurance = clampi(int(d.get("insurance", 0)), 0, Defs.INSURANCE.size() - 1)
	ins_wait = maxi(0, int(d.get("ins_wait", 0)))
	var tx = d.get("tax")
	if typeof(tx) == TYPE_ARRAY and tx.size() == 3:
		tax_res = clampi(int(tx[0]), 0, Defs.TAX_MAX); tax_com = clampi(int(tx[1]), 0, Defs.TAX_MAX); tax_ind = clampi(int(tx[2]), 0, Defs.TAX_MAX)
	else:
		tax_res = Defs.TAX_BASE; tax_com = Defs.TAX_BASE; tax_ind = Defs.TAX_BASE
	var bd = d.get("bud")
	if typeof(bd) == TYPE_ARRAY and bd.size() == 3:
		bud_edu = clampi(int(bd[0]), 0, Defs.BUD_MAX); bud_safe = clampi(int(bd[1]), 0, Defs.BUD_MAX); bud_env = clampi(int(bd[2]), 0, Defs.BUD_MAX)
	else:
		bud_edu = 100; bud_safe = 100; bud_env = 100
	debt = maxf(0.0, float(d.get("debt", 0.0)))
	repaid_total = maxf(0.0, float(d.get("repaid", 0.0)))
	claims_total = float(d.get("claims", 0.0))
	ruins = {}
	var rdv = d.get("ruins")
	if typeof(rdv) == TYPE_DICTIONARY and n_old == N:
		for k in rdv:
			var rt := int(rdv[k])
			if Defs.INFO.has(rt) and int(k) >= 0 and int(k) < CELLS and type[int(k)] == Defs.NONE:
				ruins[int(k)] = rt
	fields = {}
	var fdv = d.get("fields")
	if typeof(fdv) == TYPE_DICTIONARY and n_old == N:
		for k in fdv:
			fields[int(k)] = float(fdv[k])
	herd = {}
	var hd = d.get("herd")
	if typeof(hd) == TYPE_DICTIONARY and n_old == N:
		for k in hd:
			herd[int(k)] = float(hd[k])
	for i in CELLS:       # ของที่สร้างไว้แล้วทับภูมิประเทศ -> ปรับเป็นที่ราบ (ยกเว้นเหมืองบนแร่/สะพานบนน้ำ)
		if type[i] != Defs.NONE:
			var t := terrain[i]
			if t == Defs.T_TREES or t == Defs.T_MOUNTAIN or t == Defs.T_SCHOOL or (t == Defs.T_ORE and type[i] != Defs.MINE and type[i] != Defs.ASTEROIDMINE) \
					or (t == Defs.T_OIL and type[i] != Defs.OILRIG) or (t == Defs.T_GAS and type[i] != Defs.GASRIG):
				terrain[i] = Defs.T_GRASS
			elif t == Defs.T_WATER and not Defs.BRIDGE_TYPES.has(type[i]) and not Defs.WATER_BUILD.has(type[i]):
				terrain[i] = Defs.T_GRASS
	for i in CELLS:
		if terrain[i] != Defs.T_TREES:
			planted[i] = 0
		if type[i] == Defs.FARM and not herd.has(i):
			herd[i] = Defs.HERD_START
	for i in herd.keys():
		if type[i] != Defs.FARM:
			herd.erase(i)
	_load_diplo(d)
	return true


# สร้างแผนที่: พื้นดิน = ทะเลสาบ + แม่น้ำ + ภูเขา(มีแร่) + ป่า, ใต้ดิน = เส้นแร่, ชั้นฟ้า = ที่ราบ
func generate(seed_value: int) -> void:
	fires.clear(); floods.clear(); spill_t = 0; ruins.clear()
	if nations.is_empty():
		_init_nations()
	terrain.fill(Defs.T_GRASS)
	planted.fill(0)
	_trees_dirty = true
	var h := FastNoiseLite.new()
	h.seed = seed_value
	h.frequency = 0.07
	var f := FastNoiseLite.new()
	f.seed = seed_value + 101
	f.frequency = 0.11
	var o := FastNoiseLite.new()
	o.seed = seed_value + 202
	o.frequency = 0.22
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var phase := rng.randf() * TAU
	var base_z := rng.randf_range(N * 0.22, N * 0.75)
	var amp := rng.randf_range(3.0, 6.0)
	for z in N:
		for x in N:
			var i := idx(x, z, 1)
			var v := h.get_noise_2d(x, z)
			if v < -0.33:
				terrain[i] = Defs.T_WATER
			elif v > 0.30:
				terrain[i] = Defs.T_ORE if o.get_noise_2d(x, z) > 0.28 else Defs.T_MOUNTAIN
			elif f.get_noise_2d(x, z) > 0.12:
				terrain[i] = Defs.T_TREES
			var rz := base_z + sin(x * 0.28 + phase) * amp
			if absf(z - rz) < 0.9:
				terrain[i] = Defs.T_WATER
			# พื้นที่เริ่มต้นกลางแผนที่ต้องโล่ง
			if (x - N / 2) * (x - N / 2) + (z - N / 2) * (z - N / 2) <= 16:
				terrain[i] = Defs.T_GRASS
			# ใต้ดิน: เส้นแร่
			if o.get_noise_2d(x + 40, z + 40) > 0.32:
				terrain[idx(x, z, 0)] = Defs.T_ORE
	# ทะเล: ผืนน้ำใหญ่ติดขอบแผนที่ ชายฝั่งคดเคี้ยว ต่อเนื่องกับพื้นดินและแม่น้ำ
	var sea := FastNoiseLite.new()
	sea.seed = seed_value + 606
	sea.frequency = 0.09
	var edges := [rng.randi() % 4]
	if rng.randf() < 0.55:
		edges.append((edges[0] + 1) % 4)
	for z in N:
		for x in N:
			for ei in edges.size():
				var d := 0
				match edges[ei]:
					0: d = z
					1: d = N - 1 - x
					2: d = N - 1 - z
					_: d = x
				var depth := (float(N) * 0.2 if ei == 0 else float(N) * 0.1) + sea.get_noise_2d(x, z) * 5.0
				if float(d) < depth:
					var si := idx(x, z, 1)
					terrain[si] = Defs.T_WATER
					planted[si] = 0
	# ปรับภูมิประเทศเฉพาะภูมิภาค (coastal ใช้รูปแบบชายฝั่งเดิม)
	if region != "coastal":
		var cx_mid := float(N) * 0.5
		var cz_mid := float(N) * 0.5
		for z in N:
			for x in N:
				var ri := idx(x, z, 1)
				var dx := float(x) - cx_mid
				var dz := float(z) - cz_mid
				var dist_c := sqrt(dx * dx + dz * dz)
				var vn := h.get_noise_2d(x, z)
				var fn := f.get_noise_2d(x, z)
				var on := o.get_noise_2d(x, z)
				planted[ri] = 0
				match region:
					"island":
						var elev := (1.0 - dist_c / (float(N) * 0.42)) + vn * 0.65
						var sat_d := sqrt((float(x) - cx_mid * 0.55) * (float(x) - cx_mid * 0.55) + (float(z) - cz_mid * 1.45) * (float(z) - cz_mid * 1.45))
						var elev2 := (1.0 - sat_d / (float(N) * 0.22)) + vn * 0.45
						var em := maxf(elev, elev2)
						if em < 0.24:
							terrain[ri] = Defs.T_WATER
						elif em < 0.34:
							terrain[ri] = Defs.T_SAND
						elif em > 0.88:
							terrain[ri] = Defs.T_ORE if on > 0.22 else Defs.T_MOUNTAIN
						elif fn > 0.14:
							terrain[ri] = Defs.T_TREES
						else:
							terrain[ri] = Defs.T_GRASS
						if dist_c <= 4.5:
							terrain[ri] = Defs.T_GRASS
					"highland":
						# ป่าและภูเขา ไม่มีทะเลเลย: มีแม่น้ำคดเคี้ยวและทะเลสาบสำหรับประมงน้ำจืด
						terrain[ri] = Defs.T_GRASS
						if vn > 0.22:
							terrain[ri] = Defs.T_ORE if on > 0.15 else Defs.T_MOUNTAIN
						elif fn > -0.02:
							terrain[ri] = Defs.T_TREES
						var r1 := base_z + sin(x * 0.22 + phase) * 8.0
						var r2 := cx_mid + cos(z * 0.19 + phase * 0.7) * 7.0
						var lake_d := sqrt((float(x) - (cx_mid + 12.0)) * (float(x) - (cx_mid + 12.0)) + (float(z) - (cz_mid - 10.0)) * (float(z) - (cz_mid - 10.0)))
						if absf(float(z) - r1) < 1.35 or absf(float(x) - r2) < 1.05 or lake_d < 5.2:
							terrain[ri] = Defs.T_WATER
						if dist_c <= 4.5:
							terrain[ri] = Defs.T_GRASS
					"desert":
						# ทะเลทรายกว้าง + โอเอซิสกลางแผนที่ + ขอบทะเลเล็กน้อยด้านตะวันออก
						terrain[ri] = Defs.T_SAND
						if vn > 0.36:
							terrain[ri] = Defs.T_ORE if on > 0.2 else Defs.T_MOUNTAIN
						if dist_c < 3.6:
							terrain[ri] = Defs.T_WATER
						elif dist_c < 6.8:
							terrain[ri] = Defs.T_TREES if (fn > 0.12 and dist_c > 4.4) else Defs.T_GRASS
						elif dist_c < 9.5 and fn > 0.25:
							terrain[ri] = Defs.T_GRASS
						var coast_depth := float(N) * 0.11 + sea.get_noise_2d(x, z) * 3.0
						if float(N - 1 - x) < coast_depth:
							terrain[ri] = Defs.T_WATER
					"arctic":
						# ขั้วโลกเหนือติดทะเล: ฝั่งเหนือเป็นทะเลน้ำแข็ง ฝั่งใต้เป็นภูเขาแร่และที่ราบหนาว
						var ice_sea := float(N) * 0.28 + sea.get_noise_2d(x, z) * 5.5
						if float(z) < ice_sea:
							terrain[ri] = Defs.T_WATER
						elif vn > 0.24:
							terrain[ri] = Defs.T_ORE if on > 0.12 else Defs.T_MOUNTAIN
						elif fn > 0.22:
							terrain[ri] = Defs.T_TREES
						else:
							terrain[ri] = Defs.T_GRASS
						if dist_c <= 4.5:
							terrain[ri] = Defs.T_GRASS
	# ใต้น้ำ: แร่ น้ำมัน ก๊าซธรรมชาติ และฝูงปลา
	var oil := FastNoiseLite.new()
	oil.seed = seed_value + 303
	oil.frequency = 0.09
	var gas := FastNoiseLite.new()
	gas.seed = seed_value + 404
	gas.frequency = 0.1
	var fish := FastNoiseLite.new()
	fish.seed = seed_value + 505
	fish.frequency = 0.08
	for z in N:
		for x in N:
			var i := idx(x, z, 3)
			if oil.get_noise_2d(x, z) > 0.34:
				terrain[i] = Defs.T_OIL
			elif gas.get_noise_2d(x + 70, z + 70) > 0.36:
				terrain[i] = Defs.T_GAS
			elif o.get_noise_2d(x + 90, z + 20) > 0.34:
				terrain[i] = Defs.T_ORE
			elif fish.get_noise_2d(x, z) > 0.12 and rng.randf() < 0.8:
				terrain[i] = Defs.T_SCHOOL
	# อวกาศ: ก้อนแร่ดาวเคราะห์น้อยกระจายเป็นกลุ่ม (สร้างเหมืองได้เฉพาะบนก้อนแร่)
	var ast := FastNoiseLite.new()
	ast.seed = seed_value + 707
	ast.frequency = 0.16
	# ดวงจันทร์: เทือกเขาริมขอบดวงจันทร์ สุ่มทุกครั้ง ไม่เป็นแถบ: เสียงรบกวนบิดพิกัด + กลุ่มภูเขาสุ่มตำแหน่ง/ขนาด
	var m1 := FastNoiseLite.new()
	m1.seed = seed_value + 909
	m1.frequency = 0.07
	m1.fractal_octaves = 3
	var m2 := FastNoiseLite.new()
	m2.seed = seed_value + 313
	m2.frequency = 0.05
	var mr := RandomNumberGenerator.new()
	mr.seed = seed_value + 4242
	var blobs := []
	for bi in 26:
		var bx := mr.randf_range(0.0, float(N - 1))
		var bz := mr.randf_range(0.0, float(N - 1))
		var be := minf(minf(bx, bz), minf(float(N - 1) - bx, float(N - 1) - bz))
		if be > mr.randf_range(10.0, 26.0):
			continue     # กลุ่มภูเขาเกิดได้เฉพาะแถบริมขอบ ระยะลึกเข้ามาแต่ละก้อนไม่เท่ากัน
		blobs.append(Vector3(bx, bz, mr.randf_range(2.0, 6.5)))
	var r0: int = Defs.DOME_R + 2
	for z in N:
		for x in N:
			var dd := _dome_d2(x, z)
			var edge := float(mini(mini(x, z), mini(N - 1 - x, N - 1 - z)))
			var wx := float(x) + m2.get_noise_2d(x + 40, z) * 9.0
			var wz := float(z) + m2.get_noise_2d(x, z + 80) * 9.0
			var n1 := m1.get_noise_2d(wx, wz)
			var reach := 5.0 + (m2.get_noise_2d(x * 0.6, z * 0.6) + 1.0) * 9.0   # ความลึกของเทือกเขา 5-23 ช่อง เปลี่ยนไปตามตำแหน่ง
			var prob := clampf(1.0 - edge / reach, 0.0, 1.0)
			var is_m := n1 > lerpf(0.55, -0.35, prob) and prob > 0.0
			if not is_m:
				for bl in blobs:
					var bdx: float = float(x) - bl.x
					var bdz: float = float(z) - bl.y
					if bdx * bdx + bdz * bdz < bl.z * bl.z * (0.65 + (n1 + 1.0) * 0.3):
						is_m = true
						break
			if is_m and dd > (Defs.DOME_R + 4) * (Defs.DOME_R + 4):
				terrain[idx(x, z, 4)] = Defs.T_MOUNTAIN
			elif dd > r0 * r0 and ast.get_noise_2d(x, z) > 0.36:
				terrain[idx(x, z, 4)] = Defs.T_ORE      # แร่หายากอยู่นอกโดมเท่านั้น
	_mark_dome()
	# ชายหาด: ที่ว่างติดน้ำ (ระยะ 1 ช่อง) เป็นทราย และบางช่องลึกเข้ามา 2 ช่อง
	var sr := RandomNumberGenerator.new()
	sr.seed = seed_value + 55
	var sand_cells := []
	for z in N:
		for x in N:
			if terrain[idx(x, z, 1)] != Defs.T_GRASS:
				continue
			var d1 := false
			var d2 := false
			for dz in range(-2, 3):
				for dx in range(-2, 3):
					if inb(x + dx, z + dz) and terrain[idx(x + dx, z + dz, 1)] == Defs.T_WATER:
						if maxi(absi(dx), absi(dz)) <= 1:
							d1 = true
						else:
							d2 = true
			if d1 or (d2 and sr.randf() < 0.4):
				sand_cells.append(idx(x, z, 1))
	for si in sand_cells:
		terrain[si] = Defs.T_SAND
	terrain_dirty = true
	terrain_dirty_mask = 63


# เขตโดมบนดวงจันทร์ (วงกลมรัศมี DOME_R กลางแมพ): ใช้กับแมพใหม่และเซฟเก่าที่ยังไม่มีเขตโดม (ไม่ทับแหล่งแร่)
func _dome_d2(x: int, z: int) -> int:
	var dx := x - Defs.DOME_C
	var dz := z - Defs.DOME_C
	return dx * dx + dz * dz


func _is_dome_rim(i: int) -> bool:
	if lk(i) != 4:
		return false
	var x := lx(i)
	var z := lz(i)
	var has_in := terrain[i] == Defs.T_DOME
	var has_out := terrain[i] != Defs.T_DOME
	for dv in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var nx: int = x + dv.x
		var nz: int = z + dv.y
		if inb(nx, nz):
			if terrain[idx(nx, nz, 4)] == Defs.T_DOME:
				has_in = true
			else:
				has_out = true
	return has_in and has_out


func _has_car_gate() -> bool:
	for i in occ:
		if lk(i) == 4 and type[i] == Defs.CAR_GATE:
			return true
	return false


func _mark_dome() -> void:
	for ti in range(3 * NN, 4 * NN):
		if terrain[ti] == Defs.T_LAND:
			terrain[ti] = Defs.T_GRASS      # เซฟเก่า: ใต้น้ำเป็นแมพแยกเต็มผืนแล้ว
	for ti in range(0, NN):
		if terrain[ti] == Defs.T_LAND:
			terrain[ti] = Defs.T_GRASS
	for z in N:
		for x in N:
			var i := idx(x, z, 4)
			if _dome_d2(x, z) < Defs.DOME_R * Defs.DOME_R:
				if terrain[i] == Defs.T_GRASS:
					terrain[i] = Defs.T_DOME
			elif terrain[i] == Defs.T_DOME:
				terrain[i] = Defs.T_GRASS      # เซฟรุ่นโดมครึ่งแมพ: นอกวงกลับเป็นพื้นผิวเปิดโล่ง
	terrain_dirty = true
	terrain_dirty_mask |= 16


func idx(x: int, z: int, k: int) -> int:
	return k * NN + z * N + x


# ช่องข้างเคียงสำหรับระบบเชื่อมต่อ: ชั้นใต้ดินกับใต้น้ำอยู่ระดับเดียวกัน ต่อกันได้ตรงชายฝั่ง
# (ช่องไหนเป็นโซนใต้น้ำ ถ้าพื้นดินเหนือมันเป็นผืนน้ำ)
func cidx(x: int, z: int, k: int) -> int:
	if k == 0 or k == 3:
		return idx(x, z, 3 if terrain[idx(x, z, 1)] == Defs.T_WATER else 0)
	return idx(x, z, k)


func lx(i: int) -> int:
	return i % N


func lz(i: int) -> int:
	return (i % NN) / N


func lk(i: int) -> int:
	return i / NN


func cost_at(t: int, k: int) -> float:
	return float(Defs.INFO[t]["cost"]) * float(Defs.LAYER_COST[k])


func is_home(t: int) -> bool:
	return Defs.INFO.has(t) and Defs.INFO[t].has("pop")


func is_shopish(t: int) -> bool:
	return t == Defs.SHOP or (Defs.INFO.has(t) and Defs.INFO[t].has("shop_w"))


func is_hub(t: int) -> bool:
	return Defs.INFO.has(t) and Defs.INFO[t].has("export_cap")


# บริการสาธารณะ (เพิ่มความพึงพอใจ) และสำนักงาน/โรงงานเบา (ได้รายได้) จากแคตตาล็อก: ต้องมีไฟ น้ำ ที่ทิ้งขยะเหมือนอาคารอื่น
func is_extra(t: int) -> bool:
	return Defs.INFO.has(t) and (Defs.INFO[t].has("sat") or Defs.INFO[t].has("rev"))


func is_tourist(t: int) -> bool:
	return Defs.INFO.has(t) and Defs.INFO[t].has("tourism")


func is_consumer(t: int) -> bool:
	return is_home(t) or is_shopish(t) or is_producer(t) or is_hub(t) or is_tourist(t) or is_extra(t) or t == Defs.FACTORY


func is_producer(t: int) -> bool:
	return t == Defs.LUMBER or t == Defs.FISHERY or t == Defs.MINE or t == Defs.ASTEROIDMINE or t == Defs.FARM or t == Defs.SEAFARM \
		or t == Defs.OILRIG or t == Defs.GASRIG or t == Defs.DEEPFISH


func _is_road(t: int) -> bool:
	return Defs.is_road(t) or t == Defs.LIFT


# ถนนที่อาคารข้างทางใช้เป็นทางเข้าได้ (ทางด่วนไม่มีทางเข้าออกตรงจากอาคาร)
func _is_access(t: int) -> bool:
	if t == Defs.LIFT:
		return true
	return Defs.is_road(t) and bool(Defs.ROAD_CLASSES[t]["access"])


# ฮีปน้อยสำหรับหาเส้นทางถูกสุด (cost, index)
var _hc := PackedInt32Array()
var _hi := PackedInt32Array()


func _hpush(c: int, v: int) -> void:
	_hc.append(c)
	_hi.append(v)
	var k := _hc.size() - 1
	while k > 0:
		var p := (k - 1) >> 1
		if _hc[p] <= _hc[k]:
			break
		var tc := _hc[p]; _hc[p] = _hc[k]; _hc[k] = tc
		var tv := _hi[p]; _hi[p] = _hi[k]; _hi[k] = tv
		k = p


func _hpop() -> Vector2i:
	var top := Vector2i(_hc[0], _hi[0])
	var last := _hc.size() - 1
	_hc[0] = _hc[last]; _hi[0] = _hi[last]
	_hc.remove_at(last); _hi.remove_at(last)
	var k := 0
	var n := _hc.size()
	while true:
		var l := k * 2 + 1
		var r := l + 1
		var m := k
		if l < n and _hc[l] < _hc[m]: m = l
		if r < n and _hc[r] < _hc[m]: m = r
		if m == k:
			break
		var tc := _hc[m]; _hc[m] = _hc[k]; _hc[k] = tc
		var tv := _hi[m]; _hi[m] = _hi[k]; _hi[k] = tv
		k = m
	return top


func _road_w(t: int) -> int:
	return int(Defs.ROAD_CLASSES[t]["w"]) if Defs.ROAD_CLASSES.has(t) else 10


func _is_metro(t: int) -> bool:
	return t == Defs.TRACK or t == Defs.STATION or t == Defs.MTRACK or t == Defs.MSTATION or t == Defs.LIFT


func inb(x: int, z: int) -> bool:
	return x >= 0 and z >= 0 and x < N and z < N


# ช่องนี้มีผืนน้ำอยู่ติด (รวมแนวทแยง 8 ทิศ)
func _water_adjacent(i: int) -> bool:
	var x := lx(i)
	var z := lz(i)
	var k := lk(i)
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			if (dx != 0 or dz != 0) and inb(x + dx, z + dz) and terrain[idx(x + dx, z + dz, k)] == Defs.T_WATER:
				return true
	return false


func _count_terrain(i: int, tr: int, r: int) -> int:
	var x := lx(i)
	var z := lz(i)
	var k := lk(i)
	var c := 0
	for dz in range(-r, r + 1):
		for dx in range(-r, r + 1):
			if dx * dx + dz * dz > r * r or not inb(x + dx, z + dz):
				continue
			if terrain[idx(x + dx, z + dz, k)] == tr:
				c += 1
	return c


func cost_cell(t: int, i: int) -> float:
	var c := cost_at(t, lk(i))
	if terrain[i] == Defs.T_WATER and Defs.BRIDGE_TYPES.has(t):
		c *= Defs.BRIDGE_MULT
	return c


# ตรวจว่าวางสิ่งก่อสร้างชนิด t ลงช่อง i ได้ไหม คืน "" = ได้ ไม่งั้นคืนข้อความ
func cell_error(t: int, i: int) -> String:
	if t == Defs.FIBER:
		return fiber_error(i)
	if Defs.is_sub(t):
		return sub_error(t, i)
	if type[i] != Defs.NONE:
		return "ช่องนี้ไม่ว่าง"
	var fp: Vector2i = Defs.footprint(t)
	if fp.x > 1 or fp.y > 1:
		var fx0 := lx(i)
		var fz0 := lz(i)
		var fk0 := lk(i)
		for fdz in fp.y:
			for fdx in fp.x:
				if fdx == 0 and fdz == 0:
					continue
				if not inb(fx0 + fdx, fz0 + fdz):
					return "พื้นที่ไม่พอสำหรับอาคารขนาด %dx%d" % [fp.x, fp.y]
				var fi := idx(fx0 + fdx, fz0 + fdz, fk0)
				if type[fi] != Defs.NONE:
					return "พื้นที่ไม่ว่าง (ต้องการ %dx%d ช่อง)" % [fp.x, fp.y]
				var ftr := terrain[fi]
				if ftr == Defs.T_MOUNTAIN or ftr == Defs.T_LAND or (ftr == Defs.T_WATER and t != Defs.PORT and t != Defs.BEACHRESORT):
					return "พื้นดินไม่เหมาะสำหรับอาคารขนาด %dx%d" % [fp.x, fp.y]
	if fiber[i] > 0 and t != Defs.POLE:
		return "มีโมดูลสื่อสารอยู่ในช่องนี้ (วางทับได้เฉพาะตู้ไฟ ใช้ปุ่มรื้อเพื่อเอาสายออกก่อน)"
	if not Defs.is_road(t) and t != Defs.POLE and (_is_pipe_junction(pipe, i) or _is_pipe_junction(sewer, i)):
		return "ห้ามสร้างทับฝาท่อ/จุดแยกท่อ (สร้างทับได้เฉพาะแนวท่อตรง)"
	if not Defs.LAYER_ALLOWED[lk(i)].has(t):
		return "ชั้นนี้สร้าง%sไม่ได้ (%s)" % [Defs.INFO[t]["name"], Defs.LAYER_BLURB[lk(i)]]
	if not is_zone_unlocked(lk(i)):
		return "โซน%s ยังล็อกอยู่: ต้อง%s" % [Defs.ZONE_NAMES[lk(i)], zone_unlock_text(lk(i))]
	if region == "apocalypse" and lk(i) != 4 and not sandbox:
		var is_beachhead := (t == Defs.SHUTTLEPORT or t == Defs.MILITARY_CAMP or t == Defs.COMMAND_HQ or t == Defs.WATCHTOWER or t == Defs.CITY_WALL or Defs.is_road(t) or t == Defs.POLE or t == Defs.LIFT)
		if not is_beachhead and not in_safe_zone(i):
			return "นอกเขตปลอดภัย: สร้างค่ายทหาร/ท่ายานรับส่งใกล้ๆ ก่อนเพื่อขยายอาณาเขต"
	if not is_unlocked(t):
		return "ยังไม่ปลดล็อก: ต้อง%s" % Defs.unlock_text(t)
	var need := int(Defs.INFO[t].get("skill", 0))
	if need > 0 and not sandbox and int(stats.get("skill", 0.0)) < need:
		return "ต้องมีทักษะประชากร %d ก่อน (ตอนนี้ %d) สร้างโรงเรียนและมหาวิทยาลัยเพิ่ม" % [need, int(stats.get("skill", 0.0))]

	var tr := terrain[i]
	if tr == Defs.T_LAND:
		return "ช่องนี้ไม่ใช่โซนของชั้นนี้ (ใต้ดินอยู่ใต้แผ่นดิน ใต้น้ำอยู่ใต้ผืนน้ำ)"
	if tr == Defs.T_WATER and not Defs.BRIDGE_TYPES.has(t) and not Defs.WATER_BUILD.has(t):
		return "สร้างบนน้ำไม่ได้ (ถนน ท่อ ตู้ไฟ ราง เป็นสะพานได้ / ท่าเรือ โซลาร์ กังหันลม ท่าประมง ลิฟต์ลอยบนน้ำได้)"
	if t == Defs.PORT and (lk(i) != 1 or tr != Defs.T_WATER):
		return "ท่าเรือต้องสร้างบนน้ำ (ชั้นพื้นดิน)"
	if t == Defs.PORT and _count_terrain(i, Defs.T_WATER, 1) >= 9:
		return "ท่าเรือต้องอยู่ติดชายฝั่ง (มีแผ่นดินข้างๆ)"
	if t == Defs.WIND and lk(i) == 1 and tr != Defs.T_WATER:
		return "กังหันลมบนชั้นพื้นดินสร้างได้เฉพาะนอกชายฝั่ง (บนน้ำ)"
	if tr == Defs.T_MOUNTAIN:
		return "ภูเขา: ใช้ปุ่มรื้อเพื่อปรับพื้นที่ ($%d)" % Defs.MOUNTAIN_CLEAR_COST
	if t == Defs.LIFT and lk(i) == 4:
		return "ดวงจันทร์ไม่มีลิฟต์ ใช้ท่ายานรับส่งแทน"
	if lk(i) == 4 and t != Defs.LIFT:
		if t == Defs.CAR_GATE:
			if not _is_dome_rim(i):
				return "ประตูรถโดมต้องสร้างที่ขอบโดม (ช่องที่ติดทั้งในโดมและนอกโดม)"
		else:
			if Defs.is_road(t) and _is_dome_rim(i):
				return "ขอบโดมต้องสร้าง 'ประตูรถโดม' ก่อนถึงจะต่อถนนออกนอกโดมได้"
			if tr != Defs.T_DOME and not _has_car_gate():
				return "ต้องสร้าง 'ประตูรถโดม' ที่ขอบโดมก่อนถึงจะออกไปนอกโดมได้"
			if not Defs.is_road(t):
				if Defs.DOME_ONLY.has(t) and tr != Defs.T_DOME:
					return "%s ต้องสร้างในเขตโดม (วงกลมกลางแมพที่มีโดมครอบ) พื้นที่เปิดโล่งไม่มีอากาศ" % Defs.INFO[t]["name"]
				if Defs.OPEN_ONLY.has(t) and tr == Defs.T_DOME:
					return "%s ต้องสร้างนอกโดม (พื้นที่เปิดโล่ง)" % Defs.INFO[t]["name"]
	if tr == Defs.T_ORE and t != Defs.MINE and t != Defs.ASTEROIDMINE:
		return "แหล่งแร่: สร้างได้เฉพาะเหมืองแร่ (บนดวงจันทร์: เหมืองแร่หายาก)"
	if tr == Defs.T_OIL and t != Defs.OILRIG:
		return "แหล่งน้ำมัน: สร้างได้เฉพาะแท่นขุดน้ำมัน"
	if tr == Defs.T_GAS and t != Defs.GASRIG:
		return "แหล่งก๊าซ: สร้างได้เฉพาะแท่นขุดก๊าซ"
	if t == Defs.OILRIG and tr != Defs.T_OIL:
		return "แท่นน้ำมันต้องสร้างบนแหล่งน้ำมัน"
	if t == Defs.GASRIG and tr != Defs.T_GAS:
		return "แท่นก๊าซต้องสร้างบนแหล่งก๊าซธรรมชาติ"
	if t == Defs.DEEPFISH and _count_terrain(i, Defs.T_SCHOOL, Defs.DEEP_R) < Defs.DEEP_MIN:
		return "ประมงทะเลต้องอยู่ใกล้ฝูงปลา (ในรัศมี %d ช่อง มีฝูงปลา %d+ ช่อง)" % [Defs.DEEP_R, Defs.DEEP_MIN]
	if t == Defs.MINE and tr != Defs.T_ORE:
		return "เหมืองแร่ต้องสร้างบนแหล่งแร่"
	if Defs.ZONE_RULES.has(t):
		var zr: Array = Defs.ZONE_RULES[t]
		if _count_terrain(i, zr[0], zr[1]) < zr[2]:
			return zr[3]
	if (t == Defs.WATER or t == Defs.WASTEWATER) and lk(i) == 1 and not _water_adjacent(i):
		return "%sต้องวางติดผืนน้ำ (ข้างๆ เป็นแม่น้ำ ทะเลสาบ หรือทะเล)" % Defs.INFO[t]["name"]
	if t == Defs.HYDRO and tr != Defs.T_WATER:
		return "เขื่อนไฟฟ้าต้องสร้างบนผืนน้ำ (แม่น้ำ ทะเลสาบ ทะเล)"
	if t == Defs.ASTEROIDMINE and tr != Defs.T_ORE:
		return "เหมืองแร่หายากต้องสร้างบนแหล่งแร่หายากนอกโดม"
	if t == Defs.LUMBER and _count_terrain(i, Defs.T_TREES, Defs.LUMBER_R) < Defs.LUMBER_MIN:
		return "โรงไม้ต้องอยู่ใกล้ป่า (ในรัศมี %d ช่อง มีต้นไม้ %d+ ช่อง)" % [Defs.LUMBER_R, Defs.LUMBER_MIN]
	if t == Defs.FISHERY and _count_terrain(i, Defs.T_WATER, Defs.FISH_R) < Defs.FISH_MIN:
		return "ท่าประมงต้องอยู่ริมแม่น้ำ/ทะเล"
	if t == Defs.FARM and _count_terrain(i, Defs.T_GRASS, Defs.FARM_R) < Defs.FARM_MIN_GRASS:
		return "ฟาร์มต้องมีทุ่งหญ้าโล่งรอบตัว (รัศมี %d ช่อง ต้องมี %d+ ช่อง)" % [Defs.FARM_R, Defs.FARM_MIN_GRASS]
	return ""


# คืนค่า "" เมื่อสำเร็จ ไม่งั้นคืนข้อความผิดพลาด (ลิฟต์สร้างทะลุทุกชั้นที่ว่างในช่องเดียวกัน)
func place(t: int, x: int, z: int, k: int) -> String:
	last_placed = []
	fiber_rev += 1   # ให้ภาพเสา Fiber ซิงก์ใหม่ (เสาไฟ/อาคารข้างเคียงเปลี่ยน)
	if not inb(x, z):
		return ""
	if t == Defs.FIBER:
		return place_fiber(idx(x, z, k))
	if Defs.is_sub(t):
		return place_sub(t, idx(x, z, k))
	var err := cell_error(t, idx(x, z, k))
	if err != "":
		return err
	var cells := []
	var total := 0.0
	for kk in LAYERS:
		if kk != k and t != Defs.LIFT:
			continue
		var i := idx(x, z, kk)
		if cell_error(t, i) == "":
			cells.append(i)
			total += cost_cell(t, i)
	if money < total:
		return "เงินไม่พอ"
	money -= total
	for i in cells:
		type[i] = t
		level[i] = 1
		_net_dirty = true
		ruins.erase(i)
		if i == wall_breach_cell and (t == Defs.CITY_WALL or t == Defs.CAR_GATE):
			wall_breach_cell = -1
			money += 400.0
			hazard_events.append("✅ ปิดช่องโหว่กำแพงเมืองสำเร็จ! +$400")
		var fp_sz: Vector2i = Defs.footprint(t)
		if fp_sz.x > 1 or fp_sz.y > 1:
			var ax := lx(i)
			var az := lz(i)
			var ak := lk(i)
			for fdz in fp_sz.y:
				for fdx in fp_sz.x:
					if fdx == 0 and fdz == 0:
						continue
					var pi := idx(ax + fdx, az + fdz, ak)
					type[pi] = Defs.FOOTPRINT_PART
					fp_owner[pi] = i
					ruins.erase(pi)
					if terrain[pi] == Defs.T_TREES:
						terrain[pi] = Defs.T_GRASS
						planted[pi] = 0
						_trees_dirty = true
						_td(pi)
					elif terrain[pi] == Defs.T_SCHOOL:
						terrain[pi] = Defs.T_GRASS
						_td(pi)
		if t == Defs.FARM:
			herd[i] = Defs.HERD_START
		if (t == Defs.OILRIG or t == Defs.GASRIG) and not fields.has(i):
			fields[i] = Defs.OIL_RESERVE if t == Defs.OILRIG else Defs.GAS_RESERVE
		if terrain[i] == Defs.T_SCHOOL:      # สร้างทับฝูงปลา = ฝูงปลาย้ายออก
			terrain[i] = Defs.T_GRASS
			_td(i)
		if terrain[i] == Defs.T_TREES:       # สร้างทับป่า = โค่นต้นไม้ช่องนั้น
			terrain[i] = Defs.T_GRASS
			planted[i] = 0
			_trees_dirty = true
			_td(i)
		elif terrain[i] == Defs.T_ORE or terrain[i] == Defs.T_OIL or terrain[i] == Defs.T_GAS:
			_td(i)             # เหมือง/แท่นขุดบังแหล่งทรัพยากร
	last_placed = cells
	return ""


func plant_error(x: int, z: int, k: int) -> String:
	if not inb(x, z):
		return "นอกแผนที่"
	if k == 0 or k == 3:
		return "ใต้ดิน/ใต้น้ำปลูกต้นไม้ไม่ได้ (ไม่มีแดด)"
	var i := idx(x, z, k)
	if type[i] != Defs.NONE:
		return "ช่องนี้มีสิ่งก่อสร้าง"
	if terrain[i] == Defs.T_TREES:
		return "มีต้นไม้อยู่แล้ว"
	if terrain[i] != Defs.T_GRASS:
		return "ปลูกได้เฉพาะที่ว่างโล่ง"
	return ""


func plant_tree(x: int, z: int, k: int) -> String:
	var err := plant_error(x, z, k)
	if err != "":
		return err
	if money < Defs.PLANT_COST:
		return "เงินไม่พอ"
	money -= Defs.PLANT_COST
	var i := idx(x, z, k)
	terrain[i] = Defs.T_TREES
	planted[i] = 1
	_trees_dirty = true
	_td(i)
	return ""


func can_bulldoze(x: int, z: int, k: int) -> bool:
	if not inb(x, z):
		return false
	var i := idx(x, z, k)
	return type[i] != Defs.NONE or ruins.has(i) or terrain[i] == Defs.T_TREES or terrain[i] == Defs.T_MOUNTAIN or _wire_at(i) >= 0


# ใช้รื้อช่องที่ไม่มีอาคาร: โค่นป่า (+$5) / ปรับพื้นที่ภูเขา (-$100)
func clear_terrain(x: int, z: int, k: int) -> String:
	var i := idx(x, z, k)
	match terrain[i]:
		Defs.T_TREES:
			terrain[i] = Defs.T_GRASS
			planted[i] = 0
			_trees_dirty = true
			money += 5
		Defs.T_MOUNTAIN:
			if money < Defs.MOUNTAIN_CLEAR_COST:
				return "เงินไม่พอ"
			money -= Defs.MOUNTAIN_CLEAR_COST
			terrain[i] = Defs.T_GRASS
			_trees_dirty = true
		Defs.T_ORE:
			return "แหล่งแร่รื้อไม่ได้ (สร้างเหมืองทับได้)"
		Defs.T_WATER:
			return "รื้อแม่น้ำไม่ได้"
		_:
			return "ที่ว่าง"
	_td(i)
	return ""


func bulldoze(x: int, z: int, k: int) -> bool:
	last_removed = []
	fiber_rev += 1
	if not inb(x, z):
		return false
	var i0 := anchor_of(idx(x, z, k))
	x = lx(i0); z = lz(i0); k = lk(i0)
	var t0 := type[i0]
	if t0 == Defs.NONE:
		if pipe[i0] == 1 or sewer[i0] == 1 or rail[i0] != 0:   # ช่องว่างที่มีท่อ ท่อน้ำเสีย หรือรางใต้ผิว
			return bulldoze_sub(x, z, k, 1 if pipe[i0] == 1 else (3 if sewer[i0] == 1 else 2))
		if _wire_at(i0) >= 0:   # ช่องว่างที่มีสายใต้ดินพาดผ่าน: รื้อสายทุกเส้นที่ผ่านช่องนี้ คืนเงิน 50%
			remove_wires_through(i0)
			return true
		return false
	for kk in LAYERS:
		if kk != k and t0 != Defs.LIFT:
			continue
		var i := idx(x, z, kk)
		if type[i] != t0:
			continue
		money += cost_cell(t0, i) * 0.5 * (1.0 + (0.0 if lv(i) < 2 else 0.7) + (0.0 if lv(i) < 3 else 1.3))
		level[i] = 1
		type[i] = Defs.NONE
		var part_keys := []
		for pk in fp_owner:
			if int(fp_owner[pk]) == i:
				part_keys.append(int(pk))
		for pi in part_keys:
			type[pi] = Defs.NONE
			fp_owner.erase(pi)
			last_removed.append(pi)
		if t0 == Defs.POLE:   # รื้อตู้: โมดูลสื่อสารหายไปด้วย สายที่ต่อตู้นี้ถูกเก็บกวาดตอนคำนวณโครงข่าย
			fiber[i] = 0
			_wire_adj_dirty = true
			sub_rev += 1
		_net_dirty = true
		road_ok[i] = 0; power_ok[i] = 0; water_ok[i] = 0; waste_ok[i] = 0
		active[i] = 0; traffic[i] = 0; by_metro[i] = 0; sewage_ok[i] = 0
		herd.erase(i)
		last_removed.append(i)
		if terrain[i] == Defs.T_ORE or terrain[i] == Defs.T_OIL or terrain[i] == Defs.T_GAS:
			_td(i)
	return true


# ---- ชั้นใต้ผิว: ท่อน้ำ รางรถไฟ รางแม่เหล็ก (วางใต้อาคารและถนนได้) ----
func sub_has(t: int, i: int) -> bool:
	if t == Defs.PIPE:
		return pipe[i] == 1
	if t == Defs.SEWER:
		return sewer[i] == 1
	if t == Defs.TRACK:
		return rail[i] == 1
	return rail[i] == 2


func sub_error(t: int, i: int) -> String:
	var k := lk(i)
	if not Defs.LAYER_ALLOWED[k].has(t):
		return "ชั้นนี้สร้าง%sไม่ได้ (%s)" % [Defs.INFO[t]["name"], Defs.LAYER_BLURB[k]]
	if not is_zone_unlocked(k):
		return "โซน%s ยังล็อกอยู่: ต้อง%s" % [Defs.ZONE_NAMES[k], Defs.zone_text(k)]
	if not is_unlocked(t):
		return "ยังไม่ปลดล็อก: ต้อง%s" % Defs.unlock_text(t)
	if t == Defs.PIPE and pipe[i] == 1:
		return "ช่องนี้มีท่อน้ำแล้ว"
	if t == Defs.SEWER and sewer[i] == 1:
		return "ช่องนี้มีท่อน้ำเสียแล้ว"
	if not (t == Defs.PIPE or t == Defs.SEWER) and rail[i] != 0:
		return "ช่องนี้มีรางแล้ว"
	# รางรถไฟใต้ดินใช้ช่องร่วมกับท่อน้ำและสายใต้ดินไม่ได้ (ท่อน้ำกับสายทับกันได้ แต่รางต้องมีช่องของตัวเอง)
	if (t == Defs.PIPE or t == Defs.SEWER) and rail[i] != 0:
		return "ช่องนี้มีรางใต้ดินแล้ว ท่อทับรางไม่ได้"
	if not (t == Defs.PIPE or t == Defs.SEWER) and (pipe[i] == 1 or sewer[i] == 1):
		return "ช่องนี้มีท่อแล้ว รางทับท่อไม่ได้"
	if not (t == Defs.PIPE or t == Defs.SEWER) and _wire_at(i) >= 0:
		return "ช่องนี้มีสายใต้ดินพาดผ่าน รางทับสายไม่ได้"
	var tr := terrain[i]
	if tr == Defs.T_LAND:
		return "ช่องนี้ไม่ใช่โซนของชั้นนี้"
	if tr == Defs.T_MOUNTAIN or tr == Defs.T_ORE or tr == Defs.T_OIL or tr == Defs.T_GAS:
		return "วางท่อ/รางบนภูเขาหรือแหล่งแร่ไม่ได้"
	if not sandbox and money < cost_cell(t, i):
		return "เงินไม่พอ ($%d)" % int(ceil(cost_cell(t, i)))
	return ""


func place_sub(t: int, i: int) -> String:
	var err := sub_error(t, i)
	if err != "":
		return err
	if not sandbox:
		money -= cost_cell(t, i)
	if t == Defs.PIPE:
		pipe[i] = 1
	elif t == Defs.SEWER:
		sewer[i] = 1
	else:
		rail[i] = 1 if t == Defs.TRACK else 2
	_net_dirty = true
	sub_rev += 1
	return ""


# รื้อท่อ (what=1) หรือราง (what=2) ที่ช่องนั้น คืนเงิน 50%
func bulldoze_sub(x: int, z: int, k: int, what: int) -> bool:
	if not inb(x, z):
		return false
	var i := idx(x, z, k)
	if what == 1 and pipe[i] == 1:
		money += cost_cell(Defs.PIPE, i) * 0.5
		pipe[i] = 0
	elif what == 3 and sewer[i] == 1:
		money += cost_cell(Defs.SEWER, i) * 0.5
		sewer[i] = 0
	elif what == 2 and rail[i] != 0:
		money += cost_cell(Defs.TRACK if rail[i] == 1 else Defs.MTRACK, i) * 0.5
		rail[i] = 0
	else:
		return false
	_net_dirty = true
	sub_rev += 1
	return true


func _rail_is(j: int, tt: int) -> bool:
	return type[j] == tt or (tt == Defs.TRACK and rail[j] == 1) or (tt == Defs.MTRACK and rail[j] == 2)


func _cond_at(j: int, conductor: int) -> bool:
	return type[j] == conductor or (conductor == Defs.PIPE and pipe[j] == 1) or (conductor == Defs.SEWER and sewer[j] == 1)


# ---- เครือข่ายสื่อสาร: โมดูลสื่อสารบนตู้ + สายสื่อสารใต้ดิน ----
func fiber_error(i: int) -> String:
	var k := lk(i)
	if not Defs.LAYER_ALLOWED[k].has(Defs.FIBER):
		return "ชั้นนี้ติดโมดูลสื่อสารไม่ได้"
	if not is_zone_unlocked(k):
		return "โซน%s ยังล็อกอยู่: ต้อง%s" % [Defs.ZONE_NAMES[k], Defs.zone_text(k)]
	if not is_unlocked(Defs.FIBER):
		return "ยังไม่ปลดล็อก: ต้อง%s" % Defs.unlock_text(Defs.FIBER)
	if type[i] != Defs.POLE:
		return "ติดโมดูลสื่อสารได้เฉพาะบนตู้ไฟ/สื่อสาร (วางตู้ก่อน)"
	if fiber[i] > 0:
		return "ตู้นี้มีโมดูลสื่อสารแล้ว"
	if not sandbox and money < cost_cell(Defs.FIBER, i):
		return "เงินไม่พอ ($%d)" % int(ceil(cost_cell(Defs.FIBER, i)))
	return ""


# ติดโมดูลสื่อสารบนตู้: ตู้เดียวส่งทั้งไฟและสื่อสารไปตามสายใต้ดินเส้นเดียวกัน
func place_fiber(i: int) -> String:
	var err := fiber_error(i)
	if err != "":
		return err
	if not sandbox:
		money -= cost_cell(Defs.FIBER, i)
	fiber[i] = 2
	fiber_rev += 1
	return ""


# ---- สายใต้ดินระหว่างตู้ ----
func cab_range(i: int) -> int:
	return int(Defs.CAB_RANGE[lv(i) - 1])


func _wires_list() -> Array:
	var out := []
	for w in wires:
		out.append([int(w[0]), int(w[1]), Array(w[2]), int(w[3])])
	return out


# ช่อง -> ตู้ที่ต่อด้วยสายใต้ดิน (ตัดสายที่ตู้ปลายทางหายไปแล้วทิ้ง)
func wire_adj(kind: int) -> Dictionary:
	if _wire_adj_dirty:
		_wire_adj = [{}, {}]
		var keep := []
		for w in wires:
			var a: int = w[0]
			var b: int = w[1]
			if not wire_end_ok(a, w[3]) or not wire_end_ok(b, w[3]):
				continue
			keep.append(w)
			var ad: Dictionary = _wire_adj[w[3]]
			if not ad.has(a):
				ad[a] = []
			if not ad.has(b):
				ad[b] = []
			ad[a].append(b)
			ad[b].append(a)
		if keep.size() != wires.size():
			wires = keep
			sub_rev += 1
		_wire_adj_dirty = false
	return _wire_adj[kind]


func _wire_at(i: int) -> int:
	for n in wires.size():
		if (wires[n][2] as PackedInt32Array).has(i):
			return n
	return -1


# คืนตารางช่องแนวสายใต้ดิน -> ปลายสาย (ใช้เชื่อมอาคารที่อยู่ติดแนวสาย 4 ทิศหรือสร้างทับสายอัตโนมัติ)
func _wire_cell_map(kind: int) -> Dictionary:
	var out := {}
	for w in wires:
		if int(w[3]) != kind:
			continue
		var a: int = w[0]
		if not wire_end_ok(a, kind) or not wire_end_ok(int(w[1]), kind):
			continue
		var mid: PackedInt32Array = w[2]
		for m in mid:
			if not out.has(m):
				out[m] = a
	return out


# ตรวจว่าช่องนี้เป็นฝาท่อ/จุดแยก/มุม/ปลายท่อหรือไม่ (ห้ามสร้างอาคารทับฝาท่อ สร้างทับได้เฉพาะแนวท่อตรง)
func _is_pipe_junction(arr: PackedByteArray, i: int) -> bool:
	if arr[i] != 1:
		return false
	var k := lk(i)
	var x := lx(i)
	var z := lz(i)
	var nb := []
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			if (dx != 0 or dz != 0) and inb(x + dx, z + dz) and arr[cidx(x + dx, z + dz, k)] == 1:
				nb.append(Vector2i(dx, dz))
	if nb.size() != 2:
		return true
	return nb[0] + nb[1] != Vector2i.ZERO


func remove_wires_through(i: int) -> void:
	var keep := []
	var refund := 0.0
	for w in wires:
		if (w[2] as PackedInt32Array).has(i):
			refund += (w[2] as PackedInt32Array).size() * cost_at(Defs.WIRE, lk(w[0])) * 0.5
		else:
			keep.append(w)
	wires = keep
	if not sandbox:
		money += refund
	_wire_adj_dirty = true
	_net_dirty = true
	sub_rev += 1
	fiber_rev += 1


# path = ช่องเรียงจากตู้ต้นทางถึงตู้ปลายทาง (รวมตู้ทั้งสองปลาย) ติดกันทีละช่อง (รวมแนวทแยง)
func wire_cost(path: Array) -> float:
	return maxf(0.0, float(path.size() - 2)) * cost_at(Defs.WIRE, lk(path[0]))


const WIRE_BLD_RANGE := 20   # โรงไฟฟ้า/โรงสื่อสารเป็นฮับที่แรง: สายที่ต่อจากอาคารโดยตรงยาวได้ 20 ช่องโดยไม่ต้องมีตู้คั่น
const POWER_SOURCES := [Defs.POWER, Defs.SOLAR, Defs.WIND, Defs.GEOTHERMAL, Defs.TIDAL, Defs.SOLARARRAY, Defs.HYDRO]


# ปลายสายที่ใช้ได้: ตู้ หรือ (สายไฟ) อาคารผลิตไฟ / (สายสื่อสาร) โรงสื่อสาร
func wire_end_ok(c: int, kind: int) -> bool:
	var t := type[c]
	if t == Defs.POLE:
		return true
	if kind == 0:
		return POWER_SOURCES.has(t)
	return Defs.INFO.has(t) and Defs.INFO[t].has("comm")


func wire_error(path: Array, kind: int = 0) -> String:
	if path.size() < 2:
		return "เลือกตู้ 2 ตู้เป็นปลายสาย แล้วลากผ่านช่องระหว่างกลาง"
	var a: int = path[0]
	var b: int = path[path.size() - 1]
	if a == b:
		return "ปลายสายต้องเป็นตู้คนละตู้"
	if not wire_end_ok(a, kind) or not wire_end_ok(b, kind):
		return "ปลายสายต้องเป็นตู้ (หรือ%s)" % ("โรงไฟฟ้า/แหล่งผลิตไฟ" if kind == 0 else "โรงสื่อสาร เสา สถานีรับส่ง บริษัทโทรศัพท์")
	if lk(a) != lk(b):
		return "ตู้ต้องอยู่ชั้นเดียวกัน"
	for n in range(1, path.size()):
		var c: int = path[n]
		var pc: int = path[n - 1]
		if lk(c) != lk(pc) or absi(lx(c) - lx(pc)) > 1 or absi(lz(c) - lz(pc)) > 1:
			return "แนวสายต้องต่อเนื่องติดกันทีละช่อง"
	for n in range(1, path.size() - 1):
		if rail[path[n]] != 0:
			return "แนวสายทับรางรถไฟใต้ดิน ทับกันไม่ได้ ให้เลี่ยงช่องที่มีราง"
	# สายต้องเป็นแนวตรง: จุดหักมุม/จุดแยกต้องมีตู้ (ตู้เป็นจุด Junction) ถ้าต้องเลี้ยวให้วางตู้ที่มุมแล้วลากต่อ
	var st0x: int = lx(path[1]) - lx(path[0])
	var st0z: int = lz(path[1]) - lz(path[0])
	for n in range(2, path.size()):
		if lx(path[n]) - lx(path[n - 1]) != st0x or lz(path[n]) - lz(path[n - 1]) != st0z:
			return "สายต้องเป็นแนวตรง ตรงจุดหักมุมให้วางตู้แล้วลากสายแยกอีกเส้น"
	var mid := path.size() - 2
	if mid < 1:
		return "ตู้ที่ติดกันต่อกันเองอยู่แล้ว ไม่ต้องลากสาย"
	var rng := 0
	var a_pole: bool = type[a] == Defs.POLE
	var b_pole: bool = type[b] == Defs.POLE
	if a_pole and b_pole:
		rng = mini(cab_range(a), cab_range(b))
	elif a_pole or b_pole:   # ปลายหนึ่งเป็นโรงไฟฟ้า/โรงสื่อสาร: ไม่ต้องมีตู้ ยาวได้ 20 ช่อง
		rng = maxi(WIRE_BLD_RANGE, cab_range(a if a_pole else b))
	else:
		rng = WIRE_BLD_RANGE
	if mid > rng:
		return "สายยาว %d ช่อง เกินระยะของตู้ (%d ช่อง) อัปเกรดตู้เพื่อลากสายไกลขึ้น" % [mid, rng]
	for w in wires:
		if w[3] == kind and ((w[0] == a and w[1] == b) or (w[0] == b and w[1] == a)):
			return "มีสายชนิดนี้ระหว่างตู้คู่นี้แล้ว"
	if not sandbox and money < wire_cost(path):
		return "เงินไม่พอ ($%d)" % int(ceil(wire_cost(path)))
	return ""


func place_wire(path: Array, kind: int = 0) -> String:
	var err := wire_error(path, kind)
	if err != "":
		return err
	if not sandbox:
		money -= wire_cost(path)
	var mid := PackedInt32Array()
	for n in range(1, path.size() - 1):
		mid.append(path[n])
	wires.append([path[0], path[path.size() - 1], mid, kind])
	_wire_adj_dirty = true
	_net_dirty = true
	sub_rev += 1
	fiber_rev += 1
	return ""


# เซฟเก่า (ก่อนเวอร์ชัน 8): เสาไฟกลายเป็นตู้ ต่อกันด้วยสายใต้ดินสั้นๆ แทนการต่อตามระยะ 3 ช่อง; สาย Fiber บนช่องว่างกลายเป็นตู้ที่ติดโมดูล
func _migrate_cabinets() -> void:
	for i in CELLS:
		if fiber[i] > 0:
			if type[i] == Defs.NONE and terrain[i] != Defs.T_MOUNTAIN:
				type[i] = Defs.POLE
			if type[i] == Defs.POLE:
				fiber[i] = 2
			else:
				fiber[i] = 0
	var made := 0
	for i in CELLS:
		if type[i] != Defs.POLE:
			continue
		for dz in range(-3, 4):
			for dx in range(-3, 4):
				if dx * dx + dz * dz > Defs.POLE_LINK_R2 or (dx == 0 and dz == 0):
					continue
				var x := lx(i) + dx
				var z := lz(i) + dz
				if not inb(x, z):
					continue
				var j := idx(x, z, lk(i))
				if j <= i or type[j] != Defs.POLE:
					continue
				if absi(dx) <= 1 and absi(dz) <= 1:
					continue   # ติดกันอยู่แล้ว
				var mid := PackedInt32Array()
				var cx := x
				var cz := z
				var sx := signi(lx(i) - x)
				var sz := signi(lz(i) - z)
				# เดินจากตู้ j กลับมาหาตู้ i ทีละช่อง (ทแยงก่อนแล้วตรง) เก็บช่องระหว่างกลาง
				while true:
					cx += sx if cx != lx(i) else 0
					cz += sz if cz != lz(i) else 0
					if cx == lx(i) and cz == lz(i):
						break
					mid.append(idx(cx, cz, lk(i)))
				wires.append([i, j, mid, 0])
				wires.append([i, j, mid.duplicate(), 1])
				made += 1
	_wire_adj_dirty = true
	_net_dirty = true
	sub_rev += 1
	if made > 0 or migration_note == "":
		migration_note = "ระบบไฟ/สื่อสารใหม่: เสาไฟเดิมเป็นตู้ ต่อกันด้วยสายใต้ดิน %d เส้น" % made


# ---- อัปเกรดสิ่งปลูกสร้าง ----
func lv(i: int) -> int:
	return clampi(int(level[i]), 1, Defs.LV_MAX)


func lvm(i: int) -> float:
	return Defs.LV_MULT[lv(i) - 1]


func upgrade_cost(i: int) -> float:
	var l := lv(i)
	if l >= Defs.max_level(type[i]):
		return 0.0
	return cost_cell(type[i], i) * Defs.LV_COST[l - 1]


func upgrade_error(i: int) -> String:
	var t := type[i]
	if t == Defs.NONE:
		return "ช่องนี้ไม่มีสิ่งปลูกสร้าง"
	if not Defs.upgradable(t):
		return "อัปเกรดไม่ได้"
	if lv(i) >= Defs.max_level(t):
		return "อัปเกรดสูงสุดแล้ว"
	if lv(i) == 2 and peak_pop < Defs.LV3_POP:
		return "ระดับ 3 ต้องมีประชากรสูงสุดถึง %d คน" % Defs.LV3_POP
	if not sandbox and money < upgrade_cost(i):
		return "เงินไม่พอ ($%d)" % int(ceil(upgrade_cost(i)))
	return ""


func upgrade(i: int) -> String:
	i = anchor_of(i)
	last_upgraded = []
	fiber_rev += 1
	var err := upgrade_error(i)
	if err != "":
		return err
	var t := type[i]
	var cost := upgrade_cost(i)
	if not sandbox:
		money -= cost
	var cells := [i]
	if t == Defs.LIFT:   # ลิฟต์เป็นเสาเดียวทุกชั้น อัปเกรดพร้อมกันทั้งแนว
		cells = []
		for kk in LAYERS:
			var j := idx(lx(i), lz(i), kk)
			if type[j] == Defs.LIFT:
				cells.append(j)
	var nl_: int = mini(Defs.max_level(t), lv(i) + 1)
	for j in cells:
		level[j] = nl_
		last_upgraded.append(j)
	_net_dirty = true
	return ""


# เพื่อนบ้านในชั้นเดียวกัน (4 ทิศ) + ลิฟต์ต่อกับลิฟต์ชั้นบน/ล่าง
func _neighbors(i: int, ped: bool = false) -> Array:
	var x := i % N
	var z := (i / N) % N
	var k := i / NN
	var r := []
	if k != 0 and k != 3:
		if x > 0: r.append(i - 1)
		if x < N - 1: r.append(i + 1)
		if z > 0: r.append(i - N)
		if z < N - 1: r.append(i + N)
	else:
		if x > 0: r.append(cidx(x - 1, z, k))
		if x < N - 1: r.append(cidx(x + 1, z, k))
		if z > 0: r.append(cidx(x, z - 1, k))
		if z < N - 1: r.append(cidx(x, z + 1, k))
	if type[i] == Defs.LIFT:
		for kk in VADJ[k]:
			var j := idx(x, z, kk)
			if type[j] == Defs.LIFT and (ped or (lv(i) >= 2 and lv(j) >= 2)):   # ลิฟต์ระดับ 1 = คนเดินเท่านั้น, ระดับ 2 ขึ้นไป รถ/ยานใช้ได้
				r.append(j)
	return r


func _near_road(i: int) -> bool:
	var x := i % N
	var z := (i / N) % N
	var k := i / NN
	var fp: Vector2i = Defs.footprint(type[i])
	for dz in fp.y:
		for dx in fp.x:
			var cx := x + dx
			var cz := z + dz
			if not inb(cx, cz):
				continue
			var ci := idx(cx, cz, k)
			if ci != i and type[ci] != Defs.FOOTPRINT_PART:
				continue
			if k != 0 and k != 3:
				if cx > 0 and _is_access(type[ci - 1]): return true
				if cx < N - 1 and _is_access(type[ci + 1]): return true
				if cz > 0 and _is_access(type[ci - N]): return true
				if cz < N - 1 and _is_access(type[ci + N]): return true
			else:
				for nb in _neighbors(ci):
					if _is_access(type[nb]):
						return true
	return false


func _covered(list: Array, x: int, z: int, k: int, r: int) -> bool:
	for s in list:
		if s.z != k:
			continue
		var dx: int = s.x - x
		var dz: int = s.y - z
		var rr: float = float(r) * Defs.LV_RADIUS[lv(idx(s.x, s.y, s.z)) - 1]   # อัปเกรดแล้วครอบคลุมไกลขึ้น
		if float(dx * dx + dz * dz) <= rr * rr:
			return true
	return false


# กำลังผลิตของโรงงานไฟ/น้ำ หนึ่งช่อง (โซลาร์เซลล์ผลิตตามแสงแดดและชั้นที่อยู่)
func _supply(i: int) -> float:
	var t := type[i]
	var v: float = Defs.INFO[t]["supply"] * lvm(i)
	var rcfg: Dictionary = Regions.get_cfg(region)
	if t == Defs.WIND:
		v *= (1.0 + 0.3 * float(lk(i) == 2)) * float(rcfg.get("wind_mult", 1.0))   # ลมชั้นฟ้าแรงกว่า
	if t == Defs.SOLAR:
		var w_sol := 0.80 if weather == "snow" else (0.70 if weather == "sandstorm" else 1.0)
		v *= daylight * float(Defs.SOLAR_LAYER[lk(i)]) * float(rcfg.get("solar_mult", 1.0)) * w_sol
	# แผงโซลาร์อวกาศ: แดดตลอด 24 ชม. ไม่ขึ้นกับกลางวัน/กลางคืน
	if fx.has("solar") and (lk(i) == 1 or lk(i) == 2):
		v *= Defs.SOLAR_STORM_FACTOR   # พายุสุริยะ: โครงข่ายบนผิวดิน/ฟ้าอ่อนแรง
	return v


# สร้างเครือข่าย (ไฟหรือน้ำ): แยกกลุ่มที่ต่อถึงกันจริง, รวมกำลังผลิตต่อกลุ่ม, ผูกอาคารเข้ากับโหนดที่ใกล้สุด
# ลิฟต์เป็นตัวนำของทั้งไฟและน้ำ และต่อกับลิฟต์ชั้นบน/ล่างได้ (ส่งไฟ/น้ำข้ามชั้น)
# คืน {"comp": กลุ่มของแต่ละช่อง, "caps": กำลังผลิตต่อกลุ่ม, "attach": อาคาร->โหนด}
var _net_dirty := true            # สิ่งปลูกสร้างเปลี่ยน -> ต้องคำนวณโครงข่ายใหม่
var _net_cache := {}


# โครงข่ายขึ้นกับชนิดสิ่งปลูกสร้างเท่านั้น (ไม่ขึ้นกับแสงแดด) จึงเก็บแคชไว้ใช้ซ้ำจนกว่าจะมีการสร้าง/รื้อ
# กำลังผลิตของแต่ละกลุ่มคิดใหม่ทุกรอบ (โซลาร์เปลี่ยนตามเวลา)
func _build_net(conductor: int, sups: Array, link_r2: int, consumers: Array, links: Array) -> Dictionary:
	if _net_dirty:
		_net_cache = {}
	var key := conductor
	if _net_cache.has(key):
		var cn: Dictionary = _net_cache[key]
		var ccomp: PackedInt32Array = cn["comp"]
		var ccaps := []
		ccaps.resize(cn["n"])
		ccaps.fill(0.0)
		for c in occ:
			if sups.has(type[c]):
				var cid := ccomp[c]
				if cid >= 0:
					ccaps[cid] += _supply(c)
		links.append_array(cn["links"])
		return {"comp": ccomp, "caps": ccaps, "attach": cn["attach"]}
	var my_links := []
	var res := _build_net_raw(conductor, sups, link_r2, consumers, my_links)
	_net_cache[key] = {"comp": res["comp"], "n": res["caps"].size(), "links": my_links, "attach": res["attach"]}
	links.append_array(my_links)
	return res


func _build_net_raw(conductor: int, sups: Array, link_r2: int, consumers: Array, links: Array) -> Dictionary:
	var comp := PackedInt32Array()
	comp.resize(CELLS)
	comp.fill(-1)
	var caps := []
	var r := int(sqrt(float(link_r2)))
	var starts: Array = occ
	if conductor == Defs.PIPE or conductor == Defs.SEWER:   # ท่ออยู่ใต้ผิว ไม่อยู่ในรายการอาคาร
		starts = occ.duplicate()
		var parr: PackedByteArray = pipe if conductor == Defs.PIPE else sewer
		for pi in CELLS:
			if parr[pi] == 1 and type[pi] == Defs.NONE:
				starts.append(pi)
	for s in starts:
		var ts := type[s]
		if (not _cond_at(s, conductor) and not sups.has(ts) and ts != Defs.LIFT) or comp[s] != -1:
			continue
		var id := caps.size()
		caps.append(0.0)
		comp[s] = id
		var q := [s]
		var h := 0
		while h < q.size():
			var c: int = q[h]
			h += 1
			if sups.has(type[c]):
				caps[id] += _supply(c)
				var sfp: Vector2i = Defs.footprint(type[c])
				if sfp.x > 1 or sfp.y > 1:
					for fdz in sfp.y:
						for fdx in sfp.x:
							if fdx == 0 and fdz == 0:
								continue
							var fx := lx(c) + fdx
							var fz := lz(c) + fdz
							if inb(fx, fz):
								var pi := cidx(fx, fz, lk(c))
								if type[pi] == Defs.FOOTPRINT_PART and comp[pi] == -1:
									comp[pi] = id
									q.append(pi)
			var cx := lx(c)
			var cz := lz(c)
			var ck := lk(c)
			for dz in range(-r, r + 1):
				for dx in range(-r, r + 1):
					if (dx == 0 and dz == 0) or dx * dx + dz * dz > link_r2:
						continue
					var x := cx + dx
					var z := cz + dz
					if not inb(x, z):
						continue
					var j := cidx(x, z, ck)
					var tj := type[j]
					if tj == Defs.FOOTPRINT_PART:
						var aj := anchor_of(j)
						if sups.has(type[aj]):
							if comp[aj] == -1:
								comp[aj] = id
								q.append(aj)
							if comp[j] == -1:
								comp[j] = id
								q.append(j)
						continue
					if not _cond_at(j, conductor) and not sups.has(tj) and tj != Defs.LIFT:
						continue
					if c < j:
						links.append(Vector2i(c, j))
					if comp[j] == -1:
						comp[j] = id
						q.append(j)
			if conductor == Defs.POLE and (type[c] == Defs.POLE or sups.has(type[c])):
				for j in wire_adj(0).get(c, []):
					if comp[j] == -1:
						comp[j] = id
						q.append(j)
			if type[c] == Defs.LIFT:
				for kk in VADJ[ck]:
					var j := idx(cx, cz, kk)
					if type[j] == Defs.LIFT and comp[j] == -1:
						comp[j] = id
						q.append(j)
	var wmap: Dictionary = _wire_cell_map(0) if conductor == Defs.POLE else {}
	var attach := {}
	for i in consumers:
		var x0: int = lx(i)
		var z0: int = lz(i)
		var k: int = lk(i)
		var best := -1
		var best_vis := -1
		var bd := 999
		var cfp: Vector2i = Defs.footprint(type[i])
		for fdz in cfp.y:
			for fdx in cfp.x:
				var x := x0 + fdx
				var z := z0 + fdz
				if not inb(x, z):
					continue
				var ci := cidx(x, z, k)
				if ci != i and type[ci] != Defs.FOOTPRINT_PART:
					continue
				if (conductor == Defs.PIPE and pipe[ci] == 1) or (conductor == Defs.SEWER and sewer[ci] == 1):   # ท่ออยู่ใต้ตัวอาคารเอง
					best = ci
					best_vis = ci
					bd = -1
				elif conductor == Defs.POLE and wmap.has(ci):   # อาคารสร้างทับแนวสายไฟใต้ดิน
					best = int(wmap[ci])
					best_vis = ci
					bd = -1
				for dz in range(-1, 2):
					for dx in range(-1, 2):
						if dx == 0 and dz == 0:
							continue
						var xx := x + dx
						var zz := z + dz
						if not inb(xx, zz):
							continue
						var j := cidx(xx, zz, k)
						var tj := type[j]
						if tj == Defs.FOOTPRINT_PART:
							tj = type[anchor_of(j)]
						var d := dx * dx + dz * dz
						var is_wire_nb: bool = conductor == Defs.POLE and d == 1 and wmap.has(j)   # ติดแนวสายไฟใน 4 ทิศ
						if not _cond_at(j, conductor) and not sups.has(tj) and not is_wire_nb:
							continue
						if d < bd:
							bd = d
							best = int(wmap[j]) if is_wire_nb else (anchor_of(j) if type[j] == Defs.FOOTPRINT_PART else j)
							best_vis = j
		if best >= 0 and comp[best] >= 0:
			attach[i] = best
			links.append(Vector2i(i, best_vis))
	return {"comp": comp, "caps": caps, "attach": attach}


# ตัดสินว่าอาคารไหนได้รับ (ตามกำลังผลิตของกลุ่มตัวเอง) คืน [กำลังผลิตรวม, ความต้องการรวม]
func _resolve(net: Dictionary, consumers: Array, key: String, ok: PackedByteArray) -> Array:
	var caps: Array = net["caps"]
	var comp: PackedInt32Array = net["comp"]
	var attach: Dictionary = net["attach"]
	var dem := []
	dem.resize(caps.size())
	dem.fill(0.0)
	for i in consumers:
		if attach.has(i):
			dem[comp[attach[i]]] += Defs.INFO[type[i]][key]
	for i in consumers:
		if not attach.has(i):
			continue
		var g: int = comp[attach[i]]
		var ratio: float = 1.0 if dem[g] <= 0.0 else minf(1.0, caps[g] / dem[g])
		ok[i] = 1 if ratio >= 0.8 else 0
	var cap_total := 0.0
	var dem_total := 0.0
	for g in caps.size():
		cap_total += caps[g]
		dem_total += dem[g]
	return [cap_total, dem_total]


func herd_cap(i: int) -> float:
	return minf(Defs.HERD_MAX, Defs.HERD_BASE_CAP + Defs.HERD_PER_GRASS * _count_terrain(i, Defs.T_GRASS, Defs.FARM_R))


# สินค้าที่โรงงานผลิตได้ต่อรอบ คืน [ชนิดสินค้า, จำนวนหน่วย]
func _producer_output(i: int) -> Array:
	var t := type[i]
	var com: String = Defs.COMMODITY[t]
	match t:
		Defs.LUMBER:
			return [com, 13.0 * minf(1.0, _count_terrain(i, Defs.T_TREES, Defs.LUMBER_R) / 6.0)]
		Defs.FISHERY:
			return [com, 9.0 * minf(1.0, _count_terrain(i, Defs.T_WATER, Defs.FISH_R) / 6.0) * (1.0 - 0.6 * pollution)]
		Defs.MINE:
			return [com, 11.0 * (Defs.UNDERGROUND_ORE_BONUS if lk(i) == 0 else 1.0)]
		Defs.ASTEROIDMINE:
			return [com, 9.0]
		Defs.FARM:
			return [com, minf(24.0, float(herd.get(i, Defs.HERD_START)) * 0.8) * (1.15 if weather == "rain" else 1.0)]
		Defs.SEAFARM:
			return [com, Defs.SEAFARM_OUTPUT * (1.0 - 0.6 * pollution)]
		Defs.DEEPFISH:
			return [com, 22.0 * minf(1.0, _count_terrain(i, Defs.T_SCHOOL, Defs.DEEP_R) / 9.0) * (1.0 - 0.6 * pollution)]
		Defs.OILRIG:
			return [com, Defs.OIL_OUTPUT]
		Defs.GASRIG:
			return [com, Defs.GAS_OUTPUT]
	return [com, 0.0]


# หาสถานีที่ใกล้สุด (ชั้นเดียวกัน ภายใน r2) แล้วคืนหมายเลขกลุ่มรถไฟ (-1 = ไม่มี)
func _station_comp(i: int, stations: Array, mcomp: PackedInt32Array, r2: int) -> int:
	var x := lx(i)
	var z := lz(i)
	var k := lk(i)
	var best := -1
	var bd := 9999
	for s in stations:
		if s.z != k:
			continue
		var dx: int = s.x - x
		var dz: int = s.y - z
		var d := dx * dx + dz * dz
		if d <= r2 and d < bd:
			bd = d
			best = mcomp[idx(s.x, s.y, k)]
	return best


# หมายเลขกลุ่มถนนของอาคาร (ถนนที่ติดอยู่) -1 = ไม่ติดถนน
func _road_comp_of(i: int, rcomp: PackedInt32Array) -> int:
	for nb in _neighbors(i):
		if rcomp[nb] >= 0:
			return rcomp[nb]
	return -1


# economy=false: คำนวณสถานะอย่างเดียว (ใช้ตอนวาง/รื้อ) ไม่บวกเงิน ไม่เพิ่มจำนวนสัตว์
var occ := PackedInt32Array()      # ช่องที่มีสิ่งปลูกสร้าง (สร้างใหม่ทุกรอบ tick เพื่อไม่ต้องไล่ทั้งแผนที่ซ้ำๆ)
var _trees_dirty := true
var _planted_cache := 0
var _trees_cache := 0


func _build_occ() -> void:
	occ.clear()
	for i in CELLS:
		if type[i] != 0 and type[i] != Defs.FOOTPRINT_PART:
			occ.append(i)


func _count_trees() -> void:
	_planted_cache = 0
	_trees_cache = 0
	for i in CELLS:
		if terrain[i] == Defs.T_TREES:
			if planted[i] == 1: _planted_cache += 1
			else: _trees_cache += 1
	_trees_dirty = false


var prof := {}     # เวลาที่ใช้ต่อส่วนของ tick (ไมโครวินาที) ไว้ตรวจความลื่น
var _pt_last := 0


func _pt(label: String) -> void:
	var now := Time.get_ticks_usec()
	if label != "t0":
		prof[label] = now - _pt_last
	_pt_last = now


var _sub_counts_rev := -1
var _fiber_counts_rev := -1
var _pipe_n_cache := 0
var _sewer_n_cache := 0
var _track_n_cache := 0
var _mtrack_n_cache := 0
var _fiber_n_cache := 0


func tick(economy: bool = true) -> void:
	if economy:
		_advance_hazards()
		_advance_fx()
		weather_t -= 1
		if weather_t <= 0:
			weather_t = 6 + (rng_d.randi() % 7)
			if weather == "clear":
				var wr_rnd := rng_d.randf()
				if region == "arctic":
					weather = "snow" if wr_rnd < 0.45 else "clear"
				elif region == "desert":
					weather = "sandstorm" if wr_rnd < 0.38 else "clear"
				else:
					weather = "rain" if wr_rnd < 0.35 else "clear"
			else:
				weather = "clear"
		if wall_breach_cell >= 0 and type[wall_breach_cell] != Defs.NONE:
			wall_breach_cell = -1
		if region == "apocalypse" and wall_breach_cell < 0 and rng_d.randf() < 0.04:
			trigger_wall_breach()
	var n := CELLS
	_build_occ()
	road_ok.fill(0); power_ok.fill(0); water_ok.fill(0); sewage_ok.fill(0); comm_ok.fill(0)
	waste_ok.fill(0); active.fill(0); traffic.fill(0); by_metro.fill(0)
	links_power = []
	links_water = []
	links_sewer = []
	links_vert = []

	_pt("t0")
	# 1) ที่ฝังกลบ/โรงบำบัด/สวน + ค่าบำรุงรักษา + ปล่องลิฟต์ + พื้นที่สีเขียว
	var landfills := []
	var plants := []
	var parks := []
	var landfill_cap := 0.0
	var treat_cap := 0.0
	var upkeep := 0.0

	var fiber_n := 0
	var sewer_n := 0
	var up_fiber := float(Defs.INFO[Defs.FIBER].get("upkeep", 0.0))
	var up_pipe := float(Defs.INFO[Defs.PIPE].get("upkeep", 0.0))
	var up_sewer := float(Defs.INFO[Defs.SEWER].get("upkeep", 0.0))
	var up_track := float(Defs.INFO[Defs.TRACK].get("upkeep", 0.0))
	var up_mtrack := float(Defs.INFO[Defs.MTRACK].get("upkeep", 0.0))
	if _sub_counts_rev != sub_rev:
		_sub_counts_rev = sub_rev
		_pipe_n_cache = 0; _sewer_n_cache = 0; _track_n_cache = 0; _mtrack_n_cache = 0
		for fi in n:
			if pipe[fi] == 1:
				_pipe_n_cache += 1
			if sewer[fi] == 1:
				_sewer_n_cache += 1
			var rf := rail[fi]
			if rf == 1:
				_track_n_cache += 1
			elif rf == 2:
				_mtrack_n_cache += 1
	if _fiber_counts_rev != fiber_rev:
		_fiber_counts_rev = fiber_rev
		_fiber_n_cache = 0
		for fi in n:
			if fiber[fi] > 0:
				_fiber_n_cache += 1
	fiber_n = _fiber_n_cache
	var pipe_n := _pipe_n_cache
	sewer_n = _sewer_n_cache
	var track_n := _track_n_cache
	var mtrack_n := _mtrack_n_cache
	upkeep += fiber_n * up_fiber + pipe_n * up_pipe + sewer_n * up_sewer + track_n * up_track + mtrack_n * up_mtrack
	var asset_value := 0.0
	var upg2 := 0
	var buried_n := 0
	var park_w := 0.0
	var upg3 := 0
	var cnt := {}
	var lay_cnt := [0, 0, 0, 0, 0, 0]
	var planted_n := 0
	var trees_n := 0
	if _trees_dirty:
		_count_trees()
	planted_n = _planted_cache
	trees_n = _trees_cache
	for i in occ:
		var t := type[i]
		if t == Defs.NONE:
			continue
		var info: Dictionary = Defs.INFO[t]
		upkeep += info.get("upkeep", 0.0) * Defs.LV_UPKEEP[lv(i) - 1]
		asset_value += cost_at(t, lk(i)) * (1.0 + (0.0 if lv(i) < 2 else 0.7) + (0.0 if lv(i) < 3 else 1.3))
		if t == Defs.POLE:
			if lv(i) >= 2:
				buried_n += 1
		elif lv(i) >= 2 and Defs.upgradable(t):
			upg2 += 1
			if lv(i) >= 3:
				upg3 += 1
		cnt[t] = cnt.get(t, 0) + 1
		if not (Defs.is_road(t) or t == Defs.POLE or t == Defs.PIPE or t == Defs.LIFT or t == Defs.TRACK or t == Defs.MTRACK):
			lay_cnt[lk(i)] += 1
		if t == Defs.LANDFILL or t == Defs.RECYCLE:
			landfills.append(Vector3i(lx(i), lz(i), lk(i)))
			landfill_cap += float(info["supply"]) * lvm(i)
		elif t == Defs.WASTEWATER:
			plants.append(Vector3i(lx(i), lz(i), lk(i)))
			treat_cap += float(info["supply"]) * lvm(i)
		elif t == Defs.PARK:
			parks.append(Vector3i(lx(i), lz(i), lk(i)))
			park_w += lvm(i)
		elif t == Defs.LIFT and lk(i) < 2 and type[i + NN] == Defs.LIFT:
			links_vert.append(Vector2i(i, i + NN))
		if t == Defs.LIFT and lk(i) == 1 and type[i + 4 * NN] == Defs.LIFT:
			links_vert.append(Vector2i(i, i + 4 * NN))
		if t == Defs.LIFT and lk(i) == 1 and type[idx(lx(i), lz(i), 3)] == Defs.LIFT:
			links_vert.append(Vector2i(i, idx(lx(i), lz(i), 3)))

	_pt("s1")
	# 2) ผู้บริโภค: บ้าน/ร้าน/โรงงาน/ศูนย์ส่งออกที่ติดถนน (หรือติดลิฟต์)
	var cons := []
	var houses := 0
	var shops := 0
	var eco_extra := 0.0
	for i in occ:
		var t := type[i]
		var inf0 = Defs.INFO.get(t)
		if inf0 != null and inf0.has("eco"):
			eco_extra += float(inf0["eco"]) * lvm(i)      # สวน/ป่า/เรือนกระจกจากแคตตาล็อก: เพิ่มดัชนีสิ่งแวดล้อม
		if not is_consumer(t):
			continue
		if is_home(t): houses += 1
		elif is_shopish(t): shops += 1
		if _near_road(i):
			road_ok[i] = 1
			cons.append(i)

	_pt("s2")
	# 3) เครือข่ายไฟ (โรงไฟฟ้า+โซลาร์) / น้ำ และขยะ/น้ำเสีย (รัศมี ภายในชั้นเดียวกัน)
	var pnet := _build_net(Defs.POLE, [Defs.POWER, Defs.SOLAR, Defs.WIND, Defs.GEOTHERMAL, Defs.TIDAL, Defs.SOLARARRAY, Defs.HYDRO], 2, cons, links_power)
	var wnet := _build_net(Defs.PIPE, [Defs.WATER, Defs.CLOUDWATER, Defs.DESAL, Defs.ICEPLANT], Defs.PIPE_LINK_R2, cons, links_water)
	var p_tot := _resolve(pnet, cons, "power", power_ok)
	var w_tot := _resolve(wnet, cons, "water", water_ok)
	_net_dirty = false
	var solar_total := 0.0   # พลังงานสะอาดทั้งหมด (โซลาร์ + ลม + ความร้อนใต้พิภพ)
	for i in occ:
		var tc := type[i]
		if tc == Defs.SOLAR or tc == Defs.WIND or tc == Defs.GEOTHERMAL or tc == Defs.TIDAL or tc == Defs.SOLARARRAY or tc == Defs.HYDRO:
			solar_total += _supply(i)

	var rad: int = Defs.INFO[Defs.LANDFILL]["radius"]
	var waste_dem := 0.0
	for i in cons:
		if _covered(landfills, lx(i), lz(i), lk(i), rad):
			waste_dem += Defs.INFO[type[i]]["waste"]
	var waste_ratio := 1.0 if waste_dem <= 0.0 else minf(1.0, landfill_cap / waste_dem)

	# น้ำเสีย: ตึกที่ใช้น้ำปล่อยน้ำเสีย ต้องมีท่อน้ำเสียต่อถึงโรงบำบัดและกำลังบำบัดของกลุ่มท่อพอ ที่เหลือคือมลพิษ
	var snet := _build_net(Defs.SEWER, [Defs.WASTEWATER], Defs.PIPE_LINK_R2, cons, links_sewer)
	var scaps: Array = snet["caps"]
	var scomp: PackedInt32Array = snet["comp"]
	var sattach: Dictionary = snet["attach"]
	var sdem := []
	sdem.resize(scaps.size())
	sdem.fill(0.0)
	var sew_total := 0.0
	var sew_cov := 0.0
	var sew_list := []
	for i in cons:
		if not water_ok[i]:
			continue
		var amt: float = Defs.INFO[type[i]]["water"] * Defs.SEWAGE_RATIO
		sew_total += amt
		if sattach.has(i) and scomp[sattach[i]] >= 0:
			sdem[scomp[sattach[i]]] += amt
			sew_cov += amt
			sew_list.append(i)
	var treated := 0.0
	for g in scaps.size():
		treated += minf(float(scaps[g]), float(sdem[g]))
	pollution = 0.0 if sew_total <= 0.0 else clampf((sew_total - treated) / sew_total, 0.0, 1.0)
	if spill_t > 0:   # น้ำมันรั่วไหลลงทะเล
		pollution = minf(1.0, pollution + 0.45)
		if economy:
			spill_t -= 1
	for i in sew_list:
		var sg: int = scomp[sattach[i]]
		var sratio: float = 1.0 if sdem[sg] <= 0.0 else minf(1.0, float(scaps[sg]) / float(sdem[sg]))
		sewage_ok[i] = 1 if sratio >= 0.8 else 0

	var active_houses := []
	var active_shops := []
	var active_prod := []
	var active_hubs := []
	var active_hotels := []
	var active_fact := []
	var active_svc := []
	var active_work := []
	var comm_srcs: Array = []
	var fiber_srcs: Array = []
	for ci in occ:
		var ct_i := type[ci]
		if ct_i == Defs.CELLTOWER or ct_i == Defs.BASESTATION or ct_i == Defs.SATSTATION:
			comm_srcs.append(Vector3i(lx(ci), lz(ci), lk(ci)))
	for fi in CELLS:
		if fiber[fi] > 0:
			fiber_srcs.append(Vector3i(lx(fi), lz(fi), lk(fi)))
	var need_comm := is_unlocked(Defs.FIBER)
	for i in cons:
		var covered_w := _covered(landfills, lx(i), lz(i), lk(i), rad)
		waste_ok[i] = 1 if (covered_w and waste_ratio >= 0.8) else 0
		var cx_i := lx(i)
		var cz_i := lz(i)
		var ck_i := lk(i)
		var has_c := _covered(fiber_srcs, cx_i, cz_i, ck_i, 6) or _covered(comm_srcs, cx_i, cz_i, ck_i, 9)
		comm_ok[i] = 1 if has_c else 0
		var ti_chk := type[i]
		var req_comm_ok := (not need_comm) or (comm_ok[i] == 1) or (not (is_home(ti_chk) or is_shopish(ti_chk) or ti_chk == Defs.FACTORY))
		if power_ok[i] and water_ok[i] and waste_ok[i] and req_comm_ok and not fires.has(i) and not floods.has(i):
			active[i] = 1
			var ti := type[i]
			if is_home(ti): active_houses.append(i)
			elif is_shopish(ti): active_shops.append(i)
			elif is_hub(ti): active_hubs.append(i)
			elif is_tourist(ti): active_hotels.append(i)
			elif ti == Defs.FACTORY: active_fact.append(i)
			elif Defs.INFO[ti].has("sat"): active_svc.append(i)
			elif Defs.INFO[ti].has("rev"): active_work.append(i)
			else: active_prod.append(i)

	# เพาะพันธุ์สัตว์ในฟาร์มที่ทำงานอยู่ (โตแบบ logistic ตามพื้นที่ทุ่งหญ้า)
	if economy:
		for i in active_prod:
			if type[i] == Defs.FARM:
				var hv: float = herd.get(i, Defs.HERD_START)
				var cp := herd_cap(i)
				herd[i] = minf(cp, hv + maxf(0.15, 0.18 * hv * (1.0 - hv / cp)))

	_pt("s3_net")
	# 4) ระบบขนส่งสาธารณะ [รถไฟฟ้า, แม่เหล็ก]: ราง/สถานี/ลิฟต์ต่อกันเป็นเครือข่าย (ต้องมีสถานี >= 2 แห่ง)
	var sys_data := []
	var sys_riders := [0, 0, 0]
	var sys_cap := [0.0, 0.0, 0.0]
	for si in Defs.TRANSIT.size():
		var cfg: Dictionary = Defs.TRANSIT[si]
		var tt: int = cfg["track"]
		var st_t: int = cfg["station"]
		var air: bool = cfg.get("air", false)
		var mcomp := PackedInt32Array(); mcomp.resize(n); mcomp.fill(-1)
		var m_st := []
		var m_w := []   # น้ำหนักความจุของสถานี (ตามระดับอัปเกรด)
		var stations := []
		var rstarts: Array = occ.duplicate()
		for rc in CELLS:
			if rail[rc] != 0 and type[rc] == Defs.NONE:
				rstarts.append(rc)
		for s in rstarts:
			var ts := type[s]
			if ts == st_t:
				stations.append(Vector3i(lx(s), lz(s), lk(s)))
				if air:   # ยานบิน: ทุกท่าเป็นเครือข่ายเดียวกัน ข้ามชั้นได้
					if m_st.is_empty():
						m_st.append(0)
						m_w.append(0.0)
					m_st[0] += 1
					m_w[0] += lvm(s)
					mcomp[s] = 0
			if air:
				continue
			if (not _rail_is(s, tt) and ts != st_t and ts != Defs.LIFT) or mcomp[s] != -1:
				continue
			var id := m_st.size()
			m_st.append(0)
			m_w.append(0.0)
			mcomp[s] = id
			var q2 := [s]
			var h2 := 0
			while h2 < q2.size():
				var c2: int = q2[h2]
				h2 += 1
				if type[c2] == st_t:
					m_st[id] += 1
					m_w[id] += lvm(c2)
				for nb in _neighbors(c2, true):   # รถไฟขนคน: ผ่านลิฟต์ทุกระดับ
					var tn := type[nb]
					if (_rail_is(nb, tt) or tn == st_t or tn == Defs.LIFT) and mcomp[nb] == -1:
						mcomp[nb] = id
						q2.append(nb)
		for c in m_st.size():
			if m_st[c] >= 2:
				sys_cap[si] += m_w[c] * float(cfg["cap"])
		var comp_of := {}
		var shops_in := {}
		for i in active_houses + active_shops:
			var mc := _station_comp(i, stations, mcomp, cfg["r2"])
			if mc >= 0 and m_st[mc] >= 2:
				comp_of[i] = mc
				if is_shopish(type[i]):
					shops_in[mc] = shops_in.get(mc, 0) + 1
		sys_data.append({"comp_of": comp_of, "shops_in": shops_in, "m_st": m_st, "m_w": m_w, "used": {}})

	_pt("s4_metro")
	# 5) จราจร: Dijkstra หลายต้นทางจากถนนข้างร้านค้า (ข้ามชั้นผ่านลิฟต์ได้) ถนนเร็ว (ทางหลวง/ทางด่วน) ต้นทุนต่ำกว่า
	#    แล้วให้บ้านวิ่งไปร้านที่ใกล้สุด
	var dist := PackedInt32Array(); dist.resize(n); dist.fill(-1)
	var parent := PackedInt32Array(); parent.resize(n); parent.fill(-1)
	_hc.clear(); _hi.clear()
	for s in active_shops:
		for nb in _neighbors(s):
			if _is_access(type[nb]) and dist[nb] < 0:
				dist[nb] = 0
				_hpush(0, nb)
	var done := PackedByteArray(); done.resize(n); done.fill(0)
	while _hc.size() > 0:
		var top := _hpop()
		var c := top.y
		if done[c] == 1:
			continue
		done[c] = 1
		for nb in _neighbors(c):
			if not _is_road(type[nb]) or done[nb] == 1:
				continue
			var nd := top.x + _road_w(type[nb])
			if dist[nb] < 0 or nd < dist[nb]:
				dist[nb] = nd
				parent[nb] = c
				_hpush(nd, nb)
	var connected := 0
	var pop_f := 0.0
	for h in active_houses:
		var bonus: float = (Defs.SKY_POP_BONUS if lk(h) == 2 else (Defs.SPACE_POP_BONUS if lk(h) == 4 else (Defs.ATMO_POP_BONUS if lk(h) == 5 else 1.0))) * float(Defs.INFO[type[h]]["pop"]) * lvm(h) / 4.0
		if _covered(parks, lx(h), lz(h), lk(h), Defs.PARK_R):
			bonus *= Defs.PARK_BONUS
		var used_sys := -1
		for si in [2, 1, 0]:   # ลองยานรับส่งก่อน แล้วรถไฟแม่เหล็ก แล้วค่อยรถไฟธรรมดา (เร็วกว่า) แล้วค่อยรถไฟธรรมดา
			var d: Dictionary = sys_data[si]
			var mc: int = d["comp_of"].get(h, -1)
			var seats: float = d["m_w"][mc] * float(Defs.TRANSIT[si]["cap"]) if mc >= 0 else 0.0
			if mc >= 0 and d["shops_in"].get(mc, 0) > 0 and d["used"].get(mc, 0) < seats:
				d["used"][mc] = d["used"].get(mc, 0) + 1
				sys_riders[si] += 1
				by_metro[h] = si + 1
				used_sys = si
				break
		if used_sys >= 0:
			connected += 1
			pop_f += 4.0 * bonus
			continue
		var best := -1
		for nb in _neighbors(h):
			if _is_access(type[nb]) and dist[nb] >= 0 and (best < 0 or dist[nb] < dist[best]):
				best = nb
		if best < 0:
			continue
		connected += 1
		pop_f += 4.0 * bonus
		var c := best
		while c >= 0:
			traffic[c] += 1
			c = parent[c]

	var busy := 0
	var jam := 0
	for i in occ:
		if _is_road(type[i]) and traffic[i] > 0:
			busy += 1
			if traffic[i] > Defs.road_cap(type[i]):
				jam += 1
	var cong := 0.0 if busy == 0 else float(jam) / busy

	_pt("s5_traffic")
	# 6) การค้า: สินค้าไหลตามกลุ่มถนนที่ต่อถึงกัน -> ร้านค้าขายปลีก -> ศูนย์ส่งออก -> ส่วนเกินขายส่งราคาถูก
	var rcomp := PackedInt32Array(); rcomp.resize(n); rcomp.fill(-1)
	var rc_n := 0
	for s in occ:
		if not _is_road(type[s]) or rcomp[s] != -1:
			continue
		rcomp[s] = rc_n
		var qq := [s]
		var hh := 0
		while hh < qq.size():
			var cc: int = qq[hh]
			hh += 1
			for nb in _neighbors(cc):
				if _is_road(type[nb]) and rcomp[nb] == -1:
					rcomp[nb] = rc_n
					qq.append(nb)
		rc_n += 1
	var goods := []
	var shops_c := []
	var hubs_c := []
	# 5b) การศึกษาและทักษะประชากร: โรงเรียนให้ทักษะพื้นฐาน มหาวิทยาลัยต่อยอด (ต้องมีโรงเรียนรองรับก่อน)
	var schools := _cells_of(Defs.SCHOOL)
	var unis := _cells_of(Defs.UNIVERSITY)
	var tot_pop_raw := 0.0
	var pop_s := 0.0
	var pop_u := 0.0
	for h in active_houses:
		var ph := float(Defs.INFO[type[h]]["pop"]) * lvm(h)
		tot_pop_raw += ph
		if not schools.is_empty() and _covered(schools, lx(h), lz(h), lk(h), Defs.SCHOOL_R):
			pop_s += ph
		if not unis.is_empty() and _covered(unis, lx(h), lz(h), lk(h), Defs.UNIV_R):
			pop_u += ph
	var frac_s := 0.0
	var frac_u := 0.0
	if tot_pop_raw > 0.0:
		frac_s = minf(pop_s, schools.size() * float(Defs.SCHOOL_CAP)) / tot_pop_raw
		frac_u = minf(minf(pop_u, unis.size() * float(Defs.UNIV_CAP)) / tot_pop_raw, frac_s)
	var skill := 100.0 * (0.55 * frac_s + 0.45 * frac_u)
	skill *= 0.5 + 0.5 * bud_edu / 100.0   # งบการศึกษาลด/เพิ่มคุณภาพการสอน
	if fx.has("tech"):
		skill = minf(100.0, skill + 15.0)   # เทคโนโลยีต่างดาว
	var skill_mult := 0.85 + 0.45 * skill / 100.0     # ผลผลิตของโรงงาน/ผู้ผลิต
	var edu_tax := 1.0 + (0.5 * frac_s + 0.7 * frac_u) * bud_edu / 100.0  # ภาษีต่อหัว
	if fx.has("abduct"):
		pop_f *= 0.75   # ถูกลักพาตัว
	var pop_c := []
	for c in rc_n:
		goods.append({"timber": 0.0, "fish": 0.0, "ore": 0.0, "meat": 0.0, "metal": 0.0, "oil": 0.0, "gas": 0.0, "rare": 0.0})
		shops_c.append(0)
		hubs_c.append(0)
		pop_c.append(0.0)
	var produced := 0.0
	for i in active_prod:
		var rc := _road_comp_of(i, rcomp)
		if rc < 0:
			continue
		var o := _producer_output(i)
		var o_amt: float = minf(o[1] * skill_mult * lvm(i), o[1] * 1.3 * lvm(i))   # จำกัดเพดานผลผลิตต่อรอบ/วันตามระดับอัปเกรด (ทรัพยากรไม่หมด)
		goods[rc][o[0]] += o_amt
		produced += o_amt
	var shop_w := 0.0
	for i in active_shops:
		var rc := _road_comp_of(i, rcomp)
		var w: float = float(Defs.INFO[type[i]].get("shop_w", 1.0)) * lvm(i)
		shop_w += w
		if rc >= 0: shops_c[rc] += w
	for i in active_hubs:
		var rc := _road_comp_of(i, rcomp)
		if rc >= 0: hubs_c[rc] += float(Defs.INFO[type[i]]["export_cap"]) * lvm(i) / Defs.EXPORT_CAP
	for i in active_houses:
		var rc := _road_comp_of(i, rcomp)
		if rc >= 0: pop_c[rc] += float(Defs.INFO[type[i]]["pop"]) * lvm(i)
	# โรงถลุง: แปรรูปแร่เป็นโลหะ (ราคาส่งออกสูงกว่าแร่) ในกลุ่มถนนเดียวกัน
	var smelted := 0.0
	var fact_c := {}
	for i in active_fact:
		var rc := _road_comp_of(i, rcomp)
		if rc >= 0: fact_c[rc] = fact_c.get(rc, 0.0) + float(Defs.INFO[Defs.FACTORY]["process"]) * lvm(i)
	for rc in fact_c:
		var amt := minf(goods[rc]["ore"], fact_c[rc])
		goods[rc]["ore"] -= amt
		goods[rc]["metal"] += amt
		smelted += amt
	var retail_rev := 0.0
	var export_rev := 0.0
	var dump_rev := 0.0
	var sold_units := 0.0
	var export_units := 0.0
	for c in rc_n:
		var g: Dictionary = goods[c]
		var rleft: float = shops_c[c] * Defs.SHOP_RETAIL_CAP
		var dleft: float = pop_c[c] * Defs.DEMAND_PER_POP
		for k in ["meat", "fish", "timber"]:
			var amt := minf(g[k], minf(rleft, dleft))
			g[k] -= amt; rleft -= amt; dleft -= amt
			retail_rev += amt * Defs.RETAIL_PRICE[k]
			sold_units += amt
		var eleft: float = hubs_c[c] * Defs.EXPORT_CAP
		for k in ["oil", "gas", "rare", "metal", "ore", "meat", "fish", "timber"]:
			var amt := minf(g[k], eleft)
			g[k] -= amt; eleft -= amt
			export_rev += amt * Defs.EXPORT_PRICE[k]
			export_units += amt
		for k in Defs.GOODS_NAMES:
			dump_rev += g[k] * Defs.EXPORT_PRICE[k] * Defs.DUMP_RATE

	_pt("s6_trade")
	# 7) ดัชนีสิ่งแวดล้อม: พลังงานสะอาด 35% + พื้นที่สีเขียว 25% + บำบัดน้ำเสีย 25% + ขนส่งสาธารณะ 15%
	var dem_p: float = p_tot[1]
	var clean_share := 0.0 if dem_p <= 0.0 else minf(1.0, solar_total / dem_p)
	var green_pts := park_w * 8.0 + planted_n + trees_n * 0.15
	var green := minf(1.0, green_pts * (0.6 + 0.4 * bud_env / 100.0) / ((houses + shops) * 3.0 + 20.0))
	var transit_share := minf(1.0, float(sys_riders[0] + sys_riders[1] + sys_riders[2]) / maxf(1.0, active_houses.size()))
	var rigs_oil := 0
	var rigs_gas := 0
	for i in active_prod:
		if type[i] == Defs.OILRIG: rigs_oil += 1
		elif type[i] == Defs.GASRIG: rigs_gas += 1
	var eco := 100.0 * (0.35 * clean_share + 0.25 * green + 0.25 * (1.0 - pollution) + 0.15 * transit_share)
	eco = clampf(eco - rigs_oil * Defs.OIL_ECO_PENALTY - rigs_gas * Defs.GAS_ECO_PENALTY + minf(25.0, eco_extra) + minf(6.0, buried_n * Defs.BURY_ECO), 0.0, 100.0)
	var eco_mult := 0.95 + 0.25 * eco / 100.0

	_pt("s7_eco")
	# 8) เศรษฐกิจ
	var pop := int(pop_f)
	var trade := 1.0
	if shop_w > 0.0:
		trade = minf(1.0, pop / (shop_w * 10.0))
	var fare: float = sys_riders[0] * float(Defs.TRANSIT[0]["fare"]) + sys_riders[1] * float(Defs.TRANSIT[1]["fare"]) + sys_riders[2] * float(Defs.TRANSIT[2]["fare"])
	var fine := (sew_total - treated) * Defs.POLLUTION_FINE * (0.80 if weather == "rain" else 1.0)
	# ท่องเที่ยว: โรงแรมลอยฟ้า รายได้ขึ้นกับดัชนีสิ่งแวดล้อม และท่าอากาศยาน (x1.5)
	var airports := 0
	for i in active_hubs:
		if type[i] == Defs.AIRPORT or type[i] == Defs.AIRFIELD: airports += 1
	var tourism := 0.0
	for i in active_hotels:
		tourism += float(Defs.INFO[type[i]]["tourism"]) * lvm(i) * (0.5 + 0.9 * eco / 100.0) * (1.5 if airports > 0 else 1.0)
	tourism *= 1.0 + minf(0.15, buried_n * Defs.BURY_TOUR)   # เมืองสวยขึ้นเพราะเดินสายใต้ดิน
	var thai_set := {}
	for i in occ:
		if active[i] == 1 and Defs.INFO.has(type[i]):
			var tnm: String = str(Defs.INFO[type[i]].get("name", ""))
			if tnm in ["วัดไทย", "พระปรางค์วัดอรุณ", "ตลาดน้ำไทย", "พระบรมมหาราชวัง", "ปางช้างไทย", "สนามมวยไทย", "ศาลหลักเมือง"]:
				thai_set[tnm] = true
	var thai_combo := thai_set.size() >= 3
	if thai_combo:
		tourism *= 1.25
	# ส่วนลดเบี้ยตามความครอบคลุมของระบบป้องกันภัย (ถ่วงน้ำหนักด้วยมูลค่าอาคาร)
	var fire_cov := 0.0
	var warn_cov := 0.0
	if insurance > 0 and asset_value > 0.0:
		var fst := _cells_of(Defs.FIRESTATION)
		var wst := _cells_of(Defs.WARNCENTER)
		var fv := 0.0
		var wv := 0.0
		if not fst.is_empty() or not wst.is_empty():
			for i in occ:
				var t2 := type[i]
				if t2 == Defs.NONE:
					continue
				var v := cost_at(t2, lk(i))
				if _covered(fst, lx(i), lz(i), lk(i), Defs.FIRE_R):
					fv += v
				if _covered(wst, lx(i), lz(i), lk(i), Defs.WARN_R):
					wv += v
		fire_cov = fv / asset_value
		warn_cov = wv / asset_value
	var disc: float = clampf(Defs.DISC_FIRE * fire_cov + Defs.DISC_WARN * warn_cov, 0.0, 0.5)
	var premium: float = asset_value * float(Defs.INSURANCE[insurance]["rate"]) * (1.0 - disc)
	if economy and ins_wait > 0:
		ins_wait -= 1
	var weird_bonus := 0.0
	if fx.has("circle"):
		weird_bonus += 15.0 + pop * 0.4    # นักท่องเที่ยวมาดูวงพืชปริศนา
	if fx.has("comet"):
		weird_bonus += pop * 0.6           # คนออกมาชมดาวหาง
	if fx.has("aurora"):
		weird_bonus += 10.0 + pop * 0.5    # นักท่องเที่ยวชมแสงเหนือ
	if fx.has("whale"):
		weird_bonus += 10.0 + lay_cnt[3] * 12.0   # วาฬนำโชคให้ธุรกิจใต้ทะเล
	if fx.has("songkran"):
		weird_bonus += 18.0 + pop * 0.65          # เทศกาลสงกรานต์: นักท่องเที่ยวคึกคัก
	if fx.has("loykrathong"):
		weird_bonus += 15.0 + pop * 0.55          # คืนลอยกระทง: รายได้ท่องเที่ยวพุ่ง
	if fx.has("templefair"):
		weird_bonus += 12.0 + pop * 0.45          # งานวัดประจำปี: เงินสะพัดทั่วเมือง
	var comm := _comm_calc(active_houses, float(pop))
	var sig_cov: float = comm["signal"]
	var telco_rev: float = comm["rev"]
	# บริการสาธารณะ (คลินิก โรงพยาบาล ตำรวจ ห้องสมุด...): คะแนนรวมเทียบกับจำนวนประชากร -> ความพึงพอใจเพิ่มสูงสุด +14
	var svc_pts := 0.0
	for i in active_svc:
		svc_pts += float(Defs.INFO[type[i]]["sat"]) * lvm(i)
	var svc_cov := minf(1.0, svc_pts / maxf(1.0, pop / 12.0)) if pop > 0 else 0.0
	var work_rev := 0.0
	for i in active_work:
		var wr: float = float(Defs.INFO[type[i]]["rev"]) * lvm(i)
		if weather == "rain" and str(Defs.INFO[type[i]].get("name", "")) == "นาข้าว":
			wr *= 1.15
		work_rev += wr
	work_rev *= skill_mult
	var diplo := _tick_diplo(economy, pop, export_rev, cnt)
	var diplo_rev: float = diplo["trade_rev"]
	var diplo_pacts: int = int(diplo.get("active_pacts", 0))
	# ความพึงพอใจของประชากร (0-100): ภาษี สวน สิ่งแวดล้อม รถติด มลพิษ ขนส่ง งบ ซากอาคาร และบ้านที่ขาดสาธารณูปโภค
	var unserved := 1.0 - float(active_houses.size()) / maxf(1.0, float(houses))
	var sat := 62.0 - (tax_res - Defs.TAX_BASE) * 3.0 + green * 12.0 + (eco - 50.0) * 0.25 - cong * 12.0 - pollution * 10.0 \
		+ transit_share * 6.0 + (bud_safe - 100) * 0.06 + (bud_env - 100) * 0.05 + (bud_edu - 100) * 0.04 \
		- minf(10.0, float(ruins.size())) - minf(8.0, fires.size() * 1.5) - unserved * 20.0 + skill * 0.05 + svc_cov * 14.0 + minf(6.0, buried_n * Defs.BURY_SAT) + sig_cov * Defs.SIGNAL_SAT + minf(14.0, float(diplo.get("civic_sat", 0.0)))
	if fx.has("aurora"):
		sat += 6.0
	satisfaction = clampf(sat, 0.0, 100.0)
	var sat_mult := clampf(satisfaction / 55.0, 0.1, 1.4)
	var civic_tax_mult := 1.0 + minf(0.18, float(diplo.get("civic_tax", 0.0)))
	var tb := Defs.TAX_BONUS * civic_tax_mult
	var res_rev := pop * 1.5 * eco_mult * edu_tax * sat_mult * (tax_res / float(Defs.TAX_BASE)) * tb
	var com_base := shop_w * 30.0 * trade * (1.0 - 0.5 * cong) + retail_rev + tourism * (0.8 + 0.4 * satisfaction / 100.0) + work_rev
	com_base *= 1.0 + sig_cov * Defs.SIGNAL_COM   # มีสัญญาณ ค้าขายออนไลน์ได้
	var com_rev := com_base * tax_eff(tax_com) * tb
	var ind_rev := (export_rev + dump_rev) * tax_eff(tax_ind) * tb
	var exp_edu := pop * Defs.BUD_COSTS["edu"] * bud_edu / 100.0
	var exp_safe := asset_value * Defs.BUD_COSTS["safe"] * bud_safe / 100.0
	var exp_env := pop * Defs.BUD_COSTS["env"] * bud_env / 100.0
	var interest := debt * Defs.DEBT_RATE
	var income := telco_rev + diplo_rev + weird_bonus + res_rev + com_rev + ind_rev + fare - fine - upkeep - premium - exp_edu - exp_safe - exp_env - interest
	if economy:
		money += income
	if sandbox:
		money = Defs.SANDBOX_MONEY

	var apoc_pct := 100.0 * float(reclaimed_n) / float(maxi(1, reclaimed_n + ruins.size()))
	stats = {
		"weather": weather, "thai_combo": thai_combo, "apoc_pct": apoc_pct,
		"money": money, "income": income, "pop": pop,
		"houses": houses, "shops": shops,
		"pw_cap": p_tot[0], "pw_dem": p_tot[1],
		"wt_cap": w_tot[0], "wt_dem": w_tot[1],
		"ws_cap": landfill_cap, "ws_dem": waste_dem,
		"sew_cap": treat_cap, "sew_dem": sew_total,
		"cong": cong,
		"metro": sys_riders[0], "metro_cap": sys_cap[0],
		"maglev": sys_riders[1], "maglev_cap": sys_cap[1],
		"shuttle": sys_riders[2], "shuttle_cap": sys_cap[2],
		"retail": retail_rev, "export": export_rev, "dump": dump_rev, "tourism": tourism, "smelted": smelted, "oil_n": rigs_oil, "gas_n": rigs_gas, "premium": premium, "disc": disc, "fire_cov": fire_cov, "warn_cov": warn_cov, "asset": asset_value, "ins": insurance, "ins_wait": ins_wait, "claims": claims_total, "ruin_n": ruins.size(), "ruin_cost": _ruin_total(), "fires": fires.size(), "floods": floods.size(), "spill": spill_t, "disasters": disaster_n,
		"weird_bonus": weird_bonus, "fx": fx.duplicate(), "skill": skill, "edu_s": frac_s, "edu_u": frac_u, "skill_mult": skill_mult, "edu_tax": edu_tax, "school_n": schools.size(), "univ_n": unis.size(), "produced": produced, "trade_n": active_prod.size() + active_hubs.size() + active_fact.size(),
		"solar": solar_total, "clean": clean_share, "green": green,
		"sat": satisfaction, "res_rev": res_rev, "com_rev": com_rev, "ind_rev": ind_rev, "fare": fare, "upkeep": upkeep, "fine": fine, "exp_edu": exp_edu, "exp_safe": exp_safe, "exp_env": exp_env, "interest": interest, "debt": debt, "debt_max": debt_limit(pop),
		"pollution": pollution, "eco": eco, "parks": parks.size(),
		"signal": sig_cov, "subs": comm["subs"], "telco_rev": telco_rev, "fiber_n": fiber_n, "wires": wires.size(), "towers": comm["towers"], "online": comm["online"],
		"trade_rev": diplo_rev, "radar_n": diplo["radar_n"], "sam_n": diplo["sam_n"], "base_n": diplo["base_n"], "embassy_n": diplo["embassy_n"], "camp_n": diplo["camp_n"], "hq_n": diplo["hq_n"], "civic_n": diplo["civic_n"], "intercept_pct": diplo["intercept_pct"], "missiles": missile_stock, "missile_max": diplo["missile_max"],
	}
	quest_vals = {
		"pop": float(pop), "road": float(cnt.get(Defs.ROAD, 0) + cnt.get(Defs.LANE, 0) + cnt.get(Defs.CURVE, 0) + cnt.get(Defs.HIGHWAY, 0) + cnt.get(Defs.EXPRESSWAY, 0)),
		"house": float(houses),
		"shop": float(shops),
		"power": float(cnt.get(Defs.POWER, 0) + cnt.get(Defs.SOLAR, 0) + cnt.get(Defs.WIND, 0) + cnt.get(Defs.GEOTHERMAL, 0) + cnt.get(Defs.TIDAL, 0) + cnt.get(Defs.SOLARARRAY, 0) + cnt.get(Defs.HYDRO, 0)),
		"water": float(cnt.get(Defs.WATER, 0) + cnt.get(Defs.CLOUDWATER, 0) + cnt.get(Defs.DESAL, 0)),
		"school": float(cnt.get(Defs.SCHOOL, 0)), "univ": float(cnt.get(Defs.UNIVERSITY, 0)),
		"skill": skill, "eco": eco, "clean": clean_share * 100.0, "export": export_rev,
		"transit": float(sys_riders[0] + sys_riders[1] + sys_riders[2]), "disasters": float(disaster_n), "ins": float(insurance),
		"layer0": float(lay_cnt[0]), "layer2": float(lay_cnt[2]), "layer3": float(lay_cnt[3]), "layer4": float(lay_cnt[4]), "layer5": float(lay_cnt[5]), "income": income,
		"retail": retail_rev, "tourism": tourism, "produced": produced, "claims": claims_total, "weird": float(weird_n), "reclaimed": float(reclaimed_n),
		"money": 0.0 if sandbox else money,
		"shuttle": float(sys_riders[2]), "smelted": float(smelted), "asset": float(asset_value), "upgraded": float(upg2), "upgraded3": float(upg3), "buried": float(buried_n), "signal": sig_cov * 100.0, "subs": float(comm["subs"]), "fiber": float(fiber_n), "wires": float(wires.size()), "sewers": float(sewer_n), "sats": float(cnt.get(Defs.SATSTATION, 0)),
		"trade_n": float(active_prod.size() + active_hubs.size() + active_fact.size()),
		"variety": float(cnt.size()), "sites": float(active_hotels.size()),
		"sat": satisfaction, "repaid": repaid_total,
		"trade_pacts": float(diplo_pacts), "intercepts": float(intercept_n), "retals": float(retal_n),
	}
	for tt in cnt:
		quest_vals["t%d" % tt] = float(cnt[tt])
	_eval_quests()


# ปลดล็อกสิ่งปลูกสร้างด้วยความสำเร็จ: ประชากรสูงสุด และเควสต์
func is_unlocked(t: int) -> bool:
	return sandbox or not Defs.UNLOCKS.has(t) or unlocked.has(t)


const APOC_ZONE_UNLOCKS := {5: {"pop": 25}, 1: {"pop": 50}, 2: {"pop": 90}, 0: {"pop": 130}, 3: {"pop": 180}}


func in_safe_zone(i: int) -> bool:
	if region != "apocalypse" or sandbox or lk(i) == 4:
		return true
	var k := lk(i)
	var x := lx(i)
	var z := lz(i)
	for j in occ:
		if lk(j) != k:
			continue
		var tj := type[j]
		if tj == Defs.SHUTTLEPORT or tj == Defs.MILITARY_CAMP or tj == Defs.COMMAND_HQ or tj == Defs.GOV_CENTER or tj == Defs.WARNCENTER or tj == Defs.WATCHTOWER or tj == Defs.CITY_WALL:
			var dx := lx(j) - x
			var dz := lz(j) - z
			var r2 := 9 if tj == Defs.CITY_WALL else (100 if tj == Defs.WATCHTOWER else 196)
			if dx * dx + dz * dz <= r2:
				return true
	return false


func zone_unlock_text(k: int) -> String:
	if region == "apocalypse":
		if not APOC_ZONE_UNLOCKS.has(k):
			return "ปลดล็อกแล้ว"
		return "มีประชากรบนดวงจันทร์/ฐาน %d คน" % int(APOC_ZONE_UNLOCKS[k]["pop"])
	return Defs.zone_text(k)


func is_zone_unlocked(k: int) -> bool:
	if not Regions.has_sea(region) and (k == 2 or k == 3):
		return false
	if region == "apocalypse":
		return sandbox or k == 4 or zones_unlocked.has(k)
	return sandbox or not Defs.ZONE_UNLOCKS.has(k) or zones_unlocked.has(k)


func _layer_has_buildings(k: int) -> bool:
	for i in range(k * NN, (k + 1) * NN):
		if type[i] != Defs.NONE:
			return true
	return false


func _check_unlocks() -> void:
	peak_pop = maxi(peak_pop, int(stats.get("pop", 0)))
	var zmap: Dictionary = APOC_ZONE_UNLOCKS if region == "apocalypse" else Defs.ZONE_UNLOCKS
	for k in zmap:
		if zones_unlocked.has(k):
			continue
		var zc: Dictionary = zmap[k]
		var zok := true
		if zc.has("pop") and peak_pop < int(zc["pop"]):
			zok = false
		if zc.has("q") and not quests_done.has(str(zc["q"])):
			zok = false
		if not zok and unlock_quiet and _layer_has_buildings(k):
			zok = true     # เซฟเก่าที่มีอาคารในโซนนั้นอยู่แล้ว
		if zok:
			zones_unlocked.append(k)
			if not unlock_quiet:
				unlock_events.append("ปลดล็อกโซน: %s" % Defs.ZONE_NAMES[k])
	for t in Defs.UNLOCKS:
		if unlocked.has(t):
			continue
		var c: Dictionary = Defs.UNLOCKS[t]
		var ok := true
		if c.has("pop") and peak_pop < int(c["pop"]):
			ok = false
		if c.has("q") and not quests_done.has(str(c["q"])):
			ok = false
		if not ok and unlock_quiet and _has_type(t):
			ok = true    # เซฟเก่าที่มีอาคารชนิดนี้อยู่แล้ว ไม่ต้องล็อกทับ
		if ok:
			unlocked.append(t)
			if not unlock_quiet:
				unlock_events.append("ปลดล็อก: %s" % Defs.INFO[t]["name"])
	unlock_quiet = false


func _has_type(t: int) -> bool:
	for i in type.size():
		if type[i] == t:
			return true
	return false


# ตรวจเควสต์: สำเร็จแล้วรับเงินรางวัล (Sandbox ไม่มีเงินรางวัล)
func _eval_quests() -> void:
	for q in Defs.QUESTS:
		if quests_done.has(q["id"]) or not Defs.quest_ok(q, sandbox):
			continue
		if float(quest_vals.get(q["m"], 0.0)) < float(q["t"]) or float(quest_vals.get("pop", 0.0)) < float(q.get("p", 0)):
			continue
		quests_done.append(q["id"])
		if quest_baseline:
			continue
		var rw := 0 if sandbox else int(q["r"])
		money += rw
		quest_events.append("เควสต์สำเร็จ: %s%s" % [q["name"], (" +$%d" % rw) if rw > 0 else ""])
	quest_baseline = false
	_check_unlocks()


func quest_ratio(q: Dictionary) -> float:
	var r := minf(1.0, float(quest_vals.get(q["m"], 0.0)) / maxf(1.0, float(q["t"])))
	if float(quest_vals.get("pop", 0.0)) < float(q.get("p", 0)):
		return 0.0   # ยังไม่ถึงประชากรขั้นต่ำ ไม่เสนอเป็นเป้าหมายถัดไป
	return r


# เควสต์ที่ยังไม่สำเร็จ n ข้อที่ใกล้เสร็จที่สุด (เท่ากันเรียงตามลำดับในรายการ)
# จำนวนเควสต์ทั้งหมด/ที่สำเร็จ ในโหมดปัจจุบัน
func quest_counts() -> Vector2i:
	var total := 0
	var done := 0
	for q in Defs.QUESTS:
		if not Defs.quest_ok(q, sandbox):
			continue
		total += 1
		if quests_done.has(q["id"]):
			done += 1
	return Vector2i(done, total)


func quest_next(n: int) -> Array:
	var best := []
	var ratios := []
	for q in Defs.QUESTS:   # บทสอนขึ้นก่อน เรียงตามลำดับ
		if best.size() >= n:
			return best
		if q.get("guide", false) and not quests_done.has(q["id"]) and Defs.quest_ok(q, sandbox):
			best.append(q)
			ratios.append(2.0)
	for q in Defs.QUESTS:
		if q.get("guide", false):
			continue
		if quests_done.has(q["id"]) or not Defs.quest_ok(q, sandbox) or q["m"] == "money":
			continue
		var r := quest_ratio(q)
		var pos := best.size()
		while pos > 0 and ratios[pos - 1] < r:
			pos -= 1
		if pos < n:
			best.insert(pos, q)
			ratios.insert(pos, r)
			if best.size() > n:
				best.pop_back()
				ratios.pop_back()
	return best


# ================================================================ เหตุการณ์แปลกประหลาด
func _advance_fx() -> void:
	for k in fx.keys():
		fx[k] = int(fx[k]) - 1
		if int(fx[k]) <= 0:
			fx.erase(k)
			hazard_events.append("%s สิ้นสุดลงแล้ว" % Defs.WEIRD_FX_NAMES.get(k, k))


# วางแผนเหตุการณ์แปลก destructive=false จะได้เฉพาะแบบที่ไม่ทำลายอาคาร
# คืน {kind, sub, i, layer, x, z, name, delay(วินาทีเตือน), pts}
func plan_weird(destructive: bool) -> Dictionary:
	var land := []      # ช่องว่างบนพื้นดินที่ใช้ตกหลุมอุกกาบาต
	var built := []     # อาคารพื้นดิน/ฟ้า
	var sea := []       # อาคารใต้น้ำ
	var power := 0
	for i in CELLS:
		var t := type[i]
		var k := lk(i)
		if t != Defs.NONE:
			if k == 1 or k == 2:
				built.append(i)
			if k == 3 and not Defs.is_road(t) and t != Defs.POLE and t != Defs.PIPE and t != Defs.LIFT:
				sea.append(i)
			if Defs.INFO[t].has("supply") and (k == 1 or k == 2):
				power += 1
		elif k == 1 and (terrain[i] == Defs.T_GRASS or terrain[i] == Defs.T_TREES) and rng_d.randf() < 0.12:
			land.append(i)
	var opts := []
	if destructive and built.size() >= 1: opts.append([3.0, "meteor", built])
	elif land.size() >= 1: opts.append([2.0, "meteor", land])
	opts.append([3.0, "ufo", land if not land.is_empty() else built])
	if destructive and power >= 1: opts.append([2.0, "solar", built])
	if destructive and sea.size() >= 1: opts.append([2.0, "kraken", sea])
	opts.append([2.0, "comet", built if not built.is_empty() else land])
	opts.append([2.0, "rain", land if not land.is_empty() else built])
	opts.append([2.0, "aurora", built if not built.is_empty() else land])
	opts.append([1.5, "whale", sea if not sea.is_empty() else land])
	opts.append([2.0, "songkran", built if not built.is_empty() else land])
	opts.append([2.0, "loykrathong", built if not built.is_empty() else land])
	opts.append([2.0, "templefair", built if not built.is_empty() else land])
	opts.append([1.8, "tuktuk_rally", built if not built.is_empty() else land])
	# ค้นพบแหล่งทรัพยากรใหม่: ใต้น้ำ (น้ำมัน/ก๊าซ) หรือใต้ดิน (แร่) บนช่องว่างที่ยังไม่มีอะไร
	var disc := []
	for _t in 60:
		var ci := rng_d.randi() % CELLS
		var ck := lk(ci)
		if (ck == 0 or ck == 3) and type[ci] == Defs.NONE and terrain[ci] == Defs.T_GRASS:
			disc.append(ci)
			if disc.size() >= 6:
				break
	if not disc.is_empty(): opts.append([2.0, "discover", disc])
	if land.size() >= 3: opts.append([1.5, "forest", land])
	var total := 0.0
	for o in opts:
		if not (o[2] as Array).is_empty() or o[1] == "comet" or o[1] == "aurora":
			total += o[0]
	var r := rng_d.randf() * total
	for o in opts:
		var pool: Array = o[2]
		if pool.is_empty() and o[1] != "comet" and o[1] != "aurora":
			continue
		r -= o[0]
		if r > 0.0 and o != opts.back():
			continue
		var i0 := 0
		if not pool.is_empty():
			i0 = pool[rng_d.randi() % pool.size()]
		var plan := {"kind": o[1], "sub": "", "i": i0, "layer": lk(i0), "x": lx(i0), "z": lz(i0), "name": "", "delay": 1.5, "pts": []}
		match o[1]:
			"meteor":
				plan["name"] = "ฝนอุกกาบาต"
				plan["delay"] = 15.0 if has_warning_center() else 5.0
				var n_hits := 3 + rng_d.randi() % 3
				var pts := []
				for _h in n_hits:
					var px := clampi(lx(i0) + rng_d.randi_range(-4, 4), 1, N - 2)
					var pz := clampi(lz(i0) + rng_d.randi_range(-4, 4), 1, N - 2)
					pts.append(Vector3i(px, pz, lk(i0)))
				plan["pts"] = pts
			"ufo":
				var subs := ["gift", "circle"]
				if destructive: subs.append("abduct")
				plan["sub"] = subs[rng_d.randi() % subs.size()]
				plan["name"] = "ยูเอฟโอ"
				plan["delay"] = 4.0
			"solar":
				plan["name"] = "พายุสุริยะ"
				plan["delay"] = 4.0
			"kraken":
				plan["name"] = "สัตว์ประหลาดใต้ทะเล"
				plan["delay"] = 5.0 if has_warning_center() else 3.0
			"comet":
				plan["name"] = "ดาวหาง"
				plan["delay"] = 1.0
			"aurora":
				plan["name"] = "แสงเหนือ"
				plan["delay"] = 1.0
			"whale":
				plan["name"] = "วาฬเป็นมิตร"
				plan["delay"] = 1.0
			"discover":
				plan["name"] = "ค้นพบแหล่งทรัพยากร"
				plan["delay"] = 1.5
				if lk(i0) == 3:
					plan["sub"] = "oil" if rng_d.randf() < 0.55 else "gas"
				else:
					plan["sub"] = "ore"
			"forest":
				plan["name"] = "ป่าเติบโตเอง"
				plan["delay"] = 1.5
			"rain":
				plan["sub"] = "fish" if rng_d.randf() < 0.5 else "gold"
				plan["name"] = "ฝนปลา" if plan["sub"] == "fish" else "ฝนทอง"
				plan["delay"] = 1.5
			"songkran":
				plan["name"] = "เทศกาลสงกรานต์"
				plan["delay"] = 1.0
			"loykrathong":
				plan["name"] = "คืนลอยกระทง"
				plan["delay"] = 1.0
			"templefair":
				plan["name"] = "งานวัดประจำปี"
				plan["delay"] = 1.0
			"tuktuk_rally":
				plan["name"] = "ขบวนรถตุ๊กตุ๊กนานาชาติ"
				plan["delay"] = 1.0
		return plan
	return {}


# เกิดเหตุการณ์แปลกจริง คืน {kind, sub, msg, destroyed, gain, pts}
func strike_weird(plan: Dictionary) -> Dictionary:
	last_destroyed = []
	weird_n += 1
	var kind: String = plan["kind"]
	var pop := int(stats.get("pop", 0))
	var centers := _cells_of(Defs.WARNCENTER)
	var gone := 0
	var gain := 0.0
	var msg := ""
	match kind:
		"meteor":
			var craters := 0
			for p in plan["pts"]:
				for dz in range(-1, 2):
					for dx in range(-1, 2):
						var x: int = p.x + dx
						var z: int = p.y + dz
						if not inb(x, z) or dx * dx + dz * dz > 2:
							continue
						var i := idx(x, z, p.z)
						if type[i] != Defs.NONE and rng_d.randf() < 0.85 * _shield(i, centers):
							_destroy(i)
							gone += 1
				var ci := idx(p.x, p.y, p.z)
				if p.z == 1 and (terrain[ci] == Defs.T_GRASS or terrain[ci] == Defs.T_TREES) and type[ci] == Defs.NONE:
					terrain[ci] = Defs.T_ORE   # หลุมอุกกาบาตกลายเป็นแหล่งแร่
					planted[ci] = 0
					_trees_dirty = true
					_td(ci)
					craters += 1
			if not sandbox:
				gain = craters * float(rng_d.randi_range(120, 300))
				money += gain
			msg = "ฝนอุกกาบาต! ตก %d ลูกที่ชั้น%s อาคารพัง %d หลัง เกิดแหล่งแร่ใหม่ %d จุด%s" % [plan["pts"].size(), Defs.LAYER_NAMES[plan["layer"]], gone, craters, (" ขายเศษอุกกาบาต $%d" % int(gain)) if gain > 0.0 else ""]
			if gone > 0:
				var pay := _claim()
				if pay > 0.0:
					msg += " ประกันจ่าย $%d" % int(pay)
		"ufo":
			match plan["sub"]:
				"gift":
					fx["tech"] = 40
					if not sandbox:
						gain = float(rng_d.randi_range(200, 600))
						money += gain
					msg = "ชาวต่างดาวมอบเทคโนโลยีให้! ทักษะประชากร +15 นาน 2 นาที%s" % ((" และเงินของขวัญ $%d" % int(gain)) if gain > 0.0 else "")
				"circle":
					fx["circle"] = 40
					msg = "ยูเอฟโอทิ้งวงพืชปริศนาไว้! นักท่องเที่ยวแห่มาดู รายได้เพิ่มขึ้น"
				_:
					fx["abduct"] = 12
					msg = "ยูเอฟโอลักพาตัวประชากร! ประชากรลดลง 25% ราว 36 วินาทีก่อนจะถูกส่งกลับ"
		"solar":
			fx["solar"] = 10
			msg = "พายุสุริยะ! กำลังผลิตไฟบนพื้นดินและชั้นฟ้าเหลือ 35% นาน 30 วินาที (ใต้ดินและใต้น้ำปลอดภัย)"
		"songkran":
			fx["songkran"] = 25
			if not sandbox:
				gain = float(rng_d.randi_range(250, 650))
				money += gain
			msg = "เทศกาลสงกรานต์! นักท่องเที่ยวแห่เล่นน้ำ รายได้ท่องเที่ยวพุ่ง 75 วินาที%s" % ((" +$%d" % int(gain)) if gain > 0.0 else "")
		"loykrathong":
			fx["loykrathong"] = 25
			msg = "คืนลอยกระทง! ชาวเมืองและนักท่องเที่ยวร่วมลอยกระทงริมน้ำ รายได้ท่องเที่ยวเพิ่ม 75 วินาที"
		"templefair":
			fx["templefair"] = 25
			if not sandbox:
				gain = float(rng_d.randi_range(300, 800))
				money += gain
			msg = "งานวัดประจำปี! ร้านค้าคึกคัก เงินสะพัดทั่วเมือง%s" % ((" +$%d" % int(gain)) if gain > 0.0 else "")
		"tuktuk_rally":
			fx["templefair"] = 18
			if not sandbox:
				gain = float(rng_d.randi_range(250, 700))
				money += gain
			msg = "ขบวนรถตุ๊กตุ๊กนานาชาติ! ดึงดูดนักท่องเที่ยวต่างชาติเข้าเมือง%s" % ((" +$%d" % int(gain)) if gain > 0.0 else "")
		"kraken":
			var i0: int = plan["i"]
			var cand := []
			for i in CELLS:
				if lk(i) != 3 or type[i] == Defs.NONE or Defs.is_road(type[i]) or type[i] == Defs.POLE or type[i] == Defs.PIPE or type[i] == Defs.LIFT:
					continue
				var dx := lx(i) - lx(i0)
				var dz := lz(i) - lz(i0)
				if dx * dx + dz * dz <= 12:
					cand.append(i)
			for i in cand:
				if gone < 4 and rng_d.randf() < 0.75 * _shield(i, centers):
					_destroy(i)
					gone += 1
			msg = "สัตว์ประหลาดโผล่ขึ้นมาที่ชั้นใต้น้ำ (%d,%d)! อาคารพัง %d หลัง" % [lx(i0), lz(i0), gone]
			if gone > 0:
				var pay2 := _claim()
				if pay2 > 0.0:
					msg += " ประกันจ่าย $%d" % int(pay2)
		"aurora":
			fx["aurora"] = 30
			msg = "แสงเหนือสว่างไสวเหนือเมือง! นักท่องเที่ยวมาชม รายได้เพิ่มราว 90 วินาที"
		"whale":
			fx["whale"] = 30
			msg = "ฝูงวาฬเป็นมิตรว่ายผ่านใต้ทะเล! ธุรกิจใต้น้ำคึกคัก รายได้เพิ่มราว 90 วินาที"
		"discover":
			var di: int = plan["i"]
			if type[di] == Defs.NONE:
				var tt := Defs.T_ORE
				var nm := "แหล่งแร่ใต้ดิน"
				if plan["sub"] == "oil":
					tt = Defs.T_OIL
					nm = "แหล่งน้ำมันใต้ทะเล"
				elif plan["sub"] == "gas":
					tt = Defs.T_GAS
					nm = "แหล่งก๊าซธรรมชาติใต้ทะเล"
				terrain[di] = tt
				_trees_dirty = true
				_td(di)
				msg = "ค้นพบ%s ที่ (%d,%d) ในชั้น%s! สร้างแท่นขุดหรือเหมืองบนช่องนั้นได้เลย" % [nm, lx(di), lz(di), Defs.LAYER_NAMES[lk(di)]]
			else:
				msg = "นักสำรวจไม่พบอะไรเพิ่ม"
		"forest":
			var i1: int = plan["i"]
			var grown := 0
			for dz in range(-5, 6):
				for dx in range(-5, 6):
					var x := lx(i1) + dx
					var z := lz(i1) + dz
					if not inb(x, z) or dx * dx + dz * dz > 25 or grown >= 16:
						continue
					var ci := idx(x, z, 1)
					if type[ci] == Defs.NONE and terrain[ci] == Defs.T_GRASS and rng_d.randf() < 0.45:
						terrain[ci] = Defs.T_TREES
						planted[ci] = 1
						_trees_dirty = true
						grown += 1
			terrain_dirty = true
			terrain_dirty_mask |= 2
			msg = "ป่าเติบโตขึ้นเองอย่างน่าอัศจรรย์! ต้นไม้ใหม่ %d ต้น พื้นที่สีเขียวเพิ่มขึ้น" % grown
		"comet":
			fx["comet"] = 30
			msg = "ดาวหางผ่านท้องฟ้า! ชาวเมืองออกมาชม รายได้เพิ่มขึ้นราว 90 วินาที"
		"rain":
			if not sandbox:
				gain = (100.0 + pop * 2.0) if plan["sub"] == "fish" else float(rng_d.randi_range(300, 800))
				money += gain
			msg = ("ฝนปลาตกลงมา!" if plan["sub"] == "fish" else "ฝนเหรียญทองตกลงมา!") + ((" เก็บไปขายได้ $%d" % int(gain)) if gain > 0.0 else "")
	return {"kind": kind, "sub": plan.get("sub", ""), "msg": msg, "destroyed": gone, "gain": gain, "pts": plan.get("pts", [])}


# ================================================================ ภัยพิบัติ
func _cells_of(t: int) -> Array:
	var r := []
	for i in CELLS:
		if type[i] == t:
			r.append(Vector3i(lx(i), lz(i), lk(i)))
	return r


# ตัวคูณความเสียหาย: อยู่ในรัศมีศูนย์เตือนภัย = ลด 50%
func _shield(i: int, centers: Array) -> float:
	var base := Defs.WARN_SHIELD if _covered(centers, lx(i), lz(i), lk(i), Defs.WARN_R) else 1.0
	return base * (1.5 - 0.5 * bud_safe / 100.0)   # งบความปลอดภัยสูง = เสียหายน้อยลงทั้งเมือง


# ภาษีที่มีประสิทธิภาพ: อัตราสูงเกินไปทำให้ธุรกิจหนี/ชะลอ (รายได้สูงสุดราว 14%)
func tax_eff(r: int) -> float:
	return r / float(Defs.TAX_BASE) * (1.0 - 0.05 * maxf(0.0, r - Defs.TAX_BASE))


func debt_limit(pop: int) -> float:
	return 15000.0 + pop * 40.0


func borrow(amount: float) -> String:
	var lim := debt_limit(int(stats.get("pop", 0)))
	if debt + amount > lim + 0.001:
		return "กู้เพิ่มไม่ได้ เพดานเงินกู้ $%d (ตามขนาดเมือง)" % int(lim)
	debt += amount
	money += amount
	return ""


func repay(amount: float) -> String:
	var a := minf(amount, debt)
	if a <= 0.0:
		return "ไม่มีหนี้ค้างชำระ"
	if not sandbox and money < a:
		return "เงินไม่พอชำระคืน"
	debt -= a
	repaid_total += a
	if not sandbox:
		money -= a
	return ""



func has_warning_center() -> bool:
	for i in CELLS:
		if type[i] == Defs.WARNCENTER:
			return true
	return false


func _destroy(i: int) -> void:
	if type[i] == Defs.NONE:
		return
	ruins[i] = type[i]   # เหลือซากให้ซ่อมได้
	type[i] = Defs.NONE
	_net_dirty = true
	road_ok[i] = 0; power_ok[i] = 0; water_ok[i] = 0; waste_ok[i] = 0
	active[i] = 0; traffic[i] = 0; by_metro[i] = 0; sewage_ok[i] = 0
	herd.erase(i); fires.erase(i); floods.erase(i)
	if terrain[i] == Defs.T_ORE or terrain[i] == Defs.T_OIL or terrain[i] == Defs.T_GAS:
		_td(i)
	last_destroyed.append(i)


# เลือกภัยพิบัติที่เกิดได้กับเมืองตอนนี้ (คืน {} ถ้าไม่มีเป้าหมาย) {kind, i, name, layer}
func plan_disaster() -> Dictionary:
	var quake := []
	var burn := []
	var near_water := []
	var sky := []
	var rigs := []
	for i in CELLS:
		var t := type[i]
		if t == Defs.NONE:
			continue
		var k := lk(i)
		if k != 2:
			quake.append(i)
		if is_consumer(t):
			burn.append(i)
		if k == 1 and is_consumer(t) and t != Defs.PORT and _count_terrain(i, Defs.T_WATER, 3) > 0:
			near_water.append(i)
		if k == 2 and not Defs.is_road(t):
			sky.append(i)
		if t == Defs.OILRIG:
			rigs.append(i)
	var opts := []   # [น้ำหนัก, ชนิด, รายการเป้าหมาย, ชื่อ]
	if quake.size() >= 3: opts.append([3.0, "quake", quake, "แผ่นดินไหว"])
	if burn.size() >= 1: opts.append([3.0, "fire", burn, "ไฟไหม้"])
	if near_water.size() >= 1: opts.append([2.0, "flood", near_water, "น้ำท่วม"])
	if sky.size() >= 2: opts.append([2.0, "storm", sky, "พายุ"])
	if rigs.size() >= 1: opts.append([1.5, "spill", rigs, "น้ำมันรั่ว"])
	if opts.is_empty():
		return {}
	var total := 0.0
	for o in opts: total += o[0]
	var r := rng_d.randf() * total
	for o in opts:
		r -= o[0]
		if r <= 0.0 or o == opts.back():
			var pool: Array = o[2]
			var i: int = pool[rng_d.randi() % pool.size()]
			return {"kind": o[1], "i": i, "name": o[3], "layer": lk(i), "x": lx(i), "z": lz(i)}
	return {}


# ลงมือเกิดภัยพิบัติ คืน {msg, destroyed, affected, kind}
func strike(plan: Dictionary) -> Dictionary:
	var r := _strike_inner(plan)
	var pay := _claim(int(r.get("affected", 0)) if r["kind"] == "flood" else 0)
	if pay > 0.0:
		r["msg"] = str(r["msg"]) + " ประกันจ่าย $%d" % int(pay)
	r["claim"] = pay
	return r


# เคลมประกัน: จ่ายค่าซ่อมของอาคารที่เพิ่งพัง (cover%) + ชดเชยน้ำท่วม (พรีเมียม) คืนจำนวนเงินที่ได้
func _claim(flooded: int = 0) -> float:
	if insurance <= 0 or ins_wait > 0:
		return 0.0
	var cfg: Dictionary = Defs.INSURANCE[insurance]
	var pay := 0.0
	for i in last_destroyed:
		pay += repair_cost(i) * float(cfg["cover"])
	pay += flooded * float(cfg["flood"])
	if pay > 0.0:
		money += pay
		claims_total += pay
	return pay


# เปลี่ยนแผนประกัน (อัปเกรดต้องรอ INSURANCE_WAIT รอบ ลดระดับมีผลทันที)
func set_insurance(level: int) -> void:
	level = clampi(level, 0, Defs.INSURANCE.size() - 1)
	if level > insurance:
		ins_wait = Defs.INSURANCE_WAIT
	elif level == 0:
		ins_wait = 0
	insurance = level


func _strike_inner(plan: Dictionary) -> Dictionary:
	last_destroyed = []
	var i0: int = plan["i"]
	var kind: String = plan["kind"]
	var k0 := lk(i0)
	var cx := lx(i0)
	var cz := lz(i0)
	var centers := _cells_of(Defs.WARNCENTER)
	var gone := 0
	var hit := 0
	disaster_n += 1
	match kind:
		"quake":
			var r := 6.5
			for dz in range(-7, 8):
				for dx in range(-7, 8):
					var x := cx + dx
					var z := cz + dz
					if not inb(x, z):
						continue
					var d := sqrt(float(dx * dx + dz * dz))
					if d > r:
						continue
					var i := idx(x, z, k0)
					if type[i] == Defs.NONE:
						continue
					var p := (1.0 - d / r) * 0.8 * _shield(i, centers)
					if rng_d.randf() < p:
						if is_consumer(type[i]) and rng_d.randf() < 0.25:
							fires[i] = Defs.FIRE_TICKS   # ไฟรั่ว/ก๊าซรั่วหลังแผ่นดินไหว
							hit += 1
						else:
							_destroy(i)
							gone += 1
			return {"kind": kind, "destroyed": gone, "affected": hit, "msg": "แผ่นดินไหว! อาคารพัง %d หลัง เกิดไฟไหม้ %d จุด" % [gone, hit]}
		"fire":
			fires[i0] = Defs.FIRE_TICKS
			return {"kind": kind, "destroyed": 0, "affected": 1, "msg": "ไฟไหม้ที่ %s ไฟจะลุกลามถ้าไม่มีสถานีดับเพลิงใกล้เคียง" % Defs.INFO[type[i0]]["name"]}
		"flood":
			for i in CELLS:
				if lk(i) != 1 or type[i] == Defs.NONE or not is_consumer(type[i]) or type[i] == Defs.PORT:
					continue
				if _count_terrain(i, Defs.T_WATER, 3) == 0:
					continue
				if rng_d.randf() < 0.85 * _shield(i, centers):
					floods[i] = Defs.FLOOD_TICKS
					hit += 1
			return {"kind": kind, "destroyed": 0, "affected": hit, "msg": "น้ำท่วม! อาคารริมน้ำหยุดทำงาน %d หลัง (น้ำจะลดใน %d รอบ)" % [hit, Defs.FLOOD_TICKS]}
		"storm":
			for dz in range(-10, 11):
				for dx in range(-10, 11):
					var x := cx + dx
					var z := cz + dz
					if not inb(x, z) or dx * dx + dz * dz > 100:
						continue
					var i := idx(x, z, 2)
					var t := type[i]
					if t == Defs.NONE or t == Defs.LIFT:
						continue
					var p := (0.12 if Defs.is_road(t) else (0.15 if t == Defs.WIND else 0.4)) * _shield(i, centers)
					if rng_d.randf() < p:
						_destroy(i)
						gone += 1
			return {"kind": kind, "destroyed": gone, "affected": 0, "msg": "พายุถล่มชั้นฟ้า! อาคารพัง %d หลัง" % gone}
		"spill":
			_destroy(i0)
			gone += 1
			spill_t = 40
			for dz in range(-8, 9):
				for dx in range(-8, 9):
					var x := cx + dx
					var z := cz + dz
					if not inb(x, z) or dx * dx + dz * dz > 64:
						continue
					var i := idx(x, z, 3)
					if (type[i] == Defs.DEEPFISH or type[i] == Defs.SEAFARM) and rng_d.randf() < 0.5:
						_destroy(i)
						gone += 1
			return {"kind": kind, "destroyed": gone, "affected": 0, "msg": "แท่นน้ำมันระเบิด! น้ำมันรั่วลงทะเล เสียหาย %d หลัง มลพิษสูงไปอีก %d รอบ" % [gone, spill_t]}
	return {"kind": kind, "destroyed": 0, "affected": 0, "msg": ""}


# เดินเหตุการณ์ไฟไหม้/น้ำท่วมหนึ่งรอบ (เรียกจาก tick ที่นับเศรษฐกิจ)
func _advance_hazards() -> void:
	last_destroyed = []
	hazard_events = []
	if fires.is_empty() and floods.is_empty():
		return
	var stations := _cells_of(Defs.FIRESTATION)
	var burned := 0
	var saved := 0
	var spread := 0
	for i in fires.keys():
		if not fires.has(i):
			continue
		var covered := _covered(stations, lx(i), lz(i), lk(i), Defs.FIRE_R)
		fires[i] = int(fires[i]) - (3 if covered else 1)
		if not covered:
			for nb in _neighbors8(i):
				if type[nb] != Defs.NONE and is_consumer(type[nb]) and not fires.has(nb) and rng_d.randf() < 0.3:
					fires[nb] = Defs.FIRE_TICKS
					spread += 1
		if int(fires[i]) <= 0:
			fires.erase(i)
			if covered:
				saved += 1
			else:
				_destroy(i)
				burned += 1
	for i in floods.keys():
		floods[i] = int(floods[i]) - 1
		if int(floods[i]) <= 0:
			floods.erase(i)
	if burned > 0:
		hazard_events.append("ไฟไหม้ทำให้อาคารพัง %d หลัง" % burned)
		var fire_pay := _claim()
		if fire_pay > 0.0:
			hazard_events.append("ประกันจ่าย $%d" % int(fire_pay))
	if saved > 0: hazard_events.append("ดับไฟสำเร็จ %d จุด" % saved)
	if spread > 0: hazard_events.append("ไฟลุกลามไปอีก %d หลัง!" % spread)
	if floods.is_empty() and not hazard_events.has("น้ำลดแล้ว") and last_flood_active:
		hazard_events.append("น้ำลดแล้ว")
	last_flood_active = not floods.is_empty()


var last_flood_active := false


# เพื่อนบ้าน 8 ทิศในชั้นเดียวกัน
func _neighbors8(i: int) -> Array:
	var x := lx(i)
	var z := lz(i)
	var k := lk(i)
	var r := []
	for dz in [-1, 0, 1]:
		for dx in [-1, 0, 1]:
			if (dx != 0 or dz != 0) and inb(x + dx, z + dz):
				r.append(idx(x + dx, z + dz, k))
	return r


# ================================================================ ซ่อมแซม
func repair_cost(i: int) -> float:
	if not ruins.has(i):
		return 0.0
	return cost_cell(ruins[i], i) * Defs.REPAIR_RATIO


func _ruin_total() -> float:
	var s := 0.0
	for i in ruins:
		s += repair_cost(i)
	return s


# ซ่อมซากหนึ่งช่อง คืน "" เมื่อสำเร็จ
func trigger_wall_breach() -> int:
	var walls: Array[int] = []
	for i in occ:
		if type[i] == Defs.CITY_WALL:
			walls.append(i)
	if walls.is_empty():
		return -1
	var ci: int = walls[rng_d.randi() % walls.size()]
	type[ci] = Defs.NONE
	ruins[ci] = Defs.CITY_WALL
	wall_breach_cell = ci
	_net_dirty = true
	last_destroyed.append(ci)
	hazard_events.append("⚠️ กำแพงเมืองแตกที่ (%d,%d)! ซอมบี้กำลังบุก รีบซ่อมหรือสร้างกำแพงปิดด่วน!" % [lx(ci), lz(ci)])
	return ci


func repair(i: int) -> String:
	last_placed = []
	if not ruins.has(i):
		return "ไม่มีซากอาคารที่ช่องนี้"
	if type[i] != Defs.NONE:
		ruins.erase(i)
		return "ช่องนี้ถูกใช้แล้ว"
	if i != wall_breach_cell and not in_safe_zone(i):
		return "นอกเขตปลอดภัย: สร้างค่ายทหาร/ท่ายานรับส่งใกล้ๆ ก่อนเพื่อกู้ซาก"
	var cost := repair_cost(i)
	if money < cost:
		return "เงินไม่พอซ่อม ($%d)" % int(ceil(cost))
	var t: int = ruins[i]
	money -= cost
	type[i] = t
	level[i] = 1
	_net_dirty = true
	ruins.erase(i)
	reclaimed_n += 1
	if i == wall_breach_cell:
		wall_breach_cell = -1
		money += 400.0
		hazard_events.append("✅ ซ่อมปิดกำแพงเมืองแตกสำเร็จ! +$400")
	if t == Defs.FARM:
		herd[i] = Defs.HERD_START
	last_placed = [i]
	return ""


func trigger_festival(kind: String) -> String:
	var cost := 1000.0 if kind == "templefair" else 800.0
	if not sandbox and money < cost:
		return "เงินไม่พอจัดงาน ($%d)" % int(cost)
	if not sandbox:
		money -= cost
	fx[kind] = 25
	return ""


# ซ่อมซากทั้งชั้น เริ่มจากถูกสุดก่อนจนกว่าเงินจะหมด คืน {n, cost, left}
func repair_all(k: int) -> Dictionary:
	var cells := []
	for i in ruins:
		if lk(i) == k:
			cells.append(i)
	cells.sort_custom(func(a, b): return repair_cost(a) < repair_cost(b))
	var n := 0
	var spent := 0.0
	last_placed = []
	for i in cells:
		var cost := repair_cost(i)
		if money < cost:
			break
		if repair(i) == "":
			n += 1
			spent += cost
			last_placed.append(i)
	return {"n": n, "cost": spent, "left": cells.size() - n}


func clear_ruin(i: int) -> bool:
	return ruins.erase(i)


# ================================================================ การทูต การค้าระหว่างประเทศ และป้องกันประเทศ
const DIPLO_DEFAULTS := [
	{"id": "arura", "name": "สหพันธรัฐอารูรา", "good": "แร่หายาก/โลหะ", "rel": 35, "trade": true, "strength": 55, "rate": 1.15, "war": false, "attacked_us": false, "truce": 0},
	{"id": "solaris", "name": "เกาะการค้าซอลาริส", "good": "ประมง/ปศุสัตว์", "rel": 18, "trade": false, "strength": 40, "rate": 1.0, "war": false, "attacked_us": false, "truce": 0},
	{"id": "borea", "name": "สาธารณรัฐบอเรีย", "good": "ไม้/แร่ดิบ", "rel": 2, "trade": false, "strength": 70, "rate": 0.95, "war": false, "attacked_us": false, "truce": 0},
	{"id": "aura", "name": "จักรวรรดิออร่า", "good": "น้ำมัน/ก๊าซ", "rel": -28, "trade": false, "strength": 95, "rate": 1.25, "war": false, "attacked_us": false, "truce": 0},
	{"id": "kronos", "name": "นครเหล็กโครนอส", "good": "เหล็กกล้า/อาวุธ", "rel": -48, "trade": false, "strength": 115, "rate": 1.1, "war": false, "attacked_us": false, "truce": 0},
]


func _init_nations() -> void:
	nations = []
	for d in DIPLO_DEFAULTS:
		nations.append(d.duplicate(true))
	missile_stock = 0
	missile_refill = 0.0
	diplo_raid_t = 22
	intercept_n = 0
	retal_n = 0


func _load_diplo(d: Dictionary) -> void:
	var ns = d.get("nations")
	if typeof(ns) == TYPE_ARRAY and ns.size() > 0:
		nations = []
		for item in ns:
			if typeof(item) == TYPE_DICTIONARY and item.has("id"):
				nations.append({
					"id": str(item.get("id", "")),
					"name": str(item.get("name", "")),
					"good": str(item.get("good", "")),
					"rel": clampi(int(item.get("rel", 0)), -100, 100),
					"trade": bool(item.get("trade", false)),
					"strength": clampi(int(item.get("strength", 50)), 0, 200),
					"rate": float(item.get("rate", 1.0)),
					"war": bool(item.get("war", false)),
					"attacked_us": bool(item.get("attacked_us", false)),
					"truce": maxi(0, int(item.get("truce", 0))),
				})
	if nations.is_empty():
		_init_nations()
	missile_stock = maxi(0, int(d.get("missile_stock", 0)))
	diplo_raid_t = maxi(4, int(d.get("diplo_raid_t", 22)))
	intercept_n = maxi(0, int(d.get("intercept_n", 0)))
	retal_n = maxi(0, int(d.get("retal_n", 0)))


func _find_nation(nid: String) -> Dictionary:
	for n in nations:
		if str(n["id"]) == nid:
			return n
	return {}


static func nation_status_text(n: Dictionary) -> String:
	if bool(n.get("war", false)):
		return "สงคราม"
	if int(n.get("truce", 0)) > 0:
		return "สงบศึก"
	var r := int(n.get("rel", 0))
	if r >= 55:
		return "พันธมิตร"
	if r >= 20:
		return "เป็นมิตร"
	if r >= -15:
		return "เป็นกลาง"
	if r >= -50:
		return "ตึงเครียด"
	return "เป็นศัตรู"


func _defense_counts(_cnt: Dictionary) -> Dictionary:
	var radar_n := 0
	var sam_n := 0
	var base_n := 0
	var embassy_n := 0
	var camp_n := 0
	var hq_n := 0
	var civic_n := 0
	var radar_bonus := 0
	var sam_bonus := 0
	var def_bonus := 0
	var mmax := 0
	var refill_rate := 0.0
	var embassy_bonus := 0.0
	var embassy_rel := 0.0
	var civic_sat := 0.0
	var civic_tax := 0.0
	var civic_rel := 0.0
	for i in occ:
		var t := type[i]
		var lv := clampi(int(level[i]), 1, Defs.LV_MAX)
		if t == Defs.RADAR:
			radar_n += 1
			var rb: int = [15, 22, 30][lv - 1]
			radar_bonus += rb
		elif t == Defs.SAM:
			sam_n += 1
			var sb: int = [18, 27, 36][lv - 1]
			sam_bonus += sb
		elif t == Defs.MISSILE_BASE:
			base_n += 1
			var mc: int = [3, 5, 7][lv - 1]
			var rr: float = [1.0, 1.5, 2.0][lv - 1]
			mmax += mc
			refill_rate += rr
		elif t == Defs.EMBASSY:
			embassy_n += 1
			embassy_bonus += 0.22 * (1.0 + 0.5 * float(lv - 1))
			embassy_rel += 0.08 * (1.0 + 0.5 * float(lv - 1))
		elif t == Defs.MILITARY_CAMP:
			camp_n += 1
			var cb: int = [6, 10, 14][lv - 1]
			var cr: float = [0.4, 0.7, 1.0][lv - 1]
			def_bonus += cb
			refill_rate += cr
		elif t == Defs.COMMAND_HQ:
			hq_n += 1
			var hb: int = [10, 15, 22][lv - 1]
			var hr: float = [1.5, 2.2, 3.0][lv - 1]
			def_bonus += hb
			refill_rate += hr
		elif t == Defs.GOV_CENTER:
			civic_n += 1
			var gm: float = [1.0, 1.5, 2.0][lv - 1]
			civic_sat += 1.6 * gm
			civic_tax += 0.025 * gm
		elif t == Defs.COURT:
			civic_n += 1
			var cm: float = [1.0, 1.5, 2.0][lv - 1]
			civic_sat += 2.2 * cm
			civic_tax += 0.015 * cm
		elif t == Defs.MINISTRY:
			civic_n += 1
			var mm: float = [1.0, 1.5, 2.0][lv - 1]
			civic_sat += 1.8 * mm
			civic_tax += 0.03 * mm
			civic_rel += 0.02 * mm
		elif t == Defs.PARLIAMENT:
			civic_n += 1
			var pm: float = [1.0, 1.5, 2.0][lv - 1]
			civic_sat += 2.8 * pm
			civic_tax += 0.02 * pm
			civic_rel += 0.03 * pm
		elif t == Defs.PM_OFFICE:
			civic_n += 1
			var om: float = [1.0, 1.5, 2.0][lv - 1]
			civic_sat += 3.5 * om
			civic_tax += 0.045 * om
			civic_rel += 0.04 * om
	var pct := 0
	if sam_n > 0:
		pct = clampi(32 + sam_bonus + radar_bonus + def_bonus, 0, 95)
	return {"radar_n": radar_n, "sam_n": sam_n, "base_n": base_n, "embassy_n": embassy_n, "camp_n": camp_n, "hq_n": hq_n, "civic_n": civic_n, "embassy_bonus": embassy_bonus, "embassy_rel": embassy_rel + civic_rel, "civic_sat": civic_sat, "civic_tax": civic_tax, "refill_rate": refill_rate, "intercept_pct": pct, "missile_max": mmax}


func _tick_diplo(economy: bool, pop: int, export_rev: float, cnt: Dictionary) -> Dictionary:
	if nations.is_empty():
		_init_nations()
	var d := _defense_counts(cnt)
	var radar_n: int = d["radar_n"]
	var sam_n: int = d["sam_n"]
	var base_n: int = d["base_n"]
	var embassy_bonus: float = float(d["embassy_bonus"])
	var embassy_rel: float = float(d["embassy_rel"])
	var refill_rate: float = float(d["refill_rate"])
	var mmax: int = d["missile_max"]
	var trade_rev := 0.0
	var active_pacts := 0
	for n in nations:
		if bool(n["trade"]) and not bool(n["war"]) and int(n["rel"]) >= -10:
			active_pacts += 1
			var rel_mult := clampf(0.8 + float(n["rel"]) / 160.0, 0.5, 1.5)
			var base_val := 35.0 + export_rev * 0.28 + pop * 0.16
			trade_rev += base_val * float(n["rate"]) * rel_mult * (1.0 + embassy_bonus)
	d["trade_rev"] = trade_rev
	d["active_pacts"] = active_pacts
	if not economy:
		return d
	# เติมจรวดตอบโต้อัตโนมัติเมื่อมีฐานจรวด
	if missile_stock > mmax:
		missile_stock = mmax
	elif base_n > 0 and missile_stock < mmax:
		missile_refill += refill_rate
		if missile_refill >= 6.0:
			missile_refill = 0.0
			missile_stock = mini(mmax, missile_stock + 1)
			diplo_events.append({"kind": "info", "msg": "ฐานจรวดผลิตจรวดตอบโต้พร้อมใช้ (%d/%d)" % [missile_stock, mmax]})
	# อัปเดตความสัมพันธ์และสงบศึก
	for n in nations:
		if int(n["truce"]) > 0:
			n["truce"] = int(n["truce"]) - 1
		if bool(n["trade"]) and not bool(n["war"]) and randf() < 0.18:
			n["rel"] = mini(100, int(n["rel"]) + 1)
		elif embassy_rel > 0.0 and not bool(n["war"]) and int(n["rel"]) < 0 and randf() < embassy_rel:
			n["rel"] = mini(100, int(n["rel"]) + 1)
	# โอกาสถูกโจมตีจากประเทศที่เป็นศัตรู/สงคราม (ถ้าไม่มีสนธิสัญญาสงบศึก)
	if pop >= 60:
		diplo_raid_t -= 1
		if diplo_raid_t <= 0:
			diplo_raid_t = randi_range(24, 40)
			var foes: Array = []
			for n in nations:
				if int(n["truce"]) == 0 and int(n["strength"]) >= 25 and (bool(n["war"]) or int(n["rel"]) <= -55):
					foes.append(n)
			if not foes.is_empty():
				var attacker: Dictionary = foes[randi() % foes.size()]
				_execute_raid(attacker, radar_n, sam_n, int(d["intercept_pct"]))
	return d


func _execute_raid(attacker: Dictionary, radar_n: int, _sam_n: int, intercept_pct: int) -> void:
	attacker["war"] = true
	attacker["attacked_us"] = true
	attacker["trade"] = false
	var target_i := -1
	var cands: Array = []
	for i in occ:
		if type[i] != Defs.NONE and not Defs.is_road(type[i]) and lk(i) == 1:
			cands.append(i)
	if not cands.is_empty():
		target_i = int(cands[randi() % cands.size()])
	var detected := radar_n > 0
	var intercepted := (randi() % 100) < intercept_pct
	if intercepted:
		intercept_n += 1
		diplo_events.append({"kind": "intercept", "msg": "เรดาห์/SAM สกัดกั้นจรวดจาก %s ได้สำเร็จกลางอากาศ! (โอกาส %d%%)" % [attacker["name"], intercept_pct]})
		diplo_fx.append({"kind": "intercept", "i": target_i, "from": attacker["name"]})
		return
	var lost_txt := ""
	if target_i >= 0 and not ruins.has(target_i):
		ruins[target_i] = type[target_i]
		type[target_i] = Defs.NONE
		lost_txt = " (อาคารเสียหาย 1 หลัง)"
	var det_txt := "เรดาห์ตรวจจับได้ก่อนตก แต่ " if detected else ""
	diplo_events.append({"kind": "hit", "msg": "%sจรวดจาก %s โจมตีเมือง%s! สามารถกด 'ยิงตอบโต้' ในหน้าการทูตได้แล้ว" % [det_txt, attacker["name"], lost_txt]})
	diplo_fx.append({"kind": "hit", "i": target_i, "from": attacker["name"]})


func diplo_gift(nid: String) -> String:
	var n := _find_nation(nid)
	if n.is_empty():
		return "ไม่พบประเทศ"
	var cost := 600.0
	if not sandbox and money < cost:
		return "เงินไม่พอ ($600)"
	if not sandbox:
		money -= cost
	n["rel"] = clampi(int(n["rel"]) + 18, -100, 100)
	if int(n["rel"]) > -20 and not bool(n["attacked_us"]):
		n["war"] = false
	diplo_events.append({"kind": "good", "msg": "ส่งของขวัญให้ %s แล้ว (ความสัมพันธ์ +18)" % n["name"]})
	return ""


func diplo_trade(nid: String) -> String:
	var n := _find_nation(nid)
	if n.is_empty():
		return "ไม่พบประเทศ"
	if bool(n["trade"]):
		n["trade"] = false
		n["rel"] = clampi(int(n["rel"]) - 5, -100, 100)
		return "ยกเลิกข้อตกลงการค้ากับ %s แล้ว" % n["name"]
	if bool(n["war"]):
		return "ทำสนธิสัญญาการค้าขณะสงครามไม่ได้"
	if int(n["rel"]) < 0:
		return "ความสัมพันธ์ต้อง >= 0 จึงจะเปิดการค้าได้"
	n["trade"] = true
	n["rel"] = clampi(int(n["rel"]) + 8, -100, 100)
	diplo_events.append({"kind": "good", "msg": "เปิดเส้นทางการค้ากับ %s สำเร็จ!" % n["name"]})
	return ""


func diplo_truce(nid: String) -> String:
	var n := _find_nation(nid)
	if n.is_empty():
		return "ไม่พบประเทศ"
	if not bool(n["war"]) and int(n["rel"]) > -20:
		return "ประเทศนี้ไม่ได้เป็นศัตรู"
	var cost := 1500.0
	if not sandbox and money < cost:
		return "เงินไม่พอ ($1,500)"
	if not sandbox:
		money -= cost
	n["war"] = false
	n["attacked_us"] = false
	n["truce"] = 20
	n["rel"] = maxi(-15, int(n["rel"]) + 20)
	diplo_events.append({"kind": "good", "msg": "ลงนามสงบศึกกับ %s สำเร็จ (20 รอบ)" % n["name"]})
	return ""


func diplo_retaliate(nid: String) -> String:
	var n := _find_nation(nid)
	if n.is_empty():
		return "ไม่พบประเทศ"
	if not bool(n["attacked_us"]) and not bool(n["war"]):
		return "ห้ามเปิดฉากโจมตีก่อน! ยิงตอบโต้ได้เฉพาะประเทศที่โจมตีเรา"
	if missile_stock <= 0:
		return "ไม่มีจรวดพร้อมยิง (สร้างฐานจรวดตอบโต้และรอผลิต)"
	missile_stock -= 1
	retal_n += 1
	var dmg := randi_range(22, 34)
	n["strength"] = maxi(0, int(n["strength"]) - dmg)
	var msg := "ยิงจรวดตอบโต้ใส่ %s! กำลังรบศัตรูลดลง %d (เหลือ %d)" % [n["name"], dmg, int(n["strength"])]
	if int(n["strength"]) <= 20:
		n["war"] = false
		n["attacked_us"] = false
		n["truce"] = 30
		n["rel"] = -15
		msg += " — ศัตรูยอมยุติการโจมตีและขอสงบศึก!"
	diplo_events.append({"kind": "launch", "msg": msg})
	diplo_fx.append({"kind": "launch", "target": n["name"]})
	return ""


func diplo_force_raid(nid: String = "kronos") -> String:
	var n := _find_nation(nid)
	if n.is_empty() and not nations.is_empty():
		n = nations[nations.size() - 1]
	if n.is_empty():
		return "ไม่พบประเทศ"
	var radar_n := int(stats.get("radar_n", 0))
	var sam_n := int(stats.get("sam_n", 0))
	var pct := int(stats.get("intercept_pct", 0))
	_execute_raid(n, radar_n, sam_n, pct)
	return ""


func diplo_reset_war(nid: String = "kronos") -> String:
	var n := _find_nation(nid)
	if n.is_empty() and not nations.is_empty():
		n = nations[nations.size() - 1]
	if n.is_empty():
		return "ไม่พบประเทศ"
	n["war"] = false
	n["attacked_us"] = false
	n["truce"] = 0
	diplo_events.append({"kind": "good", "msg": "ยกเลิกการจำลองโจมตี/หยุดสงครามกับ %s แล้ว" % n["name"]})
	return ""
