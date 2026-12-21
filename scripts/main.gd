extends Node3D
# ฉากหลัก: กล้อง, อินพุตสัมผัส, UI, และแสดงผลอาคารจากข้อมูลใน city.gd

const Defs = preload("res://scripts/defs.gd")
const City = preload("res://scripts/city.gd")
const LP = preload("res://scripts/lowpoly.gd")
const Sfx = preload("res://scripts/sfx.gd")

const DAY_LEN := 150.0   # วินาทีจริงต่อ 1 วันในเกม

const BendMat = preload("res://scripts/bendmat.gd")
var city := City.new()
var cam: Camera3D
var focus := Vector3(City.N * 0.5, 0, City.N * 0.5)
var dist := 32.0
var cur_tool := Defs.PAN
var nodes := {}              # index ช่อง -> Node3D
var cursor: MeshInstance3D
var cables := []             # สายไฟ/ท่อ/ปล่องลิฟต์ แยกตามชั้น
var layer := 1               # ชั้นที่กำลังดู/สร้าง: 0 ใต้ดิน, 1 พื้นดิน, 2 ฟ้า
var layer_roots := []
var tool_btns := {}
var ground_mi := [null, null, null, null, null]
var terrain_mi := [null, null, null, null, null]
var space_deco: Node3D            # ดาวเคราะห์โลกและดวงดาว (เห็นเฉพาะตอนดูชั้นอวกาศ)
var cat_btns := {}
var env: Environment
var sun: DirectionalLight3D
var window_on: BendMat
var window_off: BendMat
var plain_vc: StandardMaterial3D    # วัสดุไม่โค้ง (ดาวเคราะห์ ดวงดาว รูปย่อปุ่ม)
var curve_on := true
var day_t := 0.4             # 0..1 = 00:00..24:00
var night := 0.0
var ui_t := 0.0
var sfx := {}
var hum: AudioStreamPlayer
var crickets: AudioStreamPlayer
var stats_label: Label
var eco_bar: ProgressBar
var toast_panel: PanelContainer
var toast_label: Label
var mat_vc: BendMat
var warn_mats := {}
var pressing := false
var panning := false
var moved := 0.0
var last_cell := Vector2i(-1, -1)
var tick_timer := 0.0
var msg := ""
var msg_t := 0.0


func _ready() -> void:
	mat_vc = BendMat.make(true)
	plain_vc = StandardMaterial3D.new()
	plain_vc.vertex_color_use_as_albedo = true
	plain_vc.roughness = 1.0

	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#bfe3f5")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#d6defa")
	env.ambient_light_energy = 0.7
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -35, 0)
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 60.0
	add_child(sun)

	cam = Camera3D.new()
	cam.fov = 45.0
	cam.far = 320.0
	add_child(cam)
	_update_cam()

	for k in Defs.LAYERS:
		var root := Node3D.new()
		add_child(root)
		layer_roots.append(root)
		root.position.x = _layer_off(k)
		var cb := _mi()
		cb.material_override = mat_vc
		root.add_child(cb)
		cables.append(cb)
	focus.y = Defs.LAYER_Y[layer]
	focus.x += _layer_off(layer)

	# ฉากอวกาศ: โลกอยู่ใต้สถานี + ดวงดาวรอบด้าน
	space_deco = Node3D.new()
	add_child(space_deco)
	var earth := _mi()
	earth.mesh = LP.planet(90.0, 11)
	earth.material_override = plain_vc
	earth.position = Vector3(City.N * 0.5, Defs.LAYER_Y[4] - 112.0, City.N * 0.5)
	space_deco.add_child(earth)
	var star_mat := StandardMaterial3D.new()
	star_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	star_mat.vertex_color_use_as_albedo = true
	var star_mi := _mi()
	star_mi.mesh = LP.stars(260, 120.0, 5)
	star_mi.material_override = star_mat
	star_mi.position = Vector3(City.N * 0.5, Defs.LAYER_Y[4] + 10.0, City.N * 0.5)
	space_deco.add_child(star_mi)
	space_deco.visible = false

	cursor = _mi()
	var bm := BoxMesh.new()
	bm.size = Vector3(1, 0.12, 1)
	cursor.mesh = bm
	var cm: BendMat = BendMat.make(false, true, true, false, Color(1, 1, 1, 0.5))
	cursor.material_override = cm
	cursor.visible = false
	add_child(cursor)

	var wc := {"road": Color("#ff3b30"), "power": Color("#ffd60a"), "water": Color("#0a84ff"), "waste": Color("#8e5a2b")}
	for k in wc:
		warn_mats[k] = BendMat.make(false, true, false, false, wc[k])

	window_on = BendMat.make(false, false, false, false, Color(0.75, 0.85, 0.95))
	window_on.emission = Color(1.0, 0.85, 0.5)
	window_on.emission_energy_multiplier = 0.0
	window_off = BendMat.make(false, false, false, false, Color(0.28, 0.32, 0.42))

	_setup_audio()
	_build_ui()
	_apply_layer_view()
	city.tick()
	_refresh()
	_rebuild_world()
	_update_daynight()
	_build_menu()
	_make_thumbs()
	get_viewport().size_changed.connect(_on_view_resized)
	_apply_safe_area()


# ---------------------------------------------------------------- เสียง
func _mk_player(stream: AudioStream, db: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.volume_db = db
	add_child(p)
	return p


func _setup_audio() -> void:
	sfx["place"] = _mk_player(Sfx.tone(520.0, 400.0, 0.10, "sine", 0.6), -6.0)
	sfx["error"] = _mk_player(Sfx.tone(160.0, 110.0, 0.18, "square", 0.4), -10.0)
	sfx["bulldoze"] = _mk_player(Sfx.noise_burst(0.2, 0.7), -8.0)
	sfx["click"] = _mk_player(Sfx.tone(900.0, 900.0, 0.04, "sine", 0.5), -12.0)
	hum = _mk_player(Sfx.hum(), -42.0)
	crickets = _mk_player(Sfx.crickets(), -80.0)
	hum.play()
	crickets.play()


func _play(key: String, pitch: float = 1.0) -> void:
	var p: AudioStreamPlayer = sfx[key]
	p.pitch_scale = pitch * randf_range(0.95, 1.05)
	p.play()


# ---------------------------------------------------------------- กลางวัน/กลางคืน
func _update_daynight() -> void:
	var h := sin((day_t * 24.0 - 6.0) / 24.0 * TAU)   # 1 = เที่ยง, -1 = เที่ยงคืน
	var day_k := smoothstep(-0.15, 0.3, h)
	city.daylight = day_k   # โซลาร์เซลล์ผลิตไฟตามแสงแดด
	night = 1.0 - smoothstep(-0.15, 0.25, h)
	var dusk := clampf(1.0 - absf(h) / 0.3, 0.0, 1.0) * 0.5
	env.background_color = Color("#0f1730").lerp(Color("#bfe3f5"), day_k).lerp(Color("#f29a62"), dusk)
	env.ambient_light_color = Color("#4a5a9a").lerp(Color("#d6defa"), day_k)
	env.ambient_light_energy = lerpf(0.5, 0.7, day_k)
	sun.light_color = Color("#9fb4ff").lerp(Color("#fff2dc").lerp(Color("#ffb070"), dusk), day_k)
	sun.light_energy = lerpf(0.25, 1.1, day_k)
	var elev := lerpf(50.0, 8.0 + maxf(h, 0.0) * 57.0, smoothstep(0.0, 0.2, maxf(h, 0.0)))
	sun.rotation_degrees = Vector3(-elev, -35.0, 0.0)
	var under := layer == 0 or layer == 3
	if under and layer != 4:
		env.background_color = Color("#120f0d")
		env.ambient_light_color = Color("#9a8a78")
		env.ambient_light_energy = 0.85
		sun.light_energy = 0.3
	if layer == 4:
		env.background_color = Color("#03040a")
		env.ambient_light_color = Color("#8a9acb")
		env.ambient_light_energy = 0.75
		sun.light_color = Color("#fff6e8")
		sun.light_energy = 1.15
		sun.rotation_degrees = Vector3(-38.0, -50.0, 0.0)
		under = true
	window_on.emission_energy_multiplier = (1.0 if under else night) * 2.5
	crickets.volume_db = linear_to_db(maxf(0.0 if under else night * 0.5, 0.0001))
	var pop: float = city.stats.get("pop", 0)
	hum.volume_db = lerpf(-42.0, -26.0, clampf(pop / 80.0, 0.0, 1.0))


# ---------------------------------------------------------------- เซฟ/โหลด
const SAVE_NORMAL := "user://save.json"
const SAVE_SANDBOX := "user://save_sandbox.json"
var autosave_t := 0.0


func _save_path(sb: bool) -> String:
	return SAVE_SANDBOX if sb else SAVE_NORMAL


func _save_game(quiet: bool = false) -> void:
	if in_menu:
		return   # เมืองฉากหลังของเมนูต้องไม่ทับเซฟ
	var f := FileAccess.open(_save_path(city.sandbox), FileAccess.WRITE)
	if f == null:
		_toast("เซฟไม่สำเร็จ")
		return
	var d := city.to_dict()
	d["day_t"] = day_t
	d["disasters_on"] = disasters_on
	d["weird_on"] = weird_on
	f.store_string(JSON.stringify(d))
	f.close()
	if not quiet:
		_toast("บันทึกเกมแล้ว")


func _load_game(sb: bool = false) -> bool:
	if not FileAccess.file_exists(_save_path(sb)):
		return false
	var f := FileAccess.open(_save_path(sb), FileAccess.READ)
	if f == null:
		return false
	var data = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(data) != TYPE_DICTIONARY or not city.from_dict(data):
		return false
	day_t = clampf(float(data.get("day_t", 0.4)), 0.0, 1.0)
	disasters_on = bool(data.get("disasters_on", not city.sandbox))
	_sync_disaster_btn()
	weird_on = bool(data.get("weird_on", true))
	_sync_weird_btn()
	for i in City.CELLS:
		if city.type[i] != Defs.NONE:
			_spawn(city.type[i], i)
	city.tick()
	_refresh()
	_toast("โหลดเกมที่บันทึกไว้แล้ว")
	return true


func _sync_disaster_btn() -> void:
	if disaster_btn != null:
		disaster_btn.set_pressed_no_signal(not disasters_on)
		disaster_btn.text = "ภัยพิบัติ: เปิด" if disasters_on else "ภัยพิบัติ: ปิด"


func _new_game(sb: bool = false) -> void:
	for i in nodes:
		nodes[i].queue_free()
	nodes.clear()
	_clear_movers()
	_clear_hazards()
	pending = {}
	city = City.new()
	city.sandbox = sb
	if sb:
		city.money = Defs.SANDBOX_MONEY
	disasters_on = not sb
	_sync_disaster_btn()
	weird_on = true
	weird_t = 90.0
	_sync_weird_btn()
	city.tick()
	_rebuild_world()
	_refresh()
	_toast("Sandbox: เงินไม่จำกัด ไม่มีภัยพิบัติ (เปิดเองได้ที่ปุ่มมุมบน)" if sb else "เริ่มเมืองใหม่ เงินเริ่มต้น $%d" % int(city.money))


# ---------------------------------------------------------------- เหตุการณ์แปลกประหลาด (ดีและร้าย)
var weird_on := true
var weird_t := 150.0
var weird_plan := {}
var weird_apply_t := 0.0
var fx_anims: Array = []
var circle_nodes := {}
var mat_glow: BendMat
var mat_alpha: BendMat
var weird_btn: Button


func _fx_materials() -> void:
	if mat_glow != null:
		return
	mat_glow = BendMat.make(true, true)
	mat_alpha = BendMat.make(true, true, true, true)


func _fx_mesh(mesh: Mesh, mat: Material, parent: Node3D, pos: Vector3, shadow: bool = true) -> MeshInstance3D:
	_fx_materials()
	var m := _mi()
	if not shadow:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.mesh = mesh
	m.material_override = mat
	m.position = pos
	parent.add_child(m)
	return m


func _fx_add(n: Node3D, kind: String, dur: float, a: Vector3, b: Vector3, extra: Dictionary = {}) -> Dictionary:
	var e := {"n": n, "k": kind, "t": 0.0, "d": dur, "a": a, "b": b, "delay": 0.0, "phase": 0, "leave": false}
	for key in extra:
		e[key] = extra[key]
	fx_anims.append(e)
	return e


func _fx_free(e: Dictionary) -> void:
	if is_instance_valid(e["n"]):
		(e["n"] as Node).queue_free()
	fx_anims.erase(e)


func _boom(parent: Node3D, pos: Vector3, col: Color, size: float) -> void:
	var sm := SphereMesh.new()
	sm.radius = 0.5
	sm.height = 1.0
	sm.radial_segments = 8
	sm.rings = 4
	var mt: BendMat = BendMat.make(false, true, true, false, col)
	var m := _mi()
	m.mesh = sm
	m.material_override = mt
	m.position = pos
	parent.add_child(m)
	_fx_add(m, "boom", 0.8, pos, pos, {"s": size, "mat": mt, "col": col})


func _update_weird(delta: float) -> void:
	if not weird_plan.is_empty():
		weird_apply_t -= delta
		if weird_apply_t <= 0.0:
			var p := weird_plan
			weird_plan = {}
			_apply_weird(p)
		return
	if not weird_on or not pending.is_empty():
		return
	weird_t -= delta
	if weird_t <= 0.0:
		weird_t = randf_range(130.0, 240.0)
		if int(city.stats.get("pop", 0)) >= 10:
			_begin_weird(city.plan_weird(disasters_on))


func _force_weird() -> void:
	_play("click")
	if not weird_plan.is_empty():
		return
	_begin_weird(city.plan_weird(disasters_on))


func _sync_weird_btn() -> void:
	if weird_btn != null:
		weird_btn.set_pressed_no_signal(not weird_on)
		weird_btn.text = "แปลก: เปิด" if weird_on else "แปลก: ปิด"


# จุดอ้างอิงตามมุมกล้อง: [ฐานบนพื้น, ทิศขวา, ทิศไปข้างหน้า, ความสูงฐาน]
func _view_anchor() -> Array:
	var b := cam.transform.basis
	var right := Vector3(b.x.x, 0, b.x.z).normalized()
	var fwd := Vector3(-b.z.x, 0, -b.z.z).normalized()
	var base := Vector3(24.0, 0.0, 24.0)
	if layer == 1 or layer == 2 or layer == 4:
		base = Vector3(focus.x - _layer_off(layer), 0.0, focus.z)
	return [base, right, fwd, 8.0 if layer == 2 else (26.0 if layer == 4 else 0.0)]


func _begin_weird(plan: Dictionary) -> void:
	if plan.is_empty():
		_toast("ยังไม่มีเรื่องแปลกให้เกิด สร้างเมืองเพิ่มก่อน")
		return
	weird_plan = plan
	weird_apply_t = float(plan["delay"])
	var kind: String = plan["kind"]
	var par: Node3D = layer_roots[int(plan["layer"])]
	var i0: int = plan["i"]
	var where := ""
	if city.has_warning_center():
		where = " ที่%s (%d,%d)" % [Defs.LAYER_NAMES[plan["layer"]], plan["x"], plan["z"]]
	match kind:
		"meteor":
			weird_apply_t += 0.5
			_toast("เตือนภัย: ตรวจพบฝนอุกกาบาตพุ่งเข้าหา%sใน %d วินาที%s" % [Defs.LAYER_NAMES[plan["layer"]], int(plan["delay"]), where])
			_play("error")
			_flash(Color(1.0, 0.8, 0.1, 0.35), 0.6)
			var k := 0
			for p in plan["pts"]:
				var tgt := _cell_center(city.idx(p.x, p.y, p.z))
				var va := _view_anchor()
				var m := _fx_mesh(LP.meteor(), mat_glow, par, tgt + Vector3(0, 14, 0) + (va[1] as Vector3) * -6.0 + (va[2] as Vector3) * -2.0, false)
				var dir := (tgt - m.position).normalized()
				m.basis = Basis(Quaternion(Vector3.UP, -dir))
				_fx_add(m, "meteor", 1.3, m.position, tgt, {"p": par, "delay": maxf(0.0, float(plan["delay"]) - 1.3 + 0.12 * k)})
				k += 1
		"ufo":
			_toast("ท้องฟ้าส่องแสงประหลาด... มียานลึกลับกำลังลงมา!")
			_play("click", 0.5)
			var tgt2 := _cell_center(i0) + Vector3(0, 5.5, 0)
			var u := _fx_mesh(LP.ufo(), mat_glow, par, tgt2 + Vector3(-30, 8, -22))
			var bm := _fx_mesh(LP.beam(), mat_alpha, u, Vector3.ZERO, false)
			bm.visible = false
			_fx_add(u, "ufo", 3.0, u.position, tgt2, {"beam": bm, "exit": tgt2 + Vector3(34, 14, 24)})
		"kraken":
			weird_apply_t += 0.3
			_toast("เตือนภัย: น้ำใต้ทะเลปั่นป่วน มีบางอย่างกำลังโผล่ขึ้นมาที่ชั้นใต้น้ำ%s" % where)
			_play("error")
			_flash(Color(0.1, 0.1, 0.5, 0.4), 0.6)
			var base := _cell_center(i0)
			var t := _fx_mesh(LP.tentacles(), mat_vc, par, base + Vector3(0, -0.9, 0))
			t.scale = Vector3(1.4, 0.01, 1.4)
			_fx_add(t, "tent", 0.9, t.position, t.position, {})
		"solar":
			_toast("เตือนภัย: จุดดับบนดวงอาทิตย์ปะทุ! พายุสุริยะกำลังมาถึง")
			_play("error")
			_flash(Color(1.0, 0.5, 0.1, 0.4), 0.8)
		"comet":
			_toast("ผู้คนชี้ขึ้นฟ้า... มีดาวหางกำลังมา!")
		"aurora":
			_toast("ท้องฟ้าเริ่มเรืองแสงสีเขียว...")
		"whale":
			_toast("ได้ยินเสียงร้องประหลาดใต้ทะเล...")
		"discover":
			_toast("เครื่องสำรวจจับสัญญาณแปลกๆ ใต้ดิน...")
		"forest":
			_toast("พื้นดินสั่นไหวเบาๆ ต้นกล้างอกขึ้นมา...")
		"rain":
			_toast("เมฆก้อนแปลกๆ ลอยมาเหนือเมือง...")


func _apply_weird(plan: Dictionary) -> void:
	var kind: String = plan["kind"]
	var par: Node3D = layer_roots[int(plan["layer"])]
	var i0: int = plan["i"]
	var r := city.strike_weird(plan)
	_drop_destroyed()
	var base := _cell_center(i0)
	var col := Color(1, 1, 1, 0.4)
	match kind:
		"meteor":
			col = Color(1.0, 0.5, 0.1, 0.5)
			shake_t = 1.2
			_play("bulldoze")
		"ufo":
			col = Color(0.5, 1.0, 0.7, 0.35)
			for e in fx_anims:
				if e["k"] == "ufo":
					e["leave"] = true
			if plan["sub"] == "circle":
				var cm := _fx_mesh(LP.cropcircle(), mat_vc, par, base)
				circle_nodes[i0] = cm
			elif plan["sub"] == "abduct":
				col = Color(0.9, 0.3, 0.9, 0.45)
			_boom(par, base + Vector3(0, 1.0, 0), Color(0.6, 1.0, 0.8, 0.8), 2.4)
			_play("place", 1.5)
		"solar":
			col = Color(1.0, 0.45, 0.1, 0.5)
			_play("error", 0.7)
		"kraken":
			col = Color(0.1, 0.1, 0.4, 0.5)
			shake_t = 1.5
			for e in fx_anims:
				if e["k"] == "tent":
					e["leave"] = true
			_play("bulldoze", 0.7)
		"comet":
			col = Color(0.7, 0.9, 1.0, 0.3)
			var vc := _view_anchor()
			var from_p: Vector3 = (vc[0] as Vector3) + (vc[1] as Vector3) * -10.0 + (vc[2] as Vector3) * 2.0 + Vector3(0, float(vc[3]) + 6.0, 0)
			var to := (vc[0] as Vector3) + (vc[1] as Vector3) * 10.0 + (vc[2] as Vector3) * 4.0 + Vector3(0, float(vc[3]) + 4.0, 0)
			var cn := _fx_mesh(LP.comet(), mat_glow, layer_roots[1], from_p, false)
			cn.basis = Basis(Quaternion(Vector3.UP, -(to - from_p).normalized()))
			_fx_add(cn, "move", 24.0, cn.position, to, {})
			_play("place", 1.8)
		"aurora":
			col = Color(0.4, 1.0, 0.6, 0.3)
			_fx_materials()
			var am := mat_alpha.duplicate() as BendMat
			var vz := _view_anchor()
			var rgt: Vector3 = vz[1]
			var an := _fx_mesh(LP.aurora(), am, layer_roots[1], (vz[0] as Vector3) + (vz[2] as Vector3) * 7.0 + Vector3(0, float(vz[3]) + 2.5, 0), false)
			an.rotation.y = atan2(-rgt.z, rgt.x)
			an.scale = Vector3(0.8, 0.8, 0.8)
			_fx_add(an, "aurora", 90.0, an.position, an.position, {"mat": am})
			_play("place", 1.7)
		"whale":
			col = Color(0.5, 0.8, 1.0, 0.3)
			var z := randf_range(10.0, float(City.N) - 10.0)
			var w := _fx_mesh(LP.whale(), mat_vc, layer_roots[3], Vector3(-6, Defs.LAYER_Y[3] + 1.4, z))
			_fx_add(w, "move", 34.0, w.position, Vector3(City.N + 8.0, Defs.LAYER_Y[3] + 1.4, z + randf_range(-6.0, 6.0)), {"bob": true})
			_play("place", 0.6)
		"discover":
			col = Color(0.4, 0.9, 0.6, 0.35)
			_boom(par, base + Vector3(0, 0.6, 0), Color(0.5, 1.0, 0.6, 0.85), 3.0)
			_play("place", 1.3)
		"forest":
			col = Color(0.3, 0.9, 0.3, 0.35)
			_boom(par, base + Vector3(0, 0.6, 0), Color(0.4, 1.0, 0.4, 0.7), 4.5)
			_play("place", 1.2)
		"rain":
			col = Color(1.0, 0.9, 0.4, 0.3) if plan["sub"] == "gold" else Color(0.5, 0.7, 1.0, 0.3)
			for k in 34:
				var off := Vector3(randf_range(-4.0, 4.0), 0.3, randf_range(-4.0, 4.0))
				var pk := _fx_mesh(LP.pickup(plan["sub"]), mat_vc, par, base + off + Vector3(0, 14, 0))
				_fx_add(pk, "move", randf_range(0.9, 1.5), pk.position, base + off, {"delay": randf() * 1.2, "spin": randf_range(2.0, 6.0)})
			_play("place", 1.6)
	_flash(col, 1.0)
	city.tick(false)
	_refresh()
	_toast(r["msg"])


func _update_fx(delta: float) -> void:
	if not city.fx.has("circle") and not circle_nodes.is_empty():
		for i in circle_nodes:
			circle_nodes[i].queue_free()
		circle_nodes.clear()
	for e in fx_anims.duplicate():
		var n: Node3D = e["n"]
		if not is_instance_valid(n):
			fx_anims.erase(e)
			continue
		e["t"] += delta
		var t: float = e["t"] - float(e["delay"])
		if t < 0.0:
			n.visible = false
			continue
		n.visible = true
		var u := clampf(t / float(e["d"]), 0.0, 1.0)
		match e["k"]:
			"meteor":
				n.position = e["a"].lerp(e["b"], u)
				if u >= 1.0:
					_boom(e["p"], e["b"], Color(1.0, 0.6, 0.2, 0.9), 1.8)
					shake_t = maxf(shake_t, 0.4)
					_fx_free(e)
			"boom":
				n.scale = Vector3.ONE * lerpf(0.4, float(e["s"]), u)
				var mt: BendMat = e["mat"]
				var c: Color = e["col"]
				mt.albedo_color = Color(c.r, c.g, c.b, c.a * (1.0 - u))
				if u >= 1.0:
					_fx_free(e)
			"move":
				n.position = e["a"].lerp(e["b"], u)
				if e.get("bob", false):
					n.position.y += sin(t * 1.6) * 0.5
				if e.has("spin"):
					n.rotate_y(delta * float(e["spin"]))
				if u >= 1.0:
					_fx_free(e)
			"ufo":
				match int(e["phase"]):
					0:
						n.position = e["a"].lerp(e["b"], 1.0 - pow(1.0 - u, 2.0))
						n.rotate_y(delta * 2.0)
						if u >= 1.0:
							e["phase"] = 1
							e["t"] = 0.0
							(e["beam"] as Node3D).visible = true
					1:
						n.position = e["b"] + Vector3(0, sin(t * 2.5) * 0.18, 0)
						n.rotate_y(delta * 2.5)
						if e["leave"]:
							e["phase"] = 2
							e["t"] = 0.0
							e["a"] = n.position
							e["d"] = 2.2
							(e["beam"] as Node3D).visible = false
					_:
						n.position = e["a"].lerp(e["exit"], u * u)
						n.rotate_y(delta * 3.0)
						if u >= 1.0:
							_fx_free(e)
			"tent":
				match int(e["phase"]):
					0:
						n.scale.y = maxf(0.01, u)
						if u >= 1.0:
							e["phase"] = 1
							e["t"] = 0.0
					1:
						n.rotation.y = sin(t * 3.0) * 0.18
						n.scale.x = 1.4 + 0.08 * sin(t * 5.0)
						if e["leave"]:
							e["phase"] = 2
							e["t"] = 0.0
							e["d"] = 1.2
					_:
						n.scale.y = maxf(0.01, 1.0 - u)
						if u >= 1.0:
							_fx_free(e)
			"aurora":
				var am: BendMat = e["mat"]
				var fade := minf(1.0, minf(u * 20.0, (1.0 - u) * 20.0))
				am.albedo_color = Color(1, 1, 1, (0.65 + 0.35 * sin(t * 1.3)) * fade)
				n.position.x = float(e["a"].x) + sin(t * 0.25) * 3.0
				if u >= 1.0:
					_fx_free(e)


# ชั้นใต้ดินกับใต้น้ำแสดงพร้อมกัน: ช่องไหนอยู่ใต้ผืนน้ำเป็นชั้นใต้น้ำ นอกนั้นเป็นชั้นใต้ดิน
func _eff_layer(c: Vector2i) -> int:
	if (layer == 0 or layer == 3) and city.inb(c.x, c.y):
		return 3 if city.terrain[city.idx(c.x, c.y, 1)] == Defs.T_WATER else 0
	return layer


func _price_layer(t: int) -> int:
	if layer == 0 or layer == 3:
		return 0 if Defs.LAYER_ALLOWED[0].has(t) else 3
	return layer


func _repair_layers() -> Array:
	return [0, 3] if (layer == 0 or layer == 3) else [layer]


# อวกาศ: ทางเดินเป็นท่อแคปซูลปิด (ชั้นฟ้าเป็นทางเดินลอยฟ้ามีราวกันตก)
func _enclosed(k: int) -> bool:
	return k == 4


# ท่อแคปซูลทางเดินบนสถานีอวกาศ/ชั้นฟ้า: เชื่อมไปยังทางเดินและอาคารที่อยู่ติดกัน
func _capsule_mask(i: int) -> int:
	var x := city.lx(i)
	var z := city.lz(i)
	var m := 0
	var offs := [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
	for d in 4:
		var nx: int = x + offs[d].x
		var nz: int = z + offs[d].y
		if not city.inb(nx, nz):
			continue
		var t2 := city.type[city.idx(nx, nz, city.lk(i))]
		if t2 != Defs.NONE and t2 != Defs.POLE and t2 != Defs.PIPE:
			m |= 1 << d
	return m


func _capsule_mesh(mask: int, layer: int = 4) -> ArrayMesh:
	var key := ("cap" if layer == 4 else "skw") + str(mask)
	if not mesh_cache.has(key):
		mesh_cache[key] = LP.capsule(mask) if layer == 4 else LP.skywalk(mask)
	return mesh_cache[key]


# ---------------------------------------------------------------- ยานอวกาศรับส่ง (บินระหว่างท่า ข้ามชั้นได้)
var shuttles := []


func _sync_shuttles() -> void:
	var ports := _active_ports()
	var want := 0 if ports.size() < 2 else mini(6, ports.size() + 1)
	while shuttles.size() > want:
		var old = shuttles.pop_back()
		old["n"].queue_free()
	while shuttles.size() < want:
		var mi := _mi()
		if not mesh_cache.has("shuttle"):
			mesh_cache["shuttle"] = LP.shuttle()
		mi.mesh = mesh_cache["shuttle"]
		mi.material_override = mat_vc
		mi.scale = Vector3.ONE * 1.5
		add_child(mi)
		var a: int = ports[randi() % ports.size()]
		shuttles.append({"n": mi, "a": a, "b": a, "t": 1.0, "dur": 6.0})


func _active_ports() -> Array:
	var ports := []
	for i in nodes:
		if city.type[i] == Defs.SHUTTLEPORT and city.active[i]:
			ports.append(i)
	return ports


func _update_shuttles(delta: float) -> void:
	if shuttles.is_empty():
		return
	for s in shuttles:
		var n: Node3D = s["n"]
		if s["t"] >= 1.0 or city.type[s["a"]] != Defs.SHUTTLEPORT or city.type[s["b"]] != Defs.SHUTTLEPORT:
			var ports := _active_ports()
			if ports.size() < 2:
				n.visible = false
				continue
			n.visible = true
			var a: int = s["b"] if city.type[s["b"]] == Defs.SHUTTLEPORT else ports[randi() % ports.size()]
			var b: int = ports[randi() % ports.size()]
			var tries := 0
			while b == a and tries < 8:
				b = ports[randi() % ports.size()]
				tries += 1
			s["a"] = a
			s["b"] = b
			s["t"] = 0.0
			s["dur"] = 4.0 + (_cell_center(a) - _cell_center(b)).length() / 7.0
		s["t"] += delta / s["dur"]
		var t := clampf(s["t"], 0.0, 1.0)
		var pa := _cell_center(s["a"]) + Vector3(0, 0.45, 0)
		var pb := _cell_center(s["b"]) + Vector3(0, 0.45, 0)
		var arc := clampf((pa - pb).length() * 0.12, 1.5, 6.0)
		var e := t * t * (3.0 - 2.0 * t)
		var pos := pa.lerp(pb, e) + Vector3(0, sin(PI * e) * arc, 0)
		var ahead := clampf(t + 0.02, 0.0, 1.0)
		var e2 := ahead * ahead * (3.0 - 2.0 * ahead)
		var pos2 := pa.lerp(pb, e2) + Vector3(0, sin(PI * e2) * arc, 0)
		n.position = pos
		if pos2.distance_to(pos) > 0.001:
			n.look_at(n.position + (pos2 - pos), Vector3.UP)
			n.rotate_object_local(Vector3.UP, PI)   # หัวยานชี้ไปทิศ +z ของโมเดล


# ---------------------------------------------------------------- เรือในทะเล
var ships: Array = []
var ship_sync_t := 0.0
const SHIP_MAX := 12
const SHIP_SPEED := 1.5


func _water_cell(c: Vector2i) -> bool:
	if not city.inb(c.x, c.y):
		return false
	var i := city.idx(c.x, c.y, 1)
	return city.terrain[i] == Defs.T_WATER and (city.type[i] == Defs.NONE or city.type[i] == Defs.PORT)


# เส้นทางเรือทางน้ำ: หาช่องน้ำที่ไปถึงได้ไกลๆ จากจุดเริ่ม แล้วย้อนกลับเป็นรายการช่อง
func _ship_path(start: Vector2i, maxd: int) -> Array:
	var prev := {start: start}
	var dist := {start: 0}
	var q := [start]
	var qi := 0
	var far: Array = []
	while qi < q.size():
		var c: Vector2i = q[qi]
		qi += 1
		var d: int = dist[c]
		if d >= 6:
			far.append(c)
		if d >= maxd:
			continue
		for dv in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + dv
			if prev.has(n) or not _water_cell(n):
				continue
			prev[n] = c
			dist[n] = d + 1
			q.append(n)
	if far.is_empty():
		return []
	var goal: Vector2i = far[randi() % far.size()]
	var path := [goal]
	var cur: Vector2i = goal
	while cur != start:
		cur = prev[cur]
		path.append(cur)
	path.reverse()
	return path


func _ship_start(i: int) -> Vector2i:
	var c := Vector2i(city.lx(i), city.lz(i))
	if _water_cell(c):
		return c
	for r in [1, 2]:
		for dz in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var n := c + Vector2i(dx, dz)
				if _water_cell(n):
					return n
	return Vector2i(-1, -1)


func _clear_ships() -> void:
	for sh in ships:
		if is_instance_valid(sh["n"]):
			(sh["n"] as Node).queue_free()
	ships.clear()


func _sync_ships() -> void:
	# ลบเรือที่ท่าเรือ/ท่าประมงหายไปแล้ว
	for sh in ships.duplicate():
		var ht: int = city.type[sh["home"]]
		if ht != sh["ht"]:
			if is_instance_valid(sh["n"]):
				(sh["n"] as Node).queue_free()
			ships.erase(sh)
	var have := {}
	for sh in ships:
		have[sh["home"]] = true
	for i in range(City.NN, City.NN * 2):
		if ships.size() >= SHIP_MAX:
			break
		var t: int = city.type[i]
		if (t != Defs.PORT and t != Defs.FISHERY) or have.has(i):
			continue
		var st := _ship_start(i)
		if st.x < 0:
			continue
		var path := _ship_path(st, 40 if t == Defs.PORT else 14)
		if path.is_empty():
			continue
		var m := _mi()
		m.mesh = LP.ship() if t == Defs.PORT else LP.boat()
		m.material_override = mat_vc
		layer_roots[1].add_child(m)
		m.position = Vector3(st.x + 0.5, Defs.LAYER_Y[1] + 0.08, st.y + 0.5)
		ships.append({"n": m, "home": i, "ht": t, "start": st, "path": path, "s": 0.0, "dir": 1, "wait": randf() * 2.0, "yaw": 0.0})


func _update_ships(delta: float) -> void:
	if in_menu:
		return
	ship_sync_t -= delta
	if ship_sync_t <= 0.0:
		ship_sync_t = 2.5
		_sync_ships()
	var tm := Time.get_ticks_msec() / 1000.0
	for sh in ships:
		var n: Node3D = sh["n"]
		if not is_instance_valid(n):
			continue
		if float(sh["wait"]) > 0.0:
			sh["wait"] = float(sh["wait"]) - delta
			continue
		var path: Array = sh["path"]
		var s: float = sh["s"] + float(sh["dir"]) * SHIP_SPEED * delta / (1.0 if sh["ht"] == Defs.PORT else 1.4)
		if s >= float(path.size() - 1):
			s = float(path.size() - 1)
			sh["dir"] = -1
			sh["wait"] = 1.5
		elif s <= 0.0:
			s = 0.0
			sh["dir"] = 1
			sh["wait"] = 1.5
			var np := _ship_path(sh["start"], 40 if sh["ht"] == Defs.PORT else 14)
			if not np.is_empty():
				sh["path"] = np
				path = np
		sh["s"] = s
		var a := clampi(int(floor(s)), 0, path.size() - 1)
		var b := clampi(a + 1, 0, path.size() - 1)
		var ca: Vector2i = path[a]
		var cb: Vector2i = path[b]
		var f := s - float(a)
		var pos := Vector2(ca.x, ca.y).lerp(Vector2(cb.x, cb.y), f) + Vector2(0.5, 0.5)
		n.position = Vector3(pos.x, Defs.LAYER_Y[1] + 0.08 + sin(tm * 2.0 + float(int(sh["home"]) % 7)) * 0.02, pos.y)
		var d := Vector2(cb.x - ca.x, cb.y - ca.y) * float(sh["dir"])
		if d.length() > 0.01:
			sh["yaw"] = lerp_angle(float(sh["yaw"]), atan2(-d.y, d.x), minf(1.0, delta * 5.0))
			n.rotation.y = sh["yaw"]


# ---------------------------------------------------------------- จอพับ / หลายขนาดจอ
# พับ-กางจอ (Z Fold): แอปไม่ถูกสร้างใหม่ ขนาด viewport เปลี่ยน UI ยึดมุมจึงจัดใหม่เอง
func _on_view_resized() -> void:
	touches.clear()
	pinching = false
	_apply_safe_area()


# เว้นขอบตามกล้องหน้า/รอยบากของจอ (เฉพาะ Android)
func _apply_safe_area() -> void:
	if ui_root == null:
		return
	var l := 0.0
	var t := 0.0
	var r := 0.0
	var b := 0.0
	if OS.get_name() == "Android":
		var win := DisplayServer.window_get_size()
		var safe := DisplayServer.get_display_safe_area()
		var vs := get_viewport().get_visible_rect().size
		if win.x > 0 and win.y > 0 and safe.size.x > 0:
			var sx := vs.x / float(win.x)
			var sy := vs.y / float(win.y)
			l = maxf(0.0, safe.position.x) * sx
			t = maxf(0.0, safe.position.y) * sy
			r = maxf(0.0, win.x - safe.end.x) * sx
			b = maxf(0.0, win.y - safe.end.y) * sy
	ui_root.offset_left = l
	ui_root.offset_top = t
	ui_root.offset_right = -r
	ui_root.offset_bottom = -b


# ---------------------------------------------------------------- เควสต์และทักษะ
var quest_open := false
var ui_root: Control
var quest_root: Control
var quest_list: VBoxContainer
var quest_title: Label
var tracker_panel: PanelContainer
var tracker_label: Label


func _drain_quests() -> void:
	if city.quest_events.is_empty():
		return
	var evs: Array = city.quest_events.duplicate()
	city.quest_events.clear()
	var txt := "\n".join(evs.slice(0, 3))
	if evs.size() > 3:
		txt += "\nและอีก %d เควสต์" % (evs.size() - 3)
	_play("place", 1.6)
	_toast(txt)


func _update_locks() -> void:
	var sk := int(city.stats.get("skill", 0.0))
	for t in tool_btns:
		if not Defs.INFO.has(t):
			continue
		var b: Button = tool_btns[t]
		var need := int(Defs.INFO[t].get("skill", 0))
		var locked := need > 0 and not city.sandbox and sk < need
		b.modulate = Color(1, 1, 1, 0.5) if locked else Color.WHITE
		if locked:
			_set_tool_text(b, str(Defs.INFO[t]["name"]), "ทักษะ %d" % need)
		else:
			_set_tool_text(b, str(Defs.INFO[t]["name"]), "$%d" % int(round(city.cost_at(t, _price_layer(t)))))


func _quest_progress_text(q: Dictionary) -> String:
	var v := float(city.quest_vals.get(q["m"], 0.0))
	return "%d/%d" % [int(minf(v, float(q["t"]))), int(q["t"])]


func _update_tracker() -> void:
	if tracker_label == null:
		return
	var nxt := city.quest_next(1)
	if nxt.is_empty():
		tracker_label.text = "เควสต์ครบทุกข้อแล้ว!"
	else:
		var qc := city.quest_counts()
		var q: Dictionary = nxt[0]
		tracker_label.text = "%s %s\nสำเร็จ %d/%d ข้อ" % [q["name"], _quest_progress_text(q), qc.x, qc.y]


var quest_filter := -1
var quest_hide_done := false
var quest_filter_btns: Array = []


func _build_quest_panel() -> void:
	var cl := CanvasLayer.new()
	cl.layer = 15
	add_child(cl)
	quest_root = Control.new()
	quest_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	quest_root.mouse_filter = Control.MOUSE_FILTER_STOP
	quest_root.visible = false
	cl.add_child(quest_root)
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.6)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	quest_root.add_child(shade)
	var pc := PanelContainer.new()
	pc.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	pc.offset_left = -430.0
	pc.offset_right = 430.0
	pc.offset_top = -350.0
	pc.offset_bottom = 350.0
	quest_root.add_child(pc)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	pc.add_child(v)
	quest_title = Label.new()
	quest_title.add_theme_font_size_override("font_size", 32)
	quest_title.add_theme_color_override("font_color", Color("#ffd98a"))
	v.add_child(quest_title)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	v.add_child(grid)
	var fgroup := ButtonGroup.new()
	quest_filter_btns.clear()
	var names := ["ทั้งหมด"]
	names.append_array(Defs.QUEST_CATS)
	for j in names.size():
		var fb := _big_button(names[j], Vector2(200, 46), 22)
		fb.toggle_mode = true
		fb.button_group = fgroup
		fb.button_pressed = (j == 0)
		fb.pressed.connect(_set_quest_filter.bind(j - 1))
		grid.add_child(fb)
		quest_filter_btns.append(fb)
	var hide := CheckButton.new()
	hide.text = "ซ่อนเควสต์ที่สำเร็จแล้ว"
	hide.add_theme_font_size_override("font_size", 22)
	hide.toggled.connect(_on_hide_done)
	v.add_child(hide)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(820, 370)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	quest_list = VBoxContainer.new()
	quest_list.custom_minimum_size = Vector2(800, 0)
	quest_list.add_theme_constant_override("separation", 4)
	sc.add_child(quest_list)
	var close := _big_button("ปิด", Vector2(820, 56), 28)
	close.pressed.connect(_close_quests)
	v.add_child(close)


func _set_quest_filter(c: int) -> void:
	quest_filter = c
	_fill_quests()


func _on_hide_done(on: bool) -> void:
	quest_hide_done = on
	_fill_quests()


func _fill_quests() -> void:
	for c in quest_list.get_children():
		c.queue_free()
	var qc := city.quest_counts()
	quest_title.text = "เควสต์และเป้าหมาย  สำเร็จ %d/%d" % [qc.x, qc.y]
	var shown := 0
	for cat in Defs.QUEST_CATS.size():
		if quest_filter >= 0 and quest_filter != cat:
			continue
		var head: Label = null
		# ยังไม่สำเร็จขึ้นก่อน เรียงตามความคืบหน้า แล้วตามด้วยที่สำเร็จแล้ว
		var open_list := []
		var done_list := []
		for q in Defs.QUESTS:
			if int(q["cat"]) != cat or not Defs.quest_ok(q, city.sandbox):
				continue
			if city.quests_done.has(q["id"]):
				done_list.append(q)
			else:
				open_list.append(q)
		open_list.sort_custom(func(x, y):
			var rx: float = city.quest_ratio(x)
			var ry: float = city.quest_ratio(y)
			if absf(rx - ry) > 0.0001:
				return rx > ry
			return float(x["t"]) < float(y["t"]))
		var rows := open_list
		if not quest_hide_done:
			rows = open_list + done_list
		if rows.is_empty():
			continue
		head = Label.new()
		head.text = "%s  (%d/%d)" % [Defs.QUEST_CATS[cat], done_list.size(), open_list.size() + done_list.size()]
		head.add_theme_font_size_override("font_size", 26)
		head.add_theme_color_override("font_color", Color("#8fd3ff"))
		quest_list.add_child(head)
		for q in rows:
			var done: bool = city.quests_done.has(q["id"])
			var l := Label.new()
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.custom_minimum_size = Vector2(780, 0)
			l.add_theme_font_size_override("font_size", 22)
			var reward := "ไม่มีรางวัล" if city.sandbox else "$%d" % int(q["r"])
			if done:
				l.text = "✓ %s  %s  (%s)" % [q["name"], q["desc"], reward]
				l.add_theme_color_override("font_color", Color(0.55, 0.9, 0.6))
			else:
				l.text = "○ %s  %s  [%s]  (%s)" % [q["name"], q["desc"], _quest_progress_text(q), reward]
			quest_list.add_child(l)
			shown += 1
	if shown == 0:
		var e := Label.new()
		e.text = "ไม่มีเควสต์ในหมวดนี้"
		quest_list.add_child(e)


func _open_quests() -> void:
	_play("click")
	if quest_root == null:
		_build_quest_panel()
	_fill_quests()
	quest_open = true
	touches.clear()
	pinching = false
	quest_root.visible = true


func _close_quests() -> void:
	_play("click")
	quest_open = false
	quest_root.visible = false


# ---------------------------------------------------------------- เมนูเริ่มเกม
var in_menu := true
var menu_from_game := false
var menu_root: Control
var menu_buttons := {}
var menu_info: Label
var menu_confirm := ""
var menu_confirm_t := 0.0


func _build_menu() -> void:
	var layer_ui := CanvasLayer.new()
	layer_ui.layer = 20
	add_child(layer_ui)
	menu_root = Control.new()
	menu_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu_root.mouse_filter = Control.MOUSE_FILTER_STOP
	layer_ui.add_child(menu_root)
	var shade := ColorRect.new()
	shade.color = Color(0.04, 0.07, 0.13, 0.78)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu_root.add_child(shade)
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	box.custom_minimum_size = Vector2(620, 0)
	box.offset_left = -310.0
	box.offset_right = 310.0
	box.offset_top = -330.0
	box.offset_bottom = 330.0
	box.add_theme_constant_override("separation", 12)
	menu_root.add_child(box)
	var title := Label.new()
	title.text = "STRATOPOLIS"
	title.add_theme_font_size_override("font_size", 64)
	title.add_theme_color_override("font_color", Color("#ffd98a"))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var sub := Label.new()
	sub.text = "นครห้าชั้น"
	sub.add_theme_font_size_override("font_size", 38)
	sub.add_theme_color_override("font_color", Color("#ffe9b8"))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(sub)
	var tag := Label.new()
	tag.text = "อวกาศ / ฟ้า / พื้นดิน / ใต้ดิน / ใต้น้ำ  บนโลกใบเดียว"
	tag.add_theme_font_size_override("font_size", 26)
	tag.add_theme_color_override("font_color", Color(0.85, 0.9, 1.0))
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(tag)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 10)
	box.add_child(gap)
	for def in [["back", "กลับเข้าเกม"], ["cont_n", "เล่นต่อ: เมืองปกติ"], ["cont_s", "เล่นต่อ: Sandbox"], ["new_n", "เมืองใหม่: โหมดปกติ"], ["new_s", "เมืองใหม่: Sandbox อิสระ"]]:
		var b := _big_button(def[1], Vector2(620, 86), 34)
		b.pressed.connect(_menu_press.bind(def[0]))
		box.add_child(b)
		menu_buttons[def[0]] = b
	menu_info = Label.new()
	menu_info.add_theme_font_size_override("font_size", 22)
	menu_info.add_theme_color_override("font_color", Color(0.8, 0.85, 0.95))
	menu_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	menu_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	menu_info.custom_minimum_size = Vector2(620, 0)
	menu_info.text = "โหมดปกติ: เงินเริ่มต้น $5000 มีภัยพิบัติและประกัน\nSandbox อิสระ: เงินไม่จำกัด สร้างได้เต็มที่ ไม่มีภัยพิบัติ (เปิดเองได้)"
	box.add_child(menu_info)
	_menu_refresh()


func _menu_refresh() -> void:
	var has_n := FileAccess.file_exists(SAVE_NORMAL)
	var has_s := FileAccess.file_exists(SAVE_SANDBOX)
	menu_buttons["back"].visible = menu_from_game
	menu_buttons["cont_n"].disabled = not has_n
	menu_buttons["cont_s"].disabled = not has_s
	menu_buttons["cont_n"].text = "เล่นต่อ: เมืองปกติ" if has_n else "เล่นต่อ: เมืองปกติ (ไม่มีเซฟ)"
	menu_buttons["cont_s"].text = "เล่นต่อ: Sandbox" if has_s else "เล่นต่อ: Sandbox (ไม่มีเซฟ)"
	menu_buttons["new_n"].text = "แตะอีกครั้ง: ทับเซฟปกติเดิม" if menu_confirm == "new_n" else "เมืองใหม่: โหมดปกติ"
	menu_buttons["new_s"].text = "แตะอีกครั้ง: ทับเซฟ Sandbox เดิม" if menu_confirm == "new_s" else "เมืองใหม่: Sandbox อิสระ"


func _open_menu() -> void:
	_save_game(true)
	in_menu = true
	menu_from_game = true
	menu_confirm = ""
	touches.clear()
	pinching = false
	_menu_refresh()
	menu_root.visible = true


func _close_menu() -> void:
	in_menu = false
	menu_root.visible = false
	autosave_t = 0.0
	tick_timer = 0.0
	_refresh()


func _menu_press(which: String) -> void:
	_play("click")
	match which:
		"back":
			_close_menu()
		"cont_n", "cont_s":
			var sb := which == "cont_s"
			_reset_scene()
			city = City.new()
			if _load_game(sb):
				_rebuild_world()
				_close_menu()
				_toast("Sandbox: เงินไม่จำกัด" if sb else "โหลดเมืองปกติแล้ว")
			else:
				_new_game(sb)
				_close_menu()
		"new_n", "new_s":
			var sb2 := which == "new_s"
			var exists := FileAccess.file_exists(SAVE_SANDBOX if sb2 else SAVE_NORMAL)
			if exists and menu_confirm != which:
				menu_confirm = which
				menu_confirm_t = 3.0
				_menu_refresh()
				return
			menu_confirm = ""
			_new_game(sb2)
			_close_menu()
			_save_game(true)


func _reset_scene() -> void:
	for i in nodes:
		nodes[i].queue_free()
	nodes.clear()
	_clear_movers()
	_clear_hazards()
	pending = {}


# ---------------------------------------------------------------- ภูมิประเทศ
func _layer_slice(k: int) -> PackedByteArray:
	return city.terrain.slice(k * City.NN, (k + 1) * City.NN)


func _rebuild_world() -> void:
	for k in Defs.LAYERS:
		if ground_mi[k] != null:
			(ground_mi[k] as Node).queue_free()
		var g := _mi()
		g.mesh = LP.ground(City.N, k, _layer_slice(k))
		g.material_override = mat_vc
		g.position.y = Defs.LAYER_Y[k]
		layer_roots[k].add_child(g)
		ground_mi[k] = g
		_rebuild_terrain(k)
	city.terrain_dirty = false


func _rebuild_terrain(k: int) -> void:
	if terrain_mi[k] != null:
		(terrain_mi[k] as Node).queue_free()
		terrain_mi[k] = null
	var types := city.type.slice(k * City.NN, (k + 1) * City.NN)
	var mesh := LP.terrain_mesh(_layer_slice(k), types, City.N, k, city.planted.slice(k * City.NN, (k + 1) * City.NN))
	if mesh == null:
		return
	var mi := _mi()
	mi.mesh = mesh
	mi.material_override = mat_vc
	mi.position.y = Defs.LAYER_Y[k]
	if mesh.get_surface_count() > 1:
		mi.set_surface_override_material(1, window_on)   # ผลึกแร่เรืองแสง
	layer_roots[k].add_child(mi)
	terrain_mi[k] = mi


func _flush_terrain() -> void:
	if not city.terrain_dirty:
		return
	city.terrain_dirty = false
	var mask: int = city.terrain_dirty_mask
	city.terrain_dirty_mask = 0
	for k in Defs.LAYERS:
		if (mask & (1 << k)) != 0:
			_rebuild_terrain(k)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		_save_game(true)


# ---------------------------------------------------------------- ผู้คนและยานพาหนะ
# car = รถยนต์ (ตามปริมาณจราจร), bus = รถบัส (ตามประชากร), truck = รถบรรทุก (ตามโรงงานที่ผลิต),
# ped = คนเดินริมถนน (ตามประชากร), train = รถไฟฟ้าวิ่งบนราง/สถานี
var movers := {"car": [], "bus": [], "truck": [], "train": [], "maglev": [], "pod": [], "hauler": []}
var peds := []   # คนเดินไปทำงาน: บ้าน -> ถนน -> ร้าน/โรงงาน ตามเวลา
var mesh_cache := {}
const SPEED := {"car": 1.6, "bus": 1.2, "truck": 1.1, "train": 2.4, "maglev": 5.0, "pod": 2.0, "hauler": 1.3}
const PED_SPEED := 1.0
const LANE := {"car": 0.18, "bus": 0.18, "truck": 0.18, "train": 0.0, "maglev": 0.0, "pod": 0.08, "hauler": 0.08}
const LIFT_H := {"car": 0.06, "bus": 0.06, "truck": 0.06, "train": 0.08, "maglev": 0.37, "pod": 0.09, "hauler": 0.06}


func _mover_mesh(kind: String) -> ArrayMesh:
	var key := kind
	if kind == "car" or kind == "pod":
		key += str(randi() % 8)
	if not mesh_cache.has(key):
		var col := Color.from_hsv(randf(), 0.55, 0.95)
		match kind:
			"car": mesh_cache[key] = LP.car(col)
			"bus": mesh_cache[key] = LP.bus()
			"truck": mesh_cache[key] = LP.truck()
			"maglev": mesh_cache[key] = LP.maglev()
			"pod": mesh_cache[key] = LP.pod(Color.from_hsv(randf_range(0.5, 0.9), 0.45, 0.95))
			"hauler": mesh_cache[key] = LP.hauler()
			_: mesh_cache[key] = LP.train()
	return mesh_cache[key]


func _clear_movers() -> void:
	for p in peds:
		p["n"].queue_free()
	peds.clear()
	for kind in movers:
		for m in movers[kind]:
			m["n"].queue_free()
		movers[kind].clear()
	for s in shuttles:
		s["n"].queue_free()
	shuttles.clear()


func _mv_ok(kind: String, i: int) -> bool:
	var t := city.type[i]
	if kind == "train":
		return t == Defs.TRACK or t == Defs.STATION
	if kind == "maglev":
		return t == Defs.MTRACK or t == Defs.MSTATION
	if kind == "pod" or kind == "hauler":
		return Defs.is_road(t) and _enclosed(city.lk(i))   # ยานบนสถานีอวกาศวิ่งเฉพาะทางเดินในอวกาศ
	return Defs.is_road(t) and not _enclosed(city.lk(i))


func _mv_nbrs(kind: String, i: int) -> Array:
	var r := []
	for nb in city._neighbors(i):
		if _mv_ok(kind, nb):
			r.append(nb)
	return r


func _sync_movers() -> void:
	var roads := []
	var sroads := []
	var space_pop := 0
	var space_work := 0
	var tracks := []
	var mtracks := []
	var total := 0
	var stations := 0
	var mstations := 0
	for i in nodes:
		var t := city.type[i]
		if Defs.is_road(t) and _enclosed(city.lk(i)):
			sroads.append(i)
		elif Defs.is_road(t):
			roads.append(i)
			total += city.traffic[i]
		elif t == Defs.SPACEHAB and city.active[i]:
			space_pop += 1
		elif (t == Defs.ASTEROIDMINE or t == Defs.LAUNCHPAD) and city.active[i]:
			space_work += 1
		elif t == Defs.TRACK or t == Defs.STATION:
			tracks.append(i)
			if t == Defs.STATION:
				stations += 1
		elif t == Defs.MTRACK or t == Defs.MSTATION:
			mtracks.append(i)
			if t == Defs.MSTATION:
				mstations += 1
	var pop: int = city.stats.get("pop", 0)
	var want := {"car": 0, "bus": 0, "truck": 0, "train": 0, "maglev": 0, "pod": 0, "hauler": 0}
	if not sroads.is_empty():
		want["pod"] = mini(14, 2 + space_pop * 2)
		want["hauler"] = mini(5, space_work * 2)
	if not roads.is_empty():
		want["car"] = mini(40, total / 2)
		want["bus"] = mini(5, pop / 40)
		want["truck"] = mini(8, int(city.stats.get("trade_n", 0)))
	if not tracks.is_empty() and city.stats.get("metro_cap", 0.0) > 0.0:
		want["train"] = mini(4, stations / 2)
	if not mtracks.is_empty() and city.stats.get("maglev_cap", 0.0) > 0.0:
		want["maglev"] = mini(3, mstations / 2)
	for kind in movers:
		var list: Array = movers[kind]
		while list.size() > want[kind]:
			var m = list.pop_back()
			m["n"].queue_free()
		var pool: Array = roads
		if kind == "pod" or kind == "hauler":
			pool = sroads
		elif kind == "train":
			pool = tracks
		elif kind == "maglev":
			pool = mtracks
		while list.size() < want[kind] and not pool.is_empty():
			var start: int = pool[randi() % pool.size()]
			var mi := _mi()
			mi.mesh = _mover_mesh(kind)
			mi.material_override = mat_vc
			layer_roots[city.lk(start)].add_child(mi)
			list.append({"n": mi, "from": start, "to": start, "prev": -1, "t": 1.0, "lane": LANE[kind], "ph": randf() * TAU})


func _update_movers(delta: float) -> void:
	for kind in movers:
		var list: Array = movers[kind]
		for m in list.duplicate():
			if not _mv_ok(kind, m["from"]):
				m["n"].queue_free()
				list.erase(m)
				continue
			var spd: float = SPEED[kind]
			if kind == "car" or kind == "bus" or kind == "truck" or kind == "pod" or kind == "hauler":
				var load_f := float(city.traffic[m["to"]]) / Defs.road_cap(city.type[m["to"]])
				spd /= (1.0 + maxf(0.0, load_f - 1.0))
				if kind == "car" or kind == "bus" or kind == "truck":
					spd *= Defs.road_speed(city.type[m["to"]])
			m["t"] += delta * spd
			m["ph"] += delta * 9.0
			while m["t"] >= 1.0:
				m["t"] -= 1.0
				m["prev"] = m["from"]
				m["from"] = m["to"]
				var opts := _mv_nbrs(kind, m["from"])
				var fwd := opts.filter(func(o): return o != m["prev"])
				if not fwd.is_empty():
					opts = fwd
				m["to"] = m["from"] if opts.is_empty() else opts[randi() % opts.size()]
			if not _mv_ok(kind, m["to"]):
				m["to"] = m["from"]
			var a := _cell_center(m["from"]) + Vector3(0, Defs.road_h(city.type[m["from"]]), 0)
			var b := _cell_center(m["to"]) + Vector3(0, Defs.road_h(city.type[m["to"]]), 0)
			var dir := b - a
			dir.y = 0.0
			var n: Node3D = m["n"]
			var h: float = LIFT_H[kind]
			if dir.length() > 0.01:
				var lane_v := Vector3(-dir.z, 0, dir.x) * float(m["lane"])
				n.position = a.lerp(b, m["t"]) + lane_v + Vector3(0, h, 0)
				n.rotation.y = atan2(dir.x, dir.z)
			else:
				n.position = a + Vector3(0, h, 0)


func _is_workplace(t: int) -> bool:
	return city.is_shopish(t) or city.is_hub(t) or city.is_producer(t) or city.is_tourist(t) or t == Defs.FACTORY


# เส้นทางเดินจากบ้านไปร้าน/โรงงานที่ใกล้สุด (เดินตามถนนชั้นเดียวกัน) คืน {} ถ้าไปไม่ถึง
func _commute_path(h: int, work_adj: Dictionary) -> Dictionary:
	var parent := {}
	var q := []
	for nb in city._neighbors(h):
		if Defs.road_walkable(city.type[nb]):
			parent[nb] = -1
			q.append(nb)
	var head := 0
	while head < q.size() and head < 900:
		var c: int = q[head]
		head += 1
		if work_adj.has(c):
			var path := []
			var x: int = c
			while x != -1:
				path.push_front(x)
				x = parent[x]
			return {"work": work_adj[c], "path": path}
		for nb in city._neighbors(c):
			if Defs.road_walkable(city.type[nb]) and not parent.has(nb):
				parent[nb] = c
				q.append(nb)
	return {}


func _ped_valid(p: Dictionary) -> bool:
	var h: int = p["home"]
	var w: int = p["work"]
	if not city.is_home(city.type[h]) or not city.active[h] or city.by_metro[h]:
		return false
	if not _is_workplace(city.type[w]) or not city.active[w]:
		return false
	for c in p["path"]:
		if not Defs.road_walkable(city.type[c]):
			return false
	return true


func _sync_peds() -> void:
	var work_adj := {}
	var homes := []
	for i in nodes:
		if not city.active[i]:
			continue
		var t := city.type[i]
		if city.is_home(t):
			if not city.by_metro[i]:
				homes.append(i)
		elif _is_workplace(t):
			for nb in city._neighbors(i):
				if Defs.road_walkable(city.type[nb]) and not work_adj.has(nb):
					work_adj[nb] = i
	for p in peds.duplicate():
		if not _ped_valid(p):
			p["n"].queue_free()
			peds.erase(p)
	var target := mini(60, int(city.stats.get("pop", 0)) / 2)
	if homes.is_empty() or work_adj.is_empty():
		target = 0
	while peds.size() > target:
		var old = peds.pop_back()
		old["n"].queue_free()
	var per_home := {}
	for p in peds:
		per_home[p["home"]] = per_home.get(p["home"], 0) + 1
	var tries := 0
	while peds.size() < target and tries < 40:
		tries += 1
		var h: int = homes[randi() % homes.size()]
		if per_home.get(h, 0) >= 2:
			continue
		var r := _commute_path(h, work_adj)
		if r.is_empty():
			continue
		var path: Array = r["path"]
		var pts := [_cell_center(h)]
		for c in path:
			pts.append(_cell_center(c))
		pts.append(_cell_center(r["work"]))
		var mi := _mi()
		var key := "ped" + str(randi() % 8)
		if city.lk(h) == 4:
			key = "astro" + str(randi() % 6)
		if not mesh_cache.has(key):
			mesh_cache[key] = LP.astronaut(Color.from_hsv(randf(), 0.7, 0.95)) if key.begins_with("astro") else LP.person(Color.from_hsv(randf(), 0.55, 0.95))
		mi.mesh = mesh_cache[key]
		mi.material_override = mat_vc
		mi.scale = Vector3.ONE * (1.0 if _enclosed(city.lk(h)) else 1.35)
		mi.visible = false
		layer_roots[city.lk(h)].add_child(mi)
		per_home[h] = per_home.get(h, 0) + 1
		peds.append({"n": mi, "home": h, "work": r["work"], "path": path, "pts": pts, "i": 0, "t": 0.0,
			"state": "home", "lane": (0.13 if _enclosed(city.lk(h)) else 0.42) * (1.0 if randf() < 0.5 else -1.0), "ph": randf() * TAU,
			"s": randf_range(6.5, 9.5), "e": randf_range(16.5, 19.0)})


# คนออกจากบ้านตอนเช้า เดินไปทำงาน เข้าไปในอาคาร แล้วเดินกลับตอนเย็น (กลางคืนอยู่บ้าน)
func _update_peds(delta: float) -> void:
	var hour := day_t * 24.0
	for p in peds:
		var n: Node3D = p["n"]
		var work_hours: bool = hour >= p["s"] and hour < p["e"]
		var pts: Array = p["pts"]
		if p["state"] == "home" and work_hours:
			p["state"] = "go"; p["i"] = 0; p["t"] = 0.0; n.visible = true
		elif p["state"] == "work" and not work_hours:
			p["state"] = "back"; p["i"] = pts.size() - 1; p["t"] = 0.0; n.visible = true
		if p["state"] != "go" and p["state"] != "back":
			continue
		var step := 1 if p["state"] == "go" else -1
		p["t"] += delta * PED_SPEED
		p["ph"] += delta * 9.0
		while p["t"] >= 1.0:
			p["t"] -= 1.0
			p["i"] += step
			if step == 1 and p["i"] >= pts.size() - 1:
				p["i"] = pts.size() - 1
				p["state"] = "work"
				n.visible = false
				break
			if step == -1 and p["i"] <= 0:
				p["i"] = 0
				p["state"] = "home"
				n.visible = false
				break
		if p["state"] != "go" and p["state"] != "back":
			continue
		var a: Vector3 = pts[p["i"]]
		var b: Vector3 = pts[p["i"] + step]
		var dir := b - a
		var lane_v := Vector3(-dir.z, 0, dir.x).normalized() * float(p["lane"])
		n.position = a.lerp(b, p["t"]) + lane_v + Vector3(0, 0.02 + absf(sin(p["ph"])) * 0.025, 0)
		n.rotation.y = atan2(dir.x, dir.z)


func _cell_center(i: int) -> Vector3:
	return Vector3(city.lx(i) + 0.5, Defs.LAYER_Y[city.lk(i)], city.lz(i) + 0.5)


# ---------------------------------------------------------------- กล้อง
var yaw := deg_to_rad(45.0)


func _mi() -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.extra_cull_margin = 20.0   # พื้นที่ถูกดัดโค้งลง ขอบเขตจริงต่ำกว่ากรอบเดิม กันถูกตัดทิ้งก่อนเวลา
	return m


func _update_cam() -> void:
	var b := Basis.from_euler(Vector3(deg_to_rad(-55.0), yaw, 0.0))
	cam.transform = Transform3D(b, focus + b * Vector3(0, 0, dist))
	BendMat.set_center(focus)


# ชั้นใต้น้ำวางห่างไปทางแกน X (ระดับความลึกเท่าชั้นใต้ดิน)
func _layer_off(k: int) -> float:
	return Defs.UW_OFFSET if k == 3 else 0.0


func _pan(rel: Vector2) -> void:
	var b := cam.transform.basis
	var right := Vector3(b.x.x, 0, b.x.z).normalized()
	var fwd := Vector3(-b.z.x, 0, -b.z.z).normalized()
	focus += (-right * rel.x + fwd * rel.y) * dist * 0.0017
	focus.x = clampf(focus.x, _layer_off(layer), _layer_off(layer) + City.N)
	focus.z = clampf(focus.z, 0.0, City.N)
	_update_cam()


func _zoom(f: float) -> void:
	dist = clampf(dist * f, 5.0, 140.0)
	_update_cam()


# ---------------------------------------------------------------- อินพุต
func _cell_at(pos: Vector2) -> Vector2i:
	var o := cam.project_ray_origin(pos)
	var d := cam.project_ray_normal(pos)
	var y0: float = Defs.LAYER_Y[layer]
	var hit = Plane(Vector3.UP, y0).intersects_ray(o, d)
	if hit == null:
		return Vector2i(-1, -1)
	if curve_on:   # พื้นโค้งลง: หาจุดตัดกับผิวโค้งด้วยการวนซ้ำ
		for it in 6:
			var dx: float = hit.x - focus.x
			var dz: float = hit.z - focus.z
			var h2 = Plane(Vector3.UP, y0 - BendMat.BEND_K * (dx * dx + dz * dz)).intersects_ray(o, d)
			if h2 == null:
				break
			hit = h2
	var c := Vector2i(floori(hit.x - _layer_off(layer)), floori(hit.z))
	return c if city.inb(c.x, c.y) else Vector2i(-1, -1)


var touches := {}
var pinching := false


func _touch_input(e: InputEvent) -> bool:
	if e is InputEventScreenTouch:
		var t := e as InputEventScreenTouch
		if t.pressed:
			touches[t.index] = t.position
			if touches.size() >= 2:
				pinching = true
				pressing = false
				cursor.visible = false
		else:
			touches.erase(t.index)
			if touches.is_empty():
				pinching = false
		return pinching
	if e is InputEventScreenDrag:
		var d := e as InputEventScreenDrag
		if not touches.has(d.index):
			return pinching
		if touches.size() >= 2:
			var ks := touches.keys()
			var a: Vector2 = touches[ks[0]]
			var b: Vector2 = touches[ks[1]]
			var old_d := a.distance_to(b)
			var old_m := (a + b) * 0.5
			var old_v := b - a
			touches[d.index] = d.position
			a = touches[ks[0]]
			b = touches[ks[1]]
			var new_d := a.distance_to(b)
			if old_d > 8.0 and new_d > 8.0:
				_zoom(old_d / new_d)
				yaw += old_v.angle_to(b - a)
			_pan((a + b) * 0.5 - old_m)
			return true
		touches[d.index] = d.position
	return pinching


func _unhandled_input(e: InputEvent) -> void:
	if in_menu or quest_open:
		return
	if _touch_input(e):
		return
	if e is InputEventKey and (e as InputEventKey).pressed:
		var k := (e as InputEventKey).keycode
		if k == KEY_Q or k == KEY_E:
			yaw += deg_to_rad(15.0) * (1 if k == KEY_Q else -1)
			_update_cam()
	if pinching and (e is InputEventMouseButton or e is InputEventMouseMotion):
		return
	if e is InputEventMouseButton:
		var mb := e as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_zoom(0.9)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_zoom(1.1)
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				pressing = true
				moved = 0.0
				last_cell = Vector2i(-1, -1)
				if cur_tool != Defs.PAN and not _confirm_tool():
					if _linear_tool():
						_sel_press(_cell_at(mb.position))
					else:
						_apply(_cell_at(mb.position))
			else:
				if pressing and moved < 12.0:
					if cur_tool == Defs.PAN:
						_describe(_cell_at(mb.position))
					elif _confirm_tool():
						_tap_build(_cell_at(mb.position))
				pressing = false
				if not (_confirm_tool() and bp_t > 0.0):
					cursor.visible = false
		elif mb.button_index == MOUSE_BUTTON_RIGHT or mb.button_index == MOUSE_BUTTON_MIDDLE:
			panning = mb.pressed
	elif e is InputEventMouseMotion:
		var mm := e as InputEventMouseMotion
		if panning or (pressing and (cur_tool == Defs.PAN or _confirm_tool())):
			moved += mm.relative.length()
			_pan(mm.relative)
		else:
			var c := _cell_at(mm.position)
			_move_cursor(c)
			if pressing and cur_tool != Defs.PAN:
				if _linear_tool():
					_sel_drag(c)
				else:
					_apply(c)
	elif e is InputEventMagnifyGesture:
		_zoom(1.0 / maxf((e as InputEventMagnifyGesture).factor, 0.1))


func _move_cursor(c: Vector2i) -> void:
	if c.x < 0 or cur_tool == Defs.PAN:
		cursor.visible = false
		return
	cursor.visible = true
	var L := _eff_layer(c)
	cursor.position = Vector3(c.x + 0.5 + _layer_off(L), Defs.LAYER_Y[L] + 0.08, c.y + 0.5)
	var ci := city.idx(c.x, c.y, L)
	var ok := false
	if cur_tool == Defs.BULLDOZE:
		ok = city.can_bulldoze(c.x, c.y, L)
	elif cur_tool == Defs.PLANT:
		ok = city.plant_error(c.x, c.y, L) == ""
	else:
		ok = city.cell_error(cur_tool, ci) == ""
	(cursor.material_override as BendMat).albedo_color = Color(0.2, 1, 0.3, 0.5) if ok else Color(1, 0.2, 0.2, 0.5)


# ---- ยืนยันก่อนสร้าง: แตะครั้งแรกดูตัวอย่าง+ราคา แตะซ้ำที่ช่องเดิมภายใน 4 วินาทีเพื่อสร้างจริง
# ถนน/เสาไฟ/ท่อ/ราง ยังลากวางต่อเนื่องได้ ส่วนอาคารอื่นลากเพื่อเลื่อนแผนที่
var bp_cell := -1
var bp_tool := -1
var bp_t := 0.0

# ---- ถนน/ทางหลวง/เสา/ท่อ/ราง: แตะหรือลากเลือกหลายช่อง (ไฮไลต์เหลือง) แล้วกดยืนยันครั้งเดียว
var sel := {}
var sel_tool := -1
var sel_add := true
var sel_bar: PanelContainer
var sel_label: Label
var sel_mesh: BoxMesh
var sel_mat: BendMat


func _sel_toggle(c: Vector2i, add: bool) -> void:
	if c.x < 0:
		return
	var L := _eff_layer(c)
	var ci := city.idx(c.x, c.y, L)
	if sel_tool != cur_tool and not sel.is_empty():
		_sel_clear()
	if add:
		if sel.has(ci):
			return
		var err := city.cell_error(cur_tool, ci)
		if err != "":
			_play("error")
			_toast(err)
			return
		if sel_mesh == null:
			sel_mesh = BoxMesh.new()
			sel_mesh.size = Vector3(0.94, 0.07, 0.94)
			sel_mat = BendMat.make(false, true, true, false, Color(1.0, 0.85, 0.2, 0.6))
		var n := _mi()
		n.mesh = sel_mesh
		n.material_override = sel_mat
		n.position = _cell_center(ci) + Vector3(0, 0.1 + Defs.road_h(cur_tool), 0)
		layer_roots[L].add_child(n)
		sel[ci] = n
		sel_tool = cur_tool
		_play("click", 1.3)
	elif sel.has(ci):
		(sel[ci] as Node).queue_free()
		sel.erase(ci)
	_sel_update_bar()


func _sel_press(c: Vector2i) -> void:
	if c.x < 0:
		return
	last_cell = c
	var ci := city.idx(c.x, c.y, _eff_layer(c))
	sel_add = not sel.has(ci)
	_sel_toggle(c, sel_add)


func _sel_drag(c: Vector2i) -> void:
	if c.x < 0 or c == last_cell:
		return
	last_cell = c
	_sel_toggle(c, sel_add)


func _sel_clear() -> void:
	for ci in sel:
		(sel[ci] as Node).queue_free()
	sel.clear()
	sel_tool = -1
	if sel_bar != null:
		sel_bar.visible = false


func _sel_cost() -> int:
	var total := 0.0
	for ci in sel:
		total += city.cost_cell(sel_tool, ci)
	return int(total)


func _sel_update_bar() -> void:
	if sel_bar == null:
		return
	sel_bar.visible = not sel.is_empty()
	if sel.is_empty():
		return
	var cost := _sel_cost()
	sel_label.text = "%s  %d ช่อง  รวม $%d" % [Defs.INFO[sel_tool]["name"], sel.size(), cost]
	sel_label.add_theme_color_override("font_color", Color("#ff9a8a") if (cost > city.money and not city.sandbox) else Color.WHITE)


func _sel_confirm() -> void:
	if sel.is_empty():
		return
	var t := sel_tool
	var ids: Array = sel.keys()
	ids.sort()
	var want := ids.size()
	var built := 0
	var first_err := ""
	for ci in ids:
		var err := city.place(t, city.lx(ci), city.lz(ci), city.lk(ci))
		if err == "":
			built += 1
			for i in city.last_placed:
				_spawn(t, i)
		elif first_err == "":
			first_err = err
	_sel_clear()
	_play("place", 0.75 if Defs.is_road(t) else (1.35 if (t == Defs.POLE or t == Defs.PIPE) else 1.0))
	if first_err == "":
		_toast("สร้าง %s %d ช่องแล้ว" % [Defs.INFO[t]["name"], built])
	else:
		_toast("สร้างได้ %d/%d ช่อง (%s)" % [built, want, first_err])
	_flush_terrain()
	city.tick(false)
	_refresh()


func _linear_tool() -> bool:
	return Defs.is_road(cur_tool) or cur_tool in [Defs.POLE, Defs.PIPE, Defs.TRACK, Defs.MTRACK]


func _confirm_tool() -> bool:
	return not (cur_tool in [Defs.PAN, Defs.BULLDOZE, Defs.PLANT]) and not _linear_tool()


func _clear_bp() -> void:
	bp_cell = -1
	bp_t = 0.0


func _tap_build(c: Vector2i) -> void:
	if c.x < 0:
		return
	var L := _eff_layer(c)
	var ci := city.idx(c.x, c.y, L)
	if bp_t > 0.0 and bp_cell == ci and bp_tool == cur_tool:
		_clear_bp()
		last_cell = Vector2i(-1, -1)
		_apply(c)
		cursor.visible = false
		return
	var err := city.cell_error(cur_tool, ci)
	if err != "":
		_clear_bp()
		_move_cursor(c)
		_play("error")
		_toast(err)
		return
	bp_cell = ci
	bp_tool = cur_tool
	bp_t = 4.0
	_move_cursor(c)
	(cursor.material_override as BendMat).albedo_color = Color(1.0, 0.85, 0.2, 0.6)
	_play("click")
	_toast("%s $%d  แตะซ้ำที่ช่องเดิมเพื่อสร้าง" % [Defs.INFO[cur_tool]["name"], int(city.cost_at(cur_tool, L))])


func _apply(c: Vector2i) -> void:
	if c.x < 0 or c == last_cell:
		return
	last_cell = c
	var L := _eff_layer(c)
	if cur_tool == Defs.BULLDOZE:
		if city.ruins.has(city.idx(c.x, c.y, L)):
			city.clear_ruin(city.idx(c.x, c.y, L))
			_sync_hazards()
			_play("bulldoze")
			_toast("เคลียร์ซากแล้ว")
		elif city.bulldoze(c.x, c.y, L):
			for i in city.last_removed:
				nodes[i].queue_free()
				nodes.erase(i)
			_play("bulldoze")
			_toast("รื้อถอนแล้ว (คืนเงิน 50%)")
		else:
			var terr_err := city.clear_terrain(c.x, c.y, L)
			if terr_err == "":
				_play("bulldoze")
				_toast("ปรับพื้นที่แล้ว")
			else:
				_play("error")
				_toast(terr_err)
	elif cur_tool == Defs.PLANT:
		var perr := city.plant_tree(c.x, c.y, L)
		if perr == "":
			_play("place", 1.6)
		else:
			_play("error")
			_toast(perr)
	else:
		var err := city.place(cur_tool, c.x, c.y, L)
		if err == "":
			for i in city.last_placed:
				_spawn(cur_tool, i)
			if cur_tool == Defs.LIFT and city.last_placed.size() < Defs.LAYERS:
				_toast("สร้างลิฟต์ได้ %d/%d ชั้น (บางชั้นมีของขวางอยู่)" % [city.last_placed.size(), Defs.LAYERS])
			var pitch := 0.75 if Defs.is_road(cur_tool) else (1.35 if (cur_tool == Defs.POLE or cur_tool == Defs.PIPE) else 1.0)
			_play("place", pitch)
		else:
			_play("error")
			_toast(err)
	_flush_terrain()
	city.tick(false)   # คำนวณสถานะใหม่ทันที (ไม่บวกเงิน)
	_refresh()


# ================================================================ ภัยพิบัติ
var disasters_on := true
var disaster_btn: Button
var ins_btn: Button
var disaster_t := 150.0
var pending := {}
var pending_t := 0.0
var flash: ColorRect
var flash_a := 0.0
var flash_col := Color.WHITE
var shake_t := 0.0
var fire_nodes := {}
var ruin_nodes := {}
var repair_t := 0.0
var repair_cell := -1
var flood_nodes := {}
var haz_t := 0.0


func _update_disasters(delta: float) -> void:
	haz_t += delta
	if bp_t > 0.0:
		bp_t -= delta
		if bp_t <= 0.0:
			bp_cell = -1
			if _confirm_tool():
				cursor.visible = false
	if repair_t > 0.0:
		repair_t -= delta
	# เปลวไฟสั่นไหว + เอฟเฟกต์จอ
	for i in fire_nodes:
		var n: Node3D = fire_nodes[i]
		var f := 1.0 + 0.2 * sin(haz_t * 11.0 + i)
		n.scale = Vector3(f, 0.9 + 0.3 * sin(haz_t * 9.0 + i * 0.7), f)
	if flash_a > 0.0:
		flash_a = maxf(0.0, flash_a - delta * 0.9)
		flash.color = Color(flash_col.r, flash_col.g, flash_col.b, flash_a * flash_col.a)
	if shake_t > 0.0:
		shake_t -= delta
		_update_cam()
		cam.position += Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * 0.6 * minf(1.0, shake_t)
		if shake_t <= 0.0:
			_update_cam()
	if not pending.is_empty():
		pending_t -= delta
		if pending_t <= 0.0:
			var p := pending
			pending = {}
			_strike(p)
		return
	if not disasters_on:
		return
	disaster_t -= delta
	if disaster_t <= 0.0:
		disaster_t = randf_range(110.0, 200.0)
		if int(city.stats.get("pop", 0)) >= Defs.DISASTER_MIN_POP:
			_warn(city.plan_disaster(), false)


func _force_disaster() -> void:
	_play("click")
	if not pending.is_empty():
		return
	_warn(city.plan_disaster(), true)


func _warn(plan: Dictionary, quick: bool) -> void:
	if plan.is_empty():
		if quick:
			_toast("ยังไม่มีเป้าหมายภัยพิบัติ สร้างอาคารเพิ่มก่อน")
		return
	var center := city.has_warning_center()
	pending = plan
	pending_t = 3.0 if quick else (15.0 if center else 5.0)
	var where := ""
	if center:
		where = " ที่%s (%d,%d)" % [Defs.LAYER_NAMES[plan["layer"]], plan["x"], plan["z"]]
	_toast("เตือนภัย: %s กำลังจะเกิดใน %d วินาที%s" % [plan["name"], int(pending_t), where])
	_play("error")
	_flash(Color(1.0, 0.8, 0.1, 0.35), 0.6)


func _flash(col: Color, a: float) -> void:
	flash_col = col
	flash_a = a


func _strike(plan: Dictionary) -> void:
	var r := city.strike(plan)
	_drop_destroyed()
	var col := {"quake": Color(0.6, 0.4, 0.2, 0.5), "fire": Color(1.0, 0.4, 0.1, 0.5), "flood": Color(0.2, 0.5, 1.0, 0.45),
		"storm": Color(0.5, 0.55, 0.7, 0.5), "spill": Color(0.05, 0.05, 0.05, 0.6)}
	_flash(col.get(r["kind"], Color(1, 0, 0, 0.5)), 1.0)
	if r["kind"] == "quake":
		shake_t = 2.0
	_play("bulldoze")
	city.tick(false)
	_refresh()
	_toast(r["msg"])


# ลบโหนดของอาคารที่ถูกทำลาย
func _cycle_insurance() -> void:
	_play("click")
	if city.sandbox:
		_toast("โหมด Sandbox เงินไม่จำกัด ไม่ต้องใช้ประกัน")
		return
	var lv := (city.insurance + 1) % Defs.INSURANCE.size()
	city.set_insurance(lv)
	city.tick(false)
	var cfg: Dictionary = Defs.INSURANCE[lv]
	if lv == 0:
		_toast("ยกเลิกประกันแล้ว ไม่เสียเบี้ย แต่ไม่มีเงินเคลม")
	else:
		var st := city.stats
		_toast("ประกัน%s: เบี้ย $%d/รอบ (ลดแล้ว %d%%) จ่ายค่าซ่อม %d%%%s มีผลหลังรอ %d รอบ\nลดเบี้ยได้สูงสุด 50%%: สถานีดับเพลิงคลุมอาคาร %d%% (ลด 30%%) ศูนย์เตือนภัยคลุม %d%% (ลด 20%%)" % [
			cfg["name"], int(st.get("premium", 0)), int(float(st.get("disc", 0.0)) * 100.0),
			int(float(cfg["cover"]) * 100.0), (" และชดเชยน้ำท่วมหลังละ $%d" % int(cfg["flood"])) if float(cfg["flood"]) > 0.0 else "",
			Defs.INSURANCE_WAIT, int(float(st.get("fire_cov", 0.0)) * 100.0), int(float(st.get("warn_cov", 0.0)) * 100.0)])
	_refresh_text()


func _spawn_placed() -> void:
	for i in city.last_placed:
		if not nodes.has(i):
			_spawn(city.type[i], i)


func _cheapest_ruin() -> float:
	var m := 1e12
	for i in city.ruins:
		if _repair_layers().has(city.lk(i)):
			m = minf(m, city.repair_cost(i))
	return m


func _repair_all() -> void:
	var r := {"n": 0, "cost": 0.0, "left": 0}
	for rk in _repair_layers():
		var rr := city.repair_all(rk)
		r["n"] += rr["n"]
		r["cost"] += rr["cost"]
		r["left"] += rr["left"]
		_spawn_placed()
	if r["n"] == 0:
		_play("error")
		_toast("ไม่มีซากให้ซ่อมในชั้นนี้" if r["left"] == 0 else "เงินไม่พอซ่อม (ซากถูกสุดต้องใช้ $%d)" % int(ceil(_cheapest_ruin())))
		return
	_play("place", 1.2)
	_toast("ซ่อมแล้ว %d หลัง ใช้เงิน $%d%s" % [r["n"], int(r["cost"]), ("" if r["left"] == 0 else " (เหลือซาก %d หลังในชั้นนี้ เงินไม่พอ)" % r["left"])])
	city.tick(false)
	_refresh()


func _drop_destroyed() -> void:
	for i in city.last_destroyed:
		if nodes.has(i):
			nodes[i].queue_free()
			nodes.erase(i)
	city.last_destroyed = []


func _clear_hazards() -> void:
	_clear_ships()
	for i in fire_nodes:
		fire_nodes[i].queue_free()
	for i in flood_nodes:
		flood_nodes[i].queue_free()
	for i in ruin_nodes:
		ruin_nodes[i].queue_free()
	ruin_nodes.clear()
	for e in fx_anims:
		if is_instance_valid(e["n"]):
			(e["n"] as Node).queue_free()
	fx_anims.clear()
	for i in circle_nodes:
		circle_nodes[i].queue_free()
	circle_nodes.clear()
	weird_plan = {}
	fire_nodes.clear()
	flood_nodes.clear()


func _sync_hazards() -> void:
	for i in ruin_nodes.keys():
		if not city.ruins.has(i):
			ruin_nodes[i].queue_free()
			ruin_nodes.erase(i)
	for i in city.ruins:
		if not ruin_nodes.has(i):
			var rm := _mi()
			rm.mesh = LP.ruin(i)
			rm.material_override = mat_vc
			rm.position = _cell_center(i)
			layer_roots[city.lk(i)].add_child(rm)
			ruin_nodes[i] = rm
	for i in fire_nodes.keys():
		if not city.fires.has(i):
			fire_nodes[i].queue_free()
			fire_nodes.erase(i)
	for i in flood_nodes.keys():
		if not city.floods.has(i):
			flood_nodes[i].queue_free()
			flood_nodes.erase(i)
	for i in city.fires:
		if not fire_nodes.has(i):
			var mi := _mi()
			mi.mesh = LP.flame()
			mi.material_override = window_on
			mi.position = _cell_center(i) + Vector3(0, 0.25, 0)
			layer_roots[city.lk(i)].add_child(mi)
			fire_nodes[i] = mi
	for i in city.floods:
		if not flood_nodes.has(i):
			var mi := _mi()
			mi.mesh = LP.floodpad()
			mi.material_override = mat_vc
			mi.position = _cell_center(i)
			layer_roots[city.lk(i)].add_child(mi)
			flood_nodes[i] = mi


func _bad_text(i: int) -> String:
	if not city.road_ok[i]:
		return " | ไม่ติดถนน"
	var bad := []
	if not city.power_ok[i]: bad.append("ไม่มีไฟ")
	if not city.water_ok[i]: bad.append("ไม่มีน้ำ")
	if not city.waste_ok[i]: bad.append("ไม่มีที่ทิ้งขยะ")
	return "" if bad.is_empty() else " | " + ", ".join(bad)


func _describe(c: Vector2i) -> void:
	if c.x < 0:
		return
	var i := city.idx(c.x, c.y, _eff_layer(c))
	var t := city.type[i]
	if city.ruins.has(i):
		var rt: int = city.ruins[i]
		if repair_cell == i and repair_t > 0.0:
			var err := city.repair(i)
			if err == "":
				_spawn_placed()
				_play("place", 1.2)
				_toast("ซ่อม%sเรียบร้อย" % Defs.INFO[rt]["name"])
				city.tick(false)
				_refresh()
			else:
				_play("error")
				_toast(err)
			repair_cell = -1
		else:
			repair_cell = i
			repair_t = 4.0
			_toast("ซากของ%s: แตะอีกครั้งเพื่อซ่อม ($%d) หรือใช้ปุ่มรื้อเพื่อเคลียร์ซาก" % [Defs.INFO[rt]["name"], int(ceil(city.repair_cost(i)))])
		return
	if t == Defs.NONE:
		match city.terrain[i]:
			Defs.T_TREES: _toast("%s: โรงไม้ต้องอยู่ใกล้ป่า สร้างทับ/รื้อ = โค่นต้นไม้" % ("ต้นไม้ที่คุณปลูก (นับเป็นพื้นที่สีเขียว)" if city.planted[i] == 1 else "ป่าไม้"))
			Defs.T_WATER: _toast("แม่น้ำ/ทะเล: สร้างท่าเรือ โซลาร์ กังหันลมนอกชายฝั่ง ท่าประมง ลิฟต์ลงใต้น้ำได้ ถนน/ท่อ/เสาไฟ/รางเป็นสะพาน (x3)")
			Defs.T_LAND: _toast("ใต้แผ่นดิน: ชั้นใต้น้ำสร้างได้เฉพาะใต้ผืนน้ำ (ตรงกับทะเล แม่น้ำ ทะเลสาบบนพื้นดิน)")
			Defs.T_MOUNTAIN: _toast("ภูเขา: สร้างไม่ได้ ใช้ปุ่มรื้อปรับพื้นที่ $%d (หรือเจาะใต้ดิน)" % Defs.MOUNTAIN_CLEAR_COST)
			Defs.T_ORE: _toast("แหล่งแร่: สร้างเหมืองแร่ได้ (ใต้ดินให้ผลผลิต x1.5)")
			Defs.T_OIL: _toast("แหล่งน้ำมัน: สร้างแท่นขุดได้ (บ่อละ 3000 หน่วย ขุดแล้วหมด ส่งออก $5/หน่วย ลดดัชนีสิ่งแวดล้อม 4)")
			Defs.T_GAS: _toast("แหล่งก๊าซธรรมชาติ: สร้างแท่นขุดได้ (บ่อละ 3500 หน่วย ขุดแล้วหมด ส่งออก $4.5/หน่วย ลดดัชนี 1.5)")
			Defs.T_SCHOOL: _toast("ฝูงปลาทะเล: สร้างเรือประมงทะเลในรัศมี 3 ช่อง (ต้องมีฝูงปลา 3+ ช่อง)")
			_: _toast("ที่ว่าง (ปลูกต้นไม้ได้ นับเป็นพื้นที่สีเขียว)")
	elif t == Defs.LIFT:
		var cnt := 0
		for k in Defs.LAYERS:
			if city.type[city.idx(c.x, c.y, k)] == Defs.LIFT: cnt += 1
		_toast("ลิฟต์: ต่อถนน ไฟ น้ำ และรางข้ามชั้น (ทะลุ %d ชั้น)" % cnt)
	elif t == Defs.STATION:
		_toast("สถานี: ต้องมีสถานีอย่างน้อย 2 แห่งต่อรางถึงกัน บ้าน/ร้านอยู่ห่างได้ไม่เกิน 3 ช่อง")
	elif t == Defs.TRACK:
		_toast("ราง: เชื่อมสถานีและลิฟต์ (เดินทางข้ามชั้นได้)")
	elif t == Defs.CONDO:
		_toast("คอนโดจรวด: บ้านลอยฟ้าด้วยไอพ่น อยู่ได้ 8 คน (ชั้นฟ้ามีโบนัสภาษี +25%)" + _bad_text(i))
	elif t == Defs.MALL:
		_toast("สกายมอลล์: ร้านค้าใหญ่ (นับเป็น 2.2 ร้านค้า)" + _bad_text(i))
	elif t == Defs.SHUTTLEPORT:
		_toast("ท่ายานรับส่ง: ต้องมี 2+ แห่ง (ต่างชั้นได้ เช่น พื้นดิน-ฟ้า-อวกาศ) บ้าน/ร้านห่างได้ 4 ช่อง จุ 100 หลัง/ท่า ค่าโดยสาร $9 ยานวิ่งระหว่างท่าให้เห็น")
	elif t == Defs.BEACHRESORT:
		_toast("รีสอร์ทชายหาด: รายได้ท่องเที่ยว 45 ต้องอยู่ติดน้ำ" + _bad_text(i))
	elif t == Defs.SKIRESORT:
		_toast("รีสอร์ทสกีภูเขา: รายได้ท่องเที่ยว 55 ต้องอยู่ใกล้ภูเขา" + _bad_text(i))
	elif t == Defs.HYDRO:
		_toast("เขื่อนไฟฟ้า: ผลิตไฟ 150 สร้างบนผืนน้ำเท่านั้น นับเป็นพลังงานสะอาด")
	elif t == Defs.CRYSTALCAVE:
		_toast("ถ้ำคริสตัล: รายได้ท่องเที่ยว 38 ต้องอยู่ใกล้เส้นแร่ใต้ดิน" + _bad_text(i))
	elif t == Defs.AQUARIUM:
		_toast("พิพิธภัณฑ์สัตว์น้ำ: รายได้ท่องเที่ยว 42 ต้องอยู่ใกล้ฝูงปลาใต้ทะเล" + _bad_text(i))
	elif t == Defs.OBSERVATORY:
		_toast("หอดูดาวอวกาศ: รายได้ท่องเที่ยว 36 ต้องอยู่ใกล้ก้อนดาวเคราะห์น้อย ต้องทักษะ 20" + _bad_text(i))
	elif t == Defs.SPACEHAB:
		_toast("โมดูลที่พักอวกาศ: อยู่ได้ 16 คน (คนในอวกาศจ่ายภาษี +40%) ต้องต่อถนนทางเดิน เสาไฟ ท่อ และรีไซเคิลของเสีย" + _bad_text(i))
	elif t == Defs.SOLARARRAY:
		_toast("แผงโซลาร์อวกาศ: ผลิตไฟ 160 ได้แดดตลอด 24 ชม. นับเป็นพลังงานสะอาด")
	elif t == Defs.ICEPLANT:
		_toast("โรงน้ำแข็งอวกาศ: ผลิตน้ำ 140 หน่วย ต่อท่อไปยังโมดูลที่พัก")
	elif t == Defs.ASTEROIDMINE:
		_toast("เหมืองดาวเคราะห์น้อย: ผลิตแร่หายาก (ส่งออกแพงสุด $14/หน่วย) ต้องมีถนนต่อถึงฐานปล่อยจรวด" + _bad_text(i))
	elif t == Defs.LAUNCHPAD:
		_toast("ฐานปล่อยจรวด: ส่งออก 120 หน่วย/รอบ (ศูนย์ส่งออกของอวกาศ) ต่อทางเดินถึงเหมืองและร้านค้า" + _bad_text(i))
	elif t == Defs.HOTEL:
		_toast("โรงแรมฟ้า: รายได้ท่องเที่ยว ยิ่งเมืองสะอาดยิ่งได้เยอะ มีสนามบินได้ x1.5" + _bad_text(i))
	elif t == Defs.HELIPAD:
		_toast("ลานจอด ฮ: ท่องเที่ยว VIP (ยิ่งเมืองสะอาดยิ่งได้เยอะ) สร้างบนชั้นฟ้า" + _bad_text(i))
	elif t == Defs.AIRFIELD:
		_toast("ลานเครื่องบิน: ส่งออก 35 หน่วย/รอบ และนับเป็นสนามบินเพิ่มท่องเที่ยวโรงแรม x1.5" + _bad_text(i))
	elif t == Defs.AIRPORT:
		_toast("ท่าอากาศยาน: ส่งออก 70 หน่วย/รอบ และเพิ่มท่องเที่ยว x1.5" + _bad_text(i))
	elif t == Defs.WIND:
		_toast("กังหันลม: ผลิตไฟสะอาด %d (ลมชั้นฟ้าแรงกว่า) ตลอด 24 ชม." % int(city._supply(i)))
	elif t == Defs.CLOUDWATER:
		_toast("เก็บน้ำจากเมฆ: ผลิตน้ำ 70 ต่อท่อน้ำที่ต่อถึง")
	elif t == Defs.RECYCLE:
		_toast("ศูนย์รีไซเคิล: จัดการขยะรัศมี 9 ช่อง (แทนที่ฝังกลบบนฟ้า)")
	elif t == Defs.SCHOOL:
		_toast("โรงเรียน: ให้ความรู้พื้นฐานแก่ประชากรในรัศมี %d ช่อง รองรับ %d คน (ทักษะรวม %d  ประชากรได้เรียน %d%%)" % [Defs.SCHOOL_R, Defs.SCHOOL_CAP, int(city.stats.get("skill", 0.0)), int(float(city.stats.get("edu_s", 0.0)) * 100.0)])
	elif t == Defs.UNIVERSITY:
		_toast("มหาวิทยาลัย: ต่อยอดทักษะสูงในรัศมี %d ช่อง รองรับ %d คน ต้องมีโรงเรียนรองรับก่อน (ระดับสูง %d%%  ภาษีต่อหัว x%.2f)" % [Defs.UNIV_R, Defs.UNIV_CAP, int(float(city.stats.get("edu_u", 0.0)) * 100.0), float(city.stats.get("edu_tax", 1.0))])
	elif t == Defs.FIRESTATION:
		_toast("สถานีดับเพลิง: ไฟไหม้ในรัศมี %d ช่องจะดับเร็วและไม่ลุกลาม อาคารไม่พัง" % Defs.FIRE_R)
	elif t == Defs.WARNCENTER:
		_toast("ศูนย์เตือนภัย: เตือนล่วงหน้า 15 วินาทีพร้อมบอกตำแหน่ง และลดความเสียหายทุกภัยพิบัติ 50%% ในรัศมี %d ช่อง" % Defs.WARN_R)
	elif t == Defs.OILRIG:
		_toast("แท่นน้ำมัน: ผลิต 10 หน่วย/รอบ เหลือในบ่อ %d ต้องต่อถนนถึงศูนย์ส่งออก ลดดัชนีสิ่งแวดล้อม 4%s" % [int(city.fields.get(i, 0)), _bad_text(i)])
	elif t == Defs.GASRIG:
		_toast("แท่นก๊าซ: ผลิต 8 หน่วย/รอบ เหลือในบ่อ %d ส่งออก $4.5/หน่วย ลดดัชนี 1.5%s" % [int(city.fields.get(i, 0)), _bad_text(i)])
	elif t == Defs.DEEPFISH:
		_toast("ประมงทะเล: จับปลาตามจำนวนฝูงปลารอบตัว (สูงสุด 22 หน่วย/รอบ) น้ำเสียทำให้จับได้น้อยลง" + _bad_text(i))
	elif t == Defs.SEADOME:
		_toast("โดมใต้น้ำ: บ้านใต้ทะเล อยู่ได้ 5 คน (สร้างได้เฉพาะโซนใต้น้ำ)" + _bad_text(i))
	elif t == Defs.TIDAL:
		_toast("กังหันกระแสน้ำ: ผลิตไฟสะอาด 55 ตลอด 24 ชม. (โซนใต้น้ำ)")
	elif t == Defs.DESAL:
		_toast("โรงกลั่นน้ำทะเล: ผลิตน้ำ 85 ต่อท่อน้ำที่ต่อถึง (โซนใต้น้ำ)")
	elif t == Defs.SEAFARM:
		_toast("ฟาร์มทะเล: ผลิตปลา 14 หน่วย/รอบ (น้ำเสียที่ไม่บำบัดทำให้ผลผลิตลด)" + _bad_text(i))
	elif t == Defs.BUNKER:
		_toast("ที่พักใต้ดิน: ถูกและเล็ก อยู่ได้ 3 คน" + _bad_text(i))
	elif t == Defs.GEOTHERMAL:
		_toast("ความร้อนใต้พิภพ: ผลิตไฟสะอาด 110 ตลอด 24 ชม. สร้างได้เฉพาะใต้ดิน")
	elif t == Defs.FACTORY:
		_toast("โรงถลุงแร่: แปรรูปแร่เป็นโลหะ 25 หน่วย/รอบ (ราคาส่งออก $11 เทียบแร่ $6) ต้องต่อถนนกับเหมืองและศูนย์ส่งออก" + _bad_text(i))
	elif t == Defs.MSTATION:
		_toast("สถานีแม่เหล็ก: เร็ว จุได้ 80 หลัง/สถานี บ้าน/ร้านห่างได้ 5 ช่อง ต้องมีสถานี 2+ แห่ง")
	elif t == Defs.MTRACK:
		_toast("รางแม่เหล็ก: ต่อสถานีแม่เหล็กและลิฟต์ (ค่าโดยสารแพงกว่ารถไฟธรรมดา)")
	elif t == Defs.SOLAR:
		var mult: float = Defs.SOLAR_LAYER[city.lk(i)]
		_toast("โซลาร์เซลล์: ผลิตไฟ %d ตอนนี้ (แดด %d%% x ชั้น %.2f) กลางคืน/ใต้ดินไม่ผลิต" % [int(Defs.INFO[t]["supply"] * city.daylight * mult), int(city.daylight * 100), mult])
	elif t == Defs.WASTEWATER:
		_toast("บำบัดน้ำเสีย: รับ %d หน่วย ในรัศมี %d ช่อง (ตอนนี้น้ำเสียรวม %d)" % [Defs.INFO[t]["supply"], Defs.INFO[t]["radius"], int(city.stats.get("sew_dem", 0))])
	elif t == Defs.PARK:
		_toast("สวน: บ้านในรัศมี %d ช่องจ่ายภาษีเพิ่ม 15%% และช่วยดัชนีสิ่งแวดล้อม" % Defs.PARK_R)
	elif Defs.is_road(t):
		_toast("%s: ปริมาณรถ %d/%d  ความเร็ว x%.1f%s" % [Defs.INFO[t]["name"], city.traffic[i], Defs.road_cap(t), Defs.road_speed(t),
			"  (ไม่มีทางเข้าออกตรงจากอาคาร ต้องต่อผ่านถนนอื่น)" if t == Defs.EXPRESSWAY else ""])
	elif city.is_consumer(t):
		var bad := []
		if not city.road_ok[i]: bad.append("ไม่ติดถนน")
		else:
			if not city.power_ok[i]: bad.append("ไม่มีไฟ (ต่อเสาไฟถึงโรงไฟฟ้า/กำลังผลิตไม่พอ)")
			if not city.water_ok[i]: bad.append("ไม่มีน้ำ (ต่อท่อถึงปั๊มน้ำ/กำลังผลิตไม่พอ)")
			if not city.waste_ok[i]: bad.append("ไม่มีที่ทิ้งขยะ")
		var ok_txt := "ทำงานปกติ"
		if city.by_metro[i] == 1: ok_txt += " (ใช้รถไฟ)"
		elif city.by_metro[i] == 2: ok_txt += " (ใช้รถไฟแม่เหล็ก)"
		elif city.by_metro[i] == 3: ok_txt += " (ใช้ยานอวกาศรับส่ง)"
		if t == Defs.FARM:
			ok_txt += " สัตว์ %d/%d ตัว (เพาะพันธุ์เองตามทุ่งหญ้า)" % [int(city.herd.get(i, 0)), int(city.herd_cap(i))]
		elif city.is_producer(t):
			ok_txt += " ผลิต%s %.1f หน่วย/รอบ (ต้องมีถนนต่อถึงร้านค้า/ศูนย์ส่งออก)" % [Defs.GOODS_NAMES[Defs.COMMODITY[t]], city._producer_output(i)[1]]
		elif t == Defs.EXPORT or t == Defs.PORT:
			ok_txt += " ส่งออกได้ %d หน่วย/รอบ" % int(Defs.INFO[t]["export_cap"])
		if city.road_ok[i] and city.water_ok[i] and not city.sewage_ok[i]:
			ok_txt += " | น้ำเสียยังไม่ถูกบำบัด"
		_toast("%s: %s" % [Defs.INFO[t]["name"], ok_txt if bad.is_empty() else ", ".join(bad)])
	else:
		_toast(Defs.INFO[t]["name"])


# ---------------------------------------------------------------- สร้างวัตถุ 3D
func _mesh_seed(t: int, i: int) -> int:
	if t == Defs.TRACK or t == Defs.MTRACK:
		return 0
	if t == Defs.CURVE or t == Defs.HIGHWAY or t == Defs.EXPRESSWAY:
		return _road_mask(i)
	return city.lx(i) * 131 + city.lz(i) * 17 + t + city.lk(i) * 7


# ถนนต่อกับช่องข้างเคียงด้านไหน (ใช้ทำเส้นโค้ง/เส้นแบ่งเลน): bit0=N bit1=E bit2=S bit3=W
func _road_mask(i: int) -> int:
	var x := city.lx(i)
	var z := city.lz(i)
	var m := 0
	var offs := [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
	for d in 4:
		var nx: int = x + offs[d].x
		var nz: int = z + offs[d].y
		if city.inb(nx, nz) and Defs.is_road(city.type[city.idx(nx, nz, city.lk(i))]):
			m |= 1 << d
	return m


func _spawn(t: int, i: int) -> void:
	var mi := _mi()
	mi.mesh = LP.build(t, _mesh_seed(t, i))
	if t == Defs.CURVE or t == Defs.HIGHWAY or t == Defs.EXPRESSWAY:
		mi.set_meta("rm", _road_mask(i))
	if t == Defs.ROAD and (_enclosed(city.lk(i)) or city.lk(i) == 2):
		mi.mesh = _capsule_mesh(_capsule_mask(i), city.lk(i))
		mi.set_meta("cap", _capsule_mask(i))
	mi.material_override = mat_vc.duplicate() if Defs.is_road(t) else mat_vc
	mi.position = _cell_center(i)
	layer_roots[city.lk(i)].add_child(mi)
	nodes[i] = mi
	if city.lk(i) == 2 and BOB_TYPES.has(t):
		hover_set[i] = mi.position.y
	if mi.mesh.get_surface_count() > 1:
		mi.set_surface_override_material(1, window_on)
	if t == Defs.FARM:
		for k in 8:
			var an := _mi()
			var akey := "animal" + str(k % 4)
			if not mesh_cache.has(akey):
				mesh_cache[akey] = LP.animal([Color("#f4f1ea"), Color("#9a6b44"), Color("#e9d6b8"), Color("#d8d8d8")][k % 4])
			an.mesh = mesh_cache[akey]
			an.material_override = mat_vc
			an.name = "a%d" % k
			an.set_meta("base", Vector3(-0.34 + 0.2 * (k % 4), 0.04, 0.08 + 0.17 * (k / 4)))
			an.position = an.get_meta("base")
			an.visible = false
			mi.add_child(an)
	if city.is_consumer(t):
		var keys := ["road", "power", "water", "waste"]
		for k in keys.size():
			var w := _mi()
			var b := BoxMesh.new()
			b.size = Vector3(0.13, 0.13, 0.13)
			w.mesh = b
			w.material_override = warn_mats[keys[k]]
			w.name = "w_" + keys[k]
			w.position = Vector3(-0.3 + 0.2 * k, 1.05, 0)
			w.visible = false
			mi.add_child(w)


func _refresh() -> void:
	_drain_quests()
	for i in nodes:
		var t := city.type[i]
		var n: Node3D = nodes[i]
		if Defs.is_road(t):
			if t == Defs.CURVE or t == Defs.HIGHWAY or t == Defs.EXPRESSWAY:
				var rm := _road_mask(i)
				if int(n.get_meta("rm", -1)) != rm:
					n.set_meta("rm", rm)
					(n as MeshInstance3D).mesh = LP.build(t, rm)
			if t == Defs.ROAD and (_enclosed(city.lk(i)) or city.lk(i) == 2):
				var cm := _capsule_mask(i)
				if int(n.get_meta("cap", -1)) != cm:
					n.set_meta("cap", cm)
					(n as MeshInstance3D).mesh = _capsule_mesh(cm, city.lk(i))
					if (n as MeshInstance3D).mesh.get_surface_count() > 1:
						(n as MeshInstance3D).set_surface_override_material(1, window_on)
			var f := clampf(float(city.traffic[i]) / Defs.road_cap(t), 0.0, 1.0)
			(n as MeshInstance3D).material_override.albedo_color = Color.WHITE.lerp(Color(1.0, 0.35, 0.3), f)
		elif city.is_consumer(t):
			var has_road := city.road_ok[i] == 1
			n.get_node("w_road").visible = not has_road
			n.get_node("w_power").visible = has_road and not city.power_ok[i]
			n.get_node("w_water").visible = has_road and not city.water_ok[i]
			n.get_node("w_waste").visible = has_road and not city.waste_ok[i]
			# ตึกที่ไม่ทำงาน (ไฟดับ/ไม่มีน้ำ ฯลฯ) หน้าต่างจะมืดตอนกลางคืน
			if (n as MeshInstance3D).mesh.get_surface_count() > 1:
				(n as MeshInstance3D).set_surface_override_material(1, window_on if city.active[i] else window_off)
		elif t == Defs.TRACK or t == Defs.MTRACK:
			var o := _track_orient(i)
			if n.get_meta("o", -1) != o:
				n.set_meta("o", o)
				(n as MeshInstance3D).mesh = LP.build(t, o)
	farms.clear()
	for i in nodes:
		if city.type[i] == Defs.FARM:
			farms.append(i)
			var show_n := clampi(int(float(city.herd.get(i, Defs.HERD_START)) / 2.5) + 1, 1, 8)
			for k in 8:
				(nodes[i].get_node("a%d" % k) as Node3D).visible = k < show_n
	_rebuild_cables()
	_sync_hazards()
	_sync_movers()
	_sync_peds()
	_sync_shuttles()
	_refresh_text()


# ความสูงของจุดต่อสาย/ท่อบนอาคารแต่ละชนิด
func _anchor(i: int, power: bool) -> Vector3:
	var c := _cell_center(i)
	if not power:
		return c + Vector3(0, 0.06, 0)
	match city.type[i]:
		Defs.POLE: return c + Vector3(0, 0.62, 0)
		Defs.POWER: return c + Vector3(0, 0.45, 0)
	return c + Vector3(0, 0.3, 0)


var farms := []
var farm_t := 0.0
const BOB_TYPES := [Defs.CONDO, Defs.MALL, Defs.HOTEL]
var hover_set := {}


# อาคารไอพ่นบนชั้นฟ้าลอยขึ้นลงเบาๆ
func _animate_hover() -> void:
	for i in hover_set.keys():
		if not nodes.has(i) or not BOB_TYPES.has(city.type[i]):
			hover_set.erase(i)
			continue
		(nodes[i] as Node3D).position.y = float(hover_set[i]) + 0.045 * sin(farm_t * 1.7 + i * 0.73)


# สัตว์ในฟาร์มเดินเล่นช้าๆ
func _animate_farms(delta: float) -> void:
	farm_t += delta
	for i in farms:
		if not nodes.has(i):
			continue
		for k in 8:
			var an := nodes[i].get_node("a%d" % k) as Node3D
			if not an.visible:
				continue
			var base: Vector3 = an.get_meta("base")
			an.position = base + Vector3(sin(farm_t * 0.5 + k * 1.9) * 0.05, 0, cos(farm_t * 0.4 + k * 1.3) * 0.035)
			an.rotation.y = sin(farm_t * 0.5 + k * 1.9 + 1.0) * 1.2


func _links_track(mine: int, other: int) -> bool:
	if other == Defs.LIFT:
		return true
	if mine == Defs.MTRACK:
		return other == Defs.MTRACK or other == Defs.MSTATION
	return other == Defs.TRACK or other == Defs.STATION


func _track_orient(i: int) -> int:
	var x := city.lx(i)
	var z := city.lz(i)
	var k := city.lk(i)
	var hx := false
	var hz := false
	var mine := city.type[i]
	for d in [-1, 1]:
		if city.inb(x + d, z) and _links_track(mine, city.type[city.idx(x + d, z, k)]): hx = true
		if city.inb(x, z + d) and _links_track(mine, city.type[city.idx(x, z + d, k)]): hz = true
	if hx and not hz: return 1
	if hz and not hx: return 2
	return 0


func _rebuild_cables() -> void:
	var sts := []
	var used := []
	for k in Defs.LAYERS:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		sts.append(st)
		used.append(false)
	for l in city.links_power:
		var k := city.lk(l.x)
		LP.ribbon(sts[k], _anchor(l.x, true), _anchor(l.y, true), 0.04, Color("#26262b"))
		used[k] = true
	for l in city.links_water:
		var k := city.lk(l.x)
		LP.ribbon(sts[k], _anchor(l.x, false), _anchor(l.y, false), 0.1, Color("#3a9bdc"))
		used[k] = true
	for l in city.links_vert:
		# ปล่องลิฟต์แนวตั้งจากยอดลิฟต์ชั้นล่างขึ้นไปถึงชั้นบน (วาดอยู่กับชั้นล่าง)
		var k := city.lk(l.x)
		var lo := _cell_center(l.x) + Vector3(0, 1.08, 0)
		var hi := _cell_center(l.y)
		if city.lk(l.y) == 3:   # ปล่องลงใต้น้ำ: จากพื้นดินลงไปที่ระดับชั้นใต้น้ำ
			hi = _cell_center(l.x)
			lo = Vector3(hi.x, Defs.LAYER_Y[3] + 1.08, hi.z)
		LP.box(sts[k], (lo + hi) * 0.5, Vector3(0.16, hi.y - lo.y, 0.16), Color("#7fd6cf"))
		used[k] = true
	for k in Defs.LAYERS:
		(cables[k] as MeshInstance3D).mesh = sts[k].commit() if used[k] else null


func _refresh_text() -> void:
	var s := city.stats
	var hrs := day_t * 24.0
	var L: Array = []
	L.append("เงิน: %s" % ("ไม่จำกัด" if city.sandbox else str(int(city.money))))
	L.append("รายได้ต่อรอบ: %+d" % int(s.get("income", 0)))
	L.append("ประชากร: %d" % int(s.get("pop", 0)))
	L.append("เวลา: %02d:%02d" % [int(hrs), int(fposmod(hrs, 1.0) * 60.0)])
	L.append("ไฟฟ้า: %d / %d" % [int(s.get("pw_dem", 0)), int(s.get("pw_cap", 0))])
	L.append("น้ำประปา: %d / %d" % [int(s.get("wt_dem", 0)), int(s.get("wt_cap", 0))])
	L.append("ขยะ: %d / %d" % [int(s.get("ws_dem", 0)), int(s.get("ws_cap", 0))])
	L.append("น้ำเสีย: %d / %d" % [int(s.get("sew_dem", 0)), int(s.get("sew_cap", 0))])
	L.append("รถติด: %d%%" % int(float(s.get("cong", 0.0)) * 100.0))
	L.append("รถไฟ: %d / %d" % [int(s.get("metro", 0)), int(s.get("metro_cap", 0))])
	L.append("รถไฟแม่เหล็ก: %d / %d" % [int(s.get("maglev", 0)), int(s.get("maglev_cap", 0))])
	L.append("ยานอวกาศรับส่ง: %d / %d" % [int(s.get("shuttle", 0)), int(s.get("shuttle_cap", 0))])
	L.append("รายได้ค้าปลีก: +%d" % int(s.get("retail", 0)))
	L.append("รายได้ส่งออก: +%d" % int(s.get("export", 0)))
	L.append("รายได้ขายส่ง: +%d" % int(s.get("dump", 0)))
	L.append("รายได้ท่องเที่ยว: +%d" % int(s.get("tourism", 0)))
	L.append("ความพึงพอใจ: %d / 100" % int(s.get("sat", 60.0)))
	L.append("ภาษี อยู่อาศัย/การค้า/อุตสาหกรรม: %d%% / %d%% / %d%%" % [city.tax_res, city.tax_com, city.tax_ind])
	L.append("งบ การศึกษา/ปลอดภัย/สิ่งแวดล้อม: %d%% / %d%% / %d%%" % [city.bud_edu, city.bud_safe, city.bud_env])
	L.append("เงินกู้ค้างชำระ: $%d" % int(city.debt))
	L.append("พลังงานสะอาด: %d%%" % int(float(s.get("clean", 0.0)) * 100.0))
	L.append("ดัชนีสิ่งแวดล้อม: %d / 100" % int(s.get("eco", 0.0)))
	L.append("ทักษะประชากร: %d" % int(s.get("skill", 0.0)))
	_update_locks()
	_update_tracker()
	if int(s.get("ins", 0)) > 0 and not city.sandbox:
		L.append("ประกัน: %s" % Defs.INSURANCE[int(s["ins"])]["name"])
		L.append("เบี้ยประกัน: $%d ต่อรอบ (ลด %d%%)" % [int(s.get("premium", 0)), int(float(s.get("disc", 0.0)) * 100.0)])
		L.append("เคลมแล้ว: $%d" % int(s.get("claims", 0)))
		if int(s.get("ins_wait", 0)) > 0:
			L.append("รอประกันมีผล: %d รอบ" % int(s["ins_wait"]))
	if ins_btn != null:
		ins_btn.text = "ประกัน: —" if city.sandbox else "ประกัน: " + Defs.INSURANCE[int(s.get("ins", 0))]["name"]
	var fxd: Dictionary = s.get("fx", {})
	for k in fxd:
		L.append("%s: เหลือ %d วินาที" % [Defs.WEIRD_FX_NAMES.get(k, k), int(fxd[k]) * int(Defs.TICK_SECONDS)])
	if int(s.get("ruin_n", 0)) > 0:
		L.append("ซากอาคาร: %d หลัง" % int(s.get("ruin_n", 0)))
		L.append("ค่าซ่อมทั้งหมด: $%d" % int(s.get("ruin_cost", 0)))
	if int(s.get("fires", 0)) > 0:
		L.append("ไฟไหม้: %d จุด" % int(s.get("fires", 0)))
	if int(s.get("floods", 0)) > 0:
		L.append("น้ำท่วม: %d หลัง" % int(s.get("floods", 0)))
	if int(s.get("spill", 0)) > 0:
		L.append("น้ำมันรั่ว: %d" % int(s.get("spill", 0)))
	var line := "\n".join(L)
	stats_label.text = line
	_update_chips()
	var eco: float = s.get("eco", 0.0)
	eco_bar.value = eco
	eco_bar.modulate = Color(1.0, 0.4, 0.3).lerp(Color(0.35, 1.0, 0.45), eco / 100.0)
	if budget_root != null and budget_root.visible:
		_refresh_budget()
	toast_panel.visible = msg_t > 0.0
	toast_label.text = msg


func _toast(m: String) -> void:
	msg = m
	msg_t = 3.0
	_refresh_text()


func _process(delta: float) -> void:
	if in_menu:
		yaw += delta * 0.08
		_update_cam()
		day_t = fposmod(day_t + delta / DAY_LEN, 1.0)
		_update_daynight()
		menu_confirm_t = maxf(0.0, menu_confirm_t - delta)
		if menu_confirm_t <= 0.0 and menu_confirm != "":
			menu_confirm = ""
			_menu_refresh()
		return
	_update_disasters(delta)
	_update_weird(delta)
	_update_fx(delta)
	_update_ships(delta)
	tick_timer += delta
	if tick_timer >= Defs.TICK_SECONDS:
		tick_timer = 0.0
		city.tick()
		for e in city.hazard_events:
			_toast(e)
		_drop_destroyed()
		_refresh()
	if msg_t > 0.0:
		msg_t -= delta
		if msg_t <= 0.0:
			_refresh_text()
	_update_movers(delta)
	_update_shuttles(delta)
	_update_peds(delta)
	_animate_farms(delta)
	_animate_hover()
	var ty: float = Defs.LAYER_Y[layer]
	if absf(focus.y - ty) > 0.005:
		focus.y = lerpf(focus.y, ty, 1.0 - exp(-7.0 * delta))
		_update_cam()
	day_t = fposmod(day_t + delta / DAY_LEN, 1.0)
	_update_daynight()
	ui_t += delta
	if ui_t >= 0.5:
		ui_t = 0.0
		_refresh_text()
	autosave_t += delta
	if autosave_t >= 30.0:
		autosave_t = 0.0
		_save_game(true)


# ---------------------------------------------------------------- UI
func _on_mute(on: bool, btn: Button) -> void:
	AudioServer.set_bus_mute(0, on)
	btn.text = "เสียง: ปิด" if on else "เสียง: เปิด"


# เลือกชั้นที่จะดู/สร้าง: ชั้นที่สูงกว่าถูกซ่อน (มองจากฟ้าจะเห็นพื้นดินอยู่ข้างล่าง)
func _apply_layer_view() -> void:
	for j in Defs.LAYERS:
		var below_j := (layer == 0 or layer == 3) and (j == 0 or j == 3)   # ใต้ดิน+ใต้น้ำแสดงด้วยกัน
		(layer_roots[j] as Node3D).visible = (j == layer) or (layer == 2 and j == 1) or below_j
	if space_deco != null:
		space_deco.visible = layer == 4
	for t in tool_btns:
		var b: Button = tool_btns[t]
		if Defs.INFO.has(t):
			_set_tool_text(b, str(Defs.INFO[t]["name"]), "$%d" % int(round(city.cost_at(t, _price_layer(t)))))
	if cat_tabs.size() > 0:
		_refresh_toolbar()


const LAYER_BTN_NAMES := {4: "อวกาศ", 2: "ฟ้า", 1: "พื้นดิน", 0: "ใต้ดิน/น้ำ"}


func _set_layer(k: int) -> void:
	_play("click")
	focus.x += _layer_off(k) - _layer_off(layer)
	layer = k
	_sel_clear()
	cursor.visible = false
	last_cell = Vector2i(-1, -1)
	_apply_layer_view()
	_update_daynight()
	_toast("ชั้น: " + ("ใต้ดิน + ใต้น้ำ (ใต้แผ่นดินเป็นใต้ดิน ใต้ผืนน้ำเป็นใต้น้ำ)" if k == 0 else Defs.LAYER_NAMES[k]))


func _set_tool(t: int) -> void:
	_play("click")
	cur_tool = t
	_clear_bp()
	_sel_clear()
	cursor.visible = false


const CATEGORIES := [
	["ก่อสร้าง", [Defs.ROAD, Defs.HOUSE, Defs.CONDO, Defs.BUNKER, Defs.SEADOME, Defs.SPACEHAB, Defs.SHOP, Defs.MALL]],
	["ท่องเที่ยว", [Defs.HOTEL, Defs.HELIPAD, Defs.BEACHRESORT, Defs.SKIRESORT, Defs.CRYSTALCAVE, Defs.AQUARIUM, Defs.OBSERVATORY]],
	["สาธารณูปโภค", [Defs.POLE, Defs.PIPE, Defs.POWER, Defs.HYDRO, Defs.WIND, Defs.GEOTHERMAL, Defs.TIDAL, Defs.SOLARARRAY, Defs.WATER, Defs.CLOUDWATER, Defs.DESAL, Defs.ICEPLANT, Defs.LANDFILL, Defs.RECYCLE]],
	["สิ่งแวดล้อม", [Defs.SOLAR, Defs.WASTEWATER, Defs.PARK, Defs.PLANT]],
	["ขนส่ง", [Defs.LANE, Defs.CURVE, Defs.HIGHWAY, Defs.EXPRESSWAY, Defs.LIFT, Defs.STATION, Defs.TRACK, Defs.MSTATION, Defs.MTRACK, Defs.SHUTTLEPORT]],
	["บริการ", [Defs.FIRESTATION, Defs.WARNCENTER, Defs.SCHOOL, Defs.UNIVERSITY]],
	["ผลิต/ค้าขาย", [Defs.LUMBER, Defs.FISHERY, Defs.MINE, Defs.FARM, Defs.SEAFARM, Defs.DEEPFISH, Defs.OILRIG, Defs.GASRIG, Defs.ASTEROIDMINE, Defs.FACTORY, Defs.EXPORT, Defs.PORT, Defs.AIRFIELD, Defs.AIRPORT, Defs.LAUNCHPAD]],
]
var cur_cat := 0
var cat_tabs := []


# ชั้นนี้สร้างชนิด t ได้ไหม (ปลูกต้นไม้ได้ทุกชั้นยกเว้นใต้ดิน)
func _allowed_here(t: int) -> bool:
	if t == Defs.PLANT:
		return layer == 1 or layer == 2
	if layer == 0 or layer == 3:
		return Defs.LAYER_ALLOWED[0].has(t) or Defs.LAYER_ALLOWED[3].has(t)
	return Defs.LAYER_ALLOWED[layer].has(t)



func _big_button(text: String, size: Vector2, fs: int) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = size
	b.add_theme_font_size_override("font_size", fs)
	return b


func _set_category(ci: int) -> void:
	cur_cat = ci
	_refresh_toolbar()


# แสดงเฉพาะปุ่ม/แท็บที่ชั้นปัจจุบันสร้างได้
func _refresh_toolbar() -> void:
	var first_ok := -1
	for j in CATEGORIES.size():
		var any := false
		for t in CATEGORIES[j][1]:
			if _allowed_here(t):
				any = true
		if j < cat_tabs.size():
			(cat_tabs[j] as Button).visible = any
		if any and first_ok < 0:
			first_ok = j
	var cat_ok := false
	for t in CATEGORIES[cur_cat][1]:
		if _allowed_here(t):
			cat_ok = true
	if not cat_ok and first_ok >= 0:
		cur_cat = first_ok
		(cat_tabs[cur_cat] as Button).button_pressed = true
	for j in cat_btns:
		for k in cat_btns[j].size():
			var t: int = CATEGORIES[j][1][k]
			(cat_btns[j][k] as Button).visible = (j == cur_cat) and _allowed_here(t)
	# เครื่องมือที่เลือกอยู่ใช้ไม่ได้ในชั้นนี้ -> กลับไปโหมดเลื่อนดู
	if cur_tool != Defs.PAN and cur_tool != Defs.BULLDOZE and not _allowed_here(cur_tool):
		cur_tool = Defs.PAN
		(tool_btns[Defs.PAN] as Button).button_pressed = true


# ---------------------------------------------------------------- UI ใหม่: ไอคอน + หน้ารายละเอียด + ปุ่มภาพโมเดล
class IconDraw extends Control:
	var kind := ""
	var col := Color.WHITE

	func _init(k: String = "", c: Color = Color.WHITE) -> void:
		kind = k
		col = c
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var s := minf(size.x, size.y)
		var o := Vector2((size.x - s) * 0.5, (size.y - s) * 0.5)
		var dark := Color(0, 0, 0, 0.35)
		match kind:
			"money":
				draw_circle(o + Vector2(0.5, 0.5) * s, s * 0.46, Color("#d99a1e"))
				draw_circle(o + Vector2(0.5, 0.5) * s, s * 0.36, Color("#ffd85a"))
				draw_string(ThemeDB.fallback_font, o + Vector2(0.30, 0.71) * s, "$", HORIZONTAL_ALIGNMENT_LEFT, -1, int(s * 0.62), Color("#9a6a10"))
			"pop":
				draw_circle(o + Vector2(0.5, 0.28) * s, s * 0.18, col)
				draw_colored_polygon(_pts(o, s, [[0.14, 0.95], [0.18, 0.64], [0.36, 0.5], [0.64, 0.5], [0.82, 0.64], [0.86, 0.95]]), col)
			"power":
				draw_colored_polygon(_pts(o, s, [[0.62, 0.02], [0.18, 0.56], [0.44, 0.56], [0.36, 0.98], [0.84, 0.4], [0.56, 0.4]]), col)
			"water", "sewage":
				draw_circle(o + Vector2(0.5, 0.64) * s, s * 0.28, col)
				draw_colored_polygon(_pts(o, s, [[0.5, 0.04], [0.24, 0.52], [0.76, 0.52]]), col)
				if kind == "sewage":
					draw_circle(o + Vector2(0.5, 0.64) * s, s * 0.12, dark)
				else:
					draw_circle(o + Vector2(0.42, 0.6) * s, s * 0.07, Color(1, 1, 1, 0.55))
			"waste":
				draw_rect(Rect2(o + Vector2(0.24, 0.3) * s, Vector2(0.52, 0.64) * s), col)
				draw_rect(Rect2(o + Vector2(0.16, 0.18) * s, Vector2(0.68, 0.1) * s), col.lightened(0.15))
				draw_rect(Rect2(o + Vector2(0.4, 0.08) * s, Vector2(0.2, 0.1) * s), col.lightened(0.15))
				for k in 3:
					draw_rect(Rect2(o + Vector2(0.34 + 0.12 * k, 0.4) * s, Vector2(0.04, 0.44) * s), dark)
			"traffic":
				draw_rect(Rect2(o + Vector2(0.06, 0.46) * s, Vector2(0.88, 0.3) * s), col)
				draw_colored_polygon(_pts(o, s, [[0.24, 0.46], [0.34, 0.24], [0.66, 0.24], [0.78, 0.46]]), col.lightened(0.1))
				draw_circle(o + Vector2(0.28, 0.78) * s, s * 0.12, Color("#2b2f38"))
				draw_circle(o + Vector2(0.72, 0.78) * s, s * 0.12, Color("#2b2f38"))
			"eco":
				draw_colored_polygon(_pts(o, s, [[0.12, 0.9], [0.16, 0.5], [0.4, 0.16], [0.88, 0.1], [0.84, 0.54], [0.56, 0.84], [0.3, 0.88]]), col)
				draw_line(o + Vector2(0.14, 0.88) * s, o + Vector2(0.62, 0.38) * s, dark, s * 0.06)
			"skill":
				draw_colored_polygon(_pts(o, s, [[0.5, 0.16], [0.98, 0.4], [0.5, 0.64], [0.02, 0.4]]), col)
				draw_colored_polygon(_pts(o, s, [[0.24, 0.54], [0.5, 0.68], [0.76, 0.54], [0.76, 0.78], [0.5, 0.92], [0.24, 0.78]]), col.darkened(0.2))
			"sat":
				draw_circle(o + Vector2(0.5, 0.5) * s, s * 0.46, col)
				draw_circle(o + Vector2(0.36, 0.4) * s, s * 0.06, dark)
				draw_circle(o + Vector2(0.64, 0.4) * s, s * 0.06, dark)
				draw_arc(o + Vector2(0.5, 0.52) * s, s * 0.24, 0.25, PI - 0.25, 12, Color(0, 0, 0, 0.55), s * 0.07)
			"debt":
				draw_colored_polygon(_pts(o, s, [[0.5, 0.06], [0.96, 0.34], [0.04, 0.34]]), col)
				for k in 4:
					draw_rect(Rect2(o + Vector2(0.14 + 0.2 * k, 0.4) * s, Vector2(0.1, 0.36) * s), col.darkened(0.15))
				draw_rect(Rect2(o + Vector2(0.06, 0.8) * s, Vector2(0.88, 0.12) * s), col)
			"time":
				draw_circle(o + Vector2(0.5, 0.5) * s, s * 0.46, col)
				draw_circle(o + Vector2(0.5, 0.5) * s, s * 0.38, Color("#2b3550"))
				draw_line(o + Vector2(0.5, 0.5) * s, o + Vector2(0.5, 0.22) * s, col, s * 0.07)
				draw_line(o + Vector2(0.5, 0.5) * s, o + Vector2(0.72, 0.6) * s, col, s * 0.07)
			"menu":
				for k in 3:
					draw_rect(Rect2(o + Vector2(0.14, 0.2 + 0.26 * k) * s, Vector2(0.72, 0.12) * s), col)
			"info":
				draw_circle(o + Vector2(0.5, 0.5) * s, s * 0.44, Color(1, 1, 1, 0.22))
				draw_circle(o + Vector2(0.5, 0.28) * s, s * 0.07, col)
				draw_rect(Rect2(o + Vector2(0.44, 0.42) * s, Vector2(0.12, 0.34) * s), col)
			"quest":
				var pts := PackedVector2Array()
				for k in 10:
					var r := 0.46 if k % 2 == 0 else 0.2
					var a := -PI * 0.5 + TAU * float(k) / 10.0
					pts.append(o + Vector2(0.5 + cos(a) * r, 0.54 + sin(a) * r) * s)
				draw_colored_polygon(pts, col)
			"pan":
				draw_line(o + Vector2(0.5, 0.14) * s, o + Vector2(0.5, 0.86) * s, col, s * 0.08)
				draw_line(o + Vector2(0.14, 0.5) * s, o + Vector2(0.86, 0.5) * s, col, s * 0.08)
				draw_colored_polygon(_pts(o, s, [[0.5, 0.0], [0.38, 0.2], [0.62, 0.2]]), col)
				draw_colored_polygon(_pts(o, s, [[0.5, 1.0], [0.38, 0.8], [0.62, 0.8]]), col)
				draw_colored_polygon(_pts(o, s, [[0.0, 0.5], [0.2, 0.38], [0.2, 0.62]]), col)
				draw_colored_polygon(_pts(o, s, [[1.0, 0.5], [0.8, 0.38], [0.8, 0.62]]), col)
			"bulldoze":
				draw_rect(Rect2(o + Vector2(0.1, 0.5) * s, Vector2(0.56, 0.26) * s), col)
				draw_rect(Rect2(o + Vector2(0.3, 0.3) * s, Vector2(0.26, 0.22) * s), col.lightened(0.1))
				draw_colored_polygon(_pts(o, s, [[0.7, 0.34], [0.92, 0.34], [0.86, 0.82], [0.7, 0.82]]), col.darkened(0.15))
				draw_circle(o + Vector2(0.24, 0.8) * s, s * 0.11, Color("#2b2f38"))
				draw_circle(o + Vector2(0.52, 0.8) * s, s * 0.11, Color("#2b2f38"))

	func _pts(o: Vector2, s: float, arr: Array) -> PackedVector2Array:
		var out := PackedVector2Array()
		for p in arr:
			out.append(o + Vector2(p[0], p[1]) * s)
		return out


const CHIPS := [["money", Color("#ffd85a")], ["pop", Color("#ffd0a0")], ["power", Color("#ffd60a")], ["water", Color("#4aa8ff")], ["waste", Color("#c49a62")],
	["sewage", Color("#8fb36a")], ["traffic", Color("#ff8a7a")], ["eco", Color("#5fdc6a")], ["skill", Color("#c9a0ff")], ["sat", Color("#ffe27a")], ["debt", Color("#ffb070")], ["time", Color("#dfe8ff")]]
var chip_labels := {}
var status_panel: PanelContainer
var detail_root: Control
var menu_page: Control
var thumbs := {}
var icon_rects := {}
var thumbs_started := false


func _short(v: float) -> String:
	var a := absf(v)
	if a >= 1000000.0:
		return "%.1fM" % (v / 1000000.0)
	if a >= 10000.0:
		return "%.1fK" % (v / 1000.0)
	return str(int(v))


func _chip(name_k: String, text: String, col: Color = Color.WHITE) -> void:
	if chip_labels.has(name_k):
		var l: Label = chip_labels[name_k]
		l.text = text
		l.add_theme_color_override("font_color", col)


func _update_chips() -> void:
	if chip_labels.is_empty():
		return
	var s := city.stats
	var bad := Color("#ff8a7a")
	var inc := int(s.get("income", 0))
	_chip("money", "ไม่จำกัด" if city.sandbox else "%s %+d" % [_short(city.money), inc], Color("#a8ffaa") if (inc >= 0 or city.sandbox) else bad)
	_chip("pop", str(int(s.get("pop", 0))))
	for pair in [["power", "pw"], ["water", "wt"], ["waste", "ws"], ["sewage", "sew"]]:
		var d := int(s.get(pair[1] + "_dem", 0))
		var c := int(s.get(pair[1] + "_cap", 0))
		_chip(pair[0], "%d/%d" % [d, c], bad if d > c else Color.WHITE)
	var cong := float(s.get("cong", 0.0))
	_chip("traffic", "%d%%" % int(cong * 100.0), bad if cong > 0.6 else (Color("#ffd27a") if cong > 0.3 else Color.WHITE))
	var eco := float(s.get("eco", 0.0))
	_chip("eco", str(int(eco)), bad.lerp(Color("#8dffa0"), eco / 100.0))
	_chip("skill", str(int(s.get("skill", 0.0))))
	var sat := float(s.get("sat", 60.0))
	_chip("sat", str(int(sat)), bad.lerp(Color("#ffe27a"), clampf(sat / 50.0, 0.0, 1.0)) if sat < 50.0 else Color("#bfffa0"))
	var dbt := float(s.get("debt", 0.0))
	_chip("debt", _short(dbt), Color("#ffb070") if dbt > 0.0 else Color("#9aa4b4"))
	var hrs := day_t * 24.0
	_chip("time", "%02d:%02d" % [int(hrs), int(fposmod(hrs, 1.0) * 60.0)])


func _ignore_mouse(n: Node) -> void:
	if n is Control:
		(n as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	for c in n.get_children():
		_ignore_mouse(c)


func _make_tappable(c: Control, cb: Callable) -> void:
	c.mouse_filter = Control.MOUSE_FILTER_STOP
	c.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and (e as InputEventMouseButton).pressed and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			cb.call())


func _make_modal(w: float, h: float) -> Array:
	var cl := CanvasLayer.new()
	cl.layer = 15
	add_child(cl)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	root.visible = false
	cl.add_child(root)
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.6)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(shade)
	var pc := PanelContainer.new()
	pc.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	pc.offset_left = -w * 0.5
	pc.offset_right = w * 0.5
	pc.offset_top = -h * 0.5
	pc.offset_bottom = h * 0.5
	var ps := StyleBoxFlat.new()
	ps.bg_color = Color(0.1, 0.13, 0.17, 0.97)
	ps.set_corner_radius_all(10)
	ps.set_content_margin_all(14)
	pc.add_theme_stylebox_override("panel", ps)
	root.add_child(pc)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	pc.add_child(v)
	return [root, v]


func _show_modal(root: Control) -> void:
	_play("click")
	quest_open = true
	touches.clear()
	pinching = false
	root.visible = true


func _hide_modal(root: Control) -> void:
	_play("click")
	quest_open = false
	root.visible = false


func _open_details() -> void:
	_refresh_text()
	_show_modal(detail_root)


var curve_btn: Button
var budget_root: Control
var budget_sum: Label
var budget_vals := {}
const BUDGET_ROWS := [
	["tax_res", "ภาษีที่อยู่อาศัย", 1, 0, 20],
	["tax_com", "ภาษีการค้า/ท่องเที่ยว", 1, 0, 20],
	["tax_ind", "ภาษีอุตสาหกรรม/ส่งออก", 1, 0, 20],
	["bud_edu", "งบการศึกษา", 10, 0, 150],
	["bud_safe", "งบความปลอดภัย", 10, 0, 150],
	["bud_env", "งบสิ่งแวดล้อม", 10, 0, 150],
]


func _build_budget() -> void:
	var mv := _make_modal(960.0, 600.0)
	budget_root = mv[0]
	var v: VBoxContainer = mv[1]
	var title := Label.new()
	title.text = "งบประมาณและภาษี"
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", Color("#ffd98a"))
	v.add_child(title)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 18)
	v.add_child(hb)
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(500, 0)
	left.add_theme_constant_override("separation", 6)
	hb.add_child(left)
	for r in BUDGET_ROWS:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		var nm := Label.new()
		nm.text = r[1]
		nm.custom_minimum_size = Vector2(250, 0)
		nm.add_theme_font_size_override("font_size", 23)
		row.add_child(nm)
		var minus := _big_button("−", Vector2(64, 50), 28)
		minus.pressed.connect(_adjust_budget.bind(r[0], -int(r[2]), int(r[3]), int(r[4])))
		row.add_child(minus)
		var val := Label.new()
		val.custom_minimum_size = Vector2(86, 0)
		val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		val.add_theme_font_size_override("font_size", 25)
		row.add_child(val)
		budget_vals[r[0]] = val
		var plus := _big_button("+", Vector2(64, 50), 28)
		plus.pressed.connect(_adjust_budget.bind(r[0], int(r[2]), int(r[3]), int(r[4])))
		row.add_child(plus)
		left.add_child(row)
	var loan := HBoxContainer.new()
	loan.add_theme_constant_override("separation", 8)
	var b1 := _big_button("กู้ +$%d" % Defs.LOAN_STEP, Vector2(238, 52), 23)
	b1.pressed.connect(_do_loan.bind(true))
	var b2 := _big_button("คืน $%d" % Defs.LOAN_STEP, Vector2(238, 52), 23)
	b2.pressed.connect(_do_loan.bind(false))
	loan.add_child(b1)
	loan.add_child(b2)
	left.add_child(loan)
	budget_sum = Label.new()
	budget_sum.add_theme_font_size_override("font_size", 21)
	budget_sum.custom_minimum_size = Vector2(380, 0)
	hb.add_child(budget_sum)
	var hint := Label.new()
	hint.text = "ภาษีธุรกิจเกิน ~14% รายได้จะลดลง / ภาษีที่อยู่อาศัยสูงทำให้ไม่พอใจ / งบความปลอดภัยสูงลดความเสียหายภัยพิบัติ / งบการศึกษาและสิ่งแวดล้อมเพิ่มทักษะและพื้นที่สีเขียว"
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.custom_minimum_size = Vector2(900, 0)
	hint.add_theme_font_size_override("font_size", 18)
	hint.add_theme_color_override("font_color", Color("#9fb0c8"))
	v.add_child(hint)
	var close := _big_button("ปิด", Vector2(880, 56), 26)
	close.pressed.connect(_hide_modal.bind(budget_root))
	v.add_child(close)


func _adjust_budget(key: String, delta: int, lo: int, hi: int) -> void:
	_play("click")
	city.set(key, clampi(int(city.get(key)) + delta, lo, hi))
	city.tick(false)
	_refresh_budget()
	_update_chips()


func _do_loan(take: bool) -> void:
	_play("click")
	var msg: String = city.borrow(float(Defs.LOAN_STEP)) if take else city.repay(float(Defs.LOAN_STEP))
	if msg != "":
		_toast(msg)
	city.tick(false)
	_refresh_budget()
	_update_chips()


func _refresh_budget() -> void:
	if budget_root == null:
		return
	for r in BUDGET_ROWS:
		budget_vals[r[0]].text = "%d%%" % int(city.get(r[0]))
	var s := city.stats
	var sat := int(s.get("sat", 60.0))
	var mood := "มีความสุข" if sat >= 75 else ("พอใจ" if sat >= 50 else ("ไม่พอใจ" if sat >= 30 else "ประท้วง"))
	var L: Array = []
	L.append("ความพึงพอใจ %d / 100 (%s)" % [sat, mood])
	L.append("— รายรับต่อรอบ —")
	L.append("ภาษีที่อยู่อาศัย  +%d" % int(s.get("res_rev", 0)))
	L.append("ภาษีการค้า  +%d" % int(s.get("com_rev", 0)))
	L.append("ภาษีอุตสาหกรรม  +%d" % int(s.get("ind_rev", 0)))
	L.append("ค่าโดยสารขนส่ง  +%d" % int(s.get("fare", 0)))
	L.append("— รายจ่ายต่อรอบ —")
	L.append("บำรุงอาคาร  -%d" % int(s.get("upkeep", 0)))
	L.append("ประกัน/ค่าปรับ  -%d" % int(float(s.get("premium", 0)) + float(s.get("fine", 0))))
	L.append("งบการศึกษา / ปลอดภัย / สิ่งแวดล้อม  -%d / -%d / -%d" % [int(s.get("exp_edu", 0)), int(s.get("exp_safe", 0)), int(s.get("exp_env", 0))])
	L.append("ดอกเบี้ยเงินกู้  -%d" % int(s.get("interest", 0)))
	L.append("สุทธิต่อรอบ  %+d" % int(s.get("income", 0)))
	L.append("เงินกู้ $%d / เพดาน $%d" % [int(city.debt), int(s.get("debt_max", 0))])
	budget_sum.text = "\n".join(L)


func _open_budget() -> void:
	_refresh_budget()
	_show_modal(budget_root)


func _open_menu_page() -> void:
	_refresh_text()
	_show_modal(menu_page)


# ปิดหน้านี้แล้วทำงานต่อ (ใช้กับปุ่มในหน้าเมนู)
func _then(f: Callable) -> Callable:
	return func():
		quest_open = false
		menu_page.visible = false
		f.call()


func _icon_button(kind: String, size: Vector2, icon_px: float, col: Color) -> Button:
	var b := Button.new()
	b.custom_minimum_size = size
	var ic := IconDraw.new(kind, col)
	ic.set_anchors_preset(Control.PRESET_CENTER)
	ic.offset_left = -icon_px * 0.5
	ic.offset_right = icon_px * 0.5
	ic.offset_top = -icon_px * 0.5
	ic.offset_bottom = icon_px * 0.5
	b.add_child(ic)
	return b


func _set_tool_text(b: Button, name_t: String, price_t: String) -> void:
	if b.has_meta("nl"):
		(b.get_meta("nl") as Label).text = name_t
		(b.get_meta("pl") as Label).text = price_t
	else:
		b.text = name_t + "\n" + price_t


func _tool_button(t: int, name_t: String, price_t: String, kind: String, group: ButtonGroup) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(142, 124)
	b.toggle_mode = true
	b.button_group = group
	b.pressed.connect(_set_tool.bind(t))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.18, 0.42, 0.34, 0.95)
	sb.set_border_width_all(4)
	sb.border_color = Color("#ffd98a")
	sb.set_corner_radius_all(6)
	b.add_theme_stylebox_override("pressed", sb)
	b.add_theme_stylebox_override("hover_pressed", sb)
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 0)
	b.add_child(v)
	if kind != "":
		var ic := IconDraw.new(kind, Color("#e8f0ff") if kind == "pan" else Color("#ffb04a"))
		ic.custom_minimum_size = Vector2(64, 70)
		ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(ic)
	else:
		var tr := TextureRect.new()
		tr.custom_minimum_size = Vector2(78, 72)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if thumbs.has(t):
			tr.texture = thumbs[t]
		icon_rects[t] = tr
		v.add_child(tr)
	var nl := Label.new()
	nl.text = name_t
	nl.add_theme_font_size_override("font_size", 18)
	nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nl.clip_text = true
	nl.custom_minimum_size = Vector2(134, 0)
	nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(nl)
	var pl := Label.new()
	pl.text = price_t
	pl.add_theme_font_size_override("font_size", 19)
	pl.add_theme_color_override("font_color", Color("#ffd98a"))
	pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(pl)
	b.set_meta("nl", nl)
	b.set_meta("pl", pl)
	tool_btns[t] = b
	return b


func _thumb_mesh(t: int) -> Mesh:
	if t == Defs.PLANT:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var rng := RandomNumberGenerator.new()
		rng.seed = 3
		LP._tree(st, Vector3(-0.2, 0, 0), 1.5, rng)
		LP._tree(st, Vector3(0.22, 0, 0.14), 1.1, rng)
		return st.commit()
	if t == Defs.CURVE:
		return LP.build(t, 3)
	if t == Defs.HIGHWAY or t == Defs.EXPRESSWAY:
		return LP.build(t, 5)
	return LP.build(t, 7)


# วาดภาพโมเดลของอาคารแต่ละชนิดเป็นไอคอนปุ่ม (เรนเดอร์ครั้งเดียวตอนเปิดเกม)
func _make_thumbs() -> void:
	if thumbs_started or DisplayServer.get_name() == "headless":
		return
	thumbs_started = true
	var vp := SubViewport.new()
	vp.size = Vector2i(168, 168)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	vp.add_child(cam)
	var e := Environment.new()
	e.background_mode = Environment.BG_CLEAR_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("#e4eaff")
	e.ambient_light_energy = 0.8
	cam.environment = e
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, 38, 0)
	vp.add_child(sun)
	var mi := _mi()
	mi.material_override = plain_vc
	vp.add_child(mi)
	var plate := _mi()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.1, 0.06, 1.1)
	plate.mesh = bm
	plate.position = Vector3(0, -0.03, 0)
	var pm := StandardMaterial3D.new()
	pm.roughness = 1.0
	plate.material_override = pm
	vp.add_child(plate)
	var types := icon_rects.keys()
	for t in types:
		var m := _thumb_mesh(t)
		mi.mesh = m
		var n := 0
		var only := -1
		for k in Defs.LAYERS:
			if Defs.LAYER_ALLOWED[k].has(t):
				n += 1
				only = k
		var pc := Color("#79c46a")
		if n == 1:
			pc = {0: Color("#7a5a3a"), 2: Color("#bfe0f5"), 3: Color("#2f6f9f"), 4: Color("#3a4068")}.get(only, pc)
		pm.albedo_color = pc
		var ab := m.get_aabb()
		var c := ab.get_center()
		cam.size = maxf(ab.size.length() * 0.95, 1.7)
		cam.look_at_from_position(c + Vector3(1.0, 0.95, 1.0).normalized() * 20.0, c, Vector3.UP)
		await get_tree().process_frame
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img := vp.get_texture().get_image()
		if img != null:
			var tex := ImageTexture.create_from_image(img)
			thumbs[t] = tex
			if icon_rects.has(t) and is_instance_valid(icon_rects[t]):
				(icon_rects[t] as TextureRect).texture = tex
	vp.queue_free()


func _build_details() -> void:
	var mv := _make_modal(900.0, 600.0)
	detail_root = mv[0]
	var v: VBoxContainer = mv[1]
	var title := Label.new()
	title.text = "รายละเอียดเมือง"
	title.add_theme_font_size_override("font_size", 32)
	title.add_theme_color_override("font_color", Color("#ffd98a"))
	v.add_child(title)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(860, 430)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	var inner := VBoxContainer.new()
	inner.custom_minimum_size = Vector2(840, 0)
	sc.add_child(inner)
	stats_label = Label.new()
	stats_label.add_theme_font_size_override("font_size", 28)
	stats_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stats_label.custom_minimum_size = Vector2(840, 0)
	inner.add_child(stats_label)
	eco_bar = ProgressBar.new()
	eco_bar.max_value = 100.0
	eco_bar.show_percentage = false
	eco_bar.custom_minimum_size = Vector2(840, 20)
	inner.add_child(eco_bar)
	var close := _big_button("ปิด", Vector2(860, 60), 28)
	close.pressed.connect(_hide_modal.bind(detail_root))
	v.add_child(close)


func _build_menu_page() -> void:
	var mv := _make_modal(920.0, 700.0)
	menu_page = mv[0]
	var v: VBoxContainer = mv[1]
	var title := Label.new()
	title.text = "เมนู"
	title.add_theme_font_size_override("font_size", 32)
	title.add_theme_color_override("font_color", Color("#ffd98a"))
	v.add_child(title)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	v.add_child(grid)
	var add := func(text: String, f: Callable, close_after: bool) -> Button:
		var b := _big_button(text, Vector2(285, 66), 24)
		if not f.is_null():
			b.pressed.connect(_then(f) if close_after else f)
		grid.add_child(b)
		return b
	add.call("บันทึกเกม", _save_game.bind(false), false)
	add.call("กลับหน้าแรก", _open_menu, true)
	var mute: Button = add.call("เสียง: เปิด", Callable(), false)
	mute.toggle_mode = true
	mute.toggled.connect(_on_mute.bind(mute))
	add.call("เควสต์ทั้งหมด", _open_quests, true)
	curve_btn = add.call("โลกโค้ง: เปิด", Callable(), false)
	curve_btn.toggle_mode = true
	curve_btn.button_pressed = not curve_on
	curve_btn.toggled.connect(func(off: bool):
		curve_on = not off
		curve_btn.text = "โลกโค้ง: ปิด" if off else "โลกโค้ง: เปิด"
		BendMat.set_enabled(curve_on)
		_play("click"))
	add.call("งบประมาณ/ภาษี", _open_budget, true)
	disaster_btn = add.call("ภัยพิบัติ: เปิด" if disasters_on else "ภัยพิบัติ: ปิด", Callable(), false)
	disaster_btn.toggle_mode = true
	disaster_btn.button_pressed = not disasters_on
	disaster_btn.toggled.connect(func(off: bool):
		disasters_on = not off
		disaster_btn.text = "ภัยพิบัติ: ปิด" if off else "ภัยพิบัติ: เปิด"
		if off:
			pending = {}
		_play("click"))
	add.call("ทดสอบภัย", _force_disaster, true)
	add.call("ซ่อมทั้งหมด", _repair_all, true)
	ins_btn = add.call("ประกัน: ไม่มี", _cycle_insurance, false)
	weird_btn = add.call("แปลก: เปิด", Callable(), false)
	weird_btn.toggle_mode = true
	weird_btn.button_pressed = not weird_on
	weird_btn.toggled.connect(func(off: bool):
		weird_on = not off
		weird_btn.text = "แปลก: ปิด" if off else "แปลก: เปิด"
		if off:
			weird_plan = {}
		_play("click"))
	add.call("สุ่มเรื่องแปลก", _force_weird, true)
	var close := _big_button("ปิด", Vector2(880, 62), 28)
	close.pressed.connect(_hide_modal.bind(menu_page))
	v.add_child(close)


func _build_ui() -> void:
	var ui := CanvasLayer.new()
	add_child(ui)
	ui_root = Control.new()
	ui_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(ui_root)
	_build_details()
	_build_menu_page()
	_build_budget()

	# ซ้ายบน: แถบไอคอนสถานะ (กดเพื่อดูรายละเอียดทั้งหมด) + แท็บหมวดอาคาร
	var lbox := VBoxContainer.new()
	lbox.position = Vector2(10, 10)
	lbox.add_theme_constant_override("separation", 6)
	lbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_root.add_child(lbox)
	status_panel = PanelContainer.new()
	status_panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	lbox.add_child(status_panel)
	var sh := HBoxContainer.new()
	sh.add_theme_constant_override("separation", 10)
	status_panel.add_child(sh)
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 4)
	sh.add_child(grid)
	for ch in CHIPS:
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 4)
		var ic := IconDraw.new(ch[0], ch[1])
		ic.custom_minimum_size = Vector2(34, 34)
		hb.add_child(ic)
		var lb := Label.new()
		lb.add_theme_font_size_override("font_size", 23)
		lb.custom_minimum_size = Vector2(66, 0)
		hb.add_child(lb)
		grid.add_child(hb)
		chip_labels[ch[0]] = lb
	var info := IconDraw.new("info", Color("#dfe8ff"))
	info.custom_minimum_size = Vector2(36, 36)
	info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sh.add_child(info)
	_ignore_mouse(status_panel)
	_make_tappable(status_panel, _open_details)

	# ข้อความแจ้งเตือน (กลางล่าง เหนือแถบเครื่องมือ)
	toast_panel = PanelContainer.new()
	toast_panel.visible = false
	ui_root.add_child(toast_panel)
	toast_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	toast_panel.offset_top = -205.0
	toast_panel.offset_bottom = -150.0
	toast_panel.offset_left = -520.0
	toast_panel.offset_right = 520.0
	sel_bar = PanelContainer.new()
	sel_bar.visible = false
	ui_root.add_child(sel_bar)
	sel_bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	sel_bar.offset_top = -285.0
	sel_bar.offset_bottom = -215.0
	sel_bar.offset_left = -430.0
	sel_bar.offset_right = 430.0
	var sh2 := HBoxContainer.new()
	sh2.add_theme_constant_override("separation", 14)
	sel_bar.add_child(sh2)
	sel_label = Label.new()
	sel_label.add_theme_font_size_override("font_size", 28)
	sel_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sel_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	sh2.add_child(sel_label)
	var ok_b := _big_button("ยืนยัน", Vector2(170, 60), 28)
	ok_b.pressed.connect(_sel_confirm)
	sh2.add_child(ok_b)
	var no_b := _big_button("ยกเลิก", Vector2(150, 60), 28)
	no_b.pressed.connect(_sel_clear)
	sh2.add_child(no_b)
	toast_label = Label.new()
	toast_label.add_theme_font_size_override("font_size", 26)
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_label.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	toast_panel.add_child(toast_label)

	# ขวาบน: ปุ่มเมนูรวม + ปุ่มเลือกชั้น
	var vb := VBoxContainer.new()
	ui_root.add_child(vb)
	vb.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	vb.offset_left = -150.0
	vb.offset_right = -10.0
	vb.offset_top = 10.0
	var mb := _icon_button("menu", Vector2(140, 76), 46, Color("#e8f0ff"))
	mb.pressed.connect(_open_menu_page)
	vb.add_child(mb)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 12)
	vb.add_child(gap)
	var lgroup := ButtonGroup.new()
	for k in [4, 2, 1, 0]:
		var lb := _big_button(LAYER_BTN_NAMES[k], Vector2(140, 60), 25)
		lb.toggle_mode = true
		lb.button_group = lgroup
		if k == 1:
			lb.button_pressed = true
		lb.pressed.connect(_set_layer.bind(k))
		vb.add_child(lb)

	# บนกลางขวา: เป้าหมายเควสต์ข้อถัดไป (กดเพื่อดูทั้งหมด)
	var rbox := VBoxContainer.new()
	ui_root.add_child(rbox)
	rbox.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	rbox.offset_left = -520.0
	rbox.offset_right = -160.0
	rbox.offset_top = 10.0
	rbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tracker_panel = PanelContainer.new()
	rbox.add_child(tracker_panel)
	var th := HBoxContainer.new()
	th.add_theme_constant_override("separation", 8)
	tracker_panel.add_child(th)
	var qi := IconDraw.new("quest", Color("#ffd24a"))
	qi.custom_minimum_size = Vector2(36, 36)
	qi.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	th.add_child(qi)
	tracker_label = Label.new()
	tracker_label.add_theme_font_size_override("font_size", 22)
	tracker_label.custom_minimum_size = Vector2(290, 0)
	tracker_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	th.add_child(tracker_label)
	_ignore_mouse(tracker_panel)
	_make_tappable(tracker_panel, _open_quests)

	flash = ColorRect.new()
	flash.color = Color(1, 1, 1, 0)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(flash)
	flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# แท็บหมวดสิ่งก่อสร้าง (ซ้าย)
	var cb := VBoxContainer.new()
	cb.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	lbox.add_child(cb)
	var cgroup := ButtonGroup.new()
	for ci in CATEGORIES.size():
		var tb := _big_button(CATEGORIES[ci][0], Vector2(150, 52), 22)
		tb.toggle_mode = true
		tb.button_group = cgroup
		if ci == 0:
			tb.button_pressed = true
		tb.pressed.connect(_set_category.bind(ci))
		cb.add_child(tb)
		cat_tabs.append(tb)

	# แถบเครื่องมือด้านล่าง: [เลื่อนดู] [ปุ่มภาพโมเดลตามหมวด (เลื่อนได้)] [รื้อ]
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 8)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_root.add_child(bar)
	bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bar.offset_top = -136.0
	bar.offset_bottom = -6.0
	bar.offset_left = 6.0
	bar.offset_right = -6.0
	var group := ButtonGroup.new()
	var pan_b := _tool_button(Defs.PAN, "เลื่อนดู", "", "pan", group)
	pan_b.button_pressed = true
	bar.add_child(pan_b)
	var sc := ScrollContainer.new()
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	bar.add_child(sc)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	sc.add_child(hb)
	for ci in CATEGORIES.size():
		cat_btns[ci] = []
		for t in CATEGORIES[ci][1]:
			var nm := "ปลูกต้นไม้" if t == Defs.PLANT else str(Defs.INFO[t]["name"])
			var pr := ("$%d" % Defs.PLANT_COST) if t == Defs.PLANT else ""
			var b := _tool_button(t, nm, pr, "", group)
			hb.add_child(b)
			cat_btns[ci].append(b)
	bar.add_child(_tool_button(Defs.BULLDOZE, "รื้อ", "", "bulldoze", group))
	_set_category(0)
