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
const T_DOME := 10    # ชั้นดวงจันทร์: เขตใต้โดมครอบ (อากาศหายใจได้ สร้างที่อยู่อาศัย/ร้านค้า/บริการได้)
const DOME_C := 48    # โดมทรงกลมอยู่กลางแมพ: จุดศูนย์กลาง (DOME_C, DOME_C) รัศมี DOME_R ช่อง ส่วนนอกวงเป็นพื้นผิวเปิดโล่ง/อวกาศ
const DOME_R := 28
const T_MAX := 10
const T_SAND := 9     # ชั้นพื้นดิน: ชายหาด (ทรายริมน้ำ) สร้างได้เหมือนที่ว่าง และเป็นที่ตั้งของสิ่งปลูกสร้างริมหาด
const TERRAIN_NAMES := ["ที่ว่าง", "ป่าไม้", "แม่น้ำ/ทะเล", "ภูเขา", "แหล่งแร่", "แหล่งน้ำมัน", "แหล่งก๊าซธรรมชาติ", "ฝูงปลาทะเล", "ใต้แผ่นดิน", "ชายหาด", "เขตโดม"]
const BRIDGE_TYPES := [ROAD, LANE, CURVE, HIGHWAY, EXPRESSWAY, PIPE, SEWER, TRACK, POLE, MTRACK]   # สร้างบนน้ำได้เป็นสะพาน (ราคา x3)
const WATER_BUILD := [PORT, LIFT, SOLAR, WIND, FISHERY, HYDRO]   # สิ่งก่อสร้างที่ลอยบนน้ำได้
const BRIDGE_MULT := 3.0
const MOUNTAIN_CLEAR_COST := 100
const LUMBER_R := 3        # รัศมีหาป่า (ช่อง)
const LUMBER_MIN := 3      # ต้องมีต้นไม้ในรัศมีอย่างน้อย
const FISH_R := 2
const FISH_MIN := 3        # ต้องมีน้ำในรัศมีอย่างน้อย
const UNDERGROUND_ORE_BONUS := 1.5
const PAN := 9000       # (เครื่องมือ: เลขสูงกว่าแคตตาล็อก 100+ จะได้ไม่ชนกับ id สิ่งปลูกสร้าง)
const BULLDOZE := 9001
const PLANT := 9002     # เครื่องมือปลูกต้นไม้
const UPGRADE := 9003   # เครื่องมืออัปเกรดสิ่งปลูกสร้าง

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
const Catalog = preload("res://scripts/catalog.gd")
const ZONE_RULES_BASE := {
	BEACHRESORT: [2, 2, 5, "รีสอร์ทชายหาดต้องอยู่ติดน้ำ (ในรัศมี 2 ช่องมีน้ำ 5+ ช่อง)"],
	SKIRESORT: [3, 3, 4, "รีสอร์ทสกีต้องอยู่ใกล้ภูเขา (ในรัศมี 3 ช่องมีภูเขา 4+ ช่อง)"],
	CRYSTALCAVE: [4, 3, 3, "ถ้ำคริสตัลต้องอยู่ใกล้เส้นแร่ใต้ดิน (ในรัศมี 3 ช่องมีแร่ 3+ ช่อง)"],
	AQUARIUM: [7, 4, 3, "พิพิธภัณฑ์สัตว์น้ำต้องอยู่ใกล้ฝูงปลา (ในรัศมี 4 ช่องมีฝูงปลา 3+ ช่อง)"],
	OBSERVATORY: [4, 3, 2, "หอดูดาวต้องอยู่ใกล้ก้อนดาวเคราะห์น้อย (ในรัศมี 3 ช่องมีก้อนแร่ 2+ ช่อง)"],
}

const INFO_BASE := {
	ROAD: {"name": "ถนน", "cost": 20, "upkeep": 0.2},
	LANE: {"name": "ถนนลูกรัง", "cost": 8, "upkeep": 0.1},
	CURVE: {"name": "ทางโค้ง", "cost": 30, "upkeep": 0.25},
	HIGHWAY: {"name": "ทางหลวง", "cost": 65, "upkeep": 0.6},
	EXPRESSWAY: {"name": "ทางด่วน", "cost": 140, "upkeep": 1.2},
	HOUSE: {"name": "บ้าน", "cost": 150, "power": 8.0, "water": 6.0, "waste": 5.0, "pop": 4},
	SHOP: {"name": "ร้านค้า", "cost": 300, "power": 16.0, "water": 10.0, "waste": 9.0},
	POWER: {"name": "โรงไฟฟ้า", "cost": 1200, "supply": 120.0, "upkeep": 8.0},
	WATER: {"name": "ปั๊มน้ำ", "cost": 800, "supply": 100.0, "upkeep": 5.0},
	LANDFILL: {"name": "ที่ฝังกลบ", "cost": 600, "supply": 100.0, "radius": 9, "upkeep": 4.0},
	POLE: {"name": "ตู้ไฟ/สื่อสาร", "cost": 120, "upkeep": 0.6},
	PIPE: {"name": "ท่อน้ำ", "cost": 20, "upkeep": 0.2},
	SEWER: {"name": "ท่อน้ำเสีย", "cost": 20, "upkeep": 0.2},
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
	CONDO: {"name": "คอนโดจรวด", "cost": 450, "power": 18.0, "water": 12.0, "waste": 10.0, "pop": 8},
	MALL: {"name": "สกายมอลล์", "cost": 900, "power": 32.0, "water": 16.0, "waste": 16.0, "upkeep": 8.0, "shop_w": 2.2},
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
	FIBER: {"name": "โมดูลสื่อสาร", "cost": 60, "upkeep": 0.3},
	WIRE: {"name": "สายไฟใต้ดิน", "cost": 10, "upkeep": 0.0},
	COMMWIRE: {"name": "สายสื่อสารใต้ดิน", "cost": 10, "upkeep": 0.0},
	CELLTOWER: {"name": "เสาสัญญาณ", "cost": 450, "upkeep": 4.0, "comm": {"r": 7}},
	BASESTATION: {"name": "สถานีรับส่งสัญญาณ", "cost": 1400, "upkeep": 12.0, "comm": {"r": 13}},
	TELCO: {"name": "บริษัทโทรศัพท์", "cost": 2200, "upkeep": 30.0, "comm": {"r": 4, "cap": 400.0}},
	SATSTATION: {"name": "สถานีดาวเทียม", "cost": 6000, "upkeep": 60.0, "skill": 20, "comm": {"r": 22, "cap": 500.0, "sat": true}},
	UNIVERSITY: {"name": "มหาวิทยาลัย", "cost": 2400, "upkeep": 80.0, "skill": 10},
	WARNCENTER: {"name": "ศูนย์เตือนภัย", "cost": 1200, "upkeep": 10.0, "skill": 20},
	RADAR: {"name": "สถานีเรดาห์", "cost": 1800, "power": 16.0, "water": 4.0, "upkeep": 22.0, "skill": 25},
	SAM: {"name": "แบตเตอรี่สกัดกั้น", "cost": 2400, "power": 18.0, "water": 3.0, "upkeep": 28.0, "skill": 25},
	MISSILE_BASE: {"name": "ฐานจรวดตอบโต้", "cost": 4200, "power": 24.0, "water": 6.0, "upkeep": 45.0, "skill": 35},
	EMBASSY: {"name": "สถานทูตการค้า", "cost": 2000, "power": 10.0, "water": 5.0, "waste": 4.0, "upkeep": 20.0, "skill": 15},
	GOV_CENTER: {"name": "ศูนย์ราชการ", "cost": 2200, "power": 14.0, "water": 6.0, "waste": 6.0, "upkeep": 24.0, "skill": 15},
	MINISTRY: {"name": "กระทรวง", "cost": 2800, "power": 18.0, "water": 8.0, "waste": 8.0, "upkeep": 30.0, "skill": 20},
	PM_OFFICE: {"name": "สำนักนายกรัฐมนตรี", "cost": 4500, "power": 24.0, "water": 10.0, "waste": 10.0, "upkeep": 46.0, "skill": 30},
	MILITARY_CAMP: {"name": "ค่ายทหาร", "cost": 3000, "power": 20.0, "water": 8.0, "waste": 8.0, "upkeep": 34.0, "skill": 25},
	PARLIAMENT: {"name": "รัฐสภา", "cost": 3800, "power": 22.0, "water": 9.0, "waste": 8.0, "upkeep": 38.0, "skill": 28},
	COURT: {"name": "ศาลยุติธรรม", "cost": 2600, "power": 15.0, "water": 6.0, "waste": 6.0, "upkeep": 26.0, "skill": 20},
	CAR_GATE: {"name": "ประตูรถโดม", "cost": 350, "power": 4.0, "upkeep": 2.0},
	MAYOR_HOUSE: {"name": "บ้านพักนายก", "cost": 1800, "power": 8.0, "water": 4.0, "waste": 4.0, "upkeep": 12.0, "sat": 3.0},
	WATCHTOWER: {"name": "หอสังเกตการณ์", "cost": 950, "power": 6.0, "upkeep": 8.0},
	CITY_WALL: {"name": "กำแพงเมือง", "cost": 220, "power": 0.0, "upkeep": 1.0},
	COMMAND_HQ: {"name": "กองบัญชาการป้องกัน", "cost": 5200, "power": 30.0, "water": 10.0, "waste": 10.0, "upkeep": 52.0, "skill": 38},
	SPACEHAB: {"name": "โมดูลที่พักจันทร์", "cost": 900, "power": 24.0, "water": 14.0, "waste": 10.0, "pop": 16},
	SOLARARRAY: {"name": "แผงโซลาร์อวกาศ", "cost": 900, "supply": 160.0, "upkeep": 2.0},
	ICEPLANT: {"name": "โรงน้ำแข็งจันทร์", "cost": 1100, "supply": 140.0, "upkeep": 6.0},
	ASTEROIDMINE: {"name": "เหมืองแร่หายาก", "cost": 3000, "power": 30.0, "water": 6.0, "waste": 10.0, "upkeep": 25.0, "skill": 30},
	LAUNCHPAD: {"name": "ฐานปล่อยจรวด", "cost": 3500, "power": 40.0, "water": 12.0, "waste": 16.0, "upkeep": 35.0, "export_cap": 120.0, "skill": 40},
	BEACHRESORT: {"name": "รีสอร์ทชายหาด", "cost": 1600, "power": 18.0, "water": 12.0, "waste": 10.0, "upkeep": 10.0, "tourism": 45.0},
	SKIRESORT: {"name": "รีสอร์ทสกีภูเขา", "cost": 2200, "power": 22.0, "water": 14.0, "waste": 10.0, "upkeep": 14.0, "tourism": 55.0},
	HYDRO: {"name": "เขื่อนไฟฟ้า", "cost": 1800, "supply": 150.0, "upkeep": 8.0},
	CRYSTALCAVE: {"name": "ถ้ำคริสตัล", "cost": 1400, "power": 14.0, "water": 6.0, "waste": 6.0, "upkeep": 8.0, "tourism": 38.0},
	AQUARIUM: {"name": "พิพิธภัณฑ์สัตว์น้ำ", "cost": 1500, "power": 16.0, "water": 10.0, "waste": 8.0, "upkeep": 10.0, "tourism": 42.0},
	OBSERVATORY: {"name": "หอดูดาวอวกาศ", "cost": 2600, "power": 20.0, "water": 8.0, "waste": 6.0, "upkeep": 12.0, "tourism": 36.0, "skill": 20},
	SHUTTLEPORT: {"name": "ท่ารับส่ง (เรือ/ยาน)", "cost": 1800, "power": 16.0, "water": 4.0, "waste": 6.0, "upkeep": 14.0},
	FACTORY: {"name": "โรงถลุงแร่", "cost": 1400, "power": 42.0, "water": 22.0, "waste": 22.0, "upkeep": 12.0, "process": 25.0, "skill": 15},
}

# สิ่งปลูกสร้างที่แต่ละชั้นสร้างได้ (0 = ใต้ดิน, 1 = พื้นดิน, 2 = ชั้นฟ้า)
const LAYER_ALLOWED_BASE := [
	[ROAD, LANE, CURVE, HIGHWAY, CAR_GATE, BUNKER, SHOP, CRYSTALCAVE, POLE, PIPE, SEWER, WATER, LANDFILL, GEOTHERMAL, WASTEWATER, MINE, FACTORY, EXPORT, LIFT, STATION, TRACK, MSTATION, MTRACK, FIRESTATION, WARNCENTER, MISSILE_BASE, GOV_CENTER, COURT, MINISTRY, PARLIAMENT, PM_OFFICE, MAYOR_HOUSE, WATCHTOWER, CITY_WALL, MILITARY_CAMP, COMMAND_HQ, SCHOOL, UNIVERSITY, FIBER, WIRE, COMMWIRE, CELLTOWER, BASESTATION, TELCO],
	[ROAD, LANE, CURVE, HIGHWAY, EXPRESSWAY, CAR_GATE, HOUSE, SHOP, SHUTTLEPORT, BEACHRESORT, SKIRESORT, POLE, PIPE, SEWER, POWER, HYDRO, WATER, LANDFILL, WASTEWATER, SOLAR, WIND, PORT, PARK, LUMBER, FISHERY, MINE, FARM, EXPORT, LIFT, STATION, TRACK, MSTATION, MTRACK, FIRESTATION, WARNCENTER, RADAR, SAM, MISSILE_BASE, EMBASSY, GOV_CENTER, COURT, MINISTRY, PARLIAMENT, PM_OFFICE, MAYOR_HOUSE, WATCHTOWER, CITY_WALL, MILITARY_CAMP, COMMAND_HQ, SCHOOL, UNIVERSITY, FIBER, WIRE, COMMWIRE, CELLTOWER, BASESTATION, TELCO, SATSTATION],
	[ROAD, LANE, CURVE, HIGHWAY, CAR_GATE, SHOP, HOTEL, SHUTTLEPORT, POLE, PIPE, SEWER, WIND, SOLAR, RECYCLE, WASTEWATER, PARK, HELIPAD, AIRFIELD, LIFT, FIRESTATION, WARNCENTER, RADAR, SAM, EMBASSY, GOV_CENTER, COURT, MINISTRY, PARLIAMENT, PM_OFFICE, MAYOR_HOUSE, WATCHTOWER, CITY_WALL, MILITARY_CAMP, COMMAND_HQ, SCHOOL, UNIVERSITY, FIBER, WIRE, COMMWIRE, CELLTOWER, BASESTATION, TELCO],
	[ROAD, LANE, CURVE, HIGHWAY, CAR_GATE, SEADOME, SHOP, SHUTTLEPORT, AQUARIUM, POLE, PIPE, SEWER, TIDAL, DESAL, LANDFILL, WASTEWATER, MINE, SEAFARM, DEEPFISH, OILRIG, GASRIG, EXPORT, LIFT, STATION, TRACK, MSTATION, MTRACK, FIRESTATION, WARNCENTER, GOV_CENTER, COURT, MINISTRY, PARLIAMENT, PM_OFFICE, MAYOR_HOUSE, WATCHTOWER, CITY_WALL, MILITARY_CAMP, COMMAND_HQ, SCHOOL, UNIVERSITY, FIBER, WIRE, COMMWIRE, CELLTOWER, BASESTATION, TELCO],
	[ROAD, CAR_GATE, SPACEHAB, SHOP, HOTEL, SHUTTLEPORT, OBSERVATORY, POLE, PIPE, SEWER, SOLARARRAY, ICEPLANT, RECYCLE, WASTEWATER, PARK, ASTEROIDMINE, LAUNCHPAD, FIRESTATION, WARNCENTER, RADAR, SAM, MISSILE_BASE, GOV_CENTER, COURT, MINISTRY, PARLIAMENT, PM_OFFICE, MAYOR_HOUSE, CITY_WALL, MILITARY_CAMP, COMMAND_HQ, SCHOOL, UNIVERSITY, FIBER, WIRE, COMMWIRE, CELLTOWER, BASESTATION, TELCO, SATSTATION],
	[ROAD, LANE, CURVE, HIGHWAY, EXPRESSWAY, CAR_GATE, SHOP, HOTEL, SHUTTLEPORT, POLE, PIPE, SEWER, PARK, CLOUDWATER, SOLAR, WIND, RECYCLE, WASTEWATER, HELIPAD, AIRFIELD, LIFT, STATION, TRACK, MSTATION, MTRACK, FIRESTATION, WARNCENTER, RADAR, SAM, EMBASSY, GOV_CENTER, COURT, MINISTRY, PARLIAMENT, PM_OFFICE, MAYOR_HOUSE, WATCHTOWER, CITY_WALL, MILITARY_CAMP, COMMAND_HQ, SCHOOL, UNIVERSITY, FIBER, WIRE, COMMWIRE, CELLTOWER, BASESTATION, TELCO, SATSTATION],
]
const LAYER_BLURB := [
	"ใต้ดิน (ใต้แผ่นดิน): เหมือง โรงถลุง ที่ฝังกลบ ความร้อนใต้พิภพ ที่พักใต้ดิน",
	"พื้นดิน: บ้าน ฟาร์ม โรงไม้ ท่าประมง โรงไฟฟ้า ปั๊มน้ำ",
	"พื้นน้ำ (แมพทะเลผิวน้ำ): บ้านลอยน้ำ ตลาดน้ำ โรงแรม ท่าเรือสินค้า กังหันลม โซลาร์ ลานเรือบิน (ต่อกับพื้นดินด้วยลิฟต์)",
	"ใต้น้ำ (ใต้ผืนน้ำ): โดมใต้น้ำ กังหันน้ำ กลั่นน้ำ ฟาร์มทะเล ประมงทะเล แท่นน้ำมัน แท่นก๊าซ เหมืองใต้ทะเล",
	"อวกาศ: สถานีอวกาศ โมดูลที่พัก แผงโซลาร์ โรงน้ำแข็ง เหมืองดาวเคราะห์น้อย ฐานปล่อยจรวด (ต่อขึ้นจากชั้นฟ้าด้วยลิฟต์)",
	"ชั้นบรรยากาศ: เมืองลอยบนพื้นตารางกระจกใส บ้านฟอง ท่าเรือเหาะ ฟาร์มเมฆ ศูนย์พยากรณ์ (ต่อลงมาด้วยลิฟต์ที่ชั้นฟ้า)",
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
const CELLTOWER := 62     # เสาสัญญาณมือถือ
const BASESTATION := 63   # สถานีรับส่งสัญญาณ (ไกลกว่าเสา)
const TELCO := 64         # บริษัทโทรศัพท์ (ชุมสาย: รับสมาชิก เก็บค่าบริการ)
const SATSTATION := 65    # สถานีดาวเทียม (ครอบคลุมทุกชั้น)
const RADAR := 66         # สถานีเรดาห์ป้องกันประเทศ (เตือนภัย + เพิ่มความแม่นยำสกัดกั้น)
const SAM := 67           # ระบบสกัดกั้นจรวด (SAM)
const MISSILE_BASE := 68  # ฐานยิงจรวดตอบโต้ (ห้ามเปิดฉากก่อน ยิงได้เฉพาะตอนถูกโจมตี/สงคราม)
const EMBASSY := 69       # สถานทูต/ศูนย์การค้าระหว่างประเทศ
const GOV_CENTER := 70    # ศูนย์ราชการ (เพิ่มความพึงพอใจและประสิทธิภาพภาษี)
const MINISTRY := 71      # กระทรวง (เพิ่มความพึงพอใจ ภาษี และความสัมพันธ์)
const PM_OFFICE := 72     # สำนักนายกรัฐมนตรี (ศูนย์บริหารสูงสุดของเมือง)
const MILITARY_CAMP := 73 # ค่ายทหาร (เพิ่มกำลังป้องกันและการป้องปราม ห้ามบุกก่อน)
const PARLIAMENT := 74    # รัฐสภา (เพิ่มความพึงพอใจและเสถียรภาพทางการทูต)
const COURT := 75         # ศาลยุติธรรม (เพิ่มความพึงพอใจและความเชื่อมั่น)
const COMMAND_HQ := 76    # กองบัญชาการป้องกันประเทศ (เพิ่มโอกาสสกัดกั้นและการเติมจรวดตอบโต้)
const CAR_GATE := 77      # ประตูแอร์ล็อครถ (ขอบโดมดวงจันทร์: ต้องสร้างก่อนถึงจะออกไปนอกโดมได้)
const MAYOR_HOUSE := 78   # บ้านพักนายก (จุดเกิดและบ้านพักส่วนตัวของนายกเมือง)
const WATCHTOWER := 79    # หอสังเกตการณ์ (ขยายเขตปลอดภัยสู้ซอมบี้ / เฝ้าระวัง)
const CITY_WALL := 80     # กำแพงเมือง (สร้างได้ทุกโซน เชื่อมต่อแนวอัตโนมัติ)
const FOOTPRINT_PART := 99  # ช่องรองของสิ่งปลูกสร้างขนาดใหญ่ (2x2, 3x2, 3x3)

# ขนาดช่องฐาน (กว้าง x ยาว) ของสิ่งปลูกสร้างขนาดใหญ่ตามสัดส่วนจริง (ที่ไม่ระบุ = 1x1)
const FOOTPRINTS := {
	AIRPORT: Vector2i(5, 4),
	LAUNCHPAD: Vector2i(4, 4),
	AIRFIELD: Vector2i(4, 3),
	PORT: Vector2i(4, 3),
	MALL: Vector2i(3, 3),
	UNIVERSITY: Vector2i(3, 3),
	MILITARY_CAMP: Vector2i(3, 3),
	COMMAND_HQ: Vector2i(3, 3),
	PARLIAMENT: Vector2i(3, 3),
	FACTORY: Vector2i(3, 3),
	SHUTTLEPORT: Vector2i(3, 3),
	BEACHRESORT: Vector2i(3, 3),
	SKIRESORT: Vector2i(3, 3),
	AQUARIUM: Vector2i(3, 3),
	OBSERVATORY: Vector2i(3, 3),
	POWER: Vector2i(2, 2),
	HYDRO: Vector2i(3, 2),
	SOLARARRAY: Vector2i(3, 3),
	PM_OFFICE: Vector2i(2, 2),
	GOV_CENTER: Vector2i(2, 2),
	COURT: Vector2i(2, 2),
	MINISTRY: Vector2i(2, 2),
	EMBASSY: Vector2i(2, 2),
	MAYOR_HOUSE: Vector2i(2, 2),
	SCHOOL: Vector2i(2, 2),
	FIRESTATION: Vector2i(2, 2),
	CONDO: Vector2i(2, 2),
	FARM: Vector2i(2, 2),
	HOTEL: Vector2i(2, 2),
}

const NAME_FOOTPRINTS := {
	"พระบรมมหาราชวัง": Vector2i(5, 5),
	"สนามกีฬา": Vector2i(4, 4),
	"สวนสัตว์เปิด": Vector2i(4, 4),
	"ปางช้างไทย": Vector2i(4, 3),
	"สวนเพนกวิน": Vector2i(4, 3),
	"วัดไทย": Vector2i(3, 3),
	"พระปรางค์วัดอรุณ": Vector2i(3, 3),
	"สนามมวยไทย": Vector2i(3, 3),
	"โรงพยาบาล": Vector2i(3, 3),
	"นาข้าว": Vector2i(3, 2),
	"ตลาดน้ำไทย": Vector2i(2, 2),
	"ศาลหลักเมือง": Vector2i(2, 2),
}


static func footprint(t: int) -> Vector2i:
	if FOOTPRINTS.has(t):
		return FOOTPRINTS[t]
	if INFO.has(t):
		var nm: String = str(INFO[t].get("name", ""))
		if NAME_FOOTPRINTS.has(nm):
			return NAME_FOOTPRINTS[nm]
	return Vector2i(1, 1)


static func interior_kind(t: int) -> String:
	if t == MAYOR_HOUSE:
		return "mayor_house"
	if t == PM_OFFICE or t == GOV_CENTER or t == PARLIAMENT or t == COURT or t == MINISTRY or t == EMBASSY:
		return "office"
	if t == SHOP or t == MALL:
		return "shop"
	if t == HOTEL or t == BEACHRESORT or t == SKIRESORT:
		return "hotel"
	if t == MILITARY_CAMP or t == COMMAND_HQ:
		return "military"
	if t == AIRPORT or t == AIRFIELD or t == SHUTTLEPORT or t == STATION or t == MSTATION:
		return "airport"
	if t == SCHOOL or t == UNIVERSITY:
		return "school"
	if t == FIRESTATION or t == WARNCENTER:
		return "police_fire"
	if t == AQUARIUM:
		return "zoo"
	if INFO.has(t):
		var nm: String = str(INFO[t].get("name", ""))
		if nm == "พระบรมมหาราชวัง":
			return "palace"
		if nm == "วัดไทย" or nm == "พระปรางค์วัดอรุณ" or nm == "ศาลหลักเมือง":
			return "temple"
		if nm == "สนามมวยไทย" or nm == "สนามกีฬา":
			return "muaythai"
		if nm == "โรงพยาบาล" or nm == "คลินิก":
			return "hospital"
		if nm == "ปางช้างไทย" or nm == "สวนสัตว์เปิด" or nm == "สวนเพนกวิน":
			return "zoo"
		if nm == "สถานีตำรวจ":
			return "police_fire"
		if INFO[t].has("shops"):
			return "shop"
	return ""
const FIBER := 9004       # เครื่องมือติดโมดูลสื่อสาร (Fiber) บนตู้ไฟ: ตู้เดียวใช้ร่วมกันทั้งไฟและสื่อสาร
const COMMWIRE := 9006   # เครื่องมือลากสายสื่อสารใต้ดินระหว่างตู้ (แยกจากสายไฟ ทับช่องเดียวกันได้)
const SEWER := 9007        # ท่อน้ำเสียใต้ผิว (สีน้ำตาล) ต่อบ้านไปโรงบำบัด ทับท่อน้ำ/สายได้ แต่ทับรางไม่ได้
const WIRE := 9005        # เครื่องมือลากสายไฟใต้ดินระหว่างตู้ 2 ตู้ (สายสื่อสาร=COMMWIRE แยกต่างหาก ท่อน้ำแยกอีกอย่าง)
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
	CAR_GATE: {"cap": 16, "w": 8, "speed": 1.2, "access": true, "walk": true, "h": 0.0},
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
	{"id": "sky5", "tier": 4, "name": "เมืองกลางทะเล", "desc": "สร้างอาคารบนพื้นน้ำ 5 หลัง", "m": "layer2", "t": 5, "r": 4000},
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
const LAYERS := 6
const LAYER_NAMES := ["ใต้ดิน", "พื้นดิน", "พื้นน้ำ", "ใต้น้ำ", "ดวงจันทร์", "ชั้นบรรยากาศ"]
const LAYER_Y := [-8.0, 0.0, 4.0, -22.0, 26.0, 17.0]   # ใต้น้ำอยู่ระดับเดียวกับใต้ดิน (ใต้ดินอยู่ใต้แผ่นดิน ใต้น้ำอยู่ใต้ผืนน้ำ)
const UW_OFFSET := 0.0                     # ชั้นใต้น้ำอยู่ตำแหน่งเดียวกับชั้นใต้ดิน (ใต้ผืนน้ำ) ไม่ต้องเลื่อนตำแหน่ง
const LAYER_COST := [1.3, 1.0, 1.5, 1.4, 2.0, 1.8]     # ตัวคูณราคาก่อสร้างของแต่ละชั้น
const SKY_POP_BONUS := 1.25             # คนบนฟ้าจ่ายภาษีมากกว่า
const ATMO_POP_BONUS := 1.3             # ชั้นบรรยากาศ: จ่ายภาษีมากกว่าชั้นฟ้าเล็กน้อย
const SPACE_POP_BONUS := 1.4            # คนบนสถานีอวกาศจ่ายภาษีมากสุด
const STATION_R2 := 9                   # บ้าน/ร้านต้องอยู่ห่างสถานีไม่เกิน 3 ช่อง
const STATION_CAP := 30                 # ผู้โดยสาร (หลังคาเรือน) ต่อสถานี
const FARE := 3.0                       # รายได้ค่าโดยสารต่อหลังคาเรือนต่อรอบ

# ระยะเชื่อมต่อ (ระยะห่างยกกำลังสองในหน่วยช่อง)
const POLE_LINK_R2 := 9   # เสาไฟต่อถึงกันได้ไกลสุด 3 ช่อง
const PIPE_LINK_R2 := 2   # ท่อน้ำต้องอยู่ติดกัน (รวมแนวทแยง)
const ATTACH_R2 := 2      # อาคารต้องอยู่ติดเสา/ท่อ/โรงงานผลิต


# ---------------------------------------------------------------- สร้างรายการเควสต์ (200+ ข้อ) จากแม่แบบ
const QUEST_CATS := ["เมือง", "การศึกษา", "สิ่งแวดล้อม", "สิ่งก่อสร้าง", "เศรษฐกิจ", "ภัยพิบัติ/แปลก", "หลายชั้น", "บทสอน"]
const CAT_GUIDE := 7
const QUEST_VER := 19     # เพิ่มเมื่อเพิ่มรายการเควสต์ เซฟรุ่นเก่าจะไม่ได้รับรางวัลย้อนหลัง

static var CAT: Dictionary = _build_cat()
static var INFO: Dictionary = _build_info()
static var LAYER_ALLOWED: Array = _build_allowed()
static var UNLOCKS: Dictionary = _build_unlocks()
static var ZONE_RULES: Dictionary = _build_rules()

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
	if m == "export" or m == "retail" or m == "tourism" or m == "produced" or m == "transit" or m == "shuttle" or m == "smelted" or m == "asset" or m == "trade_n" or m == "sites" or m == "upgraded" or m == "upgraded3" or m == "buried" or m == "signal" or m == "subs" or m == "fiber" or m == "wires" or m == "sewers" or m == "sats" or m == "trade_pacts":
		return 4
	if m == "disasters" or m == "ins" or m == "claims" or m == "weird" or m == "intercepts" or m == "retals":
		return 5
	if m.begins_with("layer"):
		return 6
	return 3


# ปลดล็อกสิ่งปลูกสร้างด้วยความสำเร็จ (โหมดปกติ; Sandbox ปลดล็อกทุกอย่าง) "pop" = ประชากรสูงสุดที่เคยมี  "q" = เควสต์ที่ต้องทำสำเร็จ
# สิ่งที่ไม่อยู่ในตารางนี้ (ถนน บ้าน ร้านค้า ไฟ น้ำ ที่ฝังกลบ สวน โซลาร์ ดับเพลิง โรงเรียน ลิฟต์ ฯลฯ) ใช้ได้ตั้งแต่ต้น เพื่อให้บทสอนเล่นได้ครบ
const UNLOCKS_BASE := {
	BUNKER: {"pop": 40}, CONDO: {"pop": 60}, MALL: {"pop": 150}, SEADOME: {"pop": 80}, SPACEHAB: {"pop": 300},
	HOTEL: {"pop": 80}, HELIPAD: {"pop": 250}, BEACHRESORT: {"pop": 100}, SKIRESORT: {"pop": 100},
	CRYSTALCAVE: {"pop": 100}, AQUARIUM: {"pop": 100}, OBSERVATORY: {"pop": 300},
	WIND: {"pop": 30}, HYDRO: {"pop": 40}, GEOTHERMAL: {"pop": 120}, TIDAL: {"pop": 120}, SOLARARRAY: {"pop": 250},
	CLOUDWATER: {"pop": 80}, DESAL: {"pop": 80}, ICEPLANT: {"pop": 200}, RECYCLE: {"pop": 100},
	CURVE: {"pop": 30}, HIGHWAY: {"pop": 80}, EXPRESSWAY: {"pop": 200},
	STATION: {"pop": 100}, TRACK: {"pop": 100}, MSTATION: {"pop": 400}, MTRACK: {"pop": 400}, SHUTTLEPORT: {"pop": 300},
	WARNCENTER: {"q": "tu_fire"}, UNIVERSITY: {"pop": 150, "q": "tu_school"},
	LUMBER: {"pop": 25}, FISHERY: {"pop": 25}, FARM: {"pop": 25}, MINE: {"pop": 30}, FACTORY: {"pop": 60}, EXPORT: {"pop": 70}, PORT: {"pop": 100},
	SEAFARM: {"pop": 120}, DEEPFISH: {"pop": 150}, OILRIG: {"pop": 200}, GASRIG: {"pop": 200},
	FIBER: {"pop": 60}, CELLTOWER: {"pop": 60}, BASESTATION: {"pop": 150}, TELCO: {"pop": 100}, SATSTATION: {"pop": 350},
	AIRFIELD: {"pop": 300}, AIRPORT: {"pop": 400}, ASTEROIDMINE: {"pop": 350}, LAUNCHPAD: {"pop": 500},
	EMBASSY: {"pop": 40}, RADAR: {"pop": 60}, SAM: {"pop": 80}, MISSILE_BASE: {"pop": 120},
	GOV_CENTER: {"pop": 30}, COURT: {"pop": 45}, MINISTRY: {"pop": 55}, MILITARY_CAMP: {"pop": 65}, PARLIAMENT: {"pop": 85}, PM_OFFICE: {"pop": 110}, COMMAND_HQ: {"pop": 130},
}


# ---- รวมข้อมูลฐานกับแคตตาล็อกสิ่งปลูกสร้างเสริม (catalog.gd) ----


static func _build_cat() -> Dictionary:
	var c := {}
	for d in Catalog.items():
		c[d["id"]] = d
	return c


static func _build_info() -> Dictionary:
	var o: Dictionary = INFO_BASE.duplicate(true)
	for d in Catalog.items():
		o[d["id"]] = Catalog.info_of(d)
	return o


static func _build_allowed() -> Array:
	var a: Array = []
	for l in LAYER_ALLOWED_BASE:
		a.append(l.duplicate())
	for d in Catalog.items():
		a[int(d["layer"])].append(d["id"])
	return a


static func _build_unlocks() -> Dictionary:
	var u: Dictionary = UNLOCKS_BASE.duplicate(true)
	for d in Catalog.items():
		if int(d["unlock"]) > 0:
			u[d["id"]] = {"pop": int(d["unlock"])}
	return u


static func _build_rules() -> Dictionary:
	var r: Dictionary = ZONE_RULES_BASE.duplicate(true)
	for d in Catalog.items():
		if d.has("rule"):
			r[d["id"]] = d["rule"]
	return r


# ดวงจันทร์: อาคารที่ต้องอยู่ใต้โดมกลางแมพ (ที่อยู่อาศัย ร้านค้า ท่องเที่ยว บริการ สิ่งแวดล้อม) / อาคารที่ต้องอยู่นอกโดม
static var DOME_ONLY: Dictionary = _build_dome_only()
const OPEN_ONLY := {45: true, 47: true, 48: true, 55: true, 65: true}   # แผงโซลาร์ เหมืองแร่หายาก ฐานปล่อยจรวด ท่ายานรับส่ง


static func _build_dome_only() -> Dictionary:
	var o := {}
	for d in Catalog.items():
		if int(d["layer"]) == 4 and ["home", "shop", "tour", "svc", "eco"].has(d["kind"]):
			o[d["id"]] = true
	o[SPACEHAB] = true
	o[HOTEL] = true
	o[PARK] = true
	o[SCHOOL] = true
	o[UNIVERSITY] = true
	o[GOV_CENTER] = true
	o[MINISTRY] = true
	o[PM_OFFICE] = true
	o[MAYOR_HOUSE] = true
	o[PARLIAMENT] = true
	o[COURT] = true
	return o


# เครื่องมือชั้นใต้ผิว (วางใต้อาคาร/ถนนได้ เก็บเป็นชั้นข้อมูลแยก ไม่ใช่อาคาร): ท่อน้ำ รางรถไฟ รางแม่เหล็ก
static func is_sub(t: int) -> bool:
	return t == PIPE or t == SEWER or t == TRACK or t == MTRACK


static func is_cat(t: int) -> bool:
	return CAT.has(t)


# ปลดล็อกโซน (ชั้น): เริ่มต้นมีพื้นดินกับใต้ดิน ส่วนพื้นน้ำ ใต้น้ำ ชั้นบรรยากาศ ดวงจันทร์ ต้องมีประชากรสูงสุดตามกำหนด
const ZONE_UNLOCKS := {
	2: {"pop": 60},            # พื้นน้ำ (แมพทะเลแยกจากพื้นดิน ต่อด้วยลิฟต์)
	3: {"pop": 80},            # ใต้น้ำ
	4: {"pop": 300},           # ดวงจันทร์
	5: {"pop": 200},           # ชั้นบรรยากาศ
}
const ZONE_NAMES := {2: "พื้นน้ำ", 3: "ใต้น้ำ", 4: "ดวงจันทร์", 5: "ชั้นบรรยากาศ"}


static func zone_text(k: int) -> String:
	var c: Dictionary = ZONE_UNLOCKS.get(k, {})
	var parts := []
	if c.has("pop"):
		parts.append("มีประชากรสูงสุด %d" % int(c["pop"]))
	if c.has("q"):
		parts.append("ทำเควสต์ '%s'" % quest_name(str(c["q"])))
	return " และ ".join(parts)


static func zone_short(k: int) -> String:
	var c: Dictionary = ZONE_UNLOCKS.get(k, {})
	if c.has("pop"):
		return "ปชก. %d" % int(c["pop"])
	return "เควสต์"


static func quest_name(id: String) -> String:
	for q in QUESTS:
		if q["id"] == id:
			return str(q["name"])
	return id


# เงื่อนไขปลดล็อกแบบข้อความเต็ม เช่น "ประชากรสูงสุด 80" / "เควสต์ 'ดับไฟ'"
static func unlock_text(t: int) -> String:
	var c: Dictionary = UNLOCKS.get(t, {})
	var parts := []
	if c.has("pop"):
		parts.append("มีประชากรสูงสุด %d" % int(c["pop"]))
	if c.has("q"):
		parts.append("ทำเควสต์ '%s'" % quest_name(str(c["q"])))
	return " และ ".join(parts)


# แบบสั้นบนปุ่ม
static func unlock_short(t: int) -> String:
	var c: Dictionary = UNLOCKS.get(t, {})
	if c.has("pop"):
		return "ปชก. %d" % int(c["pop"])
	return "เควสต์"


# เควสต์ที่ใช้ได้ในโหมดนั้น (Sandbox เงินไม่จำกัด/ไม่ใช้ประกัน จึงตัดเควสต์เงินและประกันออก)
static func quest_ok(q: Dictionary, sandbox: bool) -> bool:
	if sandbox and (q["m"] == "money" or q["m"] == "claims" or q["m"] == "ins" or q["m"] == "repaid"):
		return false
	return true


static func _r50(x: float) -> int:
	return int(round(x / 50.0)) * 50


# บทสอนเล่นเกม: เรียงลำดับตั้งแต่ถนนสายแรกจนเมืองเริ่มโต แต่ละข้อมีคำแนะนำวิธีทำ (แสดงในกล่องเป้าหมายมุมขวาบน)
# ผ่านการจำลองแล้ว: ทำตามลำดับนี้ใช้เงินราว $3,500 จากเงินเริ่มต้น $5,000 และมีรายได้เป็นบวกเมื่อมีบ้าน 4 หลัง + ร้านค้า 1 ร้าน
static func _guide_quests() -> Array:
	var g := [
		["road", "ปูถนนสายแรก", "สร้างถนนติดกัน 9 ช่อง", "road", 9, 200,
			"แตะหมวด 'ก่อสร้าง' ด้านซ้าย เลือก 'ถนน' แล้วลากนิ้วเป็นเส้นตรงบนพื้นหญ้า (ช่องเป็นสีเหลือง) แล้วกด 'ยืนยัน' ที่แถบกลางล่าง  ·  สองนิ้ว: ซูมและหมุนกล้อง"],
		["house", "บ้านหลังแรก", "สร้างบ้าน 1 หลังติดถนน", "house", 1, 200,
			"เลือก 'บ้าน' แตะช่องข้างถนนเพื่อดูราคา แล้วแตะช่องเดิมซ้ำเพื่อสร้าง  ·  บ้านต้องติดถนนเสมอ  ·  วางให้มีช่องว่างข้างบ้านไว้สำหรับตู้ไฟ"],
		["power", "โรงไฟฟ้า", "สร้างโรงไฟฟ้า 1 แห่ง ($1,200)", "power", 1, 300,
			"โรงไฟฟ้าอยู่หมวด 'สาธารณูปโภค' วางไว้ปลายแถวบ้าน  ·  ไฟไม่ไปถึงบ้านเอง ต้องวางตู้ไฟแล้วลากสายใต้ดินในขั้นถัดไป"],
		["pole", "ตู้ไฟ", "สร้างตู้ไฟ/สื่อสาร 2 ตู้ ($120)", "t%d" % POLE, 2, 150,
			"ตู้อยู่หมวด 'สาธารณูปโภค' เป็นปลายสายที่อยู่บนดิน  ·  วางตู้ 1 ตู้ติดโรงไฟฟ้า และอีก 1 ตู้ติดแถวบ้าน (ตู้ที่ติดอาคาร จ่ายไฟให้อาคารนั้นได้ รวมแนวทแยง)"],
		["wire", "ลากสายไฟใต้ดิน", "ลากสายไฟใต้ดิน 1 เส้นเชื่อมตู้ 2 ตู้ (สายสื่อสารลากแยกอีกเส้น ทับช่องเดียวกันได้)", "wires", 1, 200,
			"เลือกเครื่องมือ 'สายไฟใต้ดิน' ระบบเปิดโหมดใต้ผิวให้เอง จะเห็นตารางขาวโปร่งใส  ·  แตะตู้แรก ลากนิ้วผ่านช่องระหว่างกลางไปจนถึงตู้ที่สอง แล้วกดยืนยัน  ·  สายใต้ดินยาวได้ 8 ช่อง (อัปเกรดตู้เพื่อให้ไกลขึ้น) สายสื่อสารเป็นอีกเครื่องมือหนึ่ง ลากแยกต่างหาก (ทับช่องเดียวกับสายไฟได้)"],
		["water", "น้ำประปา", "สร้างปั๊มน้ำ 1 แห่ง ($800)", "water", 1, 300,
			"ปั๊มน้ำอยู่หมวด 'สาธารณูปโภค' ต้องวางติดผืนน้ำ (ข้างๆ เป็นแม่น้ำ ทะเลสาบ หรือทะเล)  ·  ต้องมีท่อน้ำเชื่อมถึงทุกบ้าน"],
		["pipe", "วางท่อน้ำ", "สร้างท่อน้ำ 8 ช่อง", "t%d" % PIPE, 8, 150,
			"ท่อน้ำเป็นสายใต้ดินของตัวเอง ไม่ต้องมีตู้: ลากเป็นเส้นตรงได้ครั้งละ 20 ช่อง ต้องต่อเนื่องติดกัน เริ่มจากปั๊มน้ำไปจนติดบ้านทุกหลัง  ·  แตะบ้านดู ถ้าขาดจะขึ้น 'ไม่มีน้ำ'"],
		["sewer", "วางท่อน้ำเสีย", "สร้างท่อน้ำเสีย 6 ช่อง", "sewers", 6, 150,
			"บำบัดน้ำเสียใช้ท่อน้ำเสีย (สีน้ำตาล) ต่อจากบ้านไปถึงโรงบำบัด ซึ่งต้องวางติดผืนน้ำเหมือนปั๊มน้ำ  ·  เลือกเครื่องมือ 'ท่อน้ำเสีย' ลากตามตารางในโหมดใต้ผิว ทับท่อน้ำและสายได้ แต่ทับรางรถไฟไม่ได้  ·  แตะบ้านดู ถ้าไม่ต่อจะขึ้น 'น้ำเสียยังไม่ถูกบำบัด'"],
		["landfill", "กำจัดขยะ", "สร้างที่ฝังกลบ 1 แห่ง ($600)", "t%d" % LANDFILL, 1, 300,
			"ที่ฝังกลบรับขยะจากอาคารในรัศมี 9 ช่อง ไม่ต้องต่อท่อ  ·  วางใกล้บ้านได้เลย"],
		["shop", "ร้านค้าแห่งแรก", "สร้างร้านค้า 1 แห่ง", "shop", 1, 300,
			"คนจะย้ายเข้าก็ต่อเมื่อมีร้านค้าที่ถนนเชื่อมถึงบ้าน  ·  ร้านค้าต้องมี ถนน ไฟ น้ำ ที่ทิ้งขยะ ครบเหมือนบ้าน"],
		["pop4", "มีคนย้ายเข้า", "ประชากรถึง 4 คน", "pop", 4, 400,
			"แตะบ้านหรือร้านค้าเพื่อดูว่าขาดอะไร (ไม่มีไฟ / ไม่มีน้ำ / ไม่มีที่ทิ้งขยะ / ไม่ติดถนน) แล้วต่อเพิ่ม  ·  ประชากรจ่ายภาษีทุก 3 วินาที (1 รอบ)"],
		["house4", "ขยายชุมชน", "สร้างบ้านรวม 4 หลัง", "house", 4, 300,
			"บ้านใหม่ต้องติดถนน ติดตู้ไฟ และติดท่อน้ำ  ·  แต่ละหลังจ่ายภาษีคืนทุนภายในไม่กี่นาที"],
		["income", "รายได้เป็นบวก", "รายได้สุทธิถึง $15 ต่อรอบ", "income", 15, 400,
			"ดูตัวเลขใต้ไอคอนเงินที่มุมซ้ายบน (กำไรต่อรอบ)  ·  ติดลบให้เพิ่มบ้านหรือร้านค้า  ·  แตะแถบสถานะเพื่อดูรายละเอียดทั้งหมด"],
		["pop24", "ชุมชนแรก", "ประชากรถึง 24 คน", "pop", 24, 500,
			"โรงไฟฟ้า 1 แห่งรองรับบ้านราว 15 หลัง และปั๊มน้ำราว 16 หลัง  ·  ถ้าไฟหรือน้ำเต็มให้สร้างโรงไฟฟ้า/ปั๊มน้ำเพิ่ม"],
		["park", "สวนสาธารณะ", "สร้างสวน 1 แห่ง ($250)", "t%d" % PARK, 1, 300,
			"สวนอยู่หมวด 'สิ่งแวดล้อม'  ·  บ้านในรัศมี 4 ช่องจ่ายภาษีเพิ่ม 15% และเมืองสะอาดขึ้น"],
		["shop3", "ย่านการค้า", "สร้างร้านค้ารวม 3 แห่ง", "shop", 3, 400,
			"ร้านค้ามากขึ้นรองรับคนได้มากขึ้น  ·  ร้านที่ไม่มีลูกค้าเสียค่าดูแลเปล่า สร้างให้พอดีกับจำนวนบ้าน"],
		["ins", "ซื้อความมั่นใจ", "ทำประกันภัยอย่างน้อยแผนพื้นฐาน", "ins", 1, 400,
			"กดปุ่ม ≡ มุมขวาบน เลือก 'ประกัน' กดวนเปลี่ยนแผน  ·  เบี้ยหักทุกรอบ แต่ได้เงินคืนเมื่อเกิดภัยพิบัติ"],
		["fire", "ป้องกันภัย", "สร้างสถานีดับเพลิง 1 แห่ง", "t%d" % FIRESTATION, 1, 400,
			"สถานีดับเพลิงอยู่หมวด 'บริการ' ดับไฟในรัศมี 8 ช่อง  ·  ภัยพิบัติเริ่มเกิดเมื่อมีประชากร 20 คนขึ้นไป"],
		["school", "โรงเรียนแห่งแรก", "สร้างโรงเรียน 1 แห่ง", "school", 1, 600,
			"โรงเรียนอยู่หมวด 'บริการ' เพิ่มทักษะประชากรทำให้ภาษีสูงขึ้น  ·  ค่าดูแลสูง ($22 ต่อรอบ) ควรสร้างเมื่อรายได้ต่อรอบเกิน $40"],
		["solar", "พลังงานสะอาด", "สร้างโซลาร์เซลล์ 2 แห่ง", "t%d" % SOLAR, 2, 500,
			"โซลาร์ผลิตไฟเฉพาะกลางวัน (กลางคืนไม่ผลิต) ต้องมีตู้ไฟติดและต่อสายใต้ดินเหมือนโรงไฟฟ้า  ·  ช่วยเพิ่มสัดส่วนไฟสะอาด  ·  ทำข้อนี้สำเร็จแล้วจะปลดล็อกโซนชั้นฟ้า"],
		["sky", "ออกสู่ทะเล", "สร้างอาคารบนพื้นน้ำ 1 หลัง", "layer2", 1, 600,
			"โซนพื้นน้ำปลดล็อกแล้ว: กดปุ่ม 'พื้นน้ำ' ด้านขวา แมพทะเลแยกจากพื้นดิน  ·  ต่อกับพื้นดินด้วยลิฟต์ (วางลิฟต์บนพื้นดินแล้วจะโผล่ในทุกแมพที่ปลดล็อก)  ·  ใต้น้ำเป็นแมพของตัวเอง มีฝูงปลา น้ำมัน ก๊าซ"],
		["upgrade", "อัปเกรดอาคาร", "อัปเกรดอาคาร 1 หลังเป็นระดับ 2", "upgraded", 1, 500,
			"เลือกเครื่องมือ 'อัปเกรด' แล้วแตะอาคาร (ราคาประมาณ 70% ของราคาสร้าง) ระดับสูงขึ้นจ่ายภาษีมากขึ้น  ·  อัปเกรดตู้ไฟทำให้ลากสายใต้ดินได้ไกลขึ้น (8 → 14 → 20 ช่อง)"],
		["tower", "เสาสัญญาณแรก", "สร้างเสาสัญญาณ 1 ต้น ($450)", "t%d" % CELLTOWER, 1, 400,
			"ปลดล็อกเมื่อประชากรถึง 60 คน  ·  เสาสัญญาณอยู่หมวด 'สาธารณูปโภค' ครอบคลุมบ้านในรัศมี 7 ช่อง แต่ต้องต่อถึงบริษัทโทรศัพท์: ติดตั้งเสาไว้ติดตู้ที่มีโมดูลสื่อสาร (เครื่องมือ 'โมดูลสื่อสาร') แล้วลาก 'สายสื่อสารใต้ดิน' ระหว่างตู้"],
		["telco", "บริษัทโทรศัพท์", "สร้างบริษัทโทรศัพท์ 1 แห่ง ($2,200)", "t%d" % TELCO, 1, 600,
			"ปลดล็อกเมื่อประชากรถึง 100 คน  ·  วางไว้ติดตู้ที่มีโมดูลสื่อสารซึ่งต่อสายมาจากเสาสัญญาณ  ·  รับสมาชิกได้ 400 คนต่อแห่ง และเก็บค่าบริการทุกรอบ ช่วงแรกสมาชิกน้อยอาจยังไม่คุ้มค่าดูแล $30 ต่อรอบ"],
		["subs", "ผู้ใช้บริการ", "มีสมาชิกโทรศัพท์ 50 คน", "subs", 50, 600,
			"แตะเสาสัญญาณหรือบริษัทโทรศัพท์ดูว่าออนไลน์ไหม  ·  บ้านต้องอยู่ในรัศมีสัญญาณและตู้/เสาต้องต่อสายสื่อสารถึงบริษัท  ·  สัญญาณครอบคลุมเพิ่มความพึงพอใจและรายได้ค้าขาย"],
		["embassy", "สถานทูตแรก", "สร้างสถานทูตการค้า 1 แห่ง ($2,000)", "t%d" % EMBASSY, 1, 500,
			"ปลดล็อกเมื่อประชากรถึง 40 คน  ·  สถานทูตช่วยเพิ่มรายได้การค้าระหว่างประเทศ +22% ต่อหลัง และช่วยฟื้นความสัมพันธ์กับประเทศเพื่อนบ้าน  ·  อัปเกรดเป็นระดับ 2/3 เพื่อรับโบนัสการค้าเพิ่ม"],
		["trade2", "คู่ค้าต่างแดน", "ทำสัญญาการค้ากับ 2 ประเทศขึ้นไป", "trade_pacts", 2, 600,
			"กดปุ่ม ≡ มุมขวาบน → 'การทูต/การค้า'  ·  ตอนเริ่มจะมีอารูราค้าขายอยู่แล้ว ลองกด 'ของขวัญ' ให้ประเทศที่เป็นมิตรหรือเป็นกลางจนความสัมพันธ์ >= 0 แล้วกด 'เปิดการค้า'"],
		["radar", "เรดาห์เฝ้าระวัง", "สร้างสถานีเรดาห์ 1 แห่ง ($1,800)", "t%d" % RADAR, 1, 600,
			"ปลดล็อกเมื่อประชากรถึง 60 คน  ·  เรดาห์ช่วยตรวจจับจรวดล่วงหน้าและเพิ่มความแม่นยำการสกัดกั้น (+15% ที่ระดับ 1)  ·  อัปเกรดระดับ 2/3 เพื่อเพิ่มความแม่นยำ"],
		["sam", "ร่มป้องกันภัย", "สร้างแบตเตอรี่สกัดกั้น (SAM) 1 แห่ง ($2,400)", "t%d" % SAM, 1, 750,
			"ปลดล็อกเมื่อประชากรถึง 80 คน  ·  ระบบ SAM จะยิงสกัดกั้นจรวดข้าศึกอัตโนมัติกลางอากาศ ยิ่งมีเรดาห์ช่วยยิ่งแม่น (สูงสุด 92%)"],
		["intercept", "สกัดกั้นสำเร็จ", "สกัดกั้นจรวดข้าศึกกลางอากาศ 1 ครั้ง", "intercepts", 1, 900,
			"เปิดหน้า 'การทูต/การค้า' แล้วกด 'จำลองการโจมตี (โครนอส)' เพื่อทดสอบระบบป้องกัน (หรือรอประเทศศัตรูบุกจริง)  ·  มีเรดาห์+SAM ช่วยเพิ่มโอกาสสกัดกั้น"],
		["mbase", "กำลังตอบโต้", "สร้างฐานจรวดตอบโต้ 1 แห่ง ($4,200)", "t%d" % MISSILE_BASE, 1, 900,
			"ปลดล็อกเมื่อประชากรถึง 120 คน  ·  ผลิตจรวดตอบโต้อัตโนมัติ (3/5/7 ลูกตามระดับฐาน)  ·  หลักการเกม: ห้ามเปิดฉากโจมตีก่อน ยิงตอบโต้ได้เฉพาะตอนถูกโจมตีหรือภาวะสงคราม"],
		["retal", "ปกป้องอธิปไตย", "ยิงจรวดตอบโต้ประเทศที่โจมตีเรา 1 ครั้ง", "retals", 1, 1200,
			"เมื่อถูกโครนอสหรือประเทศศัตรูโจมตีแล้ว มีจรวดพร้อมยิงอย่างน้อย 1 ลูก ให้เปิดหน้า 'การทูต/การค้า' แล้วกดปุ่ม 'ยิงตอบโต้'"],
	]
	var out: Array = []
	for e in g:
		out.append({"id": "tu_" + e[0], "name": e[1], "desc": e[2], "m": e[3], "t": e[4], "r": e[5], "hint": e[6], "tier": 0, "cat": CAT_GUIDE, "guide": true})
	return out


static func _make_quests() -> Array:
	var q: Array = _guide_quests()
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
		[EMBASSY, [2, 4], 4], [RADAR, [2, 4], 5], [SAM, [2, 4], 5], [MISSILE_BASE, [2, 3], 5],
		[GOV_CENTER, [1, 3], 3], [COURT, [1, 2], 3], [MINISTRY, [1, 3], 3], [PARLIAMENT, [1, 2], 3], [PM_OFFICE, [1], 3], [MAYOR_HOUSE, [1], 3], [MILITARY_CAMP, [1, 3], 5], [COMMAND_HQ, [1], 5],
		[HELIPAD, [1, 3], 4], [AIRFIELD, [1, 2], 4],
		[BEACHRESORT, [5, 8], 4], [SKIRESORT, [5, 8], 4], [CRYSTALCAVE, [5], 4], [AQUARIUM, [5], 4], [OBSERVATORY, [3, 4], 4],
		[SHUTTLEPORT, [12], 4], [OILRIG, [5, 8], 4], [GASRIG, [5, 8], 4], [DEEPFISH, [5], 4], [SEAFARM, [5], 4],
	])
	for cd in Catalog.items():
		var cname: String = cd["name"]
		if ["ค่ายล่าหมีขั้วโลก", "สถานีล่าสิงโตทะเล", "สวนสัตว์เปิด", "สวนเพนกวิน", "วัดไทย", "พระปรางค์วัดอรุณ", "ตลาดน้ำไทย", "พระบรมมหาราชวัง", "ปางช้างไทย", "สนามมวยไทย", "นาข้าว"].has(cname):
			lad.append([cd["id"], [1, 3], 4])
		elif ["ตลาดนัดไทย", "ศาลหลักเมือง"].has(cname):
			lad.append([cd["id"], [1, 3], 3])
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
		["upgraded", [1, 3, 8, 15, 30], "อัปเกรด %d", "มีอาคารระดับ 2 ขึ้นไป %d หลัง (ใช้เครื่องมือ 'อัปเกรด')", 500.0, 0.0],
		["upgraded3", [1, 5, 15], "ระดับสูงสุด %d", "มีอาคารระดับ 3 %d หลัง", 900.0, 0.0],
		["signal", [20, 50, 80, 95], "สัญญาณ %d%%", "สัญญาณครอบคลุมประชากร %d%%", 600.0, 0.0],
		["subs", [100, 400, 1000, 2500], "สมาชิก %d", "มีผู้ใช้บริการโทรศัพท์ %d คน", 700.0, 0.0],
		["fiber", [10, 40, 120], "โมดูลสื่อสาร %d", "ติดโมดูลสื่อสารบนตู้ %d ตู้", 350.0, 0.0],
		["sats", [1, 2], "ดาวเทียม %d", "มีสถานีดาวเทียม %d แห่ง", 1500.0, 0.0],
		["buried", [5, 20, 60, 150], "ตู้อัปเกรด %d", "มีตู้ไฟ/สื่อสารระดับ 2 ขึ้นไป %d ตู้ (เครื่องมือ 'อัปเกรด' ที่ตู้)", 400.0, 0.0],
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
		["layer2", [1, 3, 10, 15, 25, 40], "พื้นน้ำ %d", "มีอาคารบนพื้นน้ำ %d หลัง", 700.0, 0.0],
		["layer3", [1, 3, 10, 15, 25, 40], "ใต้น้ำ %d", "มีอาคารใต้น้ำ %d หลัง", 700.0, 0.0],
		["layer4", [1, 3, 10, 15, 25, 40], "ดวงจันทร์ %d", "มีอาคารบนดวงจันทร์ %d หลัง", 900.0, 0.0],
		["layer5", [1, 3, 10, 15, 25, 40], "บรรยากาศ %d", "มีอาคารบนชั้นบรรยากาศ %d หลัง", 800.0, 0.0],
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
		["reclaimed", [10, 30, 60], "กู้ซาก %d", "ซ่อมแซมซากอาคาร %d หลัง", 500.0, 0.0],
		["layer0", [60, 80, 120], "ใต้ดิน %d", "มีอาคารใต้ดิน %d หลัง", 600.0, 0.0],
		["layer2", [60, 80, 120], "พื้นน้ำ %d", "มีอาคารบนพื้นน้ำ %d หลัง", 700.0, 0.0],
		["layer3", [60, 80, 120], "ใต้น้ำ %d", "มีอาคารใต้น้ำ %d หลัง", 700.0, 0.0],
		["layer4", [60, 80, 120], "ดวงจันทร์ %d", "มีอาคารบนดวงจันทร์ %d หลัง", 900.0, 0.0],
		["layer5", [60, 80, 120], "บรรยากาศ %d", "มีอาคารบนชั้นบรรยากาศ %d หลัง", 800.0, 0.0],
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

# ร้านค้าพื้นฐาน 4 แบบ (หน้าตาตามตำแหน่งที่วาง): ชื่อ + สินค้าที่ขาย
const SHOP_KINDS := ["ซูเปอร์มาร์เก็ต (ขายของใช้ในบ้าน)", "ร้านอาหาร (ขายอาหารและเครื่องดื่ม)", "ร้านเครื่องมือ (ขายเครื่องมือและวัสดุ)", "ร้านแฟชั่น/ไอที (ขายเสื้อผ้าและอุปกรณ์)"]
static func shop_variant(seed_value: int) -> int:
	var h: int = (absi(seed_value) * 2654435761) & 0xFFFFFFFF
	h = (h ^ (h >> 15)) & 0xFFFFFFFF
	h = (h * 2246822519) & 0xFFFFFFFF
	return (h >> 13) % 4

# เวอร์ชันรูปแบบเซฟ: 7 = เพิ่มระดับอัปเกรด (levels); 6 = เลย์เอาต์ 6 ชั้นใหม่ (ชั้น 2 พื้นน้ำ). เซฟเก่ากว่านี้ถูกย้ายอัตโนมัติตอนโหลด
const SAVE_VERSION := 8


# ---- ระบบอัปเกรดสิ่งปลูกสร้าง (ระดับ 1-3) ----
const LV_MAX := 3
const LV_MULT := [1.0, 1.7, 2.8]      # ผลผลิต/ความจุ/ผู้อยู่อาศัย/รายได้ ตามระดับ
const LV_RADIUS := [1.0, 1.4, 1.8]      # รัศมีครอบคลุม (โรงเรียน ดับเพลิง สวน ที่ฝังกลบ โรงบำบัด ศูนย์เตือนภัย) ตามระดับ
const LV_UPKEEP := [1.0, 1.2, 1.45]   # ค่าบำรุงโตช้ากว่าผลประโยชน์
const LV_COST := [0.7, 1.3]           # ค่าอัปเกรดเป็นสัดส่วนของราคาสร้าง (ระดับ 1->2, 2->3)
const TELCO_FEE := 0.75                 # ค่าบริการต่อผู้ใช้ต่อรอบ
const SIGNAL_SAT := 8.0                  # ความพึงพอใจ +สูงสุด เมื่อสัญญาณครอบคลุมทั้งเมือง
const SIGNAL_COM := 0.12                 # รายได้ค้าขาย +สูงสุด เมื่อสัญญาณครอบคลุมทั้งเมือง
const FIBER_BURY := 2.5                  # ค่าฝังสาย Fiber = ราคาสาย x เท่านี้
const FIBER_UPKEEP_BURIED := 0.12
const CAB_RANGE := [8, 14, 20]           # สายใต้ดินยาวสุด (ช่องใต้ดินระหว่างตู้ 2 ตู้ที่อยู่บนดิน) ตามระดับตู้ 1-3
const WIRE_COST := 10.0                  # ค่าสายใต้ดินต่อช่อง (ตามตัวคูณชั้น)
const PIPE_RUN_MAX := 20                 # ท่อน้ำลากได้ยาวสุดต่อรอบ (ช่อง) ไม่ต้องมีตู้
const BURY_SAT := 0.2                    # ความพึงพอใจ +ต่อต้นที่ฝัง (สูงสุด 6)
const BURY_ECO := 0.15                   # ดัชนีสิ่งแวดล้อม +ต่อต้น (สูงสุด 6)
const BURY_TOUR := 0.005                 # รายได้ท่องเที่ยว +ต่อต้น (สูงสุด 15%)
const LV3_POP := 80                   # ระดับ 3 ต้องเคยมีประชากรสูงสุดถึงเท่านี้
const LV_NAMES := ["ระดับ 1", "ระดับ 2", "ระดับ 3"]


static func upgradable(t: int) -> bool:
	if t == NONE or is_road(t) or t == PIPE or t == SEWER or t == TRACK or t == MTRACK:
		return false
	return INFO.has(t)


static func max_level(_t: int) -> int:
	return LV_MAX


# ข้อความอธิบายผลประโยชน์ของการอัปเกรดเป็นระดับ nl (2 หรือ 3)
static func upgrade_blurb(t: int, nlv: int) -> String:
	var m: float = LV_MULT[nlv - 1]
	if t == POLE:
		return "สายใต้ดินที่ต่อจากตู้นี้ยาวขึ้นเป็น %d ช่อง (จากเดิม %d)  ·  เมืองสวยขึ้น: ความพึงพอใจ สิ่งแวดล้อม และท่องเที่ยวเพิ่มเล็กน้อย" % [CAB_RANGE[nlv - 1], CAB_RANGE[nlv - 2]]
	if t == LIFT:
		return "รถและยานวิ่งผ่านลิฟต์ได้" if nlv == 2 else "ลิฟต์ความจุสูงสุด รถ/ยานผ่านได้เต็มที่"
	if t == TELCO or t == SATSTATION:
		return "ผู้ใช้สูงสุด x%.1f  ·  ครอบคลุมไกลขึ้น x%.1f  ·  ค่าบำรุง x%.2f" % [m, LV_RADIUS[nlv - 1], LV_UPKEEP[nlv - 1]]
	if t == CELLTOWER or t == BASESTATION:
		return "ครอบคลุมไกลขึ้น x%.1f  ·  ค่าบำรุง x%.2f" % [LV_RADIUS[nlv - 1], LV_UPKEEP[nlv - 1]]
	if t == EMBASSY:
		var em_pct := int(round(22.0 * (1.0 + 0.5 * (nlv - 1))))
		return "โบนัสการค้า +%d%% ต่อหลัง  ·  ฟื้นความสัมพันธ์เร็วขึ้น  ·  ค่าบำรุง x%.2f" % [em_pct, LV_UPKEEP[nlv - 1]]
	if t == RADAR:
		var rd_pct: int = [15, 22, 30][nlv - 1]
		return "ความแม่นยำสกัดกั้น +%d%% ต่อหลัง  ·  ค่าบำรุง x%.2f" % [rd_pct, LV_UPKEEP[nlv - 1]]
	if t == SAM:
		var sm_pct: int = [18, 27, 36][nlv - 1]
		return "โอกาสสกัดกั้น +%d%% ต่อหลัง (รวมสูงสุด 92%%)  ·  ค่าบำรุง x%.2f" % [sm_pct, LV_UPKEEP[nlv - 1]]
	if t == MISSILE_BASE:
		var mc: int = [3, 5, 7][nlv - 1]
		return "เก็บจรวดได้ %d ลูก/ฐาน  ·  ผลิตจรวดเร็วขึ้น x%.1f  ·  ค่าบำรุง x%.2f" % [mc, [1.0, 1.5, 2.0][nlv - 1], LV_UPKEEP[nlv - 1]]
	if t == GOV_CENTER or t == MINISTRY or t == PM_OFFICE or t == PARLIAMENT or t == COURT:
		var lv_b: float = [1.0, 1.5, 2.0][nlv - 1]
		return "ความพึงพอใจและประสิทธิภาพภาษี x%.1f  ·  ค่าบำรุง x%.2f" % [lv_b, LV_UPKEEP[nlv - 1]]
	if t == MILITARY_CAMP:
		var cb: int = [6, 10, 14][nlv - 1]
		return "เพิ่มโอกาสสกัดกั้น +%d%%  ·  เติมจรวดตอบโต้เร็วขึ้น  ·  ค่าบำรุง x%.2f" % [cb, LV_UPKEEP[nlv - 1]]
	if t == COMMAND_HQ:
		var hb: int = [10, 15, 22][nlv - 1]
		return "เพิ่มโอกาสสกัดกั้น +%d%%  ·  เติมจรวดเร็วขึ้น x%.1f  ·  ค่าบำรุง x%.2f" % [hb, [1.5, 2.2, 3.0][nlv - 1], LV_UPKEEP[nlv - 1]]
	if t == SCHOOL or t == UNIVERSITY or t == FIRESTATION or t == WARNCENTER or t == PARK or t == LANDFILL or t == WASTEWATER:
		return "ครอบคลุมไกลขึ้น x%.1f  ·  ค่าบำรุง x%.2f" % [LV_RADIUS[nlv - 1], LV_UPKEEP[nlv - 1]]
	return "ผลผลิต/ความจุ/รายได้ x%.1f  ·  ค่าบำรุง x%.2f  ·  หน้าตาเปลี่ยน" % [m, LV_UPKEEP[nlv - 1]]
