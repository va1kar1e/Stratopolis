extends RefCounted

## ข้อมูลภูมิภาคทั้ง 5 แห่งบนลูกโลก
## coastal = พื้นที่ชายฝั่ง (ค่าเริ่มต้น/แมพเดิม)
## island  = หมู่เกาะกลางทะเล
## highland = ป่าและภูเขามีแม่น้ำ (ไม่มีทะเล -> ไม่มีโซนพื้นน้ำ/ใต้น้ำ)
## desert  = ทะเลทรายมีโอเอซิสเป็นศูนย์กลาง + ขอบทะเลนิดเดียว
## arctic  = ขั้วโลกเหนือติดทะเล

const ORDER := ["coastal", "island", "highland", "desert", "arctic", "apocalypse"]

const DATA := {
	"coastal": {
		"id": "coastal",
		"name_en": "Coastal Bay",
		"name_th": "พื้นที่ชายฝั่ง",
		"desc_en": "Balanced shoreline, fertile plains, river & open sea.",
		"desc_th": "ชายฝั่งสมดุล ที่ราบอุดมสมบูรณ์ แม่น้ำและทะเลเปิด",
		"diff": 1,
		"diff_en": "Easy",
		"diff_th": "ง่าย",
		"has_sea": true,
		"lat": 14.0,
		"lon": 100.0,
		"color": "#5ad28c",
		"start_money": 5000.0,
		"solar_mult": 1.0,
		"wind_mult": 1.0,
		"fish_mult": 1.0,
		"tour_mult": 1.0,
		"ground_tint": "#7ac369",
		"mods_en": "6 Layers · Balanced Economy",
		"mods_th": "6 โซน · เศรษฐกิจสมดุล",
	},
	"island": {
		"id": "island",
		"name_en": "Island Archipelago",
		"name_th": "หมู่เกาะกลางทะเล",
		"desc_en": "Small islands surrounded by wide sea. Strong wind, fishing & tourism.",
		"desc_th": "เกาะน้อยใหญ่กลางทะเลกว้าง ลมแรง ประมงและท่องเที่ยวเด่น",
		"diff": 2,
		"diff_en": "Medium",
		"diff_th": "ปานกลาง",
		"has_sea": true,
		"lat": -8.0,
		"lon": 148.0,
		"color": "#3cb8ff",
		"start_money": 5500.0,
		"solar_mult": 1.08,
		"wind_mult": 1.35,
		"fish_mult": 1.35,
		"tour_mult": 1.30,
		"ground_tint": "#75cc78",
		"mods_en": "6 Layers · Wind +35% · Fish +35% · Tour +30%",
		"mods_th": "6 โซน · ลม +35% · ประมง +35% · ท่องเที่ยว +30%",
	},
	"highland": {
		"id": "highland",
		"name_en": "Forest Highlands",
		"name_th": "ป่าและภูเขา (แม่น้ำ)",
		"desc_en": "Dense forests, ore-rich peaks & winding rivers. No sea — fish in rivers & lakes.",
		"desc_th": "ป่าทึบ ภูเขาแร่สูง และแม่น้ำคดเคี้ยว ไม่มีทะเล (ทำประมงในแม่น้ำ/ทะเลสาบ)",
		"diff": 3,
		"diff_en": "Challenging",
		"diff_th": "ค่อนข้างยาก",
		"has_sea": false,
		"lat": 44.0,
		"lon": 12.0,
		"color": "#8be04e",
		"start_money": 4800.0,
		"solar_mult": 0.85,
		"wind_mult": 1.15,
		"fish_mult": 1.10,
		"tour_mult": 1.12,
		"ground_tint": "#589f4e",
		"mods_en": "4 Layers (No Sea/Subsea) · River Fishing · Ore Rich",
		"mods_th": "4 โซน (ไม่มีพื้นน้ำ/ใต้น้ำ) · ประมงแม่น้ำ · แร่อุดม",
	},
	"desert": {
		"id": "desert",
		"name_en": "Desert Oasis",
		"name_th": "ทะเลทรายโอเอซิส",
		"desc_en": "Central oasis hub, intense sun & small coastal edge. Precious water.",
		"desc_th": "โอเอซิสกลางทะเลทราย แดดแรง มีขอบทะเลเล็กน้อย น้ำมีค่า",
		"diff": 4,
		"diff_en": "Hard",
		"diff_th": "ยาก",
		"has_sea": true,
		"lat": 24.0,
		"lon": 32.0,
		"color": "#f6c153",
		"start_money": 4500.0,
		"solar_mult": 1.45,
		"wind_mult": 0.90,
		"fish_mult": 0.80,
		"tour_mult": 1.18,
		"ground_tint": "#dfb978",
		"mods_en": "6 Layers (Small Sea) · Solar +45% · Scarce Trees",
		"mods_th": "6 โซน (ทะเลนิดเดียว) · โซลาร์ +45% · ป่าน้อย",
	},
	"arctic": {
		"id": "arctic",
		"name_en": "Arctic Coast",
		"name_th": "ขั้วโลกเหนือติดทะเล",
		"desc_en": "Frozen coast, low sun, fierce wind & rich deep-sea resources.",
		"desc_th": "ชายฝั่งน้ำแข็ง แดดน้อย ลมแรง ทรัพยากรใต้ทะเลและแร่สูง",
		"diff": 5,
		"diff_en": "Very Hard",
		"diff_th": "ยากมาก",
		"has_sea": true,
		"lat": 68.0,
		"lon": -22.0,
		"color": "#9be7ff",
		"start_money": 4200.0,
		"solar_mult": 0.45,
		"wind_mult": 1.35,
		"fish_mult": 1.25,
		"tour_mult": 1.22,
		"ground_tint": "#d7e8f5",
		"mods_en": "6 Layers · Solar -55% · Wind +35% · Rich Oil/Ore",
		"mods_th": "6 โซน · โซลาร์ -55% · ลม +35% · แร่/น้ำมันสูง",
	},
	"apocalypse": {
		"id": "apocalypse",
		"name_en": "Zombie Earth (Top-Down)",
		"name_th": "โลกล่มสลาย (บนลงล่าง)",
		"desc_en": "Only the Moon survived! Start on the Moon, descend layer by layer, reclaim ruined cities & push back zombies.",
		"desc_th": "ดวงจันทร์รอดแห่งเดียว! เริ่มจากดวงจันทร์ แล้วลงมากู้เมืองร้างทีละชั้น สร้างฐานขยายเขตปลอดภัยสู้ซอมบี้",
		"diff": 5,
		"diff_en": "Survival",
		"diff_th": "เอาตัวรอด",
		"has_sea": true,
		"lat": -22.0,
		"lon": -58.0,
		"color": "#da3832",
		"start_money": 18000.0,
		"solar_mult": 0.90,
		"wind_mult": 1.10,
		"fish_mult": 0.85,
		"tour_mult": 0.80,
		"ground_tint": "#6e7b58",
		"mods_en": "Top-Down (Moon → Earth) · Pre-built Ruins · Safe-Zone Expansion",
		"mods_th": "เล่นบนลงล่าง (จันทร์ → โลก) · เมืองร้างพร้อมซาก · ขยายเขตปลอดภัย",
	},
}

static func get_cfg(id: String) -> Dictionary:
	return DATA.get(id, DATA["coastal"])

static func has_sea(id: String) -> bool:
	return bool(get_cfg(id).get("has_sea", true))

static func diff_stars(id: String) -> String:
	var d := int(get_cfg(id).get("diff", 1))
	return "★".repeat(d) + "☆".repeat(maxi(0, 5 - d))

static func r_name(id: String, is_th: bool) -> String:
	var c := get_cfg(id)
	return str(c["name_th"] if is_th else c["name_en"])

static func r_desc(id: String, is_th: bool) -> String:
	var c := get_cfg(id)
	return str(c["desc_th"] if is_th else c["desc_en"])

static func r_diff(id: String, is_th: bool) -> String:
	var c := get_cfg(id)
	return str(c["diff_th"] if is_th else c["diff_en"])

static func r_mods(id: String, is_th: bool) -> String:
	var c := get_cfg(id)
	return str(c["mods_th"] if is_th else c["mods_en"])

static func latlon_to_vec3(lat_deg: float, lon_deg: float, radius: float) -> Vector3:
	var lat := deg_to_rad(lat_deg)
	var lon := deg_to_rad(lon_deg)
	return Vector3(
		cos(lat) * cos(lon) * radius,
		sin(lat) * radius,
		cos(lat) * sin(lon) * radius
	)
