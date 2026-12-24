extends RefCounted
# สังเคราะห์เสียงด้วยโค้ดทั้งหมด (AudioStreamWAV 16 บิต โมโน) ไม่ต้องมีไฟล์เสียง
# โทนหลัก: Lo-fi อบอุ่น, Ambient โปร่งๆ, Synth เบาๆ เล่นเพลินๆ

const RATE := 22050
const BUS_MUSIC := "Music"
const BUS_SFX := "SFX"
const BUS_AMBIENCE := "Ambience"


# สร้าง Audio Bus แยกหมวด Music / SFX / Ambience พร้อม Reverb & LowPass เบาๆ บน Music
static func setup_buses() -> void:
	for bname in [BUS_MUSIC, BUS_SFX, BUS_AMBIENCE]:
		if AudioServer.get_bus_index(bname) == -1:
			var idx := AudioServer.bus_count
			AudioServer.add_bus(idx)
			AudioServer.set_bus_name(idx, bname)
			AudioServer.set_bus_send(idx, "Master")
	var mi := AudioServer.get_bus_index(BUS_MUSIC)
	if mi != -1 and AudioServer.get_bus_effect_count(mi) == 0:
		var lp := AudioEffectLowPassFilter.new()
		lp.cutoff_hz = 4200.0
		lp.resonance = 0.25
		AudioServer.add_bus_effect(mi, lp)
		var rev := AudioEffectReverb.new()
		rev.room_size = 0.72
		rev.damping = 0.65
		rev.spread = 0.85
		rev.dry = 0.78
		rev.wet = 0.22
		AudioServer.add_bus_effect(mi, rev)
	var ai := AudioServer.get_bus_index(BUS_AMBIENCE)
	if ai != -1 and AudioServer.get_bus_effect_count(ai) == 0:
		var alp := AudioEffectLowPassFilter.new()
		alp.cutoff_hz = 3800.0
		AudioServer.add_bus_effect(ai, alp)


static func _make(s: PackedFloat32Array, loop: bool = false) -> AudioStreamWAV:
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	var data := PackedByteArray()
	data.resize(s.size() * 2)
	for i in s.size():
		data.encode_s16(i * 2, int(clampf(s[i], -1.0, 1.0) * 32767.0))
	w.data = data
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = s.size()
	return w


static func _add_tone(buf: PackedFloat32Array, start_s: float, f0: float, f1: float, dur: float, wave: String, vol: float, atk: float = 0.015, decay_pow: float = 2.0) -> void:
	var i0 := int(start_s * RATE)
	var n := int(dur * RATE)
	if n <= 0:
		return
	var ph := 0.0
	var ph2 := 0.0
	var max_i := mini(buf.size(), i0 + n)
	for i in range(maxi(0, i0), max_i):
		var t := float(i - i0) / float(n)
		var f := lerpf(f0, f1, t)
		ph += TAU * f / RATE
		ph2 += TAU * (f * 2.0) / RATE
		var v := 0.0
		match wave:
			"square":
				v = 0.45 if sin(ph) >= 0.0 else -0.45
			"tri":
				v = (2.0 / PI) * asin(sin(ph))
			"warm":
				# Sine หลัก + ฮาร์มอนิกที่ 2 นุ่มๆ (ฟีล Rhodes / Synth อบอุ่น)
				v = sin(ph) * 0.82 + sin(ph2) * 0.18 * (1.0 - t * 0.7)
			"pad":
				v = sin(ph) * 0.65 + sin(ph * 1.003) * 0.25 + sin(ph2) * 0.10
			_:
				v = sin(ph)
		var a := minf(1.0, float(i - i0) / maxf(1.0, atk * RATE))
		var d := pow(maxf(0.0, 1.0 - t), decay_pow)
		buf[i] += v * a * d * vol


# Low-pass one-pole เบาๆ ลดความแหลมให้เสียงนุ่มแบบ Lo-fi
static func _soft_lpf(buf: PackedFloat32Array, alpha: float) -> void:
	var y := 0.0
	for i in buf.size():
		y += (buf[i] - y) * alpha
		buf[i] = y


# แปลงเลขโน้ต MIDI -> ความถี่ Hz
static func midi_hz(m: int) -> float:
	return 440.0 * pow(2.0, (float(m) - 69.0) / 12.0)


# โทนเสียงพื้นฐาน (คงไว้ให้โค้ดเดิมเรียกได้)
static func tone(f0: float, f1: float, dur: float, wave: String = "sine", vol: float = 0.5) -> AudioStreamWAV:
	var n := int(RATE * dur)
	var s := PackedFloat32Array()
	s.resize(n)
	_add_tone(s, 0.0, f0, f1, dur, wave, vol, 0.008, 2.0)
	return _make(s)


# เล่นคอร์ด/อาร์เพจจิโอ (ใช้ทำเสียงทำนอง/stinger)
static func chord(freqs: Array, dur: float, vol: float = 0.35, strum: float = 0.0, wave: String = "warm", atk: float = 0.015, decay_pow: float = 2.0) -> AudioStreamWAV:
	var total := dur + strum * float(maxi(0, freqs.size() - 1)) + 0.05
	var s := PackedFloat32Array()
	s.resize(int(RATE * total))
	var nv := vol / maxf(1.0, sqrt(float(freqs.size())))
	for k in freqs.size():
		var f := float(freqs[k])
		_add_tone(s, float(k) * strum, f, f, dur, wave, nv, atk, decay_pow)
	_soft_lpf(s, 0.45)
	return _make(s)


# เสียงฟู่ (เสียงรื้อถอน)
static func noise_burst(dur: float, vol: float = 0.5, lpf: float = 0.32) -> AudioStreamWAV:
	var n := int(RATE * dur)
	var s := PackedFloat32Array()
	s.resize(n)
	var y := 0.0
	for i in n:
		var t := float(i) / n
		y += (randf_range(-1.0, 1.0) - y) * lpf
		var a := minf(1.0, t * 35.0)
		s[i] = y * a * pow(1.0 - t, 1.8) * vol
	return _make(s)


# ================================================================ เสียงดนตรีประกอบ (Generative Lo-fi / Ambient)
# โน้ต Rhodes / Bell-pluck นุ่มๆ สำหรับเมโลดี้และคอร์ด
static func rhodes_note(midi: int, dur: float = 2.4, vol: float = 0.28) -> AudioStreamWAV:
	var f := midi_hz(midi)
	var n := int(RATE * dur)
	var s := PackedFloat32Array()
	s.resize(n)
	var ph := 0.0
	var ph2 := 0.0
	var ph3 := 0.0
	for i in n:
		var t := float(i) / float(n)
		ph += TAU * f / RATE
		ph2 += TAU * (f * 2.0) / RATE
		ph3 += TAU * (f * 3.0) / RATE
		var trem := 0.92 + 0.08 * sin(TAU * 3.2 * float(i) / RATE)
		var v := sin(ph) * 0.78 + sin(ph2) * 0.16 * pow(1.0 - t, 2.2) + sin(ph3) * 0.06 * pow(1.0 - t, 4.0)
		var env := minf(1.0, float(i) / (RATE * 0.02)) * pow(1.0 - t, 1.9)
		s[i] = v * env * trem * vol
	_soft_lpf(s, 0.35)
	return _make(s)


# คอร์ด Pad ลอยๆ โปร่งๆ (Attack/Release นุ่มมาก ไม่มีรอยต่อแข็ง)
static func pad_chord(midis: Array, dur: float = 7.0, vol: float = 0.16) -> AudioStreamWAV:
	var n := int(RATE * dur)
	var s := PackedFloat32Array()
	s.resize(n)
	var nv := vol / maxf(1.0, sqrt(float(midis.size())))
	var freqs := []
	var phs := []
	var phs_d := []
	for m in midis:
		var f := midi_hz(int(m))
		freqs.append(f)
		phs.append(randf() * TAU)
		phs_d.append(randf() * TAU)
	for i in n:
		var t := float(i) / float(n)
		var env := pow(sin(PI * t), 1.4)
		var sum := 0.0
		for k in freqs.size():
			var f: float = freqs[k]
			var p: float = phs[k] + TAU * f / RATE
			var pd: float = phs_d[k] + TAU * (f * 1.004) / RATE
			phs[k] = p
			phs_d[k] = pd
			sum += (sin(p) * 0.65 + sin(pd) * 0.35) * nv
		s[i] = sum * env
	_soft_lpf(s, 0.18)
	return _make(s)


# เบสสังเคราะห์นุ่มเด้ง (Bouncy muted pluck bass)
static func pluck_bass(midi: int, dur: float = 0.42, vol: float = 0.48) -> AudioStreamWAV:
	var f := midi_hz(midi)
	var n := int(RATE * dur)
	var s := PackedFloat32Array()
	s.resize(n)
	var ph := 0.0
	for i in n:
		var t := float(i) / float(n)
		ph += TAU * f / RATE
		var v := sin(ph) * 0.72 + sin(ph * 2.0) * 0.22 * pow(1.0 - t, 2.2) + sin(ph * 3.0) * 0.06 * pow(1.0 - t, 4.0)
		var env := minf(1.0, float(i) / (RATE * 0.008)) * pow(1.0 - t, 1.9)
		s[i] = v * env * vol
	_soft_lpf(s, 0.28)
	return _make(s)


# เมโลดี้มาริมบา/ทอยซินธ์ขี้เล่น (Playful marimba / bright synth pluck)
static func marimba_note(midi: int, dur: float = 0.55, vol: float = 0.36) -> AudioStreamWAV:
	var f := midi_hz(midi)
	var n := int(RATE * dur)
	var s := PackedFloat32Array()
	s.resize(n)
	var ph := 0.0
	for i in n:
		var t := float(i) / float(n)
		var bend := 1.0 + 0.012 * pow(1.0 - t, 10.0)
		ph += TAU * (f * bend) / RATE
		var v := sin(ph) * 0.74 + sin(ph * 3.0) * 0.16 * pow(1.0 - t, 5.0) + sin(ph * 4.0) * 0.10 * pow(1.0 - t, 8.0)
		var env := minf(1.0, float(i) / (RATE * 0.004)) * pow(1.0 - t, 2.8)
		s[i] = v * env * vol
	_soft_lpf(s, 0.52)
	return _make(s)


# กลองกระเดื่อง Lo-fi กลมเด้ง
static func lofi_kick(vol: float = 0.58) -> AudioStreamWAV:
	var dur := 0.18
	var n := int(RATE * dur)
	var s := PackedFloat32Array()
	s.resize(n)
	var ph := 0.0
	for i in n:
		var t := float(i) / float(n)
		var f := lerpf(135.0, 48.0, pow(t, 0.38))
		ph += TAU * f / RATE
		var click := sin(TAU * 900.0 * t * dur) * pow(1.0 - t, 18.0) * 0.18
		var env := minf(1.0, float(i) / (RATE * 0.004)) * pow(1.0 - t, 2.3)
		s[i] = (sin(ph) + click) * env * vol
	_soft_lpf(s, 0.36)
	return _make(s)


# ริมช็อต/สแนร์เบาๆ นุ่มหู
static func lofi_snare(vol: float = 0.34) -> AudioStreamWAV:
	var dur := 0.12
	var n := int(RATE * dur)
	var s := PackedFloat32Array()
	s.resize(n)
	var y := 0.0
	var ph := 0.0
	for i in n:
		var t := float(i) / float(n)
		ph += TAU * lerpf(260.0, 170.0, t) / RATE
		y += (randf_range(-1.0, 1.0) - y) * 0.38
		var body := sin(ph) * pow(1.0 - t, 6.0) * 0.45
		var snap := y * pow(1.0 - t, 3.6) * 0.72
		s[i] = (body + snap) * vol
	_soft_lpf(s, 0.48)
	return _make(s)


# ไฮแฮท/เชกเกอร์ใสๆ เบาๆ
static func lofi_hat(vol: float = 0.22) -> AudioStreamWAV:
	var dur := 0.07
	var n := int(RATE * dur)
	var s := PackedFloat32Array()
	s.resize(n)
	var prev := 0.0
	for i in n:
		var t := float(i) / float(n)
		var r := randf_range(-1.0, 1.0)
		var hp := r - prev * 0.72
		prev = r
		var env := minf(1.0, float(i) / (RATE * 0.002)) * pow(1.0 - t, 4.0)
		s[i] = hp * env * vol
	return _make(s)


# ================================================================ เสียงเอฟเฟกต์ UI & การสร้าง
# คลิกนุ่มๆ แบบไม้/หยดน้ำ
static func soft_click() -> AudioStreamWAV:
	var s := PackedFloat32Array()
	s.resize(int(RATE * 0.055))
	_add_tone(s, 0.0, 680.0, 520.0, 0.05, "warm", 0.36, 0.004, 2.8)
	_soft_lpf(s, 0.5)
	return _make(s)


static func car_horn() -> AudioStreamWAV:
	var s := PackedFloat32Array()
	s.resize(int(RATE * 0.16))
	_add_tone(s, 0.0, 392.0, 392.0, 0.12, "tri", 0.16, 0.01, 1.5)
	_add_tone(s, 0.0, 493.88, 493.88, 0.12, "tri", 0.14, 0.01, 1.5)
	_soft_lpf(s, 0.6)
	return _make(s)


# วางอาคารทั่วไป (อบอุ่น ตอบสนองชัด)
static func place_soft() -> AudioStreamWAV:
	return chord([midi_hz(60), midi_hz(67)], 0.16, 0.42, 0.025, "warm", 0.008, 2.3)


# วางถนน (ทุ้ม แน่น เบาๆ)
static func place_road() -> AudioStreamWAV:
	var s := PackedFloat32Array()
	s.resize(int(RATE * 0.13))
	_add_tone(s, 0.0, 210.0, 145.0, 0.11, "tri", 0.42, 0.006, 2.4)
	_add_tone(s, 0.0, 320.0, 260.0, 0.07, "sine", 0.16, 0.005, 3.0)
	_soft_lpf(s, 0.38)
	return _make(s)


# ลากสายไฟ/สายสื่อสาร (ติ๊กแหลมใสเล็กๆ สไตล์โมดูลาร์)
static func place_wire() -> AudioStreamWAV:
	return chord([midi_hz(72), midi_hz(79), midi_hz(84)], 0.18, 0.28, 0.028, "sine", 0.006, 2.6)


# วางท่อน้ำ/ท่อน้ำเสีย (เสียงป๊อปนุ่มคล้ายหยดน้ำ)
static func place_pipe() -> AudioStreamWAV:
	var s := PackedFloat32Array()
	s.resize(int(RATE * 0.14))
	_add_tone(s, 0.0, 310.0, 520.0, 0.11, "sine", 0.35, 0.008, 2.2)
	_add_tone(s, 0.04, 480.0, 620.0, 0.08, "sine", 0.16, 0.006, 2.6)
	_soft_lpf(s, 0.48)
	return _make(s)


# ปลูกต้นไม้ (ใส โปร่ง สดชื่น)
static func plant_tree() -> AudioStreamWAV:
	return chord([midi_hz(69), midi_hz(76), midi_hz(81)], 0.26, 0.30, 0.035, "sine", 0.01, 2.1)


# ผิดพลาดแบบนุ่ม (ไม่บาดหูเหมือน square เดิม)
static func error_soft() -> AudioStreamWAV:
	var s := PackedFloat32Array()
	s.resize(int(RATE * 0.24))
	_add_tone(s, 0.0, 220.0, 195.0, 0.10, "warm", 0.36, 0.008, 2.0)
	_add_tone(s, 0.11, 175.0, 150.0, 0.12, "warm", 0.34, 0.008, 2.0)
	_soft_lpf(s, 0.32)
	return _make(s)


# รื้อถอน (เสียงฟู่นุ่มๆ ผสมแรงกระแทกทุ้ม)
static func bulldoze_soft() -> AudioStreamWAV:
	var dur := 0.28
	var n := int(RATE * dur)
	var s := PackedFloat32Array()
	s.resize(n)
	var y := 0.0
	for i in n:
		var t := float(i) / n
		y += (randf_range(-1.0, 1.0) - y) * 0.26
		s[i] = y * pow(1.0 - t, 1.8) * 0.48
	_add_tone(s, 0.0, 125.0, 58.0, 0.22, "tri", 0.35, 0.008, 2.2)
	return _make(s)


# ================================================================ เสียงทำนอง (Melodic Stingers)
# อัปเกรดสำเร็จ: arpeggio ไล่ขึ้น 3 โน้ตอบอุ่น
static func upgrade_chime() -> AudioStreamWAV:
	return chord([midi_hz(65), midi_hz(69), midi_hz(72), midi_hz(77)], 0.38, 0.34, 0.055, "warm", 0.01, 1.9)


# เควสต์สำเร็จ: fanfare สั้นๆ สไตล์ Fmaj7
static func quest_fanfare() -> AudioStreamWAV:
	return chord([midi_hz(65), midi_hz(69), midi_hz(72), midi_hz(76), midi_hz(81)], 0.62, 0.38, 0.075, "warm", 0.012, 1.65)


# ปลดล็อกอาคาร/โซนใหม่
static func unlock_chime() -> AudioStreamWAV:
	return chord([midi_hz(60), midi_hz(64), midi_hz(67), midi_hz(71), midi_hz(74), midi_hz(79)], 0.72, 0.34, 0.065, "sine", 0.012, 1.7)


# เงินกู้ / การเงิน / ประกัน
static func coin_chime() -> AudioStreamWAV:
	return chord([midi_hz(76), midi_hz(83)], 0.26, 0.28, 0.055, "sine", 0.006, 2.2)


# เปลี่ยนชั้น (sweep โปร่งๆ นุ่มๆ ตามทิศขึ้น/ลง)
static func layer_whoosh(up: bool = true) -> AudioStreamWAV:
	var f0 := 240.0 if up else 460.0
	var f1 := 460.0 if up else 210.0
	var s := PackedFloat32Array()
	s.resize(int(RATE * 0.22))
	_add_tone(s, 0.0, f0, f1, 0.20, "sine", 0.18, 0.04, 1.8)
	_soft_lpf(s, 0.35)
	return _make(s)


# ================================================================ เสียงเหตุการณ์ / ภัยพิบัติ / เรื่องแปลก
# เตือนภัยแบบนุ่ม ไม่แสบหู
static func alarm_warn() -> AudioStreamWAV:
	var s := PackedFloat32Array()
	s.resize(int(RATE * 0.65))
	_add_tone(s, 0.0, 440.0, 420.0, 0.26, "warm", 0.28, 0.03, 1.5)
	_add_tone(s, 0.30, 350.0, 330.0, 0.32, "warm", 0.26, 0.03, 1.5)
	_soft_lpf(s, 0.30)
	return _make(s)


# แผ่นดินไหว / อุกกาบาต / คราเคน (ครืนทุ้มๆ)
static func quake_rumble() -> AudioStreamWAV:
	var dur := 1.1
	var n := int(RATE * dur)
	var s := PackedFloat32Array()
	s.resize(n)
	var y := 0.0
	for i in n:
		var t := float(i) / n
		y += (randf_range(-1.0, 1.0) - y) * 0.08
		var env := minf(1.0, t * 8.0) * pow(1.0 - t, 1.4)
		s[i] = y * env * 0.9
	_add_tone(s, 0.0, 72.0, 38.0, 1.0, "sine", 0.38, 0.08, 1.5)
	return _make(s)


# ดาวหาง / ออโรร่า / ฝนทอง / ป่างอก (ประกายโปร่งใส)
static func magic_sparkle() -> AudioStreamWAV:
	return chord([midi_hz(72), midi_hz(76), midi_hz(79), midi_hz(83), midi_hz(88), midi_hz(91)], 0.95, 0.30, 0.085, "sine", 0.02, 1.6)


# ยาน UFO
static func ufo_warble() -> AudioStreamWAV:
	var dur := 0.85
	var n := int(RATE * dur)
	var s := PackedFloat32Array()
	s.resize(n)
	var ph := 0.0
	for i in n:
		var t := float(i) / float(n)
		var f := 380.0 + sin(TAU * 6.5 * t * dur) * 95.0 + t * 120.0
		ph += TAU * f / RATE
		var env := pow(sin(PI * t), 1.1)
		s[i] = sin(ph) * env * 0.24
	_soft_lpf(s, 0.32)
	return _make(s)


# เสียงวาฬใต้ทะเล (ทุ้ม ก้อง ชวนฝัน)
static func whale_call() -> AudioStreamWAV:
	var dur := 1.8
	var n := int(RATE * dur)
	var s := PackedFloat32Array()
	s.resize(n)
	var ph := 0.0
	for i in n:
		var t := float(i) / float(n)
		var f := lerpf(210.0, 140.0, t) + sin(t * PI) * 55.0
		ph += TAU * f / RATE
		var env := pow(sin(PI * t), 1.5)
		s[i] = (sin(ph) * 0.78 + sin(ph * 2.0) * 0.22) * env * 0.32
	_soft_lpf(s, 0.25)
	return _make(s)


# เรดาห์ตรวจจับสัญญาณ
static func radar_ping() -> AudioStreamWAV:
	var dur := 0.36
	var n := int(RATE * dur)
	var s := PackedFloat32Array()
	s.resize(n)
	var ph := 0.0
	for i in n:
		var t := float(i) / float(n)
		ph += TAU * 1320.0 / RATE
		var env := minf(1.0, float(i) / (RATE * 0.008)) * pow(1.0 - t, 2.4)
		s[i] = sin(ph) * env * 0.28
	_soft_lpf(s, 0.45)
	return _make(s)


# ยิงจรวดตอบโต้ (Whoosh + Rumble)
static func missile_launch() -> AudioStreamWAV:
	var dur := 0.95
	var n := int(RATE * dur)
	var s := PackedFloat32Array()
	s.resize(n)
	var y := 0.0
	for i in n:
		var t := float(i) / float(n)
		y += (randf_range(-1.0, 1.0) - y) * lerpf(0.08, 0.28, minf(1.0, t * 2.0))
		var env := minf(1.0, t * 8.0) * pow(1.0 - t, 1.25)
		s[i] = y * env * 0.72
	_add_tone(s, 0.0, 140.0, 52.0, 0.65, "sine", 0.30, 0.03, 1.5)
	return _make(s)


# สกัดกั้นจรวดสำเร็จกลางอากาศ
static func intercept_pop() -> AudioStreamWAV:
	var dur := 0.38
	var n := int(RATE * dur)
	var s := PackedFloat32Array()
	s.resize(n)
	var y := 0.0
	for i in n:
		var t := float(i) / float(n)
		y += (randf_range(-1.0, 1.0) - y) * 0.22
		s[i] = y * pow(1.0 - t, 2.6) * 0.42
	_add_tone(s, 0.0, 620.0, 980.0, 0.14, "sine", 0.22, 0.01, 2.0)
	_add_tone(s, 0.08, 880.0, 1320.0, 0.24, "sine", 0.18, 0.01, 2.0)
	return _make(s)


# ================================================================ บรรยากาศ (Ambience)
# เสียงอื้อของเมือง (ลูปไร้รอยต่อด้วย crossfade)
static func hum(dur: float = 3.0) -> AudioStreamWAV:
	var n := int(RATE * dur)
	var xf := int(RATE * 0.2)
	var a := PackedFloat32Array()
	a.resize(n + xf)
	var y := 0.0
	for i in n + xf:
		y += (randf_range(-1.0, 1.0) - y) * 0.03
		a[i] = y * 5.0
	var s := PackedFloat32Array()
	s.resize(n)
	for i in n:
		s[i] = a[i]
	for i in xf:
		var k := float(i) / xf
		s[i] = a[i] * k + a[n + i] * (1.0 - k)
	return _make(s, true)


# จิ้งหรีดตอนกลางคืน (เบาและนุ่ม): ชุดเสียงสั้นๆ 3 จังหวะ ห่างกันนาน ความยาวลูป 2 วินาที (ลูป 4 วินาทีทำให้เกมแครช SIGSEGV ในเธรดเสียงบน Android: อย่าเพิ่ม)
static func crickets() -> AudioStreamWAV:
	var n := RATE * 2
	var s := PackedFloat32Array()
	s.resize(n)
	for i in n:
		var t := float(i) / RATE
		if t < 0.9:
			var pulse := fposmod(t, 0.3)
			if pulse < 0.12:
				var env := pow(sin(PI * pulse / 0.12), 2.0)
				s[i] = (sin(TAU * 3100.0 * t) + 0.3 * sin(TAU * 6200.0 * t)) * env * 0.08
	return _make(s, true)
