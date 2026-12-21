extends RefCounted
## ตัวช่วยสไตล์และฟอร์แมต UI ที่ใช้ซ้ำได้ across main.gd / modals

static func fmt_num(n: int) -> String:
	var neg := n < 0
	var s := str(abs(n))
	var out := ""
	var c := 0
	for i in range(s.length() - 1, -1, -1):
		if c > 0 and c % 3 == 0:
			out = "," + out
		out = s[i] + out
		c += 1
	return ("-" + out) if neg else out


static func set_bar_color(bar: ProgressBar, col: Color) -> void:
	if bar.has_theme_stylebox_override("fill"):
		var existing := bar.get_theme_stylebox("fill") as StyleBoxFlat
		if existing != null:
			if existing.bg_color.is_equal_approx(col):
				return
			existing.bg_color = col
			return
	var fill := StyleBoxFlat.new()
	fill.bg_color = col
	fill.set_corner_radius_all(5)
	bar.add_theme_stylebox_override("fill", fill)


static func card_box(bg: Color, border: Color, top_border: int = 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	if top_border > 0:
		sb.border_width_top = top_border
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	return sb


static func make_bar(h: float = 10.0) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.max_value = 100.0
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, h)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.08, 0.11, 0.16, 0.95)
	bg.set_corner_radius_all(5)
	bar.add_theme_stylebox_override("background", bg)
	set_bar_color(bar, Color("#4faee8"))
	return bar


static func hud_box(bg: Color, border: Color, bw: int = 1, radius: int = 8, px: int = 10, py: int = 6, accent_left: int = 0, accent_top: int = 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	if accent_left > 0:
		sb.border_width_left = accent_left
	if accent_top > 0:
		sb.border_width_top = accent_top
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = px
	sb.content_margin_right = px
	sb.content_margin_top = py
	sb.content_margin_bottom = py
	return sb


static func style_btn(b: Button, accent: Color = Color("#ffd98a"), radius: int = 8, px: int = 8, py: int = 4, left_accent: bool = false, top_accent: bool = false) -> void:
	var n := hud_box(Color(0.11, 0.15, 0.21, 0.90), Color(0.28, 0.37, 0.49, 0.60), 1, radius, px, py)
	var h := hud_box(Color(0.17, 0.23, 0.32, 0.95), Color(accent.r, accent.g, accent.b, 0.65), 1, radius, px, py)
	var p := hud_box(Color(0.18, 0.25, 0.36, 0.98), accent, 1 if (left_accent or top_accent) else 2, radius, px, py, 4 if left_accent else 0, 3 if top_accent else 0)
	var d := hud_box(Color(0.08, 0.10, 0.14, 0.55), Color(0.20, 0.25, 0.32, 0.35), 1, radius, px, py)
	b.add_theme_stylebox_override("normal", n)
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("pressed", p)
	b.add_theme_stylebox_override("hover_pressed", p)
	b.add_theme_stylebox_override("focus", h)
	b.add_theme_stylebox_override("disabled", d)
	b.add_theme_color_override("font_color", Color("#dce7f5"))
	b.add_theme_color_override("font_hover_color", Color("#ffffff"))
	b.add_theme_color_override("font_pressed_color", accent)
	b.add_theme_color_override("font_hover_pressed_color", accent)

