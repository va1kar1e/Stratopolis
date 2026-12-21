extends Node3D
# ฉากหลัก: กล้อง, อินพุตสัมผัส, UI, และแสดงผลอาคารจากข้อมูลใน city.gd

const Defs = preload("res://scripts/defs.gd")
const City = preload("res://scripts/city.gd")
const LP = preload("res://scripts/lowpoly.gd")
const Sfx = preload("res://scripts/sfx.gd")
const Lang = preload("res://scripts/lang.gd")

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
var ground_mi := [null, null, null, null, null, null]
var dome_shell_mi: MeshInstance3D   # โดมกระจกทรงกลมกลางแมพดวงจันทร์ (เห็นเมื่อซูมออก)
var dome_wall_mi: MeshInstance3D    # กำแพงขอบโดม (เห็นทุกระยะ)
var terrain_mi := [null, null, null, null, null, null]
var space_deco: Node3D            # ดาวเคราะห์โลกและดวงดาว (เห็นเฉพาะตอนดูชั้นอวกาศ)
var earth_mi: MeshInstance3D
var fish_list: Array = []
var cloud_list: Array = []
var cat_btns := {}
var env: Environment
var sun: DirectionalLight3D
var glass_mat: BendMat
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
var bgm_pads: Array[AudioStreamPlayer] = []
var bgm_keys: Array[AudioStreamPlayer] = []
var bgm_plucks: Array[AudioStreamPlayer] = []
var bgm_bass: AudioStreamPlayer
var bgm_kick: AudioStreamPlayer
var bgm_snare: AudioStreamPlayer
var bgm_hat: AudioStreamPlayer
var bgm_cache := {}
var bgm_pad_idx := 0
var bgm_key_idx := 0
var bgm_pluck_idx := 0
var bgm_chord_t := 0.8
var bgm_beat_t := 0.25
var bgm_tick := 0
var bgm_step := 0
var bgm_group := ""
const AUDIO_CFG := "user://audio.cfg"
var audio_vols := {"Master": 1.0, "Music": 0.95, "SFX": 0.95, "Ambience": 0.85}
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
var sim_paused := false
var sim_speed := 1
var time_btns := {}
var lang_btn_menu: Button
var lang_btn_page: Button
var menu_sub_lbl: Label
var menu_tag_lbl: Label
var menu_page_title: Label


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
	cam.far = 700.0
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
	# โลกลอยบนท้องฟ้าดำเหนือขอบฟ้าดวงจันทร์ (ตำแหน่งตามกล้องใน _update_cam เห็นเมื่อซูมออก)
	earth_mi = _mi()
	earth_mi.mesh = LP.planet(90.0, 11)
	earth_mi.material_override = plain_vc
	earth_mi.scale = Vector3.ONE * 0.36
	space_deco.add_child(earth_mi)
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

	glass_mat = BendMat.make(true, false, true, true, Color.WHITE)
	window_on = BendMat.make(false, false, false, false, Color(0.75, 0.85, 0.95))
	window_on.emission = Color(1.0, 0.85, 0.5)
	window_on.emission_energy_multiplier = 0.0
	window_off = BendMat.make(false, false, false, false, Color(0.28, 0.32, 0.42))

	Lang.load_cfg()
	_setup_audio()
	_build_ui()
	_apply_layer_view()
	city.tick()
	_refresh()
	_rebuild_world()
	_update_daynight()
	_migrate_legacy_saves()
	_build_menu()
	_make_thumbs()
	get_viewport().size_changed.connect(_on_view_resized)
	_apply_safe_area()


# ---------------------------------------------------------------- เสียง & ดนตรี (Lo-fi / Warm Ambient)
const BGM_SETS := {
	"day": {
		"chords": [[53, 57, 60, 64], [52, 55, 59, 62], [50, 53, 57, 60], [48, 52, 55, 59]],
		"roots": [41, 40, 38, 36],
		"scale": [67, 69, 72, 74, 76, 79, 81, 84],
		"bpm": 106.0, "swing": 0.14,
		"kicks": [0, 3, 6], "snares": [2, 6], "hats": [0, 1, 2, 3, 4, 5, 6, 7],
		"play": 0.66,
		"motifs": [
			[0, -1, 2, 4, -1, 5, 4, 2],
			[2, 4, -1, 7, 5, -1, 4, 2],
		],
	},
	"night": {
		"chords": [[50, 53, 57, 60, 64], [45, 52, 55, 60], [46, 53, 57, 62], [48, 52, 55, 59]],
		"roots": [38, 33, 34, 36],
		"scale": [64, 67, 69, 72, 74, 76, 79],
		"bpm": 88.0, "swing": 0.16,
		"kicks": [0, 5], "snares": [2, 6], "hats": [0, 2, 3, 4, 6, 7],
		"play": 0.52,
		"motifs": [
			[0, -1, -1, 2, 4, -1, 3, -1],
			[4, -1, 3, 2, -1, 0, -1, 2],
		],
	},
	"under": {
		"chords": [[50, 53, 57, 60], [43, 50, 53, 57], [52, 55, 59, 62], [45, 52, 55, 59]],
		"roots": [38, 31, 40, 33],
		"scale": [62, 65, 67, 69, 72, 74, 77],
		"bpm": 92.0, "swing": 0.13,
		"kicks": [0, 4, 6], "snares": [2, 6], "hats": [0, 2, 4, 5, 6],
		"play": 0.58,
		"motifs": [
			[0, 2, -1, 3, -1, 2, 0, -1],
			[3, -1, 5, 4, -1, 2, 3, 0],
		],
	},
	"aqua": {
		"chords": [[48, 55, 59, 64], [55, 59, 62, 66], [45, 52, 55, 60], [53, 57, 60, 64]],
		"roots": [36, 43, 33, 41],
		"scale": [64, 67, 71, 72, 74, 76, 79, 83],
		"bpm": 95.0, "swing": 0.11,
		"kicks": [0, 3, 5], "snares": [2, 6], "hats": [0, 1, 2, 4, 5, 6],
		"play": 0.60,
		"motifs": [
			[0, -1, 3, 5, -1, 4, 2, -1],
			[2, -1, 4, 7, 5, -1, 3, 2],
		],
	},
	"space": {
		"chords": [[53, 57, 60, 64, 66], [55, 59, 62, 69], [52, 55, 59, 62], [48, 55, 59, 62, 64]],
		"roots": [41, 43, 40, 36],
		"scale": [66, 67, 71, 74, 76, 79, 83, 86],
		"bpm": 99.0, "swing": 0.12,
		"kicks": [0, 3, 6], "snares": [2, 6], "hats": [0, 1, 2, 3, 4, 5, 6, 7],
		"play": 0.62,
		"motifs": [
			[0, -1, 2, 5, -1, 4, 7, -1],
			[5, -1, 4, 2, -1, 3, 5, 4],
		],
	},
}


func _mk_player(stream: AudioStream, db: float, bus: String = Sfx.BUS_SFX) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.volume_db = db
	p.bus = bus
	add_child(p)
	return p


func _setup_audio() -> void:
	Sfx.setup_buses()
	sfx["place"] = _mk_player(Sfx.place_soft(), -6.0)
	sfx["place_road"] = _mk_player(Sfx.place_road(), -6.0)
	sfx["place_wire"] = _mk_player(Sfx.place_wire(), -7.0)
	sfx["place_pipe"] = _mk_player(Sfx.place_pipe(), -7.0)
	sfx["plant"] = _mk_player(Sfx.plant_tree(), -6.0)
	sfx["error"] = _mk_player(Sfx.error_soft(), -9.0)
	sfx["bulldoze"] = _mk_player(Sfx.bulldoze_soft(), -7.0)
	sfx["click"] = _mk_player(Sfx.soft_click(), -11.0)
	sfx["upgrade"] = _mk_player(Sfx.upgrade_chime(), -6.0)
	sfx["quest"] = _mk_player(Sfx.quest_fanfare(), -6.0)
	sfx["unlock"] = _mk_player(Sfx.unlock_chime(), -5.0)
	sfx["coin"] = _mk_player(Sfx.coin_chime(), -8.0)
	sfx["layer_up"] = _mk_player(Sfx.layer_whoosh(true), -9.0)
	sfx["layer_down"] = _mk_player(Sfx.layer_whoosh(false), -9.0)
	sfx["alarm"] = _mk_player(Sfx.alarm_warn(), -8.0)
	sfx["quake"] = _mk_player(Sfx.quake_rumble(), -5.0)
	sfx["sparkle"] = _mk_player(Sfx.magic_sparkle(), -6.0)
	sfx["ufo"] = _mk_player(Sfx.ufo_warble(), -8.0)
	sfx["whale"] = _mk_player(Sfx.whale_call(), -6.0)
	sfx["radar"] = _mk_player(Sfx.radar_ping(), -7.0)
	sfx["missile"] = _mk_player(Sfx.missile_launch(), -5.0)
	sfx["intercept"] = _mk_player(Sfx.intercept_pop(), -5.0)
	hum = _mk_player(Sfx.hum(), -44.0, Sfx.BUS_AMBIENCE)
	crickets = _mk_player(Sfx.crickets(), -80.0, Sfx.BUS_AMBIENCE)
	hum.play()
	crickets.play()
	for _i in 2:
		bgm_pads.append(_mk_player(null, -5.0, Sfx.BUS_MUSIC))
	for _i in 4:
		bgm_keys.append(_mk_player(null, -6.5, Sfx.BUS_MUSIC))
	for _i in 3:
		bgm_plucks.append(_mk_player(null, -7.0, Sfx.BUS_MUSIC))
	bgm_bass = _mk_player(null, -6.0, Sfx.BUS_MUSIC)
	bgm_kick = _mk_player(Sfx.lofi_kick(0.62), -9.0, Sfx.BUS_MUSIC)
	bgm_snare = _mk_player(Sfx.lofi_snare(0.38), -13.0, Sfx.BUS_MUSIC)
	bgm_hat = _mk_player(Sfx.lofi_hat(0.26), -14.0, Sfx.BUS_MUSIC)
	_load_audio_cfg()


func _play(key: String, pitch: float = 1.0) -> void:
	if not sfx.has(key):
		return
	var p: AudioStreamPlayer = sfx[key]
	p.pitch_scale = pitch * randf_range(0.96, 1.04)
	p.play()


func _bgm_target_group() -> String:
	if in_menu:
		return "night" if night > 0.55 else "day"
	match layer:
		0:
			return "under"
		3:
			return "aqua"
		4, 5:
			return "space"
		_:
			return "night" if night > 0.55 else "day"


func _bgm_get_pad(group: String, idx: int, midis: Array) -> AudioStreamWAV:
	var k := "pad_%s_%d" % [group, idx]
	if not bgm_cache.has(k):
		bgm_cache[k] = Sfx.pad_chord(midis, 9.2, 0.28)
	return bgm_cache[k]


func _bgm_get_key(midi: int) -> AudioStreamWAV:
	var k := "key_%d" % midi
	if not bgm_cache.has(k):
		bgm_cache[k] = Sfx.rhodes_note(midi, 2.2, 0.42)
	return bgm_cache[k]


func _bgm_get_pluck(midi: int) -> AudioStreamWAV:
	var k := "plk_%d" % midi
	if not bgm_cache.has(k):
		bgm_cache[k] = Sfx.marimba_note(midi, 0.52, 0.40)
	return bgm_cache[k]


func _bgm_get_bass(midi: int) -> AudioStreamWAV:
	var k := "bas_%d" % midi
	if not bgm_cache.has(k):
		bgm_cache[k] = Sfx.pluck_bass(midi, 0.42, 0.50)
	return bgm_cache[k]


func _update_bgm(delta: float) -> void:
	if bgm_pads.is_empty() or bgm_keys.is_empty() or bgm_plucks.is_empty():
		return
	var grp := _bgm_target_group()
	if grp != bgm_group:
		bgm_group = grp
		bgm_step = 0
		bgm_tick = 0
		bgm_beat_t = minf(bgm_beat_t, 0.25)
	var cfg: Dictionary = BGM_SETS[grp]
	var chords: Array = cfg["chords"]
	var roots: Array = cfg["roots"]
	var scale: Array = cfg["scale"]
	var eighth := 30.0 / float(cfg["bpm"])
	bgm_beat_t -= delta
	if bgm_beat_t > 0.0:
		return
	var sub := bgm_tick % 8
	var ci := int(bgm_tick / 16) % chords.size()
	var root: int = roots[ci]
	var is_new_chord := (bgm_tick % 16) == 0
	# แพดคอร์ดอบอุ่นปูพื้นทุก 2 ห้อง (16 โน้ตเขบ็ตหนึ่งชั้น)
	if is_new_chord:
		var pp: AudioStreamPlayer = bgm_pads[bgm_pad_idx]
		bgm_pad_idx = (bgm_pad_idx + 1) % bgm_pads.size()
		pp.stream = _bgm_get_pad(grp, ci, chords[ci])
		pp.volume_db = -7.5 if in_menu else -5.5
		pp.play()
	# จังหวะ Lo-fi เด้งๆ (เบาลงตอนอยู่หน้าเมนู)
	var vol_off := -5.5 if in_menu else 0.0
	if sub in cfg["kicks"]:
		bgm_kick.volume_db = -9.0 + vol_off
		bgm_kick.pitch_scale = randf_range(0.97, 1.03)
		bgm_kick.play()
	if sub in cfg["snares"] and (not in_menu or sub == 6):
		bgm_snare.volume_db = -13.0 + vol_off
		bgm_snare.pitch_scale = randf_range(0.95, 1.06)
		bgm_snare.play()
	if sub in cfg["hats"]:
		var accent := 0.0 if (sub % 2 == 1) else -3.5
		bgm_hat.volume_db = -14.5 + accent + vol_off
		bgm_hat.pitch_scale = randf_range(0.92, 1.08)
		bgm_hat.play()
	# เบสเด้งขี้เล่น (Root + Fifth + Octave hop)
	if sub == 0 or sub == 3 or sub == 5 or (sub == 7 and randf() < 0.55):
		var bm := root
		if sub == 3:
			bm = root + 7
		elif sub == 5:
			bm = root + 12
		elif sub == 7:
			bm = root + (10 if randf() < 0.5 else 7)
		bgm_bass.stream = _bgm_get_bass(bm)
		bgm_bass.volume_db = (-6.5 if sub == 0 else -9.0) + vol_off
		bgm_bass.play()
	# เมโลดี้ติดหู: เล่นแพตเทิร์นทำนองซ้ำสลับห้อง A/B + ลูกเล่นเล็กน้อยไม่ให้น่าเบื่อ
	var motifs: Array = cfg["motifs"]
	var bar_idx := int(bgm_tick / 8)
	var pat: Array = motifs[bar_idx % motifs.size()]
	var deg: int = int(pat[sub])
	if deg >= 0 and (not in_menu or randf() < 0.78):
		if randf() < 0.16:
			deg = clampi(deg + (1 if randf() < 0.5 else -1), 0, scale.size() - 1)
		var midi: int = scale[clampi(deg, 0, scale.size() - 1)]
		if (bar_idx % 2 == 0 and randf() < 0.72) or randf() < 0.45:
			var pk: AudioStreamPlayer = bgm_plucks[bgm_pluck_idx]
			bgm_pluck_idx = (bgm_pluck_idx + 1) % bgm_plucks.size()
			pk.stream = _bgm_get_pluck(midi)
			pk.volume_db = randf_range(-8.5, -5.0) + (vol_off * 0.5)
			pk.pitch_scale = randf_range(0.996, 1.004)
			pk.play()
		else:
			var kp: AudioStreamPlayer = bgm_keys[bgm_key_idx]
			bgm_key_idx = (bgm_key_idx + 1) % bgm_keys.size()
			kp.stream = _bgm_get_key(midi)
			kp.volume_db = randf_range(-9.0, -5.5) + (vol_off * 0.5)
			kp.pitch_scale = randf_range(0.996, 1.004)
			kp.play()
	var sw: float = float(cfg["swing"])
	bgm_beat_t = eighth * ((1.0 + sw) if (sub % 2 == 0) else (1.0 - sw))
	bgm_tick += 1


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
	if layer == 3:
		env.background_color = Color("#06243f")
		env.ambient_light_color = Color("#6fb2e0")
		env.ambient_light_energy = 0.95
		sun.light_energy = 0.55
	if layer == 4:
		env.background_color = Color("#03040a")
		env.ambient_light_color = Color("#8a9acb")
		env.ambient_light_energy = 0.75
		sun.light_color = Color("#fff6e8")
		sun.light_energy = 1.15
		sun.rotation_degrees = Vector3(-38.0, -50.0, 0.0)
		under = true
	window_on.emission_energy_multiplier = (1.0 if under else night) * 2.5
	crickets.volume_db = linear_to_db(maxf(0.0 if under else night * 0.09, 0.0001))
	var pop: float = city.stats.get("pop", 0)
	hum.volume_db = lerpf(-34.0, -21.0, clampf(pop / 80.0, 0.0, 1.0))


# ---------------------------------------------------------------- เซฟ/โหลด
const SLOTS := 5
const LEGACY_NORMAL := "save.json"        # เซฟรุ่นเก่า (ก่อนมี 5 ช่อง) ย้ายเข้าช่องให้อัตโนมัติครั้งเดียว
const LEGACY_SANDBOX := "save_sandbox.json"
const MIGRATED_FLAG := "slots_migrated"
var save_dir := "user://"   # โฟลเดอร์เก็บเซฟ (ทดสอบอัตโนมัติจะชี้ไปโฟลเดอร์ชั่วคราว)
var autosave_t := 0.0
var current_slot := 0     # ช่องเซฟที่กำลังเล่น (0 = ยังไม่ได้เลือก/ฉากหลังเมนู)


func _slot_path(n: int) -> String:
	return save_dir + "slot%d.json" % n


func _slot_meta_path(n: int) -> String:
	return save_dir + "slot%d.meta.json" % n


func _slot_exists(n: int) -> bool:
	return FileAccess.file_exists(_slot_path(n)) or FileAccess.file_exists(_slot_path(n) + ".bak")


# เขียนแบบปลอดภัย: เขียนไฟล์ชั่วคราวก่อน แล้วค่อยสลับ เก็บของเดิมไว้เป็น .bak เผื่อไฟล์เสียหาย
func _write_slot(n: int, d: Dictionary) -> bool:
	var path := _slot_path(n)
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(d))
	f.close()
	var chk := FileAccess.open(tmp, FileAccess.READ)
	if chk == null or chk.get_length() < 10:
		return false
	chk.close()
	var da := DirAccess.open(save_dir)
	if da == null:
		return false
	var name_f := path.get_file()
	if da.file_exists(name_f):
		if da.file_exists(name_f + ".bak"):
			da.remove(name_f + ".bak")
		da.rename(name_f, name_f + ".bak")
	if da.rename(name_f + ".tmp", name_f) != OK:
		return false
	_write_meta(n, d)
	return true


func _write_meta(n: int, d: Dictionary) -> void:
	var tm := Time.get_datetime_dict_from_system()
	var pop := int(d.get("peak_pop", 0))
	var m := {"sandbox": bool(d.get("sandbox", false)), "pop": int(d.get("pop_now", pop)), "peak": pop,
			"money": int(d.get("money", 0)), "ver": int(d.get("version", 1)),
			"saved": "%02d/%02d %02d:%02d" % [tm["day"], tm["month"], tm["hour"], tm["minute"]]}
	var f := FileAccess.open(_slot_meta_path(n), FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(m))
		f.close()


func _read_slot_dict(n: int):
	for path in [_slot_path(n), _slot_path(n) + ".bak"]:
		if not FileAccess.file_exists(path):
			continue
		var f := FileAccess.open(path, FileAccess.READ)
		if f == null:
			continue
		var data = JSON.parse_string(f.get_as_text())
		f.close()
		if typeof(data) == TYPE_DICTIONARY:
			return data
	return null


# ข้อมูลสรุปของช่อง (ไม่ต้องอ่านไฟล์เซฟใหญ่ทุกครั้ง); ไม่มีไฟล์สรุปก็สร้างจากเซฟครั้งเดียว
func _slot_meta(n: int) -> Dictionary:
	if not _slot_exists(n):
		return {}
	if FileAccess.file_exists(_slot_meta_path(n)):
		var f := FileAccess.open(_slot_meta_path(n), FileAccess.READ)
		if f != null:
			var m = JSON.parse_string(f.get_as_text())
			f.close()
			if typeof(m) == TYPE_DICTIONARY:
				return m
	var d = _read_slot_dict(n)
	if d == null:
		return {"broken": true}
	_write_meta(n, d)
	return _slot_meta(n)


func _migrate_legacy_saves() -> void:
	if FileAccess.file_exists(save_dir + MIGRATED_FLAG):
		return
	var da := DirAccess.open(save_dir)
	if da == null:
		return
	for lp in [LEGACY_NORMAL, LEGACY_SANDBOX]:
		if not FileAccess.file_exists(save_dir + lp):
			continue
		var f := FileAccess.open(save_dir + lp, FileAccess.READ)
		if f == null:
			continue
		var txt := f.get_as_text()
		f.close()
		var data = JSON.parse_string(txt)
		if typeof(data) != TYPE_DICTIONARY:
			continue
		for n in range(1, SLOTS + 1):
			if not _slot_exists(n):
				var w := FileAccess.open(_slot_path(n), FileAccess.WRITE)
				if w != null:
					w.store_string(txt)
					w.close()
					_write_meta(n, data)
				break
	var fl := FileAccess.open(save_dir + MIGRATED_FLAG, FileAccess.WRITE)
	if fl != null:
		fl.store_string("1")
		fl.close()


func _save_game(quiet: bool = false) -> void:
	if in_menu or current_slot < 1:
		return   # เมืองฉากหลังของเมนูต้องไม่ทับเซฟ
	var d := city.to_dict()
	d["day_t"] = day_t
	d["disasters_on"] = disasters_on
	d["weird_on"] = weird_on
	d["pop_now"] = int(city.stats.get("pop", 0))
	if not _write_slot(current_slot, d):
		_toast(Lang.t("Save failed", "เซฟไม่สำเร็จ"))
		return
	if not quiet:
		_toast(Lang.t("Saved to Slot %d", "บันทึกลงช่อง %d แล้ว") % current_slot)


func _load_game(n: int) -> bool:
	var data = _read_slot_dict(n)
	if data == null or not city.from_dict(data):
		return false
	current_slot = n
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
	_toast(city.migration_note if city.migration_note != "" else Lang.t("Loaded Slot %d", "โหลดช่อง %d แล้ว") % n)
	return true


func _sync_disaster_btn() -> void:
	if disaster_btn != null:
		disaster_btn.set_pressed_no_signal(not disasters_on)
		disaster_btn.text = Lang.t("Disasters: ON", "ภัยพิบัติ: เปิด") if disasters_on else Lang.t("Disasters: OFF", "ภัยพิบัติ: ปิด")


func _new_game(sb: bool = false) -> void:
	for i in nodes:
		nodes[i].queue_free()
	nodes.clear()
	_clear_fiber_nodes()
	_clear_sub_nodes()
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
	_toast("Sandbox: เงินไม่จำกัด ไม่มีภัยพิบัติ (เปิดเองได้ที่ปุ่มมุมบน)  ·  ทำตามบทสอนมุมขวาบนได้" if sb else "เริ่มเมืองใหม่ เงินเริ่มต้น $%d  ·  ทำตามบทสอนที่กล่องมุมขวาบน (แตะเพื่อดูทั้งหมด)" % int(city.money))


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
		weird_btn.text = Lang.t("Weird Events: ON", "แปลก: เปิด") if weird_on else Lang.t("Weird Events: OFF", "แปลก: ปิด")


# จุดอ้างอิงตามมุมกล้อง: [ฐานบนพื้น, ทิศขวา, ทิศไปข้างหน้า, ความสูงฐาน]
func _view_anchor() -> Array:
	var b := cam.transform.basis
	var right := Vector3(b.x.x, 0, b.x.z).normalized()
	var fwd := Vector3(-b.z.x, 0, -b.z.z).normalized()
	var base := Vector3(24.0, 0.0, 24.0)
	if layer == 1 or layer == 2 or layer == 4 or layer == 5:
		base = Vector3(focus.x - _layer_off(layer), 0.0, focus.z)
	return [base, right, fwd, 0.0 if layer == 2 else (26.0 if layer == 4 else (Defs.LAYER_Y[5] if layer == 5 else 0.0))]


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
			_play("alarm")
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
			_play("ufo")
			var tgt2 := _cell_center(i0) + Vector3(0, 5.5, 0)
			var u := _fx_mesh(LP.ufo(), mat_glow, par, tgt2 + Vector3(-30, 8, -22))
			var bm := _fx_mesh(LP.beam(), mat_alpha, u, Vector3.ZERO, false)
			bm.visible = false
			_fx_add(u, "ufo", 3.0, u.position, tgt2, {"beam": bm, "exit": tgt2 + Vector3(34, 14, 24)})
		"kraken":
			weird_apply_t += 0.3
			_toast("เตือนภัย: น้ำใต้ทะเลปั่นป่วน มีบางอย่างกำลังโผล่ขึ้นมาที่ชั้นใต้น้ำ%s" % where)
			_play("alarm")
			_flash(Color(0.1, 0.1, 0.5, 0.4), 0.6)
			var base := _cell_center(i0)
			var t := _fx_mesh(LP.tentacles(), mat_vc, par, base + Vector3(0, -0.9, 0))
			t.scale = Vector3(1.4, 0.01, 1.4)
			_fx_add(t, "tent", 0.9, t.position, t.position, {})
		"solar":
			_toast("เตือนภัย: จุดดับบนดวงอาทิตย์ปะทุ! พายุสุริยะกำลังมาถึง")
			_play("alarm")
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
			_play("quake")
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
			_play("ufo", 1.15)
		"solar":
			col = Color(1.0, 0.45, 0.1, 0.5)
			_play("alarm", 0.82)
		"kraken":
			col = Color(0.1, 0.1, 0.4, 0.5)
			shake_t = 1.5
			for e in fx_anims:
				if e["k"] == "tent":
					e["leave"] = true
			_play("quake", 0.78)
		"comet":
			col = Color(0.7, 0.9, 1.0, 0.3)
			var vc := _view_anchor()
			var from_p: Vector3 = (vc[0] as Vector3) + (vc[1] as Vector3) * -10.0 + (vc[2] as Vector3) * 2.0 + Vector3(0, float(vc[3]) + 6.0, 0)
			var to := (vc[0] as Vector3) + (vc[1] as Vector3) * 10.0 + (vc[2] as Vector3) * 4.0 + Vector3(0, float(vc[3]) + 4.0, 0)
			var cn := _fx_mesh(LP.comet(), mat_glow, layer_roots[1], from_p, false)
			cn.basis = Basis(Quaternion(Vector3.UP, -(to - from_p).normalized()))
			_fx_add(cn, "move", 24.0, cn.position, to, {})
			_play("sparkle", 1.05)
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
			_play("sparkle", 0.92)
		"whale":
			col = Color(0.5, 0.8, 1.0, 0.3)
			var z := randf_range(10.0, float(City.N) - 10.0)
			var w := _fx_mesh(LP.whale(), mat_vc, layer_roots[3], Vector3(-6, Defs.LAYER_Y[3] + 1.4, z))
			_fx_add(w, "move", 34.0, w.position, Vector3(City.N + 8.0, Defs.LAYER_Y[3] + 1.4, z + randf_range(-6.0, 6.0)), {"bob": true})
			_play("whale")
		"discover":
			col = Color(0.4, 0.9, 0.6, 0.35)
			_boom(par, base + Vector3(0, 0.6, 0), Color(0.5, 1.0, 0.6, 0.85), 3.0)
			_play("sparkle", 0.96)
		"forest":
			col = Color(0.3, 0.9, 0.3, 0.35)
			_boom(par, base + Vector3(0, 0.6, 0), Color(0.4, 1.0, 0.4, 0.7), 4.5)
			_play("plant", 0.95)
		"rain":
			col = Color(1.0, 0.9, 0.4, 0.3) if plan["sub"] == "gold" else Color(0.5, 0.7, 1.0, 0.3)
			for k in 34:
				var off := Vector3(randf_range(-4.0, 4.0), 0.3, randf_range(-4.0, 4.0))
				var pk := _fx_mesh(LP.pickup(plan["sub"]), mat_vc, par, base + off + Vector3(0, 14, 0))
				_fx_add(pk, "move", randf_range(0.9, 1.5), pk.position, base + off, {"delay": randf() * 1.2, "spin": randf_range(2.0, 6.0)})
			_play("sparkle", 1.1)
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
	return layer


func _price_layer(t: int) -> int:
	return layer


func _repair_layers() -> Array:
	return [layer]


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
var tracker_hint: Label


func _drain_quests() -> void:
	var had_unlock := false
	if not city.unlock_events.is_empty():
		had_unlock = true
		var ue: Array = city.unlock_events.duplicate()
		city.unlock_events.clear()
		city.quest_events.append_array(ue)
		_update_locks()
	if city.quest_events.is_empty():
		return
	var evs: Array = city.quest_events.duplicate()
	city.quest_events.clear()
	var txt := "\n".join(evs.slice(0, 3))
	if evs.size() > 3:
		txt += "\nและอีก %d รายการ" % (evs.size() - 3)
	_play("unlock" if had_unlock else "quest")
	_toast(txt)


var layer_btns := {}


func _update_locks() -> void:
	for lk in layer_btns:
		var lbtn: Button = layer_btns[lk]
		var zl: bool = not city.is_zone_unlocked(lk)
		lbtn.modulate = Color(1, 1, 1, 0.5) if zl else Color.WHITE
		if lbtn.has_meta("lock"):
			(lbtn.get_meta("lock") as Control).visible = zl
		lbtn.text = Lang.layer_name(int(lk))
	var sk := int(city.stats.get("skill", 0.0))
	for t in tool_btns:
		if not Defs.INFO.has(t):
			continue
		var b: Button = tool_btns[t]
		var need := int(Defs.INFO[t].get("skill", 0))
		var ach_locked := not city.is_unlocked(t)
		var locked := ach_locked or (need > 0 and not city.sandbox and sk < need)
		b.modulate = Color(1, 1, 1, 0.5) if locked else Color.WHITE
		var nm := Lang.bldg_name(int(t), str(Defs.INFO[t]["name"]))
		if ach_locked:
			var uc: Dictionary = Defs.UNLOCKS.get(t, {})
			if uc.has("pop"):
				_set_tool_lock(b, nm, "pop", str(int(uc["pop"])))
			else:
				_set_tool_lock(b, nm, "quest", "")
		elif locked:
			_set_tool_lock(b, nm, "skill", str(need))
		else:
			_set_tool_lock(b, nm, "", "$%d" % int(round(city.cost_at(t, _price_layer(t)))))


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
		var guide: bool = q.get("guide", false)
		tracker_label.text = "%s%s  %s\nสำเร็จ %d/%d ข้อ" % ["บทสอน: " if guide else "", q["name"], _quest_progress_text(q), qc.x, qc.y]
		tracker_hint.text = ("วิธีทำ: " + str(q["hint"])) if guide else ""
		tracker_hint.visible = guide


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
	for cat in [Defs.CAT_GUIDE, 0, 1, 2, 3, 4, 5, 6]:   # บทสอนขึ้นก่อน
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
		if cat != Defs.CAT_GUIDE:   # บทสอนเรียงตามลำดับในรายการ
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
				if q.get("guide", false):
					l.text += "\n      วิธีทำ: " + str(q["hint"])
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
var slot_box: VBoxContainer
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
	var cc := CenterContainer.new()   # จัดกลางจอเสมอ แม้เนื้อหากว้าง/สูงกว่าที่คาด
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu_root.add_child(cc)
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(620, 0)
	box.add_theme_constant_override("separation", 8)
	cc.add_child(box)
	var title := Label.new()
	title.text = "STRATOPOLIS"
	title.add_theme_font_size_override("font_size", 64)
	title.add_theme_color_override("font_color", Color("#ffd98a"))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var sub := Label.new()
	sub.text = Lang.t("Six-Layer City Builder", "นครหกชั้น")
	sub.add_theme_font_size_override("font_size", 38)
	sub.add_theme_color_override("font_color", Color("#ffe9b8"))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(sub)
	menu_sub_lbl = sub
	var tag := Label.new()
	tag.text = Lang.t("Moon / Atmosphere / Ground / Water / Underground / Underwater", "ดวงจันทร์ / บรรยากาศ / พื้นดิน / พื้นน้ำ / ใต้ดิน / ใต้น้ำ  บนโลกใบเดียว")
	tag.add_theme_font_size_override("font_size", 22)
	tag.add_theme_color_override("font_color", Color(0.85, 0.9, 1.0))
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tag.custom_minimum_size = Vector2(620, 0)
	box.add_child(tag)
	menu_tag_lbl = tag
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 10)
	box.add_child(gap)
	var bb := _big_button(Lang.t("Resume Game", "กลับเข้าเกม"), Vector2(620, 62), 30)
	bb.pressed.connect(_menu_press.bind("back"))
	box.add_child(bb)
	menu_buttons["back"] = bb
	slot_box = VBoxContainer.new()
	slot_box.add_theme_constant_override("separation", 8)
	box.add_child(slot_box)
	var mt_btn := _big_button(Lang.t("Create Test Save (Diplo/Missile → Slot 5)", "สร้างเซฟทดสอบ (การทูต/จรวด → ช่อง 5)"), Vector2(620, 56), 24)
	mt_btn.pressed.connect(_menu_press.bind("make_test:5"))
	box.add_child(mt_btn)
	menu_buttons["make_test"] = mt_btn
	lang_btn_menu = _big_button(Lang.toggle_label(), Vector2(620, 52), 24)
	lang_btn_menu.pressed.connect(func():
		Lang.toggle()
		_apply_lang()
		_play("click"))
	box.add_child(lang_btn_menu)
	menu_info = Label.new()
	menu_info.add_theme_font_size_override("font_size", 20)
	menu_info.add_theme_color_override("font_color", Color(0.8, 0.85, 0.95))
	menu_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	menu_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	menu_info.custom_minimum_size = Vector2(620, 0)
	menu_info.text = Lang.t("Normal: Start $5000, disasters & insurance  ·  Sandbox: Unlimited money, no disasters", "ปกติ: เงินเริ่ม $5000 มีภัยพิบัติและประกัน  ·  Sandbox: เงินไม่จำกัด ไม่มีภัยพิบัติ")
	box.add_child(menu_info)
	_menu_refresh()


func _menu_refresh() -> void:
	menu_buttons["back"].visible = menu_from_game
	for c in slot_box.get_children():
		slot_box.remove_child(c)
		c.free()
	for n in range(1, SLOTS + 1):
		var meta := _slot_meta(n)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		slot_box.add_child(row)
		if meta.is_empty():
			var lb := _big_button(Lang.t("Slot %d  Empty", "ช่อง %d  ว่าง") % n, Vector2(300, 62), 26)
			lb.disabled = true
			row.add_child(lb)
			var bn := _big_button(Lang.t("Normal", "ปกติ"), Vector2(150, 62), 26)
			bn.pressed.connect(_menu_press.bind("new_n:%d" % n))
			row.add_child(bn)
			var bs := _big_button("Sandbox", Vector2(150, 62), 24)
			bs.pressed.connect(_menu_press.bind("new_s:%d" % n))
			row.add_child(bs)
			continue
		var main_b: Button
		if meta.has("broken"):
			main_b = _big_button(Lang.t("Slot %d  Corrupted (delete to reuse)", "ช่อง %d  ไฟล์เสียหาย (ลบเพื่อใช้ช่องนี้ใหม่)") % n, Vector2(522, 62), 21)
			main_b.disabled = true
		else:
			var mark := "▶ " if (menu_from_game and n == current_slot) else ""
			main_b = _big_button(Lang.t("%sSlot %d · %s · %s\nPop %d · Money $%s", "%sช่อง %d · %s · %s\nประชากร %d · เงิน $%s") % [mark, n, "Sandbox" if bool(meta.get("sandbox", false)) else Lang.t("Normal", "ปกติ"), str(meta.get("saved", "")), int(meta.get("pop", 0)), Lang.t("Unlimited", "ไม่จำกัด") if bool(meta.get("sandbox", false)) else str(int(meta.get("money", 0)))], Vector2(522, 62), 21)
			main_b.pressed.connect(_menu_press.bind("load:%d" % n))
		main_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(main_b)
		var db := _big_button(Lang.t("Sure?", "แน่ใจ?") if menu_confirm == "del:%d" % n else Lang.t("Del", "ลบ"), Vector2(90, 62), 22)
		db.pressed.connect(_menu_press.bind("del:%d" % n))
		row.add_child(db)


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
	if which == "back":
		_close_menu()
		return
	var parts := which.split(":")
	var kind: String = parts[0]
	var n := int(parts[1]) if parts.size() > 1 else 0
	match kind:
		"load":
			_reset_scene()
			city = City.new()
			if _load_game(n):
				_rebuild_world()
				_close_menu()
			else:
				current_slot = 0
				_new_game(true)   # โหลดไม่ได้: กลับไปเมืองฉากหลัง ไม่แตะไฟล์เซฟ
				_toast(Lang.t("Failed to load Slot %d (corrupted)", "โหลดช่อง %d ไม่สำเร็จ (ไฟล์เสียหาย)") % n)
				_menu_refresh()
		"new_n", "new_s":
			_new_game(kind == "new_s")
			current_slot = n
			_close_menu()
			_save_game(true)
		"del":
			if menu_from_game and n == current_slot:
				_toast(Lang.t("Cannot delete active slot (switch slots first)", "ช่องที่กำลังเล่นอยู่ลบไม่ได้ (เปิดช่องอื่นหรือกลับหน้าแรกก่อน)"))
				return
			if menu_confirm != which:
				menu_confirm = which
				menu_confirm_t = 3.0
				_menu_refresh()
				return
			menu_confirm = ""
			var da := DirAccess.open(save_dir)
			if da != null:
				for suffix in [".json", ".json.bak", ".json.tmp", ".meta.json"]:
					var fn := "slot%d%s" % [n, suffix]
					if da.file_exists(fn):
						da.remove(fn)
			_menu_refresh()
		"make_test":
			var ok := _create_diplo_test_save(n)
			if ok:
				_play("unlock")
				menu_info.text = Lang.t("Test save created in Slot %d. Tap Slot %d to play.", "สร้างเซฟทดสอบในช่อง %d แล้ว แตะช่อง %d เพื่อเข้าเล่นได้ทันที") % [n, n]
			else:
				_play("error")
				menu_info.text = Lang.t("Failed to create test save", "สร้างเซฟทดสอบไม่สำเร็จ")
			_menu_refresh()


func _create_diplo_test_save(slot: int = 5) -> bool:
	var k_layer: int = 1
	var c := City.new()
	c.sandbox = false
	c.money = 80000.0
	c.peak_pop = 140
	c.generate(20261221)
	for x in range(34, 68):
		for z in range(42, 62):
			c.terrain[c.idx(x, z, k_layer)] = Defs.T_GRASS
	for t in [Defs.EMBASSY, Defs.RADAR, Defs.SAM, Defs.MISSILE_BASE, Defs.SOLAR, Defs.PARK, Defs.FIRESTATION, Defs.WARNCENTER]:
		if not c.unlocked.has(t):
			c.unlocked.append(t)
	for x in range(39, 63):
		c.place(Defs.ROAD, x, 50, k_layer)
		c.place(Defs.ROAD, x, 54, k_layer)
	for z in range(50, 55):
		c.place(Defs.ROAD, 45, z, k_layer)
		c.place(Defs.ROAD, 55, z, k_layer)
	for x in [40, 41, 42, 43, 46, 47, 48, 49, 51, 52, 53, 56, 57, 58]:
		c.place(Defs.HOUSE, x, 49, k_layer)
		c.place(Defs.HOUSE, x, 55, k_layer)
	for x in [44, 50, 54, 59]:
		c.place(Defs.SHOP, x, 49, k_layer)
		c.place(Defs.SHOP, x, 55, k_layer)
	c.place(Defs.POWER, 37, 47, k_layer)
	c.place(Defs.POWER, 37, 52, k_layer)
	c.place(Defs.SOLAR, 37, 55, k_layer)
	c.terrain[c.idx(36, 49, k_layer)] = Defs.T_WATER
	c.place(Defs.WATER, 37, 49, k_layer)
	c.place(Defs.WASTEWATER, 36, 48, k_layer)
	c.place(Defs.LANDFILL, 46, 51, k_layer)
	c.place(Defs.LANDFILL, 56, 51, k_layer)
	c.place(Defs.PARK, 48, 52, k_layer)
	c.place(Defs.PARK, 52, 52, k_layer)
	c.place(Defs.FIRESTATION, 50, 52, k_layer)
	var cab: Array[int] = [38, 44, 50, 56, 61]
	for cx in cab:
		c.place(Defs.POLE, cx, 48, k_layer)
	for k in range(cab.size() - 1):
		var path: Array = []
		for x in range(cab[k], cab[k + 1] + 1):
			path.append(c.idx(x, 48, k_layer))
		c.place_wire(path, 0)
	for x in range(38, 62):
		c.place(Defs.PIPE, x, 48, k_layer)
		c.place(Defs.SEWER, x, 48, k_layer)
	c.place(Defs.EMBASSY, 60, 49, k_layer)
	c.place(Defs.RADAR, 61, 49, k_layer)
	c.place(Defs.SAM, 60, 55, k_layer)
	c.place(Defs.MISSILE_BASE, 61, 55, k_layer)
	c._init_nations()
	for nat in c.nations:
		match str(nat["id"]):
			"arura":
				nat["rel"] = 40
				nat["trade"] = true
			"solaris":
				nat["rel"] = 25
				nat["trade"] = false
			"borea":
				nat["rel"] = 5
				nat["trade"] = false
			"aura":
				nat["rel"] = -30
				nat["trade"] = false
			"kronos":
				nat["rel"] = -60
				nat["trade"] = false
				nat["strength"] = 90
	for _i in 20:
		c.tick(false)
	c.missile_stock = 3
	c.money = 35000.0
	c.peak_pop = maxi(c.peak_pop, maxi(140, int(c.stats.get("pop", 0))))
	var d: Dictionary = c.to_dict()
	d["day_t"] = 0.42
	d["disasters_on"] = false
	d["weird_on"] = false
	d["pop_now"] = int(c.stats.get("pop", 0))
	if not _write_slot(slot, d):
		return false
	var m: Dictionary = {
		"sandbox": false,
		"pop": d["pop_now"],
		"peak": c.peak_pop,
		"money": int(c.money),
		"ver": int(d["version"]),
		"saved": "ทดสอบ การทูต/จรวด",
	}
	var fm := FileAccess.open(_slot_meta_path(slot), FileAccess.WRITE)
	if fm != null:
		fm.store_string(JSON.stringify(m))
		fm.close()
	return true


func _reset_scene() -> void:
	for i in nodes:
		nodes[i].queue_free()
	nodes.clear()
	_clear_fiber_nodes()
	_clear_sub_nodes()
	_clear_movers()
	_clear_hazards()
	pending = {}


# ---------------------------------------------------------------- ภูมิประเทศ
func _layer_slice(k: int) -> PackedByteArray:
	return city.terrain.slice(k * City.NN, (k + 1) * City.NN)


func _build_dome() -> void:
	if dome_shell_mi != null:
		return
	dome_shell_mi = _mi()
	dome_shell_mi.mesh = LP.dome_shell(Defs.DOME_C, Defs.DOME_C, float(Defs.DOME_R), 15.0)
	dome_shell_mi.set_surface_override_material(0, mat_vc)
	dome_shell_mi.set_surface_override_material(1, glass_mat)
	dome_shell_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dome_shell_mi.position.y = Defs.LAYER_Y[4]
	layer_roots[4].add_child(dome_shell_mi)
	dome_wall_mi = _mi()
	dome_wall_mi.mesh = LP.dome_wall(Defs.DOME_C, Defs.DOME_C, float(Defs.DOME_R))
	dome_wall_mi.set_surface_override_material(0, mat_vc)
	dome_wall_mi.set_surface_override_material(1, glass_mat)
	dome_wall_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dome_wall_mi.position.y = Defs.LAYER_Y[4]
	layer_roots[4].add_child(dome_wall_mi)


func _rebuild_world() -> void:
	_build_dome()
	for k in Defs.LAYERS:
		if ground_mi[k] != null:
			(ground_mi[k] as Node).queue_free()
		var g := _mi()
		g.mesh = LP.ground(City.N, k, _layer_slice(k))
		g.material_override = glass_mat if k == 5 else mat_vc
		if k == 5:
			g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.position.y = Defs.LAYER_Y[k]
		layer_roots[k].add_child(g)
		ground_mi[k] = g
		_rebuild_terrain(k)
	city.terrain_dirty = false
	_build_fish()
	_build_clouds()


func _build_fish() -> void:
	for f in fish_list:
		(f["n"] as Node).queue_free()
	fish_list.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = 991
	var schools := []
	for z in City.N:
		for x in City.N:
			if city.terrain[city.idx(x, z, 3)] == Defs.T_SCHOOL:
				schools.append(Vector2(x + 0.5, z + 0.5))
	for i in 70:
		var home := Vector2(rng.randf_range(4.0, City.N - 4.0), rng.randf_range(4.0, City.N - 4.0))
		if schools.size() > 0 and rng.randf() < 0.75:
			home = schools[rng.randi() % schools.size()]
		var key := "fish" + str(i % 6)
		if not mesh_cache.has(key):
			mesh_cache[key] = LP.fish(Color.from_hsv(rng.randf_range(0.0, 0.12) if i % 3 == 0 else rng.randf_range(0.5, 0.62), 0.6, 0.95))
		var mi := _mi()
		mi.mesh = mesh_cache[key]
		mi.material_override = mat_vc
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.scale = Vector3.ONE * rng.randf_range(0.8, 1.5)
		layer_roots[3].add_child(mi)
		var y: float = Defs.LAYER_Y[3] + rng.randf_range(0.5, 3.5)
		mi.position = Vector3(home.x, y, home.y)
		fish_list.append({"n": mi, "home": home, "tgt": home, "y": y, "sp": rng.randf_range(1.2, 3.2), "ph": rng.randf() * TAU})


func _update_fish(delta: float) -> void:
	if layer != 3 or fish_list.is_empty():
		return
	for f in fish_list:
		var n: MeshInstance3D = f["n"]
		var p := Vector2(n.position.x, n.position.z)
		var tg: Vector2 = f["tgt"]
		if p.distance_to(tg) < 0.6:
			var h: Vector2 = f["home"]
			f["tgt"] = (h + Vector2(randf_range(-7.0, 7.0), randf_range(-7.0, 7.0))).clamp(Vector2(1, 1), Vector2(City.N - 1, City.N - 1))
			tg = f["tgt"]
		var dir := (tg - p).normalized()
		var step: float = float(f["sp"]) * delta
		n.position.x += dir.x * step
		n.position.z += dir.y * step
		f["ph"] = float(f["ph"]) + delta * 5.0
		n.position.y = float(f["y"]) + sin(float(f["ph"]) * 0.4) * 0.25
		n.rotation.y = lerp_angle(n.rotation.y, atan2(dir.x, dir.y), minf(1.0, delta * 4.0))
		n.rotation.z = sin(float(f["ph"])) * 0.12


# เมฆฉากหลังชั้นบรรยากาศ: ลอยใต้และรอบๆ ตาราง ไม่ใช่ช่องสร้างได้ ไม่บังการวางอาคาร
func _build_clouds() -> void:
	for c in cloud_list:
		(c["n"] as Node).queue_free()
	cloud_list.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = randi()
	for i in 42:
		var key := "cloud" + str(i % 9)
		if not mesh_cache.has(key):
			mesh_cache[key] = LP.cloud(300 + i % 9)
		var mi := _mi()
		mi.mesh = mesh_cache[key]
		mi.material_override = mat_vc
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.scale = Vector3.ONE * rng.randf_range(0.8, 2.0)
		mi.rotation.y = rng.randf() * TAU
		var below := rng.randf() < 0.8
		var y: float = Defs.LAYER_Y[5] + (rng.randf_range(-13.0, -3.0) if below else rng.randf_range(1.0, 7.0))
		var x := rng.randf_range(-45.0, City.N + 45.0)
		var z := rng.randf_range(-45.0, City.N + 45.0)
		if not below and x > -6.0 and x < City.N + 6.0 and z > -6.0 and z < City.N + 6.0:
			x = -rng.randf_range(10.0, 40.0)     # เมฆระดับเดียวกับกริดอยู่นอกขอบแมพเท่านั้น
		layer_roots[5].add_child(mi)
		mi.position = Vector3(x, y, z)
		cloud_list.append({"n": mi, "sp": rng.randf_range(0.3, 1.2)})


func _update_clouds(delta: float) -> void:
	if layer != 5:
		return
	for c in cloud_list:
		var n: MeshInstance3D = c["n"]
		n.position.x += float(c["sp"]) * delta
		if n.position.x > City.N + 55.0:
			n.position.x = -55.0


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
	mi.material_override = glass_mat if k == 5 else mat_vc
	if k == 5:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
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
		return city.rail[i] == 1 or t == Defs.STATION
	if kind == "maglev":
		return city.rail[i] == 2 or t == Defs.MSTATION
	if kind == "pod" or kind == "hauler":
		return (Defs.is_road(t) or (t == Defs.LIFT and city.lv(i) >= 2)) and _enclosed(city.lk(i))   # ยานบนสถานีอวกาศวิ่งเฉพาะทางเดินในอวกาศ
	return (Defs.is_road(t) or (t == Defs.LIFT and city.lv(i) >= 2)) and not _enclosed(city.lk(i))   # รถ/รถบัส/รถบรรทุกใช้ลิฟต์ระดับ 2+ ข้ามชั้นได้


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
		elif t == Defs.STATION:
			tracks.append(i)
			stations += 1
		elif t == Defs.MSTATION:
			mtracks.append(i)
			mstations += 1
	for sk in snodes:
		var rci: int = sk >> 2
		if (sk & 3) == 1:
			if city.rail[rci] == 1:
				tracks.append(rci)
			elif city.rail[rci] == 2:
				mtracks.append(rci)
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
			n.scale = Vector3.ONE * (0.82 if city.lk(m["from"]) == 3 else 1.0)
			if kind == "train" or kind == "maglev":   # รถไฟวิ่งใต้ผิว: เห็นเฉพาะตอนเปิดโหมดใต้ผิว หรือเมื่อเข้าสถานีบนพื้น
				var st_t := Defs.STATION if kind == "train" else Defs.MSTATION
				n.visible = sub_view or city.type[m["from"]] == st_t or city.type[m["to"]] == st_t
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
	for nb in city._neighbors(h, true):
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
		for nb in city._neighbors(c, true):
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
			for nb in city._neighbors(i, true):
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
		mi.scale = Vector3.ONE * _ped_scale(city.lk(h))
		mi.visible = false
		layer_roots[city.lk(h)].add_child(mi)
		per_home[h] = per_home.get(h, 0) + 1
		peds.append({"n": mi, "home": h, "work": r["work"], "path": path, "pts": pts, "i": 0, "t": 0.0,
			"state": "home", "lane": _ped_lane(city.lk(h)) * (1.0 if randf() < 0.5 else -1.0), "ph": randf() * TAU,
			"s": randf_range(6.5, 9.5), "e": randf_range(16.5, 19.0)})


# ขนาดและแนวเดินของคนตามชั้น: ในท่อ/อุโมงค์ (อวกาศ ใต้น้ำ ใต้ดิน) ต้องตัวเล็กลงและเดินเข้าใกล้กลางทาง
func _ped_scale(k: int) -> float:
	if k == 4:
		return 1.0
	if k == 3:
		return 0.8
	if k == 0:
		return 1.0
	return 1.35


func _ped_lane(k: int) -> float:
	if k == 4 or k == 3:
		return 0.12
	if k == 0:
		return 0.2
	return 0.42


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
	if earth_mi != null:
		var sd := deg_to_rad(-23.0)
		var ud := deg_to_rad(9.0)
		var dir := (b * Vector3(sin(sd) * cos(ud), sin(ud), -cos(sd) * cos(ud))).normalized()
		earth_mi.position = cam.transform.origin + dir * 430.0
	if dome_shell_mi != null:
		dome_shell_mi.visible = dist > 34.0     # ซูมเข้าใกล้: เอาเปลือกโดมออกไม่ให้บังอาคาร เหลือเสาขอบโดม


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


# ---- เลื่อนแถบปุ่มสิ่งปลูกด้วยนิ้วเดียว (ปุ่มรับ event ไว้เอง ScrollContainer จึงไม่เลื่อน): ลากเกิน 14px = เลื่อนแถบ + ยกเลิกการกดปุ่ม
var tool_sc: ScrollContainer
var tdrag_active := false
var tdrag_moving := false
var tdrag_start := Vector2.ZERO
var tdrag_scroll0 := 0
var tdrag_vel := 0.0


func _modal_visible() -> bool:
	for r in [detail_root, budget_root, menu_page, quest_root]:
		if r != null and (r as Control).visible:
			return true
	return false


func _cancel_tool_press() -> void:
	for t in tool_btns:
		var b: Button = tool_btns[t]
		if b.is_visible_in_tree() and b.get_global_rect().has_point(tdrag_start):
			b.disabled = true     # รีเซ็ตสถานะกดค้างของปุ่ม แล้วเปิดกลับ (ไม่เปลี่ยนเครื่องมือที่เลือก)
			b.disabled = false
			b.release_focus()


func _input(e: InputEvent) -> void:
	if tool_sc == null or in_menu or _modal_visible():
		return
	if e is InputEventMouseButton and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var mb := e as InputEventMouseButton
		if mb.pressed:
			tdrag_active = tool_sc.is_visible_in_tree() and tool_sc.get_global_rect().has_point(mb.position)
			tdrag_moving = false
			tdrag_vel = 0.0
			if tdrag_active:
				tdrag_start = mb.position
				tdrag_scroll0 = tool_sc.scroll_horizontal
		else:
			if tdrag_moving:
				get_viewport().set_input_as_handled()   # กลืนการปล่อยนิ้ว ไม่ให้ปุ่มใต้นิ้วถูกเลือกโดยไม่ตั้งใจ
			tdrag_active = false
			tdrag_moving = false
	elif e is InputEventMouseMotion and tdrag_active:
		var mm := e as InputEventMouseMotion
		var dx := mm.position.x - tdrag_start.x
		if not tdrag_moving and absf(dx) > 14.0:
			tdrag_moving = true
			_cancel_tool_press()
		if tdrag_moving:
			tool_sc.scroll_horizontal = int(tdrag_scroll0 - dx)
			tdrag_vel = -mm.relative.x
			get_viewport().set_input_as_handled()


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
	elif cur_tool == Defs.UPGRADE:
		ok = city.upgrade_error(ci) == ""
	elif _is_wire(cur_tool):
		ok = true
	else:
		ok = city.cell_error(cur_tool, ci) == ""
	(cursor.material_override as BendMat).albedo_color = Color(0.2, 1, 0.3, 0.5) if ok else Color(1, 0.2, 0.2, 0.5)


# ---- ยืนยันก่อนสร้าง: แตะครั้งแรกดูตัวอย่าง+ราคา แตะซ้ำที่ช่องเดิมภายใน 4 วินาทีเพื่อสร้างจริง
# ถนน/เสาไฟ/ท่อ/ราง ยังลากวางต่อเนื่องได้ ส่วนอาคารอื่นลากเพื่อเลื่อนแผนที่
var bp_cell := -1
var up_cell := -1   # ช่องที่รอยืนยันอัปเกรด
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
		var err := "" if _is_wire(cur_tool) else city.cell_error(cur_tool, ci)
		if err == "" and (cur_tool == Defs.PIPE or cur_tool == Defs.SEWER) and sel.size() >= Defs.PIPE_RUN_MAX:
			err = "ท่อรอบละไม่เกิน %d ช่อง ยืนยันก่อนแล้วลากต่อ" % Defs.PIPE_RUN_MAX
		if err == "" and _is_wire(cur_tool) and sel.size() >= 2 * Defs.CAB_RANGE[2] + 2:
			err = "เลือกช่องเยอะเกินไป"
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


# เรียงช่องที่เลือกเป็นแนวสายจากตู้หนึ่งไปอีกตู้ (BFS ผ่านเฉพาะช่องที่เลือก ติดกันทีละช่องรวมแนวทแยง) ไม่ได้แนว = []
func _is_wire(t: int) -> bool:
	return t == Defs.WIRE or t == Defs.COMMWIRE


func _wire_kind(t: int) -> int:
	return 1 if t == Defs.COMMWIRE else 0


func _wire_path() -> Array:
	var cabs := []
	var wk := _wire_kind(sel_tool)
	for ci in sel:
		if city.wire_end_ok(ci, wk):
			cabs.append(ci)
	if cabs.size() != 2:
		return []
	var src: int = cabs[0]
	var dst: int = cabs[1]
	var prev := {src: -1}
	var q := [src]
	var h := 0
	while h < q.size():
		var c: int = q[h]
		h += 1
		if c == dst:
			break
		for dz in range(-1, 2):
			for dx in range(-1, 2):
				if dx == 0 and dz == 0:
					continue
				var x := city.lx(c) + dx
				var z := city.lz(c) + dz
				if not city.inb(x, z):
					continue
				var j := city.idx(x, z, city.lk(c))
				if sel.has(j) and not prev.has(j):
					prev[j] = c
					q.append(j)
	if not prev.has(dst):
		return []
	var path := []
	var cur := dst
	while cur != -1:
		path.push_front(cur)
		cur = prev[cur]
	return path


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
	if _is_wire(sel_tool):
		var wp := _wire_path()
		var wn: String = Defs.INFO[sel_tool]["name"]
		if wp.is_empty():
			sel_label.text = wn + ": เลือกตู้ 2 ตู้ (หรือโรงไฟฟ้า/โรงสื่อสารเป็นปลายสายได้ ยาว 20 ช่องไม่ต้องมีตู้) แล้วลากผ่านช่องระหว่างกลาง"
			sel_label.add_theme_color_override("font_color", Color("#ffd27a"))
		else:
			var we := city.wire_error(wp, _wire_kind(sel_tool))
			sel_label.text = "%s ยาว %d ช่อง  $%d%s" % [wn, wp.size() - 2, int(city.wire_cost(wp)), ("" if we == "" else "  ·  " + we)]
			sel_label.add_theme_color_override("font_color", Color.WHITE if we == "" else Color("#ff9a8a"))
		return
	var cost := _sel_cost()
	sel_label.text = "%s  %d ช่อง  รวม $%d%s" % [Defs.INFO[sel_tool]["name"], sel.size(), cost, ("  (สูงสุด %d)" % Defs.PIPE_RUN_MAX) if (sel_tool == Defs.PIPE or sel_tool == Defs.SEWER) else ""]
	sel_label.add_theme_color_override("font_color", Color("#ff9a8a") if (cost > city.money and not city.sandbox) else Color.WHITE)


func _sel_confirm() -> void:
	if sel.is_empty():
		return
	var t := sel_tool
	if _is_wire(t):
		var wp := _wire_path()
		var werr := "เลือกตู้ 2 ตู้ แล้วลากผ่านช่องระหว่างกลาง" if wp.is_empty() else city.place_wire(wp, _wire_kind(t))
		if werr != "":
			_play("error")
			_toast(werr)
			return
		_sel_clear()
		_play("place_wire")
		_toast("ลากสายใต้ดิน %d ช่องแล้ว  ·  ไฟและสื่อสารไปตามสายนี้ (ท่อน้ำแยกต่างหาก)" % (wp.size() - 2))
		city.tick(false)
		_refresh()
		return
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
	_sync_fiber()
	_play("place_road" if Defs.is_road(t) else ("place_pipe" if (t == Defs.PIPE or t == Defs.SEWER) else ("place_wire" if t == Defs.FIBER else "place")))
	if first_err == "":
		_toast(Lang.t("Built %s x%d", "สร้าง %s %d ช่องแล้ว") % [Lang.bldg_name(int(t), str(Defs.INFO[t]["name"])), built])
	else:
		_toast(Lang.t("Built %d/%d (%s)", "สร้างได้ %d/%d ช่อง (%s)") % [built, want, first_err])
	_flush_terrain()
	city.tick(false)
	_refresh()


func _linear_tool() -> bool:
	return Defs.is_road(cur_tool) or cur_tool in [Defs.PIPE, Defs.SEWER, Defs.TRACK, Defs.MTRACK, Defs.WIRE, Defs.COMMWIRE]


func _confirm_tool() -> bool:
	return not (cur_tool in [Defs.PAN, Defs.BULLDOZE, Defs.PLANT, Defs.UPGRADE]) and not _linear_tool()


func _clear_bp() -> void:
	bp_cell = -1
	up_cell = -1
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
	_toast(Lang.t("%s $%d  Tap again to build", "%s $%d  แตะซ้ำที่ช่องเดิมเพื่อสร้าง") % [Lang.bldg_name(int(cur_tool), str(Defs.INFO[cur_tool]["name"])), int(city.cost_at(cur_tool, L))])


# อัปเกรด: แตะครั้งแรกดูราคา+ผลประโยชน์ แตะซ้ำที่ช่องเดิมเพื่อยืนยัน
func _upgrade_tap(ui: int) -> void:
	var t := city.type[ui]
	var err := city.upgrade_error(ui)
	if err != "":
		up_cell = -1
		_play("error")
		_toast(err)
		return
	var nlv := city.lv(ui) + 1
	var nm := str(Defs.INFO[t]["name"]) if Defs.INFO.has(t) else "สิ่งปลูกสร้าง"
	if t == Defs.SHOP:
		nm = Defs.SHOP_KINDS[Defs.shop_variant(_mesh_seed(t, ui))].split(" ")[0]
	if up_cell != ui:
		up_cell = ui
		_play("click")
		_toast("อัปเกรด %s เป็นระดับ %d: $%d  ·  %s  ·  แตะซ้ำเพื่อยืนยัน" % [nm, nlv, int(round(city.upgrade_cost(ui))), Defs.upgrade_blurb(t, nlv)])
		return
	up_cell = -1
	var cost := city.upgrade_cost(ui)
	var e2 := city.upgrade(ui)
	if e2 != "":
		_play("error")
		_toast(e2)
		return
	for j in city.last_upgraded:
		if nodes.has(j):
			nodes[j].queue_free()
			nodes.erase(j)
		_spawn(city.type[j], j)
	_play("upgrade")
	city.tick()
	_refresh()
	if true:
		_toast("อัปเกรดแล้ว: %s ระดับ %d (-$%d)  ·  %s" % [nm, nlv, int(round(cost)), Defs.upgrade_blurb(t, nlv)])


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
			_toast(Lang.t("Ruin cleared", "เคลียร์ซากแล้ว"))
		elif sub_view and (city.bulldoze_sub(c.x, c.y, L, 1) or city.bulldoze_sub(c.x, c.y, L, 3) or city.bulldoze_sub(c.x, c.y, L, 2)):
			_sync_sub()
			_play("bulldoze")
			_toast(Lang.t("Sub-utility removed (50% refund)", "รื้อท่อ/รางใต้ผิวแล้ว (คืนเงิน 50%)"))
		elif city.bulldoze(c.x, c.y, L):
			for i in city.last_removed:
				nodes[i].queue_free()
				nodes.erase(i)
			_sync_fiber()
			_play("bulldoze")
			_toast(Lang.t("Demolished (50% refund)", "รื้อถอนแล้ว (คืนเงิน 50%)"))
		else:
			var terr_err := city.clear_terrain(c.x, c.y, L)
			if terr_err == "":
				_play("bulldoze")
				_toast(Lang.t("Terrain cleared", "ปรับพื้นที่แล้ว"))
			else:
				_play("error")
				_toast(terr_err)
	elif cur_tool == Defs.UPGRADE:
		_upgrade_tap(city.idx(c.x, c.y, L))
	elif cur_tool == Defs.PLANT:
		var perr := city.plant_tree(c.x, c.y, L)
		if perr == "":
			_play("plant")
		else:
			_play("error")
			_toast(perr)
	else:
		var err := city.place(cur_tool, c.x, c.y, L)
		if err == "":
			for i in city.last_placed:
				_spawn(cur_tool, i)
			if cur_tool == Defs.LIFT and city.last_placed.size() < Defs.LAYERS - 1:
				_toast("สร้างลิฟต์ได้ %d/%d ชั้น (บางชั้นมีของขวางอยู่)" % [city.last_placed.size(), Defs.LAYERS])
			if Defs.is_road(cur_tool):
				_play("place_road")
			elif cur_tool == Defs.PIPE or cur_tool == Defs.SEWER:
				_play("place_pipe")
			elif cur_tool == Defs.POLE or cur_tool == Defs.FIBER:
				_play("place_wire")
			else:
				_play("place")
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
	_play("alarm")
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
		_play("quake")
	else:
		_play("bulldoze")
	city.tick(false)
	_refresh()
	_toast(r["msg"])


# ลบโหนดของอาคารที่ถูกทำลาย
func _cycle_insurance() -> void:
	_play("click")
	if city.sandbox:
		_toast(Lang.t("Sandbox has unlimited money — no insurance needed", "โหมด Sandbox เงินไม่จำกัด ไม่ต้องใช้ประกัน"))
		return
	var lv := (city.insurance + 1) % Defs.INSURANCE.size()
	city.set_insurance(lv)
	city.tick(false)
	var cfg: Dictionary = Defs.INSURANCE[lv]
	if lv == 0:
		_toast(Lang.t("Insurance canceled — no premium, no claims", "ยกเลิกประกันแล้ว ไม่เสียเบี้ย แต่ไม่มีเงินเคลม"))
	else:
		var st := city.stats
		_toast("ประกัน%s: เบี้ย $%d/รอบ (ลดแล้ว %d%%) จ่ายค่าซ่อม %d%%%s มีผลหลังรอ %d รอบ\nลดเบี้ยได้สูงสุด 50%%: สถานีดับเพลิงคลุมอาคาร %d%% (ลด 30%%) ศูนย์เตือนภัยคลุม %d%% (ลด 20%%)" % [
			cfg["name"], int(st.get("premium", 0)), int(float(st.get("disc", 0.0)) * 100.0),
			int(float(cfg["cover"]) * 100.0), (" และชดเชยน้ำท่วมหลังละ $%d" % int(cfg["flood"])) if float(cfg["flood"]) > 0.0 else "",
			Defs.INSURANCE_WAIT, int(float(st.get("fire_cov", 0.0)) * 100.0), int(float(st.get("warn_cov", 0.0)) * 100.0)])
	_refresh_text()


var fnodes := {}
var fiber_seen := -1
var snodes := {}      # โหนดท่อ/รางใต้ผิว: คีย์ = เซลล์*4 (ท่อน้ำ) / +1 (ราง) / +2 (ท่อน้ำเสีย)
var sub_seen := -1
var sub_view := false  # โหมดมองใต้ผิว: ซ่อนอาคาร เห็นท่อ ราง ทั้งหมด
var sub_btn: Button


func _clear_sub_nodes() -> void:
	for k in snodes:
		(snodes[k] as Node).queue_free()
	snodes.clear()
	sub_seen = -1


func _rail_links(mine: int, j: int) -> bool:
	var tj := city.type[j]
	if tj == Defs.LIFT:
		return true
	if mine == 2:
		return city.rail[j] == 2 or tj == Defs.MSTATION
	return city.rail[j] == 1 or tj == Defs.STATION


func _rail_orient(i: int) -> int:
	var x := city.lx(i)
	var z := city.lz(i)
	var k := city.lk(i)
	var mine := int(city.rail[i])
	var hx := false
	var hz := false
	for d in [-1, 1]:
		if city.inb(x + d, z) and _rail_links(mine, city.idx(x + d, z, k)): hx = true
		if city.inb(x, z + d) and _rail_links(mine, city.idx(x, z + d, k)): hz = true
	if hx and not hz: return 1
	if hz and not hx: return 2
	return 0


func _sub_node_vis(i: int, n: Node3D) -> void:
	var covered := city.type[i] != Defs.NONE
	n.visible = sub_view   # ท่อ/ราง/ท่อน้ำเสียอยู่ใต้ผิว: เห็นเฉพาะตอนเปิดโหมดใต้ผิว
	n.position.y = _cell_center(i).y + (0.14 if (sub_view and covered) else 0.0)


# ท่อ (น้ำ/น้ำเสีย) แสดงจุดกลมเฉพาะที่ปลายท่อ จุดหักมุม และจุดแยก (Junction) ช่วงตรงแสดงเป็นเส้นต่อเนื่องเส้นเดียว
func _pipe_node(arr: PackedByteArray, i: int) -> bool:
	var k := city.lk(i)
	var x := city.lx(i)
	var z := city.lz(i)
	var nb := []
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			if (dx != 0 or dz != 0) and city.inb(x + dx, z + dz) and arr[city.idx(x + dx, z + dz, k)] == 1:
				nb.append(Vector2i(dx, dz))
	if nb.size() != 2:
		return true
	return nb[0] + nb[1] != Vector2i.ZERO   # ตรงเมื่อสองข้างอยู่ตรงข้ามกันพอดี


# ซิงก์ท่อ/รางใต้ผิวกับข้อมูลเมือง
func _sync_sub() -> void:
	sub_seen = city.sub_rev
	for key in snodes.keys():
		var ci: int = key >> 2
		var have := false
		match key & 3:
			0: have = city.pipe[ci] == 1 and _pipe_node(city.pipe, ci)
			1: have = city.rail[ci] != 0
			2: have = city.sewer[ci] == 1 and _pipe_node(city.sewer, ci)
		if not have:
			(snodes[key] as Node).queue_free()
			snodes.erase(key)
	for i in city.pipe.size():
		var pv := int(city.pipe[i])
		var rv := int(city.rail[i])
		var sv := int(city.sewer[i])
		if pv == 0 and rv == 0 and sv == 0:
			continue
		if sv == 1 and not snodes.has(i * 4 + 2) and _pipe_node(city.sewer, i):
			var ms := _mi()
			ms.mesh = LP.build(Defs.SEWER, 0)
			ms.material_override = mat_vc
			ms.position = _cell_center(i)
			layer_roots[city.lk(i)].add_child(ms)
			snodes[i * 4 + 2] = ms
		if pv == 1 and not snodes.has(i * 4) and _pipe_node(city.pipe, i):
			var mi := _mi()
			mi.mesh = LP.build(Defs.PIPE, 0)
			mi.material_override = mat_vc
			mi.position = _cell_center(i)
			layer_roots[city.lk(i)].add_child(mi)
			snodes[i * 4] = mi
		if rv != 0:
			var o := _rail_orient(i)
			var key := i * 4 + 1
			if snodes.has(key) and int((snodes[key] as Node).get_meta("o", -1)) == o + rv * 4:
				pass
			else:
				if snodes.has(key):
					(snodes[key] as Node).queue_free()
					snodes.erase(key)
				var mr := _mi()
				mr.mesh = LP.build(Defs.TRACK if rv == 1 else Defs.MTRACK, o)
				mr.material_override = mat_vc
				mr.position = _cell_center(i)
				mr.set_meta("o", o + rv * 4)
				layer_roots[city.lk(i)].add_child(mr)
				snodes[key] = mr
	for key in snodes:
		_sub_node_vis(key >> 2, snodes[key])
	_apply_sub_view()


# โหมดมองใต้ผิว: อาคาร (ยกเว้นถนน) บนชั้นปัจจุบันถูกซ่อน
func _apply_sub_view() -> void:
	for i in nodes:
		var t := city.type[i]
		var hide := sub_view and city.lk(i) == layer and not Defs.is_road(t) and t != Defs.STATION and t != Defs.MSTATION and t != Defs.POLE
		(nodes[i] as Node3D).visible = not hide
	for key in snodes:
		_sub_node_vis(key >> 2, snodes[key])
	if sub_btn != null:
		sub_btn.set_pressed_no_signal(sub_view)
	_sync_grid()
	if cables.size() == Defs.LAYERS:
		_rebuild_cables()   # โหมดใต้ผิวต้องวาดสายใต้ดิน (ไฟ/สื่อสาร) เพิ่ม


# ตารางสีขาวโปร่งใสของโหมดใต้ผิว: ให้ลากแนวสายตามช่อง (สร้างครั้งเดียวต่อชั้น แสดงเฉพาะตอนเปิดโหมดใต้ผิว)
var grid_nodes := {}
var grid_mat: BendMat


func _sync_grid() -> void:
	for k in grid_nodes:
		(grid_nodes[k] as Node3D).visible = false
	if not sub_view or layer_roots.is_empty():
		return
	if not grid_nodes.has(layer):
		if grid_mat == null:
			grid_mat = BendMat.make(false, true, true, true, Color(1, 1, 1, 0.4))
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var n := City.N
		var hw := 0.045   # ครึ่งความกว้างเส้น
		# แบ่งเส้นเป็นท่อนสั้น 2 ช่อง: เชเดอร์โค้งพื้นโลกขยับเฉพาะจุดยอด เส้นยาวทั้งเส้นจะลอดใต้พื้น
		for g in n + 1:
			for t in range(0, n, 2):
				for d in 2:
					var a0 := float(t)
					var a1 := float(t + 2)
					var p0: Vector3
					var p1: Vector3
					var p2: Vector3
					var p3: Vector3
					if d == 0:
						p0 = Vector3(g - hw, 0, a0); p1 = Vector3(g + hw, 0, a0); p2 = Vector3(g + hw, 0, a1); p3 = Vector3(g - hw, 0, a1)
					else:
						p0 = Vector3(a0, 0, g - hw); p1 = Vector3(a1, 0, g - hw); p2 = Vector3(a1, 0, g + hw); p3 = Vector3(a0, 0, g + hw)
					st.set_normal(Vector3.UP)
					for q in [p0, p1, p2, p0, p2, p3]:
						st.add_vertex(q)
		var gm := _mi()
		gm.mesh = st.commit()
		gm.material_override = grid_mat
		gm.position = Vector3(0, Defs.LAYER_Y[layer] + 0.13, 0)
		layer_roots[layer].add_child(gm)
		grid_nodes[layer] = gm
	(grid_nodes[layer] as Node3D).visible = true


func _toggle_sub_view() -> void:
	sub_view = not sub_view
	_play("click")
	_apply_sub_view()
	_toast(Lang.t("Sub-View: Yellow=Power  Red=Fiber  Blue=Water  Brown=Sewer (pipes/cables overlap; rail needs its own cell)  ·  Tap again to exit", "มองใต้ผิว: ตารางขาวให้ลากแนวสาย  ·  เหลือง=สายไฟ  แดง=สื่อสาร  ฟ้า=ท่อน้ำ  น้ำตาล=ท่อน้ำเสีย  (สายไฟ/สื่อสาร/ท่อน้ำ/ท่อน้ำเสียทับกันได้ แต่รางรถไฟต้องมีช่องของตัวเอง)  ·  แตะอีกครั้งเพื่อกลับ") if sub_view else Lang.t("Back to normal view", "กลับสู่มุมมองปกติ"))


func _clear_fiber_nodes() -> void:
	for i in fnodes:
		(fnodes[i] as Node).queue_free()
	fnodes.clear()
	fiber_seen = -1


# ตัวแปรภาพของโมดูลสื่อสาร (ระบบเก่าเรียกเสา Fiber): bit1 ติดเสาไฟที่ยังไม่ฝัง, bit2 ฮับ (ติดอาคารสื่อสาร), bit4 มีเสาไฟฝังช่องเดียวกัน
func _fiber_variant(i: int) -> int:
	var v := 0
	if city.type[i] == Defs.POLE:
		v |= 1 if city.lv(i) < 2 else 4
	if city.fiber[i] == 2:
		var x := city.lx(i)
		var z := city.lz(i)
		var k := city.lk(i)
		for dz in range(-1, 2):
			for dx in range(-1, 2):
				if (dx == 0 and dz == 0) or not city.inb(x + dx, z + dz):
					continue
				var tj := city.type[city.idx(x + dx, z + dz, k)]
				if Defs.INFO.has(tj) and Defs.INFO[tj].has("comm"):
					v |= 2
	return v


func _sync_fiber() -> void:
	fiber_seen = city.fiber_rev
	for i in fnodes.keys():
		if city.fiber[i] == 0:
			(fnodes[i] as Node).queue_free()
			fnodes.erase(i)
	for i in city.fiber.size():
		var fl := int(city.fiber[i])
		if fl == 0:
			continue
		var v := _fiber_variant(i) | (fl << 8)
		if fnodes.has(i):
			if int((fnodes[i] as Node).get_meta("fv", -1)) == v:
				continue
			(fnodes[i] as Node).queue_free()
			fnodes.erase(i)
		var mi := _mi()
		mi.mesh = LP.build(Defs.FIBER, v & 7, fl)
		mi.material_override = mat_vc
		mi.position = _cell_center(i)
		mi.set_meta("fv", v)
		layer_roots[city.lk(i)].add_child(mi)
		fnodes[i] = mi
	if cables.size() == Defs.LAYERS:
		_rebuild_cables()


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
		_toast(Lang.t("No ruins to repair on this layer", "ไม่มีซากให้ซ่อมในชั้นนี้") if r["left"] == 0 else Lang.t("Not enough money to repair (cheapest $%d)", "เงินไม่พอซ่อม (ซากถูกสุดต้องใช้ $%d)") % int(ceil(_cheapest_ruin())))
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
			Defs.T_ORE: _toast("แหล่งแร่หายาก: สร้างเหมืองแร่หายากได้ (ส่งออกแพงสุด) ผลึกม่วง/ฟ้าอยู่นอกโดม" if city.lk(i) == 4 else "แหล่งแร่: สร้างเหมืองแร่ได้ (ใต้ดินให้ผลผลิต x1.5)")
			Defs.T_DOME: _toast("เขตโดม: อากาศหายใจได้ สร้างที่อยู่อาศัย ร้านค้า ท่องเที่ยว บริการ ได้ (นอกโดมสร้างไม่ได้)")
			Defs.T_SAND: _toast("ชายหาด: สร้างได้เหมือนที่ว่าง และเป็นที่ตั้งของสิ่งปลูกสร้างริมหาด")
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
		_toast("เหมืองแร่หายาก: ขุดผลึกบนดวงจันทร์นอกโดม ผลิตแร่หายาก (ส่งออกแพงสุด $14/หน่วย) ต้องมีถนนต่อถึงฐานปล่อยจรวด" + _bad_text(i))
	elif t == Defs.LAUNCHPAD:
		_toast("ฐานปล่อยจรวด: ส่งออก 120 หน่วย/รอบ (ศูนย์ส่งออกของอวกาศ) ต่อทางเดินถึงเหมืองและร้านค้า" + _bad_text(i))
	elif t == Defs.HOTEL:
		_toast("โรงแรมฟ้า: รายได้ท่องเที่ยว ยิ่งเมืองสะอาดยิ่งได้เยอะ มีสนามบินได้ x1.5" + _bad_text(i))
	elif t == Defs.CELLTOWER:
		_toast("เสาสัญญาณ: ครอบคลุม 7 ช่องในชั้นเดียวกัน ต้องต่อสาย Fiber (หรือวางติดกัน) ถึงบริษัทโทรศัพท์จึงออนไลน์")
	elif t == Defs.BASESTATION:
		_toast("สถานีรับส่งสัญญาณ: ครอบคลุม 13 ช่อง ต้องต่อสาย Fiber (หรือวางติดกัน) ถึงบริษัทโทรศัพท์")
	elif t == Defs.TELCO:
		_toast("บริษัทโทรศัพท์: รับสมาชิก 400 คน เก็บค่าบริการทุกรอบ เสาที่ต่อสายถึงจึงออนไลน์")
	elif t == Defs.SATSTATION:
		_toast("สถานีดาวเทียม: ครอบคลุมรัศมี 22 ช่องทุกชั้นพร้อมกัน ไม่ต้องต่อสาย รับสมาชิก 500 คน")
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
		_toast("บำบัดน้ำเสีย: รับ %d หน่วย ต้องมีท่อน้ำเสีย (สีน้ำตาล) ต่อจากบ้านมาถึง (ตอนนี้น้ำเสียรวม %d)" % [Defs.INFO[t]["supply"], int(city.stats.get("sew_dem", 0))])
	elif t == Defs.PARK:
		_toast("สวน: บ้านในรัศมี %d ช่องจ่ายภาษีเพิ่ม 15%% และช่วยดัชนีสิ่งแวดล้อม" % Defs.PARK_R)
	elif Defs.is_road(t):
		_toast("%s: ปริมาณรถ %d/%d  ความเร็ว x%.1f%s" % [Defs.INFO[t]["name"], city.traffic[i], Defs.road_cap(t), Defs.road_speed(t),
			"  (ไม่มีทางเข้าออกตรงจากอาคาร ต้องต่อผ่านถนนอื่น)" if t == Defs.EXPRESSWAY else ""])
	elif city.is_consumer(t):
		var bad := []
		if not city.road_ok[i]: bad.append("ไม่ติดถนน")
		else:
			if not city.power_ok[i]: bad.append("ไม่มีไฟ (ต่อตู้ไฟด้วยสายใต้ดินถึงโรงไฟฟ้า/กำลังผลิตไม่พอ)")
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
			ok_txt += " | น้ำเสียยังไม่ถูกบำบัด (ต้องมีท่อน้ำเสียต่อถึงโรงบำบัด)"
		var shown_name := str(Defs.INFO[t]["name"])
		if t == Defs.SHOP:
			shown_name = Defs.SHOP_KINDS[Defs.shop_variant(_mesh_seed(t, i))]
		if city.lv(i) > 1 and Defs.upgradable(t):
			shown_name += " (ระดับ %d)" % city.lv(i)
		_toast("%s: %s" % [shown_name, ok_txt if bad.is_empty() else ", ".join(bad)])
	else:
		_toast(Defs.INFO[t]["name"])


# ---------------------------------------------------------------- สร้างวัตถุ 3D
# วัสดุของถนน: พื้นผิว 0 = ตัวถนน (ย้อมสีตามความหนาแน่นรถ) 1 = ไฟเรืองแสง 2 = กระจกโปร่งใส (ท่อใต้น้ำ)
func _road_mats(mi: MeshInstance3D) -> void:
	var m = mi.get_meta("rmat") if mi.has_meta("rmat") else null
	if m == null:
		m = mat_vc.duplicate()
		mi.set_meta("rmat", m)
	mi.material_override = null
	mi.set_surface_override_material(0, m)
	var sc := mi.mesh.get_surface_count()
	if sc > 1:
		mi.set_surface_override_material(1, window_on)
	if sc > 2:
		mi.set_surface_override_material(2, glass_mat)


func _mesh_seed(t: int, i: int) -> int:
	if t == Defs.TRACK or t == Defs.MTRACK:
		return 0
	if t == Defs.CURVE or t == Defs.HIGHWAY or t == Defs.EXPRESSWAY:
		return _road_mask(i)
	if t == Defs.ROAD:   # bit0-3 ทิศที่ต่อ bit4-6 ชั้น ส่วนบนใช้สุ่มลวดลาย/โคมไฟ
		return (city.lx(i) * 131 + city.lz(i) * 17 + city.lk(i) * 7) * 128 + city.lk(i) * 16 + _road_mask(i)
	if t >= Defs.GOV_CENTER and t <= Defs.COMMAND_HQ:
		return ((city.lk(i) & 7) << 16) | 0x80000 | ((city.lx(i) * 131 + city.lz(i) * 17 + t) & 0xFFFF)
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
	mi.mesh = LP.build(t, _mesh_seed(t, i), city.lv(i))
	if city.lv(i) > 1 and Defs.upgradable(t) and t != Defs.POLE:
		mi.scale = Vector3(1.0, 1.0 + 0.12 * (city.lv(i) - 1), 1.0)   # อัปเกรดแล้วตัวอาคารสูงขึ้น
	if t == Defs.CURVE or t == Defs.HIGHWAY or t == Defs.EXPRESSWAY or t == Defs.ROAD:
		mi.set_meta("rm", _road_mask(i))
	if t == Defs.ROAD and (_enclosed(city.lk(i)) or city.lk(i) == 5):
		mi.mesh = _capsule_mesh(_capsule_mask(i), city.lk(i))
		mi.set_meta("cap", _capsule_mask(i))
	mi.material_override = null if Defs.is_road(t) else mat_vc
	mi.position = _cell_center(i)
	layer_roots[city.lk(i)].add_child(mi)
	nodes[i] = mi
	if sub_view and city.lk(i) == layer and not Defs.is_road(t):
		mi.visible = false
	if city.lk(i) == 2 and BOB_TYPES.has(t):
		hover_set[i] = mi.position.y
	if mi.mesh.get_surface_count() > 1:
		mi.set_surface_override_material(1, window_on)
	if mi.mesh.get_surface_count() > 2:
		mi.set_surface_override_material(2, glass_mat)
	if Defs.is_road(t):
		_road_mats(mi)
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
					_road_mats(n as MeshInstance3D)
			if t == Defs.ROAD and not (_enclosed(city.lk(i)) or city.lk(i) == 5):
				var rm2 := _road_mask(i)
				if int(n.get_meta("rm", -1)) != rm2:
					n.set_meta("rm", rm2)
					(n as MeshInstance3D).mesh = LP.build(t, _mesh_seed(t, i))
					_road_mats(n as MeshInstance3D)
			if t == Defs.ROAD and (_enclosed(city.lk(i)) or city.lk(i) == 5):
				var cm := _capsule_mask(i)
				if int(n.get_meta("cap", -1)) != cm:
					n.set_meta("cap", cm)
					(n as MeshInstance3D).mesh = _capsule_mesh(cm, city.lk(i))
					_road_mats(n as MeshInstance3D)
			var f := clampf(float(city.traffic[i]) / Defs.road_cap(t), 0.0, 1.0)
			var rmat = n.get_meta("rmat") if n.has_meta("rmat") else null
			if rmat != null:
				rmat.albedo_color = Color.WHITE.lerp(Color(1.0, 0.35, 0.3), f)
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


# เส้นท่อต่อเนื่อง: ลากริบบิ้นระหว่างช่องท่อที่ติดกัน (รวมทแยง) ช่วงตรงจึงเห็นเป็นเส้นเดียวไม่มีจุดทุกช่อง
func _pipe_lines(sts: Array, used: Array, arr: PackedByteArray, col: Color, w: float, dy: float, lane: float) -> void:
	for i in arr.size():
		if arr[i] != 1:
			continue
		var k := city.lk(i)
		var x := city.lx(i)
		var z := city.lz(i)
		for d in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(1, -1)]:
			if city.inb(x + d.x, z + d.y):
				var j: int = city.idx(x + d.x, z + d.y, k)
				if arr[j] == 1:
					var ca := _cell_center(i)
					var cb := _cell_center(j)
					var pd := cb - ca
					pd.y = 0.0
					var off := Vector3(-pd.z, 0, pd.x).normalized() * lane + Vector3(0, dy, 0)
					LP.ribbon(sts[k], ca + off, cb + off, w, col)
					used[k] = true


func _rebuild_cables() -> void:
	var sts := []
	var used := []
	for k in Defs.LAYERS:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		sts.append(st)
		used.append(false)
	if sub_view:   # โหมดใต้ผิว: สายใต้ดินแยกสี ไฟ=เหลือง สื่อสาร=แดง ยกต่างระดับเล็กน้อยให้ทับกันได้ (ท่อน้ำเป็นฟ้าอยู่แล้ว)
		for w in city.wires:
			var wk := city.lk(w[0])
			var pts: Array = [int(w[0])]
			for c in (w[2] as PackedInt32Array):
				pts.append(int(c))
			pts.append(int(w[1]))
			for n in range(pts.size() - 1):
				var pa := _cell_center(pts[n])
				var pb := _cell_center(pts[n + 1])
				var dir := pb - pa
				dir.y = 0.0
				var perp := Vector3(-dir.z, 0, dir.x).normalized()   # แต่ละชนิดมีเลนของตัวเอง ทับช่องเดียวกันแล้วยังเห็นครบ: ไฟ -0.27 / สื่อสาร -0.09 / ท่อน้ำ +0.09 / น้ำเสีย +0.27
				if w[3] == 0:
					LP.ribbon(sts[wk], pa + perp * -0.27 + Vector3(0, 0.07, 0), pb + perp * -0.27 + Vector3(0, 0.07, 0), 0.08, Color("#f2c14e"))
				else:   # สายสื่อสาร: เยื้องไปอีกข้าง ทับช่องเดียวกับสายไฟแล้วยังเห็นทั้งสองสี
					LP.ribbon(sts[wk], pa + perp * -0.09 + Vector3(0, 0.07, 0), pb + perp * -0.09 + Vector3(0, 0.07, 0), 0.08, Color("#e0453a"))
			used[wk] = true
	if sub_view:   # ท่อน้ำ/ท่อน้ำเสียอยู่ใต้ผิว เห็นเฉพาะโหมดใต้ผิว: ช่วงตรงเป็นเส้นต่อเนื่อง + เส้นเชื่อมเข้าอาคาร
		_pipe_lines(sts, used, city.pipe, Color("#3a9bdc"), 0.09, 0.07, 0.09)
		_pipe_lines(sts, used, city.sewer, Color("#8b5a2b"), 0.08, 0.07, 0.27)
		for l in city.links_water:
			var k := city.lk(l.x)
			LP.ribbon(sts[k], _anchor(l.x, false), _anchor(l.y, false), 0.1, Color("#3a9bdc"))
			used[k] = true
		for l in city.links_sewer:   # ท่อน้ำเสียเชื่อมอาคาร/โรงบำบัด: สีน้ำตาล
			var k := city.lk(l.x)
			LP.ribbon(sts[k], _anchor(l.x, false) + Vector3(0, 0.03, 0), _anchor(l.y, false) + Vector3(0, 0.03, 0), 0.07, Color("#8b5a2b"))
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
	L.append(Lang.t("Money: %s", "เงิน: %s") % (Lang.t("Unlimited", "ไม่จำกัด") if city.sandbox else str(int(city.money))))
	L.append(Lang.t("Income/tick: %+d", "รายได้ต่อรอบ: %+d") % int(s.get("income", 0)))
	L.append(Lang.t("Population: %d", "ประชากร: %d") % int(s.get("pop", 0)))
	L.append(Lang.t("Time: %02d:%02d", "เวลา: %02d:%02d") % [int(hrs), int(fposmod(hrs, 1.0) * 60.0)])
	L.append(Lang.t("Power: %d / %d", "ไฟฟ้า: %d / %d") % [int(s.get("pw_dem", 0)), int(s.get("pw_cap", 0))])
	L.append(Lang.t("Water: %d / %d", "น้ำประปา: %d / %d") % [int(s.get("wt_dem", 0)), int(s.get("wt_cap", 0))])
	L.append(Lang.t("Waste: %d / %d", "ขยะ: %d / %d") % [int(s.get("ws_dem", 0)), int(s.get("ws_cap", 0))])
	L.append(Lang.t("Sewage: %d / %d", "น้ำเสีย: %d / %d") % [int(s.get("sew_dem", 0)), int(s.get("sew_cap", 0))])
	L.append(Lang.t("Congestion: %d%%", "รถติด: %d%%") % int(float(s.get("cong", 0.0)) * 100.0))
	L.append(Lang.t("Metro: %d / %d", "รถไฟ: %d / %d") % [int(s.get("metro", 0)), int(s.get("metro_cap", 0))])
	L.append(Lang.t("Maglev: %d / %d", "รถไฟแม่เหล็ก: %d / %d") % [int(s.get("maglev", 0)), int(s.get("maglev_cap", 0))])
	L.append(Lang.t("Shuttles: %d / %d", "ยานอวกาศรับส่ง: %d / %d") % [int(s.get("shuttle", 0)), int(s.get("shuttle_cap", 0))])
	L.append(Lang.t("Retail Income: +%d", "รายได้ค้าปลีก: +%d") % int(s.get("retail", 0)))
	L.append(Lang.t("Export Income: +%d", "รายได้ส่งออก: +%d") % int(s.get("export", 0)))
	L.append(Lang.t("Wholesale Income: +%d", "รายได้ขายส่ง: +%d") % int(s.get("dump", 0)))
	L.append(Lang.t("Tourism Income: +%d", "รายได้ท่องเที่ยว: +%d") % int(s.get("tourism", 0)))
	L.append(Lang.t("Satisfaction: %d / 100", "ความพึงพอใจ: %d / 100") % int(s.get("sat", 60.0)))
	L.append(Lang.t("Tax (Res/Com/Ind): %d%% / %d%% / %d%%", "ภาษี อยู่อาศัย/การค้า/อุตสาหกรรม: %d%% / %d%% / %d%%") % [city.tax_res, city.tax_com, city.tax_ind])
	L.append(Lang.t("Budget (Edu/Safety/Env): %d%% / %d%% / %d%%", "งบ การศึกษา/ปลอดภัย/สิ่งแวดล้อม: %d%% / %d%% / %d%%") % [city.bud_edu, city.bud_safe, city.bud_env])
	L.append(Lang.t("Debt: $%d", "เงินกู้ค้างชำระ: $%d") % int(city.debt))
	L.append(Lang.t("Clean Energy: %d%%", "พลังงานสะอาด: %d%%") % int(float(s.get("clean", 0.0)) * 100.0))
	L.append(Lang.t("Eco Index: %d / 100", "ดัชนีสิ่งแวดล้อม: %d / 100") % int(s.get("eco", 0.0)))
	L.append(Lang.t("Skill: %d", "ทักษะประชากร: %d") % int(s.get("skill", 0.0)))
	if int(s.get("towers", 0)) > 0:
		L.append(Lang.t("Phone Signal: %d%%  (%d subs · %d/%d online)", "สัญญาณโทรศัพท์: %d%%  (สมาชิก %d คน · เสา/สถานี %d ออนไลน์ %d)") % [int(float(s.get("signal", 0.0)) * 100.0), int(s.get("subs", 0)), int(s.get("online", 0)) if not Lang.is_th() else int(s.get("towers", 0)), int(s.get("towers", 0)) if not Lang.is_th() else int(s.get("online", 0))])
		L.append(Lang.t("Telco Revenue: +%d", "รายได้ค่าบริการโทรศัพท์: +%d") % int(s.get("telco_rev", 0)))
	if int(s.get("fiber_n", 0)) > 0:
		L.append(Lang.t("Comm Modules: %d  ·  Cables: %d", "โมดูลสื่อสาร: %d ตู้  ·  สายใต้ดิน: %d เส้น") % [int(s.get("fiber_n", 0)), int(s.get("wires", 0))])
	_update_locks()
	_update_tracker()
	if int(s.get("ins", 0)) > 0 and not city.sandbox:
		L.append(Lang.t("Insurance: %s", "ประกัน: %s") % Defs.INSURANCE[int(s["ins"])]["name"])
		L.append(Lang.t("Premium: $%d/tick (-%d%%)", "เบี้ยประกัน: $%d ต่อรอบ (ลด %d%%)") % [int(s.get("premium", 0)), int(float(s.get("disc", 0.0)) * 100.0)])
		L.append(Lang.t("Claims Paid: $%d", "เคลมแล้ว: $%d") % int(s.get("claims", 0)))
		if int(s.get("ins_wait", 0)) > 0:
			L.append(Lang.t("Waiting Period: %d ticks", "รอประกันมีผล: %d รอบ") % int(s["ins_wait"]))
	if ins_btn != null:
		ins_btn.text = Lang.t("Insurance: —", "ประกัน: —") if city.sandbox else (Lang.t("Insurance: ", "ประกัน: ") + Defs.INSURANCE[int(s.get("ins", 0))]["name"])
	var fxd: Dictionary = s.get("fx", {})
	for k in fxd:
		L.append(Lang.t("%s: %ds left", "%s: เหลือ %d วินาที") % [Defs.WEIRD_FX_NAMES.get(k, k), int(fxd[k]) * int(Defs.TICK_SECONDS)])
	if int(s.get("ruin_n", 0)) > 0:
		L.append(Lang.t("Ruins: %d", "ซากอาคาร: %d หลัง") % int(s.get("ruin_n", 0)))
		L.append(Lang.t("Repair Cost: $%d", "ค่าซ่อมทั้งหมด: $%d") % int(s.get("ruin_cost", 0)))
	if int(s.get("fires", 0)) > 0:
		L.append(Lang.t("Fires: %d", "ไฟไหม้: %d จุด") % int(s.get("fires", 0)))
	if int(s.get("floods", 0)) > 0:
		L.append(Lang.t("Floods: %d", "น้ำท่วม: %d หลัง") % int(s.get("floods", 0)))
	if int(s.get("spill", 0)) > 0:
		L.append(Lang.t("Oil Spills: %d", "น้ำมันรั่ว: %d") % int(s.get("spill", 0)))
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
	if city != null and city.fiber_rev != fiber_seen:
		_sync_fiber()
	if city != null and city.sub_rev != sub_seen:
		_sync_sub()
	if tool_sc != null and not tdrag_moving and absf(tdrag_vel) > 0.6:   # แรงเฉื่อยหลังปล่อยนิ้ว
		tool_sc.scroll_horizontal += int(tdrag_vel)
		tdrag_vel *= 0.92
	if in_menu:
		yaw += delta * 0.08
		_update_cam()
		day_t = fposmod(day_t + delta / DAY_LEN, 1.0)
		_update_daynight()
		_update_bgm(delta)
		menu_confirm_t = maxf(0.0, menu_confirm_t - delta)
		if menu_confirm_t <= 0.0 and menu_confirm != "":
			menu_confirm = ""
			_menu_refresh()
		return
	var sim_dt := 0.0 if sim_paused else delta * float(sim_speed)
	_update_disasters(sim_dt)
	_update_weird(sim_dt)
	_update_fx(sim_dt)
	_update_ships(sim_dt)
	tick_timer += sim_dt
	if tick_timer >= Defs.TICK_SECONDS:
		tick_timer = 0.0
		city.tick()
		for e in city.hazard_events:
			_toast(e)
		_drain_diplo()
		_drop_destroyed()
		_refresh()
	if msg_t > 0.0:
		msg_t -= delta
		if msg_t <= 0.0:
			_refresh_text()
	_update_movers(sim_dt)
	_update_shuttles(sim_dt)
	_update_peds(sim_dt)
	_update_fish(sim_dt)
	_update_clouds(sim_dt)
	_animate_farms(sim_dt)
	_animate_hover()
	var ty: float = Defs.LAYER_Y[layer]
	if absf(focus.y - ty) > 0.005:
		focus.y = lerpf(focus.y, ty, 1.0 - exp(-7.0 * delta))
		_update_cam()
	day_t = fposmod(day_t + sim_dt / DAY_LEN, 1.0)
	_update_daynight()
	_update_bgm(delta)
	ui_t += delta
	if ui_t >= 0.5:
		ui_t = 0.0
		_refresh_text()
	autosave_t += delta
	if autosave_t >= 30.0:
		autosave_t = 0.0
		_save_game(true)


# ---------------------------------------------------------------- UI
func _apply_bus_vol(bus_name: String, v: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx >= 0:
		AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(v, 0.0001)))


func _save_audio_cfg() -> void:
	var cf := ConfigFile.new()
	for bn in ["Master", Sfx.BUS_MUSIC, Sfx.BUS_SFX, Sfx.BUS_AMBIENCE]:
		var idx := AudioServer.get_bus_index(bn)
		cf.set_value("vol", bn, float(audio_vols.get(bn, 1.0)))
		cf.set_value("mute", bn, idx >= 0 and AudioServer.is_bus_mute(idx))
	cf.save(AUDIO_CFG)


func _load_audio_cfg() -> void:
	var cf := ConfigFile.new()
	if cf.load(AUDIO_CFG) != OK:
		for bn in audio_vols:
			_apply_bus_vol(bn, float(audio_vols[bn]))
		return
	for bn in ["Master", Sfx.BUS_MUSIC, Sfx.BUS_SFX, Sfx.BUS_AMBIENCE]:
		var v := clampf(float(cf.get_value("vol", bn, float(audio_vols.get(bn, 1.0)))), 0.0, 1.5)
		audio_vols[bn] = v
		_apply_bus_vol(bn, v)
		var idx := AudioServer.get_bus_index(bn)
		if idx >= 0:
			AudioServer.set_bus_mute(idx, bool(cf.get_value("mute", bn, false)))


func _set_bus_vol(val: float, bus_name: String, val_lbl: Label) -> void:
	var v := clampf(val, 0.0, 1.5)
	audio_vols[bus_name] = v
	_apply_bus_vol(bus_name, v)
	val_lbl.text = "%d%%" % int(round(v * 100.0))
	_save_audio_cfg()


func _on_mute(on: bool, btn: Button) -> void:
	AudioServer.set_bus_mute(0, on)
	btn.text = Lang.t("Audio: OFF", "เสียง: ปิด") if on else Lang.t("Audio: ON", "เสียง: เปิด")
	_save_audio_cfg()


func _toggle_bus(off: bool, bus_name: String, label: String, btn: Button) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx >= 0:
		AudioServer.set_bus_mute(idx, off)
	btn.text = ("%s: " + Lang.t("OFF", "ปิด")) % label if off else ("%s: " + Lang.t("ON", "เปิด")) % label
	_save_audio_cfg()
	if not off and bus_name == Sfx.BUS_SFX:
		_play("click")


# เลือกชั้นที่จะดู/สร้าง: ชั้นที่สูงกว่าถูกซ่อน (มองจากฟ้าจะเห็นพื้นดินอยู่ข้างล่าง)
func _apply_layer_view() -> void:
	for j in Defs.LAYERS:
		var below_j := false
		(layer_roots[j] as Node3D).visible = (j == layer) or (layer == 5 and j == 1) or below_j
	if space_deco != null:
		space_deco.visible = layer == 4
	for t in tool_btns:
		var b: Button = tool_btns[t]
		if Defs.INFO.has(t):
			_set_tool_text(b, Lang.bldg_name(int(t), str(Defs.INFO[t]["name"])), "$%d" % int(round(city.cost_at(t, _price_layer(t)))))
	if cat_tabs.size() > 0:
		_refresh_toolbar()
	_apply_thumb_layer()
	_update_locks()


const LAYER_BTN_NAMES := {4: "ดวงจันทร์", 5: "บรรยากาศ", 2: "พื้นน้ำ", 1: "พื้นดิน", 0: "ใต้ดิน", 3: "ใต้น้ำ"}


func _set_layer(k: int) -> void:
	var rank := {3: 0, 0: 1, 1: 2, 2: 2, 5: 3, 4: 4}
	var going_up: bool = int(rank.get(k, 2)) >= int(rank.get(layer, 2))
	if not city.is_zone_unlocked(k):   # โซนยังล็อก: บอกเงื่อนไข และคงอยู่ชั้นเดิม
		_play("error")
		_toast("โซน%s ยังล็อกอยู่: ต้อง%s" % [Defs.ZONE_NAMES[k], Defs.zone_text(k)])
		if layer_btns.has(layer):
			(layer_btns[layer] as Button).button_pressed = true
		return
	focus.x += _layer_off(k) - _layer_off(layer)
	layer = k
	_apply_sub_view()
	_sel_clear()
	cursor.visible = false
	last_cell = Vector2i(-1, -1)
	_apply_layer_view()
	_update_daynight()
	_play("layer_up" if going_up else "layer_down")
	_toast(Lang.t("Layer: ", "ชั้น: ") + Lang.layer_name(int(k)))


func _set_tool(t: int) -> void:
	_play("click")
	if Defs.INFO.has(t) and not city.is_unlocked(t):   # ยังไม่ปลดล็อก: บอกเงื่อนไข และกลับไปโหมดเลื่อนดู
		_toast("%s ยังล็อกอยู่: ต้อง%s" % [Defs.INFO[t]["name"], Defs.unlock_text(t)])
		cur_tool = Defs.PAN
		if tool_btns.has(Defs.PAN):
			(tool_btns[Defs.PAN] as Button).button_pressed = true
		_clear_bp()
		_sel_clear()
		cursor.visible = false
		return
	cur_tool = t
	if (Defs.is_sub(t) or _is_wire(t)) and not sub_view:   # วางท่อ/ราง/สายใต้ดิน: เปิดโหมดมองใต้ผิวให้เอง
		sub_view = true
		_apply_sub_view()
	_clear_bp()
	_sel_clear()
	cursor.visible = false


const CATEGORIES_BASE := [
	["ก่อสร้าง", [Defs.ROAD, Defs.HOUSE, Defs.CONDO, Defs.BUNKER, Defs.SEADOME, Defs.SPACEHAB, Defs.SHOP, Defs.MALL]],
	["ท่องเที่ยว", [Defs.HOTEL, Defs.HELIPAD, Defs.BEACHRESORT, Defs.SKIRESORT, Defs.CRYSTALCAVE, Defs.AQUARIUM, Defs.OBSERVATORY]],
	["สาธารณูปโภค", [Defs.POLE, Defs.WIRE, Defs.COMMWIRE, Defs.PIPE, Defs.SEWER, Defs.POWER, Defs.HYDRO, Defs.WIND, Defs.GEOTHERMAL, Defs.TIDAL, Defs.SOLARARRAY, Defs.WATER, Defs.CLOUDWATER, Defs.DESAL, Defs.ICEPLANT, Defs.LANDFILL, Defs.RECYCLE, Defs.FIBER, Defs.CELLTOWER, Defs.BASESTATION, Defs.TELCO, Defs.SATSTATION]],
	["สิ่งแวดล้อม", [Defs.SOLAR, Defs.WASTEWATER, Defs.PARK, Defs.PLANT]],
	["ขนส่ง", [Defs.LANE, Defs.CURVE, Defs.HIGHWAY, Defs.EXPRESSWAY, Defs.LIFT, Defs.STATION, Defs.TRACK, Defs.MSTATION, Defs.MTRACK, Defs.SHUTTLEPORT]],
	["บริการ", [Defs.FIRESTATION, Defs.WARNCENTER, Defs.SCHOOL, Defs.UNIVERSITY]],
	["ราชการ", [Defs.GOV_CENTER, Defs.COURT, Defs.MINISTRY, Defs.PARLIAMENT, Defs.PM_OFFICE]],
	["ผลิต/ค้าขาย", [Defs.LUMBER, Defs.FISHERY, Defs.MINE, Defs.FARM, Defs.SEAFARM, Defs.DEEPFISH, Defs.OILRIG, Defs.GASRIG, Defs.ASTEROIDMINE, Defs.FACTORY, Defs.EXPORT, Defs.PORT, Defs.AIRFIELD, Defs.AIRPORT, Defs.LAUNCHPAD]],
	["การทูต/ทหาร", [Defs.EMBASSY, Defs.RADAR, Defs.SAM, Defs.MILITARY_CAMP, Defs.COMMAND_HQ, Defs.MISSILE_BASE]],
]
static var CATEGORIES: Array = _build_cats()
var cur_cat := 0
var cat_tabs := []


# เพิ่มรายการแคตตาล็อกเข้าแต่ละหมวด + หมวดใหม่ "ที่อยู่อาศัย" และ "ร้านค้า" (เรียงตามราคา)
static func _build_cats() -> Array:
	var cats: Array = []
	for c in CATEGORIES_BASE:
		cats.append([c[0], c[1].duplicate()])
	var homes := []
	var shops := []
	var by_name := {}
	for j in cats.size():
		by_name[cats[j][0]] = j
	var map := {"tour": "ท่องเที่ยว", "svc": "บริการ", "eco": "สิ่งแวดล้อม", "hub": "ผลิต/ค้าขาย", "work": "ผลิต/ค้าขาย"}
	var items: Array = Defs.Catalog.items().duplicate()
	items.sort_custom(func(a, b): return a["cost"] < b["cost"])
	for d in items:
		match d["kind"]:
			"home": homes.append(d["id"])
			"shop": shops.append(d["id"])
			_: cats[by_name[map[d["kind"]]]][1].append(d["id"])
	cats.insert(1, ["ที่อยู่อาศัย", homes])
	cats.insert(2, ["ร้านค้า", shops])
	return cats


# ชั้นนี้สร้างชนิด t ได้ไหม (ปลูกต้นไม้ได้ทุกชั้นยกเว้นใต้ดิน)
func _allowed_here(t: int) -> bool:
	if t == Defs.PLANT:
		return layer == 1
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
	if tool_sc != null:
		tdrag_vel = 0.0
		tool_sc.scroll_horizontal = 0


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
	if cur_tool != Defs.PAN and cur_tool != Defs.BULLDOZE and cur_tool != Defs.UPGRADE and not _allowed_here(cur_tool):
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
			"pause":
				draw_rect(Rect2(o + Vector2(0.22, 0.16) * s, Vector2(0.20, 0.68) * s), col)
				draw_rect(Rect2(o + Vector2(0.58, 0.16) * s, Vector2(0.20, 0.68) * s), col)
			"play":
				draw_colored_polygon(_pts(o, s, [[0.24, 0.14], [0.86, 0.5], [0.24, 0.86]]), col)
			"ff2":
				draw_colored_polygon(_pts(o, s, [[0.10, 0.18], [0.50, 0.5], [0.10, 0.82]]), col)
				draw_colored_polygon(_pts(o, s, [[0.48, 0.18], [0.88, 0.5], [0.48, 0.82]]), col)
			"ff3":
				draw_colored_polygon(_pts(o, s, [[0.04, 0.20], [0.36, 0.5], [0.04, 0.80]]), col)
				draw_colored_polygon(_pts(o, s, [[0.34, 0.20], [0.66, 0.5], [0.34, 0.80]]), col)
				draw_colored_polygon(_pts(o, s, [[0.64, 0.20], [0.96, 0.5], [0.64, 0.80]]), col)
			"menu":
				for k in 3:
					draw_rect(Rect2(o + Vector2(0.14, 0.2 + 0.26 * k) * s, Vector2(0.72, 0.12) * s), col)
			"info":
				draw_circle(o + Vector2(0.5, 0.5) * s, s * 0.44, Color(1, 1, 1, 0.22))
				draw_circle(o + Vector2(0.5, 0.28) * s, s * 0.07, col)
				draw_rect(Rect2(o + Vector2(0.44, 0.42) * s, Vector2(0.12, 0.34) * s), col)
			"lock":
				draw_circle(o + Vector2(0.5, 0.5) * s, s * 0.5, Color(0, 0, 0, 0.55))
				draw_arc(o + Vector2(0.5, 0.4) * s, s * 0.15, PI, TAU, 12, col, s * 0.08)
				draw_line(o + Vector2(0.35, 0.4) * s, o + Vector2(0.35, 0.5) * s, col, s * 0.08)
				draw_line(o + Vector2(0.65, 0.4) * s, o + Vector2(0.65, 0.5) * s, col, s * 0.08)
				draw_rect(Rect2(o + Vector2(0.27, 0.5) * s, Vector2(0.46, 0.3) * s), col)
				draw_circle(o + Vector2(0.5, 0.62) * s, s * 0.05, Color(0.2, 0.15, 0.05))
				draw_rect(Rect2(o + Vector2(0.48, 0.62) * s, Vector2(0.04, 0.1) * s), Color(0.2, 0.15, 0.05))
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
			"upgrade":
				draw_colored_polygon(_pts(o, s, [[0.5, 0.04], [0.92, 0.5], [0.66, 0.5], [0.66, 0.96], [0.34, 0.96], [0.34, 0.5], [0.08, 0.5]]), col)
				draw_colored_polygon(_pts(o, s, [[0.5, 0.18], [0.72, 0.42], [0.28, 0.42]]), col.lightened(0.35))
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
var thumbs_l := {}   # ไอคอนแยกตามชั้น (ถนน/ร้านค้า): คีย์ = ชนิด*10+ชั้น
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
	_chip("money", Lang.t("Unlimited", "ไม่จำกัด") if city.sandbox else "%s %+d" % [_short(city.money), inc], Color("#a8ffaa") if (inc >= 0 or city.sandbox) else bad)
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
	var t_sfx := " ⏸" if sim_paused else (" x%d" % sim_speed if sim_speed > 1 else "")
	_chip("time", "%02d:%02d%s" % [int(hrs), int(fposmod(hrs, 1.0) * 60.0), t_sfx])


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
	title.text = Lang.t("Budget & Taxes", "งบประมาณและภาษี")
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
		nm.text = Lang.t({"tax_res": "Residential Tax", "tax_com": "Commercial/Tourism Tax", "tax_ind": "Industrial/Export Tax", "bud_edu": "Education Budget", "bud_safe": "Safety Budget", "bud_env": "Environment Budget"}.get(str(r[0]), str(r[1])), str(r[1]))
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
	var b1 := _big_button(Lang.t("Borrow +$%d", "กู้ +$%d") % Defs.LOAN_STEP, Vector2(238, 52), 23)
	b1.pressed.connect(_do_loan.bind(true))
	var b2 := _big_button(Lang.t("Repay $%d", "คืน $%d") % Defs.LOAN_STEP, Vector2(238, 52), 23)
	b2.pressed.connect(_do_loan.bind(false))
	loan.add_child(b1)
	loan.add_child(b2)
	left.add_child(loan)
	budget_sum = Label.new()
	budget_sum.add_theme_font_size_override("font_size", 21)
	budget_sum.custom_minimum_size = Vector2(380, 0)
	hb.add_child(budget_sum)
	var hint := Label.new()
	hint.text = Lang.t("Business tax over ~14% reduces revenue / High residential tax lowers satisfaction / Safety budget reduces disaster damage / Education & Environment boost skill & eco.", "ภาษีธุรกิจเกิน ~14% รายได้จะลดลง / ภาษีที่อยู่อาศัยสูงทำให้ไม่พอใจ / งบความปลอดภัยสูงลดความเสียหายภัยพิบัติ / งบการศึกษาและสิ่งแวดล้อมเพิ่มทักษะและพื้นที่สีเขียว")
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.custom_minimum_size = Vector2(900, 0)
	hint.add_theme_font_size_override("font_size", 18)
	hint.add_theme_color_override("font_color", Color("#9fb0c8"))
	v.add_child(hint)
	var close := _big_button(Lang.t("Close", "ปิด"), Vector2(880, 56), 26)
	close.pressed.connect(_hide_modal.bind(budget_root))
	v.add_child(close)


func _adjust_budget(key: String, delta: int, lo: int, hi: int) -> void:
	_play("click")
	city.set(key, clampi(int(city.get(key)) + delta, lo, hi))
	city.tick(false)
	_refresh_budget()
	_update_chips()


func _do_loan(take: bool) -> void:
	var msg: String = city.borrow(float(Defs.LOAN_STEP)) if take else city.repay(float(Defs.LOAN_STEP))
	if msg != "":
		_play("error")
		_toast(msg)
	else:
		_play("coin")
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
	var mood := Lang.t("Happy", "มีความสุข") if sat >= 75 else (Lang.t("Content", "พอใจ") if sat >= 50 else (Lang.t("Unhappy", "ไม่พอใจ") if sat >= 30 else Lang.t("Protesting", "ประท้วง")))
	var L: Array = []
	L.append(Lang.t("Satisfaction %d / 100 (%s)", "ความพึงพอใจ %d / 100 (%s)") % [sat, mood])
	L.append(Lang.t("— Revenue / tick —", "— รายรับต่อรอบ —"))
	L.append(Lang.t("Residential Tax  +%d", "ภาษีที่อยู่อาศัย  +%d") % int(s.get("res_rev", 0)))
	L.append(Lang.t("Commercial Tax  +%d", "ภาษีการค้า  +%d") % int(s.get("com_rev", 0)))
	L.append(Lang.t("Industrial Tax  +%d", "ภาษีอุตสาหกรรม  +%d") % int(s.get("ind_rev", 0)))
	L.append(Lang.t("Transit Fares  +%d", "ค่าโดยสารขนส่ง  +%d") % int(s.get("fare", 0)))
	L.append(Lang.t("— Expenses / tick —", "— รายจ่ายต่อรอบ —"))
	L.append(Lang.t("Upkeep  -%d", "บำรุงอาคาร  -%d") % int(s.get("upkeep", 0)))
	L.append(Lang.t("Insurance / Fines  -%d", "ประกัน/ค่าปรับ  -%d") % int(float(s.get("premium", 0)) + float(s.get("fine", 0))))
	L.append(Lang.t("Edu / Safety / Env  -%d / -%d / -%d", "งบการศึกษา / ปลอดภัย / สิ่งแวดล้อม  -%d / -%d / -%d") % [int(s.get("exp_edu", 0)), int(s.get("exp_safe", 0)), int(s.get("exp_env", 0))])
	L.append(Lang.t("Loan Interest  -%d", "ดอกเบี้ยเงินกู้  -%d") % int(s.get("interest", 0)))
	L.append(Lang.t("Net / tick  %+d", "สุทธิต่อรอบ  %+d") % int(s.get("income", 0)))
	L.append(Lang.t("Debt $%d / Limit $%d", "เงินกู้ $%d / เพดาน $%d") % [int(city.debt), int(s.get("debt_max", 0))])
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


# ปุ่มที่ล็อก: โชว์ไอคอนกุญแจ + ไอคอนเงื่อนไข (pop/quest/skill) กับตัวเลข แทนข้อความยาวๆ
func _set_tool_lock(b: Button, name_t: String, icon_kind: String, price_t: String) -> void:
	_set_tool_text(b, name_t, price_t)
	if not b.has_meta("lock"):
		return
	(b.get_meta("lock") as Control).visible = icon_kind != ""
	var pic := b.get_meta("pic") as IconDraw
	pic.visible = icon_kind != ""
	if icon_kind != "":
		pic.kind = icon_kind
		pic.queue_redraw()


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
	var prow := HBoxContainer.new()
	prow.alignment = BoxContainer.ALIGNMENT_CENTER
	prow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prow.add_theme_constant_override("separation", 4)
	var pic := IconDraw.new("pop", Color("#e8f0ff"))
	pic.custom_minimum_size = Vector2(24, 24)
	pic.visible = false
	prow.add_child(pic)
	prow.add_child(pl)
	v.add_child(prow)
	var lic := IconDraw.new("lock", Color("#ffcf5a"))
	b.add_child(lic)
	lic.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	lic.offset_left = -38.0
	lic.offset_top = 4.0
	lic.offset_right = -4.0
	lic.offset_bottom = 38.0
	lic.visible = false
	b.set_meta("lock", lic)
	b.set_meta("pic", pic)
	b.set_meta("nl", nl)
	b.set_meta("pl", pl)
	tool_btns[t] = b
	return b


func _thumb_mesh(t: int, k: int = 1) -> Mesh:
	if t == Defs.ROAD and k != 1:
		if k == 4:
			return LP.capsule(5)
		if k == 5:
			return LP.skywalk(5)
		return LP.build(t, (k << 4) | 5)
	if t == Defs.SHOP:
		var sd := 0   # ร้านหลายแบบ: ไอคอนแต่ละชั้นโชว์ร้านคนละแบบ
		while Defs.shop_variant(sd) != k % 4:
			sd += 1
		return LP.build(t, sd)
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
	if t == Defs.ROAD:
		return LP.build(t, 21)   # ถนนตรงแนวเหนือ-ใต้ บนพื้นดิน
	if t >= Defs.GOV_CENTER and t <= Defs.COMMAND_HQ:
		return LP.build(t, ((k & 7) << 16) | 0x80000 | 7)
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
	var jobs := []
	for t in icon_rects.keys():
		jobs.append([t, 1])
		if t == Defs.ROAD or t == Defs.SHOP or (t >= Defs.GOV_CENTER and t <= Defs.COMMAND_HQ):
			for k in Defs.LAYERS:
				if k != 1 and Defs.LAYER_ALLOWED[k].has(t):
					jobs.append([t, k])
	for job in jobs:
		var t: int = job[0]
		var lk: int = job[1]
		var m := _thumb_mesh(t, lk)
		mi.mesh = m
		var n := 0
		var only := -1
		for k in Defs.LAYERS:
			if Defs.LAYER_ALLOWED[k].has(t):
				n += 1
				only = k
		var pc := Color("#79c46a")
		var pal := {0: Color("#7a5a3a"), 2: Color("#2f8fd0"), 3: Color("#1c4f7a"), 4: Color("#8d8f99"), 5: Color("#cfe6f7")}
		if n == 1:
			pc = pal.get(only, pc)
		if lk != 1:
			pc = pal.get(lk, pc)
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
			if lk == 1:
				thumbs[t] = tex
			thumbs_l[t * 10 + lk] = tex
			_apply_thumb_layer()
	vp.queue_free()
	_apply_thumb_layer()


# ไอคอนถนน/ร้านค้าในแถบสร้างเปลี่ยนหน้าตาตามชั้นที่กำลังดู
func _apply_thumb_layer() -> void:
	for t in icon_rects:
		var r = icon_rects[t]
		if not is_instance_valid(r):
			continue
		var key: int = t * 10 + layer
		if thumbs_l.has(key):
			(r as TextureRect).texture = thumbs_l[key]
		elif thumbs.has(t):
			(r as TextureRect).texture = thumbs[t]


func _build_details() -> void:
	var mv := _make_modal(900.0, 600.0)
	detail_root = mv[0]
	var v: VBoxContainer = mv[1]
	var title := Label.new()
	title.text = Lang.t("City Details", "รายละเอียดเมือง")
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
	var close := _big_button(Lang.t("Close", "ปิด"), Vector2(860, 60), 28)
	close.pressed.connect(_hide_modal.bind(detail_root))
	v.add_child(close)


func _build_menu_page() -> void:
	var mv := _make_modal(920.0, 860.0)
	menu_page = mv[0]
	var v: VBoxContainer = mv[1]
	var title := Label.new()
	title.text = Lang.t("Menu", "เมนู")
	title.add_theme_font_size_override("font_size", 32)
	title.add_theme_color_override("font_color", Color("#ffd98a"))
	v.add_child(title)
	menu_page_title = title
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
	add.call(Lang.t("Save Game", "บันทึกเกม"), _save_game.bind(false), false)
	add.call(Lang.t("Main Menu", "กลับหน้าแรก"), _open_menu, true)
	var mute: Button = add.call(Lang.t("Audio: ON", "เสียง: เปิด"), Callable(), false)
	mute.toggle_mode = true
	mute.button_pressed = AudioServer.is_bus_mute(0)
	mute.text = Lang.t("Audio: OFF", "เสียง: ปิด") if mute.button_pressed else Lang.t("Audio: ON", "เสียง: เปิด")
	mute.toggled.connect(_on_mute.bind(mute))
	var b_music: Button = add.call(Lang.t("Music: ON", "เพลง: เปิด"), Callable(), false)
	b_music.toggle_mode = true
	b_music.button_pressed = AudioServer.get_bus_index(Sfx.BUS_MUSIC) >= 0 and AudioServer.is_bus_mute(AudioServer.get_bus_index(Sfx.BUS_MUSIC))
	b_music.text = Lang.t("Music: OFF", "เพลง: ปิด") if b_music.button_pressed else Lang.t("Music: ON", "เพลง: เปิด")
	b_music.toggled.connect(_toggle_bus.bind(Sfx.BUS_MUSIC, Lang.t("Music", "เพลง"), b_music))
	var b_sfx: Button = add.call(Lang.t("SFX: ON", "เอฟเฟกต์: เปิด"), Callable(), false)
	b_sfx.toggle_mode = true
	b_sfx.button_pressed = AudioServer.get_bus_index(Sfx.BUS_SFX) >= 0 and AudioServer.is_bus_mute(AudioServer.get_bus_index(Sfx.BUS_SFX))
	b_sfx.text = Lang.t("SFX: OFF", "เอฟเฟกต์: ปิด") if b_sfx.button_pressed else Lang.t("SFX: ON", "เอฟเฟกต์: เปิด")
	b_sfx.toggled.connect(_toggle_bus.bind(Sfx.BUS_SFX, Lang.t("SFX", "เอฟเฟกต์"), b_sfx))
	var b_amb: Button = add.call(Lang.t("Ambience: ON", "บรรยากาศ: เปิด"), Callable(), false)
	b_amb.toggle_mode = true
	b_amb.button_pressed = AudioServer.get_bus_index(Sfx.BUS_AMBIENCE) >= 0 and AudioServer.is_bus_mute(AudioServer.get_bus_index(Sfx.BUS_AMBIENCE))
	b_amb.text = Lang.t("Ambience: OFF", "บรรยากาศ: ปิด") if b_amb.button_pressed else Lang.t("Ambience: ON", "บรรยากาศ: เปิด")
	b_amb.toggled.connect(_toggle_bus.bind(Sfx.BUS_AMBIENCE, Lang.t("Ambience", "บรรยากาศ"), b_amb))
	add.call(Lang.t("All Quests", "เควสต์ทั้งหมด"), _open_quests, true)
	curve_btn = add.call(Lang.t("Curved World: ON", "โลกโค้ง: เปิด"), Callable(), false)
	curve_btn.toggle_mode = true
	curve_btn.button_pressed = not curve_on
	curve_btn.toggled.connect(func(off: bool):
		curve_on = not off
		curve_btn.text = Lang.t("Curved World: OFF", "โลกโค้ง: ปิด") if off else Lang.t("Curved World: ON", "โลกโค้ง: เปิด")
		BendMat.set_enabled(curve_on)
		_play("click"))
	add.call(Lang.t("Budget / Tax", "งบประมาณ/ภาษี"), _open_budget, true)
	add.call(Lang.t("Diplomacy / Trade", "การทูต/การค้า"), _open_diplo, true)
	disaster_btn = add.call(Lang.t("Disasters: ON", "ภัยพิบัติ: เปิด") if disasters_on else Lang.t("Disasters: OFF", "ภัยพิบัติ: ปิด"), Callable(), false)
	disaster_btn.toggle_mode = true
	disaster_btn.button_pressed = not disasters_on
	disaster_btn.toggled.connect(func(off: bool):
		disasters_on = not off
		disaster_btn.text = Lang.t("Disasters: OFF", "ภัยพิบัติ: ปิด") if off else Lang.t("Disasters: ON", "ภัยพิบัติ: เปิด")
		if off:
			pending = {}
		_play("click"))
	add.call(Lang.t("Test Disaster", "ทดสอบภัย"), _force_disaster, true)
	add.call(Lang.t("Repair All", "ซ่อมทั้งหมด"), _repair_all, true)
	ins_btn = add.call(Lang.t("Insurance: None", "ประกัน: ไม่มี"), _cycle_insurance, false)
	weird_btn = add.call(Lang.t("Weird Events: ON", "แปลก: เปิด"), Callable(), false)
	weird_btn.toggle_mode = true
	weird_btn.button_pressed = not weird_on
	weird_btn.toggled.connect(func(off: bool):
		weird_on = not off
		weird_btn.text = Lang.t("Weird Events: OFF", "แปลก: ปิด") if off else Lang.t("Weird Events: ON", "แปลก: เปิด")
		if off:
			weird_plan = {}
		_play("click"))
	add.call(Lang.t("Trigger Weird", "สุ่มเรื่องแปลก"), _force_weird, true)
	var on_lang := func():
		Lang.toggle()
		_apply_lang()
		_play("click")
	lang_btn_page = add.call(Lang.toggle_label(), on_lang, false)
	var vol_title := Label.new()
	vol_title.text = Lang.t("Volume", "ระดับเสียง")
	vol_title.add_theme_font_size_override("font_size", 24)
	vol_title.add_theme_color_override("font_color", Color("#ffd98a"))
	v.add_child(vol_title)
	var vgrid := GridContainer.new()
	vgrid.columns = 2
	vgrid.add_theme_constant_override("h_separation", 24)
	vgrid.add_theme_constant_override("v_separation", 8)
	v.add_child(vgrid)
	for row in [["Master", Lang.t("Master", "เสียงรวม")], [Sfx.BUS_MUSIC, Lang.t("Music", "เพลง")], [Sfx.BUS_SFX, Lang.t("SFX", "เอฟเฟกต์")], [Sfx.BUS_AMBIENCE, Lang.t("Ambience", "บรรยากาศ")]]:
		var bn: String = row[0]
		var lbl_txt: String = row[1]
		var box := VBoxContainer.new()
		box.custom_minimum_size = Vector2(420, 56)
		var hdr := HBoxContainer.new()
		var nm := Label.new()
		nm.text = lbl_txt
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nm.add_theme_font_size_override("font_size", 22)
		var pct := Label.new()
		var cur_v := float(audio_vols.get(bn, 1.0))
		pct.text = "%d%%" % int(round(cur_v * 100.0))
		pct.add_theme_font_size_override("font_size", 22)
		pct.add_theme_color_override("font_color", Color("#cfe6f7"))
		hdr.add_child(nm)
		hdr.add_child(pct)
		var sl := HSlider.new()
		sl.min_value = 0.0
		sl.max_value = 1.5
		sl.step = 0.05
		sl.value = cur_v
		sl.custom_minimum_size = Vector2(420, 32)
		sl.value_changed.connect(_set_bus_vol.bind(bn, pct))
		box.add_child(hdr)
		box.add_child(sl)
		vgrid.add_child(box)
	var close := _big_button(Lang.t("Close", "ปิด"), Vector2(880, 62), 28)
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
	_build_diplo()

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
	sel_bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var sh2 := HBoxContainer.new()
	sh2.add_theme_constant_override("separation", 14)
	sel_bar.add_child(sh2)
	sel_label = Label.new()
	sel_label.add_theme_font_size_override("font_size", 28)
	sel_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sel_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	# ข้อความยาว (สาย/ท่อ) ต้องตัดบรรทัด ไม่ดันแถบจนปุ่มยืนยันหลุดขอบจอ
	sel_label.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	sel_label.custom_minimum_size = Vector2(200, 0)
	sh2.add_child(sel_label)
	var ok_b := _big_button(Lang.t("Confirm", "ยืนยัน"), Vector2(170, 60), 28)
	ok_b.pressed.connect(_sel_confirm)
	sh2.add_child(ok_b)
	var no_b := _big_button(Lang.t("Cancel", "ยกเลิก"), Vector2(150, 60), 28)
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
	for k in [4, 5, 1, 2, 0, 3]:
		var lb := _big_button(Lang.layer_name(int(k)), Vector2(140, 60), 25)
		lb.toggle_mode = true
		lb.button_group = lgroup
		if k == 1:
			lb.button_pressed = true
		lb.pressed.connect(_set_layer.bind(k))
		layer_btns[k] = lb
		var lic := IconDraw.new("lock", Color("#ffcf5a"))
		lb.add_child(lic)
		lic.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		lic.offset_left = -30.0
		lic.offset_top = 3.0
		lic.offset_right = -3.0
		lic.offset_bottom = 30.0
		lic.visible = false
		lb.set_meta("lock", lic)
		vb.add_child(lb)
	var sgap := Control.new()
	sgap.custom_minimum_size = Vector2(0, 8)
	vb.add_child(sgap)
	sub_btn = _big_button(Lang.t("Sub-View", "ใต้ผิว"), Vector2(140, 60), 25)   # โหมดมองท่อน้ำ รางรถไฟ ใต้อาคารและถนน
	sub_btn.toggle_mode = true
	sub_btn.pressed.connect(_toggle_sub_view)
	vb.add_child(sub_btn)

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
	var tvb := VBoxContainer.new()
	tvb.add_theme_constant_override("separation", 4)
	th.add_child(tvb)
	tracker_label = Label.new()
	tracker_label.add_theme_font_size_override("font_size", 22)
	tracker_label.custom_minimum_size = Vector2(330, 0)
	tracker_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tvb.add_child(tracker_label)
	tracker_hint = Label.new()
	tracker_hint.add_theme_font_size_override("font_size", 19)
	tracker_hint.add_theme_color_override("font_color", Color("#bfe6ff"))
	tracker_hint.custom_minimum_size = Vector2(330, 0)
	tracker_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tracker_hint.visible = false
	tvb.add_child(tracker_hint)
	_ignore_mouse(tracker_panel)
	_make_tappable(tracker_panel, _open_quests)

	var time_bar := HBoxContainer.new()
	time_bar.add_theme_constant_override("separation", 6)
	time_bar.alignment = BoxContainer.ALIGNMENT_END
	rbox.add_child(time_bar)
	var mk_tbtn := func(key: String, icon_k: String, cb: Callable) -> void:
		var b := Button.new()
		b.custom_minimum_size = Vector2(54, 46)
		b.focus_mode = Control.FOCUS_NONE
		var ic := IconDraw.new(icon_k, Color.WHITE)
		ic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		ic.offset_left = 10
		ic.offset_top = 8
		ic.offset_right = -10
		ic.offset_bottom = -8
		b.add_child(ic)
		b.pressed.connect(func():
			cb.call()
			_sync_time_btns()
			_update_chips()
			_play("click"))
		time_bar.add_child(b)
		time_btns[key] = [b, ic]
	mk_tbtn.call("pause", "pause", _toggle_sim_pause)
	mk_tbtn.call("1", "play", _set_sim_speed.bind(1))
	mk_tbtn.call("2", "ff2", _set_sim_speed.bind(2))
	mk_tbtn.call("3", "ff3", _set_sim_speed.bind(3))
	_sync_time_btns()

	flash = ColorRect.new()
	flash.color = Color(1, 1, 1, 0)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(flash)
	flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# แท็บหมวดสิ่งก่อสร้าง (ซ้าย)
	var cb := VBoxContainer.new()
	cb.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	cb.add_theme_constant_override("separation", 2)
	lbox.add_child(cb)
	var cgroup := ButtonGroup.new()
	for ci in CATEGORIES.size():
		var tb := _big_button(Lang.cat_name(CATEGORIES[ci][0]), Vector2(150, 40), 20)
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
	var pan_b := _tool_button(Defs.PAN, Lang.t("Pan", "เลื่อนดู"), "", "pan", group)
	pan_b.button_pressed = true
	bar.add_child(pan_b)
	var sc := ScrollContainer.new()
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tool_sc = sc
	bar.add_child(sc)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	sc.add_child(hb)
	for ci in CATEGORIES.size():
		cat_btns[ci] = []
		for t in CATEGORIES[ci][1]:
			var nm := Lang.t("Plant Tree", "ปลูกต้นไม้") if t == Defs.PLANT else Lang.bldg_name(int(t), str(Defs.INFO[t]["name"]))
			var pr := ("$%d" % Defs.PLANT_COST) if t == Defs.PLANT else ""
			var b := _tool_button(t, nm, pr, "", group)
			hb.add_child(b)
			cat_btns[ci].append(b)
	bar.add_child(_tool_button(Defs.UPGRADE, Lang.t("Upgrade", "อัปเกรด"), "", "upgrade", group))
	bar.add_child(_tool_button(Defs.BULLDOZE, Lang.t("Bulldoze", "รื้อ"), "", "bulldoze", group))
	_set_category(0)


# ================================================================ หน้าต่างการทูต การค้าระหว่างประเทศ & ป้องกันประเทศ
var diplo_root: Control
var diplo_sum: Label
var diplo_list: VBoxContainer


func _drain_diplo() -> void:
	if city == null:
		return
	if not city.diplo_fx.is_empty():
		var fxs: Array = city.diplo_fx.duplicate()
		city.diplo_fx.clear()
		for fx_item in fxs:
			var k := str(fx_item.get("kind", ""))
			var par: Node3D = layer_roots[1]
			var ti := int(fx_item.get("i", -1))
			var tgt := _cell_center(ti) if ti >= 0 else Vector3(24.0, 0.0, 24.0)
			if k == "intercept":
				_play("radar")
				_play("intercept")
				_flash(Color(0.3, 0.9, 1.0, 0.35), 0.65)
				_boom(par, tgt + Vector3(0, 6.0, 0), Color(0.5, 0.95, 1.0, 0.9), 2.8)
			elif k == "hit":
				_play("alarm")
				_play("quake", 0.9)
				shake_t = 1.4
				_flash(Color(1.0, 0.35, 0.15, 0.45), 0.85)
				_boom(par, tgt + Vector3(0, 0.8, 0), Color(1.0, 0.45, 0.15, 0.9), 3.0)
			elif k == "launch":
				_play("missile")
				_flash(Color(1.0, 0.8, 0.3, 0.3), 0.5)
				var base_p := Vector3(focus.x - _layer_off(1), 0.6, focus.z)
				var m := _fx_mesh(LP.meteor(), mat_glow, par, base_p, false)
				_fx_add(m, "move", 1.8, base_p, base_p + Vector3(12.0, 22.0, -10.0), {})
	if not city.diplo_events.is_empty():
		var evs: Array = city.diplo_events.duplicate()
		city.diplo_events.clear()
		var last_msg := str(evs[evs.size() - 1].get("msg", ""))
		if last_msg != "":
			_toast(last_msg)
	if diplo_root != null and diplo_root.visible:
		_refresh_diplo()


func _build_diplo() -> void:
	var mv := _make_modal(920.0, 760.0)
	diplo_root = mv[0]
	var v: VBoxContainer = mv[1]
	var title := Label.new()
	title.text = Lang.t("Trade · Diplomacy · Defense", "การค้าระหว่างประเทศ · การทูต · ป้องกันประเทศ")
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", Color("#ffd98a"))
	v.add_child(title)
	diplo_sum = Label.new()
	diplo_sum.add_theme_font_size_override("font_size", 20)
	diplo_sum.add_theme_color_override("font_color", Color("#cfe6f7"))
	diplo_sum.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(diplo_sum)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(880, 480)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	diplo_list = VBoxContainer.new()
	diplo_list.custom_minimum_size = Vector2(860, 0)
	diplo_list.add_theme_constant_override("separation", 10)
	sc.add_child(diplo_list)
	var btns := HBoxContainer.new()
	btns.add_theme_constant_override("separation", 10)
	v.add_child(btns)
	var b_test := _big_button(Lang.t("Simulate Attack (Kronos)", "จำลองการโจมตี (โครนอส)"), Vector2(430, 56), 22)
	b_test.pressed.connect(func():
		var e := city.diplo_force_raid("kronos")
		if e != "":
			_toast(e)
		_drain_diplo()
		_drop_destroyed()
		city.tick(false)
		_refresh()
		_refresh_diplo())
	var b_close := _big_button(Lang.t("Close", "ปิด"), Vector2(430, 56), 24)
	b_close.pressed.connect(_hide_modal.bind(diplo_root))
	btns.add_child(b_test)
	btns.add_child(b_close)


func _open_diplo() -> void:
	_play("click")
	_refresh_diplo()
	_show_modal(diplo_root)


func _refresh_diplo() -> void:
	if diplo_root == null or city == null:
		return
	if city.nations.is_empty():
		city._init_nations()
	var s := city.stats
	diplo_sum.text = Lang.t("Trade Income/tick: +$%d  ·  Embassies: %d  ·  Radars: %d  ·  SAM: %d (Intercept %d%%)  ·  Missiles: %d/%d\nDefensive Policy: No preemptive strikes — Retaliate only after being attacked or at war.", "รายได้การค้า/รอบ: +$%d  ·  สถานทูต: %d  ·  เรดาห์: %d  ·  SAM: %d (สกัดกั้น %d%%)  ·  จรวดตอบโต้: %d/%d\nหลักการป้องกัน: ห้ามเปิดฉากโจมตีก่อน — ปุ่ม 'ยิงตอบโต้' ใช้ได้เฉพาะเมื่อถูกโจมตีหรืออยู่ในภาวะสงคราม") % [
		int(s.get("trade_rev", 0)),
		int(s.get("embassy_n", 0)),
		int(s.get("radar_n", 0)),
		int(s.get("sam_n", 0)),
		int(s.get("intercept_pct", 0)),
		int(s.get("missiles", 0)),
		int(s.get("missile_max", 0)),
	]
	for ch in diplo_list.get_children():
		ch.queue_free()
	for n in city.nations:
		var nid := str(n["id"])
		var card := PanelContainer.new()
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 6)
		card.add_child(vb)
		var st_txt := city.nation_status_text(n)
		var tr_txt := " · ค้าขายอยู่" if bool(n["trade"]) else ""
		var tr_left := (" · สงบศึกเหลือ %d รอบ" % int(n["truce"])) if int(n["truce"]) > 0 else ""
		var info := Label.new()
		info.text = "%s  [%s%s%s]   ความสัมพันธ์: %+d   กำลังรบ: %d   สินค้า: %s" % [
			str(n["name"]), st_txt, tr_txt, tr_left, int(n["rel"]), int(n["strength"]), str(n["good"])
		]
		info.add_theme_font_size_override("font_size", 21)
		info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if bool(n["war"]) or int(n["rel"]) <= -50:
			info.add_theme_color_override("font_color", Color("#ff9b85"))
		elif int(n["rel"]) >= 20:
			info.add_theme_color_override("font_color", Color("#a8f0b2"))
		vb.add_child(info)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		vb.add_child(row)
		var bg := _big_button(Lang.t("Gift (-$600)", "ของขวัญ (-$600)"), Vector2(205, 48), 18)
		bg.pressed.connect(func():
			var e := city.diplo_gift(nid)
			if e != "": _play("error"); _toast(e)
			else: _play("coin"); _drain_diplo()
			city.tick(false); _refresh(); _refresh_diplo())
		var bt := _big_button(Lang.t("Stop Trade", "หยุดค้า") if bool(n["trade"]) else Lang.t("Open Trade", "เปิดการค้า"), Vector2(185, 48), 18)
		bt.pressed.connect(func():
			var e := city.diplo_trade(nid)
			if e != "": _play("error"); _toast(e)
			else: _play("quest"); _drain_diplo()
			city.tick(false); _refresh(); _refresh_diplo())
		var bp := _big_button(Lang.t("Truce (-$1500)", "สงบศึก (-$1500)"), Vector2(205, 48), 18)
		bp.disabled = not bool(n["war"]) and int(n["rel"]) > -20
		bp.pressed.connect(func():
			var e := city.diplo_truce(nid)
			if e != "": _play("error"); _toast(e)
			else: _play("unlock"); _drain_diplo()
			city.tick(false); _refresh(); _refresh_diplo())
		var can_retal := bool(n["attacked_us"]) or bool(n["war"])
		var br := _big_button(Lang.t("Retaliate", "ยิงตอบโต้") if can_retal else Lang.t("Defense Only", "ห้ามเปิดก่อน"), Vector2(205, 48), 18)
		br.disabled = (not can_retal) or (city.missile_stock <= 0)
		br.pressed.connect(func():
			var e := city.diplo_retaliate(nid)
			if e != "": _play("error"); _toast(e)
			else: _drain_diplo()
			city.tick(false); _refresh(); _refresh_diplo())
		row.add_child(bg)
		row.add_child(bt)
		row.add_child(bp)
		row.add_child(br)
		diplo_list.add_child(card)


func _toggle_sim_pause() -> void:
	sim_paused = not sim_paused


func _set_sim_speed(spd: int) -> void:
	sim_paused = false
	sim_speed = spd


func _sync_time_btns() -> void:
	for k in time_btns:
		var pair: Array = time_btns[k]
		var b: Button = pair[0]
		var ic: Control = pair[1]
		var active: bool = (str(k) == "pause" and sim_paused) or (not sim_paused and str(k) == str(sim_speed))
		ic.set("col", Color("#ffd98a") if active else Color("#cbd5e1"))
		ic.queue_redraw()
		b.modulate = Color(1.0, 0.96, 0.85, 1.0) if active else Color(0.85, 0.88, 0.95, 0.82)


func _apply_lang() -> void:
	if menu_sub_lbl != null:
		menu_sub_lbl.text = Lang.t("Six-Layer City Builder", "นครหกชั้น")
	if menu_tag_lbl != null:
		menu_tag_lbl.text = Lang.t("Moon / Atmosphere / Ground / Water / Underground / Underwater", "ดวงจันทร์ / บรรยากาศ / พื้นดิน / พื้นน้ำ / ใต้ดิน / ใต้น้ำ  บนโลกใบเดียว")
	if menu_buttons.has("back"):
		(menu_buttons["back"] as Button).text = Lang.t("Resume Game", "กลับเข้าเกม")
	if menu_buttons.has("make_test"):
		(menu_buttons["make_test"] as Button).text = Lang.t("Create Test Save (Diplo/Missile → Slot 5)", "สร้างเซฟทดสอบ (การทูต/จรวด → ช่อง 5)")
	if menu_info != null:
		menu_info.text = Lang.t("Normal: Start $5000, disasters & insurance  ·  Sandbox: Unlimited money, no disasters", "ปกติ: เงินเริ่ม $5000 มีภัยพิบัติและประกัน  ·  Sandbox: เงินไม่จำกัด ไม่มีภัยพิบัติ")
	if lang_btn_menu != null:
		lang_btn_menu.text = Lang.toggle_label()
	if lang_btn_page != null:
		lang_btn_page.text = Lang.toggle_label()
	if menu_page_title != null:
		menu_page_title.text = Lang.t("Menu", "เมนู")
	for ci in mini(cat_tabs.size(), CATEGORIES.size()):
		(cat_tabs[ci] as Button).text = Lang.cat_name(CATEGORIES[ci][0])
	for k in layer_btns:
		(layer_btns[k] as Button).text = Lang.layer_name(int(k))
	if sub_btn != null:
		sub_btn.text = Lang.t("Sub-View", "ใต้ผิว")
	if tool_btns.has(Defs.PAN):
		_set_tool_text(tool_btns[Defs.PAN], Lang.t("Pan", "เลื่อนดู"), "")
	if tool_btns.has(Defs.UPGRADE):
		_set_tool_text(tool_btns[Defs.UPGRADE], Lang.t("Upgrade", "อัปเกรด"), "")
	if tool_btns.has(Defs.BULLDOZE):
		_set_tool_text(tool_btns[Defs.BULLDOZE], Lang.t("Bulldoze", "รื้อ"), "")
	if tool_btns.has(Defs.PLANT):
		_set_tool_text(tool_btns[Defs.PLANT], Lang.t("Plant Tree", "ปลูกต้นไม้"), "$%d" % Defs.PLANT_COST)
	_menu_refresh()
	_update_locks()
	_update_tracker()
	_refresh_text()
	if diplo_root != null and diplo_root.visible:
		_refresh_diplo()
