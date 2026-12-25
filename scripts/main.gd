extends Node3D
# ฉากหลัก: กล้อง, อินพุตสัมผัส, UI, และแสดงผลอาคารจากข้อมูลใน city.gd

const Defs = preload("res://scripts/defs.gd")
const City = preload("res://scripts/city.gd")
const LP = preload("res://scripts/lowpoly.gd")
const Sfx = preload("res://scripts/sfx.gd")
const Lang = preload("res://scripts/lang.gd")
const Regions = preload("res://scripts/regions.gd")
const UIH = preload("res://scripts/ui_helpers.gd")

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
const TERRAIN_CHUNK := 16
var terrain_mi := [null, null, null, null, null, null]
var terrain_chunks: Array = [{}, {}, {}, {}, {}, {}]
var space_deco: Node3D            # ดาวเคราะห์โลกและดวงดาว (เห็นเฉพาะตอนดูชั้นอวกาศ)
var earth_mi: MeshInstance3D
var fish_list: Array = []
var fish_mmi: MultiMeshInstance3D
var cloud_list: Array = []
var cloud_mmi: MultiMeshInstance3D
var penguin_list: Array = []
var penguin_mmi: MultiMeshInstance3D
var bear_list: Array = []
var bear_mmi: MultiMeshInstance3D
var zombie_list: Array = []
var zombie_mmi: MultiMeshInstance3D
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
var det_ui := {}
const GFX_CFG := "user://graphics.cfg"
var gfx_quality := 2   # 0 = Low, 1 = Medium, 2 = High
var gfx_btn: Button
var toast_panel: PanelContainer
var toast_label: Label
var mat_vc: BendMat
var warn_inner_mmi: MultiMeshInstance3D
var warn_outer_mmi: MultiMeshInstance3D
var pipe_mmi: MultiMeshInstance3D
var sewer_mmi: MultiMeshInstance3D
var road_mats: Array = []
const WARN_COLORS := [Color("#ff3b30"), Color("#ffd60a"), Color("#0a84ff"), Color("#8e5a2b"), Color("#38d9a9"), Color("#d96bff")]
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
var lang_btn_menu: Control
var lang_switch_btns: Array = []
var selected_region: String = "coastal"
var globe_pivot: Node3D
var globe_pins: Dictionary = {}
var globe_yaw: float = -deg_to_rad(100.0)
var globe_pitch: float = deg_to_rad(14.0)
var globe_target_yaw: float = -deg_to_rad(100.0)
var globe_target_pitch: float = deg_to_rad(14.0)
var globe_dragging: bool = false
var globe_last_pos: Vector2 = Vector2.ZERO
var region_btns: Dictionary = {}
var region_name_lbl: Label
var region_desc_lbl: Label
var region_meta_lbl: Label
var region_hint_lbl: Label
var lang_btn_page: Control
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
	cam.fov = 29.0
	cam.far = 700.0
	add_child(cam)
	BendMat.set_enabled(false)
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

	var w_inner := BoxMesh.new()
	w_inner.size = Vector3(0.115, 0.115, 0.115)
	var w_outer := BoxMesh.new()
	w_outer.size = Vector3(0.152, 0.152, 0.152)
	var wi_mm := MultiMesh.new()
	wi_mm.transform_format = MultiMesh.TRANSFORM_3D
	wi_mm.use_colors = true
	wi_mm.mesh = w_inner
	warn_inner_mmi = MultiMeshInstance3D.new()
	warn_inner_mmi.multimesh = wi_mm
	warn_inner_mmi.material_override = BendMat.make(true, true, false, false, Color.WHITE)
	warn_inner_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(warn_inner_mmi)
	var wo_mm := MultiMesh.new()
	wo_mm.transform_format = MultiMesh.TRANSFORM_3D
	wo_mm.mesh = w_outer
	var bmat := StandardMaterial3D.new()
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bmat.albedo_color = Color("#121722")
	bmat.cull_mode = BaseMaterial3D.CULL_FRONT
	warn_outer_mmi = MultiMeshInstance3D.new()
	warn_outer_mmi.multimesh = wo_mm
	warn_outer_mmi.material_override = bmat
	warn_outer_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(warn_outer_mmi)

	road_mats.clear()
	for rb in 9:
		var rm: BendMat = mat_vc.duplicate()
		rm.albedo_color = Color.WHITE.lerp(Color(1.0, 0.35, 0.3), float(rb) / 8.0)
		road_mats.append(rm)

	var p_mm := MultiMesh.new()
	p_mm.transform_format = MultiMesh.TRANSFORM_3D
	p_mm.mesh = LP.build(Defs.PIPE, 0)
	pipe_mmi = MultiMeshInstance3D.new()
	pipe_mmi.multimesh = p_mm
	pipe_mmi.material_override = mat_vc
	pipe_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pipe_mmi)
	var s_mm := MultiMesh.new()
	s_mm.transform_format = MultiMesh.TRANSFORM_3D
	s_mm.mesh = LP.build(Defs.SEWER, 0)
	sewer_mmi = MultiMeshInstance3D.new()
	sewer_mmi.multimesh = s_mm
	sewer_mmi.material_override = mat_vc
	sewer_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sewer_mmi)

	glass_mat = BendMat.make(true, false, true, true, Color.WHITE)
	window_on = BendMat.make(false, false, false, false, Color(0.75, 0.85, 0.95))
	window_on.emission = Color(1.0, 0.85, 0.5)
	window_on.emission_energy_multiplier = 0.0
	window_off = BendMat.make(false, false, false, false, Color(0.28, 0.32, 0.42))

	Lang.load_cfg()
	_load_gfx_cfg()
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
	call_deferred("_apply_safe_area")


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
	sfx["horn"] = _mk_player(Sfx.car_horn(), -10.0)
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
	env.background_color = Color("#0f1730").lerp(Color("#cde2ea"), day_k).lerp(Color("#f29a62"), dusk)
	env.ambient_light_color = Color("#4a5a9a").lerp(Color("#e8dfc8"), day_k)
	env.ambient_light_energy = lerpf(0.52, 0.78, day_k)
	sun.light_color = Color("#9fb4ff").lerp(Color("#ffeed0").lerp(Color("#ffb070"), dusk), day_k)
	sun.light_energy = lerpf(0.28, 1.18, day_k)
	var elev := lerpf(46.0, 12.0 + maxf(h, 0.0) * 44.0, smoothstep(0.0, 0.2, maxf(h, 0.0)))
	sun.rotation_degrees = Vector3(-elev, -38.0, 0.0)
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


var _saving_bg := false
var _last_save_task := -1

func _save_game(quiet: bool = false) -> void:
	if in_menu or current_slot < 1:
		return   # เมืองฉากหลังของเมนูต้องไม่ทับเซฟ
	if _last_save_task >= 0 and WorkerThreadPool.is_task_completed(_last_save_task):
		WorkerThreadPool.wait_for_task_completion(_last_save_task)
		_last_save_task = -1
		_saving_bg = false
	var d := city.to_dict()
	d["day_t"] = day_t
	d["disasters_on"] = disasters_on
	d["weird_on"] = weird_on
	d["pop_now"] = int(city.stats.get("pop", 0))
	var slot := current_slot
	if quiet:
		if _saving_bg:
			return
		_saving_bg = true
		var payload := d.duplicate(true)
		_last_save_task = WorkerThreadPool.add_task(func() -> void:
			_write_slot(slot, payload)
			call_deferred("_on_bg_save_done"))
		return
	if _last_save_task >= 0:
		WorkerThreadPool.wait_for_task_completion(_last_save_task)
		_last_save_task = -1
		_saving_bg = false
	if not _write_slot(slot, d):
		_toast(Lang.t("Save failed", "เซฟไม่สำเร็จ"))
		return
	_toast(Lang.t("Saved to Slot %d", "บันทึกลงช่อง %d แล้ว") % slot)


func _on_bg_save_done() -> void:
	if _last_save_task >= 0 and WorkerThreadPool.is_task_completed(_last_save_task):
		WorkerThreadPool.wait_for_task_completion(_last_save_task)
		_last_save_task = -1
	_saving_bg = false


func _load_game(n: int) -> bool:
	var data = _read_slot_dict(n)
	if data == null or not city.from_dict(data):
		return false
	current_slot = n
	if not Regions.has_sea(city.region) and (layer == 2 or layer == 3):
		layer = 1
		_apply_layer_view()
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
	city.region = selected_region
	city.sandbox = sb
	city.generate(randi())
	if sb:
		city.money = Defs.SANDBOX_MONEY
	else:
		city.money = float(Regions.get_cfg(selected_region).get("start_money", 5000.0))
	if city.region == "apocalypse":
		_setup_apocalypse_world(sb)
		layer = 4
		_apply_layer_view()
	elif not Regions.has_sea(city.region) and (layer == 2 or layer == 3):
		layer = 1
		_apply_layer_view()
	disasters_on = not sb
	_sync_disaster_btn()
	weird_on = true
	weird_t = 90.0
	_sync_weird_btn()
	sim_paused = false
	sim_speed = 1
	_sync_time_btns()
	quest_open = false
	for mr in [quest_root, detail_root, budget_root, diplo_root, menu_page, bstat_root]:
		if mr != null and is_instance_valid(mr):
			(mr as Control).visible = false
	city.tick()
	_rebuild_world()
	if city.region == "apocalypse":
		_spawn_placed()
		focus = Vector3(City.N * 0.5, Defs.LAYER_Y[4], City.N * 0.5)
		_update_cam()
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


# ---------------------------------------------------------------- ยานอวกาศหลายรูปแบบ (บินระหว่างท่า/ฐาน ข้ามชั้นได้)
var shuttles := []
var _sh_ports := []
var _sh_mil := []
var _sh_defs := []
var _sh_helis := []
var _sh_airfields := []
const PRIV_COLS := [Color("#38bdf8"), Color("#a78bfa"), Color("#f472b6"), Color("#34d399")]


func _craft_mesh(kind: String, variant: int = 0) -> ArrayMesh:
	var key := "craft_%s_%d" % [kind, variant]
	if not mesh_cache.has(key):
		match kind:
			"passenger": mesh_cache[key] = LP.shuttle()
			"private": mesh_cache[key] = LP.space_private(PRIV_COLS[variant % PRIV_COLS.size()])
			"cargo": mesh_cache[key] = LP.space_cargo()
			"heavy_cargo": mesh_cache[key] = LP.space_heavy_cargo()
			"military": mesh_cache[key] = LP.space_military()
			"fighter": mesh_cache[key] = LP.space_fighter()
			"f22": mesh_cache[key] = LP.jet_f22()
			"f16": mesh_cache[key] = LP.jet_f16()
			"helicopter": mesh_cache[key] = LP.helicopter()
			"airplane": mesh_cache[key] = LP.airplane()
			_: mesh_cache[key] = LP.shuttle()
	return mesh_cache[key]


func _active_of(types: Array) -> Array:
	var res := []
	for i in nodes:
		if types.has(city.type[i]) and city.active[i]:
			res.append(i)
	return res


func _sync_shuttles() -> void:
	var ports := _active_ports()
	var mil := _active_of([Defs.MILITARY_CAMP, Defs.COMMAND_HQ, Defs.MISSILE_BASE, Defs.SAM])
	var defs := _active_of([Defs.COMMAND_HQ, Defs.MILITARY_CAMP, Defs.RADAR, Defs.SAM, Defs.MISSILE_BASE])
	var ind_hubs := _active_of([Defs.LAUNCHPAD, Defs.ASTEROIDMINE, Defs.EXPORT])
	var helis := _active_of([Defs.HELIPAD])
	var airfields := _active_of([Defs.AIRFIELD, Defs.AIRPORT])
	_sh_ports = ports
	_sh_mil = mil
	_sh_defs = defs
	_sh_helis = helis
	_sh_airfields = airfields
	var plan: Array[String] = []
	if ports.size() >= 2:
		for _i in mini(3, ports.size()):
			plan.append("passenger")
		for _i in mini(3, 1 + int(ports.size() / 2)):
			plan.append("private")
		for _i in mini(2, ports.size()):
			plan.append("cargo")
		if ports.size() >= 3 or ind_hubs.size() > 0:
			for _i in (2 if ports.size() >= 4 else 1):
				plan.append("heavy_cargo")
	if mil.size() > 0 and (mil.size() + ports.size()) >= 2:
		for _i in mini(2, mil.size()):
			plan.append("military")
	if defs.size() > 0:
		var jet_cycle := ["f22", "f16", "fighter"]
		for j in mini(4, defs.size() + 1):
			plan.append(jet_cycle[j % jet_cycle.size()])
	if helis.size() > 0:
		for _i in mini(3, helis.size() + 1):
			plan.append("helicopter")
	if airfields.size() > 0:
		for _i in mini(3, airfields.size() + 1):
			plan.append("airplane")
	var have_kinds := []
	for s in shuttles:
		have_kinds.append(s["kind"])
	if have_kinds != plan:
		for old in shuttles:
			(old["n"] as Node).queue_free()
		shuttles.clear()
		var scale_map := {"passenger": 1.5, "private": 1.05, "cargo": 1.45, "heavy_cargo": 2.05, "military": 1.65, "fighter": 1.25, "f22": 1.4, "f16": 1.3, "helicopter": 1.35, "airplane": 1.7}
		for idx in plan.size():
			var kind: String = plan[idx]
			var mi := _mi()
			mi.mesh = _craft_mesh(kind, idx)
			mi.material_override = mat_vc
			mi.scale = Vector3.ONE * float(scale_map.get(kind, 1.4))
			add_child(mi)
			var is_patrol := (kind == "fighter" or kind == "f22" or kind == "f16")
			var anchors: Array = defs if is_patrol else (helis if kind == "helicopter" else (airfields if kind == "airplane" else (mil if kind == "military" and mil.size() >= 2 else ports)))
			var a: int = anchors[randi() % anchors.size()]
			shuttles.append({
				"n": mi, "kind": kind, "a": a, "b": a,
				"t": randf() if (is_patrol or kind == "helicopter" or kind == "airplane") else 1.0,
				"dur": 6.0, "weave": (1.0 if (idx % 2) == 0 else -1.0) * randf_range(1.4, 2.8),
				"phase": randf() * TAU, "radius": randf_range(6.0, 9.5), "alt": randf_range(2.8, 4.5)
			})


func _active_ports() -> Array:
	return _active_of([Defs.SHUTTLEPORT])


func _craft_pos(s: Dictionary, t_val: float, pa: Vector3, pb: Vector3) -> Vector3:
	var kind: String = s["kind"]
	if kind == "fighter" or kind == "f22" or kind == "f16":
		var ang: float = t_val * TAU + float(s["phase"])
		var r: float = float(s["radius"]) * (1.25 if kind == "f22" else (1.1 if kind == "f16" else 1.0))
		var alt: float = float(s["alt"]) + (0.9 if kind == "f22" else (0.4 if kind == "f16" else 0.0))
		return pa + Vector3(sin(ang) * r, alt + sin(ang * 2.0) * 0.65, sin(ang * 2.0) * (r * 0.52))
	if kind == "airplane" and pa.distance_to(pb) < 0.5:
		var ang2: float = t_val * TAU + float(s["phase"])
		var r2: float = float(s["radius"]) * 1.85
		return pa + Vector3(cos(ang2) * r2, 3.6 + sin(ang2) * 0.9, sin(ang2) * (r2 * 0.7))
	var dist := pa.distance_to(pb)
	if kind == "military" or kind == "helicopter":
		var cruise_h := clampf(dist * 0.06, 1.6, 3.2) if kind == "military" else clampf(dist * 0.08, 1.8, 3.6)
		if t_val < 0.14:
			var u := t_val / 0.14
			return pa + Vector3(0, cruise_h * (u * u * (3.0 - 2.0 * u)), 0)
		elif t_val > 0.86:
			var u := (1.0 - t_val) / 0.14
			return pb + Vector3(0, cruise_h * (u * u * (3.0 - 2.0 * u)), 0)
		var u := (t_val - 0.14) / 0.72
		var e := u * u * (3.0 - 2.0 * u)
		return pa.lerp(pb, e) + Vector3(0, cruise_h, 0)
	if kind == "cargo" or kind == "heavy_cargo":
		var arc := clampf(dist * (0.16 if kind == "heavy_cargo" else 0.11), 2.0, 7.5)
		var hover_h := 1.25 if kind == "heavy_cargo" else 0.95
		if t_val < 0.10:
			var u := t_val / 0.10
			return pa + Vector3(0, hover_h * u, 0)
		elif t_val > 0.90:
			var u := (1.0 - t_val) / 0.10
			return pb + Vector3(0, hover_h * u, 0)
		var u := (t_val - 0.10) / 0.80
		var e := u * u * (3.0 - 2.0 * u)
		return pa.lerp(pb, e) + Vector3(0, hover_h + sin(PI * e) * arc, 0)
	var arc2 := clampf(dist * (0.10 if kind == "private" else 0.14), 1.5, 6.2)
	var e2 := t_val * t_val * (3.0 - 2.0 * t_val)
	var pos := pa.lerp(pb, e2) + Vector3(0, sin(PI * e2) * arc2, 0)
	if kind == "private":
		var dir := pb - pa
		dir.y = 0.0
		if dir.length() > 0.01:
			var perp := Vector3(-dir.z, 0, dir.x).normalized()
			pos += perp * sin(PI * 2.0 * e2) * float(s["weave"])
	return pos


func _update_shuttles(delta: float) -> void:
	if shuttles.is_empty() or delta <= 0.0:
		return
	var ports := _sh_ports
	var mil := _sh_mil
	var defs := _sh_defs
	var helis := _sh_helis
	var airfields := _sh_airfields
	for s in shuttles:
		var n: Node3D = s["n"]
		var kind: String = s["kind"]
		if kind == "fighter" or kind == "f22" or kind == "f16":
			if defs.is_empty():
				n.visible = false
				continue
			if not defs.has(s["a"]):
				s["a"] = defs[randi() % defs.size()]
			n.visible = true
			var loop_dur := 6.2 if kind == "f22" else (6.8 if kind == "f16" else 7.5)
			s["t"] = fposmod(float(s["t"]) + delta / loop_dur, 1.0)
			var pa := _cell_center(s["a"])
			var t := float(s["t"])
			var pos := _craft_pos(s, t, pa, pa)
			var pos2 := _craft_pos(s, fposmod(t + 0.015, 1.0), pa, pa)
			n.position = pos
			var fwd := pos2 - pos
			if fwd.length() > 0.001:
				n.look_at(pos + fwd, Vector3.UP)
				n.rotate_object_local(Vector3.UP, PI)
				n.rotate_object_local(Vector3.FORWARD, cos(t * TAU * 2.0) * 0.55)
			continue
		var pool: Array = []
		if kind == "military":
			pool = mil + ports
		elif kind == "helicopter":
			pool = helis + _active_of([Defs.HOTEL, Defs.FIRESTATION])
		elif kind == "airplane":
			pool = airfields
		else:
			pool = ports
		if kind == "airplane" and pool.size() == 1:
			n.visible = true
			s["a"] = pool[0]
			s["b"] = pool[0]
			s["t"] = fposmod(float(s["t"]) + delta / 11.0, 1.0)
			var pa_a := _cell_center(s["a"]) + Vector3(0, 0.45, 0)
			var t_a := float(s["t"])
			var pos_a := _craft_pos(s, t_a, pa_a, pa_a)
			var pos2_a := _craft_pos(s, fposmod(t_a + 0.012, 1.0), pa_a, pa_a)
			n.position = pos_a
			var fwd_a := pos2_a - pos_a
			if fwd_a.length() > 0.001:
				n.look_at(pos_a + fwd_a, Vector3.UP)
				n.rotate_object_local(Vector3.UP, PI)
				n.rotate_object_local(Vector3.FORWARD, 0.28)
			continue
		if s["t"] >= 1.0 or not pool.has(s["a"]) or not pool.has(s["b"]):
			if pool.size() < 2:
				n.visible = false
				continue
			n.visible = true
			var a: int = s["b"] if pool.has(s["b"]) else pool[randi() % pool.size()]
			var b: int = pool[randi() % pool.size()]
			var tries := 0
			while b == a and tries < 8:
				b = pool[randi() % pool.size()]
				tries += 1
			s["a"] = a
			s["b"] = b
			s["t"] = 0.0
			var base_dur := 4.0 + (_cell_center(a) - _cell_center(b)).length() / 7.0
			var spd := 0.72 if kind == "private" else (1.75 if kind == "heavy_cargo" else (1.25 if kind == "cargo" else (0.85 if kind == "military" else 1.0)))
			s["dur"] = base_dur * spd
		s["t"] += delta / float(s["dur"])
		var t := clampf(s["t"], 0.0, 1.0)
		var pa := _cell_center(s["a"]) + Vector3(0, 0.45, 0)
		var pb := _cell_center(s["b"]) + Vector3(0, 0.45, 0)
		var pos := _craft_pos(s, t, pa, pb)
		var pos2 := _craft_pos(s, clampf(t + 0.02, 0.0, 1.0), pa, pb)
		n.position = pos
		var fwd := pos2 - pos
		if fwd.length() > 0.001:
			n.look_at(pos + fwd, Vector3.UP)
			n.rotate_object_local(Vector3.UP, PI)   # หัวยานชี้ไปทิศ +z ของโมเดล
			if kind == "private":
				n.rotate_object_local(Vector3.FORWARD, cos(PI * 2.0 * t) * 0.42 * signf(float(s["weave"])))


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
		if not mesh_cache.has("ship_port"):
			mesh_cache["ship_port"] = LP.ship()
			mesh_cache["ship_ferry"] = LP.river_ferry()
			mesh_cache["ship_longtail"] = LP.longtail_boat()
			mesh_cache["ship_boat"] = LP.boat()
		var smesh: ArrayMesh = mesh_cache["ship_port"] if t == Defs.PORT else mesh_cache["ship_boat"]
		if t == Defs.PORT and (ships.size() % 2) == 1:
			smesh = mesh_cache["ship_ferry"]
		elif t == Defs.FISHERY and (ships.size() % 2) == 1:
			smesh = mesh_cache["ship_longtail"]
		m.mesh = smesh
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


# เว้นขอบตามกล้องหน้า/รอยบาก และ status bar ของมือถือ (Android / iOS)
func _apply_safe_area() -> void:
	if ui_root == null:
		return
	var l := 0.0
	var t := 0.0
	var r := 0.0
	var b := 0.0
	if OS.get_name() == "Android" or OS.get_name() == "iOS":
		var win := DisplayServer.window_get_size()
		var safe := DisplayServer.get_display_safe_area()
		var vs := get_viewport().get_visible_rect().size
		if win.x > 0 and win.y > 0 and safe.size.x > 0 and safe.size.y > 0:
			var sx := vs.x / float(win.x)
			var sy := vs.y / float(win.y)
			l = maxf(0.0, safe.position.x) * sx
			t = maxf(0.0, safe.position.y) * sy
			r = maxf(0.0, win.x - safe.end.x) * sx
			b = maxf(0.0, win.y - safe.end.y) * sy
		# กันกรณีมือถือรายงาน safe_area.y = 0 หรือเล็กกว่า status bar จริง (เช่น edge-to-edge)
		t = maxf(t, 44.0)
	ui_root.offset_left = l
	ui_root.offset_top = t
	ui_root.offset_right = -r
	ui_root.offset_bottom = -b
	_relayout_ui()


var status_grid: GridContainer
var hud_lbox: VBoxContainer
var hud_rbox: VBoxContainer
var time_wrap_ref: PanelContainer
var modal_pcs: Array = []


# ปรับตำแหน่ง HUD และขนาดหน้าต่างอัตโนมัติเมื่อหมุนจอ/กางจอ (ไม่ซ้อนทับกันทั้งแนวนอนและแนวตั้ง)
func _relayout_ui() -> void:
	var vs := get_viewport().get_visible_rect().size
	if vs.x <= 0.0 or vs.y <= 0.0:
		return
	var ui_w := vs.x
	var ui_h := vs.y
	if ui_root != null:
		ui_w = maxf(300.0, vs.x - ui_root.offset_left + ui_root.offset_right)
		ui_h = maxf(300.0, vs.y - ui_root.offset_top + ui_root.offset_bottom)
	var narrow := ui_h > ui_w or ui_w < 1080.0

	if status_grid != null:
		status_grid.columns = 4 if narrow else 6

	if hud_rbox != null and hud_lbox != null and ui_root != null:
		if narrow:
			if hud_rbox.get_parent() != hud_lbox:
				hud_rbox.get_parent().remove_child(hud_rbox)
				hud_lbox.add_child(hud_rbox)
				hud_lbox.move_child(hud_rbox, hud_lbox.get_child_count() - 1)
			hud_rbox.anchor_left = 0.0
			hud_rbox.anchor_top = 0.0
			hud_rbox.anchor_right = 0.0
			hud_rbox.anchor_bottom = 0.0
			hud_rbox.offset_left = 0.0
			hud_rbox.offset_top = 0.0
			hud_rbox.offset_right = 0.0
			hud_rbox.offset_bottom = 0.0
			hud_rbox.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			hud_rbox.custom_minimum_size = Vector2(clampf(ui_w - 178.0, 280.0, 440.0), 0)
			hud_lbox.queue_sort()
			hud_rbox.queue_sort()
		else:
			if hud_rbox.get_parent() != ui_root:
				hud_rbox.get_parent().remove_child(hud_rbox)
				ui_root.add_child(hud_rbox)
			hud_rbox.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
			hud_rbox.custom_minimum_size = Vector2(308.0, 0)
			hud_rbox.offset_left = -466.0
			hud_rbox.offset_right = -158.0
			hud_rbox.offset_top = 66.0

	# ขยายขนาดฟอนต์ HUD ในโหมดแนวตั้ง / จอพับ ให้อ่านง่ายขึ้น
	var fs_chip := 23 if narrow else 19
	var ic_chip := 30.0 if narrow else 26.0
	for k in chip_labels:
		var cl := chip_labels[k] as Label
		if is_instance_valid(cl):
			cl.add_theme_font_size_override("font_size", fs_chip)
			var pr := cl.get_parent()
			if pr != null and pr.get_child_count() > 0 and pr.get_child(0) is Control:
				(pr.get_child(0) as Control).custom_minimum_size = Vector2(ic_chip, ic_chip)
	if tracker_label != null:
		tracker_label.add_theme_font_size_override("font_size", 21 if narrow else 17)
	if tracker_hint != null:
		tracker_hint.add_theme_font_size_override("font_size", 18 if narrow else 15)
	if tracker_hint_btn != null:
		tracker_hint_btn.add_theme_font_size_override("font_size", 16 if narrow else 13)
	if toast_label != null:
		toast_label.add_theme_font_size_override("font_size", 24 if narrow else 22)
	if sel_label != null:
		sel_label.add_theme_font_size_override("font_size", 26 if narrow else 24)
	if layer_toggle_btn != null:
		layer_toggle_btn.add_theme_font_size_override("font_size", 22 if narrow else 19)
	if sub_btn != null:
		sub_btn.add_theme_font_size_override("font_size", 22 if narrow else 19)
	for lk in layer_btns:
		var lb := layer_btns[lk] as Button
		if is_instance_valid(lb):
			lb.add_theme_font_size_override("font_size", 22 if narrow else 19)
	for tb in cat_tabs:
		if is_instance_valid(tb):
			(tb as Button).add_theme_font_size_override("font_size", 20 if narrow else 17)
	if bulldoze_drawer_btn != null:
		bulldoze_drawer_btn.add_theme_font_size_override("font_size", 20 if narrow else 17)
	var tool_bw := 150.0 if narrow else 142.0
	var tool_bh := 154.0 if narrow else 138.0
	if cat_toggle_btn != null:
		cat_toggle_btn.custom_minimum_size = Vector2(tool_bw, tool_bh)
		if cat_toggle_btn.has_meta("nl"):
			(cat_toggle_btn.get_meta("nl") as Label).add_theme_font_size_override("font_size", 21 if narrow else 18)
	var bar_bottom := -16.0
	if tool_bar != null:
		tool_bar.offset_bottom = bar_bottom
		tool_bar.offset_top = bar_bottom - tool_bh
	if cat_drawer != null:
		cat_drawer.offset_bottom = bar_bottom - tool_bh - 12.0
	for t in tool_btns:
		var b := tool_btns[t] as Button
		if not is_instance_valid(b):
			continue
		b.custom_minimum_size = Vector2(tool_bw, tool_bh)
		if b.has_meta("nl"):
			var nl := b.get_meta("nl") as Label
			nl.add_theme_font_size_override("font_size", 20 if narrow else 18)
			nl.custom_minimum_size = Vector2(tool_bw - 10.0, 0)
		if b.has_meta("pl"):
			(b.get_meta("pl") as Label).add_theme_font_size_override("font_size", 21 if narrow else 19)

	if toast_panel != null:
		var tw := minf(520.0, ui_w * 0.5 - 12.0)
		toast_panel.offset_left = -tw
		toast_panel.offset_right = tw
	if sel_bar != null:
		var sw := minf(430.0, ui_w * 0.5 - 12.0)
		sel_bar.offset_left = -sw
		sel_bar.offset_right = sw

	modal_font_scale = 1.24 if narrow else 1.0
	_apply_modal_fonts()
	_layout_menu()

	for item in modal_pcs:
		var pc = item[0]
		if not is_instance_valid(pc):
			continue
		var mw := minf(float(item[1]), maxf(300.0, ui_w - 24.0))
		var mh := minf(float(item[2]), maxf(320.0, ui_h - 40.0))
		(pc as Control).offset_left = -mw * 0.5
		(pc as Control).offset_right = mw * 0.5
		(pc as Control).offset_top = -mh * 0.5
		(pc as Control).offset_bottom = mh * 0.5


var modal_font_scale := 1.0
var _last_modal_font_scale := -1.0


func _scale_fonts_in(n: Node, f: float) -> void:
	if n == null or not is_instance_valid(n):
		return
	if n is Control:
		var c := n as Control
		if c.has_theme_font_size_override("font_size"):
			var cur_fs: int = c.get_theme_font_size("font_size")
			var base_fs: int = int(c.get_meta("_orig_fs", cur_fs))
			if not c.has_meta("_orig_fs"):
				c.set_meta("_orig_fs", base_fs)
			var target_fs := base_fs if f <= 1.01 else maxi(17, int(round(float(base_fs) * f)))
			if cur_fs != target_fs:
				c.add_theme_font_size_override("font_size", target_fs)
	for ch in n.get_children():
		_scale_fonts_in(ch, f)


func _apply_modal_fonts() -> void:
	if absf(_last_modal_font_scale - modal_font_scale) < 0.001:
		return
	_last_modal_font_scale = modal_font_scale
	for r in [quest_root, detail_root, budget_root, diplo_root, menu_page, bstat_root]:
		if r != null and is_instance_valid(r) and (r as Control).visible:
			_scale_fonts_in(r, modal_font_scale)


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
		var no_sea_hide: bool = (not Regions.has_sea(city.region)) and (int(lk) == 2 or int(lk) == 3)
		lbtn.visible = not no_sea_hide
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


var tracker_hint_btn: Button
var tracker_hint_open := false
var cat_drawer: PanelContainer
var tool_bar: HBoxContainer
var cat_toggle_btn: Button
var bar_spacer: Control
var layer_drawer: PanelContainer
var layer_toggle_btn: Button


func _update_tracker() -> void:
	if tracker_label == null:
		return
	var nxt := city.quest_next(1)
	if nxt.is_empty():
		tracker_label.text = "เควสต์ครบทุกข้อแล้ว!"
		if tracker_hint != null:
			tracker_hint.visible = false
		if tracker_hint_btn != null:
			tracker_hint_btn.visible = false
	else:
		var qc := city.quest_counts()
		var q: Dictionary = nxt[0]
		var guide: bool = q.get("guide", false)
		tracker_label.text = "%s%s  %s\nสำเร็จ %d/%d ข้อ" % ["บทสอน: " if guide else "", q["name"], _quest_progress_text(q), qc.x, qc.y]
		tracker_hint.text = ("วิธีทำ: " + str(q["hint"])) if guide else ""
		tracker_hint.visible = guide and tracker_hint_open
		if tracker_hint_btn != null:
			tracker_hint_btn.visible = guide
			tracker_hint_btn.text = "ซ่อนวิธี ▴" if tracker_hint_open else "วิธีทำ ▾"


var quest_filter := -1
var quest_hide_done := false
var quest_filter_btns: Array = []
var quest_sub: Label
var quest_prog_bar: ProgressBar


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
	shade.color = Color(0.02, 0.04, 0.08, 0.72)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	quest_root.add_child(shade)
	var pc := PanelContainer.new()
	pc.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	pc.offset_left = -480.0
	pc.offset_right = 480.0
	pc.offset_top = -335.0
	pc.offset_bottom = 335.0
	pc.add_theme_stylebox_override("panel", UIH.hud_box(Color(0.08, 0.11, 0.16, 0.97), Color(0.32, 0.42, 0.56, 0.75), 1, 12, 18, 16))
	quest_root.add_child(pc)
	modal_pcs.append([pc, 960.0, 670.0])
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	pc.add_child(v)

	# Header bar matching City Details
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 14)
	v.add_child(header)
	var title_vb := VBoxContainer.new()
	title_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_vb.add_theme_constant_override("separation", 2)
	header.add_child(title_vb)
	quest_title = Label.new()
	quest_title.text = "เควสต์และเป้าหมาย"
	quest_title.add_theme_font_size_override("font_size", 28)
	quest_title.add_theme_color_override("font_color", Color("#ffd98a"))
	title_vb.add_child(quest_title)
	quest_sub = Label.new()
	quest_sub.text = "สำเร็จ 0 / 0 ข้อ"
	quest_sub.add_theme_font_size_override("font_size", 15)
	quest_sub.add_theme_color_override("font_color", Color("#9ab0c7"))
	title_vb.add_child(quest_sub)
	var hide := CheckButton.new()
	hide.text = "ซ่อนที่สำเร็จแล้ว"
	hide.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hide.add_theme_font_size_override("font_size", 17)
	hide.add_theme_color_override("font_color", Color("#d8e6f5"))
	hide.add_theme_color_override("font_hover_color", Color("#ffd98a"))
	hide.add_theme_color_override("font_pressed_color", Color("#6de39b"))
	hide.toggled.connect(_on_hide_done)
	header.add_child(hide)

	# Overall quest completion progress bar
	quest_prog_bar = UIH.make_bar(10.0)
	UIH.set_bar_color(quest_prog_bar, Color("#ffd98a"))
	v.add_child(quest_prog_bar)

	# Category filter tabs (5 columns -> balanced 2 rows)
	var grid := GridContainer.new()
	grid.columns = 5
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 6)
	v.add_child(grid)
	var fgroup := ButtonGroup.new()
	quest_filter_btns.clear()
	var names := ["ทั้งหมด"]
	names.append_array(Defs.QUEST_CATS)
	for j in names.size():
		var fb := _big_button(names[j], Vector2(0, 42), 18)
		fb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fb.toggle_mode = true
		fb.button_group = fgroup
		fb.button_pressed = (j == 0)
		UIH.style_btn(fb, Color("#ffd98a"), 8, 10, 6, false, true)
		fb.pressed.connect(_set_quest_filter.bind(j - 1))
		grid.add_child(fb)
		quest_filter_btns.append(fb)

	# Scrollable quest cards
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(0, 0)
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	var sc_pad := MarginContainer.new()
	sc_pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc_pad.add_theme_constant_override("margin_right", 10)
	sc_pad.add_theme_constant_override("margin_top", 2)
	sc_pad.add_theme_constant_override("margin_bottom", 4)
	sc.add_child(sc_pad)
	quest_list = VBoxContainer.new()
	quest_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	quest_list.add_theme_constant_override("separation", 8)
	sc_pad.add_child(quest_list)

	var close := _big_button("ปิด", Vector2(0, 50), 22)
	close.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UIH.style_btn(close, Color("#ffd98a"), 8, 14, 8)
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
	var total_q := maxi(int(qc.y), 1)
	var pct := (float(qc.x) / float(total_q)) * 100.0
	quest_title.text = "เควสต์และเป้าหมาย"
	if quest_sub != null:
		quest_sub.text = "สำเร็จ %d / %d ข้อ  (%d%%)" % [qc.x, qc.y, int(round(pct))]
	if quest_prog_bar != null:
		quest_prog_bar.value = clampf(pct, 0.0, 100.0)
		UIH.set_bar_color(quest_prog_bar, Color("#6de39b") if pct >= 100.0 else Color("#ffd98a"))
	var sb_done := UIH.hud_box(Color(0.10, 0.17, 0.15, 0.90), Color(0.43, 0.89, 0.61, 0.45), 1, 10, 14, 10, 4)
	var sb_guide := UIH.hud_box(Color(0.14, 0.18, 0.25, 0.95), Color(1.0, 0.85, 0.54, 0.55), 1, 10, 14, 10, 4)
	var sb_open := UIH.hud_box(Color(0.13, 0.17, 0.23, 0.94), Color(0.28, 0.36, 0.47, 0.65), 1, 10, 14, 10)
	var rsb_sb := UIH.hud_box(Color(0.08, 0.11, 0.16, 0.90), Color(0.498, 0.580, 0.678, 0.45), 1, 6, 10, 3)
	var rsb_done := UIH.hud_box(Color(0.08, 0.11, 0.16, 0.90), Color(0.427, 0.890, 0.608, 0.45), 1, 6, 10, 3)
	var rsb_open := UIH.hud_box(Color(0.08, 0.11, 0.16, 0.90), Color(1.0, 0.851, 0.541, 0.45), 1, 6, 10, 3)
	var shown := 0
	for cat in [Defs.CAT_GUIDE, 0, 1, 2, 3, 4, 5, 6]:   # บทสอนขึ้นก่อน
		if quest_filter >= 0 and quest_filter != cat:
			continue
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

		# Section header matching City Details cards
		var accent := Color("#ffd98a") if cat == Defs.CAT_GUIDE else Color("#7fd6cf")
		var sec_vb := VBoxContainer.new()
		sec_vb.add_theme_constant_override("separation", 4)
		quest_list.add_child(sec_vb)
		var hdr_row := HBoxContainer.new()
		sec_vb.add_child(hdr_row)
		var head := Label.new()
		head.text = str(Defs.QUEST_CATS[cat])
		head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head.add_theme_font_size_override("font_size", 19)
		head.add_theme_color_override("font_color", accent)
		hdr_row.add_child(head)
		var cnt_lbl := Label.new()
		cnt_lbl.text = "%d / %d" % [done_list.size(), open_list.size() + done_list.size()]
		cnt_lbl.add_theme_font_size_override("font_size", 16)
		cnt_lbl.add_theme_color_override("font_color", Color("#6de39b") if open_list.is_empty() else Color("#9ab0c7"))
		hdr_row.add_child(cnt_lbl)
		var sep := ColorRect.new()
		sep.color = Color(accent.r, accent.g, accent.b, 0.28)
		sep.custom_minimum_size = Vector2(0, 2)
		sec_vb.add_child(sep)

		for q in rows:
			var done: bool = city.quests_done.has(q["id"])
			var is_guide: bool = bool(q.get("guide", false))
			var card := PanelContainer.new()
			card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			card.mouse_filter = Control.MOUSE_FILTER_PASS
			card.add_theme_stylebox_override("panel", sb_done if done else (sb_guide if is_guide else sb_open))
			quest_list.add_child(card)

			var cvb := VBoxContainer.new()
			cvb.add_theme_constant_override("separation", 5)
			card.add_child(cvb)

			# Top row: status + name + reward pill
			var top_row := HBoxContainer.new()
			top_row.add_theme_constant_override("separation", 8)
			cvb.add_child(top_row)
			var nm := Label.new()
			nm.text = ("%s  %s" % ["✓" if done else "○", str(q["name"])])
			nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			nm.add_theme_font_size_override("font_size", 19)
			nm.add_theme_color_override("font_color", Color("#8ff0b0") if done else (Color("#ffe6a8") if is_guide else Color("#eaf1fa")))
			top_row.add_child(nm)

			var reward_pill := PanelContainer.new()
			reward_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var r_col := Color("#7f94ad") if city.sandbox else (Color("#6de39b") if done else Color("#ffd98a"))
			reward_pill.add_theme_stylebox_override("panel", rsb_sb if city.sandbox else (rsb_done if done else rsb_open))
			top_row.add_child(reward_pill)
			var r_lbl := Label.new()
			r_lbl.text = "ไม่มีรางวัล" if city.sandbox else ("$" + UIH.fmt_num(int(q["r"])))
			r_lbl.add_theme_font_size_override("font_size", 15)
			r_lbl.add_theme_color_override("font_color", r_col)
			reward_pill.add_child(r_lbl)

			# Description row
			var desc_lbl := Label.new()
			desc_lbl.text = str(q["desc"])
			desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			desc_lbl.add_theme_font_size_override("font_size", 15)
			desc_lbl.add_theme_color_override("font_color", Color("#88b59a") if done else Color("#a9bdd4"))
			cvb.add_child(desc_lbl)

			if not done and is_guide:
				var hint_lbl := Label.new()
				hint_lbl.text = "วิธีทำ: " + str(q["hint"])
				hint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				hint_lbl.add_theme_font_size_override("font_size", 14)
				hint_lbl.add_theme_color_override("font_color", Color("#7fd6cf"))
				cvb.add_child(hint_lbl)

			# Progress bar row for open quests
			if not done:
				var prow := HBoxContainer.new()
				prow.add_theme_constant_override("separation", 10)
				cvb.add_child(prow)
				var qv := float(city.quest_vals.get(q["m"], 0.0))
				var qt := maxf(float(q["t"]), 1.0)
				var qratio := clampf(qv / qt, 0.0, 1.0)
				var pbar := UIH.make_bar(8.0)
				pbar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				pbar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				pbar.value = qratio * 100.0
				UIH.set_bar_color(pbar, Color("#6de39b") if qratio >= 0.8 else (Color("#ffd98a") if is_guide else Color("#4faee8")))
				prow.add_child(pbar)
				var plbl := Label.new()
				plbl.text = _quest_progress_text(q)
				plbl.custom_minimum_size = Vector2(92, 0)
				plbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
				plbl.add_theme_font_size_override("font_size", 15)
				plbl.add_theme_color_override("font_color", Color("#d8e6f5"))
				prow.add_child(plbl)
			shown += 1
	if shown == 0:
		var empty_card := PanelContainer.new()
		empty_card.add_theme_stylebox_override("panel", UIH.hud_box(Color(0.13, 0.17, 0.23, 0.85), Color(0.28, 0.36, 0.47, 0.55), 1, 10, 16, 20))
		quest_list.add_child(empty_card)
		var e := Label.new()
		e.text = "ไม่มีเควสต์ในหมวดนี้"
		e.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		e.add_theme_font_size_override("font_size", 18)
		e.add_theme_color_override("font_color", Color("#9ab0c7"))
		empty_card.add_child(e)
	_scale_fonts_in(quest_list, modal_font_scale)
	_set_scroll_passthrough(quest_list)


func _open_quests() -> void:
	_play("click")
	if quest_root == null:
		_build_quest_panel()
		_scale_fonts_in(quest_root, modal_font_scale)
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
var menu_outer: MarginContainer
var menu_split: BoxContainer
var menu_gpanel: PanelContainer
var menu_buttons := {}
var menu_info: Label
var slot_box: VBoxContainer
var menu_confirm := ""
var menu_confirm_t := 0.0


func _layout_menu() -> void:
	if menu_root == null or menu_outer == null or not is_instance_valid(menu_outer):
		return
	var vs := get_viewport().get_visible_rect().size
	if vs.x <= 0.0 or vs.y <= 0.0:
		return
	var stack_v := vs.y > vs.x * 1.15
	var changed_dir := false
	if menu_split != null and is_instance_valid(menu_split):
		if menu_split.vertical != stack_v:
			menu_split.vertical = stack_v
			changed_dir = true
		menu_split.add_theme_constant_override("separation", 14 if stack_v else 20)
	if menu_gpanel != null and is_instance_valid(menu_gpanel):
		menu_gpanel.custom_minimum_size.x = 560.0 if stack_v else 360.0
		menu_gpanel.size_flags_vertical = Control.SIZE_SHRINK_CENTER if not stack_v else Control.SIZE_FILL
	if changed_dir:
		menu_split.queue_sort()
		menu_outer.queue_sort()
		call_deferred("_layout_menu")
		return
	var nat := menu_outer.get_combined_minimum_size()
	if nat.x <= 1.0 or nat.y <= 1.0:
		return
	var ms := clampf(minf(vs.x * 0.94 / nat.x, vs.y * 0.92 / nat.y), 0.55, 1.65)
	menu_outer.size = nat
	menu_outer.pivot_offset = nat * 0.5
	menu_outer.scale = Vector2(ms, ms)
	menu_outer.position = (vs - nat) * 0.5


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
	var outer := MarginContainer.new()
	outer.add_theme_constant_override("margin_left", 16)
	outer.add_theme_constant_override("margin_right", 16)
	outer.add_theme_constant_override("margin_top", 14)
	outer.add_theme_constant_override("margin_bottom", 14)
	menu_root.add_child(outer)
	menu_outer = outer
	var split := BoxContainer.new()
	split.vertical = false
	split.add_theme_constant_override("separation", 20)
	split.alignment = BoxContainer.ALIGNMENT_CENTER
	outer.add_child(split)
	menu_split = split

	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.08, 0.12, 0.20, 0.90)
	panel_style.border_color = Color(0.42, 0.58, 0.85, 0.35)
	panel_style.set_border_width_all(1)
	panel_style.set_corner_radius_all(12)
	panel_style.set_content_margin_all(14)

	# ซ้าย: ลูกโลก 3D หมุนเลือกภูมิภาค
	var gpanel := PanelContainer.new()
	gpanel.custom_minimum_size = Vector2(360, 0)
	gpanel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	gpanel.add_theme_stylebox_override("panel", panel_style)
	split.add_child(gpanel)
	menu_gpanel = gpanel
	var gbox := VBoxContainer.new()
	gbox.add_theme_constant_override("separation", 6)
	gpanel.add_child(gbox)
	region_hint_lbl = Label.new()
	region_hint_lbl.text = Lang.t("Spin Globe · Select Region", "หมุนลูกโลก · เลือกภูมิภาค")
	region_hint_lbl.add_theme_font_size_override("font_size", 18)
	region_hint_lbl.add_theme_color_override("font_color", Color("#ffd98a"))
	region_hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	gbox.add_child(region_hint_lbl)
	var svc := SubViewportContainer.new()
	svc.custom_minimum_size = Vector2(332, 200)
	svc.stretch = true
	svc.mouse_filter = Control.MOUSE_FILTER_STOP
	svc.gui_input.connect(_on_globe_input)
	gbox.add_child(svc)
	var gvp := SubViewport.new()
	gvp.size = Vector2i(332, 200)
	gvp.transparent_bg = true
	gvp.own_world_3d = true
	gvp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	svc.add_child(gvp)
	var gcam := Camera3D.new()
	gcam.fov = 38.0
	gcam.look_at_from_position(Vector3(0, 0, 5.6), Vector3.ZERO, Vector3.UP)
	gvp.add_child(gcam)
	var genv := Environment.new()
	genv.background_mode = Environment.BG_CLEAR_COLOR
	genv.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	genv.ambient_light_color = Color("#b8ccf0")
	genv.ambient_light_energy = 0.85
	gcam.environment = genv
	var gsun := DirectionalLight3D.new()
	gsun.rotation_degrees = Vector3(-28, -32, 0)
	gsun.light_energy = 1.25
	gvp.add_child(gsun)
	globe_pivot = Node3D.new()
	gvp.add_child(globe_pivot)
	var earth := MeshInstance3D.new()
	earth.mesh = LP.planet(1.75, 11)
	earth.material_override = plain_vc
	globe_pivot.add_child(earth)
	globe_pins.clear()
	for rid in Regions.ORDER:
		var cfg: Dictionary = Regions.get_cfg(rid)
		var pin := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.10
		sm.height = 0.20
		sm.radial_segments = 10
		sm.rings = 6
		pin.mesh = sm
		var pmat := StandardMaterial3D.new()
		pmat.albedo_color = Color(str(cfg["color"]))
		pmat.emission_enabled = true
		pmat.emission = Color(str(cfg["color"]))
		pmat.emission_energy_multiplier = 1.2
		pin.material_override = pmat
		pin.position = Regions.latlon_to_vec3(float(cfg["lat"]), float(cfg["lon"]), 1.84)
		globe_pivot.add_child(pin)
		globe_pins[rid] = pin
	var rbox_panel := PanelContainer.new()
	rbox_panel.add_theme_stylebox_override("panel", UIH.hud_box(Color(0.06, 0.09, 0.14, 0.72), Color(0.55, 0.68, 0.88, 0.45), 1, 10, 6, 6, 6))
	rbox_panel.custom_minimum_size = Vector2(0, 148)
	rbox_panel.mouse_filter = Control.MOUSE_FILTER_PASS
	gbox.add_child(rbox_panel)
	var rscroll := ScrollContainer.new()
	rscroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rscroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	rscroll.follow_focus = false
	rscroll.scroll_deadzone = 12
	rscroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rscroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rbox_panel.add_child(rscroll)
	var rgrid := VBoxContainer.new()
	rgrid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rgrid.mouse_filter = Control.MOUSE_FILTER_PASS
	rgrid.add_theme_constant_override("separation", 5)
	rscroll.add_child(rgrid)
	region_btns.clear()
	for rid in Regions.ORDER:
		var rb := _big_button(Regions.r_name(rid, Lang.is_th()), Vector2(0, 38), 15)
		rb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rb.alignment = HORIZONTAL_ALIGNMENT_LEFT
		rb.mouse_filter = Control.MOUSE_FILTER_PASS
		rb.focus_mode = Control.FOCUS_NONE
		rb.pressed.connect(_select_region.bind(rid))
		rgrid.add_child(rb)
		region_btns[rid] = rb
	region_name_lbl = Label.new()
	region_name_lbl.add_theme_font_size_override("font_size", 19)
	region_name_lbl.add_theme_color_override("font_color", Color("#ffe9b8"))
	region_name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	region_name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	gbox.add_child(region_name_lbl)
	region_desc_lbl = Label.new()
	region_desc_lbl.add_theme_font_size_override("font_size", 14)
	region_desc_lbl.add_theme_color_override("font_color", Color("#d7e4f8"))
	region_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	region_desc_lbl.custom_minimum_size = Vector2(328, 0)
	region_desc_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	gbox.add_child(region_desc_lbl)
	region_meta_lbl = Label.new()
	region_meta_lbl.add_theme_font_size_override("font_size", 14)
	region_meta_lbl.add_theme_color_override("font_color", Color("#8ff0b0"))
	region_meta_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	region_meta_lbl.custom_minimum_size = Vector2(328, 0)
	region_meta_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	gbox.add_child(region_meta_lbl)
	_select_region(selected_region)

	# ขวา: ชื่อเกม + ช่องเซฟ
	var rpanel := PanelContainer.new()
	rpanel.custom_minimum_size = Vector2(560, 0)
	rpanel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rpanel.add_theme_stylebox_override("panel", panel_style)
	split.add_child(rpanel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	rpanel.add_child(box)
	var title := Label.new()
	title.text = "STRATOPOLIS"
	title.add_theme_font_size_override("font_size", 46)
	title.add_theme_color_override("font_color", Color("#ffd98a"))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var sub := Label.new()
	sub.text = "Six-Layer City Builder"
	sub.visible = not Lang.is_th()
	sub.add_theme_font_size_override("font_size", 24)
	sub.add_theme_color_override("font_color", Color("#ffe9b8"))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(sub)
	menu_sub_lbl = sub
	var tag := Label.new()
	tag.text = Lang.t("Moon / Atmosphere / Ground / Water / Underground / Underwater", "ดวงจันทร์ / บรรยากาศ / พื้นดิน / พื้นน้ำ / ใต้ดิน / ใต้น้ำ  บนโลกใบเดียว")
	tag.add_theme_font_size_override("font_size", 15)
	tag.add_theme_color_override("font_color", Color(0.85, 0.9, 1.0))
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tag.custom_minimum_size = Vector2(520, 0)
	box.add_child(tag)
	menu_tag_lbl = tag
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 4)
	box.add_child(gap)
	var bb := _big_button(Lang.t("Resume Game", "กลับเข้าเกม"), Vector2(520, 48), 20)
	bb.pressed.connect(_menu_press.bind("back"))
	box.add_child(bb)
	menu_buttons["back"] = bb
	slot_box = VBoxContainer.new()
	slot_box.add_theme_constant_override("separation", 6)
	box.add_child(slot_box)
	var test_row := HBoxContainer.new()
	test_row.add_theme_constant_override("separation", 8)
	box.add_child(test_row)
	var test_pick := OptionButton.new()
	test_pick.custom_minimum_size = Vector2(0, 42)
	test_pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	test_pick.add_theme_font_size_override("font_size", 16)
	UIH.style_btn(test_pick, Color("#243247"), 8, 10, 6, true)
	for t_lbl in [
		"เทส: เมืองไทย + เดินชม + ยาน/รถครบ",
		"เทส: การทูต & ป้องกันประเทศ",
		"เทส: ดวงจันทร์ & ประตูรถโดม",
		"เทส: ขั้วโลกเหนือ (เพนกวิน/หมี/ล่าสัตว์)",
		"เทส: โลกล่มสลาย (บนลงล่าง/ซอมบี้)"
	]:
		test_pick.add_item(t_lbl)
	test_row.add_child(test_pick)
	menu_buttons["test_pick"] = test_pick
	var gen_btn := _big_button(Lang.t("Generate → Slot 5", "สร้าง → ช่อง 5"), Vector2(165, 42), 16)
	UIH.style_btn(gen_btn, Color("#306fc7"), 8, 10, 6, true)
	gen_btn.pressed.connect(func():
		var idx := test_pick.selected
		var kinds: Array[String] = ["full", "diplo", "moon", "arctic", "apocalypse"]
		var kind: String = kinds[clampi(idx, 0, 4)]
		_menu_press("make_test_case:" + kind)
	)
	test_row.add_child(gen_btn)
	menu_buttons["make_test_gen"] = gen_btn
	var util_row := HBoxContainer.new()
	util_row.add_theme_constant_override("separation", 8)
	box.add_child(util_row)
	lang_btn_menu = _make_lang_switch(Vector2(256, 42), 17)
	util_row.add_child(lang_btn_menu)
	var quit_menu := _big_button(Lang.t("Quit Game", "ออกจากเกม"), Vector2(256, 40), 17)
	quit_menu.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	quit_menu.modulate = Color(1.0, 0.78, 0.76)
	quit_menu.pressed.connect(_quit_game)
	util_row.add_child(quit_menu)
	menu_buttons["quit"] = quit_menu
	menu_info = Label.new()
	menu_info.add_theme_font_size_override("font_size", 14)
	menu_info.add_theme_color_override("font_color", Color(0.8, 0.85, 0.95))
	menu_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	menu_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	menu_info.custom_minimum_size = Vector2(520, 0)
	menu_info.text = Lang.t("Normal: Start $5000, disasters & insurance  ·  Sandbox: Unlimited money, no disasters", "ปกติ: เงินเริ่ม $5000 มีภัยพิบัติและประกัน  ·  Sandbox: เงินไม่จำกัด ไม่มีภัยพิบัติ")
	box.add_child(menu_info)
	_menu_refresh()


func _menu_refresh() -> void:
	menu_buttons["back"].visible = menu_from_game
	for c in slot_box.get_children():
		slot_box.remove_child(c)
		c.queue_free()
	for n in range(1, SLOTS + 1):
		var meta := _slot_meta(n)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		slot_box.add_child(row)
		if meta.is_empty():
			var lb := _big_button(Lang.t("Slot %d  Empty", "ช่อง %d  ว่าง") % n, Vector2(240, 48), 18)
			lb.disabled = true
			lb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(lb)
			var bn := _big_button(Lang.t("Normal", "ปกติ"), Vector2(128, 48), 18)
			bn.pressed.connect(_menu_press.bind("new_n:%d" % n))
			row.add_child(bn)
			var bs := _big_button("Sandbox", Vector2(128, 48), 17)
			bs.pressed.connect(_menu_press.bind("new_s:%d" % n))
			row.add_child(bs)
			continue
		var main_b: Button
		if meta.has("broken"):
			main_b = _big_button(Lang.t("Slot %d  Corrupted (delete to reuse)", "ช่อง %d  ไฟล์เสียหาย (ลบเพื่อใช้ช่องนี้ใหม่)") % n, Vector2(420, 48), 16)
			main_b.disabled = true
		else:
			var mark := "▶ " if (menu_from_game and n == current_slot) else ""
			main_b = _big_button(Lang.t("%sSlot %d · %s · %s\nPop %d · Money $%s", "%sช่อง %d · %s · %s\nประชากร %d · เงิน $%s") % [mark, n, "Sandbox" if bool(meta.get("sandbox", false)) else Lang.t("Normal", "ปกติ"), str(meta.get("saved", "")), int(meta.get("pop", 0)), Lang.t("Unlimited", "ไม่จำกัด") if bool(meta.get("sandbox", false)) else str(int(meta.get("money", 0)))], Vector2(420, 48), 15)
			main_b.pressed.connect(_menu_press.bind("load:%d" % n))
		main_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(main_b)
		var db := _big_button(Lang.t("Sure?", "แน่ใจ?") if menu_confirm == "del:%d" % n else Lang.t("Del", "ลบ"), Vector2(88, 48), 16)
		db.pressed.connect(_menu_press.bind("del:%d" % n))
		row.add_child(db)
	call_deferred("_layout_menu")


func _open_menu() -> void:
	_save_game(true)
	in_menu = true
	menu_from_game = true
	menu_confirm = ""
	touches.clear()
	pinching = false
	_menu_refresh()
	menu_root.visible = true
	call_deferred("_layout_menu")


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
		"make_test_case":
			var case_kind: String = parts[1] if parts.size() > 1 else "full"
			var ok_tc := false
			match case_kind:
				"diplo": ok_tc = _create_diplo_test_save(5)
				"moon": ok_tc = _create_moon_test_save(5)
				"arctic": ok_tc = _create_region_test_save(5, "arctic")
				"apocalypse": ok_tc = _create_region_test_save(5, "apocalypse")
				_: ok_tc = _create_moon_test_save(5)
			if ok_tc:
				_play("unlock")
				menu_info.text = Lang.t("Test save created in Slot 5. Tap Slot 5 to play.", "สร้างเซฟทดสอบในช่อง 5 แล้ว แตะช่อง 5 เพื่อเข้าเล่นได้เลย")
			else:
				_play("error")
				menu_info.text = Lang.t("Failed to create test save", "สร้างเซฟทดสอบไม่สำเร็จ")
			_menu_refresh()


func _create_region_test_save(slot: int, reg: String) -> bool:
	var prev_sel := selected_region
	selected_region = reg
	var c := City.new()
	c.region = reg
	c.sandbox = false
	c.generate(20261222)
	c.money = 120000.0
	c.peak_pop = 200
	for ut in Defs.INFO:
		if not c.unlocked.has(ut):
			c.unlocked.append(ut)
	c.stats["skill"] = 50.0
	if reg == "apocalypse":
		var prev_city := city
		city = c
		_setup_apocalypse_world(false)
		city = prev_city
	else:
		var gx := 44
		var gz := 44
		for x in range(gx - 4, gx + 7):
			c.place(Defs.ROAD, x, gz, 1)
			c.place(Defs.PIPE, x, gz, 1)
			c.place(Defs.SEWER, x, gz, 1)
		c.place(Defs.POWER, gx - 3, gz - 1, 1)
		c.place(Defs.WATER, gx - 2, gz - 1, 1)
		c.terrain[c.idx(gx - 2, gz - 2, 1)] = Defs.T_WATER
		c.place(Defs.WASTEWATER, gx - 1, gz - 1, 1)
		c.terrain[c.idx(gx - 1, gz - 2, 1)] = Defs.T_WATER
		c.place(Defs.LANDFILL, gx - 4, gz - 1, 1)
		c.place(Defs.POLE, gx - 3, gz + 1, 1)
		c.place(Defs.POLE, gx + 3, gz + 1, 1)
		c.place_wire([c.idx(gx - 3, gz + 1, 1), c.idx(gx + 3, gz + 1, 1)], 0)
		for hx in [gx, gx + 1, gx + 2, gx + 3]:
			c.place(Defs.HOUSE, hx, gz - 1, 1)
		c.place(Defs.SHOP, gx + 1, gz + 1, 1)
		c.place(Defs.MAYOR_HOUSE, gx + 2, gz + 1, 1)
		for cd in Defs.Catalog.items():
			if cd["name"] == "ค่ายล่าหมีขั้วโลก":
				c.terrain[c.idx(gx + 4, gz + 2, 1)] = Defs.T_WATER
				c.terrain[c.idx(gx + 5, gz + 2, 1)] = Defs.T_WATER
				c.place(cd["id"], gx + 4, gz + 1, 1)
			elif cd["name"] == "สวนเพนกวิน":
				c.place(cd["id"], gx, gz + 1, 1)
	c._init_nations()
	for _i in 10:
		c.tick(false)
	c.money = 120000.0
	var d: Dictionary = c.to_dict()
	d["day_t"] = 0.42
	d["disasters_on"] = false
	d["weird_on"] = false
	d["pop_now"] = int(c.stats.get("pop", 0))
	selected_region = prev_sel
	if not _write_slot(slot, d):
		return false
	var m: Dictionary = {
		"sandbox": false,
		"pop": d["pop_now"],
		"peak": c.peak_pop,
		"money": int(c.money),
		"ver": int(d["version"]),
		"saved": "ทดสอบ " + ("โลกล่มสลาย" if reg == "apocalypse" else "ขั้วโลกเหนือ"),
		"ts": int(Time.get_unix_time_from_system())
	}
	_write_meta(slot, m)
	return true


func _create_diplo_test_save(slot: int = 5) -> bool:
	var k_layer: int = 1
	var c := City.new()
	c.region = selected_region
	c.sandbox = false
	c.money = 150000.0
	c.peak_pop = 220
	c.generate(20261221)
	for x in range(34, 68):
		for z in range(42, 62):
			c.terrain[c.idx(x, z, k_layer)] = Defs.T_GRASS
	for t in [Defs.EMBASSY, Defs.RADAR, Defs.SAM, Defs.MISSILE_BASE, Defs.SOLAR, Defs.PARK, Defs.FIRESTATION, Defs.WARNCENTER, Defs.FIBER, Defs.CELLTOWER, Defs.BASESTATION, Defs.FACTORY, Defs.MALL, Defs.CONDO, Defs.GOV_CENTER, Defs.MILITARY_CAMP, Defs.COMMAND_HQ]:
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
	# เพิ่มระบบสื่อสาร + โรงงาน + บ้านตัวอย่างริมขอบ (ไม่มีเสา) เพื่อเห็นไอคอนเตือนสีม่วงชัดเจน
	c.place(Defs.CELLTOWER, 48, 51, k_layer)
	c.place(Defs.CELLTOWER, 58, 51, k_layer)
	c.place(Defs.FIBER, 44, 48, k_layer)
	c.place(Defs.FIBER, 50, 48, k_layer)
	c.place(Defs.FACTORY, 42, 53, k_layer)
	c.place(Defs.WARNCENTER, 54, 52, k_layer)
	# บ้านนอกรัศมีสัญญาณสำหรับเช็กไอคอนเตือนสีม่วง (comm)
	c.place(Defs.ROAD, 65, 50, k_layer)
	c.place(Defs.HOUSE, 66, 50, k_layer)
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
	c.money = 60000.0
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


func _create_moon_test_save(slot: int = 5) -> bool:
	var k: int = 4
	var c := City.new()
	c.region = selected_region
	c.sandbox = false
	c.money = 250000.0
	c.peak_pop = 400
	c.zones_unlocked = [0, 1, 2, 3, 4, 5]
	c.generate(20261222)
	for t in Defs.LAYER_ALLOWED[k]:
		if not c.unlocked.has(t):
			c.unlocked.append(t)
	for t in [Defs.CAR_GATE, Defs.ROAD, Defs.SPACEHAB, Defs.SHOP, Defs.HOTEL, Defs.SHUTTLEPORT,
		Defs.OBSERVATORY, Defs.POLE, Defs.PIPE, Defs.SEWER, Defs.SOLARARRAY, Defs.ICEPLANT,
		Defs.RECYCLE, Defs.WASTEWATER, Defs.PARK, Defs.ASTEROIDMINE, Defs.LAUNCHPAD,
		Defs.FIRESTATION, Defs.WARNCENTER, Defs.RADAR, Defs.SAM, Defs.MISSILE_BASE,
		Defs.GOV_CENTER, Defs.COURT, Defs.MINISTRY, Defs.PARLIAMENT, Defs.PM_OFFICE,
		Defs.MILITARY_CAMP, Defs.COMMAND_HQ, Defs.SCHOOL, Defs.UNIVERSITY,
		Defs.FIBER, Defs.CELLTOWER, Defs.BASESTATION, Defs.TELCO, Defs.SATSTATION]:
		if not c.unlocked.has(t):
			c.unlocked.append(t)
	var cx := Defs.DOME_C
	var cz := Defs.DOME_C
	var rim_x := -1
	for x in range(cx, City.N - 2):
		if c._is_dome_rim(c.idx(x, cz, k)) and c.terrain[c.idx(x, cz, k)] == Defs.T_DOME:
			rim_x = x
	if rim_x < 0:
		for x in range(cx, City.N - 2):
			if c._is_dome_rim(c.idx(x, cz, k)):
				rim_x = x
				break
	if rim_x < 0:
		return false
	for x in range(cx - 12, rim_x):
		for z in range(cz - 10, cz + 11):
			var ti := c.idx(x, z, k)
			if c.terrain[ti] != Defs.T_DOME and c._dome_d2(x, z) < Defs.DOME_R * Defs.DOME_R:
				c.terrain[ti] = Defs.T_DOME
	# Build CAR_GATE on East dome rim first so outside roads/buildings are unlocked
	c.place(Defs.CAR_GATE, rim_x, cz, k)
	# Inside-dome roads
	for x in range(cx - 10, rim_x):
		c.place(Defs.ROAD, x, cz, k)
	for z in range(cz - 8, cz + 9):
		c.place(Defs.ROAD, cx, z, k)
	for x in range(cx - 6, cx + 7):
		c.place(Defs.ROAD, x, cz - 5, k)
		c.place(Defs.ROAD, x, cz + 5, k)
	# Backbone utilities (power + comm + water + sewer)
	var cab_xs: Array[int] = [cx - 8, cx - 2, cx + 4, cx + 10, cx + 16, rim_x - 2]
	for px in cab_xs:
		c.place(Defs.POLE, px, cz - 1, k)
	for j in range(cab_xs.size() - 1):
		var wp: Array = []
		for x in range(cab_xs[j], cab_xs[j + 1] + 1):
			wp.append(c.idx(x, cz - 1, k))
		c.place_wire(wp, 0)
		c.place_wire(wp, 1)
	for x in range(cx - 10, rim_x + 12):
		c.place(Defs.PIPE, x, cz, k)
		c.place(Defs.SEWER, x, cz, k)
	# Inside-dome buildings (sci-fi Moon roofs & airlocks)
	for p in [
		Vector2i(cx - 5, cz - 4), Vector2i(cx - 4, cz - 4), Vector2i(cx - 3, cz - 4), Vector2i(cx - 2, cz - 4),
		Vector2i(cx + 2, cz - 4), Vector2i(cx + 3, cz - 4), Vector2i(cx + 4, cz - 4), Vector2i(cx + 5, cz - 4),
		Vector2i(cx - 5, cz + 4), Vector2i(cx - 4, cz + 4), Vector2i(cx + 2, cz + 4), Vector2i(cx + 3, cz + 4),
	]:
		c.place(Defs.SPACEHAB, p.x, p.y, k)
	c.place(Defs.SHOP, cx - 1, cz - 4, k)
	c.place(Defs.SHOP, cx + 1, cz - 4, k)
	c.place(Defs.SHOP, cx - 1, cz + 4, k)
	c.place(Defs.SHOP, cx + 1, cz + 4, k)
	c.place(Defs.HOTEL, cx + 4, cz + 4, k)
	c.place(Defs.PARK, cx - 2, cz + 1, k)
	c.place(Defs.PARK, cx + 2, cz + 1, k)
	c.place(Defs.ICEPLANT, cx - 7, cz + 1, k)
	c.place(Defs.ICEPLANT, cx - 8, cz + 1, k)
	c.place(Defs.RECYCLE, cx - 5, cz + 1, k)
	c.place(Defs.WASTEWATER, cx - 6, cz + 1, k)
	c.place(Defs.FIRESTATION, cx + 5, cz + 1, k)
	c.place(Defs.SCHOOL, cx + 6, cz + 1, k)
	c.place(Defs.WARNCENTER, cx + 7, cz + 1, k)
	c.place(Defs.CELLTOWER, cx + 3, cz + 1, k)
	c.place(Defs.FIBER, cx + 4, cz - 1, k)
	# Outside-dome zone past the East CAR_GATE (solar, asteroid mine, launchpad, radar/SAM)
	for x in range(rim_x + 1, rim_x + 13):
		c.terrain[c.idx(x, cz, k)] = Defs.T_GRASS
		c.place(Defs.ROAD, x, cz, k)
	for z in range(cz - 2, cz + 3):
		for x in range(rim_x + 2, rim_x + 11):
			if z != cz:
				c.terrain[c.idx(x, z, k)] = Defs.T_GRASS
	c.terrain[c.idx(rim_x + 6, cz + 1, k)] = Defs.T_ORE
	c.terrain[c.idx(rim_x + 7, cz + 1, k)] = Defs.T_ORE
	c.place(Defs.SOLARARRAY, rim_x + 2, cz - 1, k)
	c.place(Defs.SOLARARRAY, rim_x + 3, cz - 1, k)
	c.place(Defs.SOLARARRAY, rim_x + 4, cz - 1, k)
	c.place(Defs.SOLARARRAY, rim_x + 5, cz - 1, k)
	c.place(Defs.ASTEROIDMINE, rim_x + 6, cz + 1, k)
	c.place(Defs.LAUNCHPAD, rim_x + 8, cz - 1, k)
	c.place(Defs.SHUTTLEPORT, rim_x + 9, cz - 1, k)
	c.place(Defs.RADAR, rim_x + 3, cz + 1, k)
	c.place(Defs.SAM, rim_x + 4, cz + 1, k)
	c.place(Defs.POLE, rim_x + 2, cz + 1, k)
	# Starter city on ground layer (Layer 1) with Thai landmarks, Mayor House, Helipad, Airfield, Vehicles & Pedestrians
	var gx := 44
	var gz := 44
	for z in range(gz - 4, gz + 8):
		for x in range(gx - 8, gx + 14):
			c.terrain[c.idx(x, z, 1)] = Defs.T_GRASS
	c.terrain[c.idx(gx - 4, gz - 2, 1)] = Defs.T_WATER
	c.terrain[c.idx(gx - 3, gz - 2, 1)] = Defs.T_WATER
	for x in range(gx - 7, gx + 12):
		c.place(Defs.ROAD, x, gz, 1)
		c.place(Defs.PIPE, x, gz, 1)
		c.place(Defs.SEWER, x, gz, 1)
	for z in range(gz - 3, gz + 6):
		c.place(Defs.ROAD, gx, z, 1)
		c.place(Defs.PIPE, gx, z, 1)
		c.place(Defs.SEWER, gx, z, 1)
	for x in range(gx - 4, gx + 12):
		c.place(Defs.ROAD, x, gz + 4, 1)
		c.place(Defs.PIPE, x, gz + 4, 1)
		c.place(Defs.SEWER, x, gz + 4, 1)
	c.place(Defs.POWER, gx - 7, gz - 2, 1)
	c.place(Defs.WATER, gx - 4, gz - 1, 1)
	c.place(Defs.WASTEWATER, gx - 3, gz - 1, 1)
	c.place(Defs.LANDFILL, gx - 7, gz + 1, 1)
	for ut in Defs.INFO:
		if not c.unlocked.has(ut):
			c.unlocked.append(ut)
	c.stats["skill"] = 50.0
	c.place(Defs.SATSTATION, gx - 5, gz + 1, 1)
	c.place(Defs.PIPE, gx - 5, gz + 1, 1)
	c.place(Defs.SEWER, gx - 5, gz + 1, 1)
	# ตู้ไฟ + สายไฟใต้ดิน (kind 0) + โมดูลสื่อสาร + สายสื่อสาร (kind 1) เชื่อมถึงบ้านและร้านค้าทั้งหมด
	for px in [gx - 5, gx - 2, gx + 1, gx + 4, gx + 7]:
		c.place(Defs.POLE, px, gz + 2, 1)
		c.place(Defs.POLE, px, gz - 2, 1)
		c.place(Defs.FIBER, px, gz + 2, 1)
		c.place(Defs.FIBER, px, gz - 2, 1)
	c.place(Defs.TELCO, gx - 5, gz + 3, 1)
	c.place(Defs.CELLTOWER, gx + 1, gz - 3, 1)
	var wire_segs := [
		[gx - 5, gz - 2, gx - 2, gz - 2], [gx - 2, gz - 2, gx + 1, gz - 2],
		[gx + 1, gz - 2, gx + 4, gz - 2], [gx + 4, gz - 2, gx + 7, gz - 2],
		[gx - 5, gz - 2, gx - 5, gz + 2], [gx - 5, gz + 2, gx - 2, gz + 2],
		[gx - 2, gz + 2, gx + 1, gz + 2], [gx + 1, gz + 2, gx + 4, gz + 2],
		[gx + 4, gz + 2, gx + 7, gz + 2],
	]
	for ws in wire_segs:
		var wpts := []
		var wx: int = ws[0]; var wz: int = ws[1]
		wpts.append(c.idx(wx, wz, 1))
		while wx != ws[2] or wz != ws[3]:
			wx += signi(ws[2] - wx)
			wz += signi(ws[3] - wz)
			wpts.append(c.idx(wx, wz, 1))
		c.place_wire(wpts, 0)
		c.place_wire(wpts.duplicate(), 1)
	for hx in [gx - 2, gx - 1, gx + 1, gx + 2, gx + 3, gx + 4]:
		c.place(Defs.HOUSE, hx, gz - 1, 1)
		c.place(Defs.HOUSE, hx, gz + 3, 1)
		c.place(Defs.PIPE, hx, gz - 1, 1)
		c.place(Defs.SEWER, hx, gz - 1, 1)
		c.place(Defs.PIPE, hx, gz + 3, 1)
		c.place(Defs.SEWER, hx, gz + 3, 1)
	c.place(Defs.SHOP, gx + 1, gz + 1, 1)
	c.place(Defs.SHOP, gx + 2, gz + 1, 1)
	c.place(Defs.MAYOR_HOUSE, gx + 1, gz + 5, 1)
	c.place(Defs.PM_OFFICE, gx + 4, gz + 5, 1)
	c.place(Defs.FIRESTATION, gx + 7, gz + 5, 1)
	c.place(Defs.MILITARY_CAMP, gx + 10, gz + 5, 1)
	c.place(Defs.HELIPAD, gx + 5, gz - 1, 1)
	c.place(Defs.AIRFIELD, gx + 6, gz - 4, 1)
	c.place(Defs.SHUTTLEPORT, gx + 11, gz - 4, 1)
	for x in range(gx - 4, gx + 9):
		c.place(Defs.PIPE, x, gz + 1, 1)
		c.place(Defs.SEWER, x, gz + 1, 1)
	for cd in Defs.Catalog.items():
		var cn: String = cd["name"]
		if cn == "วัดไทย": c.place(cd["id"], gx - 1, gz + 1, 1)
		elif cn == "ตลาดนัดไทย": c.place(cd["id"], gx - 2, gz + 1, 1)
		elif cn == "สนามมวยไทย": c.place(cd["id"], gx - 3, gz + 1, 1)
		elif cn == "นาข้าว": c.place(cd["id"], gx - 4, gz + 1, 1)
	c._init_nations()
	for _i in 15:
		c.tick(false)
	c.money = 250000.0
	c.peak_pop = maxi(c.peak_pop, 400)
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
		"saved": "ทดสอบ โซนดวงจันทร์",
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
		g.mesh = LP.ground(City.N, k, _layer_slice(k), city.region)
		g.material_override = glass_mat if k == 5 else mat_vc
		if k == 5:
			g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.position.y = Defs.LAYER_Y[k]
		layer_roots[k].add_child(g)
		ground_mi[k] = g
		_rebuild_terrain(k)
	city.terrain_dirty = false
	city.terrain_dirty_mask = 0
	for ck in Defs.LAYERS:
		(city.terrain_dirty_chunks[ck] as Dictionary).clear()
	_build_fish()
	_build_clouds()
	_build_arctic_wildlife()
	_build_zombies()
	_build_street_props()


func _build_fish() -> void:
	if fish_mmi != null:
		fish_mmi.queue_free()
		fish_mmi = null
	fish_list.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = 991
	var schools: Array[Vector2] = []
	for z in City.N:
		for x in City.N:
			if city.terrain[city.idx(x, z, 3)] == Defs.T_SCHOOL:
				schools.append(Vector2(x + 0.5, z + 0.5))
	var count := 70
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	if not mesh_cache.has("fish_mm"):
		mesh_cache["fish_mm"] = LP.fish(Color.WHITE)
	mm.mesh = mesh_cache["fish_mm"]
	mm.instance_count = count
	for i in count:
		var home := Vector2(rng.randf_range(4.0, City.N - 4.0), rng.randf_range(4.0, City.N - 4.0))
		if schools.size() > 0 and rng.randf() < 0.75:
			home = schools[rng.randi() % schools.size()]
		var sc := rng.randf_range(0.8, 1.5)
		var y: float = Defs.LAYER_Y[3] + rng.randf_range(0.5, 3.5)
		var col := Color.from_hsv(rng.randf_range(0.0, 0.12) if i % 3 == 0 else rng.randf_range(0.5, 0.62), 0.62, 0.96)
		var pos := Vector3(home.x, y, home.y)
		var basis := Basis().scaled(Vector3.ONE * sc)
		mm.set_instance_transform(i, Transform3D(basis, pos))
		mm.set_instance_color(i, col)
		fish_list.append({"pos": pos, "home": home, "tgt": home, "y": y, "yaw": 0.0, "sc": sc, "sp": rng.randf_range(1.2, 3.2), "ph": rng.randf() * TAU})
	fish_mmi = MultiMeshInstance3D.new()
	fish_mmi.multimesh = mm
	fish_mmi.material_override = mat_vc
	fish_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	layer_roots[3].add_child(fish_mmi)


func _update_fish(delta: float) -> void:
	if layer != 3 or fish_mmi == null or fish_list.is_empty():
		return
	var mm := fish_mmi.multimesh
	for i in fish_list.size():
		var f: Dictionary = fish_list[i]
		var pos: Vector3 = f["pos"]
		var p := Vector2(pos.x, pos.z)
		var tg: Vector2 = f["tgt"]
		if p.distance_to(tg) < 0.6:
			var h: Vector2 = f["home"]
			tg = (h + Vector2(randf_range(-7.0, 7.0), randf_range(-7.0, 7.0))).clamp(Vector2(1, 1), Vector2(City.N - 1, City.N - 1))
			f["tgt"] = tg
		var dir := (tg - p).normalized()
		var step: float = float(f["sp"]) * delta
		pos.x += dir.x * step
		pos.z += dir.y * step
		var ph: float = float(f["ph"]) + delta * 5.0
		f["ph"] = ph
		pos.y = float(f["y"]) + sin(ph * 0.4) * 0.25
		var yaw := lerp_angle(float(f["yaw"]), atan2(dir.x, dir.y), minf(1.0, delta * 4.0))
		f["yaw"] = yaw
		f["pos"] = pos
		var sc: float = float(f["sc"])
		var roll := sin(ph) * 0.12
		var basis := Basis.from_euler(Vector3(0.0, yaw, roll)).scaled(Vector3.ONE * sc)
		mm.set_instance_transform(i, Transform3D(basis, pos))


# เมฆฉากหลังชั้นบรรยากาศ (MultiMeshInstance3D): 42 ก้อนเหลือ 1 draw call
func _build_clouds() -> void:
	if cloud_mmi != null:
		cloud_mmi.queue_free()
		cloud_mmi = null
	cloud_list.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = randi()
	var count := 42
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	if not mesh_cache.has("cloud_mm"):
		mesh_cache["cloud_mm"] = LP.cloud(300)
	mm.mesh = mesh_cache["cloud_mm"]
	mm.instance_count = count
	for i in count:
		var sc := rng.randf_range(0.8, 2.0)
		var ry := rng.randf() * TAU
		var below := rng.randf() < 0.8
		var y: float = Defs.LAYER_Y[5] + (rng.randf_range(-13.0, -3.0) if below else rng.randf_range(1.0, 7.0))
		var x := rng.randf_range(-45.0, City.N + 45.0)
		var z := rng.randf_range(-45.0, City.N + 45.0)
		if not below and x > -6.0 and x < City.N + 6.0 and z > -6.0 and z < City.N + 6.0:
			x = -rng.randf_range(10.0, 40.0)     # เมฆระดับเดียวกับกริดอยู่นอกขอบแมพเท่านั้น
		var pos := Vector3(x, y, z)
		var basis := Basis.from_euler(Vector3(0.0, ry, 0.0)).scaled(Vector3.ONE * sc)
		var shade := rng.randf_range(0.90, 1.0)
		mm.set_instance_transform(i, Transform3D(basis, pos))
		mm.set_instance_color(i, Color(shade, shade, shade))
		cloud_list.append({"pos": pos, "ry": ry, "sc": sc, "sp": rng.randf_range(0.3, 1.2)})
	cloud_mmi = MultiMeshInstance3D.new()
	cloud_mmi.multimesh = mm
	cloud_mmi.material_override = mat_vc
	cloud_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cloud_mmi.visible = gfx_quality >= 1
	layer_roots[5].add_child(cloud_mmi)


func _arctic_open_cell(x: int, z: int) -> bool:
	if x < 2 or x >= City.N - 2 or z < 2 or z >= City.N - 2:
		return false
	var ci := city.idx(x, z, 1)
	if city.type[ci] != Defs.NONE:
		return false
	var tr := city.terrain[ci]
	return tr == Defs.T_GRASS or tr == Defs.T_SAND


func _build_arctic_wildlife() -> void:
	for old in [penguin_mmi, bear_mmi]:
		if old != null:
			old.queue_free()
	penguin_mmi = null
	bear_mmi = null
	penguin_list.clear()
	bear_list.clear()
	if city == null or city.region != "arctic":
		return
	var open_cells: Array[Vector2i] = []
	for z in range(2, City.N - 2):
		for x in range(2, City.N - 2):
			if _arctic_open_cell(x, z):
				open_cells.append(Vector2i(x, z))
	if open_cells.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 2027
	var base_y: float = Defs.LAYER_Y[1] + 0.04
	if not mesh_cache.has("penguin_mm"):
		mesh_cache["penguin_mm"] = LP.penguin()
	var p_cnt := mini(28, open_cells.size())
	var pmm := MultiMesh.new()
	pmm.transform_format = MultiMesh.TRANSFORM_3D
	pmm.mesh = mesh_cache["penguin_mm"]
	pmm.instance_count = p_cnt
	for i in p_cnt:
		var c: Vector2i = open_cells[rng.randi() % open_cells.size()]
		var pos := Vector3(c.x + rng.randf_range(0.2, 0.8), base_y, c.y + rng.randf_range(0.2, 0.8))
		var sc := rng.randf_range(0.95, 1.35)
		pmm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * sc), pos))
		penguin_list.append({"pos": pos, "tgt": pos, "wait": rng.randf_range(0.0, 2.5), "yaw": rng.randf() * TAU, "sc": sc, "sp": rng.randf_range(0.45, 0.75), "ph": rng.randf() * TAU})
	penguin_mmi = MultiMeshInstance3D.new()
	penguin_mmi.multimesh = pmm
	penguin_mmi.material_override = mat_vc
	penguin_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	layer_roots[1].add_child(penguin_mmi)
	if not mesh_cache.has("bear_mm"):
		mesh_cache["bear_mm"] = LP.polar_bear()
	var b_cnt := mini(10, open_cells.size())
	var bmm := MultiMesh.new()
	bmm.transform_format = MultiMesh.TRANSFORM_3D
	bmm.mesh = mesh_cache["bear_mm"]
	bmm.instance_count = b_cnt
	for i in b_cnt:
		var c2: Vector2i = open_cells[rng.randi() % open_cells.size()]
		var pos2 := Vector3(c2.x + 0.5, base_y, c2.y + 0.5)
		var sc2 := rng.randf_range(1.15, 1.55)
		bmm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * sc2), pos2))
		bear_list.append({"pos": pos2, "tgt": pos2, "wait": rng.randf_range(0.0, 3.5), "yaw": rng.randf() * TAU, "sc": sc2, "sp": rng.randf_range(0.55, 0.9), "ph": rng.randf() * TAU})
	bear_mmi = MultiMeshInstance3D.new()
	bear_mmi.multimesh = bmm
	bear_mmi.material_override = mat_vc
	bear_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	layer_roots[1].add_child(bear_mmi)


func _step_wildlife_group(list: Array, mmi: MultiMeshInstance3D, delta: float, is_penguin: bool) -> void:
	if mmi == null or list.is_empty():
		return
	var mm := mmi.multimesh
	var base_y: float = Defs.LAYER_Y[1] + 0.04
	for i in list.size():
		var w: Dictionary = list[i]
		var pos: Vector3 = w["pos"]
		var tgt: Vector3 = w["tgt"]
		w["ph"] = float(w["ph"]) + delta * (7.5 if is_penguin else 3.8)
		if float(w["wait"]) > 0.0:
			w["wait"] = float(w["wait"]) - delta
		else:
			var diff := Vector3(tgt.x - pos.x, 0.0, tgt.z - pos.z)
			if diff.length() < 0.15:
				var picked := false
				for _t in 8:
					var nx := clampi(int(pos.x) + randi_range(-6, 6), 2, City.N - 3)
					var nz := clampi(int(pos.z) + randi_range(-6, 6), 2, City.N - 3)
					if _arctic_open_cell(nx, nz):
						w["tgt"] = Vector3(nx + randf_range(0.2, 0.8), base_y, nz + randf_range(0.2, 0.8))
						picked = true
						break
				w["wait"] = randf_range(0.8, 3.2) if not picked else randf_range(0.4, 1.8)
			else:
				var step := diff.normalized() * float(w["sp"]) * delta
				var next_p: Vector3 = tgt if step.length() >= diff.length() else (pos + step)
				var nwx := clampi(int(floor(next_p.x)), 0, City.N - 1)
				var nwz := clampi(int(floor(next_p.z)), 0, City.N - 1)
				if city.type[city.idx(nwx, nwz, 1)] == Defs.CITY_WALL:
					w["tgt"] = pos
					w["wait"] = randf_range(0.5, 1.4)
				else:
					if step.length() >= diff.length():
						w["wait"] = randf_range(0.8, 3.0)
					pos = next_p
					w["pos"] = pos
					var ty := atan2(diff.x, diff.z)
					w["yaw"] = lerp_angle(float(w["yaw"]), ty, minf(1.0, delta * 5.0))
		var moving := float(w["wait"]) <= 0.0 and Vector2(tgt.x - pos.x, tgt.z - pos.z).length() >= 0.15
		var waddle := sin(float(w["ph"])) * (0.18 if is_penguin else 0.04) if moving else 0.0
		var hop := absf(sin(float(w["ph"]))) * (0.04 if is_penguin else 0.015) if moving else 0.0
		var basis := Basis.from_euler(Vector3(0.0, float(w["yaw"]), waddle)).scaled(Vector3.ONE * float(w["sc"]))
		mm.set_instance_transform(i, Transform3D(basis, Vector3(pos.x, base_y + hop, pos.z)))


func _update_arctic_wildlife(delta: float) -> void:
	if city == null or city.region != "arctic" or delta <= 0.0:
		return
	_step_wildlife_group(penguin_list, penguin_mmi, delta, true)
	_step_wildlife_group(bear_list, bear_mmi, delta, false)


func _build_zombies() -> void:
	if zombie_mmi != null:
		zombie_mmi.queue_free()
	zombie_mmi = null
	zombie_list.clear()
	if city == null or city.region != "apocalypse":
		return
	var spots: Array[Vector2i] = []
	for z in range(4, City.N - 4):
		for x in range(4, City.N - 4):
			var ci := city.idx(x, z, 1)
			if city.type[ci] == Defs.NONE and city.terrain[ci] != Defs.T_WATER and city.terrain[ci] != Defs.T_MOUNTAIN:
				if city.ruins.has(ci) or randf() < 0.03:
					spots.append(Vector2i(x, z))
	if spots.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 6661
	var base_y: float = Defs.LAYER_Y[1] + 0.04
	if not mesh_cache.has("zombie_mm"):
		mesh_cache["zombie_mm"] = LP.zombie()
	var z_cnt := mini(45, spots.size())
	var zmm := MultiMesh.new()
	zmm.transform_format = MultiMesh.TRANSFORM_3D
	zmm.mesh = mesh_cache["zombie_mm"]
	zmm.instance_count = z_cnt
	for i in z_cnt:
		var c: Vector2i = spots[rng.randi() % spots.size()]
		var pos := Vector3(c.x + rng.randf_range(0.2, 0.8), base_y, c.y + rng.randf_range(0.2, 0.8))
		var sc := rng.randf_range(0.95, 1.25)
		zmm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * sc), pos))
		zombie_list.append({"pos": pos, "tgt": pos, "wait": rng.randf_range(0.0, 2.0), "yaw": rng.randf() * TAU, "sc": sc, "sp": rng.randf_range(0.35, 0.65), "ph": rng.randf() * TAU})
	zombie_mmi = MultiMeshInstance3D.new()
	zombie_mmi.multimesh = zmm
	zombie_mmi.material_override = mat_vc
	zombie_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	layer_roots[1].add_child(zombie_mmi)


func _update_zombies(delta: float) -> void:
	if city == null or city.region != "apocalypse" or zombie_mmi == null or zombie_list.is_empty() or delta <= 0.0:
		return
	var mm := zombie_mmi.multimesh
	var base_y: float = Defs.LAYER_Y[1] + 0.04
	var is_night := sin(day_t * TAU) < 0.0
	var spd_mult := 1.55 if is_night else 1.0
	var breach_pos := Vector3.ZERO
	var has_breach: bool = city.wall_breach_cell >= 0 and city.lk(city.wall_breach_cell) == 1
	if has_breach:
		breach_pos = _cell_center(city.wall_breach_cell)
	var watchtowers: Array[Vector3] = []
	if is_night:
		for ci in city.occ:
			if city.lk(ci) == 1 and city.type[ci] == Defs.WATCHTOWER:
				watchtowers.append(_cell_center(ci))
	for i in zombie_list.size():
		var w: Dictionary = zombie_list[i]
		if bool(w.get("dead", false)):
			var dp: Vector3 = w["pos"]
			var sc_d := float(w["sc"]) if not bool(w.get("collected", false)) else 0.001
			var dbasis := Basis.from_euler(Vector3(PI * 0.5, float(w["yaw"]), 0.0)).scaled(Vector3.ONE * sc_d)
			mm.set_instance_transform(i, Transform3D(dbasis, Vector3(dp.x, base_y + 0.04, dp.z)))
			continue
		var pos: Vector3 = w["pos"]
		var tgt: Vector3 = w["tgt"]
		w["ph"] = float(w["ph"]) + delta * 5.2
		# หอสังเกตการณ์ส่องไฟไล่ซอมบี้ตอนกลางคืน
		if is_night and not watchtowers.is_empty():
			for wt_p in watchtowers:
				var wdv := Vector2(pos.x - wt_p.x, pos.z - wt_p.z)
				if wdv.length() < 6.0:
					var push_w := wdv.normalized() if wdv.length() > 0.05 else Vector2(1.0, 0.0)
					w["tgt"] = Vector3(clampf(pos.x + push_w.x * 5.0, 3.0, City.N - 4.0), base_y, clampf(pos.z + push_w.y * 5.0, 3.0, City.N - 4.0))
					w["wait"] = 0.0
					break
		if float(w["wait"]) > 0.0:
			w["wait"] = float(w["wait"]) - delta
		else:
			var diff := Vector3(tgt.x - pos.x, 0.0, tgt.z - pos.z)
			if diff.length() < 0.15:
				if has_breach and Vector2(breach_pos.x - pos.x, breach_pos.z - pos.z).length() < 20.0:
					w["tgt"] = Vector3(breach_pos.x + randf_range(-0.4, 0.4), base_y, breach_pos.z + randf_range(-0.4, 0.4))
				else:
					for _t in 6:
						var nx := clampi(int(pos.x) + randi_range(-5, 5), 3, City.N - 4)
						var nz := clampi(int(pos.z) + randi_range(-5, 5), 3, City.N - 4)
						var nci := city.idx(nx, nz, 1)
						if city.terrain[nci] != Defs.T_WATER and city.terrain[nci] != Defs.T_MOUNTAIN and city.type[nci] != Defs.CITY_WALL and not city.in_safe_zone(nci):
							w["tgt"] = Vector3(nx + randf_range(0.2, 0.8), base_y, nz + randf_range(0.2, 0.8))
							break
				w["wait"] = randf_range(0.5, 2.2)
			else:
				var step := diff.normalized() * float(w["sp"]) * spd_mult * delta
				var next_p: Vector3 = tgt if step.length() >= diff.length() else (pos + step)
				var nzx := clampi(int(floor(next_p.x)), 0, City.N - 1)
				var nzz := clampi(int(floor(next_p.z)), 0, City.N - 1)
				if city.type[city.idx(nzx, nzz, 1)] == Defs.CITY_WALL:
					w["tgt"] = pos
					w["wait"] = randf_range(0.4, 1.2)
				else:
					pos = next_p
					if step.length() >= diff.length():
						w["wait"] = randf_range(0.6, 2.0)
					w["pos"] = pos
					w["yaw"] = lerp_angle(float(w["yaw"]), atan2(diff.x, diff.z), minf(1.0, delta * 4.0))
		var sway := sin(float(w["ph"])) * 0.14
		var basis := Basis.from_euler(Vector3(0.0, float(w["yaw"]), sway)).scaled(Vector3.ONE * float(w["sc"]))
		mm.set_instance_transform(i, Transform3D(basis, Vector3(pos.x, base_y, pos.z)))


func _setup_apocalypse_world(sb: bool) -> void:
	for ut in [Defs.CAR_GATE, Defs.SHUTTLEPORT, Defs.MILITARY_CAMP, Defs.SPACEHAB, Defs.SOLARARRAY, Defs.ICEPLANT, Defs.RECYCLE, Defs.WASTEWATER]:
		if not city.unlocked.has(ut):
			city.unlocked.append(ut)
	var saved_money := city.money
	city.money = 999999.0
	# 1) ฐานรอดชีวิตบนดวงจันทร์ (ชั้น 4)
	var cx := City.N / 2
	var cz := City.N / 2
	for x in range(cx - 5, cx + 6):
		city.type[city.idx(x, cz, 4)] = Defs.ROAD
	for z in range(cz - 4, cz + 5):
		city.type[city.idx(cx, z, 4)] = Defs.ROAD
	for p in [Vector2i(cx - 3, cz - 1), Vector2i(cx - 2, cz - 1), Vector2i(cx + 2, cz - 1)]:
		city.type[city.idx(p.x, p.y, 4)] = Defs.SPACEHAB
	city.type[city.idx(cx + 1, cz - 1, 4)] = Defs.SHOP
	city.type[city.idx(cx - 1, cz + 1, 4)] = Defs.ICEPLANT
	city.type[city.idx(cx + 1, cz + 1, 4)] = Defs.RECYCLE
	city.type[city.idx(cx - 2, cz + 1, 4)] = Defs.POLE
	city.type[city.idx(cx + 2, cz + 1, 4)] = Defs.POLE
	city.place_wire([city.idx(cx - 2, cz + 1, 4), city.idx(cx + 2, cz + 1, 4)], 0)
	for x in range(cx - 4, cx + 5):
		city.pipe[city.idx(x, cz, 4)] = 1
	var rim_x := -1
	for x in range(cx, City.N - 2):
		if city._is_dome_rim(city.idx(x, cz, 4)):
			rim_x = x
			break
	if rim_x > 0:
		city.type[city.idx(rim_x, cz, 4)] = Defs.CAR_GATE
		for x in range(cx + 5, rim_x):
			city.type[city.idx(x, cz, 4)] = Defs.ROAD
		for x in range(rim_x + 1, rim_x + 5):
			city.terrain[city.idx(x, cz, 4)] = Defs.T_GRASS
			city.type[city.idx(x, cz, 4)] = Defs.ROAD
		city.terrain[city.idx(rim_x + 2, cz - 1, 4)] = Defs.T_GRASS
		city.terrain[city.idx(rim_x + 3, cz - 1, 4)] = Defs.T_GRASS
		city.type[city.idx(rim_x + 2, cz - 1, 4)] = Defs.SOLARARRAY
		city.type[city.idx(rim_x + 3, cz - 1, 4)] = Defs.SHUTTLEPORT
		city.type[city.idx(rim_x + 2, cz + 1, 4)] = Defs.POLE
	# 2) เมืองร้างบนพื้นดิน (ชั้น 1) พร้อมซากอาคารให้กู้คืน
	var rng := RandomNumberGenerator.new()
	rng.seed = 4040
	var old_bldgs := [Defs.HOUSE, Defs.HOUSE, Defs.SHOP, Defs.POWER, Defs.WATER, Defs.FACTORY, Defs.PARK, Defs.SCHOOL]
	for hub in [Vector2i(28, 32), Vector2i(52, 48), Vector2i(68, 28)]:
		for dx in range(-4, 5):
			var rx := clampi(hub.x + dx, 2, City.N - 3)
			var ri := city.idx(rx, hub.y, 1)
			if city.terrain[ri] != Defs.T_WATER and city.terrain[ri] != Defs.T_MOUNTAIN:
				city.type[ri] = Defs.ROAD
		for dz in range(-4, 5):
			var rz := clampi(hub.y + dz, 2, City.N - 3)
			var ri2 := city.idx(hub.x, rz, 1)
			if city.terrain[ri2] != Defs.T_WATER and city.terrain[ri2] != Defs.T_MOUNTAIN:
				city.type[ri2] = Defs.ROAD
		for dz in range(-3, 4):
			for dx in range(-3, 4):
				if dx == 0 or dz == 0:
					continue
				var ci := city.idx(hub.x + dx, hub.y + dz, 1)
				if city.type[ci] != Defs.NONE or city.terrain[ci] == Defs.T_WATER or city.terrain[ci] == Defs.T_MOUNTAIN:
					continue
				if rng.randf() < 0.65:
					var bt: int = old_bldgs[rng.randi() % old_bldgs.size()]
					if rng.randf() < 0.70:
						city.ruins[ci] = bt
					else:
						city.type[ci] = bt
	city.money = Defs.SANDBOX_MONEY if sb else saved_money
	city._net_dirty = true
	city.sub_rev += 1
	city.fiber_rev += 1


func _update_clouds(delta: float) -> void:
	if layer != 5 or cloud_mmi == null or not cloud_mmi.visible:
		return
	var mm := cloud_mmi.multimesh
	for i in cloud_list.size():
		var c: Dictionary = cloud_list[i]
		var pos: Vector3 = c["pos"]
		pos.x += float(c["sp"]) * delta
		if pos.x > City.N + 55.0:
			pos.x = -55.0
		c["pos"] = pos
		var basis := Basis.from_euler(Vector3(0.0, float(c["ry"]), 0.0)).scaled(Vector3.ONE * float(c["sc"]))
		mm.set_instance_transform(i, Transform3D(basis, pos))


func _rebuild_terrain_chunk(k: int, cx: int, cz: int) -> void:
	var cmap: Dictionary = terrain_chunks[k]
	var key := Vector2i(cx, cz)
	if cmap.has(key):
		var old_n: Node = cmap[key]
		if old_n != null:
			old_n.queue_free()
		cmap.erase(key)
	var x0 := cx * TERRAIN_CHUNK
	var z0 := cz * TERRAIN_CHUNK
	var types := city.type.slice(k * City.NN, (k + 1) * City.NN)
	var mesh := LP.terrain_mesh(_layer_slice(k), types, City.N, k, city.planted.slice(k * City.NN, (k + 1) * City.NN), city.region, x0, z0, x0 + TERRAIN_CHUNK, z0 + TERRAIN_CHUNK)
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
	cmap[key] = mi


func _rebuild_terrain(k: int) -> void:
	if terrain_mi[k] != null:
		(terrain_mi[k] as Node).queue_free()
		terrain_mi[k] = null
	var cmap: Dictionary = terrain_chunks[k]
	for key in cmap:
		var old_n: Node = cmap[key]
		if old_n != null:
			old_n.queue_free()
	cmap.clear()
	var chunks_per_side := (City.N + TERRAIN_CHUNK - 1) / TERRAIN_CHUNK
	for cz in chunks_per_side:
		for cx in chunks_per_side:
			_rebuild_terrain_chunk(k, cx, cz)


func _flush_terrain() -> void:
	if not city.terrain_dirty:
		return
	city.terrain_dirty = false
	var mask: int = city.terrain_dirty_mask
	city.terrain_dirty_mask = 0
	for k in Defs.LAYERS:
		var cmap: Dictionary = city.terrain_dirty_chunks[k]
		if (mask & (1 << k)) != 0:
			if cmap.is_empty():
				_rebuild_terrain(k)
			else:
				for key in cmap:
					var ck: Vector2i = key
					_rebuild_terrain_chunk(k, ck.x, ck.y)
				cmap.clear()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		_save_game(true)


# ---------------------------------------------------------------- ผู้คนและยานพาหนะ
# car = รถยนต์ (ตามปริมาณจราจร), bus = รถบัส (ตามประชากร), truck = รถบรรทุก (ตามโรงงานที่ผลิต),
# ped = คนเดินริมถนน (ตามประชากร), train = รถไฟฟ้าวิ่งบนราง/สถานี
var movers := {
	"car": [], "taxi": [], "suv": [], "sports": [], "tuktuk": [], "songthaew": [], "van": [], "bus": [],
	"truck": [], "semi": [], "police": [], "firetruck": [], "armored": [],
	"train": [], "maglev": [], "pod": [], "hauler": []
}
var mover_mmis := {}   # kind -> MultiMeshInstance3D
var peds := []   # คนเดินไปทำงาน: บ้าน -> ถนน -> ร้าน/โรงงาน ตามเวลา
var mesh_cache := {}
const SPEED := {
	"car": 1.6, "taxi": 1.85, "suv": 1.5, "sports": 2.35, "tuktuk": 1.45, "songthaew": 1.3, "van": 1.35, "bus": 1.2,
	"truck": 1.1, "semi": 0.95, "police": 2.0, "firetruck": 1.75, "armored": 1.25,
	"train": 2.4, "maglev": 5.0, "pod": 2.0, "hauler": 1.3
}
const PED_SPEED := 1.0
const LANE := {
	"car": 0.18, "taxi": 0.18, "suv": 0.18, "sports": 0.18, "tuktuk": 0.18, "songthaew": 0.18, "van": 0.18, "bus": 0.18,
	"truck": 0.18, "semi": 0.18, "police": 0.18, "firetruck": 0.18, "armored": 0.18,
	"train": 0.0, "maglev": 0.0, "pod": 0.08, "hauler": 0.08
}
const LIFT_H := {
	"car": 0.06, "taxi": 0.06, "suv": 0.06, "sports": 0.06, "tuktuk": 0.06, "songthaew": 0.06, "van": 0.06, "bus": 0.06,
	"truck": 0.06, "semi": 0.06, "police": 0.06, "firetruck": 0.06, "armored": 0.06,
	"train": 0.08, "maglev": 0.37, "pod": 0.09, "hauler": 0.06
}


func _mover_mesh(kind: String) -> ArrayMesh:
	var key := kind
	if kind == "car" or kind == "pod" or kind == "suv" or kind == "sports":
		key += str(randi() % 8)
	if not mesh_cache.has(key):
		var col := Color.from_hsv(randf(), 0.55, 0.95)
		match kind:
			"car": mesh_cache[key] = LP.car(col)
			"taxi": mesh_cache[key] = LP.taxi()
			"suv": mesh_cache[key] = LP.suv(Color.from_hsv(randf_range(0.0, 1.0), 0.45, 0.72))
			"sports": mesh_cache[key] = LP.sports(Color.from_hsv(randf_range(0.0, 1.0), 0.78, 0.96))
			"tuktuk": mesh_cache[key] = LP.tuktuk()
			"songthaew": mesh_cache[key] = LP.songthaew()
			"van": mesh_cache[key] = LP.van()
			"bus": mesh_cache[key] = LP.bus()
			"truck": mesh_cache[key] = LP.truck()
			"semi": mesh_cache[key] = LP.semi()
			"police": mesh_cache[key] = LP.police()
			"firetruck": mesh_cache[key] = LP.firetruck()
			"armored": mesh_cache[key] = LP.armored()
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
		movers[kind].clear()
		if mover_mmis.has(kind):
			var old_mmi: MultiMeshInstance3D = mover_mmis[kind]
			if old_mmi != null:
				old_mmi.queue_free()
			mover_mmis.erase(kind)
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
	var trade_n := int(city.stats.get("trade_n", 0))
	var shops_n := 0
	var fire_n := 0
	var safe_n := 0
	var mil_n := 0
	for i in nodes:
		var tt := city.type[i]
		if not city.active[i]:
			continue
		if tt == Defs.SHOP or tt == Defs.MALL or tt == Defs.HOTEL:
			shops_n += 1
		elif tt == Defs.FIRESTATION:
			fire_n += 1
		elif tt == Defs.GOV_CENTER or tt == Defs.COURT or tt == Defs.WARNCENTER:
			safe_n += 1
		elif tt == Defs.MILITARY_CAMP or tt == Defs.COMMAND_HQ or tt == Defs.MISSILE_BASE or tt == Defs.SAM:
			mil_n += 1
	var want := {
		"car": 0, "taxi": 0, "suv": 0, "sports": 0, "tuktuk": 0, "songthaew": 0, "van": 0, "bus": 0,
		"truck": 0, "semi": 0, "police": 0, "firetruck": 0, "armored": 0,
		"train": 0, "maglev": 0, "pod": 0, "hauler": 0
	}
	if not sroads.is_empty():
		want["pod"] = mini(14, 2 + space_pop * 2)
		want["hauler"] = mini(5, space_work * 2)
	if not roads.is_empty():
		want["car"] = mini(26, total / 2)
		want["suv"] = mini(10, total / 4)
		want["taxi"] = mini(8, shops_n + pop / 50)
		want["tuktuk"] = mini(8, 1 + shops_n + pop / 45)
		want["songthaew"] = mini(6, 1 + pop / 50)
		want["sports"] = mini(6, pop / 60)
		want["van"] = mini(8, trade_n + shops_n / 2)
		want["bus"] = mini(5, pop / 40)
		want["truck"] = mini(7, trade_n)
		want["semi"] = mini(5, trade_n / 2)
		want["police"] = mini(4, safe_n + mil_n)
		want["firetruck"] = mini(3, fire_n)
		want["armored"] = mini(4, mil_n)
	if not tracks.is_empty() and city.stats.get("metro_cap", 0.0) > 0.0:
		want["train"] = mini(4, stations / 2)
	if not mtracks.is_empty() and city.stats.get("maglev_cap", 0.0) > 0.0:
		want["maglev"] = mini(3, mstations / 2)
	for kind in movers:
		var list: Array = movers[kind]
		while list.size() > want[kind]:
			list.pop_back()
		var pool: Array = roads
		if kind == "pod" or kind == "hauler":
			pool = sroads
		elif kind == "train":
			pool = tracks
		elif kind == "maglev":
			pool = mtracks
		while list.size() < want[kind] and not pool.is_empty():
			var start: int = pool[randi() % pool.size()]
			list.append({"from": start, "to": start, "prev": -1, "t": 1.0, "lane": LANE[kind], "ph": randf() * TAU, "yaw": 0.0})
		if list.is_empty():
			if mover_mmis.has(kind):
				var emmi: MultiMeshInstance3D = mover_mmis[kind]
				if emmi != null:
					emmi.multimesh.visible_instance_count = 0
			continue
		var mmi: MultiMeshInstance3D = mover_mmis.get(kind, null)
		if mmi == null:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = _mover_mesh(kind)
			mm.instance_count = maxi(list.size(), 1)
			mm.visible_instance_count = 0
			mmi = MultiMeshInstance3D.new()
			mmi.multimesh = mm
			mmi.material_override = mat_vc
			add_child(mmi)
			mover_mmis[kind] = mmi
		elif mmi.multimesh.instance_count < list.size():
			mmi.multimesh.instance_count = list.size()


var horn_cd := 0.0


func _update_movers(delta: float) -> void:
	if delta <= 0.0:
		return
	var sig_ns := fposmod(day_t * DAY_LEN, 10.0) < 5.0
	for kind in movers:
		var list: Array = movers[kind]
		if list.is_empty():
			continue
		var mmi: MultiMeshInstance3D = mover_mmis.get(kind, null)
		if mmi == null:
			continue
		var mm := mmi.multimesh
		var vis_idx := 0
		var i := list.size() - 1
		while i >= 0:
			var m: Dictionary = list[i]
			if not _mv_ok(kind, m["from"]):
				list.remove_at(i)
				i -= 1
				continue
			var spd: float = SPEED[kind]
			if kind != "train" and kind != "maglev":
				var load_f := float(city.traffic[m["to"]]) / Defs.road_cap(city.type[m["to"]])
				spd /= (1.0 + maxf(0.0, load_f - 1.0))
				if kind != "pod" and kind != "hauler":
					spd *= Defs.road_speed(city.type[m["to"]])
				if tpv_active and tpv_mode != "fly" and city.lk(m["from"]) == tpv_layer:
					var pa_m := _cell_center(m["from"])
					var pb_m := _cell_center(m["to"])
					var mpos := pa_m.lerp(pb_m, float(m["t"]))
					var to_p := Vector2(tpv_pos.x - mpos.x, tpv_pos.z - mpos.z)
					var d_p := to_p.length()
					if d_p < 0.85:
						var fwd2 := Vector2(pb_m.x - pa_m.x, pb_m.z - pa_m.z)
						if d_p < 0.45 or (fwd2.length() > 0.01 and to_p.normalized().dot(fwd2.normalized()) > -0.1):
							spd = 0.0
							if horn_cd <= 0.0:
								_play("horn")
								horn_cd = 3.5
				if spd > 0.0 and kind != "pod" and kind != "hauler":
					if float(m["t"]) > 0.72 and float(m["t"]) < 0.92 and _is_crosswalk(m["to"]):
						var pa_s := _cell_center(m["from"])
						var pb_s := _cell_center(m["to"])
						var is_ew := absf(pb_s.x - pa_s.x) > absf(pb_s.z - pa_s.z)
						if is_ew == sig_ns:
							spd = 0.0
			m["t"] = float(m["t"]) + delta * spd
			m["ph"] = float(m["ph"]) + delta * 9.0
			while float(m["t"]) >= 1.0:
				m["t"] = float(m["t"]) - 1.0
				m["prev"] = m["from"]
				m["from"] = m["to"]
				var opts := _mv_nbrs(kind, m["from"])
				var fwd := opts.filter(func(o): return o != m["prev"])
				if not fwd.is_empty():
					opts = fwd
				m["to"] = m["from"] if opts.is_empty() else opts[randi() % opts.size()]
			if not _mv_ok(kind, m["to"]):
				m["to"] = m["from"]
			var lk_from := city.lk(m["from"])
			var show_it: bool = (layer_roots[lk_from] as Node3D).visible
			if show_it and (kind == "train" or kind == "maglev"):   # รถไฟวิ่งใต้ผิว: เห็นเฉพาะตอนเปิดโหมดใต้ผิว หรือเมื่อเข้าสถานีบนพื้น
				var st_t := Defs.STATION if kind == "train" else Defs.MSTATION
				show_it = sub_view or city.type[m["from"]] == st_t or city.type[m["to"]] == st_t
			if show_it and vis_idx < mm.instance_count:
				var a := _cell_center(m["from"]) + Vector3(0, Defs.road_h(city.type[m["from"]]), 0)
				var b := _cell_center(m["to"]) + Vector3(0, Defs.road_h(city.type[m["to"]]), 0)
				var dir := b - a
				dir.y = 0.0
				var sc := 0.82 if lk_from == 3 else 1.0
				var h: float = LIFT_H[kind]
				var pos: Vector3
				var yaw: float = float(m["yaw"])
				if dir.length() > 0.01:
					var lane_v := Vector3(-dir.z, 0, dir.x) * float(m["lane"])
					pos = a.lerp(b, float(m["t"])) + lane_v + Vector3(0, h, 0)
					yaw = atan2(dir.x, dir.z)
					m["yaw"] = yaw
				else:
					pos = a + Vector3(0, h, 0)
				var basis := Basis.from_euler(Vector3(0.0, yaw, 0.0)).scaled(Vector3.ONE * sc)
				mm.set_instance_transform(vis_idx, Transform3D(basis, pos))
				vis_idx += 1
			i -= 1
		mm.visible_instance_count = vis_idx


func _is_workplace(t: int) -> bool:
	return city.is_shopish(t) or city.is_hub(t) or city.is_producer(t) or city.is_tourist(t) or t == Defs.FACTORY


func _road_has_bldg(ci: int) -> bool:
	for nb in city._neighbors(ci, true):
		var nt := city.type[nb]
		if nt != Defs.NONE and not Defs.is_road(nt):
			return true
	return false


# เส้นทางเดินจากบ้านไปร้าน/โรงงานที่ใกล้สุด (เดินตามถนนชั้นเดียวกันที่มีสิ่งปลูกสร้าง ไม่เดินบนทางหลวง/ทางด่วน/ถนนร้าง)
func _commute_path(h: int, work_adj: Dictionary) -> Dictionary:
	var parent := {}
	var q := []
	for nb in city._neighbors(h, true):
		if Defs.road_walkable(city.type[nb]) and _road_has_bldg(nb):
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
			if Defs.road_walkable(city.type[nb]) and _road_has_bldg(nb) and not parent.has(nb):
				parent[nb] = c
				q.append(nb)
	return {}


func _ped_valid(p: Dictionary) -> bool:
	var h: int = p["home"]
	var w: int = p["work"]
	if not city.is_home(city.type[h]) or not city.active[h]:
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
	var has_temple := false
	for i in nodes:
		if not city.active[i]:
			continue
		var t := city.type[i]
		if Defs.INFO.has(t) and str(Defs.INFO[t].get("name", "")) == "วัดไทย":
			has_temple = true
		if city.is_home(t):
			homes.append(i)
		elif _is_workplace(t):
			for nb in city._neighbors(i, true):
				if Defs.road_walkable(city.type[nb]) and not work_adj.has(nb):
					work_adj[nb] = i
	for p in peds.duplicate():
		if not _ped_valid(p):
			p["n"].queue_free()
			peds.erase(p)
	var target := mini(80, int(city.stats.get("pop", 0)) / 2)
	if homes.is_empty() or work_adj.is_empty():
		target = 0
	while peds.size() > target:
		var old = peds.pop_back()
		old["n"].queue_free()
	var per_home := {}
	for p in peds:
		per_home[p["home"]] = per_home.get(p["home"], 0) + 1
	var tries := 0
	while peds.size() < target and tries < 120:
		tries += 1
		var h: int = homes[randi() % homes.size()]
		if per_home.get(h, 0) >= 4:
			continue
		var r := _commute_path(h, work_adj)
		if r.is_empty():
			continue
		var path: Array = r["path"]
		var pts := _build_ped_pts(h, r["work"], path)
		if pts.size() < 2:
			continue
		var mi := _mi()
		var p_var := randi() % 100
		var key := "ped" + str(p_var)
		if city.lk(h) == 4:
			key = "astro" + str(randi() % 6)
		elif city.lk(h) == 1 and has_temple and randf() < 0.20:
			key = "monk"
		if not mesh_cache.has(key):
			mesh_cache[key] = LP.monk() if key == "monk" else (LP.astronaut(Color.from_hsv(randf(), 0.7, 0.95)) if key.begins_with("astro") else LP.person(Color.from_hsv(randf(), 0.55, 0.95), p_var))
		mi.mesh = mesh_cache[key]
		mi.material_override = mat_vc
		mi.scale = Vector3.ONE * (_ped_scale(city.lk(h)) * randf_range(0.88, 1.14))
		mi.visible = true
		layer_roots[city.lk(h)].add_child(mi)
		per_home[h] = per_home.get(h, 0) + 1
		var start_idx := randi() % maxi(1, pts.size() - 1)
		var start_t := randf()
		var pa0: Vector3 = pts[start_idx]
		var pb0: Vector3 = pts[mini(start_idx + 1, pts.size() - 1)]
		mi.position = pa0.lerp(pb0, start_t) + Vector3(0, 0.05, 0)
		peds.append({"n": mi, "home": h, "work": r["work"], "layer": city.lk(h), "path": path, "pts": pts, "i": start_idx, "t": start_t,
			"state": "go", "ph": randf() * TAU,
			"s": randf_range(6.5, 9.5), "e": randf_range(16.5, 19.0)})


func _is_crosswalk(ci: int) -> bool:
	var m := _road_mask(ci)
	var arms := int((m & 1) != 0) + int((m & 2) != 0) + int((m & 4) != 0) + int((m & 8) != 0)
	return arms >= 3


# สร้างจุดเดินบนทางเท้าเท่านั้น (ไม่เดินตัดกลางถนน ยกเว้นตรงทางม้าลายที่ทางแยก)
func _build_ped_pts(h: int, w: int, path: Array) -> Array:
	if path.is_empty():
		return []
	var sw: float = _ped_lane(city.lk(h))
	var pts: Array = []
	var hc := _cell_center(h)
	var r0 := _cell_center(path[0])
	var hd := Vector3(hc.x - r0.x, 0.0, hc.z - r0.z)
	var side_dir := hd.normalized() if hd.length() > 0.01 else Vector3(0, 0, 1)
	# จุดเริ่มหน้าบ้านบนทางเท้าฝั่งเดียวกับบ้าน
	pts.append(r0 + side_dir * sw)
	var cur_off := side_dir * sw
	var wc := _cell_center(w)
	var rlast := _cell_center(path[path.size() - 1])
	var wd := Vector3(wc.x - rlast.x, 0.0, wc.z - rlast.z)
	var end_off := (wd.normalized() if wd.length() > 0.01 else side_dir) * sw
	var crossed := false
	for k in range(path.size() - 1):
		var ci: int = path[k]
		var ni: int = path[k + 1]
		var ca := _cell_center(ci)
		var cb := _cell_center(ni)
		var seg := Vector3(cb.x - ca.x, 0.0, cb.z - ca.z)
		if seg.length() < 0.01:
			continue
		var sdir := seg.normalized()
		# ถ้า cur_off ชี้ไปตามแกนถนน (เช่น เพิ่งออกจากบ้าน) ให้ขยับเข้าทางเท้าด้านข้างถนน (ตั้งฉากกับถนน)
		if absf(cur_off.dot(sdir)) > 0.25:
			var perp := Vector3(-sdir.z, 0.0, sdir.x)
			var sign_p := 1.0 if end_off.dot(perp) >= 0.0 else -1.0
			if not crossed and _is_crosswalk(ci):
				cur_off = perp * (sw * sign_p)
				crossed = true
			else:
				cur_off = perp * (sw * (1.0 if cur_off.dot(perp) >= 0.0 else -1.0))
			pts.append(ca + cur_off)
		# ถ้าอยู่ตรงทางม้าลายแยกไฟแดง และฝั่งปลายทางอยู่คนละด้าน -> ข้ามทางม้าลายตรงนี้เท่านั้น!
		if not crossed and _is_crosswalk(ci) and cur_off.dot(end_off) < -0.05:
			var perp2 := Vector3(-sdir.z, 0.0, sdir.x)
			var target_side := 1.0 if end_off.dot(perp2) >= 0.0 else -1.0
			cur_off = perp2 * (sw * target_side)
			pts.append(ca + cur_off)
			crossed = true
		pts.append(cb + cur_off)
	# ปลายทางบนทางเท้าหน้าร้าน/ที่ทำงาน
	if cur_off.distance_to(end_off) > 0.1 and _is_crosswalk(path[path.size() - 1]):
		pts.append(rlast + end_off)
	elif cur_off.distance_to(end_off) <= 0.1:
		pts.append(rlast + end_off)
	return pts


# ขนาดและแนวเดินของคนตามชั้น: ในท่อ/อุโมงค์ (อวกาศ ใต้น้ำ ใต้ดิน) ต้องตัวเล็กลงและเดินเข้าใกล้กลางทาง
func _ped_scale(k: int) -> float:
	if k == 4:
		return 0.55
	if k == 3:
		return 0.45
	if k == 0:
		return 0.55
	return 0.72


func _ped_lane(k: int) -> float:
	if k == 4 or k == 3:
		return 0.12
	if k == 0:
		return 0.2
	return 0.42


# คนออกจากบ้านตอนเช้า เดินไปทำงาน เข้าไปในอาคาร แล้วเดินกลับตอนเย็น (กลางคืนอยู่บ้าน)
func _update_peds(delta: float) -> void:
	if peds.is_empty() or delta <= 0.0:
		return
	var sig_ns := fposmod(day_t * DAY_LEN, 10.0) < 5.0
	for p in peds:
		var pl: int = p.get("layer", 1)
		if pl != layer and not (layer == 5 and pl == 1):
			continue
		var n: Node3D = p["n"]
		var pts: Array = p["pts"]
		if pts.size() < 2:
			continue
		if p["state"] != "go" and p["state"] != "back":
			p["state"] = "go"
			p["i"] = 0
			p["t"] = 0.0
		n.visible = true
		var step := 1 if p["state"] == "go" else -1
		var ca: Vector3 = pts[p["i"]]
		var cb: Vector3 = pts[p["i"] + step]
		var wait_light := false
		if float(p["t"]) < 0.15 and int(floor(ca.x)) == int(floor(cb.x)) and int(floor(ca.z)) == int(floor(cb.z)) and ca.distance_to(cb) > 0.7:
			var cross_ew := absf(cb.x - ca.x) > absf(cb.z - ca.z)
			if cross_ew != sig_ns:
				wait_light = true
		if not wait_light:
			p["t"] += delta * PED_SPEED
			p["ph"] += delta * 9.0
		while p["t"] >= 1.0:
			p["t"] -= 1.0
			p["i"] += step
			if step == 1 and p["i"] >= pts.size() - 1:
				p["i"] = pts.size() - 1
				p["state"] = "back"
				step = -1
			elif step == -1 and p["i"] <= 0:
				p["i"] = 0
				p["state"] = "go"
				step = 1
		var a: Vector3 = pts[p["i"]]
		var b: Vector3 = pts[p["i"] + step]
		var dir := b - a
		n.position = a.lerp(b, p["t"]) + Vector3(0, 0.05 + absf(sin(p["ph"])) * 0.02, 0)
		if dir.length() > 0.005:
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
	if tpv_active:
		_update_tpv_cam()
		return
	if cam != null:
		cam.fov = 29.0 if iso_cam else 45.0
	BendMat.set_enabled(not iso_cam)
	var pitch_deg := -44.0 if iso_cam else -55.0
	var cam_dist := dist * (1.55 if iso_cam else 1.0)
	var b := Basis.from_euler(Vector3(deg_to_rad(pitch_deg), yaw, 0.0))
	cam.transform = Transform3D(b, focus + b * Vector3(0, 0, cam_dist))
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
	for r in [detail_root, budget_root, menu_page, quest_root, bstat_root]:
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
	if tpv_active:
		_tpv_input(e)
		return
	if _touch_input(e):
		return
	if e is InputEventKey and (e as InputEventKey).pressed:
		var k := (e as InputEventKey).keycode
		if k == KEY_F3 and perf_lbl != null:
			perf_lbl.visible = not perf_lbl.visible
		if k == KEY_F2:
			_toggle_photo_mode()
		if k == KEY_F4:
			_toggle_iso_cam()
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
	var fp: Vector2i = Defs.footprint(cur_tool) if (cur_tool > 0 and cur_tool < 9000) else Vector2i(1, 1)
	cursor.scale = Vector3(float(fp.x), 1.0, float(fp.y))
	cursor.position = Vector3(c.x + 0.5 * float(fp.x) + _layer_off(L), Defs.LAYER_Y[L] + 0.08, c.y + 0.5 * float(fp.y))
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
# ถนน/ตู้ไฟ/ท่อ/ราง ยังลากวางต่อเนื่องได้ ส่วนอาคารอื่นลากเพื่อเลื่อนแผนที่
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
var ruin_mmi: MultiMeshInstance3D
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


func _has_sub_layer(k: int) -> bool:
	return k != 3 and k != 5   # ใต้น้ำ (3) และบรรยากาศ (5) ไม่มีใต้ผิว ทุกอย่างอยู่ชั้นเดียวกัน


func _sub_node_vis(i: int, n: Node3D) -> void:
	var lk := city.lk(i)
	if not _has_sub_layer(lk):
		n.visible = true
		n.position.y = _cell_center(i).y + 0.05
		return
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
		if (key & 3) == 1:
			have = city.rail[ci] != 0
		if not have:
			(snodes[key] as Node).queue_free()
			snodes.erase(key)
	for i in city.rail.size():
		var rv := int(city.rail[i])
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


func _sync_pipe_mm() -> void:
	if pipe_mmi == null or sewer_mmi == null or city == null:
		return
	var px: Array[Transform3D] = []
	var sx: Array[Transform3D] = []
	for i in city.pipe.size():
		var pv := int(city.pipe[i])
		var sv := int(city.sewer[i])
		if pv == 0 and sv == 0:
			continue
		var lk := city.lk(i)
		if lk != layer and not (layer == 5 and lk == 1):
			continue
		var has_sub := _has_sub_layer(lk)
		if has_sub and not sub_view:
			continue
		var pos := _cell_center(i)
		pos.y += 0.05 if not has_sub else (0.14 if city.type[i] != Defs.NONE else 0.0)
		if pv == 1 and _pipe_node(city.pipe, i):
			px.append(Transform3D(Basis.IDENTITY, pos))
		if sv == 1 and _pipe_node(city.sewer, i):
			sx.append(Transform3D(Basis.IDENTITY, pos))
	pipe_mmi.multimesh.instance_count = px.size()
	for k in px.size():
		pipe_mmi.multimesh.set_instance_transform(k, px[k])
	pipe_mmi.visible = px.size() > 0
	sewer_mmi.multimesh.instance_count = sx.size()
	for k in sx.size():
		sewer_mmi.multimesh.set_instance_transform(k, sx[k])
	sewer_mmi.visible = sx.size() > 0


# โหมดมองใต้ผิว: อาคาร (ยกเว้นถนน/สถานี/ตู้) บนชั้นปัจจุบันถูกแทนด้วยกรอบสีโปร่งแสงบนพื้นให้หาจุดต่อสายได้ง่าย
var sub_ghost_nodes := {}
var sub_ghost_mat: BendMat


func _sub_ghost_color(t: int) -> Color:
	if City.POWER_SOURCES.has(t) or t == Defs.POLE:
		return Color(1.0, 0.85, 0.18, 0.62)   # เหลือง = โรงไฟฟ้า/ตู้
	if t == Defs.WATER or t == Defs.DESAL or t == Defs.CLOUDWATER or t == Defs.ICEPLANT:
		return Color(0.24, 0.72, 1.0, 0.62)   # ฟ้า = น้ำ
	if t == Defs.WASTEWATER or t == Defs.LANDFILL or t == Defs.RECYCLE:
		return Color(0.76, 0.50, 0.28, 0.62)   # น้ำตาล = บำบัดน้ำเสีย/ขยะ
	if Defs.INFO.has(t) and Defs.INFO[t].has("comm"):
		return Color(0.84, 0.42, 1.0, 0.62)   # ม่วง = สื่อสาร/เสาสัญญาณ
	return Color(0.88, 0.94, 1.0, 0.30)       # ขาวจาง = อาคารทั่วไป


func _sync_sub_ghosts() -> void:
	for k in sub_ghost_nodes:
		var old_n: Node = sub_ghost_nodes[k]
		if is_instance_valid(old_n):
			old_n.visible = false
	if not sub_view or not _has_sub_layer(layer) or layer_roots.is_empty():
		return
	if sub_ghost_nodes.has(layer) and is_instance_valid(sub_ghost_nodes[layer]):
		(sub_ghost_nodes[layer] as Node).queue_free()
		sub_ghost_nodes.erase(layer)
	if sub_ghost_mat == null:
		sub_ghost_mat = BendMat.make(true, true, true, true, Color(1, 1, 1, 1))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var any := false
	for i in nodes:
		if city.lk(i) != layer:
			continue
		var t := city.type[i]
		if t == Defs.NONE or Defs.is_road(t) or t == Defs.STATION or t == Defs.MSTATION or t == Defs.POLE:
			continue
		var c := _cell_center(i)
		var col := _sub_ghost_color(t)
		var hw := 0.38
		var p0 := Vector3(c.x - hw, 0.16, c.z - hw)
		var p1 := Vector3(c.x + hw, 0.16, c.z - hw)
		var p2 := Vector3(c.x + hw, 0.16, c.z + hw)
		var p3 := Vector3(c.x - hw, 0.16, c.z + hw)
		st.set_color(col)
		st.set_normal(Vector3.UP)
		for q in [p0, p1, p2, p0, p2, p3]:
			st.add_vertex(q)
		# กรอบขอบเข้มรอบฐานอาคารให้สังเกตขอบเขตชัดเจน
		var ec := Color(col.r, col.g, col.b, minf(0.95, col.a + 0.32))
		var b := 0.055
		var edges := [
			[Vector3(c.x - hw, 0.175, c.z - hw), Vector3(c.x + hw, 0.175, c.z - hw), Vector3(c.x + hw, 0.175, c.z - hw + b), Vector3(c.x - hw, 0.175, c.z - hw + b)],
			[Vector3(c.x - hw, 0.175, c.z + hw - b), Vector3(c.x + hw, 0.175, c.z + hw - b), Vector3(c.x + hw, 0.175, c.z + hw), Vector3(c.x - hw, 0.175, c.z + hw)],
			[Vector3(c.x - hw, 0.175, c.z - hw), Vector3(c.x - hw + b, 0.175, c.z - hw), Vector3(c.x - hw + b, 0.175, c.z + hw), Vector3(c.x - hw, 0.175, c.z + hw)],
			[Vector3(c.x + hw - b, 0.175, c.z - hw), Vector3(c.x + hw, 0.175, c.z - hw), Vector3(c.x + hw, 0.175, c.z + hw), Vector3(c.x + hw - b, 0.175, c.z + hw)],
		]
		st.set_color(ec)
		for e in edges:
			for q in [e[0], e[1], e[2], e[0], e[2], e[3]]:
				st.add_vertex(q)
		any = true
	if any:
		var gm := _mi()
		gm.mesh = st.commit()
		gm.material_override = sub_ghost_mat
		gm.position = Vector3(0, Defs.LAYER_Y[layer], 0)
		layer_roots[layer].add_child(gm)
		sub_ghost_nodes[layer] = gm


func _apply_sub_view() -> void:
	if not _has_sub_layer(layer):
		sub_view = false
	for i in nodes:
		var t := city.type[i]
		var hide := sub_view and city.lk(i) == layer and not Defs.is_road(t) and t != Defs.STATION and t != Defs.MSTATION and t != Defs.POLE
		(nodes[i] as Node3D).visible = not hide
	for key in snodes:
		_sub_node_vis(key >> 2, snodes[key])
	if sub_btn != null:
		sub_btn.visible = _has_sub_layer(layer)
		sub_btn.set_pressed_no_signal(sub_view)
	_sync_grid()
	_sync_sub_ghosts()
	_sync_pipe_mm()
	_sync_warnings()
	_sync_hazards()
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
	if not _has_sub_layer(layer):
		_toast(Lang.t("This layer has no sub-surface view (everything sits on the same level).", "โซนนี้อยู่ชั้นเดียวกันทั้งหมด ไม่มีโหมดใต้ผิว"))
		return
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
	if ruin_mmi != null:
		ruin_mmi.visible = false
		ruin_mmi.multimesh.instance_count = 0
	for e in fx_anims:
		if is_instance_valid(e["n"]):
			(e["n"] as Node).queue_free()
	fx_anims.clear()
	for i in circle_nodes:
		circle_nodes[i].queue_free()
	circle_nodes.clear()
	weird_plan = {}
	pending = {}
	fire_nodes.clear()
	flood_nodes.clear()
	flash_a = 0.0
	if flash != null:
		flash.color = Color(1, 1, 1, 0)
	shake_t = 0.0
	if cam != null:
		_update_cam()
	for sk in ["alarm", "quake", "missile", "radar", "intercept"]:
		if sfx.has(sk):
			(sfx[sk] as AudioStreamPlayer).stop()


func _sync_hazards() -> void:
	if ruin_mmi == null:
		var rmm := MultiMesh.new()
		rmm.transform_format = MultiMesh.TRANSFORM_3D
		rmm.mesh = LP.ruin(0)
		ruin_mmi = MultiMeshInstance3D.new()
		ruin_mmi.multimesh = rmm
		ruin_mmi.material_override = mat_vc
		ruin_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(ruin_mmi)
	var rx: Array[Transform3D] = []
	for i in city.ruins:
		var lk := city.lk(i)
		if lk == layer or (layer == 5 and lk == 1):
			var b := Basis.from_euler(Vector3(0.0, float((i * 131) & 3) * (PI * 0.5), 0.0))
			rx.append(Transform3D(b, _cell_center(i)))
	ruin_mmi.multimesh.instance_count = rx.size()
	for k in rx.size():
		ruin_mmi.multimesh.set_instance_transform(k, rx[k])
	ruin_mmi.visible = rx.size() > 0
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
	var i := city.anchor_of(city.idx(c.x, c.y, _eff_layer(c)))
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
			Defs.T_WATER: _toast("แม่น้ำ/ทะเล: สร้างท่าเรือ โซลาร์ กังหันลมนอกชายฝั่ง ท่าประมง ลิฟต์ลงใต้น้ำได้ ถนน/ท่อ/ตู้ไฟ/รางเป็นสะพาน (x3)")
			Defs.T_LAND: _toast("ใต้แผ่นดิน: ชั้นใต้น้ำสร้างได้เฉพาะใต้ผืนน้ำ (ตรงกับทะเล แม่น้ำ ทะเลสาบบนพื้นดิน)")
			Defs.T_MOUNTAIN: _toast("ภูเขา: สร้างไม่ได้ ใช้ปุ่มรื้อปรับพื้นที่ $%d (หรือเจาะใต้ดิน)" % Defs.MOUNTAIN_CLEAR_COST)
			Defs.T_ORE: _toast("แหล่งแร่หายาก: สร้างเหมืองแร่หายากได้ (ส่งออกแพงสุด) ผลึกม่วง/ฟ้าอยู่นอกโดม" if city.lk(i) == 4 else "แหล่งแร่: สร้างเหมืองแร่ได้ (ใต้ดินให้ผลผลิต x1.5)")
			Defs.T_DOME: _toast("เขตโดม: อากาศหายใจได้ สร้างที่อยู่อาศัย ร้านค้า ท่องเที่ยว บริการ ได้ (นอกโดมสร้างไม่ได้)")
			Defs.T_SAND: _toast("ชายหาด: สร้างได้เหมือนที่ว่าง และเป็นที่ตั้งของสิ่งปลูกสร้างริมหาด")
			Defs.T_OIL: _toast("แหล่งน้ำมัน: สร้างแท่นขุดได้ (ไม่หมด มีลิมิตต่อวัน อัปเกรดเพิ่มกำลังผลิตได้ ส่งออก $5/หน่วย ลดดัชนีสิ่งแวดล้อม 4)")
			Defs.T_GAS: _toast("แหล่งก๊าซธรรมชาติ: สร้างแท่นขุดได้ (ไม่หมด มีลิมิตต่อวัน อัปเกรดเพิ่มกำลังผลิตได้ ส่งออก $4.5/หน่วย ลดดัชนี 1.5)")
			Defs.T_SCHOOL: _toast("ฝูงปลาทะเล: สร้างเรือประมงทะเลในรัศมี 3 ช่อง (ต้องมีฝูงปลา 3+ ช่อง)")
			_: _toast("ที่ว่าง (ปลูกต้นไม้ได้ นับเป็นพื้นที่สีเขียว)")
	else:
		_open_bldg_stat(i)
		return


# ---------------------------------------------------------------- สร้างวัตถุ 3D
# วัสดุของถนน: พื้นผิว 0 = ตัวถนน (ย้อมสีตามความหนาแน่นรถ) 1 = ไฟเรืองแสง 2 = กระจกโปร่งใส (ท่อใต้น้ำ)
func _road_mats(mi: MeshInstance3D, bucket: int = 0) -> void:
	mi.material_override = null
	var b := clampi(bucket, 0, road_mats.size() - 1)
	if int(mi.get_meta("rb", -1)) != b and road_mats.size() > 0:
		mi.set_meta("rb", b)
		mi.set_surface_override_material(0, road_mats[b])
	var sc := mi.mesh.get_surface_count()
	if sc > 1:
		mi.set_surface_override_material(1, window_on)
	if sc > 2:
		mi.set_surface_override_material(2, glass_mat)


func _mesh_seed(t: int, i: int) -> int:
	if t == Defs.TRACK or t == Defs.MTRACK:
		return 0
	if t == Defs.CURVE or t == Defs.HIGHWAY or t == Defs.EXPRESSWAY or t == Defs.CAR_GATE:
		return _road_mask(i)
	if t == Defs.CITY_WALL:
		return (city.lk(i) << 4) | _wall_mask(i)
	if t == Defs.ROAD:   # bit0-3 ทิศที่ต่อ bit4-6 ชั้น ส่วนบนใช้สุ่มลวดลาย/โคมไฟ (จำกัด 3 แบบเพื่อแชร์เมช)
		var v := ((city.lx(i) * 131 + city.lz(i) * 17 + city.lk(i) * 7) % 3 + 3) % 3
		return v * 128 + city.lk(i) * 16 + _road_mask(i)
	if t >= Defs.GOV_CENTER and t <= Defs.COMMAND_HQ:
		return ((city.lk(i) & 7) << 16) | 0x80000 | ((city.lx(i) * 131 + city.lz(i) * 17 + t) & 3)
	return ((city.lx(i) * 131 + city.lz(i) * 17 + t + city.lk(i) * 7) & 3) * 1000 + t


func _wall_mask(i: int) -> int:
	var x := city.lx(i)
	var z := city.lz(i)
	var k := city.lk(i)
	var m := 0
	var offs: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
	for d in 4:
		var nx: int = x + offs[d].x
		var nz: int = z + offs[d].y
		if city.inb(nx, nz):
			var nt: int = city.type[city.idx(nx, nz, k)]
			if nt == Defs.CITY_WALL or nt == Defs.WATCHTOWER or nt == Defs.CAR_GATE:
				m |= (1 << d)
	return m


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
	if t == Defs.FOOTPRINT_PART:
		return
	var mi := _mi()
	mi.mesh = LP.build(t, _mesh_seed(t, i), city.lv(i))
	var fp: Vector2i = Defs.footprint(t)
	var has_fp := false
	if fp.x > 1 or fp.y > 1:
		var fnx := city.lx(i) + fp.x - 1
		var fnz := city.lz(i) + fp.y - 1
		if city.inb(fnx, fnz) and city.type[city.idx(fnx, fnz, city.lk(i))] == Defs.FOOTPRINT_PART:
			has_fp = true
	var lv_y := (1.0 + 0.12 * (city.lv(i) - 1)) if (city.lv(i) > 1 and Defs.upgradable(t) and t != Defs.POLE) else 1.0
	if has_fp:
		var m_side := maxi(fp.x, fp.y)
		var y_fac := 0.65 if m_side >= 5 else (0.74 if m_side == 4 else (0.84 if m_side == 3 else 0.92))
		var sy := minf(float(fp.x), float(fp.y)) * y_fac * lv_y
		mi.scale = Vector3(float(fp.x), sy, float(fp.y))
	elif lv_y > 1.0:
		mi.scale = Vector3(1.0, lv_y, 1.0)   # อัปเกรดแล้วตัวอาคารสูงขึ้น
	if t == Defs.CURVE or t == Defs.HIGHWAY or t == Defs.EXPRESSWAY or t == Defs.ROAD:
		mi.set_meta("rm", _road_mask(i))
	if t == Defs.ROAD and (_enclosed(city.lk(i)) or city.lk(i) == 5):
		mi.mesh = _capsule_mesh(_capsule_mask(i), city.lk(i))
		mi.set_meta("cap", _capsule_mask(i))
	mi.material_override = null if Defs.is_road(t) else mat_vc
	mi.position = _cell_center(i) + (Vector3((fp.x - 1) * 0.5, 0.0, (fp.y - 1) * 0.5) if has_fp else Vector3.ZERO)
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


func _sync_warnings() -> void:
	if warn_inner_mmi == null or warn_outer_mmi == null or city == null:
		return
	var xforms: Array[Transform3D] = []
	var cols: Array[Color] = []
	var comm_on := city.is_unlocked(Defs.FIBER)
	for i in nodes:
		var t := city.type[i]
		if not city.is_consumer(t):
			continue
		var lk := city.lk(i)
		if lk != layer and not (layer == 5 and lk == 1):
			continue
		if sub_view and lk == layer:
			continue
		var n: Node3D = nodes[i]
		if not n.visible:
			continue
		var has_road := city.road_ok[i] == 1
		var flags := [
			not has_road,
			has_road and not city.power_ok[i],
			has_road and not city.water_ok[i],
			has_road and not city.waste_ok[i],
			has_road and not city.sewage_ok[i],
			has_road and comm_on and not city.comm_ok[i],
		]
		var base_p := n.position
		for k in 6:
			if flags[k]:
				xforms.append(Transform3D(Basis.IDENTITY, base_p + Vector3(-0.375 + 0.15 * k, 1.22, 0.0)))
				cols.append(WARN_COLORS[k])
	var cnt := xforms.size()
	var wi_mm := warn_inner_mmi.multimesh
	var wo_mm := warn_outer_mmi.multimesh
	wi_mm.instance_count = cnt
	wo_mm.instance_count = cnt
	for k in cnt:
		wi_mm.set_instance_transform(k, xforms[k])
		wi_mm.set_instance_color(k, cols[k])
		wo_mm.set_instance_transform(k, xforms[k])
	warn_inner_mmi.visible = cnt > 0
	warn_outer_mmi.visible = cnt > 0


func _refresh() -> void:
	_drain_quests()
	for i in nodes:
		var lk := city.lk(i)
		if lk != layer and not (layer == 5 and lk == 1):
			continue
		var t := city.type[i]
		var n: Node3D = nodes[i]
		if t == Defs.CITY_WALL:
			var wm := (city.lk(i) << 4) | _wall_mask(i)
			if int(n.get_meta("wm", -1)) != wm:
				n.set_meta("wm", wm)
				(n as MeshInstance3D).mesh = LP.build(t, wm)
		if Defs.is_road(t):
			if t == Defs.CURVE or t == Defs.HIGHWAY or t == Defs.EXPRESSWAY or t == Defs.CAR_GATE:
				var rm := _road_mask(i)
				if int(n.get_meta("rm", -1)) != rm:
					n.set_meta("rm", rm)
					(n as MeshInstance3D).mesh = LP.build(t, rm)
					_road_mats(n as MeshInstance3D)
			if t == Defs.ROAD and not (_enclosed(lk) or lk == 5):
				var rm2 := _road_mask(i)
				if int(n.get_meta("rm", -1)) != rm2:
					n.set_meta("rm", rm2)
					(n as MeshInstance3D).mesh = LP.build(t, _mesh_seed(t, i))
					_road_mats(n as MeshInstance3D)
			if t == Defs.ROAD and (_enclosed(lk) or lk == 5):
				var cm := _capsule_mask(i)
				if int(n.get_meta("cap", -1)) != cm:
					n.set_meta("cap", cm)
					(n as MeshInstance3D).mesh = _capsule_mesh(cm, lk)
					_road_mats(n as MeshInstance3D)
			var f := clampf(float(city.traffic[i]) / Defs.road_cap(t), 0.0, 1.0)
			var rb := clampi(int(round(f * 8.0)), 0, 8)
			if int(n.get_meta("rb", -1)) != rb and road_mats.size() > rb:
				n.set_meta("rb", rb)
				(n as MeshInstance3D).set_surface_override_material(0, road_mats[rb])
		elif city.is_consumer(t):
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
	_sync_warnings()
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
	_update_locks()
	_update_tracker()
	if ins_btn != null:
		ins_btn.text = Lang.t("Insurance: —", "ประกัน: —") if city.sandbox else (Lang.t("Insurance: ", "ประกัน: ") + Defs.INSURANCE[int(s.get("ins", 0))]["name"])
	_update_chips()
	if detail_root != null and detail_root.visible:
		var eco: float = clampf(float(s.get("eco", 0.0)), 0.0, 100.0)
		if eco_bar != null:
			eco_bar.value = eco
			_set_bar_color(eco_bar, Color("#ff6b5e").lerp(Color("#6de39b"), eco / 100.0))
		_refresh_details()
	if budget_root != null and budget_root.visible:
		_refresh_budget()
	toast_panel.visible = msg_t > 0.0
	toast_label.text = msg


func _set_bar_color(bar: ProgressBar, col: Color) -> void:
	UIH.set_bar_color(bar, col)


func _gfx_label() -> String:
	match gfx_quality:
		0: return Lang.t("Graphics: Low", "กราฟิก: ต่ำ")
		1: return Lang.t("Graphics: Med", "กราฟิก: กลาง")
		_: return Lang.t("Graphics: High", "กราฟิก: สูง")


func _load_gfx_cfg() -> void:
	var cf := ConfigFile.new()
	if cf.load(GFX_CFG) == OK:
		gfx_quality = clampi(int(cf.get_value("gfx", "quality", 2)), 0, 2)
	_apply_gfx_quality()


func _save_gfx_cfg() -> void:
	var cf := ConfigFile.new()
	cf.set_value("gfx", "quality", gfx_quality)
	cf.save(GFX_CFG)


func _apply_gfx_quality() -> void:
	var vp := get_viewport()
	if vp != null:
		match gfx_quality:
			0: vp.scaling_3d_scale = 0.75
			1: vp.scaling_3d_scale = 0.88
			_: vp.scaling_3d_scale = 1.0
	if sun != null:
		sun.shadow_enabled = gfx_quality >= 1
	if cloud_mmi != null:
		cloud_mmi.visible = gfx_quality >= 1
	if gfx_btn != null:
		gfx_btn.text = _gfx_label()


func _cycle_gfx_quality() -> void:
	gfx_quality = (gfx_quality + 1) % 3
	_save_gfx_cfg()
	_apply_gfx_quality()
	_play("click")


func _quit_game() -> void:
	_play("click")
	if not in_menu and current_slot >= 1:
		_save_game(true)
	get_tree().quit()


func _fmt_num(n: int) -> String:
	return UIH.fmt_num(n)


func _refresh_details() -> void:
	if det_ui.is_empty():
		return
	var s := city.stats
	var hrs := day_t * 24.0
	var th := Lang.is_th()
	var reg_name: String = Regions.r_name(city.region, th)
	(det_ui["subtitle"] as Label).text = "%s  ·  %02d:%02d" % [reg_name, int(hrs), int(fposmod(hrs, 1.0) * 60.0)]

	# Hero KPI cards
	var inc := int(s.get("income", 0))
	(det_ui["kpi_money"] as Label).text = Lang.t("Unlimited", "ไม่จำกัด") if city.sandbox else ("$" + _fmt_num(int(city.money)))
	var inc_lbl := det_ui["kpi_money_sub"] as Label
	inc_lbl.text = Lang.t("Income %+d/tick", "รายได้ %+d/รอบ") % inc
	inc_lbl.add_theme_color_override("font_color", Color("#6de39b") if inc >= 0 else Color("#ff7a6b"))

	(det_ui["kpi_pop"] as Label).text = _fmt_num(int(s.get("pop", 0)))
	(det_ui["kpi_pop_sub"] as Label).text = Lang.t("Skill: %d", "ทักษะ: %d") % int(s.get("skill", 0.0))

	var sat := clampf(float(s.get("sat", 60.0)), 0.0, 100.0)
	var sat_col := Color("#ff6b5e").lerp(Color("#6de39b"), sat / 100.0)
	var sat_lbl := det_ui["kpi_sat"] as Label
	sat_lbl.text = "%d / 100" % int(sat)
	sat_lbl.add_theme_color_override("font_color", sat_col)
	var sat_bar := det_ui["sat_bar"] as ProgressBar
	sat_bar.value = sat
	_set_bar_color(sat_bar, sat_col)

	var eco := clampf(float(s.get("eco", 0.0)), 0.0, 100.0)
	var eco_col := Color("#ff6b5e").lerp(Color("#6de39b"), eco / 100.0)
	var eco_lbl := det_ui["kpi_eco"] as Label
	eco_lbl.text = "%d / 100" % int(eco)
	eco_lbl.add_theme_color_override("font_color", eco_col)
	(det_ui["kpi_eco_sub"] as Label).text = Lang.t("Clean Energy: %d%%", "พลังงานสะอาด: %d%%") % int(float(s.get("clean", 0.0)) * 100.0)

	# Utilities & traffic bars
	var util_defs := [
		["pw", "pw_dem", "pw_cap", Color("#f2c14e")],
		["wt", "wt_dem", "wt_cap", Color("#4faee8")],
		["ws", "ws_dem", "ws_cap", Color("#a3d165")],
		["sew", "sew_dem", "sew_cap", Color("#c99363")],
	]
	for u in util_defs:
		var dem := int(s.get(u[1], 0))
		var cap := int(s.get(u[2], 0))
		var ratio := (float(dem) / float(max(cap, 1))) * 100.0 if dem > 0 else 0.0
		var bar := det_ui[u[0] + "_bar"] as ProgressBar
		bar.value = clampf(ratio, 0.0, 100.0)
		var over := (cap <= 0 and dem > 0) or dem > cap
		var base_col: Color = u[3]
		_set_bar_color(bar, Color("#ff6b5e") if over else base_col)
		var vlbl := det_ui[u[0] + "_val"] as Label
		vlbl.text = "%d / %d" % [dem, cap]
		vlbl.add_theme_color_override("font_color", Color("#ff8a7e") if over else Color("#eaf1fa"))

	var cong := clampf(float(s.get("cong", 0.0)) * 100.0, 0.0, 100.0)
	var cong_col := Color("#6de39b").lerp(Color("#ff6b5e"), cong / 100.0)
	(det_ui["cong_bar"] as ProgressBar).value = cong
	_set_bar_color(det_ui["cong_bar"] as ProgressBar, cong_col)
	var cong_lbl := det_ui["cong_val"] as Label
	cong_lbl.text = "%d%%" % int(cong)
	cong_lbl.add_theme_color_override("font_color", cong_col)

	# Economy & fiscal
	(det_ui["rev_retail"] as Label).text = "+%s" % _fmt_num(int(s.get("retail", 0)))
	(det_ui["rev_export"] as Label).text = "+%s" % _fmt_num(int(s.get("export", 0)))
	(det_ui["rev_dump"] as Label).text = "+%s" % _fmt_num(int(s.get("dump", 0)))
	(det_ui["rev_tour"] as Label).text = "+%s" % _fmt_num(int(s.get("tourism", 0)))
	var debt_lbl := det_ui["debt_val"] as Label
	debt_lbl.text = "$" + _fmt_num(int(city.debt))
	debt_lbl.add_theme_color_override("font_color", Color("#ff7a6b") if city.debt > 0.0 else Color("#9ab0c7"))
	(det_ui["tax_val"] as Label).text = "%d%% / %d%% / %d%%" % [city.tax_res, city.tax_com, city.tax_ind]
	(det_ui["bud_val"] as Label).text = "%d%% / %d%% / %d%%" % [city.bud_edu, city.bud_safe, city.bud_env]

	# Transit & environment
	(det_ui["tr_metro"] as Label).text = "%d / %d" % [int(s.get("metro", 0)), int(s.get("metro_cap", 0))]
	(det_ui["tr_maglev"] as Label).text = "%d / %d" % [int(s.get("maglev", 0)), int(s.get("maglev_cap", 0))]
	(det_ui["tr_shuttle"] as Label).text = "%d / %d" % [int(s.get("shuttle", 0)), int(s.get("shuttle_cap", 0))]
	var clean_pct := clampf(float(s.get("clean", 0.0)) * 100.0, 0.0, 100.0)
	(det_ui["clean_val"] as Label).text = "%d%%" % int(clean_pct)
	(det_ui["clean_bar"] as ProgressBar).value = clean_pct
	_set_bar_color(det_ui["clean_bar"] as ProgressBar, Color("#52d1a0"))
	(det_ui["eco_row_val"] as Label).text = "%d / 100" % int(eco)

	# Telecom & insurance
	var tc_lines: Array[String] = []
	if int(s.get("towers", 0)) > 0:
		tc_lines.append(Lang.t("Phone Signal: %d%%  (%d subs · %d/%d online)", "สัญญาณโทรศัพท์: %d%%  (สมาชิก %d · %d/%d ออนไลน์)") % [int(float(s.get("signal", 0.0)) * 100.0), int(s.get("subs", 0)), int(s.get("online", 0)), int(s.get("towers", 0))])
		tc_lines.append(Lang.t("Telco Revenue: +%d/tick", "รายได้โทรคมนาคม: +%d/รอบ") % int(s.get("telco_rev", 0)))
	if int(s.get("fiber_n", 0)) > 0:
		tc_lines.append(Lang.t("Comm Modules: %d  ·  Cables: %d", "โมดูลสื่อสาร: %d ตู้  ·  สายใต้ดิน: %d เส้น") % [int(s.get("fiber_n", 0)), int(s.get("wires", 0))])
	if int(s.get("ins", 0)) > 0 and not city.sandbox:
		tc_lines.append(Lang.t("Insurance: %s", "ประกัน: %s") % Defs.INSURANCE[int(s["ins"])]["name"])
		tc_lines.append(Lang.t("Premium: $%d/tick (-%d%%)", "เบี้ยประกัน: $%d/รอบ (ลด %d%%)") % [int(s.get("premium", 0)), int(float(s.get("disc", 0.0)) * 100.0)])
		tc_lines.append(Lang.t("Claims Paid: $%d", "เคลมแล้ว: $%d") % int(s.get("claims", 0)))
		if int(s.get("ins_wait", 0)) > 0:
			tc_lines.append(Lang.t("Waiting Period: %d ticks", "รอประกันมีผล: %d รอบ") % int(s["ins_wait"]))
	var tc_lbl := det_ui["extra_lbl"] as Label
	if tc_lines.is_empty():
		tc_lbl.text = Lang.t("No active telecom towers or insurance plan.", "ยังไม่มีเสาสัญญาณหรือแผนประกันที่ใช้งาน")
		tc_lbl.add_theme_color_override("font_color", Color("#7f94ad"))
	else:
		tc_lbl.text = "\n".join(tc_lines)
		tc_lbl.add_theme_color_override("font_color", Color("#d8e6f5"))

	# Alerts & active effects banner
	var alerts: Array[String] = []
	var fxd: Dictionary = s.get("fx", {})
	for k in fxd:
		alerts.append(Lang.t("✦ %s: %ds left", "✦ %s: เหลือ %d วินาที") % [Defs.WEIRD_FX_NAMES.get(k, k), int(fxd[k]) * int(Defs.TICK_SECONDS)])
	if int(s.get("ruin_n", 0)) > 0:
		alerts.append(Lang.t("▲ Ruins: %d ($%d)", "▲ ซากอาคาร: %d หลัง ($%d)") % [int(s.get("ruin_n", 0)), int(s.get("ruin_cost", 0))])
	if int(s.get("fires", 0)) > 0:
		alerts.append(Lang.t("▲ Fires: %d", "▲ ไฟไหม้: %d จุด") % int(s.get("fires", 0)))
	if int(s.get("floods", 0)) > 0:
		alerts.append(Lang.t("▲ Floods: %d", "▲ น้ำท่วม: %d หลัง") % int(s.get("floods", 0)))
	if int(s.get("spill", 0)) > 0:
		alerts.append(Lang.t("▲ Oil Spills: %d", "▲ น้ำมันรั่ว: %d จุด") % int(s.get("spill", 0)))
	var alert_card := det_ui["alert_card"] as PanelContainer
	alert_card.visible = not alerts.is_empty()
	if not alerts.is_empty():
		(det_ui["alert_lbl"] as Label).text = "   ·   ".join(alerts)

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
		if globe_pivot != null:
			if not globe_dragging:
				globe_yaw = lerp_angle(globe_yaw, globe_target_yaw, minf(1.0, delta * 5.0))
				globe_pitch = lerpf(globe_pitch, globe_target_pitch, minf(1.0, delta * 5.0))
			globe_pivot.rotation = Vector3(globe_pitch, globe_yaw, 0.0)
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
	if flash_a > 0.0 and flash != null:
		flash_a = maxf(0.0, flash_a - delta * 0.9)
		flash.color = Color(flash_col.r, flash_col.g, flash_col.b, flash_a * flash_col.a)
	if shake_t > 0.0:
		shake_t -= delta
		_update_cam()
		cam.position += Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * 0.6 * minf(1.0, shake_t)
		if shake_t <= 0.0:
			_update_cam()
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
	if horn_cd > 0.0:
		horn_cd = maxf(0.0, horn_cd - delta)
	if perf_lbl != null and perf_lbl.visible:
		perf_lbl.text = "FPS %d · DC %d" % [Engine.get_frames_per_second(), Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)]
	if msg_t > 0.0:
		msg_t -= delta
		if msg_t <= 0.0:
			_refresh_text()
	_update_movers(sim_dt)
	_update_shuttles(sim_dt)
	_update_peds(sim_dt)
	if layer == 3:
		_update_fish(sim_dt)
	if layer == 5:
		_update_clouds(sim_dt)
	if layer == 1 or layer == 5:
		_animate_farms(sim_dt)
		_update_arctic_wildlife(sim_dt)
		_update_zombies(sim_dt)
	if layer == 2:
		_animate_hover()
	if tpv_active:
		_update_tpv(delta)
	var ty: float = Defs.LAYER_Y[layer]
	if not tpv_active and absf(focus.y - ty) > 0.005:
		focus.y = lerpf(focus.y, ty, 1.0 - exp(-7.0 * delta))
		_update_cam()
	day_t = fposmod(day_t + sim_dt / DAY_LEN, 1.0)
	_update_daynight()
	_update_weather(delta)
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
		_toast("โซน%s ยังล็อกอยู่: ต้อง%s" % [Defs.ZONE_NAMES[k], city.zone_unlock_text(k)])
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
	_refresh()
	_update_daynight()
	if layer_drawer != null:
		layer_drawer.visible = false
	if layer_toggle_btn != null:
		layer_toggle_btn.text = Lang.layer_name(int(k)) + " ▾"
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
	if cat_drawer != null and (t == Defs.BULLDOZE or t == Defs.PAN):
		cat_drawer.visible = false
	if tool_sc != null:
		tool_sc.visible = (t != Defs.PAN and t != Defs.BULLDOZE)
	if bar_spacer != null and tool_sc != null:
		bar_spacer.visible = not tool_sc.visible
	if cat_toggle_btn != null and cat_toggle_btn.has_meta("nl"):
		var ltxt := Lang.t("Bulldoze", "รื้อ") if t == Defs.BULLDOZE else (Lang.cat_name(CATEGORIES[cur_cat][0]) if (cur_cat >= 0 and cur_cat < CATEGORIES.size()) else Lang.t("Build", "ก่อสร้าง"))
		(cat_toggle_btn.get_meta("nl") as Label).text = ltxt
	if (Defs.is_sub(t) or _is_wire(t)) and not sub_view and _has_sub_layer(layer):   # วางท่อ/ราง/สายใต้ดิน: เปิดโหมดมองใต้ผิวให้เอง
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
	["ขนส่ง", [Defs.LANE, Defs.CURVE, Defs.HIGHWAY, Defs.EXPRESSWAY, Defs.CAR_GATE, Defs.LIFT, Defs.STATION, Defs.TRACK, Defs.MSTATION, Defs.MTRACK, Defs.SHUTTLEPORT]],
	["บริการ", [Defs.FIRESTATION, Defs.WARNCENTER, Defs.SCHOOL, Defs.UNIVERSITY]],
	["ราชการ", [Defs.MAYOR_HOUSE, Defs.GOV_CENTER, Defs.COURT, Defs.MINISTRY, Defs.PARLIAMENT, Defs.PM_OFFICE]],
	["ผลิต/ค้าขาย", [Defs.LUMBER, Defs.FISHERY, Defs.MINE, Defs.FARM, Defs.SEAFARM, Defs.DEEPFISH, Defs.OILRIG, Defs.GASRIG, Defs.ASTEROIDMINE, Defs.FACTORY, Defs.EXPORT, Defs.PORT, Defs.AIRFIELD, Defs.AIRPORT, Defs.LAUNCHPAD]],
	["การทูต/ทหาร", [Defs.EMBASSY, Defs.RADAR, Defs.SAM, Defs.MILITARY_CAMP, Defs.COMMAND_HQ, Defs.MISSILE_BASE, Defs.WATCHTOWER, Defs.CITY_WALL]],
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
	if cat_drawer != null:
		cat_drawer.visible = false
	if tool_sc != null:
		tool_sc.visible = true
	if bar_spacer != null:
		bar_spacer.visible = false
	if cat_toggle_btn != null and ci >= 0 and ci < CATEGORIES.size():
		if cat_toggle_btn.has_meta("nl"):
			(cat_toggle_btn.get_meta("nl") as Label).text = Lang.cat_name(CATEGORIES[ci][0])
		else:
			cat_toggle_btn.text = Lang.cat_name(CATEGORIES[ci][0])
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
	if cat_toggle_btn != null and cur_cat >= 0 and cur_cat < CATEGORIES.size():
		if cat_toggle_btn.has_meta("nl"):
			(cat_toggle_btn.get_meta("nl") as Label).text = Lang.cat_name(CATEGORIES[cur_cat][0])
		else:
			cat_toggle_btn.text = Lang.cat_name(CATEGORIES[cur_cat][0])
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
			"build":
				# Hammer handle (diagonal)
				var bh0 := o + Vector2(0.20, 0.80) * s
				var bh1 := o + Vector2(0.62, 0.38) * s
				draw_line(bh0, bh1, col, s * 0.13, true)
				draw_circle(bh0, s * 0.065, col)
				# Hammer head (angled bar)
				draw_colored_polygon(_pts(o, s, [[0.44, 0.24], [0.58, 0.10], [0.88, 0.40], [0.74, 0.54]]), col)
				draw_colored_polygon(_pts(o, s, [[0.46, 0.22], [0.56, 0.12], [0.72, 0.28], [0.62, 0.38]]), col.lightened(0.22))
			"pan":
				var lc := o + Vector2(0.42, 0.42) * s
				var lr := s * 0.25
				draw_circle(lc, lr, Color(col.r, col.g, col.b, 0.16))
				draw_arc(lc, lr, 0.0, TAU, 32, col, s * 0.09, true)
				draw_arc(lc, lr * 0.60, PI * 1.1, PI * 1.55, 10, Color(1, 1, 1, 0.45), s * 0.045, true)
				var h0 := o + Vector2(0.60, 0.60) * s
				var h1 := o + Vector2(0.84, 0.84) * s
				draw_line(h0, h1, col, s * 0.11, true)
				draw_circle(h1, s * 0.055, col)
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
	var w_str: String = str(s.get("weather", "clear"))
	var w_ico := " 🌧️" if w_str == "rain" else (" ❄️" if w_str == "snow" else (" 🌪️" if w_str == "sandstorm" else " ☀️"))
	var extra_hud := ""
	if city.region == "apocalypse":
		extra_hud += " · กู้ %d%%" % int(float(s.get("apoc_pct", 0.0)))
	if bool(s.get("thai_combo", false)):
		extra_hud += " · 🇹🇭+25%"
	_chip("time", "%02d:%02d%s%s%s" % [int(hrs), int(fposmod(hrs, 1.0) * 60.0), t_sfx, w_ico, extra_hud])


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
	modal_pcs.append([pc, w, h])
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	pc.add_child(v)
	return [root, v]


func _set_scroll_passthrough(n: Node) -> void:
	if n == null or not is_instance_valid(n):
		return
	if n is BaseButton or n is Slider or n is LineEdit or n is ScrollBar:
		return
	if n is Label or n is ProgressBar or n is ColorRect or n is TextureRect:
		(n as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	elif n is Control:
		(n as Control).mouse_filter = Control.MOUSE_FILTER_PASS
	for ch in n.get_children():
		_set_scroll_passthrough(ch)


func _show_modal(root: Control) -> void:
	_play("click")
	_scale_fonts_in(root, modal_font_scale)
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
var perf_lbl: Label
var perf_btn: Button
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
	var mv := _make_modal(960.0, 660.0)
	budget_root = mv[0]
	var v: VBoxContainer = mv[1]
	v.add_theme_constant_override("separation", 10)
	var title := Label.new()
	title.text = Lang.t("Budget & Taxes", "งบประมาณและภาษี")
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", Color("#ffd98a"))
	v.add_child(title)

	var sc := ScrollContainer.new()
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	sc.follow_focus = false
	v.add_child(sc)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12)
	sc.add_child(body)

	# --- 1. Top KPI strip (Net, Satisfaction, Debt) ---
	var kpi_row := HBoxContainer.new()
	kpi_row.add_theme_constant_override("separation", 10)
	body.add_child(kpi_row)
	var make_kpi_card := func(cap_txt: String, accent: Color, key: String, with_bar: bool = false) -> void:
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", _det_card_box(Color(0.14, 0.18, 0.25, 0.96), accent, 3))
		kpi_row.add_child(card)
		var kv := VBoxContainer.new()
		kv.add_theme_constant_override("separation", 4)
		card.add_child(kv)
		var cap := Label.new()
		cap.text = cap_txt
		cap.add_theme_font_size_override("font_size", 14)
		cap.add_theme_color_override("font_color", Color("#9ab0c7"))
		kv.add_child(cap)
		var val := Label.new()
		val.text = "-"
		val.add_theme_font_size_override("font_size", 23)
		val.add_theme_color_override("font_color", accent)
		kv.add_child(val)
		budget_vals[key] = val
		if with_bar:
			var bar := _det_make_bar(8.0)
			kv.add_child(bar)
			budget_vals[key + "_bar"] = bar
		else:
			var sub := Label.new()
			sub.text = ""
			sub.add_theme_font_size_override("font_size", 13)
			sub.add_theme_color_override("font_color", Color("#8fa6bf"))
			kv.add_child(sub)
			budget_vals[key + "_sub"] = sub
	make_kpi_card.call(Lang.t("Net / tick", "สุทธิต่อรอบ"), Color("#6de39b"), "kpi_net")
	make_kpi_card.call(Lang.t("Satisfaction", "ความพึงพอใจ"), Color("#7fd6cf"), "kpi_sat", true)
	make_kpi_card.call(Lang.t("Debt / Limit", "เงินกู้ / เพดาน"), Color("#ffd98a"), "kpi_debt")

	# --- 2. Tax & Budget Adjustment Cards ---
	var make_adj_card := func(hdr_txt: String, accent: Color, keys: Array) -> void:
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", _det_card_box(Color(0.12, 0.16, 0.22, 0.95), accent, 3))
		body.add_child(card)
		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 10)
		card.add_child(cv)
		var hdr := Label.new()
		hdr.text = hdr_txt
		hdr.add_theme_font_size_override("font_size", 18)
		hdr.add_theme_color_override("font_color", accent)
		cv.add_child(hdr)
		var names_en := {
			"tax_res": "Residential Tax",
			"tax_com": "Commercial / Tourism Tax",
			"tax_ind": "Industrial / Export Tax",
			"bud_edu": "Education Budget",
			"bud_safe": "Safety Budget",
			"bud_env": "Environment Budget",
		}
		for r in BUDGET_ROWS:
			if not keys.has(str(r[0])):
				continue
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 10)
			var nm := Label.new()
			nm.text = Lang.t(str(names_en.get(str(r[0]), str(r[1]))), str(r[1]))
			nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			nm.add_theme_font_size_override("font_size", 18)
			nm.add_theme_color_override("font_color", Color("#eaf1fa"))
			row.add_child(nm)
			var minus := _big_button("−", Vector2(54, 42), 24)
			minus.pressed.connect(_adjust_budget.bind(r[0], -int(r[2]), int(r[3]), int(r[4])))
			row.add_child(minus)
			var val := Label.new()
			val.custom_minimum_size = Vector2(74, 0)
			val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			val.add_theme_font_size_override("font_size", 20)
			val.add_theme_color_override("font_color", accent)
			row.add_child(val)
			budget_vals[r[0]] = val
			var plus := _big_button("+", Vector2(54, 42), 24)
			plus.pressed.connect(_adjust_budget.bind(r[0], int(r[2]), int(r[3]), int(r[4])))
			row.add_child(plus)
			cv.add_child(row)
	make_adj_card.call(Lang.t("Tax Rates", "อัตราภาษี"), Color("#ffd98a"), ["tax_res", "tax_com", "tax_ind"])
	make_adj_card.call(Lang.t("Department Budgets", "งบประมาณรายหมวด"), Color("#7fd6cf"), ["bud_edu", "bud_safe", "bud_env"])

	# --- 3. Loan Card ---
	var loan_card := PanelContainer.new()
	loan_card.add_theme_stylebox_override("panel", UIH.hud_box(Color(0.12, 0.16, 0.22, 0.95), Color(0.32, 0.42, 0.56, 0.65), 1, 10, 14, 10))
	body.add_child(loan_card)
	var loan_hb := HBoxContainer.new()
	loan_hb.add_theme_constant_override("separation", 10)
	loan_card.add_child(loan_hb)
	var b1 := _big_button(Lang.t("Borrow +$%d", "กู้ +$%d") % Defs.LOAN_STEP, Vector2(0, 48), 19)
	b1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UIH.style_btn(b1, Color("#6de39b"), 8, 12, 6)
	b1.pressed.connect(_do_loan.bind(true))
	var b2 := _big_button(Lang.t("Repay $%d", "คืน $%d") % Defs.LOAN_STEP, Vector2(0, 48), 19)
	b2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UIH.style_btn(b2, Color("#ffd98a"), 8, 12, 6)
	b2.pressed.connect(_do_loan.bind(false))
	loan_hb.add_child(b1)
	loan_hb.add_child(b2)

	# --- 4. Revenue & Expense Breakdown Cards ---
	var make_kv_card := func(hdr_txt: String, accent: Color, items: Array) -> void:
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", _det_card_box(Color(0.12, 0.16, 0.22, 0.94), accent, 3))
		body.add_child(card)
		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 6)
		card.add_child(cv)
		var hdr := Label.new()
		hdr.text = hdr_txt
		hdr.add_theme_font_size_override("font_size", 18)
		hdr.add_theme_color_override("font_color", accent)
		cv.add_child(hdr)
		for it in items:
			var rh := HBoxContainer.new()
			var lk_lbl := Label.new()
			lk_lbl.text = str(it[1])
			lk_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			lk_lbl.add_theme_font_size_override("font_size", 16)
			lk_lbl.add_theme_color_override("font_color", Color("#b8cbe0"))
			rh.add_child(lk_lbl)
			var rv := Label.new()
			rv.text = "0"
			rv.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			rv.add_theme_font_size_override("font_size", 16)
			rv.add_theme_color_override("font_color", accent)
			rh.add_child(rv)
			budget_vals[str(it[0])] = rv
			cv.add_child(rh)
	make_kv_card.call(Lang.t("Revenue / tick", "รายรับต่อรอบ"), Color("#6de39b"), [
		["rev_res", Lang.t("Residential Tax", "ภาษีที่อยู่อาศัย")],
		["rev_com", Lang.t("Commercial Tax", "ภาษีการค้า")],
		["rev_ind", Lang.t("Industrial Tax", "ภาษีอุตสาหกรรม")],
		["rev_fare", Lang.t("Transit Fares", "ค่าโดยสารขนส่ง")],
	])
	make_kv_card.call(Lang.t("Expenses / tick", "รายจ่ายต่อรอบ"), Color("#ff8a7e"), [
		["exp_upk", Lang.t("Building Upkeep", "บำรุงอาคาร")],
		["exp_ins", Lang.t("Insurance / Fines", "ประกัน / ค่าปรับ")],
		["exp_edu", Lang.t("Education Budget", "งบการศึกษา")],
		["exp_safe", Lang.t("Safety Budget", "งบความปลอดภัย")],
		["exp_env", Lang.t("Environment Budget", "งบสิ่งแวดล้อม")],
		["exp_int", Lang.t("Loan Interest", "ดอกเบี้ยเงินกู้")],
	])

	var hint := Label.new()
	hint.text = Lang.t("Tip: Business tax over ~14% lowers revenue · High residential tax lowers satisfaction · Safety cuts disaster damage · Education & Environment boost skill & eco.", "คำแนะนำ: ภาษีธุรกิจเกิน ~14% รายได้จะลดลง · ภาษีที่อยู่อาศัยสูงทำให้ไม่พอใจ · งบความปลอดภัยลดความเสียหายภัยพิบัติ · การศึกษาและสิ่งแวดล้อมเพิ่มทักษะและพื้นที่สีเขียว")
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_font_size_override("font_size", 15)
	hint.add_theme_color_override("font_color", Color("#8fa6bf"))
	body.add_child(hint)
	_set_scroll_passthrough(body)

	var close := _big_button(Lang.t("Close", "ปิด"), Vector2(0, 50), 22)
	close.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UIH.style_btn(close, Color("#7fd6cf"), 8, 12, 6)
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
	if budget_root == null or budget_vals.is_empty():
		return
	for r in BUDGET_ROWS:
		budget_vals[r[0]].text = "%d%%" % int(city.get(r[0]))
	var s := city.stats
	var inc := int(s.get("income", 0))
	var net_lbl := budget_vals["kpi_net"] as Label
	net_lbl.text = "%+d" % inc
	net_lbl.add_theme_color_override("font_color", Color("#6de39b") if inc >= 0 else Color("#ff7a6b"))
	(budget_vals["kpi_net_sub"] as Label).text = Lang.t("Treasury: $%s", "คลัง: $%s") % _fmt_num(int(city.money))

	var sat := clampf(float(s.get("sat", 60.0)), 0.0, 100.0)
	var mood := Lang.t("Happy", "มีความสุข") if sat >= 75.0 else (Lang.t("Content", "พอใจ") if sat >= 50.0 else (Lang.t("Unhappy", "ไม่พอใจ") if sat >= 30.0 else Lang.t("Protesting", "ประท้วง")))
	var sat_col := Color("#ff6b5e").lerp(Color("#6de39b"), sat / 100.0)
	var sat_lbl := budget_vals["kpi_sat"] as Label
	sat_lbl.text = "%d (%s)" % [int(sat), mood]
	sat_lbl.add_theme_color_override("font_color", sat_col)
	var sbar := budget_vals["kpi_sat_bar"] as ProgressBar
	sbar.value = sat
	_set_bar_color(sbar, sat_col)

	(budget_vals["kpi_debt"] as Label).text = "$" + _fmt_num(int(city.debt))
	(budget_vals["kpi_debt_sub"] as Label).text = Lang.t("Limit: $%s", "เพดาน: $%s") % _fmt_num(int(s.get("debt_max", 0)))

	(budget_vals["rev_res"] as Label).text = "+%s" % _fmt_num(int(s.get("res_rev", 0)))
	(budget_vals["rev_com"] as Label).text = "+%s" % _fmt_num(int(s.get("com_rev", 0)))
	(budget_vals["rev_ind"] as Label).text = "+%s" % _fmt_num(int(s.get("ind_rev", 0)))
	(budget_vals["rev_fare"] as Label).text = "+%s" % _fmt_num(int(s.get("fare", 0)))

	(budget_vals["exp_upk"] as Label).text = "-%s" % _fmt_num(int(s.get("upkeep", 0)))
	(budget_vals["exp_ins"] as Label).text = "-%s" % _fmt_num(int(float(s.get("premium", 0)) + float(s.get("fine", 0))))
	(budget_vals["exp_edu"] as Label).text = "-%s" % _fmt_num(int(s.get("exp_edu", 0)))
	(budget_vals["exp_safe"] as Label).text = "-%s" % _fmt_num(int(s.get("exp_safe", 0)))
	(budget_vals["exp_env"] as Label).text = "-%s" % _fmt_num(int(s.get("exp_env", 0)))
	(budget_vals["exp_int"] as Label).text = "-%s" % _fmt_num(int(s.get("interest", 0)))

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
		if b.has_meta("prow"):
			var pic_vis: bool = b.has_meta("pic") and (b.get_meta("pic") as Control).visible
			(b.get_meta("prow") as Control).visible = (price_t != "") or pic_vis
	else:
		b.text = name_t + "\n" + price_t


func _tool_button(t: int, name_t: String, price_t: String, kind: String, group: ButtonGroup) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(142, 138)
	b.toggle_mode = true
	b.button_group = group
	b.pressed.connect(_set_tool.bind(t))
	UIH.style_btn(b, Color("#ffd98a"), 10, 6, 4)
	var sb := UIH.hud_box(Color(0.16, 0.38, 0.32, 0.96), Color("#ffd98a"), 3, 10, 6, 4)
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
		ic.custom_minimum_size = Vector2(58, 58)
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
	prow.visible = (price_t != "")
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
	b.set_meta("prow", prow)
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


func _det_card_box(bg: Color, border: Color, top_border: int = 0) -> StyleBoxFlat:
	return UIH.card_box(bg, border, top_border)


func _det_make_bar(h: float = 10.0) -> ProgressBar:
	return UIH.make_bar(h)


func _det_kv_row(parent: VBoxContainer, label_txt: String, val_key: String, val_col: Color = Color("#eaf1fa")) -> void:
	var hb := HBoxContainer.new()
	parent.add_child(hb)
	var k := Label.new()
	k.text = label_txt
	k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	k.add_theme_font_size_override("font_size", 17)
	k.add_theme_color_override("font_color", Color("#a9bdd4"))
	hb.add_child(k)
	var val := Label.new()
	val.text = "-"
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	val.add_theme_font_size_override("font_size", 17)
	val.add_theme_color_override("font_color", val_col)
	hb.add_child(val)
	det_ui[val_key] = val


func _det_bar_row(parent: VBoxContainer, label_txt: String, key: String) -> void:
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 3)
	parent.add_child(vb)
	var hb := HBoxContainer.new()
	vb.add_child(hb)
	var k := Label.new()
	k.text = label_txt
	k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	k.add_theme_font_size_override("font_size", 16)
	k.add_theme_color_override("font_color", Color("#a9bdd4"))
	hb.add_child(k)
	var val := Label.new()
	val.text = "0 / 0"
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	val.add_theme_font_size_override("font_size", 16)
	val.add_theme_color_override("font_color", Color("#eaf1fa"))
	hb.add_child(val)
	var bar := _det_make_bar(9.0)
	vb.add_child(bar)
	det_ui[key + "_val"] = val
	det_ui[key + "_bar"] = bar


func _det_section_card(parent: GridContainer, title_txt: String, accent: Color) -> VBoxContainer:
	var pc := PanelContainer.new()
	pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pc.add_theme_stylebox_override("panel", _det_card_box(Color(0.13, 0.17, 0.23, 0.94), Color(0.28, 0.36, 0.47, 0.65)))
	parent.add_child(pc)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 7)
	pc.add_child(vb)
	var hdr := Label.new()
	hdr.text = title_txt
	hdr.add_theme_font_size_override("font_size", 18)
	hdr.add_theme_color_override("font_color", accent)
	vb.add_child(hdr)
	var sep := ColorRect.new()
	sep.color = Color(accent.r, accent.g, accent.b, 0.28)
	sep.custom_minimum_size = Vector2(0, 2)
	vb.add_child(sep)
	return vb


func _build_details() -> void:
	det_ui.clear()
	var mv := _make_modal(960.0, 650.0)
	detail_root = mv[0]
	var v: VBoxContainer = mv[1]
	v.add_theme_constant_override("separation", 10)

	# Header bar
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	v.add_child(header)
	var title_vb := VBoxContainer.new()
	title_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_vb.add_theme_constant_override("separation", 1)
	header.add_child(title_vb)
	var title := Label.new()
	title.text = Lang.t("City Details", "รายละเอียดเมือง")
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", Color("#ffd98a"))
	title_vb.add_child(title)
	var subtitle := Label.new()
	subtitle.text = "Coastal  ·  00:00"
	subtitle.add_theme_font_size_override("font_size", 15)
	subtitle.add_theme_color_override("font_color", Color("#9ab0c7"))
	title_vb.add_child(subtitle)
	det_ui["subtitle"] = subtitle
	var bud_btn := _big_button(Lang.t("Budget / Tax", "งบประมาณ / ภาษี"), Vector2(180, 46), 18)
	bud_btn.pressed.connect(func() -> void:
		_hide_modal(detail_root)
		_open_budget()
	)
	header.add_child(bud_btn)

	# Scrollable dashboard body
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(0, 0)
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	sc.follow_focus = false
	v.add_child(sc)
	var inner := VBoxContainer.new()
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner.custom_minimum_size = Vector2(0, 0)
	inner.add_theme_constant_override("separation", 12)
	sc.add_child(inner)

	# Active alerts banner (visible only when needed)
	var alert_card := PanelContainer.new()
	alert_card.visible = false
	alert_card.add_theme_stylebox_override("panel", _det_card_box(Color(0.28, 0.13, 0.14, 0.94), Color("#ff6b5e"), 3))
	inner.add_child(alert_card)
	var alert_lbl := Label.new()
	alert_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	alert_lbl.add_theme_font_size_override("font_size", 16)
	alert_lbl.add_theme_color_override("font_color", Color("#ffd5cf"))
	alert_card.add_child(alert_lbl)
	det_ui["alert_card"] = alert_card
	det_ui["alert_lbl"] = alert_lbl

	# Row 1: 4 Hero KPI cards
	var kpi_row := HBoxContainer.new()
	kpi_row.add_theme_constant_override("separation", 10)
	inner.add_child(kpi_row)

	var make_kpi := func(cap_txt: String, accent: Color, val_key: String, sub_key: String, with_bar: String = "") -> void:
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", _det_card_box(Color(0.14, 0.18, 0.25, 0.96), accent, 3))
		kpi_row.add_child(card)
		var kv := VBoxContainer.new()
		kv.add_theme_constant_override("separation", 4)
		card.add_child(kv)
		var cap := Label.new()
		cap.text = cap_txt
		cap.add_theme_font_size_override("font_size", 14)
		cap.add_theme_color_override("font_color", Color("#9ab0c7"))
		kv.add_child(cap)
		var vlbl := Label.new()
		vlbl.text = "-"
		vlbl.add_theme_font_size_override("font_size", 24)
		vlbl.add_theme_color_override("font_color", accent)
		kv.add_child(vlbl)
		det_ui[val_key] = vlbl
		if with_bar != "":
			var bar := _det_make_bar(8.0)
			kv.add_child(bar)
			det_ui[with_bar] = bar
		else:
			var sub := Label.new()
			sub.text = ""
			sub.add_theme_font_size_override("font_size", 13)
			sub.add_theme_color_override("font_color", Color("#8fa6bf"))
			kv.add_child(sub)
			det_ui[sub_key] = sub

	make_kpi.call(Lang.t("Treasury", "คลังเงิน"), Color("#ffd98a"), "kpi_money", "kpi_money_sub")
	make_kpi.call(Lang.t("Population", "ประชากร"), Color("#7fd6cf"), "kpi_pop", "kpi_pop_sub")
	make_kpi.call(Lang.t("Satisfaction", "ความพึงพอใจ"), Color("#6de39b"), "kpi_sat", "", "sat_bar")
	make_kpi.call(Lang.t("Eco Index", "ดัชนีสิ่งแวดล้อม"), Color("#70e07f"), "kpi_eco", "kpi_eco_sub")

	# Row 2: 2x2 Section Cards
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	inner.add_child(grid)

	# Card 1: Utilities & Traffic
	var c_util := _det_section_card(grid, Lang.t("Utilities & Traffic", "สาธารณูปโภคและการจราจร"), Color("#ffd98a"))
	_det_bar_row(c_util, Lang.t("Power", "ไฟฟ้า"), "pw")
	_det_bar_row(c_util, Lang.t("Water", "น้ำประปา"), "wt")
	_det_bar_row(c_util, Lang.t("Waste", "ขยะ"), "ws")
	_det_bar_row(c_util, Lang.t("Sewage", "น้ำเสีย"), "sew")
	_det_bar_row(c_util, Lang.t("Congestion", "รถติด"), "cong")

	# Card 2: Revenue & Fiscal
	var c_eco := _det_section_card(grid, Lang.t("Revenue & Fiscal", "รายได้และการคลัง"), Color("#6de39b"))
	_det_kv_row(c_eco, Lang.t("Retail Income", "รายได้ค้าปลีก"), "rev_retail", Color("#6de39b"))
	_det_kv_row(c_eco, Lang.t("Export Income", "รายได้ส่งออก"), "rev_export", Color("#6de39b"))
	_det_kv_row(c_eco, Lang.t("Wholesale Income", "รายได้ขายส่ง"), "rev_dump", Color("#6de39b"))
	_det_kv_row(c_eco, Lang.t("Tourism Income", "รายได้ท่องเที่ยว"), "rev_tour", Color("#6de39b"))
	_det_kv_row(c_eco, Lang.t("Debt", "เงินกู้ค้างชำระ"), "debt_val", Color("#ff7a6b"))
	_det_kv_row(c_eco, Lang.t("Tax (Res/Com/Ind)", "ภาษี (บ้าน/ค้า/โรงงาน)"), "tax_val", Color("#ffd98a"))
	_det_kv_row(c_eco, Lang.t("Budget (Edu/Safe/Env)", "งบ (ศึกษา/ปลอดภัย/สิ่งแวดล้อม)"), "bud_val", Color("#a9d6ff"))

	# Card 3: Transit & Environment
	var c_tr := _det_section_card(grid, Lang.t("Transit & Environment", "ขนส่งและสิ่งแวดล้อม"), Color("#7fd6cf"))
	_det_kv_row(c_tr, Lang.t("Metro", "รถไฟ"), "tr_metro")
	_det_kv_row(c_tr, Lang.t("Maglev", "รถไฟแม่เหล็ก"), "tr_maglev")
	_det_kv_row(c_tr, Lang.t("Shuttles", "ยานอวกาศรับส่ง"), "tr_shuttle")
	_det_bar_row(c_tr, Lang.t("Clean Energy", "พลังงานสะอาด"), "clean")
	var eco_vb := VBoxContainer.new()
	eco_vb.add_theme_constant_override("separation", 3)
	c_tr.add_child(eco_vb)
	var eco_hb := HBoxContainer.new()
	eco_vb.add_child(eco_hb)
	var eco_k := Label.new()
	eco_k.text = Lang.t("Eco Index", "ดัชนีสิ่งแวดล้อม")
	eco_k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	eco_k.add_theme_font_size_override("font_size", 16)
	eco_k.add_theme_color_override("font_color", Color("#a9bdd4"))
	eco_hb.add_child(eco_k)
	var eco_rv := Label.new()
	eco_rv.text = "0 / 100"
	eco_rv.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	eco_rv.add_theme_font_size_override("font_size", 16)
	eco_rv.add_theme_color_override("font_color", Color("#eaf1fa"))
	eco_hb.add_child(eco_rv)
	det_ui["eco_row_val"] = eco_rv
	eco_bar = _det_make_bar(9.0)
	eco_vb.add_child(eco_bar)

	# Card 4: Telecom & Insurance
	var c_tc := _det_section_card(grid, Lang.t("Telecom & Insurance", "โทรคมนาคมและประกันภัย"), Color("#99c7ff"))
	var extra_lbl := Label.new()
	extra_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	extra_lbl.add_theme_font_size_override("font_size", 16)
	extra_lbl.add_theme_color_override("font_color", Color("#7f94ad"))
	extra_lbl.text = Lang.t("No active telecom towers or insurance plan.", "ยังไม่มีเสาสัญญาณหรือแผนประกันที่ใช้งาน")
	c_tc.add_child(extra_lbl)
	det_ui["extra_lbl"] = extra_lbl
	var leg_grid := GridContainer.new()
	leg_grid.columns = 3
	leg_grid.add_theme_constant_override("h_separation", 12)
	leg_grid.add_theme_constant_override("v_separation", 5)
	c_tc.add_child(leg_grid)
	var leg_items := [
		[Color("#ff3b30"), Lang.t("Road", "ถนน")],
		[Color("#ffd60a"), Lang.t("Power", "ไฟ")],
		[Color("#0a84ff"), Lang.t("Water", "น้ำ")],
		[Color("#8e5a2b"), Lang.t("Waste", "ขยะ")],
		[Color("#38d9a9"), Lang.t("Sewage", "น้ำเสีย")],
		[Color("#d96bff"), Lang.t("Comm (60+)", "สื่อสาร (60+)")],
	]
	for li in leg_items:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		var sw := Panel.new()
		sw.custom_minimum_size = Vector2(14, 14)
		sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var sb := StyleBoxFlat.new()
		sb.bg_color = li[0]
		sb.border_color = Color("#121722")
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(3)
		sw.add_theme_stylebox_override("panel", sb)
		var lbl := Label.new()
		lbl.text = str(li[1])
		lbl.add_theme_font_size_override("font_size", 14)
		lbl.add_theme_color_override("font_color", Color("#d8e6f5"))
		row.add_child(sw)
		row.add_child(lbl)
		leg_grid.add_child(row)
	var dem_grid := GridContainer.new()
	dem_grid.columns = 4
	dem_grid.add_theme_constant_override("h_separation", 14)
	dem_grid.add_theme_constant_override("v_separation", 3)
	c_tc.add_child(dem_grid)
	var make_dot_hdr := func(col: Color, txt: String) -> HBoxContainer:
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 4)
		var d := Panel.new()
		d.custom_minimum_size = Vector2(9, 9)
		d.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var dsb := StyleBoxFlat.new()
		dsb.bg_color = col
		dsb.set_corner_radius_all(2)
		d.add_theme_stylebox_override("panel", dsb)
		var hl := Label.new()
		hl.text = txt
		hl.add_theme_font_size_override("font_size", 12)
		hl.add_theme_color_override("font_color", Color("#8fa6bf"))
		hb.add_child(d)
		hb.add_child(hl)
		return hb
	var h0 := Label.new()
	h0.text = Lang.t("Building", "อาคาร")
	h0.add_theme_font_size_override("font_size", 12)
	h0.add_theme_color_override("font_color", Color("#8fa6bf"))
	h0.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dem_grid.add_child(h0)
	dem_grid.add_child(make_dot_hdr.call(Color("#ffd60a"), Lang.t("Pow", "ไฟ")))
	dem_grid.add_child(make_dot_hdr.call(Color("#0a84ff"), Lang.t("Wat", "น้ำ")))
	dem_grid.add_child(make_dot_hdr.call(Color("#8e5a2b"), Lang.t("Was", "ขยะ")))
	var dem_rows := [
		[Lang.t("Factory", "โรงงาน"), "42", "22", "22"],
		[Lang.t("Mall", "ห้าง"), "32", "16", "16"],
		[Lang.t("Shop", "ร้าน"), "16", "10", "9"],
		[Lang.t("House", "บ้าน"), "8", "6", "5"],
	]
	for dr in dem_rows:
		for ci in 4:
			var cl := Label.new()
			cl.text = str(dr[ci])
			cl.add_theme_font_size_override("font_size", 13)
			cl.add_theme_color_override("font_color", Color("#d8e6f5") if ci == 0 else [Color.WHITE, Color("#ffe366"), Color("#70b8ff"), Color("#c9986b")][ci])
			if ci == 0:
				cl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			else:
				cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			dem_grid.add_child(cl)

	_set_scroll_passthrough(inner)

	# Bottom close button
	var close := _big_button(Lang.t("Close", "ปิด"), Vector2(0, 50), 22)
	close.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	close.pressed.connect(_hide_modal.bind(detail_root))
	v.add_child(close)

func _build_menu_page() -> void:
	var mv := _make_modal(920.0, 620.0)
	menu_page = mv[0]
	var v: VBoxContainer = mv[1]
	v.add_theme_constant_override("separation", 10)
	var title := Label.new()
	title.text = Lang.t("Menu", "เมนู")
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", Color("#ffd98a"))
	v.add_child(title)
	menu_page_title = title

	var tabs := TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tabs.custom_minimum_size = Vector2(890, 440)
	var tab_bg := StyleBoxFlat.new()
	tab_bg.bg_color = Color(0.12, 0.16, 0.22, 0.96)
	tab_bg.border_color = Color(0.32, 0.42, 0.56, 0.65)
	tab_bg.set_border_width_all(1)
	tab_bg.set_corner_radius_all(10)
	tab_bg.set_content_margin_all(16)
	tabs.add_theme_stylebox_override("panel", tab_bg)
	var t_sel := StyleBoxFlat.new()
	t_sel.bg_color = Color(0.18, 0.24, 0.34, 1.0)
	t_sel.border_color = Color("#ffd98a")
	t_sel.border_width_top = 3
	t_sel.set_corner_radius_all(6)
	t_sel.content_margin_left = 18
	t_sel.content_margin_right = 18
	t_sel.content_margin_top = 8
	t_sel.content_margin_bottom = 8
	tabs.add_theme_stylebox_override("tab_selected", t_sel)
	var t_unsel := StyleBoxFlat.new()
	t_unsel.bg_color = Color(0.10, 0.13, 0.18, 0.9)
	t_unsel.set_corner_radius_all(6)
	t_unsel.content_margin_left = 18
	t_unsel.content_margin_right = 18
	t_unsel.content_margin_top = 8
	t_unsel.content_margin_bottom = 8
	tabs.add_theme_stylebox_override("tab_unselected", t_unsel)
	tabs.add_theme_font_size_override("font_size", 20)
	tabs.add_theme_color_override("font_selected_color", Color("#ffd98a"))
	tabs.add_theme_color_override("font_unselected_color", Color("#a9bdd4"))
	v.add_child(tabs)

	var make_tab := func(tab_name: String) -> VBoxContainer:
		var page := VBoxContainer.new()
		page.name = tab_name
		page.add_theme_constant_override("separation", 14)
		tabs.add_child(page)
		return page

	var make_grid := func(parent: VBoxContainer, cols: int = 3) -> GridContainer:
		var g := GridContainer.new()
		g.columns = cols
		g.add_theme_constant_override("h_separation", 10)
		g.add_theme_constant_override("v_separation", 10)
		parent.add_child(g)
		return g

	var add_to := func(grid: GridContainer, text: String, f: Callable, close_after: bool, bw: float = 278.0, bh: float = 64.0, fs: int = 22) -> Button:
		var b := _big_button(text, Vector2(bw, bh), fs)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if not f.is_null():
			b.pressed.connect(_then(f) if close_after else f)
		grid.add_child(b)
		return b

	# --- Tab 1: General ---
	var p_gen: VBoxContainer = make_tab.call(Lang.t("General", "ทั่วไป"))
	var gen_hdr := Label.new()
	gen_hdr.text = Lang.t("Session & Display", "เกมและการแสดงผล")
	gen_hdr.add_theme_font_size_override("font_size", 20)
	gen_hdr.add_theme_color_override("font_color", Color("#a9d6ff"))
	p_gen.add_child(gen_hdr)
	var g_gen: GridContainer = make_grid.call(p_gen, 3)
	add_to.call(g_gen, Lang.t("Save Game", "บันทึกเกม"), _save_game.bind(false), false)
	add_to.call(g_gen, Lang.t("Main Menu", "กลับหน้าแรก"), _open_menu, true)
	add_to.call(g_gen, Lang.t("All Quests", "เควสต์ทั้งหมด"), _open_quests, true)
	lang_btn_page = _make_lang_switch(Vector2(278, 64), 21)
	g_gen.add_child(lang_btn_page)
	gfx_btn = add_to.call(g_gen, _gfx_label(), _cycle_gfx_quality, false)
	curve_btn = add_to.call(g_gen, Lang.t("Curved World: ON", "โลกโค้ง: เปิด"), Callable(), false)
	curve_btn.toggle_mode = true
	curve_btn.button_pressed = not curve_on
	curve_btn.toggled.connect(func(off: bool):
		curve_on = not off
		curve_btn.text = Lang.t("Curved World: OFF", "โลกโค้ง: ปิด") if off else Lang.t("Curved World: ON", "โลกโค้ง: เปิด")
		BendMat.set_enabled(curve_on)
		_play("click"))
	perf_btn = add_to.call(g_gen, Lang.t("FPS / Draw Calls: OFF", "แสดง FPS / Draw Calls: ปิด"), Callable(), false)
	perf_btn.toggle_mode = true
	perf_btn.toggled.connect(func(on: bool):
		if perf_lbl != null:
			perf_lbl.visible = on
		perf_btn.text = Lang.t("FPS / Draw Calls: ON", "แสดง FPS / Draw Calls: เปิด") if on else Lang.t("FPS / Draw Calls: OFF", "แสดง FPS / Draw Calls: ปิด")
		_play("click"))

	# --- Tab 2: Audio ---
	var p_aud: VBoxContainer = make_tab.call(Lang.t("Audio", "เสียง"))
	var g_mute: GridContainer = make_grid.call(p_aud, 4)
	var mute: Button = add_to.call(g_mute, Lang.t("Audio: ON", "เสียง: เปิด"), Callable(), false, 200.0, 56.0, 19)
	mute.toggle_mode = true
	mute.button_pressed = AudioServer.is_bus_mute(0)
	mute.text = Lang.t("Audio: OFF", "เสียง: ปิด") if mute.button_pressed else Lang.t("Audio: ON", "เสียง: เปิด")
	mute.toggled.connect(_on_mute.bind(mute))
	var b_music: Button = add_to.call(g_mute, Lang.t("Music: ON", "เพลง: เปิด"), Callable(), false, 200.0, 56.0, 19)
	b_music.toggle_mode = true
	b_music.button_pressed = AudioServer.get_bus_index(Sfx.BUS_MUSIC) >= 0 and AudioServer.is_bus_mute(AudioServer.get_bus_index(Sfx.BUS_MUSIC))
	b_music.text = Lang.t("Music: OFF", "เพลง: ปิด") if b_music.button_pressed else Lang.t("Music: ON", "เพลง: เปิด")
	b_music.toggled.connect(_toggle_bus.bind(Sfx.BUS_MUSIC, Lang.t("Music", "เพลง"), b_music))
	var b_sfx: Button = add_to.call(g_mute, Lang.t("SFX: ON", "เอฟเฟกต์: เปิด"), Callable(), false, 200.0, 56.0, 19)
	b_sfx.toggle_mode = true
	b_sfx.button_pressed = AudioServer.get_bus_index(Sfx.BUS_SFX) >= 0 and AudioServer.is_bus_mute(AudioServer.get_bus_index(Sfx.BUS_SFX))
	b_sfx.text = Lang.t("SFX: OFF", "เอฟเฟกต์: ปิด") if b_sfx.button_pressed else Lang.t("SFX: ON", "เอฟเฟกต์: เปิด")
	b_sfx.toggled.connect(_toggle_bus.bind(Sfx.BUS_SFX, Lang.t("SFX", "เอฟเฟกต์"), b_sfx))
	var b_amb: Button = add_to.call(g_mute, Lang.t("Ambience: ON", "บรรยากาศ: เปิด"), Callable(), false, 200.0, 56.0, 19)
	b_amb.toggle_mode = true
	b_amb.button_pressed = AudioServer.get_bus_index(Sfx.BUS_AMBIENCE) >= 0 and AudioServer.is_bus_mute(AudioServer.get_bus_index(Sfx.BUS_AMBIENCE))
	b_amb.text = Lang.t("Ambience: OFF", "บรรยากาศ: ปิด") if b_amb.button_pressed else Lang.t("Ambience: ON", "บรรยากาศ: เปิด")
	b_amb.toggled.connect(_toggle_bus.bind(Sfx.BUS_AMBIENCE, Lang.t("Ambience", "บรรยากาศ"), b_amb))
	var vol_title := Label.new()
	vol_title.text = Lang.t("Volume", "ระดับเสียง")
	vol_title.add_theme_font_size_override("font_size", 20)
	vol_title.add_theme_color_override("font_color", Color("#ffd98a"))
	p_aud.add_child(vol_title)
	var vgrid := GridContainer.new()
	vgrid.columns = 2
	vgrid.add_theme_constant_override("h_separation", 24)
	vgrid.add_theme_constant_override("v_separation", 12)
	p_aud.add_child(vgrid)
	for row in [["Master", Lang.t("Master", "เสียงรวม")], [Sfx.BUS_MUSIC, Lang.t("Music", "เพลง")], [Sfx.BUS_SFX, Lang.t("SFX", "เอฟเฟกต์")], [Sfx.BUS_AMBIENCE, Lang.t("Ambience", "บรรยากาศ")]]:
		var bn: String = row[0]
		var lbl_txt: String = row[1]
		var box := VBoxContainer.new()
		box.custom_minimum_size = Vector2(400, 60)
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var hdr := HBoxContainer.new()
		var nm := Label.new()
		nm.text = lbl_txt
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nm.add_theme_font_size_override("font_size", 20)
		var pct := Label.new()
		var cur_v := float(audio_vols.get(bn, 1.0))
		pct.text = "%d%%" % int(round(cur_v * 100.0))
		pct.add_theme_font_size_override("font_size", 20)
		pct.add_theme_color_override("font_color", Color("#cfe6f7"))
		hdr.add_child(nm)
		hdr.add_child(pct)
		var sl := HSlider.new()
		sl.min_value = 0.0
		sl.max_value = 1.5
		sl.step = 0.05
		sl.value = cur_v
		sl.custom_minimum_size = Vector2(400, 32)
		sl.value_changed.connect(_set_bus_vol.bind(bn, pct))
		box.add_child(hdr)
		box.add_child(sl)
		vgrid.add_child(box)

	# --- Tab 3: Gameplay ---
	var p_gp: VBoxContainer = make_tab.call("Gameplay")
	var gp_hdr := Label.new()
	gp_hdr.text = Lang.t("City Policy, Diplomacy & Events", "การคลัง การทูต และเหตุการณ์")
	gp_hdr.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	gp_hdr.add_theme_font_size_override("font_size", 20)
	gp_hdr.add_theme_color_override("font_color", Color("#6de39b"))
	p_gp.add_child(gp_hdr)
	var g_gp: GridContainer = make_grid.call(p_gp, 2)
	g_gp.add_theme_constant_override("h_separation", 12)
	g_gp.add_theme_constant_override("v_separation", 12)
	add_to.call(g_gp, Lang.t("Budget / Tax", "งบประมาณ/ภาษี"), _open_budget, true)
	add_to.call(g_gp, Lang.t("Diplomacy / Trade", "การทูต/การค้า"), _open_diplo, true)
	ins_btn = add_to.call(g_gp, Lang.t("Insurance: None", "ประกัน: ไม่มี"), _cycle_insurance, false)
	disaster_btn = add_to.call(g_gp, Lang.t("Disasters: ON", "ภัยพิบัติ: เปิด") if disasters_on else Lang.t("Disasters: OFF", "ภัยพิบัติ: ปิด"), Callable(), false)
	disaster_btn.toggle_mode = true
	disaster_btn.button_pressed = not disasters_on
	disaster_btn.toggled.connect(func(off: bool):
		disasters_on = not off
		disaster_btn.text = Lang.t("Disasters: OFF", "ภัยพิบัติ: ปิด") if off else Lang.t("Disasters: ON", "ภัยพิบัติ: เปิด")
		if off:
			pending = {}
		_play("click"))
	add_to.call(g_gp, Lang.t("Test Disaster", "ทดสอบภัย"), _force_disaster, true)
	add_to.call(g_gp, Lang.t("Repair All", "ซ่อมทั้งหมด"), _repair_all, true)
	weird_btn = add_to.call(g_gp, Lang.t("Weird Events: ON", "แปลก: เปิด"), Callable(), false)
	weird_btn.toggle_mode = true
	weird_btn.button_pressed = not weird_on
	weird_btn.toggled.connect(func(off: bool):
		weird_on = not off
		weird_btn.text = Lang.t("Weird Events: OFF", "แปลก: ปิด") if off else Lang.t("Weird Events: ON", "แปลก: เปิด")
		if off:
			weird_plan = {}
		_play("click"))
	add_to.call(g_gp, Lang.t("Trigger Weird", "สุ่มเรื่องแปลก"), _force_weird, true)

	# --- Fixed Bottom Bar ---
	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 10)
	v.add_child(btn_row)
	var close := _big_button(Lang.t("Close", "ปิด"), Vector2(0, 54), 22)
	close.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	close.pressed.connect(_hide_modal.bind(menu_page))
	btn_row.add_child(close)
	var quit_page := _big_button(Lang.t("Quit Game", "ออกจากเกม"), Vector2(180, 54), 20)
	quit_page.modulate = Color(1.0, 0.78, 0.76)
	quit_page.pressed.connect(_quit_game)
	btn_row.add_child(quit_page)

# ================================================================ หน้าต่างดู Stat สิ่งปลูกสร้าง + ปุ่ม Upgrade
var bstat_root: Control
var bstat_cell := -1
var bstat_ui := {}
var bulldoze_drawer_btn: Button


func _build_bldg_stat() -> void:
	var mv := _make_modal(520.0, 500.0)
	bstat_root = mv[0]
	var pc := bstat_root.get_child(1) as PanelContainer
	if pc != null:
		pc.add_theme_stylebox_override("panel", UIH.hud_box(Color(0.08, 0.11, 0.16, 0.97), Color(0.32, 0.42, 0.56, 0.78), 1, 12, 18, 16))
	var v: VBoxContainer = mv[1]
	v.add_theme_constant_override("separation", 10)

	# Header: thumbnail + name + layer/coords
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 12)
	v.add_child(hdr)
	var icon_box := PanelContainer.new()
	icon_box.custom_minimum_size = Vector2(68, 68)
	icon_box.add_theme_stylebox_override("panel", UIH.hud_box(Color(0.13, 0.17, 0.23, 0.96), Color(0.35, 0.46, 0.62, 0.65), 1, 10, 6, 6))
	hdr.add_child(icon_box)
	var tr := TextureRect.new()
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon_box.add_child(tr)
	var title_vb := VBoxContainer.new()
	title_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_vb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	title_vb.add_theme_constant_override("separation", 3)
	hdr.add_child(title_vb)
	var nm := Label.new()
	nm.add_theme_font_size_override("font_size", 24)
	nm.add_theme_color_override("font_color", Color("#ffd98a"))
	nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_vb.add_child(nm)
	var sub := Label.new()
	sub.add_theme_font_size_override("font_size", 14)
	sub.add_theme_color_override("font_color", Color("#9ab0c7"))
	title_vb.add_child(sub)

	# Status badge row (active + missing utility chips)
	var badge_row := HFlowContainer.new()
	badge_row.add_theme_constant_override("h_separation", 6)
	badge_row.add_theme_constant_override("v_separation", 4)
	v.add_child(badge_row)

	# Stats card
	var sc := ScrollContainer.new()
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.custom_minimum_size = Vector2(0, 0)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	sc.follow_focus = false
	v.add_child(sc)
	var card := PanelContainer.new()
	card.mouse_filter = Control.MOUSE_FILTER_PASS
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", UIH.hud_box(Color(0.12, 0.16, 0.22, 0.94), Color(0.28, 0.36, 0.47, 0.65), 1, 10, 14, 10))
	sc.add_child(card)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 6)
	card.add_child(rows)

	# Upgrade section (blurb + button)
	var up_box := PanelContainer.new()
	up_box.add_theme_stylebox_override("panel", UIH.hud_box(Color(0.13, 0.17, 0.24, 0.95), Color(1.0, 0.85, 0.54, 0.45), 1, 10, 12, 8, 3))
	v.add_child(up_box)
	var up_vb := VBoxContainer.new()
	up_vb.add_theme_constant_override("separation", 5)
	up_box.add_child(up_vb)
	var up_blurb := Label.new()
	up_blurb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	up_blurb.add_theme_font_size_override("font_size", 14)
	up_blurb.add_theme_color_override("font_color", Color("#d8e6f5"))
	up_vb.add_child(up_blurb)
	var up_btn := _big_button(Lang.t("Upgrade", "อัปเกรด"), Vector2(0, 44), 19)
	up_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UIH.style_btn(up_btn, Color("#ffd98a"), 8, 12, 6)
	up_btn.pressed.connect(_do_bstat_upgrade)
	up_vb.add_child(up_btn)

	# Close button
	var close := _big_button(Lang.t("Close", "ปิด"), Vector2(0, 46), 20)
	close.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UIH.style_btn(close, Color("#7fd6cf"), 8, 12, 6)
	close.pressed.connect(_hide_modal.bind(bstat_root))
	v.add_child(close)

	bstat_ui = {
		"icon": tr, "name": nm, "sub": sub,
		"badges": badge_row, "rows": rows,
		"up_box": up_box, "up_blurb": up_blurb, "up_btn": up_btn,
	}


func _bstat_badge(txt: String, col: Color) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UIH.hud_box(Color(col.r, col.g, col.b, 0.18), Color(col.r, col.g, col.b, 0.65), 1, 6, 8, 3))
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", 13)
	l.add_theme_color_override("font_color", col.lightened(0.25))
	p.add_child(l)
	return p


func _bstat_row(parent: VBoxContainer, k_txt: String, v_txt: String, v_col: Color = Color("#eaf1fa")) -> void:
	var hb := HBoxContainer.new()
	parent.add_child(hb)
	var k := Label.new()
	k.text = k_txt
	k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	k.add_theme_font_size_override("font_size", 15)
	k.add_theme_color_override("font_color", Color("#9ab0c7"))
	hb.add_child(k)
	var val := Label.new()
	val.text = v_txt
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	val.add_theme_font_size_override("font_size", 15)
	val.add_theme_color_override("font_color", v_col)
	hb.add_child(val)


func _open_bldg_stat(i: int) -> void:
	if bstat_root == null:
		_build_bldg_stat()
	bstat_cell = i
	_refresh_bldg_stat()
	_show_modal(bstat_root)


func _do_bstat_upgrade() -> void:
	if bstat_cell < 0 or city.type[bstat_cell] == Defs.NONE:
		return
	var err := city.upgrade_error(bstat_cell)
	if err != "":
		_play("error")
		_toast(err)
		_refresh_bldg_stat()
		return
	var t := city.type[bstat_cell]
	var cost := city.upgrade_cost(bstat_cell)
	var e2 := city.upgrade(bstat_cell)
	if e2 != "":
		_play("error")
		_toast(e2)
		_refresh_bldg_stat()
		return
	for j in city.last_upgraded:
		if nodes.has(j):
			nodes[j].queue_free()
			nodes.erase(j)
		_spawn(city.type[j], j)
	_play("upgrade")
	city.tick()
	_refresh()
	var nlv := city.lv(bstat_cell)
	var nm := Lang.bldg_name(int(t), str(Defs.INFO[t]["name"])) if Defs.INFO.has(t) else "สิ่งปลูกสร้าง"
	_toast(Lang.t("Upgraded %s to Lv.%d (-$%d)", "อัปเกรด %s เป็นระดับ %d (-$%d)") % [nm, nlv, int(round(cost))])
	_refresh_bldg_stat()


func _refresh_bldg_stat() -> void:
	if bstat_ui.is_empty() or bstat_cell < 0:
		return
	var i := bstat_cell
	var t := city.type[i]
	if t == Defs.NONE:
		_hide_modal(bstat_root)
		return
	var info: Dictionary = Defs.INFO.get(t, {})
	var lk := city.lk(i)
	var x := city.lx(i)
	var z := city.lz(i)
	var cur_lv := city.lv(i)

	# Icon
	var tr: TextureRect = bstat_ui["icon"]
	var tkey := t * 10 + lk
	if thumbs_l.has(tkey):
		tr.texture = thumbs_l[tkey]
	elif thumbs.has(t):
		tr.texture = thumbs[t]
	else:
		tr.texture = null

	# Name & subtitle
	var shown_name := Lang.bldg_name(int(t), str(info.get("name", "?")))
	if t == Defs.SHOP:
		shown_name = Defs.SHOP_KINDS[Defs.shop_variant(_mesh_seed(t, i))]
	(bstat_ui["name"] as Label).text = shown_name
	var lv_txt := ("  ·  " + Lang.t("Lv.%d", "ระดับ %d") % cur_lv) if Defs.upgradable(t) else ""
	(bstat_ui["sub"] as Label).text = "%s  ·  (%d, %d)%s" % [Lang.layer_name(lk), x, z, lv_txt]

	# Badges
	var badges: HFlowContainer = bstat_ui["badges"]
	for ch in badges.get_children():
		ch.queue_free()
	if city.is_consumer(t):
		if city.road_ok[i] == 1 and city.active[i]:
			badges.add_child(_bstat_badge(Lang.t("Active", "ทำงานปกติ"), Color("#6de39b")))
		else:
			badges.add_child(_bstat_badge(Lang.t("Inactive", "หยุดทำงาน"), Color("#ff6b5e")))
		if city.road_ok[i] != 1:
			badges.add_child(_bstat_badge(Lang.t("No Road", "ไม่ติดถนน"), Color("#ff3b30")))
		else:
			if not city.power_ok[i]: badges.add_child(_bstat_badge(Lang.t("No Power", "ไม่มีไฟ"), Color("#ffd60a")))
			if not city.water_ok[i]: badges.add_child(_bstat_badge(Lang.t("No Water", "ไม่มีน้ำ"), Color("#0a84ff")))
			if not city.waste_ok[i]: badges.add_child(_bstat_badge(Lang.t("No Waste", "ไม่มีขยะ"), Color("#a8703b")))
			if city.water_ok[i] and not city.sewage_ok[i]: badges.add_child(_bstat_badge(Lang.t("Sewage", "น้ำเสีย"), Color("#38d9a9")))
			if city.is_unlocked(Defs.FIBER) and not city.comm_ok[i]: badges.add_child(_bstat_badge(Lang.t("No Comm", "ไม่มีสื่อสาร"), Color("#d96bff")))
	elif info.has("supply"):
		badges.add_child(_bstat_badge(Lang.t("Producer", "ผลิตสาธารณูปโภค"), Color("#6de39b")))
	elif Defs.is_road(t):
		badges.add_child(_bstat_badge(Lang.t("Road", "ถนน"), Color("#7fd6cf")))

	# Stat rows
	var rows: VBoxContainer = bstat_ui["rows"]
	for ch in rows.get_children():
		ch.queue_free()

	if Defs.upgradable(t):
		_bstat_row(rows, Lang.t("Level", "ระดับ"), str(cur_lv), Color("#ffd98a"))
	if info.has("cost"):
		_bstat_row(rows, Lang.t("Build Cost", "ค่าก่อสร้าง"), "$" + UIH.fmt_num(int(round(city.cost_at(t, lk)))))
	if info.has("upkeep") and float(info["upkeep"]) > 0.0:
		_bstat_row(rows, Lang.t("Upkeep / tick", "ค่าบำรุง / รอบ"), "-$" + str(int(info["upkeep"])), Color("#ff9a8a"))
	if info.has("pop") and float(info["pop"]) > 0.0:
		_bstat_row(rows, Lang.t("Population", "ความจุประชากร"), str(int(info["pop"])), Color("#7fd6cf"))
	if info.has("power") and float(info["power"]) > 0.0:
		_bstat_row(rows, Lang.t("Power Demand", "ใช้ไฟ"), str(int(info["power"])), Color("#ffe366"))
	if info.has("water") and float(info["water"]) > 0.0:
		_bstat_row(rows, Lang.t("Water Demand", "ใช้น้ำ"), str(int(info["water"])), Color("#70b8ff"))
	if info.has("waste") and float(info["waste"]) > 0.0:
		_bstat_row(rows, Lang.t("Waste", "ขยะ"), str(int(info["waste"])), Color("#c9986b"))
	if info.has("supply"):
		var sup_v := int(city._supply(i)) if t == Defs.WIND else (int(float(info["supply"]) * city.daylight * float(Defs.SOLAR_LAYER[lk])) if t == Defs.SOLAR else int(info["supply"]))
		_bstat_row(rows, Lang.t("Output / Supply", "กำลังผลิต"), str(sup_v), Color("#6de39b"))
	if Defs.is_road(t):
		_bstat_row(rows, Lang.t("Traffic", "ปริมาณรถ"), "%d / %d" % [city.traffic[i], int(Defs.road_cap(t))])
		_bstat_row(rows, Lang.t("Speed", "ความเร็ว"), "x%.1f" % Defs.road_speed(t), Color("#7fd6cf"))
	if city.by_metro[i] == 1:
		_bstat_row(rows, Lang.t("Transit", "การเดินทาง"), Lang.t("Metro", "รถไฟ"), Color("#7fd6cf"))
	elif city.by_metro[i] == 2:
		_bstat_row(rows, Lang.t("Transit", "การเดินทาง"), Lang.t("Maglev", "รถไฟแม่เหล็ก"), Color("#7fd6cf"))
	elif city.by_metro[i] == 3:
		_bstat_row(rows, Lang.t("Transit", "การเดินทาง"), Lang.t("Shuttle", "ยานอวกาศรับส่ง"), Color("#7fd6cf"))
	if t == Defs.FARM:
		_bstat_row(rows, Lang.t("Livestock", "สัตว์ในฟาร์ม"), "%d / %d" % [int(city.herd.get(i, 0)), int(city.herd_cap(i))])
	elif city.is_producer(t):
		var p_out: float = city._producer_output(i)[1] * city.lvm(i)
		_bstat_row(rows, Lang.t("Production", "ผลผลิต/รอบ"), "%s %.1f" % [Defs.GOODS_NAMES[Defs.COMMODITY[t]], p_out], Color("#6de39b"))
		_bstat_row(rows, Lang.t("Daily Limit", "ลิมิตต่อวัน"), "%s %.0f" % [Defs.GOODS_NAMES[Defs.COMMODITY[t]], p_out * (DAY_LEN / Defs.TICK_SECONDS)], Color("#ffd98a"))
	if t == Defs.OILRIG or t == Defs.GASRIG:
		_bstat_row(rows, Lang.t("Resource", "แหล่งทรัพยากร"), Lang.t("Renewable (Daily Cap)", "ไม่หมด (จำกัดต่อวัน)"), Color("#6de39b"))
	if info.has("rev"):
		var w_rev: float = float(info["rev"]) * city.lvm(i)
		_bstat_row(rows, Lang.t("Business Income", "รายได้ธุรกิจ/รอบ"), "$%.0f" % w_rev, Color("#6de39b"))
		_bstat_row(rows, Lang.t("Daily Limit", "ลิมิตต่อวัน"), "$%.0f" % (w_rev * (DAY_LEN / Defs.TICK_SECONDS)), Color("#ffd98a"))
	if str(info.get("name", "")) == "วัดไทย" or str(info.get("name", "")) == "ศาลหลักเมือง":
		var fbox := HBoxContainer.new()
		fbox.add_theme_constant_override("separation", 6)
		rows.add_child(fbox)
		for fk in [["songkran", "💦 สงกรานต์ $800"], ["loykrathong", "🏮 ลอยกระทง $800"], ["templefair", "🎡 งานวัด $1000"]]:
			var fb := _big_button(fk[1], Vector2(0, 38), 14)
			fb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			UIH.style_btn(fb, Color("#306fc7"), 8, 8, 5, true)
			var fkind: String = fk[0]
			fb.pressed.connect(func():
				var ferr := city.trigger_festival(fkind)
				if ferr != "":
					_play("error"); _toast(ferr)
				else:
					_play("quest"); _toast("จัดงานเทศกาลแล้ว! รายได้ท่องเที่ยวพุ่ง 75 วินาที")
					_refresh()
			)
			fbox.add_child(fb)
	if info.has("export_cap"):
		_bstat_row(rows, Lang.t("Export Cap", "ส่งออกได้/รอบ"), str(int(info["export_cap"])), Color("#6de39b"))
	if t == Defs.LIFT:
		var cnt := 0
		for k in Defs.LAYERS:
			if city.type[city.idx(x, z, k)] == Defs.LIFT: cnt += 1
		_bstat_row(rows, Lang.t("Connected Layers", "เชื่อมชั้น"), "%d / %d" % [cnt, Defs.LAYERS], Color("#7fd6cf"))

	# Upgrade section
	var up_box: PanelContainer = bstat_ui["up_box"]
	var up_blurb: Label = bstat_ui["up_blurb"]
	var up_btn: Button = bstat_ui["up_btn"]
	if Defs.upgradable(t):
		up_box.visible = true
		var uerr := city.upgrade_error(i)
		var nlv := cur_lv + 1
		if uerr == "":
			up_blurb.text = Lang.t("Next Lv.%d: ", "ระดับถัดไป (%d): ") % nlv + Defs.upgrade_blurb(t, nlv)
			up_blurb.add_theme_color_override("font_color", Color("#d8e6f5"))
			up_btn.disabled = false
			up_btn.text = Lang.t("Upgrade to Lv.%d ($%d)", "อัปเกรดเป็นระดับ %d ($%d)") % [nlv, int(round(city.upgrade_cost(i)))]
		else:
			up_blurb.text = uerr
			up_blurb.add_theme_color_override("font_color", Color("#9ab0c7"))
			up_btn.disabled = true
			up_btn.text = Lang.t("Max / Unavailable", "อัปเกรดไม่ได้")
	else:
		up_box.visible = false
	_scale_fonts_in(rows, modal_font_scale)
	_set_scroll_passthrough(rows)
	_set_scroll_passthrough(badges)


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
	_build_bldg_stat()

	# ซ้ายบน: แถบไอคอนสถานะ (2 แถว กะทัดรัด กดเพื่อดูรายละเอียด) + ปุ่มเปิด/ปิดหมวดอาคาร
	var lbox := VBoxContainer.new()
	lbox.position = Vector2(10, 10)
	lbox.add_theme_constant_override("separation", 6)
	lbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_root.add_child(lbox)
	hud_lbox = lbox
	status_panel = PanelContainer.new()
	status_panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	status_panel.add_theme_stylebox_override("panel", UIH.hud_box(Color(0.08, 0.11, 0.16, 0.90), Color(0.32, 0.42, 0.56, 0.65), 1, 10, 12, 7))
	lbox.add_child(status_panel)
	var sh := HBoxContainer.new()
	sh.add_theme_constant_override("separation", 10)
	status_panel.add_child(sh)
	var grid := GridContainer.new()
	grid.columns = 6
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 3)
	sh.add_child(grid)
	status_grid = grid
	for ch in CHIPS:
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 4)
		var ic := IconDraw.new(ch[0], ch[1])
		ic.custom_minimum_size = Vector2(26, 26)
		hb.add_child(ic)
		var lb := Label.new()
		lb.add_theme_font_size_override("font_size", 19)
		lb.custom_minimum_size = Vector2(54, 0)
		hb.add_child(lb)
		grid.add_child(hb)
		chip_labels[ch[0]] = lb
	var info := IconDraw.new("info", Color("#9ab0c7"))
	info.custom_minimum_size = Vector2(30, 30)
	info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sh.add_child(info)
	_ignore_mouse(status_panel)
	_make_tappable(status_panel, _open_details)

	# กล่องรายการหมวดสิ่งก่อสร้าง (เด้งขึ้นเหนือปุ่มก่อสร้างมุมซ้ายล่าง)
	cat_drawer = PanelContainer.new()
	cat_drawer.visible = false
	cat_drawer.add_theme_stylebox_override("panel", UIH.hud_box(Color(0.08, 0.11, 0.16, 0.95), Color(0.32, 0.42, 0.56, 0.75), 1, 10, 8, 8))
	ui_root.add_child(cat_drawer)
	cat_drawer.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	cat_drawer.grow_horizontal = Control.GROW_DIRECTION_END
	cat_drawer.grow_vertical = Control.GROW_DIRECTION_BEGIN
	cat_drawer.offset_left = 6.0
	cat_drawer.offset_bottom = -166.0
	var cat_vb := VBoxContainer.new()
	cat_vb.add_theme_constant_override("separation", 6)
	cat_drawer.add_child(cat_vb)
	var cb := GridContainer.new()
	cb.columns = 2
	cb.add_theme_constant_override("h_separation", 6)
	cb.add_theme_constant_override("v_separation", 5)
	cat_vb.add_child(cb)
	var cgroup := ButtonGroup.new()
	for ci in CATEGORIES.size():
		var tb := _big_button(Lang.cat_name(CATEGORIES[ci][0]), Vector2(138, 38), 17)
		tb.toggle_mode = true
		tb.button_group = cgroup
		if ci == 0:
			tb.button_pressed = true
		UIH.style_btn(tb, Color("#ffd98a"), 8, 8, 4)
		tb.pressed.connect(_set_category.bind(ci))
		cb.add_child(tb)
		cat_tabs.append(tb)
	var cat_sep := ColorRect.new()
	cat_sep.color = Color(1.0, 0.48, 0.42, 0.28)
	cat_sep.custom_minimum_size = Vector2(0, 1)
	cat_vb.add_child(cat_sep)
	bulldoze_drawer_btn = _big_button(Lang.t("Bulldoze", "รื้อสิ่งปลูกสร้าง"), Vector2(282, 40), 17)
	UIH.style_btn(bulldoze_drawer_btn, Color("#ff7a6b"), 8, 10, 5, true)
	bulldoze_drawer_btn.pressed.connect(func() -> void:
		_set_tool(Defs.BULLDOZE))
	cat_vb.add_child(bulldoze_drawer_btn)

	# ข้อความแจ้งเตือน (กลางล่าง เหนือแถบเครื่องมือ)
	toast_panel = PanelContainer.new()
	toast_panel.visible = false
	toast_panel.add_theme_stylebox_override("panel", UIH.hud_box(Color(0.08, 0.11, 0.16, 0.94), Color(0.32, 0.42, 0.56, 0.72), 1, 10, 14, 8))
	ui_root.add_child(toast_panel)
	toast_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	toast_panel.offset_top = -205.0
	toast_panel.offset_bottom = -150.0
	toast_panel.offset_left = -520.0
	toast_panel.offset_right = 520.0
	sel_bar = PanelContainer.new()
	sel_bar.visible = false
	sel_bar.add_theme_stylebox_override("panel", UIH.hud_box(Color(0.08, 0.11, 0.16, 0.95), Color("#ffd98a"), 1, 10, 14, 8))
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
	sel_label.add_theme_font_size_override("font_size", 24)
	sel_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sel_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	# ข้อความยาว (สาย/ท่อ) ต้องตัดบรรทัด ไม่ดันแถบจนปุ่มยืนยันหลุดขอบจอ
	sel_label.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	sel_label.custom_minimum_size = Vector2(200, 0)
	sh2.add_child(sel_label)
	var ok_b := _big_button(Lang.t("Confirm", "ยืนยัน"), Vector2(160, 54), 24)
	UIH.style_btn(ok_b, Color("#6de39b"), 8, 12, 6)
	ok_b.pressed.connect(_sel_confirm)
	sh2.add_child(ok_b)
	var no_b := _big_button(Lang.t("Cancel", "ยกเลิก"), Vector2(140, 54), 24)
	UIH.style_btn(no_b, Color("#ff7a6b"), 8, 12, 6)
	no_b.pressed.connect(_sel_clear)
	sh2.add_child(no_b)
	toast_label = Label.new()
	toast_label.add_theme_font_size_override("font_size", 22)
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_label.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	toast_panel.add_child(toast_label)

	# ขวาบน: ปุ่มเมนูรวม + ปุ่มเลือกชั้นแบบพับได้ + ปุ่มใต้ผิว
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	ui_root.add_child(vb)
	perf_lbl = Label.new()
	perf_lbl.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	perf_lbl.offset_left = 18.0
	perf_lbl.offset_top = 86.0
	perf_lbl.add_theme_font_size_override("font_size", 15)
	perf_lbl.add_theme_color_override("font_color", Color("#a3e635"))
	perf_lbl.visible = false
	ui_root.add_child(perf_lbl)
	vb.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	vb.offset_left = -148.0
	vb.offset_right = -10.0
	vb.offset_top = 10.0
	var mb := _icon_button("menu", Vector2(138, 52), 32, Color("#e8f0ff"))
	UIH.style_btn(mb, Color("#ffd98a"), 10, 8, 6)
	mb.pressed.connect(_open_menu_page)
	vb.add_child(mb)

	layer_toggle_btn = _big_button(Lang.layer_name(layer) + " ▾", Vector2(138, 44), 19)
	UIH.style_btn(layer_toggle_btn, Color("#ffd98a"), 9, 10, 6, true)
	layer_toggle_btn.pressed.connect(func() -> void:
		_play("click")
		layer_drawer.visible = not layer_drawer.visible
		layer_toggle_btn.text = Lang.layer_name(layer) + (" ▴" if layer_drawer.visible else " ▾"))
	vb.add_child(layer_toggle_btn)

	layer_drawer = PanelContainer.new()
	layer_drawer.visible = false
	layer_drawer.add_theme_stylebox_override("panel", UIH.hud_box(Color(0.08, 0.11, 0.16, 0.94), Color(0.32, 0.42, 0.56, 0.72), 1, 10, 6, 6))
	vb.add_child(layer_drawer)
	var lvb := VBoxContainer.new()
	lvb.add_theme_constant_override("separation", 5)
	layer_drawer.add_child(lvb)
	var lgroup := ButtonGroup.new()
	for k in [4, 5, 1, 2, 0, 3]:
		var lb := _big_button(Lang.layer_name(int(k)), Vector2(126, 42), 19)
		lb.toggle_mode = true
		lb.button_group = lgroup
		if k == 1:
			lb.button_pressed = true
		UIH.style_btn(lb, Color("#ffd98a"), 8, 8, 4, true)
		lb.pressed.connect(_set_layer.bind(k))
		layer_btns[k] = lb
		var lic := IconDraw.new("lock", Color("#ffcf5a"))
		lb.add_child(lic)
		lic.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		lic.offset_left = -26.0
		lic.offset_top = 3.0
		lic.offset_right = -3.0
		lic.offset_bottom = 26.0
		lic.visible = false
		lb.set_meta("lock", lic)
		lvb.add_child(lb)

	sub_btn = _big_button(Lang.t("Sub-View", "ใต้ผิว"), Vector2(138, 44), 19)   # โหมดมองท่อน้ำ รางรถไฟ ใต้อาคารและถนน
	sub_btn.toggle_mode = true
	UIH.style_btn(sub_btn, Color("#7fd6cf"), 9, 10, 6, true)
	sub_btn.pressed.connect(_toggle_sub_view)
	vb.add_child(sub_btn)

	tpv_btn = _big_button(Lang.t("Stroll", "🚶 เดินชม"), Vector2(138, 44), 19)
	UIH.style_btn(tpv_btn, Color("#f6c24a"), 9, 10, 6, true)
	tpv_btn.pressed.connect(_enter_tpv)
	vb.add_child(tpv_btn)

	photo_btn = _big_button(Lang.t("Photo", "📷 ถ่ายรูป"), Vector2(138, 44), 19)
	UIH.style_btn(photo_btn, Color("#43938f"), 9, 10, 6, true)
	photo_btn.pressed.connect(_toggle_photo_mode)
	vb.add_child(photo_btn)

	iso_btn = _big_button(Lang.t("🎥 Iso", "🎥 มุม Sims"), Vector2(138, 40), 17)
	UIH.style_btn(iso_btn, Color("#8b5cf6"), 9, 10, 6, true)
	iso_btn.pressed.connect(_toggle_iso_cam)
	vb.add_child(iso_btn)

	photo_exit_btn = _big_button(Lang.t("✕ Exit Photo", "✕ ออกจากโหมดถ่ายรูป"), Vector2(210, 42), 16)
	UIH.style_btn(photo_exit_btn, Color("#da3832"), 9, 10, 6, true)
	photo_exit_btn.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	photo_exit_btn.offset_left = -226.0
	photo_exit_btn.offset_right = -16.0
	photo_exit_btn.offset_top = 14.0
	photo_exit_btn.visible = false
	photo_exit_btn.pressed.connect(_toggle_photo_mode)
	ui_root.add_child(photo_exit_btn)

	# บนกลางขวา: กล่องเควสต์กะทัดรัด (ซ่อนวิธีทำไว้จนกว่าจะกด) + แถบควบคุมเวลา
	var rbox := VBoxContainer.new()
	rbox.add_theme_constant_override("separation", 6)
	ui_root.add_child(rbox)
	hud_rbox = rbox
	rbox.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	rbox.offset_left = -496.0
	rbox.offset_right = -158.0
	rbox.offset_top = 10.0
	rbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tracker_panel = PanelContainer.new()
	tracker_panel.add_theme_stylebox_override("panel", UIH.hud_box(Color(0.08, 0.11, 0.16, 0.88), Color(1.0, 0.85, 0.54, 0.55), 1, 10, 12, 7, 3))
	rbox.add_child(tracker_panel)
	var tracker_outer := VBoxContainer.new()
	tracker_outer.add_theme_constant_override("separation", 5)
	tracker_panel.add_child(tracker_outer)
	var th := HBoxContainer.new()
	th.add_theme_constant_override("separation", 8)
	tracker_outer.add_child(th)
	var qi := IconDraw.new("quest", Color("#ffd24a"))
	qi.custom_minimum_size = Vector2(28, 28)
	qi.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	th.add_child(qi)
	tracker_label = Label.new()
	tracker_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tracker_label.add_theme_font_size_override("font_size", 17)
	tracker_label.add_theme_color_override("font_color", Color("#eaf1fa"))
	tracker_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	th.add_child(tracker_label)
	_ignore_mouse(th)
	_make_tappable(th, _open_quests)
	tracker_hint_btn = _big_button("วิธีทำ ▾", Vector2(88, 28), 13)
	tracker_hint_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UIH.style_btn(tracker_hint_btn, Color("#7fd6cf"), 6, 6, 2)
	tracker_hint_btn.pressed.connect(func() -> void:
		_play("click")
		tracker_hint_open = not tracker_hint_open
		_update_tracker())
	tracker_hint_btn.visible = false
	var hint_row := HBoxContainer.new()
	hint_row.alignment = BoxContainer.ALIGNMENT_END
	hint_row.add_child(tracker_hint_btn)
	tracker_outer.add_child(hint_row)
	tracker_hint = Label.new()
	tracker_hint.add_theme_font_size_override("font_size", 15)
	tracker_hint.add_theme_color_override("font_color", Color("#bfe6ff"))
	tracker_hint.custom_minimum_size = Vector2(290, 0)
	tracker_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tracker_hint.visible = false
	tracker_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tracker_outer.add_child(tracker_hint)

	var time_wrap := PanelContainer.new()
	time_wrap.add_theme_stylebox_override("panel", UIH.hud_box(Color(0.08, 0.11, 0.16, 0.88), Color(0.32, 0.42, 0.56, 0.65), 1, 9, 6, 4))
	ui_root.add_child(time_wrap)
	time_wrap.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	time_wrap.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	time_wrap.offset_right = -156.0
	time_wrap.offset_top = 10.0
	time_wrap_ref = time_wrap
	var time_bar := HBoxContainer.new()
	time_bar.add_theme_constant_override("separation", 5)
	time_bar.alignment = BoxContainer.ALIGNMENT_END
	time_wrap.add_child(time_bar)
	var mk_tbtn := func(key: String, icon_k: String, cb: Callable) -> void:
		var b := Button.new()
		b.custom_minimum_size = Vector2(46, 38)
		b.focus_mode = Control.FOCUS_NONE
		UIH.style_btn(b, Color("#ffd98a"), 7, 4, 4)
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

	# แถบเครื่องมือด้านล่าง: [เลื่อนดู] [ปุ่มภาพโมเดลตามหมวด (เลื่อนได้)] [อัปเกรด] [รื้อ]
	var bar := HBoxContainer.new()
	tool_bar = bar
	bar.add_theme_constant_override("separation", 8)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_root.add_child(bar)
	bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bar.offset_top = -154.0
	bar.offset_bottom = -16.0
	bar.offset_left = 6.0
	bar.offset_right = -6.0
	var group := ButtonGroup.new()
	# ปุ่มก่อสร้าง (ไอคอนค้อน) มุมซ้ายล่าง — กดเพื่อเปิด/ปิดเมนูหมวดและแถบสิ่งปลูกสร้าง
	cat_toggle_btn = Button.new()
	cat_toggle_btn.custom_minimum_size = Vector2(142, 138)
	cat_toggle_btn.focus_mode = Control.FOCUS_NONE
	UIH.style_btn(cat_toggle_btn, Color("#ffd98a"), 10, 6, 4)
	var b_vb := VBoxContainer.new()
	b_vb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	b_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	b_vb.add_theme_constant_override("separation", 2)
	cat_toggle_btn.add_child(b_vb)
	var b_ic := IconDraw.new("build", Color("#ffd98a"))
	b_ic.custom_minimum_size = Vector2(56, 56)
	b_ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b_vb.add_child(b_ic)
	var b_nl := Label.new()
	b_nl.text = Lang.t("Build", "ก่อสร้าง")
	b_nl.add_theme_font_size_override("font_size", 18)
	b_nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b_nl.clip_text = true
	b_nl.custom_minimum_size = Vector2(130, 0)
	b_nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b_vb.add_child(b_nl)
	cat_toggle_btn.set_meta("nl", b_nl)
	cat_toggle_btn.pressed.connect(func() -> void:
		_play("click")
		cat_drawer.visible = not cat_drawer.visible
		if tool_sc != null:
			tool_sc.visible = cat_drawer.visible or (cur_tool != Defs.PAN and cur_tool != Defs.BULLDOZE)
		if bar_spacer != null and tool_sc != null:
			bar_spacer.visible = not tool_sc.visible)
	bar.add_child(cat_toggle_btn)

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

	bar_spacer = Control.new()
	bar_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(bar_spacer)

	# ปุ่มเลื่อนดู (แว่นขยาย) มุมขวาล่างสุด
	var pan_b := _tool_button(Defs.PAN, Lang.t("Pan", "เลื่อนดู"), "", "pan", group)
	pan_b.button_pressed = true
	bar.add_child(pan_b)

	_set_category(0)
	if tool_sc != null:
		tool_sc.visible = false
	if bar_spacer != null:
		bar_spacer.visible = true


# ================================================================ หน้าต่างการทูต การค้าระหว่างประเทศ & ป้องกันประเทศ
var diplo_root: Control
var diplo_sum: Label
var diplo_kpis := {}
var diplo_test_btn: Button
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
	var mv := _make_modal(920.0, 740.0)
	diplo_root = mv[0]
	var v: VBoxContainer = mv[1]
	v.add_theme_constant_override("separation", 10)
	var title := Label.new()
	title.text = Lang.t("Trade · Diplomacy · Defense", "การค้าระหว่างประเทศ · การทูต · ป้องกันประเทศ")
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", Color("#ffd98a"))
	v.add_child(title)

	# Summary KPI grid (split cleanly so nothing feels cramped)
	diplo_kpis.clear()
	var sum_vb := VBoxContainer.new()
	sum_vb.add_theme_constant_override("separation", 8)
	v.add_child(sum_vb)
	var mk_diplo_kpi := func(parent: HBoxContainer, key: String, cap_txt: String, accent: Color) -> void:
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", _det_card_box(Color(0.12, 0.17, 0.24, 0.96), accent, 3))
		parent.add_child(card)
		var kv := VBoxContainer.new()
		kv.add_theme_constant_override("separation", 2)
		card.add_child(kv)
		var cap := Label.new()
		cap.text = cap_txt
		cap.add_theme_font_size_override("font_size", 14)
		cap.add_theme_color_override("font_color", Color("#9ab0c7"))
		kv.add_child(cap)
		var val := Label.new()
		val.text = "-"
		val.add_theme_font_size_override("font_size", 21)
		val.add_theme_color_override("font_color", accent)
		kv.add_child(val)
		diplo_kpis[key] = val
	var krow1 := HBoxContainer.new()
	krow1.add_theme_constant_override("separation", 8)
	sum_vb.add_child(krow1)
	mk_diplo_kpi.call(krow1, "trade", Lang.t("Trade Income", "รายได้การค้า"), Color("#6de39b"))
	mk_diplo_kpi.call(krow1, "embassy", Lang.t("Embassies", "สถานทูต"), Color("#ffd98a"))
	mk_diplo_kpi.call(krow1, "radar", Lang.t("Radars", "เรดาห์"), Color("#7fd6cf"))
	var krow2 := HBoxContainer.new()
	krow2.add_theme_constant_override("separation", 8)
	sum_vb.add_child(krow2)
	mk_diplo_kpi.call(krow2, "sam", Lang.t("SAM Defense", "ระบบป้องกัน SAM"), Color("#4faee8"))
	mk_diplo_kpi.call(krow2, "missile", Lang.t("Counter Missiles", "จรวดตอบโต้"), Color("#ff8a7e"))
	var pol_card := PanelContainer.new()
	pol_card.add_theme_stylebox_override("panel", UIH.hud_box(Color(0.14, 0.16, 0.21, 0.90), Color(0.95, 0.76, 0.31, 0.38), 1, 8, 12, 6, 3))
	sum_vb.add_child(pol_card)
	diplo_sum = Label.new()
	diplo_sum.add_theme_font_size_override("font_size", 14)
	diplo_sum.add_theme_color_override("font_color", Color("#b8cbe0"))
	diplo_sum.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pol_card.add_child(diplo_sum)

	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(0, 0)
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	sc.follow_focus = false
	v.add_child(sc)
	diplo_list = VBoxContainer.new()
	diplo_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	diplo_list.custom_minimum_size = Vector2(0, 0)
	diplo_list.add_theme_constant_override("separation", 12)
	sc.add_child(diplo_list)

	var btns := HBoxContainer.new()
	btns.add_theme_constant_override("separation", 10)
	v.add_child(btns)
	var b_test := _big_button(Lang.t("Simulate Attack (Kronos)", "จำลองการโจมตี (โครนอส)"), Vector2(0, 50), 19)
	diplo_test_btn = b_test
	b_test.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UIH.style_btn(b_test, Color("#ff7a6b"), 8, 12, 6)
	b_test.pressed.connect(func():
		var kn := city._find_nation("kronos")
		var at_war: bool = not kn.is_empty() and (bool(kn["war"]) or bool(kn["attacked_us"]))
		if at_war:
			var e := city.diplo_reset_war("kronos")
			if e != "":
				_toast(e)
			flash_a = 0.0
			if flash != null:
				flash.color = Color(1, 1, 1, 0)
			shake_t = 0.0
			if cam != null:
				_update_cam()
			for sk in ["alarm", "quake"]:
				if sfx.has(sk):
					(sfx[sk] as AudioStreamPlayer).stop()
			for fx_e in fx_anims.duplicate():
				if fx_e.get("k", "") == "boom" or fx_e.get("k", "") == "move":
					_fx_free(fx_e)
			_drain_diplo()
		else:
			var e := city.diplo_force_raid("kronos")
			if e != "":
				_toast(e)
			_drain_diplo()
			_drop_destroyed()
		city.tick(false)
		_refresh()
		_refresh_diplo())
	var b_close := _big_button(Lang.t("Close", "ปิด"), Vector2(0, 50), 20)
	b_close.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UIH.style_btn(b_close, Color("#7fd6cf"), 8, 12, 6)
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
	if diplo_kpis.has("trade"):
		(diplo_kpis["trade"] as Label).text = "+$%d / %s" % [int(s.get("trade_rev", 0)), Lang.t("tick", "รอบ")]
		(diplo_kpis["embassy"] as Label).text = "%d" % int(s.get("embassy_n", 0))
		(diplo_kpis["radar"] as Label).text = "%d" % int(s.get("radar_n", 0))
		(diplo_kpis["sam"] as Label).text = "%d  (%s %d%%)" % [int(s.get("sam_n", 0)), Lang.t("intercept", "สกัดกั้น"), int(s.get("intercept_pct", 0))]
		(diplo_kpis["missile"] as Label).text = "%d / %d" % [int(s.get("missiles", 0)), int(s.get("missile_max", 0))]
	diplo_sum.text = Lang.t("Defensive Policy: No preemptive strikes — Retaliate only after being attacked or at war.", "หลักการป้องกัน: ห้ามเปิดฉากโจมตีก่อน — ปุ่ม 'ยิงตอบโต้' ใช้ได้เฉพาะเมื่อถูกโจมตีหรืออยู่ในภาวะสงคราม")
	if diplo_test_btn != null:
		var kn_ref := city._find_nation("kronos")
		var k_war: bool = not kn_ref.is_empty() and (bool(kn_ref["war"]) or bool(kn_ref["attacked_us"]))
		if k_war:
			diplo_test_btn.text = Lang.t("Cancel Raid / End War", "ยกเลิกจำลอง / หยุดสงคราม")
			UIH.style_btn(diplo_test_btn, Color("#f2c14e"), 8, 12, 6)
		else:
			diplo_test_btn.text = Lang.t("Simulate Attack (Kronos)", "จำลองการโจมตี (โครนอส)")
			UIH.style_btn(diplo_test_btn, Color("#ff7a6b"), 8, 12, 6)
	for ch in diplo_list.get_children():
		ch.queue_free()
	for n in city.nations:
		var nid := str(n["id"])
		var rel := int(n["rel"])
		var is_war := bool(n["war"])
		var accent := Color("#7fd6cf")
		if is_war or rel <= -50:
			accent = Color("#ff6b5e")
		elif rel < 0:
			accent = Color("#f2c14e")
		elif rel >= 20:
			accent = Color("#6de39b")

		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", _det_card_box(Color(0.13, 0.18, 0.25, 0.96), accent, 4))
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 8)
		card.add_child(vb)

		# Header row: nation name + status badge
		var hdr := HBoxContainer.new()
		hdr.add_theme_constant_override("separation", 8)
		vb.add_child(hdr)
		var nm_lbl := Label.new()
		nm_lbl.text = str(n["name"])
		nm_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nm_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		nm_lbl.add_theme_font_size_override("font_size", 20)
		nm_lbl.add_theme_color_override("font_color", accent.lightened(0.2))
		hdr.add_child(nm_lbl)

		var st_txt := city.nation_status_text(n)
		if bool(n["trade"]):
			st_txt += " · ค้าขายอยู่"
		if int(n["truce"]) > 0:
			st_txt += " · สงบศึก %d รอบ" % int(n["truce"])
		var pill := PanelContainer.new()
		pill.add_theme_stylebox_override("panel", UIH.hud_box(Color(accent.r, accent.g, accent.b, 0.18), Color(accent.r, accent.g, accent.b, 0.72), 1, 6, 10, 3))
		var pill_lbl := Label.new()
		pill_lbl.text = st_txt
		pill_lbl.add_theme_font_size_override("font_size", 14)
		pill_lbl.add_theme_color_override("font_color", accent.lightened(0.3))
		pill.add_child(pill_lbl)
		hdr.add_child(pill)

		# Stats row (clean second line, wraps safely)
		var stat_lbl := Label.new()
		stat_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		stat_lbl.text = Lang.t("Relation: %+d   ·   Strength: %d   ·   Goods: %s", "ความสัมพันธ์: %+d   ·   กำลังรบ: %d   ·   สินค้า: %s") % [rel, int(n["strength"]), str(n["good"])]
		stat_lbl.add_theme_font_size_override("font_size", 15)
		stat_lbl.add_theme_color_override("font_color", Color("#b8cbe0"))
		vb.add_child(stat_lbl)

		# 2x2 action grid (never overflows on portrait/narrow screens)
		var grid := GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 8)
		grid.add_theme_constant_override("v_separation", 8)
		vb.add_child(grid)

		var bg := _big_button(Lang.t("Gift (-$600)", "ของขวัญ (-$600)"), Vector2(0, 42), 16)
		bg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UIH.style_btn(bg, Color("#ffd98a"), 8, 10, 4)
		bg.pressed.connect(func():
			var e := city.diplo_gift(nid)
			if e != "": _play("error"); _toast(e)
			else: _play("coin"); _drain_diplo()
			city.tick(false); _refresh(); _refresh_diplo())

		var bt := _big_button(Lang.t("Stop Trade", "หยุดค้า") if bool(n["trade"]) else Lang.t("Open Trade", "เปิดการค้า"), Vector2(0, 42), 16)
		bt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UIH.style_btn(bt, Color("#6de39b"), 8, 10, 4)
		bt.pressed.connect(func():
			var e := city.diplo_trade(nid)
			if e != "": _play("error"); _toast(e)
			else: _play("quest"); _drain_diplo()
			city.tick(false); _refresh(); _refresh_diplo())

		var bp := _big_button(Lang.t("Truce (-$1500)", "สงบศึก (-$1500)"), Vector2(0, 42), 16)
		bp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UIH.style_btn(bp, Color("#f2c14e"), 8, 10, 4)
		bp.disabled = not is_war and rel > -20
		bp.pressed.connect(func():
			var e := city.diplo_truce(nid)
			if e != "": _play("error"); _toast(e)
			else: _play("unlock"); _drain_diplo()
			city.tick(false); _refresh(); _refresh_diplo())

		var can_retal := bool(n["attacked_us"]) or is_war
		var br := _big_button(Lang.t("Retaliate", "ยิงตอบโต้") if can_retal else Lang.t("Defense Only", "ห้ามเปิดก่อน"), Vector2(0, 42), 16)
		br.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UIH.style_btn(br, Color("#ff6b5e"), 8, 10, 4)
		br.disabled = (not can_retal) or (city.missile_stock <= 0)
		br.pressed.connect(func():
			var e := city.diplo_retaliate(nid)
			if e != "": _play("error"); _toast(e)
			else: _drain_diplo()
			city.tick(false); _refresh(); _refresh_diplo())

		grid.add_child(bg)
		grid.add_child(bt)
		grid.add_child(bp)
		grid.add_child(br)
		diplo_list.add_child(card)
	_scale_fonts_in(diplo_list, modal_font_scale)
	_set_scroll_passthrough(diplo_list)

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


func _make_lang_switch(min_sz: Vector2, fs: int) -> PanelContainer:
	var wrap := PanelContainer.new()
	wrap.custom_minimum_size = min_sz
	wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wrap.add_theme_stylebox_override("panel", UIH.hud_box(Color(0.08, 0.11, 0.16, 0.96), Color(0.32, 0.42, 0.56, 0.65), 1, 10, 4, 4))
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 4)
	wrap.add_child(hb)
	var pair := {}
	for item in [["en", "English"], ["th", "ไทย"]]:
		var code: String = item[0]
		var lbl: String = item[1]
		var b := Button.new()
		b.text = lbl
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.size_flags_vertical = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", fs)
		b.pressed.connect(func():
			if Lang.is_th() != (code == "th"):
				Lang.set_lang(code)
				_apply_lang()
				_play("click"))
		hb.add_child(b)
		pair[code] = b
	lang_switch_btns.append(pair)
	_sync_lang_switches()
	return wrap


func _sync_lang_switches() -> void:
	var cur := "th" if Lang.is_th() else "en"
	var sb_on := UIH.hud_box(Color(0.20, 0.27, 0.39, 1.0), Color("#ffd98a"), 1, 7, 10, 4)
	var sb_off := UIH.hud_box(Color(0.08, 0.11, 0.16, 0.0), Color(0, 0, 0, 0), 0, 7, 10, 4)
	var sb_hov := UIH.hud_box(Color(0.15, 0.20, 0.28, 0.85), Color(0.55, 0.65, 0.80, 0.35), 1, 7, 10, 4)
	for pair in lang_switch_btns:
		for code in ["en", "th"]:
			var b := pair.get(code) as Button
			if b == null or not is_instance_valid(b):
				continue
			var on: bool = (code == cur)
			var sb := sb_on if on else sb_off
			b.add_theme_stylebox_override("normal", sb)
			b.add_theme_stylebox_override("hover", sb_on if on else sb_hov)
			b.add_theme_stylebox_override("pressed", sb_on)
			b.add_theme_stylebox_override("focus", sb)
			var col := Color("#ffd98a") if on else Color("#9ab0c7")
			b.add_theme_color_override("font_color", col)
			b.add_theme_color_override("font_hover_color", Color("#ffe7ab") if on else Color("#eaf1fa"))
			b.add_theme_color_override("font_pressed_color", Color("#ffd98a"))


func _apply_lang() -> void:
	if menu_sub_lbl != null:
		menu_sub_lbl.text = "Six-Layer City Builder"
		menu_sub_lbl.visible = not Lang.is_th()
	if menu_tag_lbl != null:
		menu_tag_lbl.text = Lang.t("Moon / Atmosphere / Ground / Water / Underground / Underwater", "ดวงจันทร์ / บรรยากาศ / พื้นดิน / พื้นน้ำ / ใต้ดิน / ใต้น้ำ  บนโลกใบเดียว")
	if menu_buttons.has("back"):
		(menu_buttons["back"] as Button).text = Lang.t("Resume Game", "กลับเข้าเกม")
	if menu_buttons.has("make_test_gen"):
		(menu_buttons["make_test_gen"] as Button).text = Lang.t("Generate → Slot 5", "สร้าง → ช่อง 5")
	if menu_info != null:
		menu_info.text = Lang.t("Normal: Start $5000, disasters & insurance  ·  Sandbox: Unlimited money, no disasters", "ปกติ: เงินเริ่ม $5000 มีภัยพิบัติและประกัน  ·  Sandbox: เงินไม่จำกัด ไม่มีภัยพิบัติ")
	_sync_lang_switches()
	if menu_page_title != null:
		menu_page_title.text = Lang.t("Menu", "เมนู")
	for ci in mini(cat_tabs.size(), CATEGORIES.size()):
		(cat_tabs[ci] as Button).text = Lang.cat_name(CATEGORIES[ci][0])
	if cat_toggle_btn != null and cur_cat >= 0 and cur_cat < CATEGORIES.size():
		if cat_toggle_btn.has_meta("nl"):
			(cat_toggle_btn.get_meta("nl") as Label).text = Lang.cat_name(CATEGORIES[cur_cat][0])
		else:
			cat_toggle_btn.text = Lang.cat_name(CATEGORIES[cur_cat][0])
	for k in layer_btns:
		(layer_btns[k] as Button).text = Lang.layer_name(int(k))
	if layer_toggle_btn != null:
		layer_toggle_btn.text = Lang.layer_name(layer) + (" ▴" if (layer_drawer != null and layer_drawer.visible) else " ▾")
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
	_refresh_region_ui()
	_menu_refresh()
	_update_locks()
	_update_tracker()
	_refresh_text()
	if diplo_root != null and diplo_root.visible:
		_refresh_diplo()


func _on_globe_input(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		var mb := e as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			globe_dragging = mb.pressed
			globe_last_pos = mb.position
	elif e is InputEventMouseMotion and globe_dragging:
		var mm := e as InputEventMouseMotion
		globe_yaw += mm.relative.x * 0.012
		globe_pitch = clampf(globe_pitch + mm.relative.y * 0.010, -1.1, 1.1)
		globe_target_yaw = globe_yaw
		globe_target_pitch = globe_pitch
	elif e is InputEventScreenTouch:
		var st := e as InputEventScreenTouch
		globe_dragging = st.pressed
		globe_last_pos = st.position
	elif e is InputEventScreenDrag and globe_dragging:
		var sd := e as InputEventScreenDrag
		globe_yaw += sd.relative.x * 0.012
		globe_pitch = clampf(globe_pitch + sd.relative.y * 0.010, -1.1, 1.1)
		globe_target_yaw = globe_yaw
		globe_target_pitch = globe_pitch


func _select_region(rid: String) -> void:
	if not Regions.DATA.has(rid):
		rid = "coastal"
	selected_region = rid
	var cfg: Dictionary = Regions.get_cfg(rid)
	# หมุนลูกโลกให้หมุดของภูมิภาคหันเข้าหากล้อง (+Z)
	globe_target_yaw = -deg_to_rad(90.0 - float(cfg["lon"]))
	globe_target_pitch = deg_to_rad(float(cfg["lat"]))
	if in_menu and not menu_from_game and city != null and city.region != rid:
		city.region = rid
		city.generate(12345)
		_rebuild_world()
	_refresh_region_ui()


func _refresh_region_ui() -> void:
	if region_name_lbl == null:
		return
	var th := Lang.is_th()
	if region_hint_lbl != null:
		region_hint_lbl.text = Lang.t("Spin Globe · Select Region", "หมุนลูกโลก · เลือกภูมิภาค")
	for rid in region_btns:
		var rb: Button = region_btns[rid]
		var is_sel: bool = (str(rid) == selected_region)
		rb.text = ("▶ " if is_sel else "") + Regions.r_name(str(rid), th)
		rb.modulate = Color(1.0, 0.96, 0.78, 1.0) if is_sel else Color(0.82, 0.88, 0.96, 0.85)
	for rid in globe_pins:
		var pin: MeshInstance3D = globe_pins[rid]
		var active_p: bool = (str(rid) == selected_region)
		pin.scale = Vector3.ONE * (1.65 if active_p else 0.95)
	region_name_lbl.text = "%s  %s (%s)" % [Regions.r_name(selected_region, th), Regions.diff_stars(selected_region), Regions.r_diff(selected_region, th)]
	region_desc_lbl.text = Regions.r_desc(selected_region, th)
	region_meta_lbl.text = Regions.r_mods(selected_region, th) + "\n" + Lang.t("Start: Pick an empty slot → Normal / Sandbox", "เข้าแมพนี้: กด ปกติ / Sandbox ในช่องว่างทางขวา")


# ---------------------------------------------------------------- โหมดนายกเมือง (Third-Person Walk / Drive / Fly)
var tpv_btn: Button
var tpv_active := false
var tpv_mode := "walk"   # "walk" | "drive" | "fly"
var tpv_layer := 1
var tpv_pos := Vector3.ZERO
var tpv_yaw := 0.0
var tpv_pitch := -0.26
var tpv_node: MeshInstance3D
var tpv_overlay: Control
var tpv_joy_pad: Control
var tpv_joy_knob: Control
var tpv_joy := Vector2.ZERO
var tpv_joy_touch := -1
var tpv_joy_drag := false
var tpv_cam_touch := -1
var tpv_cam_drag := false
var tpv_fly_up := false
var tpv_fly_dn := false
var tpv_fly_box: HBoxContainer
var tpv_act_btn: Button
var tpv_act_kind := ""
var tpv_act_meta := ""
var tpv_act_cell := -1
var tpv_craft_kind := "car"
var tpv_info_lbl: Label
var tpv_saved_hud_vis := []
var photo_mode := false
var photo_btn: Button
var photo_exit_btn: Button
var photo_saved_vis := []
var weather_mmi: MultiMeshInstance3D
var weather_pts: Array[Vector3] = []
var weather_last := ""
var tpv_mission_pos := Vector3.ZERO
var tpv_mission_active := false
var tpv_mission_kind := ""
var tpv_mission_cd := 0.0
var tpv_beacon: MeshInstance3D
var tpv_inside := false
var tpv_interior_kind := ""
var tpv_interior_name := ""
var tpv_out_pos := Vector3.ZERO
var tpv_out_yaw := 0.0
var tpv_out_layer := 1
var tpv_int_root: Node3D
var tpv_int_half := Vector2(4.2, 4.2)
var tpv_int_action_pos := Vector3.ZERO
var tpv_int_exit_pos := Vector3.ZERO
var tpv_int_npcs: Array = []
var tpv_shoot_btn: Button
var tpv_shot_tracer: MeshInstance3D
var tpv_shot_t := 0.0
var tpv_shoot_cd := 0.0
var tpv_corpses_carried := 0
var tpv_int_cleared := false
var iso_cam := true
var iso_btn: Button
var int_tex_cache := {}
var prop_hydrant_mmi: MultiMeshInstance3D
var prop_mailbox_mmi: MultiMeshInstance3D
var prop_flower_mmi: MultiMeshInstance3D
const INTERIOR_ORIGIN := Vector3(0.0, -140.0, 0.0)


func _toggle_iso_cam() -> void:
	iso_cam = not iso_cam
	if iso_btn != null:
		iso_btn.text = Lang.t("🎥 Iso", "🎥 มุม Sims") if iso_cam else Lang.t("🌍 Globe", "🌍 มุมโลก")
	_update_cam()


func _make_int_tex(kind: String) -> ImageTexture:
	if int_tex_cache.has(kind):
		return int_tex_cache[kind]
	var sz := 64
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	for py in sz:
		for px in sz:
			var v := 1.0
			if kind == "tile":
				var gx := (px / 16) % 2
				var gy := (py / 16) % 2
				var edge := (px % 16 == 0) or (py % 16 == 0)
				v = 0.78 if edge else (1.0 if (gx ^ gy) == 0 else 0.88)
			elif kind == "wood":
				var plank := (py / 8)
				var seam := (py % 8 == 0) or ((px + plank * 19) % 32 == 0)
				v = 0.74 if seam else (0.92 + 0.08 * sin(float(px) * 0.25 + float(plank)))
			else: # brick
				var row := py / 8
				var mortar := (py % 8 == 0) or ((px + (row % 2) * 16) % 32 == 0)
				v = 0.76 if mortar else (0.94 + 0.06 * cos(float(px + row * 7) * 0.4))
			img.set_pixel(px, py, Color(v, v, v, 1.0))
	var tex := ImageTexture.create_from_image(img)
	int_tex_cache[kind] = tex
	return tex


func _build_street_props() -> void:
	for mmi_old in [prop_hydrant_mmi, prop_mailbox_mmi, prop_flower_mmi]:
		if mmi_old != null and is_instance_valid(mmi_old):
			(mmi_old as Node).queue_free()
	prop_hydrant_mmi = null
	prop_mailbox_mmi = null
	prop_flower_mmi = null
	if city == null or layer_roots.size() < 2:
		return
	var hyd_xf: Array[Transform3D] = []
	var mail_xf: Array[Transform3D] = []
	var flw_xf: Array[Transform3D] = []
	var base_y: float = Defs.LAYER_Y[1]
	for z in range(2, City.N - 2):
		for x in range(2, City.N - 2):
			var ci := city.idx(x, z, 1)
			var t := city.type[ci]
			if t == Defs.NONE:
				continue
			var h := (x * 73 + z * 37) % 19
			if (t == Defs.ROAD or t == Defs.CURVE) and h == 0 and hyd_xf.size() < 160:
				hyd_xf.append(Transform3D(Basis(), Vector3(x + 0.88, base_y + 0.13, z + 0.84)))
			elif (t == Defs.HOUSE or t == Defs.SHOP or t == Defs.MAYOR_HOUSE) and (h == 3 or h == 9) and mail_xf.size() < 180:
				mail_xf.append(Transform3D(Basis(), Vector3(x + 0.16, base_y + 0.18, z + 0.86)))
			if (t == Defs.HOUSE or t == Defs.PARK) and (h % 5 == 1) and flw_xf.size() < 240:
				flw_xf.append(Transform3D(Basis(), Vector3(x + 0.80, base_y + 0.08, z + 0.22)))
	var make_prop_mmi := func(xfs: Array[Transform3D], sz: Vector3, col: Color) -> MultiMeshInstance3D:
		if xfs.is_empty():
			return null
		var mmi := MultiMeshInstance3D.new()
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		var bm := BoxMesh.new()
		bm.size = sz
		mm.mesh = bm
		mm.instance_count = xfs.size()
		for k in xfs.size():
			mm.set_instance_transform(k, xfs[k])
		mmi.multimesh = mm
		var mat: BendMat = BendMat.make(false, false, false, false, col)
		mmi.material_override = mat
		layer_roots[1].add_child(mmi)
		return mmi
	prop_hydrant_mmi = make_prop_mmi.call(hyd_xf, Vector3(0.11, 0.26, 0.11), Color("#dc2626"))
	prop_mailbox_mmi = make_prop_mmi.call(mail_xf, Vector3(0.12, 0.36, 0.14), Color("#1d4ed8"))
	prop_flower_mmi = make_prop_mmi.call(flw_xf, Vector3(0.18, 0.14, 0.18), Color("#f97316"))


func _toggle_photo_mode() -> void:
	if tpv_active or in_menu or ui_root == null:
		return
	photo_mode = not photo_mode
	if photo_mode:
		photo_saved_vis.clear()
		for ch in ui_root.get_children():
			if ch != photo_exit_btn:
				photo_saved_vis.append([ch, ch.visible])
				ch.visible = false
		if photo_exit_btn != null:
			photo_exit_btn.visible = true
		if cursor != null:
			cursor.visible = false
	else:
		if photo_exit_btn != null:
			photo_exit_btn.visible = false
		for pair in photo_saved_vis:
			if is_instance_valid(pair[0]):
				(pair[0] as Control).visible = bool(pair[1])
		photo_saved_vis.clear()


func _update_weather(delta: float) -> void:
	if city == null:
		return
	var w: String = city.weather
	var cur_l: int = tpv_layer if tpv_active else layer
	if w == "clear" or cur_l == 4:
		if weather_mmi != null:
			weather_mmi.visible = false
		return
	if weather_mmi == null:
		weather_mmi = MultiMeshInstance3D.new()
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		var bm := BoxMesh.new()
		bm.size = Vector3(0.03, 0.45, 0.03)
		mm.mesh = bm
		mm.instance_count = 180
		weather_mmi.multimesh = mm
		var wmat := StandardMaterial3D.new()
		wmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		wmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		weather_mmi.material_override = wmat
		add_child(weather_mmi)
		weather_pts.clear()
		for _i in 180:
			weather_pts.append(Vector3(randf_range(-18.0, 18.0), randf_range(0.0, 18.0), randf_range(-18.0, 18.0)))
	if weather_last != w:
		weather_last = w
		var bm2 := weather_mmi.multimesh.mesh as BoxMesh
		var mat2 := weather_mmi.material_override as StandardMaterial3D
		if w == "rain":
			bm2.size = Vector3(0.025, 0.55, 0.025)
			mat2.albedo_color = Color(0.65, 0.82, 1.0, 0.55)
		elif w == "snow":
			bm2.size = Vector3(0.08, 0.08, 0.08)
			mat2.albedo_color = Color(0.95, 0.98, 1.0, 0.82)
		else:
			bm2.size = Vector3(0.14, 0.07, 0.14)
			mat2.albedo_color = Color(0.86, 0.68, 0.42, 0.48)
	weather_mmi.visible = true
	var anchor := tpv_pos if tpv_active else focus
	var mm_ref := weather_mmi.multimesh
	for i in weather_pts.size():
		var p: Vector3 = weather_pts[i]
		if w == "rain":
			p.y -= 18.0 * delta
		elif w == "snow":
			p.y -= 3.2 * delta
			p.x += sin(float(i) + day_t * 40.0) * 1.2 * delta
		else:
			p.x += 16.0 * delta
			p.y -= 1.5 * delta
		if p.y < 0.0:
			p.y += 18.0
		if p.x > 18.0:
			p.x -= 36.0
		elif p.x < -18.0:
			p.x += 36.0
		weather_pts[i] = p
		mm_ref.set_instance_transform(i, Transform3D(Basis(), anchor + p))


func _build_tpv_ui() -> void:
	if tpv_overlay != null:
		return
	tpv_overlay = Control.new()
	tpv_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	tpv_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tpv_overlay.visible = false
	ui_root.add_child(tpv_overlay)

	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 8)
	top_bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	top_bar.offset_left = -460.0
	top_bar.offset_right = -16.0
	top_bar.offset_top = 48.0
	top_bar.alignment = BoxContainer.ALIGNMENT_END
	tpv_overlay.add_child(top_bar)

	tpv_info_lbl = Label.new()
	tpv_info_lbl.add_theme_font_size_override("font_size", 18)
	tpv_info_lbl.add_theme_color_override("font_color", Color("#f6c24a"))
	top_bar.add_child(tpv_info_lbl)

	var exit_b := _big_button(Lang.t("Exit Stroll", "✕ กลับโหมดผู้ว่าฯ"), Vector2(180, 44), 17)
	UIH.style_btn(exit_b, Color("#da3832"), 9, 12, 6, true)
	exit_b.pressed.connect(_exit_tpv)
	top_bar.add_child(exit_b)

	# Virtual Joystick ฝั่งซ้ายล่าง (จับ gui_input โดยตรงเพื่อไม่ให้ถูก GUI กลืน event)
	tpv_joy_pad = Panel.new()
	tpv_joy_pad.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	tpv_joy_pad.offset_left = 26.0
	tpv_joy_pad.offset_right = 174.0
	tpv_joy_pad.offset_top = -178.0
	tpv_joy_pad.offset_bottom = -30.0
	var jst := StyleBoxFlat.new()
	jst.bg_color = Color(0.08, 0.11, 0.16, 0.58)
	jst.border_color = Color(0.96, 0.76, 0.29, 0.65)
	jst.set_border_width_all(2)
	jst.set_corner_radius_all(74)
	tpv_joy_pad.add_theme_stylebox_override("panel", jst)
	tpv_joy_pad.mouse_filter = Control.MOUSE_FILTER_STOP
	tpv_joy_pad.gui_input.connect(_on_tpv_joy_gui)
	tpv_overlay.add_child(tpv_joy_pad)

	tpv_joy_knob = Panel.new()
	tpv_joy_knob.size = Vector2(56, 56)
	tpv_joy_knob.position = Vector2(46, 46)
	var kst := StyleBoxFlat.new()
	kst.bg_color = Color(0.96, 0.76, 0.29, 0.88)
	kst.set_corner_radius_all(28)
	tpv_joy_knob.add_theme_stylebox_override("panel", kst)
	kst.set_corner_radius_all(28)
	tpv_joy_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tpv_joy_pad.add_child(tpv_joy_knob)

	# ปุ่มโต้ตอบ / ขึ้น-ลงรถ / ขึ้น-ลงเครื่อง ฝั่งขวาล่าง
	var rb := VBoxContainer.new()
	rb.add_theme_constant_override("separation", 8)
	rb.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	rb.offset_left = -360.0
	rb.offset_right = -20.0
	rb.offset_top = -190.0
	rb.offset_bottom = -26.0
	rb.alignment = BoxContainer.ALIGNMENT_END
	rb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tpv_overlay.add_child(rb)

	tpv_shoot_btn = _big_button(Lang.t("🔫 Shoot", "🔫 ยิงปืน"), Vector2(180, 48), 18)
	UIH.style_btn(tpv_shoot_btn, Color("#da3832"), 10, 12, 6, true)
	tpv_shoot_btn.visible = false
	tpv_shoot_btn.pressed.connect(_tpv_shoot)
	rb.add_child(tpv_shoot_btn)

	tpv_act_btn = _big_button("", Vector2(280, 48), 17)
	UIH.style_btn(tpv_act_btn, Color("#43938f"), 10, 12, 6, true)
	tpv_act_btn.visible = false
	tpv_act_btn.pressed.connect(_tpv_interact)
	rb.add_child(tpv_act_btn)

	tpv_fly_box = HBoxContainer.new()
	tpv_fly_box.add_theme_constant_override("separation", 8)
	tpv_fly_box.alignment = BoxContainer.ALIGNMENT_END
	tpv_fly_box.visible = false
	rb.add_child(tpv_fly_box)
	var up_b := _big_button(Lang.t("▲ Up", "▲ ขึ้น"), Vector2(105, 44), 17)
	UIH.style_btn(up_b, Color("#306fc7"), 9, 10, 6, true)
	up_b.button_down.connect(func(): tpv_fly_up = true)
	up_b.button_up.connect(func(): tpv_fly_up = false)
	tpv_fly_box.add_child(up_b)
	var dn_b := _big_button(Lang.t("▼ Down", "▼ ลง"), Vector2(105, 44), 17)
	UIH.style_btn(dn_b, Color("#306fc7"), 9, 10, 6, true)
	dn_b.button_down.connect(func(): tpv_fly_dn = true)
	dn_b.button_up.connect(func(): tpv_fly_dn = false)
	tpv_fly_box.add_child(dn_b)


func _on_tpv_joy_gui(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		var st := e as InputEventScreenTouch
		if st.pressed:
			tpv_joy_touch = st.index
			_tpv_update_joy_local(st.position)
		elif st.index == tpv_joy_touch:
			tpv_joy_touch = -1
			tpv_joy = Vector2.ZERO
			tpv_joy_knob.position = Vector2(46, 46)
	elif e is InputEventScreenDrag:
		var sd := e as InputEventScreenDrag
		if sd.index == tpv_joy_touch:
			_tpv_update_joy_local(sd.position)
	elif e is InputEventMouseButton:
		var mb := e as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			tpv_joy_drag = mb.pressed
			if mb.pressed:
				_tpv_update_joy_local(mb.position)
			else:
				tpv_joy = Vector2.ZERO
				tpv_joy_knob.position = Vector2(46, 46)
	elif e is InputEventMouseMotion and tpv_joy_drag:
		_tpv_update_joy_local((e as InputEventMouseMotion).position)


func _tpv_update_joy_local(local_p: Vector2) -> void:
	var sz := tpv_joy_pad.size
	var center := sz * 0.5
	var v := (local_p - center) / maxf(1.0, sz.x * 0.42)
	if v.length() > 1.0:
		v = v.normalized()
	tpv_joy = v
	tpv_joy_knob.position = center + v * (sz.x * 0.32) - tpv_joy_knob.size * 0.5


func _enter_tpv() -> void:
	if in_menu or city == null:
		return
	_build_tpv_ui()
	if sub_view:
		sub_view = false
		_apply_sub_view()
	_sel_clear()
	_clear_bp()
	cursor.visible = false
	tpv_active = true
	tpv_saved_hud_vis.clear()
	for ch in ui_root.get_children():
		if ch != tpv_overlay:
			tpv_saved_hud_vis.append([ch, ch.visible])
			ch.visible = false
	tpv_overlay.visible = true
	# หาจุดเกิด: บ้านพักนายก -> สำนักนายก -> ศูนย์ราชการ -> จุดกล้องมอง
	var spawn_i := -1
	for target_t in [Defs.MAYOR_HOUSE, Defs.PM_OFFICE, Defs.GOV_CENTER]:
		for i in nodes:
			if city.type[i] == target_t:
				spawn_i = i
				break
		if spawn_i >= 0:
			break
	if spawn_i >= 0:
		tpv_layer = city.lk(spawn_i)
		if tpv_layer != layer:
			_set_layer(tpv_layer)
		var sx := city.lx(spawn_i)
		var sz := city.lz(spawn_i)
		var best_sp := _cell_center(spawn_i) + Vector3(0.0, 0.05, 0.0)
		var found_road := false
		var dirs: Array[Vector2i] = [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(1, -1), Vector2i(-1, -1)]
		for d in dirs:
			var nx: int = sx + d.x
			var nz: int = sz + d.y
			if city.inb(nx, nz):
				var ni := city.idx(nx, nz, tpv_layer)
				if Defs.is_road(city.type[ni]):
					best_sp = _cell_center(ni) + Vector3(0.0, 0.05, 0.0)
					found_road = true
					break
				elif not found_road and _tpv_can_step(nx + _layer_off(tpv_layer) + 0.5, nz + 0.5):
					best_sp = _cell_center(ni) + Vector3(0.0, 0.05, 0.0)
		tpv_pos = best_sp
		tpv_yaw = 0.0
	else:
		tpv_layer = layer
		tpv_pos = Vector3(focus.x, Defs.LAYER_Y[tpv_layer] + 0.05, focus.z)
		tpv_yaw = yaw
	if tpv_node == null:
		tpv_node = _mi()
		tpv_node.material_override = mat_vc
		add_child(tpv_node)
	tpv_node.visible = true
	_set_tpv_mode("walk")
	_update_tpv_cam()
	_toast(Lang.t("Mayor Mode: Walk, Drive, or Fly around your city!", "โหมดนายกเมือง: เดิน ขับรถ หรือบินชมเมืองได้แล้ว (สร้างบ้านพักนายก/สำนักนายกเพื่อโต้ตอบ)"))


func _exit_tpv() -> void:
	if not tpv_active:
		return
	if tpv_inside:
		_exit_interior()
	tpv_active = false
	tpv_joy = Vector2.ZERO
	tpv_joy_touch = -1
	tpv_cam_touch = -1
	tpv_cam_drag = false
	tpv_fly_up = false
	tpv_fly_dn = false
	if tpv_overlay != null:
		tpv_overlay.visible = false
	if tpv_node != null:
		tpv_node.visible = false
	if tpv_beacon != null:
		tpv_beacon.visible = false
	tpv_mission_active = false
	for pair in tpv_saved_hud_vis:
		if is_instance_valid(pair[0]):
			(pair[0] as Control).visible = bool(pair[1])
	tpv_saved_hud_vis.clear()
	focus = Vector3(tpv_pos.x, Defs.LAYER_Y[layer], tpv_pos.z)
	_update_cam()


func _set_tpv_mode(m: String, craft: String = "car") -> void:
	tpv_mode = m
	tpv_craft_kind = craft
	if tpv_fly_box != null:
		tpv_fly_box.visible = (m == "fly")
	var base_y: float = Defs.LAYER_Y[tpv_layer] + 0.05
	if m != "fly":
		tpv_pos.y = base_y
	elif tpv_pos.y < base_y + 1.2:
		tpv_pos.y = base_y + 2.2
	if tpv_node != null:
		match m:
			"walk":
				if not mesh_cache.has("mayor_av"):
					mesh_cache["mayor_av"] = LP.mayor_avatar()
				tpv_node.mesh = mesh_cache["mayor_av"]
				tpv_node.scale = Vector3.ONE * 0.48   # สเกลเท่าคนเดินจริงบนถนน
			"drive":
				tpv_node.mesh = _mover_mesh(craft)
				tpv_node.scale = Vector3.ONE * 1.0    # สเกลเท่าพอดิบพอดีกับเลนถนนจริง
			"fly":
				tpv_node.mesh = _craft_mesh(craft, 0)
				tpv_node.scale = Vector3.ONE * 1.2
	if tpv_info_lbl != null:
		var m_lbl := Lang.t("Walking", "กำลังเดิน") if m == "walk" else (Lang.t("Driving", "กำลังขับรถ") if m == "drive" else Lang.t("Flying", "กำลังบิน"))
		tpv_info_lbl.text = "%s · %s" % [Lang.layer_name(tpv_layer), m_lbl]


func _tpv_can_step(wx: float, wz: float) -> bool:
	var gx := int(floor(wx - _layer_off(tpv_layer)))
	var gz := int(floor(wz))
	if not city.inb(gx, gz):
		return false
	var ci := city.idx(gx, gz, tpv_layer)
	var t := city.type[ci]
	if t != Defs.NONE:
		return Defs.is_road(t) or t == Defs.LIFT or t == Defs.CAR_GATE or t == Defs.PARK
	var tr := city.terrain[ci]
	return tr != Defs.T_WATER and tr != Defs.T_MOUNTAIN and tr != Defs.T_LAND


func _add_int_box(parent: Node3D, pos: Vector3, sz: Vector3, col: Color, unshaded: bool = false, tex_kind: String = "") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	if tex_kind != "":
		mat.albedo_texture = _make_int_tex(tex_kind)
		mat.uv1_triplanar = true
		mat.uv1_scale = Vector3(0.45, 0.45, 0.45)
	mat.roughness = 0.85
	if unshaded:
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


func _add_int_npc(parent: Node3D, pos: Vector3, shirt: Color, pants: Color, yaw_ang: float = 0.0, role: String = "work") -> void:
	var npc := Node3D.new()
	npc.position = pos
	npc.rotation.y = yaw_ang
	parent.add_child(npc)
	_add_int_box(npc, Vector3(0, 0.20, 0), Vector3(0.18, 0.40, 0.14), pants)
	_add_int_box(npc, Vector3(0, 0.54, 0), Vector3(0.24, 0.30, 0.16), shirt)
	var arm_l := _add_int_box(npc, Vector3(-0.16, 0.52, 0), Vector3(0.07, 0.26, 0.07), shirt)
	var arm_r := _add_int_box(npc, Vector3(0.16, 0.52, 0), Vector3(0.07, 0.26, 0.07), shirt)
	_add_int_box(npc, Vector3(0, 0.78, 0), Vector3(0.16, 0.16, 0.16), Color("#f1c27d"))
	_add_int_box(npc, Vector3(0, 0.87, 0), Vector3(0.17, 0.05, 0.17), Color("#1e293b"))
	tpv_int_npcs.append({
		"n": npc, "arm_l": arm_l, "arm_r": arm_r, "role": role,
		"base_y": pos.y, "base_yaw": yaw_ang, "tgt": pos,
		"wait": randf_range(0.3, 1.8), "sp": randf_range(0.75, 1.25), "ph": randf_range(0.0, TAU)
	})


func _update_int_npcs(delta: float) -> void:
	if not tpv_inside or tpv_int_npcs.is_empty():
		return
	var lim_x := maxf(1.2, tpv_int_half.x - 1.1)
	var lim_z := maxf(1.2, tpv_int_half.y - 1.1)
	for entry in tpv_int_npcs:
		var d: Dictionary = entry
		var npc: Node3D = d["n"]
		if not is_instance_valid(npc):
			continue
		var arm_l: MeshInstance3D = d["arm_l"]
		var arm_r: MeshInstance3D = d["arm_r"]
		var role: String = d["role"]
		var ph: float = float(d["ph"]) + delta * (7.5 if role == "walk" else (9.0 if role == "boxer" else 3.2))
		d["ph"] = ph
		if role == "corpse":
			continue
		if role == "zombie":
			var zp: Vector3 = npc.position
			var p_rel := tpv_pos - INTERIOR_ORIGIN
			var zdiff := Vector3(p_rel.x - zp.x, 0.0, p_rel.z - zp.z)
			if zdiff.length() > 0.75:
				var zstep := zdiff.normalized() * 0.65 * delta
				zp += zstep
				zp.x = clampf(zp.x, -lim_x, lim_x)
				zp.z = clampf(zp.z, -lim_z, lim_z)
				zp.y = float(d["base_y"]) + absf(sin(ph)) * 0.04
				npc.position = zp
				npc.rotation.y = lerp_angle(npc.rotation.y, atan2(zdiff.x, zdiff.z), minf(1.0, delta * 5.0))
			arm_l.rotation.x = -1.35 + sin(ph) * 0.15
			arm_r.rotation.x = -1.35 - sin(ph) * 0.15
		elif role == "work":
			npc.rotation.y = float(d["base_yaw"]) + sin(ph * 0.45) * 0.22
			arm_l.rotation.x = -0.35 + sin(ph) * 0.28
			arm_r.rotation.x = -0.35 + cos(ph) * 0.28
		elif role == "boxer":
			npc.position.y = float(d["base_y"]) + absf(sin(ph * 1.4)) * 0.08
			arm_l.rotation.x = -1.1 + maxf(0.0, sin(ph)) * 0.85
			arm_r.rotation.x = -1.1 + maxf(0.0, -sin(ph)) * 0.85
		else:
			var wt: float = float(d["wait"])
			if wt > 0.0:
				d["wait"] = wt - delta
				arm_l.rotation.x = lerpf(arm_l.rotation.x, 0.0, minf(1.0, delta * 6.0))
				arm_r.rotation.x = lerpf(arm_r.rotation.x, 0.0, minf(1.0, delta * 6.0))
			else:
				var p: Vector3 = npc.position
				var tgt: Vector3 = d["tgt"]
				var diff := Vector3(tgt.x - p.x, 0.0, tgt.z - p.z)
				if diff.length() < 0.2:
					d["tgt"] = Vector3(randf_range(-lim_x, lim_x), float(d["base_y"]), randf_range(-lim_z * 0.7, lim_z * 0.85))
					d["wait"] = randf_range(0.8, 2.6)
				else:
					var step := diff.normalized() * float(d["sp"]) * delta
					p = tgt if step.length() >= diff.length() else (p + step)
					p.y = float(d["base_y"]) + absf(sin(ph)) * 0.04
					npc.position = p
					npc.rotation.y = lerp_angle(npc.rotation.y, atan2(diff.x, diff.z), minf(1.0, delta * 6.0))
					arm_l.rotation.x = sin(ph) * 0.55
					arm_r.rotation.x = -sin(ph) * 0.55


func _enter_interior(kind: String, bname: String) -> void:
	if tpv_inside:
		return
	tpv_out_pos = tpv_pos
	tpv_out_yaw = tpv_yaw
	tpv_out_layer = tpv_layer
	tpv_interior_kind = kind
	tpv_interior_name = bname
	tpv_inside = true
	_set_tpv_mode("walk")
	if tpv_int_root != null and is_instance_valid(tpv_int_root):
		tpv_int_root.queue_free()
	tpv_int_npcs.clear()
	tpv_int_root = Node3D.new()
	tpv_int_root.position = INTERIOR_ORIGIN
	add_child(tpv_int_root)
	var hw := 8.5 if kind in ["palace", "airport", "muaythai", "zoo"] else (7.2 if kind in ["shop", "temple", "office", "hospital", "school"] else 6.2)
	var hd := 9.2 if kind in ["palace", "airport", "muaythai", "zoo"] else (7.8 if kind in ["shop", "temple", "office", "hospital", "school"] else 6.6)
	tpv_int_half = Vector2(hw, hd)
	var wall_h := 4.4 if hw >= 8.0 else 3.8
	var floor_col := Color("#cbd5e1")
	var wall_col := Color("#e2e8f0")
	match kind:
		"mayor_house":
			floor_col = Color("#b08968"); wall_col = Color("#fef3c7")
		"office":
			floor_col = Color("#d6d3d1"); wall_col = Color("#f1f5f9")
		"shop":
			floor_col = Color("#e2e8f0"); wall_col = Color("#f8fafc")
		"temple":
			floor_col = Color("#991b1b"); wall_col = Color("#fef9c3")
		"muaythai":
			floor_col = Color("#334155"); wall_col = Color("#1e293b")
		"hotel":
			floor_col = Color("#e7e5e4"); wall_col = Color("#fef3c7")
		"military":
			floor_col = Color("#374151"); wall_col = Color("#1f2937")
		"palace":
			floor_col = Color("#7f1d1d"); wall_col = Color("#fffbeb")
		"hospital":
			floor_col = Color("#f0fdfa"); wall_col = Color("#e2e8f0")
		"school":
			floor_col = Color("#d6ccc2"); wall_col = Color("#fef9c3")
		"airport":
			floor_col = Color("#cbd5e1"); wall_col = Color("#e0f2fe")
		"police_fire":
			floor_col = Color("#475569"); wall_col = Color("#e2e8f0")
		"zoo":
			floor_col = Color("#1e3a5f"); wall_col = Color("#0f172a")
	# พื้นลายกระเบื้อง/ไม้ + ผนังหลัง/ข้างสูง + ผนังหน้า Cutaway เตี้ยแบบ The Sims 1
	var ftex := "wood" if kind in ["mayor_house", "temple", "palace", "school"] else "tile"
	_add_int_box(tpv_int_root, Vector3(0, -0.06, 0), Vector3(hw * 2.0 + 0.4, 0.12, hd * 2.0 + 0.4), floor_col, false, ftex)
	_add_int_box(tpv_int_root, Vector3(0, wall_h * 0.5, -hd), Vector3(hw * 2.0 + 0.2, wall_h, 0.18), wall_col, false, "brick")
	_add_int_box(tpv_int_root, Vector3(0, 0.18, hd), Vector3(hw * 2.0 + 0.2, 0.36, 0.18), wall_col, false, "brick")
	_add_int_box(tpv_int_root, Vector3(-hw, wall_h * 0.5, 0), Vector3(0.18, wall_h, hd * 2.0), wall_col, false, "brick")
	_add_int_box(tpv_int_root, Vector3(hw, wall_h * 0.5, 0), Vector3(0.18, wall_h, hd * 2.0), wall_col, false, "brick")
	# ไฟส่องสว่างภายในอาคาร 2 จุดให้สว่างทั่วห้องใหญ่
	var is_apoc_danger := (city != null and city.region == "apocalypse" and (tpv_act_cell < 0 or not city.in_safe_zone(tpv_act_cell)))
	var is_apoc_safe := (city != null and city.region == "apocalypse" and not is_apoc_danger)
	tpv_int_cleared = not is_apoc_danger
	for lz in [-hd * 0.35, hd * 0.35]:
		var light := OmniLight3D.new()
		light.position = Vector3(0, wall_h - 0.35, lz)
		light.omni_range = 22.0
		light.light_energy = 0.85 if is_apoc_danger else 1.5
		light.light_color = Color("#ef4444") if is_apoc_danger else (Color("#fde68a") if is_apoc_safe else (Color("#fffbeb") if kind != "military" and kind != "zoo" else (Color("#dcfce7") if kind == "military" else Color("#bae6fd"))))
		tpv_int_root.add_child(light)
	# ประตูทางออกสีเขียวเรืองแสง
	_add_int_box(tpv_int_root, Vector3(0, 0.72, hd - 0.12), Vector3(1.1, 1.44, 0.08), Color("#166534"))
	_add_int_box(tpv_int_root, Vector3(0, 1.56, hd - 0.14), Vector3(0.76, 0.18, 0.08), Color("#22c55e"), true)
	tpv_int_exit_pos = INTERIOR_ORIGIN + Vector3(0, 0.05, hd - 0.65)
	tpv_int_action_pos = INTERIOR_ORIGIN + Vector3(0, 0.05, -1.6)
	# เฟอร์นิเจอร์และ NPC เฉพาะแต่ละประเภทอาคาร
	match kind:
		"mayor_house":
			_add_int_box(tpv_int_root, Vector3(0, 0.02, -0.4), Vector3(3.4, 0.02, 2.4), Color("#306fc7"))   # พรม
			_add_int_box(tpv_int_root, Vector3(-1.8, 0.28, -2.0), Vector3(1.5, 0.56, 2.1), Color("#1e40af")) # เตียงนอน
			_add_int_box(tpv_int_root, Vector3(-1.8, 0.60, -2.7), Vector3(1.3, 0.14, 0.45), Color("#f8fafc")) # หมอน
			_add_int_box(tpv_int_root, Vector3(1.5, 0.26, -0.8), Vector3(1.9, 0.42, 0.75), Color("#b45309")) # โซฟา
			_add_int_box(tpv_int_root, Vector3(1.5, 0.52, -1.1), Vector3(1.9, 0.36, 0.18), Color("#92400e"))
			_add_int_box(tpv_int_root, Vector3(1.5, 0.22, 0.4), Vector3(1.1, 0.28, 0.6), Color("#78350f"))   # โต๊ะกลาง
			_add_int_box(tpv_int_root, Vector3(1.5, 0.55, 1.9), Vector3(1.4, 0.75, 0.10), Color("#0f172a"))  # ทีวี
			_add_int_box(tpv_int_root, Vector3(0, 0.36, -2.7), Vector3(1.5, 0.72, 0.7), Color("#78350f"))    # โต๊ะทำงาน
			tpv_int_action_pos = INTERIOR_ORIGIN + Vector3(-1.0, 0.05, -2.0)
		"office":
			_add_int_box(tpv_int_root, Vector3(0, 0.02, 0.3), Vector3(1.6, 0.02, hd * 1.6), Color("#b91c1c")) # พรมแดง
			_add_int_box(tpv_int_root, Vector3(0, 0.40, -2.2), Vector3(2.4, 0.80, 0.95), Color("#78350f"))    # โต๊ะผู้ว่าฯ
			_add_int_box(tpv_int_root, Vector3(0, 0.50, -3.1), Vector3(0.7, 1.0, 0.6), Color("#1e293b"))      # เก้าอี้ผู้บริหาร
			_add_int_box(tpv_int_root, Vector3(-2.6, 0.75, -3.6), Vector3(0.08, 1.5, 0.08), Color("#f6c24a")) # เสาธง
			_add_int_box(tpv_int_root, Vector3(-2.1, 1.25, -3.6), Vector3(0.9, 0.55, 0.04), Color("#1d4ed8")) # ธง
			_add_int_box(tpv_int_root, Vector3(2.2, 0.42, -0.5), Vector3(1.6, 0.84, 1.2), Color("#0f766e"))   # โต๊ะแผนที่เมือง
			_add_int_npc(tpv_int_root, Vector3(-1.6, 0.0, -1.6), Color("#f8fafc"), Color("#1e293b"), 0.5)
			tpv_int_action_pos = INTERIOR_ORIGIN + Vector3(0, 0.05, -1.3)
		"shop":
			# คาเฟ่/ร้านอาหาร Retro: เคาน์เตอร์ยาว + ตู้โชว์ + โต๊ะอาหาร + โคมไฟแสงอุ่น + ต้นไม้กระถาง
			for sx in [-3.8, -1.2, 1.4]:
				_add_int_box(tpv_int_root, Vector3(sx, 0.52, -1.8), Vector3(0.55, 1.04, 2.8), Color("#78350f"), false, "wood")
				_add_int_box(tpv_int_root, Vector3(sx, 0.78, -1.8), Vector3(0.60, 0.16, 2.6), Color("#f59e0b"))
			for tx in [-4.0, 0.0, 4.0]:
				_add_int_box(tpv_int_root, Vector3(tx, 0.36, 2.6), Vector3(1.4, 0.08, 1.1), Color("#fef3c7"))
				_add_int_box(tpv_int_root, Vector3(tx, 0.18, 2.6), Vector3(0.16, 0.36, 0.16), Color("#475569"))
				_add_int_box(tpv_int_root, Vector3(tx, 0.56, 2.6), Vector3(0.24, 0.22, 0.24), Color("#fbbf24"), true)  # โคมไฟตั้งโต๊ะ
				_add_int_box(tpv_int_root, Vector3(tx - 0.95, 0.25, 2.6), Vector3(0.45, 0.50, 0.95), Color("#ea580c")) # เก้าอี้บูธส้ม
				_add_int_box(tpv_int_root, Vector3(tx + 0.95, 0.25, 2.6), Vector3(0.45, 0.50, 0.95), Color("#ea580c"))
			_add_int_box(tpv_int_root, Vector3(0, 0.45, -4.6), Vector3(6.8, 0.90, 0.85), Color("#b45309"), false, "wood") # เคาน์เตอร์ยาว
			_add_int_box(tpv_int_root, Vector3(0, 0.92, -4.6), Vector3(6.9, 0.06, 0.92), Color("#fef3c7"))
			_add_int_box(tpv_int_root, Vector3(-2.0, 1.08, -4.6), Vector3(1.2, 0.30, 0.65), Color("#bae6fd"))             # ตู้โชว์
			_add_int_box(tpv_int_root, Vector3(1.2, 1.04, -4.6), Vector3(0.45, 0.24, 0.35), Color("#1e293b"))              # เครื่องคิดเงิน
			_add_int_box(tpv_int_root, Vector3(5.6, 0.30, -5.8), Vector3(0.55, 0.60, 0.55), Color("#78350f"))              # กระถางต้นไม้
			_add_int_box(tpv_int_root, Vector3(5.6, 0.90, -5.8), Vector3(0.75, 0.70, 0.75), Color("#15803d"))
			_add_int_npc(tpv_int_root, Vector3(-1.2, 0.0, -5.3), Color("#f8fafc"), Color("#1e293b"), 0.0)
			_add_int_npc(tpv_int_root, Vector3(1.2, 0.0, -5.3), Color("#ef4444"), Color("#1e293b"), 0.0)
			_add_int_npc(tpv_int_root, Vector3(-1.3, 0.0, 0.6), Color("#ec4899"), Color("#334155"), -1.2)
			tpv_int_action_pos = INTERIOR_ORIGIN + Vector3(0, 0.05, -3.5)
		"temple":
			# พรมแดงทางเดินกลางอุโบสถ + เสาแดงลายทองสองแถว
			_add_int_box(tpv_int_root, Vector3(0, 0.02, 0.6), Vector3(2.4, 0.02, hd * 1.65), Color("#dc2626"))
			for px in [-4.4, 4.4]:
				for pz in [-5.0, -2.0, 1.0, 4.0]:
					_add_int_box(tpv_int_root, Vector3(px, wall_h * 0.5, pz), Vector3(0.42, wall_h, 0.42), Color("#991b1b"))
					_add_int_box(tpv_int_root, Vector3(px, 0.22, pz), Vector3(0.54, 0.44, 0.54), Color("#f6c24a"))
					_add_int_box(tpv_int_root, Vector3(px, wall_h - 0.22, pz), Vector3(0.54, 0.36, 0.54), Color("#f6c24a"))
			# แท่นชุกชี 3 ชั้น + ซุ้มเรือนแก้ว + พระประธานทองคำ + พระอัครสาวกซ้าย-ขวา
			_add_int_box(tpv_int_root, Vector3(0, 0.35, -5.6), Vector3(4.2, 0.70, 2.2), Color("#b45309"))
			_add_int_box(tpv_int_root, Vector3(0, 0.85, -5.6), Vector3(3.0, 0.36, 1.6), Color("#d97706"))
			_add_int_box(tpv_int_root, Vector3(0, 1.15, -5.6), Vector3(1.8, 0.24, 1.1), Color("#f59e0b"))
			_add_int_box(tpv_int_root, Vector3(0, 2.25, -6.2), Vector3(2.2, 2.3, 0.14), Color("#eab308"), true)    # ซุ้มเรือนแก้ว
			_add_int_box(tpv_int_root, Vector3(0, 1.78, -5.5), Vector3(1.15, 1.05, 0.82), Color("#fbbf24"), true)  # องค์พระประธาน
			_add_int_box(tpv_int_root, Vector3(0, 2.52, -5.5), Vector3(0.46, 0.48, 0.46), Color("#fcd34d"), true)  # พระเศียร
			_add_int_box(tpv_int_root, Vector3(0, 2.92, -5.5), Vector3(0.14, 0.34, 0.14), Color("#fef08a"), true)  # พระเกศแหลม
			for sx in [-1.15, 1.15]:
				_add_int_box(tpv_int_root, Vector3(sx, 1.32, -5.3), Vector3(0.42, 0.52, 0.36), Color("#fbbf24"), true) # พระอัครสาวก
				_add_int_box(tpv_int_root, Vector3(sx, 1.68, -5.3), Vector3(0.22, 0.22, 0.22), Color("#fcd34d"), true)
			# โต๊ะหมู่บูชา + แจกันดอกบัว + เชิงเทียนเปลวไฟ + กระถางธูป
			_add_int_box(tpv_int_root, Vector3(0, 0.28, -3.5), Vector3(2.1, 0.56, 0.95), Color("#78350f"))         # โต๊ะหมู่ตัวล่าง
			_add_int_box(tpv_int_root, Vector3(0, 0.68, -3.7), Vector3(1.2, 0.30, 0.55), Color("#92400e"))         # โต๊ะหมู่ตัวบน
			for vx in [-0.72, 0.72]:
				_add_int_box(tpv_int_root, Vector3(vx, 0.72, -3.5), Vector3(0.16, 0.30, 0.16), Color("#f6c24a"))   # แจกันทอง
				_add_int_box(tpv_int_root, Vector3(vx, 0.94, -3.5), Vector3(0.22, 0.16, 0.22), Color("#f472b6"))   # ดอกบัวสีชมพู
				_add_int_box(tpv_int_root, Vector3(vx * 0.55, 0.76, -3.25), Vector3(0.06, 0.34, 0.06), Color("#fef08a")) # เทียน
				_add_int_box(tpv_int_root, Vector3(vx * 0.55, 0.98, -3.25), Vector3(0.08, 0.12, 0.08), Color("#fb923c"), true) # เปลวไฟเทียน
			_add_int_box(tpv_int_root, Vector3(0, 0.68, -3.15), Vector3(0.32, 0.22, 0.26), Color("#ca8a04"))       # กระถางธูปทองเหลือง
			for ix in [-0.07, 0.0, 0.07]:
				_add_int_box(tpv_int_root, Vector3(ix, 0.88, -3.15), Vector3(0.02, 0.22, 0.02), Color("#a8a29e"))  # ก้านธูป
				_add_int_box(tpv_int_root, Vector3(ix, 1.00, -3.15), Vector3(0.03, 0.03, 0.03), Color("#ef4444"), true) # ปลายธูปแดง
			# อาสน์สงฆ์ด้านซ้าย + พระสงฆ์ 3 รูป
			_add_int_box(tpv_int_root, Vector3(-5.6, 0.22, -2.0), Vector3(1.6, 0.44, 5.2), Color("#78350f"))
			_add_int_box(tpv_int_root, Vector3(-5.6, 0.45, -2.0), Vector3(1.5, 0.04, 5.0), Color("#b91c1c"))
			for mz in [-3.4, -2.0, -0.6]:
				_add_int_npc(tpv_int_root, Vector3(-5.4, 0.22, mz), Color("#ea580c"), Color("#c2410c"), 1.57)      # พระสงฆ์
			# เสื่อและชาวบ้าน/ญาติโยมมานั่งไหว้พระ 4 คน
			_add_int_box(tpv_int_root, Vector3(0, 0.03, -0.8), Vector3(5.2, 0.02, 3.0), Color("#d97706"))
			_add_int_npc(tpv_int_root, Vector3(-1.5, -0.18, -1.2), Color("#f8fafc"), Color("#f8fafc"), 3.14)       # แม่ชี/ผู้ปฏิบัติธรรมชุดขาว
			_add_int_npc(tpv_int_root, Vector3(1.4, -0.18, -1.1), Color("#f8fafc"), Color("#1e3a8a"), 3.14)        # ชาวบ้านไหว้พระ
			_add_int_npc(tpv_int_root, Vector3(-1.8, -0.18, 0.4), Color("#fde047"), Color("#7c2d12"), 3.14)        # ญาติโยมชุดไทย
			_add_int_npc(tpv_int_root, Vector3(1.9, -0.18, 0.3), Color("#f472b6"), Color("#334155"), 3.14)
			# ตู้บริจาคไม้สักขอบทองด้านขวาใกล้ทางเข้า
			_add_int_box(tpv_int_root, Vector3(3.4, 0.48, 4.6), Vector3(0.85, 0.96, 0.65), Color("#78350f"))       # ตัวตู้บริจาค
			_add_int_box(tpv_int_root, Vector3(3.4, 0.98, 4.6), Vector3(0.90, 0.06, 0.70), Color("#f6c24a"))       # ฝาขอบทอง
			_add_int_box(tpv_int_root, Vector3(3.4, 1.02, 4.6), Vector3(0.30, 0.03, 0.06), Color("#0f172a"))       # ช่องหยอดเหรียญ/ธนบัตร
			_add_int_box(tpv_int_root, Vector3(3.4, 1.38, 4.35), Vector3(0.75, 0.42, 0.05), Color("#fef08a"), true) # ป้ายตู้บริจาค
			tpv_int_action_pos = INTERIOR_ORIGIN + Vector3(0, 0.05, -2.3)
		"muaythai":
			_add_int_box(tpv_int_root, Vector3(0, 0.32, -0.5), Vector3(3.4, 0.64, 3.4), Color("#e2e8f0"))     # เวทีมวย
			_add_int_box(tpv_int_root, Vector3(-1.6, 0.90, -2.1), Vector3(0.14, 0.85, 0.14), Color("#dc2626")) # มุมแดง
			_add_int_box(tpv_int_root, Vector3(1.6, 0.90, 1.1), Vector3(0.14, 0.85, 0.14), Color("#2563eb"))   # มุมน้ำเงิน
			_add_int_box(tpv_int_root, Vector3(-1.6, 0.90, 1.1), Vector3(0.14, 0.85, 0.14), Color("#f8fafc"))
			_add_int_box(tpv_int_root, Vector3(1.6, 0.90, -2.1), Vector3(0.14, 0.85, 0.14), Color("#f8fafc"))
			for ry in [0.85, 1.10]:
				_add_int_box(tpv_int_root, Vector3(0, ry, -2.1), Vector3(3.2, 0.04, 0.04), Color("#ef4444"))
				_add_int_box(tpv_int_root, Vector3(0, ry, 1.1), Vector3(3.2, 0.04, 0.04), Color("#3b82f6"))
				_add_int_box(tpv_int_root, Vector3(-1.6, ry, -0.5), Vector3(0.04, 0.04, 3.2), Color("#f8fafc"))
				_add_int_box(tpv_int_root, Vector3(1.6, ry, -0.5), Vector3(0.04, 0.04, 3.2), Color("#f8fafc"))
			_add_int_npc(tpv_int_root, Vector3(-0.6, 0.64, -0.5), Color("#f1c27d"), Color("#dc2626"), 1.57, "boxer")   # นักมวยมุมแดง
			_add_int_npc(tpv_int_root, Vector3(0.6, 0.64, -0.5), Color("#f1c27d"), Color("#2563eb"), -1.57, "boxer")   # นักมวยมุมน้ำเงิน
			_add_int_box(tpv_int_root, Vector3(-3.6, 0.45, -0.5), Vector3(1.0, 0.90, 5.2), Color("#475569"))  # อัฒจันทร์ซ้าย
			_add_int_box(tpv_int_root, Vector3(3.6, 0.45, -0.5), Vector3(1.0, 0.90, 5.2), Color("#475569"))   # อัฒจันทร์ขวา
			tpv_int_action_pos = INTERIOR_ORIGIN + Vector3(0, 0.05, 1.9)
		"hotel":
			_add_int_box(tpv_int_root, Vector3(0, 0.02, 0.2), Vector3(2.2, 0.02, hd * 1.5), Color("#9f1239"))
			_add_int_box(tpv_int_root, Vector3(0, 0.45, -2.5), Vector3(3.0, 0.90, 0.8), Color("#78350f"))
			_add_int_box(tpv_int_root, Vector3(-2.4, 0.28, 0.0), Vector3(0.9, 0.56, 2.0), Color("#b45309"))
			_add_int_box(tpv_int_root, Vector3(2.4, 0.28, 0.0), Vector3(0.9, 0.56, 2.0), Color("#b45309"))
			_add_int_npc(tpv_int_root, Vector3(0, 0.0, -3.1), Color("#1e3a8a"), Color("#0f172a"), 0.0)
			tpv_int_action_pos = INTERIOR_ORIGIN + Vector3(0, 0.05, -1.6)
		"military":
			_add_int_box(tpv_int_root, Vector3(0, 1.35, -3.65), Vector3(3.4, 1.5, 0.08), Color("#14532d"), true) # จอเรดาร์
			_add_int_box(tpv_int_root, Vector3(0, 0.42, -1.2), Vector3(2.2, 0.84, 1.3), Color("#4b5d46"))        # โต๊ะยุทธการ
			_add_int_box(tpv_int_root, Vector3(-2.6, 0.35, -1.8), Vector3(0.9, 0.70, 0.9), Color("#3f6212"))
			_add_int_npc(tpv_int_root, Vector3(0.0, 0.0, -2.3), Color("#365314"), Color("#1a2e05"), 0.0)
			tpv_int_action_pos = INTERIOR_ORIGIN + Vector3(0, 0.05, -0.2)
		"palace":
			_add_int_box(tpv_int_root, Vector3(0, 0.02, 0.4), Vector3(2.8, 0.02, hd * 1.75), Color("#f6c24a"))  # พรมทองกลางท้องพระโรง
			for px in [-5.2, 5.2]:
				for pz in [-6.0, -2.0, 2.0, 6.0]:
					_add_int_box(tpv_int_root, Vector3(px, wall_h * 0.5, pz), Vector3(0.55, wall_h, 0.55), Color("#f8fafc"))
					_add_int_box(tpv_int_root, Vector3(px, 0.25, pz), Vector3(0.70, 0.50, 0.70), Color("#eab308"))
			_add_int_box(tpv_int_root, Vector3(0, 0.35, -6.5), Vector3(4.6, 0.70, 2.6), Color("#b91c1c"))       # แท่นพระที่นั่ง
			_add_int_box(tpv_int_root, Vector3(0, 1.15, -6.8), Vector3(1.4, 1.10, 1.1), Color("#fbbf24"), true) # บัลลังก์ทองคำ
			_add_int_box(tpv_int_root, Vector3(0, 2.8, -6.8), Vector3(0.9, 1.2, 0.9), Color("#fef08a"), true)   # ฉัตรทอง
			_add_int_npc(tpv_int_root, Vector3(-2.6, 0.0, -5.0), Color("#f8fafc"), Color("#1e3a8a"), 0.2)       # ทหารรักษาพระองค์
			_add_int_npc(tpv_int_root, Vector3(2.6, 0.0, -5.0), Color("#f8fafc"), Color("#1e3a8a"), -0.2)
			tpv_int_action_pos = INTERIOR_ORIGIN + Vector3(0, 0.05, -4.2)
		"hospital":
			_add_int_box(tpv_int_root, Vector3(0, 0.45, -5.4), Vector3(4.6, 0.90, 0.9), Color("#0d9488"))       # เคาน์เตอร์พยาบาล
			_add_int_box(tpv_int_root, Vector3(0, 1.8, -7.6), Vector3(0.35, 1.2, 0.08), Color("#ef4444"), true) # กาชาด
			_add_int_box(tpv_int_root, Vector3(0, 1.8, -7.6), Vector3(1.2, 0.35, 0.08), Color("#ef4444"), true)
			for bx in [-4.5, -2.0, 2.0, 4.5]:
				_add_int_box(tpv_int_root, Vector3(bx, 0.34, 0.0), Vector3(1.2, 0.56, 2.2), Color("#f8fafc"))   # เตียงคนไข้
				_add_int_box(tpv_int_root, Vector3(bx, 0.66, -0.7), Vector3(0.9, 0.14, 0.4), Color("#bae6fd"))
			_add_int_npc(tpv_int_root, Vector3(0, 0.0, -6.1), Color("#f8fafc"), Color("#0f766e"), 0.0)          # พยาบาล
			_add_int_npc(tpv_int_root, Vector3(-3.2, 0.0, 1.4), Color("#f8fafc"), Color("#334155"), 1.0)        # คุณหมอ
			tpv_int_action_pos = INTERIOR_ORIGIN + Vector3(0, 0.05, -4.3)
		"school":
			_add_int_box(tpv_int_root, Vector3(0, 1.7, -7.55), Vector3(6.8, 1.8, 0.08), Color("#14532d"))       # กระดานดำ
			_add_int_box(tpv_int_root, Vector3(0, 0.45, -5.6), Vector3(1.8, 0.90, 0.8), Color("#78350f"))       # โต๊ะอาจารย์
			for rx in [-3.8, -1.3, 1.3, 3.8]:
				for rz in [-2.6, -0.4, 1.8]:
					_add_int_box(tpv_int_root, Vector3(rx, 0.36, rz), Vector3(1.1, 0.72, 0.65), Color("#b45309"))
					_add_int_box(tpv_int_root, Vector3(rx, 0.24, rz + 0.55), Vector3(0.5, 0.48, 0.5), Color("#475569"))
			_add_int_npc(tpv_int_root, Vector3(0, 0.0, -6.3), Color("#e2e8f0"), Color("#1e293b"), 0.0)          # อาจารย์
			_add_int_npc(tpv_int_root, Vector3(-1.3, 0.0, -2.0), Color("#f8fafc"), Color("#1d4ed8"), 3.14)      # นักเรียน
			_add_int_npc(tpv_int_root, Vector3(1.3, 0.0, 0.2), Color("#f8fafc"), Color("#1d4ed8"), 3.14)
			tpv_int_action_pos = INTERIOR_ORIGIN + Vector3(0, 0.05, -4.5)
		"airport":
			_add_int_box(tpv_int_root, Vector3(0, 2.2, -9.0), Vector3(8.5, 1.8, 0.10), Color("#0284c7"), true)  # จอตารางเที่ยวบิน
			for cx in [-4.5, 0.0, 4.5]:
				_add_int_box(tpv_int_root, Vector3(cx, 0.46, -6.2), Vector3(2.8, 0.92, 0.9), Color("#1e3a8a"))  # เคาน์เตอร์เช็คอิน
				_add_int_npc(tpv_int_root, Vector3(cx, 0.0, -7.0), Color("#38bdf8"), Color("#0f172a"), 0.0)
			for gx in [-4.8, 4.8]:
				for gz in [-1.5, 1.2, 3.8]:
					_add_int_box(tpv_int_root, Vector3(gx, 0.28, gz), Vector3(3.2, 0.48, 0.7), Color("#475569")) # เก้าอี้รอขึ้นเครื่อง
			_add_int_npc(tpv_int_root, Vector3(-2.5, 0.0, 2.5), Color("#f59e0b"), Color("#1e293b"), 0.7)
			_add_int_npc(tpv_int_root, Vector3(2.8, 0.0, -2.0), Color("#ec4899"), Color("#334155"), -0.5)
			tpv_int_action_pos = INTERIOR_ORIGIN + Vector3(0, 0.05, -5.0)
		"police_fire":
			_add_int_box(tpv_int_root, Vector3(-2.8, 0.75, -2.5), Vector3(2.2, 1.5, 4.4), Color("#dc2626"))     # รถดับเพลิงจอดในโรงรถ
			_add_int_box(tpv_int_root, Vector3(-2.8, 1.62, -2.5), Vector3(1.6, 0.22, 0.35), Color("#38bdf8"), true)
			_add_int_box(tpv_int_root, Vector3(2.6, 1.6, -6.3), Vector3(3.8, 1.6, 0.1), Color("#0f172a"), true) # จอศูนย์สั่งการ
			_add_int_box(tpv_int_root, Vector3(2.6, 0.45, -4.4), Vector3(3.2, 0.9, 0.9), Color("#1e3a8a"))
			_add_int_npc(tpv_int_root, Vector3(2.6, 0.0, -5.2), Color("#1d4ed8"), Color("#0f172a"), 0.0)
			tpv_int_action_pos = INTERIOR_ORIGIN + Vector3(2.6, 0.05, -3.2)
		"zoo":
			_add_int_box(tpv_int_root, Vector3(0, 1.8, -8.8), Vector3(12.0, 3.2, 0.25), Color("#0ea5e9"), true) # ผนังตู้สัตว์น้ำ/จุดแสดงยักษ์
			_add_int_box(tpv_int_root, Vector3(-5.2, 0.8, -3.5), Vector3(3.2, 1.6, 4.2), Color("#0369a1"), true)
			_add_int_box(tpv_int_root, Vector3(5.2, 0.8, -3.5), Vector3(3.2, 1.6, 4.2), Color("#0369a1"), true)
			_add_int_box(tpv_int_root, Vector3(0, 0.35, -1.0), Vector3(2.6, 0.7, 1.6), Color("#15803d"))        # แท่นจัดแสดงกลาง
			_add_int_npc(tpv_int_root, Vector3(-2.2, 0.0, 1.5), Color("#facc15"), Color("#334155"), 0.4)
			_add_int_npc(tpv_int_root, Vector3(2.5, 0.0, 0.5), Color("#f472b6"), Color("#1e293b"), -0.8)
			tpv_int_action_pos = INTERIOR_ORIGIN + Vector3(0, 0.05, 0.8)
	# เพิ่มผู้คนเดินไปมาภายในอาคารให้มีชีวิตชีวา (หรือซอมบี้/ผู้รอดชีวิตในด่านซอมบี้)
	if is_apoc_danger:
		# โซนอันตรายด่านซอมบี้: สปอว์นซอมบี้ 3 ตัว + ลังเสบียง ต้องยิงฆ่าทีละตัวและเก็บศพไปเผา!
		for sz_i in 3:
			var zx := randf_range(-hw + 2.0, hw - 2.0)
			var zz := randf_range(-hd * 0.6, 1.5)
			_add_int_npc(tpv_int_root, Vector3(zx, 0.0, zz), Color("#4d7c0f"), Color("#3f3f46"), randf_range(0.0, TAU), "zombie")
		_add_int_box(tpv_int_root, Vector3(-2.5, 0.35, -2.5), Vector3(0.9, 0.7, 0.9), Color("#ca8a04"))
		_add_int_box(tpv_int_root, Vector3(2.5, 0.35, -2.0), Vector3(0.9, 0.7, 0.9), Color("#15803d"))
	elif is_apoc_safe:
		# เขตปลอดภัยด่านซอมบี้: ศูนย์อพยพมีทหารเฝ้ายาม + ผู้รอดชีวิต + ลังเสบียง
		_add_int_box(tpv_int_root, Vector3(-3.0, 0.35, 2.5), Vector3(1.1, 0.7, 0.8), Color("#3f6212"))
		_add_int_npc(tpv_int_root, Vector3(-2.2, 0.0, 3.2), Color("#365314"), Color("#1a2e05"), 0.0, "work")
		_add_int_npc(tpv_int_root, Vector3(2.2, 0.0, 3.2), Color("#365314"), Color("#1a2e05"), 0.0, "work")
		for si in 2:
			_add_int_npc(tpv_int_root, Vector3(randf_range(-hw + 1.5, hw - 1.5), 0.0, randf_range(0.2, hd - 2.0)), Color("#cbd5e1"), Color("#475569"), randf_range(0.0, TAU), "walk")
	else:
		var walk_n := 2 if kind == "mayor_house" else (5 if kind in ["airport", "shop", "palace", "zoo", "muaythai"] else 3)
		var shirt_pal: Array[Color] = [Color("#3b82f6"), Color("#f59e0b"), Color("#ec4899"), Color("#10b981"), Color("#f8fafc"), Color("#8b5cf6")]
		var pant_pal: Array[Color] = [Color("#1e293b"), Color("#334155"), Color("#1e3a8a"), Color("#475569")]
		for wi in walk_n:
			var wx := randf_range(-hw + 1.5, hw - 1.5)
			var wz := randf_range(0.2, hd - 1.8)
			_add_int_npc(tpv_int_root, Vector3(wx, 0.0, wz), shirt_pal[wi % shirt_pal.size()], pant_pal[wi % pant_pal.size()], randf_range(0.0, TAU), "walk")
	# จุดแสงสีทองแสดงจุดโต้ตอบภายในห้อง
	_add_int_box(tpv_int_root, tpv_int_action_pos - INTERIOR_ORIGIN + Vector3(0, 0.02, 0), Vector3(0.8, 0.04, 0.8), Color("#f6c24a"), true)
	tpv_pos = INTERIOR_ORIGIN + Vector3(0, 0.05, hd - 1.15)
	tpv_yaw = 0.0
	tpv_pitch = -0.22
	if tpv_node != null:
		tpv_node.position = tpv_pos
	if tpv_info_lbl != null:
		tpv_info_lbl.text = Lang.t("Inside: %s", "🏠 ภายใน: %s") % bname
	if is_apoc_danger:
		_toast(Lang.t("⚠️ Danger Zone! Shoot zombies one by one & collect corpses for incinerator!", "⚠️ โซนอันตราย! กด 🔫 ยิงซอมบี้ทีละตัวให้หมด แล้วเก็บศพไปเผาที่โรงเผา!"))
	else:
		_toast(Lang.t("Entered %s — Walk around or exit via the green door", "เข้ามาใน%sแล้ว — เดินสำรวจ กดโต้ตอบ หรือเดินออกประตูสีเขียว") % bname)


func _exit_interior() -> void:
	if not tpv_inside:
		return
	tpv_inside = false
	tpv_int_npcs.clear()
	if tpv_int_root != null and is_instance_valid(tpv_int_root):
		tpv_int_root.queue_free()
	tpv_int_root = null
	tpv_layer = tpv_out_layer
	tpv_pos = tpv_out_pos
	tpv_yaw = tpv_out_yaw
	if tpv_node != null:
		tpv_node.position = tpv_pos
	_set_tpv_mode("walk")


func _int_action_label() -> String:
	match tpv_interior_kind:
		"mayor_house": return Lang.t("🛏️ Rest until Morning", "🛏️ พักผ่อน (เช้าวันใหม่)")
		"office": return Lang.t("🏛️ Open City Budget", "🏛️ เปิดงบประมาณ/นโยบายเมือง")
		"shop": return Lang.t("🛒 Support Local Shop (+$50)", "🛒 อุดหนุนร้านค้า (+$50)")
		"temple": return Lang.t("🙏 Pray & Make Merit (+2 Sat)", "🙏 ไหว้พระทำบุญ (ความพึงพอใจ +2)")
		"muaythai": return Lang.t("🥊 Host Muay Thai Match (+$150)", "🥊 จัดศึกมวยไทยชิงแชมป์ (+$150)")
		"hotel": return Lang.t("🏨 Inspect Hotel (+$100)", "🏨 ตรวจมาตรฐานโรงแรม (+$100)")
		"military": return Lang.t("🎖️ Rally Troops (+10% Morale)", "🎖️ ตรวจความพร้อมกองทัพ")
		"palace": return Lang.t("👑 Open Palace Tour (+$250)", "👑 เปิดชมพระบรมมหาราชวัง (+$250)")
		"hospital": return Lang.t("🏥 Visit Patients (+3 Sat)", "🏥 ตรวจเยี่ยมโรงพยาบาล (ความพึงพอใจ +3)")
		"school": return Lang.t("🎓 Award Scholarships (+2 Sat)", "🎓 มอบทุนการศึกษา (ความพึงพอใจ +2)")
		"airport": return Lang.t("✈️ Launch Flight Route (+$200)", "✈️ เปิดเส้นทางบินใหม่ (+$200)")
		"police_fire": return Lang.t("🚒 Run Safety Drill (+2 Sat)", "🚒 ซ้อมแผนรับมือภัยพิบัติ (ความพึงพอใจ +2)")
		"zoo": return Lang.t("🐘 Host Special Show (+$180)", "🐘 เปิดรอบแสดงสัตว์พิเศษ (+$180)")
		_: return Lang.t("Interact", "โต้ตอบ")


func _do_int_action() -> void:
	match tpv_interior_kind:
		"mayor_house":
			day_t = 0.25
			_update_daynight()
			_toast(Lang.t("Rested at Mayor's Residence — Good morning!", "พักผ่อนที่บ้านพักนายกแล้ว — อรุณสวัสดิ์ครับ!"))
		"office":
			_exit_tpv()
			_open_budget()
		"shop":
			city.money += 50.0
			_toast(Lang.t("🛒 Supported local business! +$50", "🛒 อุดหนุนร้านค้าในเมือง! +$50"))
		"temple":
			city.satisfaction = minf(100.0, city.satisfaction + 2.0)
			_toast(Lang.t("🙏 Made merit at the temple! City satisfaction +2", "🙏 ไหว้พระทำบุญเรียบร้อย! ความพึงพอใจเมือง +2"))
		"muaythai":
			city.money += 150.0
			_toast(Lang.t("🥊 Championship bout packed the stadium! +$150", "🥊 จัดศึกมวยไทยชิงแชมป์คนดูแน่นสนาม! +$150"))
		"hotel":
			city.money += 100.0
			_toast(Lang.t("🏨 5-star inspection passed! Tourism +$100", "🏨 ตรวจมาตรฐานโรงแรมผ่านฉลุย! รายได้ +$100"))
		"military":
			_toast(Lang.t("🎖️ Garrison morale boosted! Ready to defend the city.", "🎖️ ตรวจความพร้อมกองทัพเรียบร้อย! กำลังพลพร้อมป้องกันเมือง"))
		"palace":
			city.money += 250.0
			_toast(Lang.t("👑 Royal Palace visitors delighted! +$250", "👑 นักท่องเที่ยวเข้าชมพระบรมมหาราชวังแน่นขนัด! +$250"))
		"hospital":
			city.satisfaction = minf(100.0, city.satisfaction + 3.0)
			_toast(Lang.t("🏥 Hospital inspection raised morale! Satisfaction +3", "🏥 ตรวจเยี่ยมโรงพยาบาลเรียบร้อย! ความพึงพอใจเมือง +3"))
		"school":
			city.satisfaction = minf(100.0, city.satisfaction + 2.0)
			_toast(Lang.t("🎓 Students cheered for scholarships! Satisfaction +2", "🎓 มอบทุนการศึกษาเรียบร้อย! ความพึงพอใจเมือง +2"))
		"airport":
			city.money += 200.0
			_toast(Lang.t("✈️ New international flight route launched! +$200", "✈️ เปิดเส้นทางบินระหว่างประเทศใหม่! +$200"))
		"police_fire":
			city.satisfaction = minf(100.0, city.satisfaction + 2.0)
			_toast(Lang.t("🚒 Emergency drill completed! City feels safer (+2 Sat)", "🚒 ซ้อมแผนรับมือภัยพิบัติสำเร็จ! ประชาชนอุ่นใจ (+2)"))
		"zoo":
			city.money += 180.0
			_toast(Lang.t("🐘 Wildlife showcase sold out! +$180", "🐘 รอบแสดงสัตว์พิเศษบัตรขายหมดเกลี้ยง! +$180"))


func _tpv_shoot() -> void:
	if not tpv_active or tpv_mode != "walk" or city == null or city.region != "apocalypse" or tpv_shoot_cd > 0.0:
		return
	tpv_shoot_cd = 0.25
	_play("place", 0.55)
	var fwd := Vector3(-sin(tpv_yaw), 0.0, -cos(tpv_yaw)).normalized()
	if tpv_shot_tracer == null:
		tpv_shot_tracer = _mi()
		var tm := BoxMesh.new()
		tm.size = Vector3(0.04, 0.04, 6.5)
		tpv_shot_tracer.mesh = tm
		var tmat := StandardMaterial3D.new()
		tmat.albedo_color = Color("#fde047")
		tmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		tpv_shot_tracer.material_override = tmat
		add_child(tpv_shot_tracer)
	tpv_shot_tracer.visible = true
	tpv_shot_tracer.position = tpv_pos + Vector3(0, 0.32, 0) + fwd * 3.25
	tpv_shot_tracer.rotation = Vector3(0, tpv_yaw, 0)
	tpv_shot_t = 0.10
	if tpv_inside:
		var best_idx := -1
		var best_d := 7.2
		var p_rel := tpv_pos - INTERIOR_ORIGIN
		for idx_n in tpv_int_npcs.size():
			var d: Dictionary = tpv_int_npcs[idx_n]
			if str(d["role"]) != "zombie":
				continue
			var n: Node3D = d["n"]
			if not is_instance_valid(n):
				continue
			var v := Vector3(n.position.x - p_rel.x, 0.0, n.position.z - p_rel.z)
			var dist := v.length()
			if dist < best_d and (dist < 1.2 or v.normalized().dot(fwd) > 0.45):
				best_d = dist
				best_idx = idx_n
		if best_idx >= 0:
			var kd: Dictionary = tpv_int_npcs[best_idx]
			kd["role"] = "corpse"
			var kn: Node3D = kd["n"]
			kn.rotation.x = PI * 0.5
			kn.position.y = 0.08
			city.money += 100.0
			var rem := 0
			for e in tpv_int_npcs:
				if str((e as Dictionary)["role"]) == "zombie":
					rem += 1
			if rem == 0:
				_toast(Lang.t("🔫 All zombies down! Collect every corpse and take them to the incinerator!", "🔫 ฆ่าซอมบี้หมดตึกแล้ว! เดินเก็บศพซอมบี้ให้ครบเพื่อนำไปเผาที่โรงเผา"))
			else:
				_toast(Lang.t("🔫 Zombie killed! (%d left) +$100", "🔫 ยิงซอมบี้ตาย 1 ตัว! (เหลืออีก %d ตัว) +$100") % rem)
	else:
		var best_zi := -1
		var best_zd := 7.5
		for zi in zombie_list.size():
			var zw: Dictionary = zombie_list[zi]
			if bool(zw.get("dead", false)):
				continue
			var zp: Vector3 = zw["pos"]
			var v := Vector3(zp.x - tpv_pos.x, 0.0, zp.z - tpv_pos.z)
			var dist := v.length()
			if dist < best_zd and (dist < 1.4 or v.normalized().dot(fwd) > 0.45):
				best_zd = dist
				best_zi = zi
		if best_zi >= 0:
			zombie_list[best_zi]["dead"] = true
			zombie_list[best_zi]["collected"] = false
			city.money += 80.0
			_toast(Lang.t("🔫 Zombie killed! Walk over to collect corpse for incinerator (+$80)", "🔫 ยิงซอมบี้ตาย 1 ตัว! เดินไปเก็บศพเพื่อนำไปเผาที่โรงเผา (+$80)"))


func _tpv_interact() -> void:
	if not tpv_active or tpv_act_kind == "":
		return
	match tpv_act_kind:
		"collect_int_corpse":
			var ci_idx := int(tpv_act_meta)
			if ci_idx >= 0 and ci_idx < tpv_int_npcs.size():
				var cd: Dictionary = tpv_int_npcs[ci_idx]
				if is_instance_valid(cd["n"]):
					(cd["n"] as Node3D).queue_free()
				tpv_int_npcs.remove_at(ci_idx)
				tpv_corpses_carried += 1
				var rem_z := 0
				for e in tpv_int_npcs:
					var r_s: String = str((e as Dictionary)["role"])
					if r_s == "zombie" or r_s == "corpse":
						rem_z += 1
				if rem_z == 0 and not tpv_int_cleared:
					tpv_int_cleared = true
					city.reclaimed_n += 1
					city.money += 250.0
					_toast(Lang.t("✨ Building cleared! +$250 · Take %d corpse(s) to incinerator!", "✨ เคลียร์อาคารสะอาดแล้ว! +$250 · นำศพซอมบี้ %d ศพไปเผาที่โรงเผา") % tpv_corpses_carried)
				else:
					_toast(Lang.t("🧹 Collected corpse (Carrying: %d) — Take to incinerator!", "🧹 เก็บศพซอมบี้แล้ว (ถืออยู่ %d ศพ) — นำไปเผาที่โรงเผา") % tpv_corpses_carried)
		"collect_out_corpse":
			var zi_idx := int(tpv_act_meta)
			if zi_idx >= 0 and zi_idx < zombie_list.size():
				zombie_list[zi_idx]["collected"] = true
				tpv_corpses_carried += 1
				_toast(Lang.t("🧹 Collected corpse (Carrying: %d) — Take to Landfill/Incinerator!", "🧹 เก็บศพซอมบี้แล้ว (ถืออยู่ %d ศพ) — นำไปที่โรงเผา/ที่ฝังกลบ") % tpv_corpses_carried)
		"incinerate":
			if tpv_corpses_carried > 0:
				var reward := 150 * tpv_corpses_carried
				var cnt_c := tpv_corpses_carried
				city.money += float(reward)
				city.satisfaction = minf(100.0, city.satisfaction + minf(5.0, float(cnt_c)))
				tpv_corpses_carried = 0
				_toast(Lang.t("🔥 Incinerated %d zombie corpse(s)! +$%d", "🔥 เผาทำลายศพซอมบี้ %d ศพเรียบร้อย! +$%d") % [cnt_c, reward])
		"repair_breach":
			if city.wall_breach_cell >= 0:
				var berr := city.repair(city.wall_breach_cell)
				if berr == "":
					_spawn_placed()
					_refresh()
					_toast(Lang.t("🔧 Wall breach sealed! +$400", "🔧 ซ่อมปิดกำแพงเมืองแตกสำเร็จ! +$400"))
				else:
					_toast(berr)
		"enter_interior":
			var bnm: String = Defs.INFO[city.type[tpv_act_cell]]["name"] if (tpv_act_cell >= 0 and Defs.INFO.has(city.type[tpv_act_cell])) else "อาคาร"
			_enter_interior(tpv_act_meta, bnm)
		"exit_interior":
			_exit_interior()
		"int_action":
			_do_int_action()
		"disembark":
			_set_tpv_mode("walk")
		"board_car":
			_set_tpv_mode("drive", tpv_act_meta)
		"board_fly":
			_set_tpv_mode("fly", tpv_act_meta)
		"house":
			day_t = 0.25   # เช้าวันใหม่
			_update_daynight()
			_toast(Lang.t("Rested at Mayor's Residence — Good morning!", "พักผ่อนที่บ้านพักนายกแล้ว — อรุณสวัสดิ์ครับ!"))
		"office":
			_exit_tpv()
			_open_budget()
		"lift":
			var next_k := (tpv_layer + 1) % Defs.LAYERS
			for _s in Defs.LAYERS:
				if city.is_zone_unlocked(next_k):
					break
				next_k = (next_k + 1) % Defs.LAYERS
			var ox := tpv_pos.x - _layer_off(tpv_layer)
			tpv_layer = next_k
			_set_layer(tpv_layer)
			tpv_pos = Vector3(ox + _layer_off(tpv_layer), Defs.LAYER_Y[tpv_layer] + 0.05, tpv_pos.z)
			_set_tpv_mode(tpv_mode, tpv_craft_kind)


func _tpv_input(e: InputEvent) -> void:
	if e is InputEventKey and (e as InputEventKey).pressed:
		var kc := (e as InputEventKey).keycode
		if kc == KEY_ESCAPE:
			if tpv_inside:
				_exit_interior()
			else:
				_exit_tpv()
		elif kc == KEY_F:
			_tpv_interact()
		elif kc == KEY_SPACE and tpv_mode == "walk" and city != null and city.region == "apocalypse":
			_tpv_shoot()
		return
	if e is InputEventScreenTouch:
		var st := e as InputEventScreenTouch
		if st.pressed:
			tpv_cam_touch = st.index
		elif st.index == tpv_cam_touch:
			tpv_cam_touch = -1
		return
	if e is InputEventScreenDrag:
		var sd := e as InputEventScreenDrag
		if sd.index == tpv_cam_touch:
			tpv_yaw -= sd.relative.x * 0.0055
			tpv_pitch = clampf(tpv_pitch - sd.relative.y * 0.004, -0.75, -0.08)
		return
	if e is InputEventMouseButton:
		var mb := e as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT or mb.button_index == MOUSE_BUTTON_LEFT:
			tpv_cam_drag = mb.pressed
	elif e is InputEventMouseMotion and tpv_cam_drag:
		var mm := e as InputEventMouseMotion
		tpv_yaw -= mm.relative.x * 0.005
		tpv_pitch = clampf(tpv_pitch - mm.relative.y * 0.004, -0.75, -0.08)


func _update_tpv(delta: float) -> void:
	var move := tpv_joy
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): move.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): move.y += 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): move.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): move.x += 1.0
	if Input.is_key_pressed(KEY_Q): tpv_yaw += delta * 1.8
	if Input.is_key_pressed(KEY_E): tpv_yaw -= delta * 1.8
	if move.length() > 1.0:
		move = move.normalized()
	var spd := 1.45 if tpv_mode == "walk" else (4.2 if tpv_mode == "drive" else 8.5)
	if move.length() > 0.05:
		var fwd := Vector3(-sin(tpv_yaw), 0.0, -cos(tpv_yaw))
		var right := Vector3(cos(tpv_yaw), 0.0, -sin(tpv_yaw))
		var dir := (right * move.x - fwd * move.y).normalized()
		var nx := tpv_pos.x + dir.x * spd * delta
		var nz := tpv_pos.z + dir.z * spd * delta
		if tpv_inside:
			tpv_pos.x = clampf(nx, INTERIOR_ORIGIN.x - tpv_int_half.x + 0.55, INTERIOR_ORIGIN.x + tpv_int_half.x - 0.55)
			tpv_pos.z = clampf(nz, INTERIOR_ORIGIN.z - tpv_int_half.y + 0.55, INTERIOR_ORIGIN.z + tpv_int_half.y - 0.55)
		elif tpv_mode == "fly":
			tpv_pos.x = clampf(nx, _layer_off(tpv_layer) + 1.0, _layer_off(tpv_layer) + City.N - 1.0)
			tpv_pos.z = clampf(nz, 1.0, City.N - 1.0)
		else:
			var stuck := not _tpv_can_step(tpv_pos.x, tpv_pos.z)
			if stuck or _tpv_can_step(nx, tpv_pos.z):
				tpv_pos.x = nx
			if stuck or _tpv_can_step(tpv_pos.x, nz):
				tpv_pos.z = nz
		if tpv_node != null:
			var target_yaw := atan2(dir.x, dir.z)
			tpv_node.rotation.y = lerp_angle(tpv_node.rotation.y, target_yaw, minf(1.0, delta * 10.0))
	if tpv_mode == "fly":
		var vy := 0.0
		if tpv_fly_up or Input.is_key_pressed(KEY_SPACE): vy += 1.0
		if tpv_fly_dn or Input.is_key_pressed(KEY_SHIFT): vy -= 1.0
		var min_y: float = Defs.LAYER_Y[tpv_layer] + 0.6
		tpv_pos.y = clampf(tpv_pos.y + vy * 5.0 * delta, min_y, min_y + 18.0)
	if tpv_node != null:
		tpv_node.position = tpv_pos
	if tpv_shoot_cd > 0.0:
		tpv_shoot_cd -= delta
	if tpv_shot_t > 0.0:
		tpv_shot_t -= delta
		if tpv_shot_t <= 0.0 and tpv_shot_tracer != null:
			tpv_shot_tracer.visible = false
	if tpv_shoot_btn != null:
		tpv_shoot_btn.visible = (tpv_mode == "walk" and city != null and city.region == "apocalypse")
	if tpv_info_lbl != null and tpv_corpses_carried > 0:
		var base_t := Lang.t("Inside: %s", "🏠 ภายใน: %s") % tpv_interior_name if tpv_inside else Lang.layer_name(tpv_layer)
		tpv_info_lbl.text = "%s · 🧹 %d (%s)" % [base_t, tpv_corpses_carried, Lang.t("To Incinerator", "นำไปโรงเผา")]
	# ตรวจรถ/เครื่องบิน/อาคารใกล้ตัวเพื่อขึ้นปุ่มโต้ตอบ
	tpv_act_kind = ""
	tpv_act_meta = ""
	tpv_act_cell = -1
	if tpv_inside:
		_update_int_npcs(delta)
		var p_rel := tpv_pos - INTERIOR_ORIGIN
		var near_corpse := -1
		for idx_n in tpv_int_npcs.size():
			var d_n: Dictionary = tpv_int_npcs[idx_n]
			if str(d_n["role"]) == "corpse" and is_instance_valid(d_n["n"]):
				var np: Vector3 = (d_n["n"] as Node3D).position
				if Vector2(np.x - p_rel.x, np.z - p_rel.z).length() < 1.6:
					near_corpse = idx_n
					break
		var d_exit := Vector2(tpv_pos.x - tpv_int_exit_pos.x, tpv_pos.z - tpv_int_exit_pos.z).length()
		var d_act := Vector2(tpv_pos.x - tpv_int_action_pos.x, tpv_pos.z - tpv_int_action_pos.z).length()
		if near_corpse >= 0:
			tpv_act_kind = "collect_int_corpse"
			tpv_act_meta = str(near_corpse)
		elif d_act < 1.55:
			tpv_act_kind = "int_action"
		elif d_exit < 1.55:
			tpv_act_kind = "exit_interior"
		else:
			tpv_act_kind = "exit_interior"
	elif tpv_mode != "walk":
		tpv_act_kind = "disembark"
	else:
		# 0) ซ่อมปิดกำแพงแตก / เก็บศพซอมบี้นอกตึก / เผาศพที่โรงเผา
		if city.wall_breach_cell >= 0 and city.lk(city.wall_breach_cell) == tpv_layer:
			var bp := _cell_center(city.wall_breach_cell)
			if Vector2(bp.x - tpv_pos.x, bp.z - tpv_pos.z).length() < 2.2:
				tpv_act_kind = "repair_breach"
				tpv_act_cell = city.wall_breach_cell
		if tpv_act_kind == "" and city.region == "apocalypse":
			for zi in zombie_list.size():
				var zw: Dictionary = zombie_list[zi]
				if bool(zw.get("dead", false)) and not bool(zw.get("collected", false)):
					var zp: Vector3 = zw["pos"]
					if Vector2(zp.x - tpv_pos.x, zp.z - tpv_pos.z).length() < 1.8:
						tpv_act_kind = "collect_out_corpse"
						tpv_act_meta = str(zi)
						break
		if tpv_act_kind == "" and tpv_corpses_carried > 0:
			var gx_i := int(floor(tpv_pos.x - _layer_off(tpv_layer)))
			var gz_i := int(floor(tpv_pos.z))
			for dz in range(-2, 3):
				for dx in range(-2, 3):
					if city.inb(gx_i + dx, gz_i + dz):
						var ci_i := city.anchor_of(city.idx(gx_i + dx, gz_i + dz, tpv_layer))
						var tt_i := city.type[ci_i]
						if tt_i == Defs.LANDFILL or tt_i == Defs.RECYCLE:
							tpv_act_kind = "incinerate"
							tpv_act_cell = ci_i
							break
				if tpv_act_kind != "":
					break
		# 1) เจอรถบนถนนใกล้ตัว -> เข้าไปขับได้ทันที
		if tpv_act_kind == "":
			var best_d := 2.4
			for mk in ["car", "taxi", "suv", "sports", "tuktuk", "songthaew", "van", "bus", "truck", "semi", "police", "firetruck", "armored"]:
				var mlist: Array = movers.get(mk, [])
				for mv in mlist:
					var f_idx: int = mv["from"]
					if city.lk(f_idx) != tpv_layer:
						continue
					var mpos := _cell_center(f_idx).lerp(_cell_center(mv["to"]), float(mv["t"]))
					var md := Vector2(mpos.x - tpv_pos.x, mpos.z - tpv_pos.z).length()
					if md < best_d:
						best_d = md
						tpv_act_kind = "board_car"
						tpv_act_meta = mk
		# 2) เจออาคารที่เข้าไปข้างในได้ หรือลานจอดเครื่องบิน/เฮลิคอปเตอร์
		if tpv_act_kind == "":
			var gx := int(floor(tpv_pos.x - _layer_off(tpv_layer)))
			var gz := int(floor(tpv_pos.z))
			for dz in range(-1, 2):
				for dx in range(-1, 2):
					if not city.inb(gx + dx, gz + dz):
						continue
					var ci := city.anchor_of(city.idx(gx + dx, gz + dz, tpv_layer))
					var tt := city.type[ci]
					var ik := Defs.interior_kind(tt)
					if ik != "":
						tpv_act_kind = "enter_interior"; tpv_act_meta = ik; tpv_act_cell = ci
					elif tt == Defs.HELIPAD:
						tpv_act_kind = "board_fly"; tpv_act_meta = "helicopter"; tpv_act_cell = ci
					elif tt == Defs.AIRFIELD or tt == Defs.AIRPORT:
						tpv_act_kind = "board_fly"; tpv_act_meta = "airplane"; tpv_act_cell = ci
					elif tt == Defs.SHUTTLEPORT:
						tpv_act_kind = "board_fly"; tpv_act_meta = "passenger"; tpv_act_cell = ci
					elif tt == Defs.LIFT and dx == 0 and dz == 0 and tpv_act_kind == "":
						tpv_act_kind = "lift"; tpv_act_cell = ci
	if tpv_act_btn != null:
		tpv_act_btn.visible = tpv_act_kind != ""
		match tpv_act_kind:
			"collect_int_corpse", "collect_out_corpse":
				tpv_act_btn.text = Lang.t("🧹 Collect Corpse (%d)", "🧹 เก็บศพซอมบี้ (ถือ %d)") % tpv_corpses_carried
			"incinerate":
				tpv_act_btn.text = Lang.t("🔥 Incinerate %d Corpse(s) (+$%d)", "🔥 เผาทำลายศพซอมบี้ %d ศพ (+$%d)") % [tpv_corpses_carried, 150 * tpv_corpses_carried]
			"repair_breach":
				tpv_act_btn.text = Lang.t("🔧 Seal Wall Breach (+$400)", "🔧 ซ่อมปิดกำแพงเมืองแตก (+$400)")
			"enter_interior":
				var bnm2: String = Defs.INFO[city.type[tpv_act_cell]]["name"] if (tpv_act_cell >= 0 and Defs.INFO.has(city.type[tpv_act_cell])) else "อาคาร"
				tpv_act_btn.text = Lang.t("🚪 Enter %s", "🚪 เข้าไปใน %s") % bnm2
			"exit_interior":
				tpv_act_btn.text = Lang.t("🚪 Exit Building", "🚪 ออกจากอาคาร")
			"int_action":
				tpv_act_btn.text = _int_action_label()
			"disembark":
				tpv_act_btn.text = Lang.t("🚶 Exit Vehicle", "🚶 ลงจากรถ") if tpv_mode == "drive" else Lang.t("🚶 Land & Exit", "🚶 ลงจอด")
			"board_car":
				tpv_act_btn.text = Lang.t("🚗 Drive (%s)", "🚗 ขึ้นขับรถ (%s)") % tpv_act_meta
			"board_fly":
				tpv_act_btn.text = Lang.t("✈️ Pilot (%s)", "✈️ ขึ้นขับ (%s)") % tpv_act_meta
			"house":
				tpv_act_btn.text = Lang.t("🏠 Rest at Residence", "🏠 พักผ่อนที่บ้านพักนายก")
			"office":
				tpv_act_btn.text = Lang.t("🏛️ Mayor's Office (Budget)", "🏛️ เข้าสำนักนายก (งบประมาณ)")
			"lift":
				tpv_act_btn.text = Lang.t("🛗 Use Lift (Next Layer)", "🛗 ใช้ลิฟต์ (ไปชั้นถัดไป)")
	# ภารกิจย่อยระหว่างเดินชม / ขับรถ / บิน
	if tpv_mission_cd > 0.0:
		tpv_mission_cd -= delta
	if tpv_mode == "drive" and tpv_craft_kind in ["taxi", "tuktuk", "songthaew"]:
		if not tpv_mission_active and tpv_mission_cd <= 0.0:
			var cands: Array[int] = []
			for ci in city.occ:
				if city.lk(ci) == tpv_layer and Defs.INFO.has(city.type[ci]):
					var cat_t: int = city.type[ci]
					if Defs.INFO[cat_t].has("pop") or Defs.INFO[cat_t].has("shops"):
						cands.append(ci)
			if not cands.is_empty():
				var pick: int = cands[randi() % cands.size()]
				tpv_mission_pos = _cell_center(pick) + Vector3(0.0, 0.4, 0.0)
				tpv_mission_active = true
				tpv_mission_kind = "fare"
				_toast(Lang.t("🚕 Passenger waiting! Drive to the gold beacon!", "🚕 มีผู้โดยสารรอรับ! ขับไปที่เสาแสงสีทอง"))
		elif tpv_mission_active and tpv_mission_kind == "fare":
			if Vector2(tpv_pos.x - tpv_mission_pos.x, tpv_pos.z - tpv_mission_pos.z).length() < 1.8:
				city.money += 250.0
				tpv_mission_active = false
				tpv_mission_cd = 3.0
				_toast(Lang.t("🚕 Fare complete! +$250", "🚕 ส่งผู้โดยสารสำเร็จ! +$250"))
	elif tpv_mode == "drive" and tpv_craft_kind == "firetruck":
		tpv_mission_active = false
		for fi in city.fires.keys():
			if city.lk(int(fi)) == tpv_layer:
				var fp := _cell_center(int(fi))
				if Vector2(tpv_pos.x - fp.x, tpv_pos.z - fp.z).length() < 2.2:
					city.fires.erase(fi)
					city.money += 350.0
					_toast(Lang.t("🚒 Fire extinguished! +$350", "🚒 ดับไฟสำเร็จ! +$350"))
					break
	elif ((tpv_mode == "fly" and tpv_craft_kind in ["f22", "fighter"]) or (tpv_mode == "drive" and tpv_craft_kind == "armored")) and city.region == "apocalypse":
		tpv_mission_active = false
		if tpv_mission_cd <= 0.0:
			var cleared := 0
			for zi in zombie_list.size():
				var zw: Dictionary = zombie_list[zi]
				var zp: Vector3 = zw["pos"]
				var dv := Vector2(zp.x - tpv_pos.x, zp.z - tpv_pos.z)
				if dv.length() < 3.0:
					var push_d := dv.normalized() if dv.length() > 0.01 else Vector2(1.0, 0.0)
					zw["pos"] = zp + Vector3(push_d.x, 0.0, push_d.y) * 8.0
					zw["tgt"] = zw["pos"]
					cleared += 1
			if cleared > 0:
				city.money += 120.0 * cleared
				tpv_mission_cd = 2.0
				_toast(Lang.t("🛡️ Zombies scattered! +$%d", "🛡️ ขับไล่ซอมบี้ %d ตัว! +$%d") % [cleared, 120 * cleared])
	else:
		tpv_mission_active = false
	if tpv_mission_active:
		if tpv_beacon == null:
			tpv_beacon = _mi()
			var bcm := CylinderMesh.new()
			bcm.top_radius = 0.25
			bcm.bottom_radius = 0.45
			bcm.height = 4.0
			tpv_beacon.mesh = bcm
			var bcmat := StandardMaterial3D.new()
			bcmat.albedo_color = Color(1.0, 0.85, 0.2, 0.65)
			bcmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			bcmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			tpv_beacon.material_override = bcmat
			add_child(tpv_beacon)
		tpv_beacon.visible = true
		tpv_beacon.position = tpv_mission_pos + Vector3(0.0, 1.8, 0.0)
		tpv_beacon.rotation.y += delta * 2.5
	elif tpv_beacon != null:
		tpv_beacon.visible = false
	_update_tpv_cam()


func _update_tpv_cam() -> void:
	var d := 1.65 if tpv_inside else (1.35 if tpv_mode == "walk" else (2.2 if tpv_mode == "drive" else 4.4))
	var h := 0.42 if tpv_inside else (0.22 if tpv_mode == "walk" else (0.28 if tpv_mode == "drive" else 0.45))
	var b := Basis.from_euler(Vector3(tpv_pitch, tpv_yaw, 0.0))
	var look_tgt := tpv_pos + Vector3(0, h, 0)
	cam.transform = Transform3D(b, look_tgt + b * Vector3(0, 0, d))
	BendMat.set_center(tpv_pos)
