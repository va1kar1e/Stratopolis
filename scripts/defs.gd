extends RefCounted
# ค่าคงที่และข้อมูลอาคารทั้งหมด (ปรับบาลานซ์เกมที่นี่)

const NONE := 0
const ROAD := 1
const HOUSE := 2
const SHOP := 3
const POWER := 4
const WATER := 5
const LANDFILL := 6
const POLE := 7
const PIPE := 8
const LIFT := 9       # ลิฟต์/ปล่องแนวดิ่ง ทะลุทุกชั้น (ถนน+ไฟ+น้ำ+ราง)
const STATION := 10   # สถานีรถไฟฟ้า
const TRACK := 11     # รางรถไฟฟ้า
const LUMBER := 12    # โรงไม้ (ต้องอยู่ใกล้ป่า)
const FISHERY := 13   # ท่าประมง (ต้องอยู่ติดแม่น้ำ/ทะเล)
const MINE := 14      # เหมืองแร่ (ต้องสร้างบนแหล่งแร่)
const SOLAR := 15      # โซลาร์เซลล์ (ผลิตไฟเฉพาะตอนมีแดด)
const WASTEWATER := 16 # โรงบำบัดน้ำเสีย
const PARK := 17       # สวนสาธารณะ
const MSTATION := 18   # สถานีรถไฟฟ้าแม่เหล็ก (maglev)
const MTRACK := 19     # รางรถไฟฟ้าแม่เหล็ก
const FARM := 20       # ฟาร์มปศุสัตว์ (เลี้ยง + เพาะพันธุ์)
const EXPORT := 21     # ศูนย์ส่งออก
# --- เฉพาะชั้นฟ้า ---
const WIND := 22       # กังหันลม
const CLOUDWATER := 24 # เครื่องเก็บน้ำจากเมฆ
const RECYCLE := 25    # ศูนย์รีไซเคิล (แทนที่ฝังกลบบนฟ้า)
const CONDO := 26      # คอนโดจรวดลอยฟ้า
const MALL := 28       # สกายมอลล์
const HOTEL := 29      # โรงแรมลอยฟ้า (ท่องเที่ยว)
const AIRPORT := 30    # ท่าอากาศยานลอยฟ้า (ส่งออก)
# --- เฉพาะชั้นใต้ดิน ---
const GEOTHERMAL := 23 # โรงไฟฟ้าความร้อนใต้พิภพ
const BUNKER := 27     # ที่พักใต้ดิน
const FACTORY := 31    # โรงถลุง/แปรรูปแร่
# --- เฉพาะโซนใต้น้ำ (ครึ่งใต้ของชั้นใต้ดิน) ---
const SEADOME := 32    # บ้านโดมใต้ทะเล
const TIDAL := 33      # กังหันกระแสน้ำ
const SEAFARM := 34    # ฟาร์มสาหร่าย/เลี้ยงปลา
const DESAL := 35      # โรงกลั่นน้ำทะเล

# ภูมิประเทศ (เก็บแยกจากอาคารในแต่ละช่อง)
const T_GRASS := 0
const T_TREES := 1
const T_WATER := 2
const T_MOUNTAIN := 3
const T_ORE := 4
const T_OIL := 5      # แหล่งน้ำมัน (ใต้น้ำ)
const T_GAS := 6      # แหล่งก๊าซธรรมชาติ (ใต้น้ำ)
const T_SCHOOL := 7   # ฝูงปลาทะเล (ใต้น้ำ)
const T_LAND := 8     # ชั้นใต้น้ำ: ช่องที่อยู่ใต้แผ่นดิน (ไม่ใช่ผืนน้ำ) สร้างไม่ได้
const TERRAIN_NAMES := ["ที่ว่าง", "ป่าไม้", "แม่น้ำ/ทะเล", "ภูเขา", "แหล่งแร่", "แหล่งน้ำมัน", "แหล่งก๊าซธรรมชาติ", "ฝูงปลาทะเล"]
const BRIDGE_TYPES := [ROAD, LANE, CURVE, HIGHWAY, EXPRESSWAY, PIPE, TRACK, POLE, MTRACK]   # สร้างบนน้ำได้เป็นสะพาน (ราคา x3)
const WATER_BUILD := [PORT, LIFT, SOLAR, WIND, FISHERY, HYDRO]   # สิ่งก่อสร้างที่ลอยบนน้ำได้
const BRIDGE_MULT := 3.0
const MOUNTAIN_CLEAR_COST := 100
const LUMBER_R := 3        # รัศมีหาป่า (ช่อง)
const LUMBER_MIN := 3      # ต้องมีต้นไม้ในรัศมีอย่างน้อย
const FISH_R := 2
const FISH_MIN := 3        # ต้องมีน้ำในรัศมีอย่างน้อย
const UNDERGROUND_ORE_BONUS := 1.5
const PAN := 100
const BULLDOZE := 101
const PLANT := 102     # เครื่องมือปลูกต้นไม้

const ROAD_CAP := 8          # รถ/เที่ยวต่อช่องถนนก่อนจะติด
const TICK_SECONDS := 3.0
# ภาษีและงบประมาณ
const TAX_BASE := 9          # % อัตราภาษีมาตรฐาน
const TAX_MAX := 20
const TAX_BONUS := 1.12      # ชดเชยค่างบรายหมวดที่เริ่มหักตามค่าเริ่มต้น
const BUD_MAX := 150         # % ระดับงบสูงสุด (100 = ปกติ)
const DEBT_RATE := 0.012     # ดอกเบี้ยต่อรอบ
const LOAN_STEP := 5000
const BUD_COSTS := {"edu": 0.12, "safe": 0.0003, "env": 0.08}   # ต่อประชากร / ต่อมูลค่าอาคาร
# โซนเฉพาะ: สิ่งปลูกสร้างที่ต้องอยู่ใกล้ภูมิประเทศบางแบบ [ภูมิประเทศ, รัศมี, จำนวนช่องขั้นต่ำ, ข้อความ]
const ZONE_RULES := {
	BEACHRESORT: [2, 2, 5, "รีสอร์ทชายหาดต้องอยู่ติดน้ำ (ในรัศมี 2 ช่องมีน้ำ 5+ ช่อง)"],
	SKIRESORT: [3, 3, 4, "รีสอร์ทสกีต้องอยู่ใกล้ภูเขา (ในรัศมี 3 ช่องมีภูเขา 4+ ช่อง)"],
	CRYSTALCAVE: [4, 3, 3, "ถ้ำคริสตัลต้องอยู่ใกล้เส้นแร่ใต้ดิน (ในรัศมี 3 ช่องมีแร่ 3+ ช่อง)"],
	AQUARIUM: [7, 4, 3, "พิพิธภัณฑ์สัตว์น้ำต้องอยู่ใกล้ฝูงปลา (ในรัศมี 4 ช่องมีฝูงปลา 3+ ช่อง)"],
	OBSERVATORY: [4, 3, 2, "หอดูดาวต้องอยู่ใกล้ก้อนดาวเคราะห์น้อย (ในรัศมี 3 ช่องมีก้อนแร่ 2+ ช่อง)"],
}

const INFO := {
	ROAD: {"name": "ถนน", "cost": 20, "upkeep": 0.2},
	LANE: {"name": "ถนนลูกรัง", "cost": 8, "upkeep": 0.1},
	CURVE: {"name": "ทางโค้ง", "cost": 30, "upkeep": 0.25},
	HIGHWAY: {"name": "ทางหลวง", "cost": 65, "upkeep": 0.6},
	EXPRESSWAY: {"name": "ทางด่วน", "cost": 140, "upkeep": 1.2},
	HOUSE: {"name": "บ้าน", "cost": 150, "power": 8.0, "water": 6.0, "waste": 5.0, "pop": 4},
	SHOP: {"name": "ร้านค้า", "cost": 300, "power": 15.0, "water": 8.0, "waste": 9.0},
	POWER: {"name": "โรงไฟฟ้า", "cost": 1200, "supply": 120.0, "upkeep": 8.0},
	WATER: {"name": "ปั๊มน้ำ", "cost": 800, "supply": 100.0, "upkeep": 5.0},
	LANDFILL: {"name": "ที่ฝังกลบ", "cost": 600, "supply": 100.0, "radius": 9, "upkeep": 4.0},
	POLE: {"name": "เสาไฟ", "cost": 30, "upkeep": 0.3},
	PIPE: {"name": "ท่อน้ำ", "cost": 20, "upkeep": 0.2},
	LIFT: {"name": "ลิฟต์", "cost": 250, "upkeep": 1.5},
	STATION: {"name": "สถานี", "cost": 600, "upkeep": 6.0},
	TRACK: {"name": "ราง", "cost": 40, "upkeep": 0.6},
	LUMBER: {"name": "โรงไม้", "cost": 700, "power": 12.0, "water": 4.0, "waste": 6.0, "upkeep": 6.0, "output": 26.0},
	FISHERY: {"name": "ท่าประมง", "cost": 600, "power": 8.0, "water": 6.0, "waste": 6.0, "upkeep": 5.0, "output": 18.0},
	MINE: {"name": "เหมืองแร่", "cost": 1500, "power": 25.0, "water": 10.0, "waste": 12.0, "upkeep": 12.0, "output": 65.0},
	SOLAR: {"name": "โซลาร์เซลล์", "cost": 450, "supply": 30.0, "upkeep": 0.8},
	WASTEWATER: {"name": "บำบัดน้ำเสีย", "cost": 900, "supply": 100.0, "radius": 10, "upkeep": 7.0},
	PARK: {"name": "สวน", "cost": 250, "upkeep": 1.5},
	MSTATION: {"name": "สถานีแม่เหล็ก", "cost": 1800, "upkeep": 14.0, "skill": 30},
	MTRACK: {"name": "รางแม่เหล็ก", "cost": 100, "upkeep": 1.2},
	FARM: {"name": "ฟาร์มปศุสัตว์", "cost": 500, "power": 6.0, "water": 8.0, "waste": 8.0, "upkeep": 4.0},
	EXPORT: {"name": "ศูนย์ส่งออก", "cost": 1200, "power": 10.0, "water": 3.0, "waste": 8.0, "upkeep": 10.0, "export_cap": 40.0},
	WIND: {"name": "กังหันลม", "cost": 700, "supply": 45.0, "upkeep": 1.2},
	CLOUDWATER: {"name": "เก็บน้ำจากเมฆ", "cost": 600, "supply": 70.0, "upkeep": 3.0},
	RECYCLE: {"name": "รีไซเคิล", "cost": 800, "supply": 90.0, "radius": 9, "upkeep": 6.0},
	CONDO: {"name": "คอนโดจรวด", "cost": 450, "power": 14.0, "water": 10.0, "waste": 8.0, "pop": 8},
	MALL: {"name": "สกายมอลล์", "cost": 900, "power": 30.0, "water": 14.0, "waste": 16.0, "upkeep": 8.0, "shop_w": 2.2},
	HOTEL: {"name": "โรงแรมฟ้า", "cost": 1100, "power": 20.0, "water": 12.0, "waste": 10.0, "upkeep": 9.0, "tourism": 40.0},
	PORT: {"name": "ท่าเรือ", "cost": 1800, "power": 14.0, "water": 3.0, "waste": 6.0, "upkeep": 40.0, "export_cap": 60.0},
	HELIPAD: {"name": "ลานจอด ฮ", "cost": 900, "power": 6.0, "water": 2.0, "waste": 3.0, "upkeep": 7.0, "tourism": 14.0},
	AIRFIELD: {"name": "ลานเครื่องบิน", "cost": 1500, "power": 14.0, "water": 4.0, "waste": 6.0, "upkeep": 11.0, "export_cap": 35.0},
	AIRPORT: {"name": "ท่าอากาศยาน", "cost": 2000, "power": 35.0, "water": 10.0, "waste": 14.0, "upkeep": 16.0, "export_cap": 70.0, "skill": 35},
	GEOTHERMAL: {"name": "ความร้อนใต้พิภพ", "cost": 2000, "supply": 110.0, "upkeep": 10.0, "skill": 15},
	BUNKER: {"name": "ที่พักใต้ดิน", "cost": 120, "power": 6.0, "water": 4.0, "waste": 3.0, "pop": 3},
	SEADOME: {"name": "โดมใต้น้ำ", "cost": 220, "power": 10.0, "water": 3.0, "waste": 4.0, "pop": 5},
	TIDAL: {"name": "กังหันน้ำ", "cost": 800, "supply": 55.0, "upkeep": 1.5},
	SEAFARM: {"name": "ฟาร์มทะเล", "cost": 650, "power": 9.0, "water": 0.0, "waste": 5.0, "upkeep": 5.0},
	DESAL: {"name": "กลั่นน้ำทะเล", "cost": 900, "supply": 85.0, "upkeep": 5.0},
	OILRIG: {"name": "แท่นน้ำมัน", "cost": 2500, "power": 20.0, "water": 4.0, "waste": 12.0, "upkeep": 20.0, "skill": 25},
	GASRIG: {"name": "แท่นก๊าซ", "cost": 2000, "power": 16.0, "water": 4.0, "waste": 10.0, "upkeep": 14.0, "skill": 25},
	DEEPFISH: {"name": "ประมงทะเล", "cost": 900, "power": 12.0, "water": 5.0, "waste": 8.0, "upkeep": 7.0, "skill": 15},
	FIRESTATION: {"name": "สถานีดับเพลิง", "cost": 700, "upkeep": 6.0},
	SCHOOL: {"name": "โรงเรียน", "cost": 600, "upkeep": 22.0},
	UNIVERSITY: {"name": "มหาวิทยาลัย", "cost": 2400, "upkeep": 80.0, "skill": 10},
	WARNCENTER: {"name": "ศูนย์เตือนภัย", "cost": 1200, "upkeep": 10.0, "skill": 20},
	SPACEHAB: {"name": "โมดูลที่พักอวกาศ", "cost": 900, "power": 24.0, "water": 14.0, "waste": 10.0, "pop": 16},
	SOLARARRAY: {"name": "แผงโซลาร์อวกาศ", "cost": 900, "supply": 160.0, "upkeep": 2.0},
	ICEPLANT: {"name": "โรงน้ำแข็งอวกาศ", "cost": 1100, "supply": 140.0, "upkeep": 6.0},
	ASTEROIDMINE: {"name": "เหมืองดาวเคราะห์น้อย", "cost": 3000, "power": 30.0, "water": 6.0, "waste": 10.0, "upkeep": 25.0, "skill": 30},
	LAUNCHPAD: {"name": "ฐานปล่อยจรวด", "cost": 3500, "power": 40.0, "water": 12.0, "waste": 16.0, "upkeep": 35.0, "export_cap": 120.0, "skill": 40},
	BEACHRESORT: {"name": "รีสอร์ทชายหาด", "cost": 1600, "power": 18.0, "water": 12.0, "waste": 10.0, "upkeep": 10.0, "tourism": 45.0},
	SKIRESORT: {"name": "รีสอร์ทสกีภูเขา", "cost": 2200, "power": 22.0, "water": 14.0, "waste": 10.0, "upkeep": 14.0, "tourism": 55.0},
	HYDRO: {"name": "เขื่อนไฟฟ้า", "cost": 1800, "supply": 150.0, "upkeep": 8.0},
	CRYSTALCAVE: {"name": "ถ้ำคริสตัล", "cost": 1400, "power": 14.0, "water": 6.0, "waste": 6.0, "upkeep": 8.0, "tourism": 38.0},
	AQUARIUM: {"name": "พิพิธภัณฑ์สัตว์น้ำ", "cost": 1500, "power": 16.0, "water": 10.0, "waste": 8.0, "upkeep": 10.0, "tourism": 42.0},
	OBSERVATORY: {"name": "หอดูดาวอวกาศ", "cost": 2600, "power": 20.0, "water": 8.0, "waste": 6.0, "upkeep": 12.0, "tourism": 36.0, "skill": 20},
	SHUTTLEPORT: {"name": "ท่ายานรับส่ง", "cost": 1800, "power": 16.0, "water": 4.0, "waste": 6.0, "upkeep": 14.0},
	FACTORY: {"name": "โรงถลุงแร่", "cost": 1400, "power": 30.0, "water": 12.0, "waste": 14.0, "upkeep": 12.0, "process": 25.0, "skill": 15},
}

# สิ่งปลูกสร้างที่แต่ละชั้นสร้างได้ (0 = ใต้ดิน, 1 = พื้นดิน, 2 = ชั้นฟ้า)
const LAYER_ALLOWED := [
	[ROAD, LANE, CURVE, HIGHWAY, BUNKER, SHOP, CRYSTALCAVE, POLE, PIPE, WATER, LANDFILL, GEOTHERMAL, WASTEWATER, MINE, FACTORY, EXPORT, LIFT, STATION, TRACK, MSTATION, MTRACK, FIRESTATION, WARNCENTER, SCHOOL, UNIVERSITY],
	[ROAD, LANE, CURVE, HIGHWAY, EXPRESSWAY, HOUSE, SHOP, SHUTTLEPORT, BEACHRESORT, SKIRESORT, POLE, PIPE, POWER, HYDRO, WATER, LANDFILL, WASTEWATER, SOLAR, WIND, PORT, PARK, LUMBER, FISHERY, MINE, FARM, EXPORT, LIFT, STATION, TRACK, MSTATION, MTRACK, FIRESTATION, WARNCENTER, SCHOOL, UNIVERSITY],
	[ROAD, LANE, CURVE, HIGHWAY, EXPRESSWAY, CONDO, MALL, SHUTTLEPORT, POLE, PIPE, WIND, SOLAR, CLOUDWATER, RECYCLE, WASTEWATER, PARK, HOTEL, HELIPAD, AIRFIELD, AIRPORT, LIFT, STATION, TRACK, MSTATION, MTRACK, FIRESTATION, WARNCENTER, SCHOOL, UNIVERSITY],
	[ROAD, LANE, CURVE, HIGHWAY, SEADOME, SHOP, AQUARIUM, POLE, PIPE, TIDAL, DESAL, LANDFILL, WASTEWATER, MINE, SEAFARM, DEEPFISH, OILRIG, GASRIG, EXPORT, LIFT, STATION, TRACK, MSTATION, MTRACK, FIRESTATION, WARNCENTER, SCHOOL, UNIVERSITY],
	[ROAD, SPACEHAB, SHOP, HOTEL, SHUTTLEPORT, OBSERVATORY, POLE, PIPE, SOLARARRAY, ICEPLANT, RECYCLE, WASTEWATER, PARK, ASTEROIDMINE, LAUNCHPAD, LIFT, FIRESTATION, WARNCENTER, SCHOOL, UNIVERSITY],
]
const LAYER_BLURB := [
	"ใต้ดิน (ใต้แผ่นดิน): เหมือง โรงถลุง ที่ฝังกลบ ความร้อนใต้พิภพ ที่พักใต้ดิน",
	"พื้นดิน: บ้าน ฟาร์ม โรงไม้ ท่าประมง โรงไฟฟ้า ปั๊มน้ำ",
	"ชั้นฟ้า: คอนโดจรวด สกายมอลล์ โรงแรม สนามบิน กังหันลม โซลาร์",
	"ใต้น้ำ (ใต้ผืนน้ำ): โดมใต้น้ำ กังหันน้ำ กลั่นน้ำ ฟาร์มทะเล ประมงทะเล แท่นน้ำมัน แท่นก๊าซ เหมืองใต้ทะเล",
	"อวกาศ: สถานีอวกาศ โมดูลที่พัก แผงโซลาร์ โรงน้ำแข็ง เหมืองดาวเคราะห์น้อย ฐานปล่อยจรวด (ต่อขึ้นจากชั้นฟ้าด้วยลิฟต์)",
]
const HOVER_TYPES := [SPACEHAB, SOLARARRAY, CONDO, MALL, HOTEL, HELIPAD, AIRFIELD, AIRPORT, WIND, CLOUDWATER, RECYCLE, SOLAR, PARK, WASTEWATER, STATION, MSTATION]
# --- ชั้นใต้น้ำ (ชั้นแยก ระดับความลึกเท่าชั้นใต้ดิน) ---
const OILRIG := 36     # แท่นขุดน้ำมัน
const GASRIG := 37     # แท่นขุดก๊าซธรรมชาติ
const DEEPFISH := 38   # เรือประมงน้ำลึก
const FIRESTATION := 39   # สถานีดับเพลิง
const SCHOOL := 41        # โรงเรียน (ทักษะพื้นฐาน)
const UNIVERSITY := 42    # มหาวิทยาลัย (ทักษะสูง ต้องมีโรงเรียนรองรับก่อน)
const SPACEHAB := 44      # ชั้นอวกาศ: โมดูลที่พัก
const SOLARARRAY := 45    # ชั้นอวกาศ: แผงโซลาร์ (แดดตลอด 24 ชม.)
const ICEPLANT := 46      # ชั้นอวกาศ: โรงน้ำแข็ง/น้ำ
const ASTEROIDMINE := 47  # ชั้นอวกาศ: เหมืองดาวเคราะห์น้อย
const LAUNCHPAD := 48     # ชั้นอวกาศ: ฐานปล่อยจรวด (ศูนย์ส่งออกอวกาศ)
const BEACHRESORT := 49   # โซนเฉพาะ: ริมน้ำ
const SKIRESORT := 50     # โซนเฉพาะ: ใกล้ภูเขา
const HYDRO := 51         # โซนเฉพาะ: บนผืนน้ำ (เขื่อนไฟฟ้า)
const CRYSTALCAVE := 52   # โซนเฉพาะ: ใกล้เส้นแร่ใต้ดิน
const AQUARIUM := 53      # โซนเฉพาะ: ใกล้ฝูงปลาใต้ทะเล
const OBSERVATORY := 54   # โซนเฉพาะ: ใกล้ก้อนดาวเคราะห์น้อย
const SHUTTLEPORT := 55   # ท่ายานอวกาศรับส่ง (ระบบขนส่งข้ามชั้น: พื้นดิน/ฟ้า/อวกาศ)
const HELIPAD := 60       # ลานจอดเฮลิคอปเตอร์ (ชั้นฟ้า: ท่องเที่ยว VIP)
const AIRFIELD := 61      # ลานเครื่องบิน (ชั้นฟ้า: ส่งออกเล็ก + นับเป็นสนามบินให้โรงแรม x1.5)
const LANE := 56          # ถนนลูกรัง (ถูก ช้า จุน้อย)
const CURVE := 57         # ทางโค้ง (ถนนมีมุมโค้งมน)
const HIGHWAY := 58       # ทางหลวง (จุมาก เร็ว)
const EXPRESSWAY := 59    # ทางด่วนยกระดับ (จุมากสุด เร็วสุด แต่ไม่มีทางเข้าออกตรงจากอาคาร)

# คุณสมบัติของถนนแต่ละชนิด: cap = รถต่อช่องก่อนติด, w = ต้นทุนการเดิน (น้อย = เร็ว), speed = ตัวคูณความเร็วรถ,
# access = อาคารข้างทางใช้เป็นทางเข้าได้, walk = คนเดินเท้าเดินได้, h = ความสูงของผิวทาง
const ROAD_CLASSES := {
	ROAD: {"cap": 8, "w": 10, "speed": 1.0, "access": true, "walk": true, "h": 0.0},
	LANE: {"cap": 4, "w": 20, "speed": 0.6, "access": true, "walk": true, "h": 0.0},
	CURVE: {"cap": 8, "w": 11, "speed": 1.05, "access": true, "walk": true, "h": 0.0},
	HIGHWAY: {"cap": 24, "w": 6, "speed": 1.7, "access": true, "walk": false, "h": 0.0},
	EXPRESSWAY: {"cap": 40, "w": 4, "speed": 2.4, "access": false, "walk": false, "h": 0.34},
}


static func is_road(t: int) -> bool:
	return ROAD_CLASSES.has(t)


static func road_cap(t: int) -> int:
	return int(ROAD_CLASSES[t]["cap"]) if ROAD_CLASSES.has(t) else ROAD_CAP


static func road_speed(t: int) -> float:
	return float(ROAD_CLASSES[t]["speed"]) if ROAD_CLASSES.has(t) else 1.0


static func road_walkable(t: int) -> bool:
	return ROAD_CLASSES.has(t) and bool(ROAD_CLASSES[t]["walk"])


static func road_h(t: int) -> float:
	return float(ROAD_CLASSES[t]["h"]) if ROAD_CLASSES.has(t) else 0.0
const PORT := 43          # ท่าเรือ (สร้างบนน้ำติดชายฝั่ง ศูนย์ส่งออกทางเรือ)
const SCHOOL_R := 7
const UNIV_R := 11
const SCHOOL_CAP := 45    # จำนวนประชากรที่โรงเรียน 1 แห่งรองรับ
const UNIV_CAP := 70
const WARNCENTER := 40    # ศูนย์เตือนภัย
const FIRE_R := 8          # รัศมีครอบคลุมของสถานีดับเพลิง
const WARN_R := 12         # รัศมีที่ศูนย์เตือนภัยลดความเสียหาย 50%
const WARN_SHIELD := 0.5
# ประกันภัย: เบี้ย = rate x มูลค่าอาคารทั้งหมดต่อรอบ จ่ายค่าซ่อม cover ของอาคารที่พัง
# พรีเมียมจ่ายชดเชยน้ำท่วมหลังละ flood บาท มีระยะรอ INSURANCE_WAIT รอบหลังซื้อ/อัปเกรด (กันซื้อตอนเตือนภัย)
const INSURANCE := [
	{"name": "ไม่มี", "rate": 0.0, "cover": 0.0, "flood": 0.0},
	{"name": "พื้นฐาน", "rate": 0.0005, "cover": 0.5, "flood": 0.0},
	{"name": "พรีเมียม", "rate": 0.0011, "cover": 0.9, "flood": 8.0},
]
const INSURANCE_WAIT := 20
# ส่วนลดเบี้ย: สัดส่วนมูลค่าอาคารที่อยู่ในรัศมีสถานีดับเพลิง/ศูนย์เตือนภัย x ค่านี้ (รวมสูงสุด 50%)
const DISC_FIRE := 0.30
const DISC_WARN := 0.20
const SANDBOX_MONEY := 99999999.0
# เหตุการณ์แปลกประหลาด
const WEIRD_FX_NAMES := {"solar": "พายุสุริยะ", "comet": "ดาวหาง", "circle": "วงพืชปริศนา", "tech": "เทคโนโลยีต่างดาว", "abduct": "ประชากรถูกลักพา", "aurora": "แสงเหนือ", "whale": "วาฬเป็นมิตร"}
const SOLAR_STORM_FACTOR := 0.35   # กำลังผลิตไฟชั้นพื้นดิน/ฟ้าระหว่างพายุสุริยะ (ใต้ดิน/ใต้น้ำปลอดภัย)
# ระบบเควสต์: m = ตัวชี้วัด (ดู City.quest_value) t = เป้าหมาย r = รางวัลเงิน
const BASE_QUESTS := [
	{"id": "road10", "tier": 1, "name": "ปูทางเมือง", "desc": "สร้างถนนอย่างน้อย 10 ช่อง", "m": "road", "t": 10, "r": 300},
	{"id": "house3", "tier": 1, "name": "บ้านหลังแรก", "desc": "สร้างที่อยู่อาศัย 3 หลัง", "m": "house", "t": 3, "r": 400},
	{"id": "power1", "tier": 1, "name": "ไฟฟ้าสว่างไสว", "desc": "สร้างแหล่งผลิตไฟฟ้า 1 แห่ง", "m": "power", "t": 1, "r": 300},
	{"id": "water1", "tier": 1, "name": "น้ำสะอาด", "desc": "สร้างแหล่งน้ำ 1 แห่ง", "m": "water", "t": 1, "r": 300},
	{"id": "pop20", "tier": 1, "name": "เมืองเล็กๆ", "desc": "มีประชากร 20 คน", "m": "pop", "t": 20, "r": 600},
	{"id": "shop3", "tier": 2, "name": "ย่านการค้า", "desc": "สร้างร้านค้า 3 แห่ง", "m": "shop", "t": 3, "r": 500},
	{"id": "ins1", "tier": 2, "name": "ซื้อความมั่นใจ", "desc": "ทำประกันภัยอย่างน้อยแผนพื้นฐาน", "m": "ins", "t": 1, "r": 600},
	{"id": "school1", "tier": 2, "name": "โรงเรียนแห่งแรก", "desc": "สร้างโรงเรียน 1 แห่ง", "m": "school", "t": 1, "r": 800},
	{"id": "pop60", "tier": 2, "name": "ชุมชนเติบโต", "desc": "มีประชากร 60 คน", "m": "pop", "t": 60, "r": 1000},
	{"id": "skill25", "tier": 2, "name": "คนมีความรู้", "desc": "ทักษะประชากรถึง 25 (ประชากร ≥ 40)", "m": "skill", "t": 25, "p": 40, "r": 1500},
	{"id": "clean30", "tier": 2, "name": "พลังงานสะอาด", "desc": "สัดส่วนไฟสะอาดถึง 30% (ประชากร ≥ 10)", "m": "clean", "t": 30, "p": 10, "r": 1500},
	{"id": "eco60", "tier": 2, "name": "เมืองสีเขียว", "desc": "ดัชนีสิ่งแวดล้อมถึง 60 (ประชากร ≥ 30)", "m": "eco", "t": 60, "p": 30, "r": 1500},
	{"id": "pop150", "tier": 3, "name": "เมืองขนาดกลาง", "desc": "มีประชากร 150 คน", "m": "pop", "t": 150, "r": 3000},
	{"id": "univ1", "tier": 3, "name": "สถาบันอุดมศึกษา", "desc": "สร้างมหาวิทยาลัย 1 แห่ง", "m": "univ", "t": 1, "r": 2500},
	{"id": "export40", "tier": 3, "name": "ผู้ส่งออก", "desc": "รายได้ส่งออกถึง $40 ต่อรอบ", "m": "export", "t": 40, "r": 2500},
	{"id": "transit20", "tier": 3, "name": "คนเมืองเดินทางด้วยราง", "desc": "ผู้โดยสารรถไฟรวม 20 คน", "m": "transit", "t": 20, "r": 2500},
	{"id": "dis3", "tier": 3, "name": "ผ่านวิกฤต", "desc": "ผ่านภัยพิบัติ 3 ครั้ง", "m": "disasters", "t": 3, "r": 3000},
	{"id": "skill50", "tier": 3, "name": "แรงงานมีฝีมือ", "desc": "ทักษะประชากรถึง 50 (ประชากร ≥ 100)", "m": "skill", "t": 50, "p": 100, "r": 3500},
	{"id": "sky5", "tier": 4, "name": "เมืองบนฟ้า", "desc": "สร้างอาคารบนชั้นฟ้า 5 หลัง", "m": "layer2", "t": 5, "r": 4000},
	{"id": "under5", "tier": 4, "name": "เมืองใต้ดิน", "desc": "สร้างอาคารใต้ดิน 5 หลัง", "m": "layer0", "t": 5, "r": 4000},
	{"id": "sea5", "tier": 4, "name": "เมืองใต้น้ำ", "desc": "สร้างอาคารใต้น้ำ 5 หลัง", "m": "layer3", "t": 5, "r": 4000},
	{"id": "skill75", "tier": 4, "name": "สังคมแห่งปัญญา", "desc": "ทักษะประชากรถึง 75 (ประชากร ≥ 200)", "m": "skill", "t": 75, "p": 200, "r": 6000},
	{"id": "pop400", "tier": 4, "name": "มหานคร", "desc": "มีประชากร 400 คน", "m": "pop", "t": 400, "r": 8000},
	{"id": "eco85", "tier": 4, "name": "มหานครสีเขียว", "desc": "ดัชนีสิ่งแวดล้อมถึง 85 (ประชากร ≥ 200)", "m": "eco", "t": 85, "p": 200, "r": 8000},
]
const TIER_NAMES := ["", "บทที่ 1 เริ่มต้น", "บทที่ 2 เติบโต", "บทที่ 3 เชี่ยวชาญ", "บทที่ 4 มหานคร"]

const REPAIR_RATIO := 0.4    # ค่าซ่อม = 40% ของราคาสร้าง
const FIRE_TICKS := 5      # ไฟไหม้ลุกไหม้กี่รอบก่อนอาคารพัง
const FLOOD_TICKS := 8     # น้ำท่วมกี่รอบกว่าจะลด
const DISASTER_MIN_POP := 20
const DEEP_R := 3
const DEEP_MIN := 3
const OIL_OUTPUT := 10.0
const GAS_OUTPUT := 8.0
const OIL_RESERVE := 3000.0    # ปริมาณน้ำมันในบ่อ (ขุดแล้วหมด)
const GAS_RESERVE := 3500.0
const OIL_ECO_PENALTY := 4.0   # แท่นน้ำมันทำให้ดัชนีสิ่งแวดล้อมลด
const GAS_ECO_PENALTY := 1.5
const SEAFARM_OUTPUT := 14.0
const FACTORY_VALUE := 11.0   # ราคาส่งออกโลหะ (แร่ที่ผ่านโรงถลุงแล้ว)

# สินค้า: โรงงานผลิตเป็นหน่วยสินค้า ไหลตามถนนที่ต่อถึงกัน -> ร้านค้าขายปลีก / ศูนย์ส่งออก / ส่วนเกินขายส่งราคาถูก
const COMMODITY := {OILRIG: "oil", GASRIG: "gas", DEEPFISH: "fish", SEAFARM: "fish", LUMBER: "timber", FISHERY: "fish", MINE: "ore", FARM: "meat", ASTEROIDMINE: "rare"}
const GOODS_NAMES := {"timber": "ไม้", "fish": "ปลา", "ore": "แร่", "meat": "เนื้อ", "metal": "โลหะ", "oil": "น้ำมัน", "gas": "ก๊าซ", "rare": "แร่หายาก"}
const RETAIL_PRICE := {"meat": 2.8, "fish": 2.2, "timber": 1.4}          # ร้านค้าขายให้ชาวเมือง (ไม่ขายแร่)
const EXPORT_PRICE := {"oil": 5.0, "gas": 4.5, "rare": 14.0, "metal": 11.0, "ore": 6.0, "meat": 3.4, "fish": 2.6, "timber": 2.0}
const DUMP_RATE := 0.25            # สินค้าส่วนเกินขายส่งในราคา 25%
const SHOP_RETAIL_CAP := 14.0      # ร้านค้า 1 ร้านขายปลีกได้กี่หน่วยต่อรอบ
const EXPORT_CAP := 40.0           # ศูนย์ส่งออก 1 แห่งส่งออกได้กี่หน่วยต่อรอบ
const DEMAND_PER_POP := 0.6        # ความต้องการซื้อของชาวเมืองต่อคน
const FARM_R := 2
const FARM_MIN_GRASS := 6          # ฟาร์มต้องมีทุ่งหญ้ารอบตัว
const HERD_START := 4.0
const HERD_BASE_CAP := 4.0
const HERD_PER_GRASS := 1.5
const HERD_MAX := 30.0

# ระบบขนส่งสาธารณะ: [0] = รถไฟฟ้าธรรมดา, [1] = รถไฟฟ้าแม่เหล็ก (เร็ว ไกล จุมาก) ลิฟต์ต่อได้ทั้งสองระบบ
const TRANSIT := [
	{"track": TRACK, "station": STATION, "r2": 9, "cap": 30, "fare": 3.0},
	{"track": MTRACK, "station": MSTATION, "r2": 25, "cap": 80, "fare": 6.0},
	{"track": -1, "station": SHUTTLEPORT, "r2": 16, "cap": 100, "fare": 9.0, "air": true},   # ยานบินระหว่างท่า ไม่ต้องมีราง ต่อทุกชั้น
]

# สิ่งแวดล้อม
const SEWAGE_RATIO := 0.8                # น้ำเสีย = 80% ของน้ำที่ใช้
const SOLAR_LAYER := [0.0, 1.0, 1.25, 0.0, 1.0]    # ประสิทธิภาพโซลาร์ต่อชั้น (ใต้ดินไม่มีแดด, ชั้นฟ้าแดดจัด)
const PARK_R := 4                        # สวนช่วยผู้อยู่อาศัยรัศมี 4 ช่อง
const PARK_BONUS := 1.15                 # ภาษีเพิ่ม 15%
const PLANT_COST := 15
const POLLUTION_FINE := 0.5              # ค่าปรับต่อหน่วยน้ำเสียที่ไม่ได้บำบัด


# ชั้นของเมือง: 0 = ใต้ดิน, 1 = พื้นดิน, 2 = ลอยฟ้า
const LAYERS := 5
const LAYER_NAMES := ["ใต้ดิน", "พื้นดิน", "ชั้นฟ้า", "ใต้น้ำ", "อวกาศ"]
const LAYER_Y := [-8.0, 0.0, 8.0, -8.0, 26.0]   # ใต้น้ำอยู่ระดับเดียวกับใต้ดิน (ใต้ดินอยู่ใต้แผ่นดิน ใต้น้ำอยู่ใต้ผืนน้ำ)
const UW_OFFSET := 0.0                     # ชั้นใต้น้ำอยู่ตำแหน่งเดียวกับชั้นใต้ดิน (ใต้ผืนน้ำ) ไม่ต้องเลื่อนตำแหน่ง
const LAYER_COST := [1.3, 1.0, 1.5, 1.4, 2.0]     # ตัวคูณราคาก่อสร้างของแต่ละชั้น
const SKY_POP_BONUS := 1.25             # คนบนฟ้าจ่ายภาษีมากกว่า
const SPACE_POP_BONUS := 1.4            # คนบนสถานีอวกาศจ่ายภาษีมากสุด
const STATION_R2 := 9                   # บ้าน/ร้านต้องอยู่ห่างสถานีไม่เกิน 3 ช่อง
const STATION_CAP := 30                 # ผู้โดยสาร (หลังคาเรือน) ต่อสถานี
const FARE := 3.0                       # รายได้ค่าโดยสารต่อหลังคาเรือนต่อรอบ

# ระยะเชื่อมต่อ (ระยะห่างยกกำลังสองในหน่วยช่อง)
const POLE_LINK_R2 := 9   # เสาไฟต่อถึงกันได้ไกลสุด 3 ช่อง
const PIPE_LINK_R2 := 2   # ท่อน้ำต้องอยู่ติดกัน (รวมแนวทแยง)
const ATTACH_R2 := 2      # อาคารต้องอยู่ติดเสา/ท่อ/โรงงานผลิต


# ---------------------------------------------------------------- สร้างรายการเควสต์ (200+ ข้อ) จากแม่แบบ
const QUEST_CATS := ["เมือง", "การศึกษา", "สิ่งแวดล้อม", "สิ่งก่อสร้าง", "เศรษฐกิจ", "ภัยพิบัติ/แปลก", "หลายชั้น"]
const QUEST_VER := 8     # เพิ่มเมื่อเพิ่มรายการเควสต์ เซฟรุ่นเก่าจะไม่ได้รับรางวัลย้อนหลัง

static var QUESTS: Array = _make_quests()


static func _cat_of(m: String) -> int:
	if m == "pop" or m == "income" or m == "money":
		return 0
	if m == "skill" or m == "school" or m == "univ":
		return 1
	if m == "eco" or m == "clean":
		return 2
	if m == "sat":
		return 0
	if m == "repaid":
		return 4
	if m == "export" or m == "retail" or m == "tourism" or m == "produced" or m == "transit" or m == "shuttle" or m == "smelted" or m == "asset" or m == "trade_n" or m == "sites":
		return 4
	if m == "disasters" or m == "ins" or m == "claims" or m == "weird":
		return 5
	if m.begins_with("layer"):
		return 6
	return 3


# เควสต์ที่ใช้ได้ในโหมดนั้น (Sandbox เงินไม่จำกัด/ไม่ใช้ประกัน จึงตัดเควสต์เงินและประกันออก)
static func quest_ok(q: Dictionary, sandbox: bool) -> bool:
	if sandbox and (q["m"] == "money" or q["m"] == "claims" or q["m"] == "ins" or q["m"] == "repaid"):
		return false
	return true


static func _r50(x: float) -> int:
	return int(round(x / 50.0)) * 50


static func _make_quests() -> Array:
	var q: Array = []
	for b in BASE_QUESTS:
		var d: Dictionary = b.duplicate()
		d["cat"] = _cat_of(d["m"])
		q.append(d)
	# บันไดจำนวนอาคารแต่ละชนิด [ชนิด, [เป้าหมาย], หมวด]
	var lad := [
		[ROAD, [25, 50, 100, 200], 3], [HOUSE, [5, 15, 30, 60], 3], [SHOP, [5, 10, 20], 3],
		[POWER, [2, 4], 3], [WATER, [2, 4], 3], [LANDFILL, [1, 2, 4], 3], [POLE, [10, 30, 60], 3],
		[PIPE, [10, 30, 60], 3], [LIFT, [1, 3], 6], [STATION, [2, 4], 4], [TRACK, [10, 30], 4],
		[LUMBER, [1, 3, 6], 4], [FISHERY, [1, 3, 6], 4], [MINE, [1, 3, 6], 4], [FARM, [1, 3, 6], 4],
		[SOLAR, [1, 3, 6, 12], 2], [WASTEWATER, [1, 3], 2], [PARK, [1, 3, 6, 10], 2],
		[MSTATION, [2, 4], 4], [MTRACK, [10], 4], [EXPORT, [1, 2, 4], 4], [PORT, [1, 2, 4], 4], [WIND, [1, 3, 6], 2],
		[GEOTHERMAL, [1, 3], 2], [CLOUDWATER, [1, 3], 3], [RECYCLE, [1, 2], 2], [CONDO, [3, 10, 25], 6],
		[BUNKER, [3, 10], 6], [MALL, [1, 3], 6], [HOTEL, [1, 3], 6], [AIRPORT, [1, 2], 6],
		[FACTORY, [1, 3], 4], [SEADOME, [3, 10], 6], [TIDAL, [1, 3], 2], [SEAFARM, [1, 3], 4],
		[DESAL, [1, 3], 3], [OILRIG, [1, 3], 4], [GASRIG, [1, 3], 4], [DEEPFISH, [1, 3], 4],
		[SHUTTLEPORT, [2, 4, 8], 4], [BEACHRESORT, [1, 3], 4], [SKIRESORT, [1, 3], 4], [HYDRO, [1, 3, 6], 2], [CRYSTALCAVE, [1, 3], 4], [AQUARIUM, [1, 3], 4], [OBSERVATORY, [1, 2], 4],
		[SPACEHAB, [3, 10, 25], 6], [SOLARARRAY, [3, 8], 2], [ICEPLANT, [1, 3], 3], [ASTEROIDMINE, [1, 3], 4], [LAUNCHPAD, [1, 2], 4],
		[FIRESTATION, [1, 3, 5], 5], [WARNCENTER, [1, 2], 5], [SCHOOL, [2, 4, 8], 1], [UNIVERSITY, [2, 4], 1],
	]
	# บันไดขั้นสูง: เป้าหมายใหญ่ขึ้นสำหรับเมืองที่โตแล้ว และโซนใหม่ (รีสอร์ท พิพิธภัณฑ์ หอดูดาว ท่ายาน ฯลฯ)
	lad.append_array([
		[ROAD, [300, 500, 800, 1200], 3], [HOUSE, [100, 150, 250], 3], [SHOP, [30, 50], 3],
		[POWER, [6, 10], 3], [WATER, [6, 10], 3], [LANDFILL, [6, 10], 3], [POLE, [100, 150], 3], [PIPE, [100, 150], 3],
		[LIFT, [6, 10], 6], [STATION, [6, 8], 4], [TRACK, [60], 4], [MSTATION, [6], 4], [MTRACK, [30], 4],
		[LUMBER, [10, 15], 4], [FISHERY, [10], 4], [MINE, [10], 4], [FARM, [10], 4],
		[SOLAR, [20, 30], 2], [WASTEWATER, [5, 8], 2], [PARK, [15, 25], 2], [WIND, [10, 15], 2],
		[HYDRO, [10], 2], [TIDAL, [5], 2], [GEOTHERMAL, [5], 2], [CLOUDWATER, [6], 3], [DESAL, [5], 3], [RECYCLE, [4, 6], 2],
		[SCHOOL, [12, 16], 1], [UNIVERSITY, [6], 1], [FIRESTATION, [8, 12], 5], [WARNCENTER, [3, 4], 5],
		[SPACEHAB, [50, 80], 6], [SOLARARRAY, [15], 2], [ICEPLANT, [5], 3], [ASTEROIDMINE, [5], 4], [LAUNCHPAD, [3, 4], 4],
		[CONDO, [40, 60], 6], [BUNKER, [25], 6], [SEADOME, [25], 6], [HOTEL, [5, 8], 6], [MALL, [5, 8], 6], [AIRPORT, [3], 6],
		[EXPORT, [6, 8], 4], [PORT, [6], 4], [FACTORY, [5], 4],
		[BEACHRESORT, [5, 8], 4], [SKIRESORT, [5, 8], 4], [CRYSTALCAVE, [5], 4], [AQUARIUM, [5], 4], [OBSERVATORY, [3, 4], 4],
		[SHUTTLEPORT, [12], 4], [OILRIG, [5, 8], 4], [GASRIG, [5, 8], 4], [DEEPFISH, [5], 4], [SEAFARM, [5], 4],
	])
	for e in lad:
		var t: int = e[0]
		var nm: String = INFO[t]["name"]
		var cost: float = INFO[t]["cost"]
		for n in e[1]:
			q.append({"id": "g_t%d_%d" % [t, n], "name": "%s x%d" % [nm, n], "desc": "มี%s อย่างน้อย %d แห่ง" % [nm, n],
				"m": "t%d" % t, "t": n, "r": clampi(_r50(cost * n * 0.25 + 100.0), 100, 6000), "cat": e[2]})
	# บันไดตัวชี้วัด [ตัวชี้วัด, [เป้าหมาย], ชื่อ, คำอธิบาย, รางวัลเริ่มต้น, ตัวคูณประชากรขั้นต่ำ]
	var met := [
		["pop", [30, 100, 250, 500, 800, 1200, 1600, 2000], "ประชากร %d", "มีประชากรถึง %d คน", 400.0, 0.0],
		["income", [50, 100, 200, 400, 800, 1500, 3000, 6000], "กำไร $%d/รอบ", "รายได้สุทธิถึง $%d ต่อรอบ", 500.0, 0.0],
		["money", [10000, 25000, 50000, 100000, 250000], "เงินสะสม $%d", "มีเงินสะสมถึง $%d", 500.0, 0.0],
		["skill", [10, 20, 35, 40, 60, 70, 85, 90, 95], "ทักษะ %d", "ทักษะประชากรถึง %d", 600.0, 3.0],
		["eco", [55, 65, 70, 75, 80, 90, 95], "สิ่งแวดล้อม %d", "ดัชนีสิ่งแวดล้อมถึง %d", 700.0, 5.0],
		["clean", [10, 20, 40, 50, 60, 75, 90, 100], "ไฟสะอาด %d%%", "สัดส่วนไฟสะอาดถึง %d%%", 600.0, 2.0],
		["export", [20, 60, 100, 150, 250, 400, 600], "ส่งออก $%d", "รายได้ส่งออกถึง $%d ต่อรอบ", 600.0, 0.0],
		["retail", [20, 50, 100, 200, 400], "ค้าปลีก $%d", "รายได้ค้าปลีกถึง $%d ต่อรอบ", 500.0, 0.0],
		["tourism", [20, 60, 150, 300], "ท่องเที่ยว $%d", "รายได้ท่องเที่ยวถึง $%d ต่อรอบ", 800.0, 0.0],
		["transit", [10, 40, 80, 150, 300], "ผู้โดยสารราง %d", "ผู้โดยสารรถไฟรวมถึง %d คน", 700.0, 0.0],
		["produced", [20, 50, 100, 200, 400, 800], "ผลผลิต %d", "ผลผลิตรวมถึง %d หน่วยต่อรอบ", 600.0, 0.0],
		["disasters", [1, 2, 5, 8, 12, 20], "รอดภัยพิบัติ %d", "ผ่านภัยพิบัติ %d ครั้ง", 700.0, 0.0],
		["weird", [1, 3, 6, 10, 20], "เรื่องแปลก %d", "เจอเหตุการณ์แปลกประหลาด %d ครั้ง (ยูเอฟโอ อุกกาบาต ฯลฯ)", 600.0, 0.0],
		["claims", [100, 500, 1500, 5000], "เคลมประกัน $%d", "ได้รับเงินเคลมประกันสะสม $%d", 400.0, 0.0],
		["layer0", [1, 3, 10, 15, 25, 40], "ใต้ดิน %d", "มีอาคารใต้ดิน %d หลัง", 600.0, 0.0],
		["layer2", [1, 3, 10, 15, 25, 40], "ฟ้า %d", "มีอาคารบนชั้นฟ้า %d หลัง", 700.0, 0.0],
		["layer3", [1, 3, 10, 15, 25, 40], "ใต้น้ำ %d", "มีอาคารใต้น้ำ %d หลัง", 700.0, 0.0],
		["layer4", [1, 3, 10, 15, 25, 40], "อวกาศ %d", "มีอาคารในอวกาศ %d หลัง", 900.0, 0.0],
		["shuttle", [10, 40, 100, 200], "ผู้โดยสารยาน %d", "ผู้โดยสารยานอวกาศรับส่ง %d คน", 800.0, 0.0],
		["smelted", [10, 30, 80, 150], "ถลุงแร่ %d", "ถลุงแร่ได้ %d หน่วยต่อรอบ", 700.0, 0.0],
		["asset", [5000, 20000, 50000, 100000, 250000, 500000], "ทรัพย์สิน $%d", "มูลค่าอาคารทั้งเมืองถึง $%d", 500.0, 0.0],
		["trade_n", [3, 6, 12, 20, 30], "โรงงานค้าขาย %d", "มีอาคารผลิต/ส่งออกที่ทำงานอยู่ %d แห่ง", 600.0, 0.0],
		["variety", [10, 20, 30, 40, 50], "อาคาร %d แบบ", "สร้างอาคารต่างชนิดกัน %d แบบ", 600.0, 0.0],
		["sites", [2, 5, 10, 20], "แหล่งท่องเที่ยว %d", "มีแหล่งท่องเที่ยวที่เปิดอยู่ %d แห่ง (โรงแรม รีสอร์ท พิพิธภัณฑ์ ฯลฯ)", 700.0, 0.0],
		["sat", [50, 60, 70, 80, 90], "ความพึงพอใจ %d", "ความพึงพอใจของประชากรถึง %d", 600.0, 0.0],
		["repaid", [5000, 20000, 50000], "ใช้หนี้ $%d", "ชำระคืนเงินกู้สะสม $%d", 500.0, 0.0],
		["pop", [2500, 3500, 5000], "ประชากร %d", "มีประชากรถึง %d คน", 400.0, 0.0],
		["income", [10000, 20000], "กำไร $%d/รอบ", "รายได้สุทธิถึง $%d ต่อรอบ", 500.0, 0.0],
		["export", [800, 1200], "ส่งออก $%d", "รายได้ส่งออกถึง $%d ต่อรอบ", 600.0, 0.0],
		["retail", [600, 800], "ค้าปลีก $%d", "รายได้ค้าปลีกถึง $%d ต่อรอบ", 500.0, 0.0],
		["tourism", [500, 800], "ท่องเที่ยว $%d", "รายได้ท่องเที่ยวถึง $%d ต่อรอบ", 800.0, 0.0],
		["produced", [1200, 2000], "ผลผลิต %d", "ผลผลิตรวมถึง %d หน่วยต่อรอบ", 600.0, 0.0],
		["money", [500000, 1000000], "เงินสะสม $%d", "มีเงินสะสมถึง $%d", 500.0, 0.0],
		["disasters", [30, 50], "รอดภัยพิบัติ %d", "ผ่านภัยพิบัติ %d ครั้ง", 700.0, 0.0],
		["weird", [30, 50], "เรื่องแปลก %d", "เจอเหตุการณ์แปลกประหลาด %d ครั้ง", 600.0, 0.0],
		["layer0", [60, 80, 120], "ใต้ดิน %d", "มีอาคารใต้ดิน %d หลัง", 600.0, 0.0],
		["layer2", [60, 80, 120], "ฟ้า %d", "มีอาคารบนชั้นฟ้า %d หลัง", 700.0, 0.0],
		["layer3", [60, 80, 120], "ใต้น้ำ %d", "มีอาคารใต้น้ำ %d หลัง", 700.0, 0.0],
		["layer4", [60, 80, 120], "อวกาศ %d", "มีอาคารในอวกาศ %d หลัง", 900.0, 0.0],
	]
	var seen := {}
	for e in met:
		var m: String = e[0]
		var thr: Array = e[1]
		var base_i: int = seen.get(m, 0)
		seen[m] = base_i + thr.size()
		for i in thr.size():
			var v: int = thr[i]
			var p := 0
			if m == "skill":
				p = clampi(int(v * 3.0), 20, 400)
			elif m == "eco":
				p = 30 + (v - 55) * 5
			elif m == "clean":
				p = 10 + v * 2
			elif m == "sat":
				p = 30 + (v - 50) * 4
			var desc: String = e[3] % v
			if p > 0:
				desc += " (ประชากร ≥ %d)" % p
			q.append({"id": "g_%s_%d" % [m, v], "name": e[2] % v, "desc": desc, "m": m, "t": v, "p": p,
				"r": _r50(float(e[4]) * pow(1.45, base_i + i)), "cat": _cat_of(m)})
	return q
