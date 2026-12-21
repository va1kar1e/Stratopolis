extends RefCounted
# สังเคราะห์เสียงด้วยโค้ดทั้งหมด (AudioStreamWAV 16 บิต โมโน) ไม่ต้องมีไฟล์เสียง

const RATE := 22050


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


# โทนเสียง: ไล่ความถี่ f0 -> f1, wave = "sine" หรือ "square"
static func tone(f0: float, f1: float, dur: float, wave: String = "sine", vol: float = 0.5) -> AudioStreamWAV:
	var n := int(RATE * dur)
	var s := PackedFloat32Array()
	s.resize(n)
	var ph := 0.0
	for i in n:
		var t := float(i) / n
		ph += TAU * lerpf(f0, f1, t) / RATE
		var v := sin(ph)
		if wave == "square":
			v = 0.6 if v >= 0.0 else -0.6
		s[i] = v * minf(1.0, t * 40.0) * pow(1.0 - t, 2.0) * vol
	return _make(s)


# เสียงฟู่ (เสียงรื้อถอน)
static func noise_burst(dur: float, vol: float = 0.5) -> AudioStreamWAV:
	var n := int(RATE * dur)
	var s := PackedFloat32Array()
	s.resize(n)
	var y := 0.0
	for i in n:
		var t := float(i) / n
		y += (randf_range(-1.0, 1.0) - y) * 0.35
		s[i] = y * pow(1.0 - t, 2.0) * vol
	return _make(s)


# เสียงอื้อของเมือง (ลูปไร้รอยต่อด้วย crossfade)
static func hum(dur: float = 3.0) -> AudioStreamWAV:
	var n := int(RATE * dur)
	var xf := int(RATE * 0.2)
	var a := PackedFloat32Array()
	a.resize(n + xf)
	var y := 0.0
	for i in n + xf:
		y += (randf_range(-1.0, 1.0) - y) * 0.03
		a[i] = y * 6.0
	var s := PackedFloat32Array()
	s.resize(n)
	for i in n:
		s[i] = a[i]
	for i in xf:
		var k := float(i) / xf
		s[i] = a[i] * k + a[n + i] * (1.0 - k)
	return _make(s, true)


# จิ้งหรีดตอนกลางคืน (เบาและนุ่ม): ชุดเสียงสั้นๆ 3 จังหวะ ห่างกันนาน ความยาวลูป 2 วินาที (ลูป 4 วินาทีทำให้เกมแครช SIGSEGV ในเธรดเสียงบน Android: อย่าเพิ่ม) โทนต่ำลงและมีเอนเวโลปนุ่ม ไม่แหลม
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
				s[i] = (sin(TAU * 3100.0 * t) + 0.3 * sin(TAU * 6200.0 * t)) * env * 0.10
	return _make(s, true)
