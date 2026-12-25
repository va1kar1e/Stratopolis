extends RefCounted

## ระบบสลับภาษา ไทย / English (ค่าเริ่มต้น: English)
## บันทึกลง user://lang.cfg เพื่อให้คงค่าเดิมทุกครั้งที่เปิดเกม

const CFG_PATH := "user://lang.cfg"

static var _lang: String = "en"
static var _loaded: bool = false

static func load_cfg() -> void:
	if _loaded:
		return
	_loaded = true
	_lang = "en"
	var f := FileAccess.open(CFG_PATH, FileAccess.READ)
	if f:
		var v := f.get_as_text().strip_edges().to_lower()
		f.close()
		if v == "th" or v == "en":
			_lang = v

static func save_cfg() -> void:
	var f := FileAccess.open(CFG_PATH, FileAccess.WRITE)
	if f:
		f.store_string(_lang)
		f.close()

static func current() -> String:
	if not _loaded:
		load_cfg()
	return _lang

static func is_th() -> bool:
	return current() == "th"

static func set_lang(code: String) -> void:
	_loaded = true
	_lang = "th" if code.to_lower() == "th" else "en"
	save_cfg()

static func toggle() -> String:
	set_lang("en" if is_th() else "th")
	return _lang

static func t(en: String, th: String) -> String:
	return th if is_th() else en

static func toggle_label() -> String:
	return "ภาษา: ไทย (กดเปลี่ยน EN)" if is_th() else "Language: EN (Switch to ไทย)"

const LAYER_EN := {
	0: "Underground",
	1: "Ground",
	2: "Water",
	3: "Underwater",
	4: "Moon",
	5: "Atmosphere",
}
const LAYER_TH := {
	0: "ใต้ดิน",
	1: "พื้นดิน",
	2: "พื้นน้ำ",
	3: "ใต้น้ำ",
	4: "ดวงจันทร์",
	5: "บรรยากาศ",
}

static func layer_name(k: int) -> String:
	if is_th():
		return str(LAYER_TH.get(k, "พื้นดิน"))
	return str(LAYER_EN.get(k, "Ground"))

const CAT_MAP := {
	"ก่อสร้าง": "Build",
	"ที่อยู่อาศัย": "Housing",
	"ร้านค้า": "Shops",
	"ท่องเที่ยว": "Tourism",
	"สาธารณูปโภค": "Utilities",
	"สิ่งแวดล้อม": "Environment",
	"ขนส่ง": "Transit",
	"บริการ": "Services",
	"ราชการ": "Civic",
	"ผลิต/ค้าขาย": "Trade",
	"การทูต/ทหาร": "Diplo/Mil",
	"ที่พัก": "Housing",
	"เศรษฐกิจ": "Economy",
	"สังคม": "Society",
	"คมนาคม": "Transit",
	"ป้องกัน": "Defense",
	"พิเศษ": "Special",
	"ตกแต่ง": "Decor",
	"เครื่องมือ": "Tools",
	"ถนน": "Roads",
	"ไฟ": "Power",
	"น้ำ": "Water",
	"ขยะ": "Waste",
	"สื่อสาร": "Comms",
	"การเกษตร": "Agri",
	"อุตสาหกรรม": "Industry",
	"พาณิชย์": "Commerce",
	"บันเทิง": "Leisure",
	"พลังงาน": "Power",
	"การศึกษา": "Education",
	"สุขภาพ": "Health",
	"ความปลอดภัย": "Safety",
	"ธรรมชาติ": "Nature",
	"อวกาศ": "Space",
}

static func cat_name(th_name: String) -> String:
	if is_th():
		return th_name
	return str(CAT_MAP.get(th_name, th_name))

const BLDG_EN := {
	66: "Radar Station",
	67: "SAM Defense",
	68: "Missile Base",
	69: "Trade Embassy",
	70: "Gov. Center",
	71: "Ministry",
	72: "PM Office",
	73: "Military Camp",
	74: "Parliament",
	75: "Court of Justice",
	76: "Command HQ",
	77: "Car Gate",
}

const BLDG_TH := {
	66: "สถานีเรดาห์",
	67: "ระบบสกัดกั้น SAM",
	68: "ฐานยิงจรวดตอบโต้",
	69: "สถานทูตการค้า",
	70: "ศูนย์ราชการ",
	71: "กระทรวง",
	72: "สำนักนายกรัฐมนตรี",
	73: "ค่ายทหาร",
	74: "รัฐสภา",
	75: "ศาลยุติธรรม",
	76: "กองบัญชาการป้องกัน",
	77: "ประตูรถโดม",
}

const BLDG_NAME_EN := {
	"ถนน": "Road",
	"ถนนลูกรัง": "Dirt Road",
	"ทางโค้ง": "Curved Road",
	"ทางหลวง": "Highway",
	"ทางด่วน": "Expressway",
	"บ้าน": "House",
	"ร้านค้า": "Shop",
	"โรงไฟฟ้า": "Power Plant",
	"ปั๊มน้ำ": "Water Pump",
	"ที่ฝังกลบ": "Landfill",
	"ตู้ไฟ/สื่อสาร": "Power/Comm Box",
	"ท่อน้ำ": "Water Pipe",
	"ท่อน้ำเสีย": "Sewer Pipe",
	"ลิฟต์": "Lift",
	"สถานี": "Station",
	"ราง": "Track",
	"โรงไม้": "Lumber Mill",
	"ท่าประมง": "Fishery",
	"เหมืองแร่": "Mine",
	"โซลาร์เซลล์": "Solar Panel",
	"บำบัดน้ำเสีย": "Wastewater",
	"สวน": "Park",
	"ปลูกต้นไม้": "Plant Tree",
	"สถานีแม่เหล็ก": "Maglev Station",
	"รางแม่เหล็ก": "Maglev Track",
	"ฟาร์มปศุสัตว์": "Livestock Farm",
	"ศูนย์ส่งออก": "Export Hub",
	"กังหันลม": "Wind Turbine",
	"เก็บน้ำจากเมฆ": "Cloud Collector",
	"รีไซเคิล": "Recycling",
	"คอนโดจรวด": "Sky Condo",
	"สกายมอลล์": "Sky Mall",
	"โรงแรมฟ้า": "Sky Hotel",
	"ท่าเรือ": "Seaport",
	"ลานจอด ฮ": "Helipad",
	"ลานเครื่องบิน": "Airfield",
	"ท่าอากาศยาน": "Airport",
	"ความร้อนใต้พิภพ": "Geothermal",
	"ที่พักใต้ดิน": "Bunker Home",
	"โดมใต้น้ำ": "Sea Dome",
	"กังหันน้ำ": "Tidal Turbine",
	"ฟาร์มทะเล": "Sea Farm",
	"กลั่นน้ำทะเล": "Desalination",
	"แท่นน้ำมัน": "Oil Rig",
	"แท่นก๊าซ": "Gas Rig",
	"ประมงทะเล": "Deep Fishery",
	"สถานีดับเพลิง": "Fire Station",
	"โรงเรียน": "School",
	"โมดูลสื่อสาร": "Comm Module",
	"สายไฟใต้ดิน": "Power Cable",
	"สายสื่อสารใต้ดิน": "Fiber Cable",
	"เสาสัญญาณ": "Cell Tower",
	"สถานีรับส่งสัญญาณ": "Base Station",
	"บริษัทโทรศัพท์": "Telco HQ",
	"สถานีดาวเทียม": "Sat Station",
	"มหาวิทยาลัย": "University",
	"ศูนย์เตือนภัย": "Warning Center",
	"สถานีเรดาห์": "Radar Station",
	"แบตเตอรี่สกัดกั้น": "SAM Battery",
	"ฐานจรวดตอบโต้": "Missile Base",
	"สถานทูตการค้า": "Trade Embassy",
	"ศูนย์ราชการ": "Gov. Center",
	"กระทรวง": "Ministry",
	"สำนักนายกรัฐมนตรี": "PM Office",
	"ค่ายทหาร": "Military Camp",
	"รัฐสภา": "Parliament",
	"ศาลยุติธรรม": "Court of Justice",
	"กองบัญชาการป้องกัน": "Command HQ",
	"โมดูลที่พักจันทร์": "Moon Habitat",
	"แผงโซลาร์อวกาศ": "Space Solar",
	"โรงน้ำแข็งจันทร์": "Ice Plant",
	"เหมืองแร่หายาก": "Rare Ore Mine",
	"ฐานปล่อยจรวด": "Launch Pad",
	"รีสอร์ทชายหาด": "Beach Resort",
	"รีสอร์ทสกีภูเขา": "Ski Resort",
	"เขื่อนไฟฟ้า": "Hydro Dam",
	"ถ้ำคริสตัล": "Crystal Cave",
	"พิพิธภัณฑ์สัตว์น้ำ": "Aquarium",
	"หอดูดาวอวกาศ": "Observatory",
	"ท่ารับส่ง (เรือ/ยาน)": "Shuttle Port",
	"โรงถลุงแร่": "Smelter",
	"กระท่อมไม้": "Wood Cabin",
	"ทาวน์เฮาส์": "Townhouse",
	"บ้านเดี่ยว": "Detached Home",
	"วิลล่าสวน": "Garden Villa",
	"คอนโดต่ำ": "Low-Rise Condo",
	"คอนโดกลาง": "Mid-Rise Condo",
	"คอนโดสูง": "High-Rise Condo",
	"ตึกระฟ้าที่พัก": "Skyscraper Home",
	"ร้านโชห่วย": "Corner Store",
	"ร้านกาแฟ": "Cafe",
	"เบเกอรี่": "Bakery",
	"ร้านอาหาร": "Restaurant",
	"ซูเปอร์มาร์เก็ต": "Supermarket",
	"ห้างสรรพสินค้า": "Dept. Store",
	"บาร์ริมหาด": "Beach Bar",
	"ร้านเช่าเซิร์ฟบอร์ด": "Surf Shop",
	"ท่าเทียบเรือหาด": "Beach Pier",
	"วัดโบราณ": "Ancient Temple",
	"พิพิธภัณฑ์": "Museum",
	"สวนสัตว์": "Zoo",
	"สวนสนุก": "Theme Park",
	"สนามกีฬาแห่งชาติ": "National Stadium",
	"คลินิก": "Clinic",
	"สถานีตำรวจ": "Police Station",
	"ห้องสมุดเมือง": "City Library",
	"โรงพยาบาล": "Hospital",
	"สวนผักชุมชน": "Community Garden",
	"สวนสาธารณะใหญ่": "Grand Park",
	"ป่าชุมชน": "Urban Forest",
	"ออฟฟิศเล็ก": "Small Office",
	"โรงงานเบา": "Light Factory",
	"แพไม้กลางน้ำ": "Raft Home",
	"บ้านเรือลอย": "Houseboat",
	"ทาวน์เฮาส์ริมน้ำ": "Water Townhouse",
	"วิลล่าลอยน้ำ": "Floating Villa",
	"คอนโดแพลอยน้ำ": "Pontoon Condo",
	"เรสซิเดนซ์ทะเล": "Sea Residence",
	"ทาวเวอร์กลางทะเล": "Ocean Tower",
	"เมืองลอยน้ำ": "Floating City",
	"ร้านขนมริมเรือ": "Pier Snacks",
	"คาเฟ่ลอยน้ำ": "Floating Cafe",
	"แกลเลอรีท่าเรือ": "Harbor Gallery",
	"ตลาดน้ำ": "Floating Market",
	"เอาท์เล็ตท่าเรือ": "Pier Outlet",
	"ท่าชมพระอาทิตย์ตก": "Sunset Deck",
	"สะพานแก้วกลางทะเล": "Glass Sea Bridge",
	"เรือสำราญชมเมือง": "Cruise Tour",
	"สวนลอยน้ำ": "Floating Park",
	"ประภาคารสายรุ้ง": "Rainbow Lighthouse",
	"คาสิโนลอยน้ำ": "Floating Casino",
	"สปาริมทะเล": "Sea Spa",
	"คลินิกลอยน้ำ": "Floating Clinic",
	"สถานีตำรวจน้ำ": "Water Police",
	"ศูนย์ชุมชนลอยน้ำ": "Floating Hub",
	"โรงพยาบาลทะเล": "Sea Hospital",
	"แปลงสาหร่ายลอย": "Kelp Plot",
	"ป่าชายเลนลอยน้ำ": "Floating Mangrove",
	"เรือนกระจกกลางทะเล": "Sea Greenhouse",
	"ท่าเรือสินค้ากลางทะเล": "Cargo Pier",
	"ศูนย์โลจิสติกส์ทะเล": "Sea Logistics",
	"ออฟฟิศลอยน้ำ": "Floating Office",
	"ศูนย์วิจัยทะเล": "Marine Research",
	"สตาร์ทอัพริมเรือ": "Pier Startup",
	"บ้านเรือนแพคู่": "Twin Houseboat",
	"เพนต์เฮาส์ลอยน้ำ": "Water Penthouse",
	"ร้านอาหารทะเลลอยน้ำ": "Seafood Diner",
	"ห้างสรรพสินค้าลอยน้ำ": "Floating Mall",
	"สวนน้ำลอยทะเล": "Sea Waterpark",
	"คลับเรือยอร์ช": "Yacht Club",
	"ศูนย์กู้ภัยทางทะเล": "Sea Rescue",
	"แพปะการังเทียม": "Artificial Reef",
	"โรงงานน้ำทะเลลึก": "Deepwater Plant",
	"ค่ายล่าหมีขั้วโลก": "Polar Bear Hunting Camp",
	"บ้านพักนายก": "Mayor's Residence",
	"หอสังเกตการณ์": "Watchtower",
	"กำแพงเมือง": "City Wall",
	"สถานีล่าสิงโตทะเล": "Sea Lion Hunting Post",
	"สวนเพนกวิน": "Penguin Park",
	"วัดไทย": "Thai Temple",
	"ตลาดนัดไทย": "Thai Street Market",
	"ศาลหลักเมือง": "City Pillar Shrine",
	"พระปรางค์วัดอรุณ": "Temple of Dawn Prang",
	"ตลาดน้ำไทย": "Thai Floating Market",
	"พระบรมมหาราชวัง": "Grand Palace",
	"ปางช้างไทย": "Thai Elephant Sanctuary",
	"สวนสัตว์เปิด": "Open Safari Zoo",
	"สนามมวยไทย": "Muay Thai Stadium",
	"นาข้าว": "Rice Paddy",
	"สำนักงานท่าเรือ": "Port Office",
	"ห้องหลบภัย": "Shelter Room",
	"ห้องพักถ้ำ": "Cave Quarters",
	"แฟลตใต้ดิน": "Subway Flat",
	"อพาร์ตเมนต์หิน": "Stone Apt",
	"คอนโดถ้ำ": "Cavern Condo",
	"หอพักลึก": "Deep Dorm",
	"นครใต้ดินแนวตั้ง": "Vertical Vault",
	"เมกะบังเกอร์": "Mega Bunker",
	"ร้านของชำถ้ำ": "Cavern Grocer",
	"ผับใต้ดิน": "Underground Pub",
	"ตลาดมืด": "Shadow Market",
	"ร้านเครื่องมือขุด": "Mining Tools",
	"ซูเปอร์ถ้ำ": "Cave Market",
	"ห้างหินลึก": "Deep Mall",
	"บ่อน้ำพุร้อนถ้ำ": "Hot Spring Cave",
	"ห้องเก็บไวน์": "Wine Cellar",
	"พิพิธภัณฑ์ฟอสซิล": "Fossil Museum",
	"โรงละครถ้ำ": "Cave Theater",
	"สนามกีฬาใต้ดิน": "Sub-Arena",
	"สถานีกู้ภัยเหมือง": "Mine Rescue",
	"คลินิกใต้ดิน": "Sub-Clinic",
	"ศูนย์ดับเพลิงถ้ำ": "Cave Fire HQ",
	"ห้องสมุดหิน": "Stone Library",
	"โรงพยาบาลลึก": "Deep Hospital",
	"สวนเห็ดถ้ำ": "Mushroom Farm",
	"ฟาร์มไฮโดรโปนิกส์": "Hydroponics",
	"บ่อปลาในถ้ำ": "Cave Fish Pond",
	"ลานขนแร่": "Ore Yard",
	"ศูนย์ส่งออกลึก": "Deep Export",
	"สำนักงานเหมือง": "Mine Office",
	"โรงหลอมเล็ก": "Mini Foundry",
	"ห้องแล็บใต้ดิน": "Sub-Lab",
	"ศูนย์ข้อมูลลึก": "Data Vault",
	"โรงงานเครื่องจักร": "Machine Works",
	"โรงกลั่นแร่หนัก": "Heavy Refinery",
	"แคปซูลดำน้ำ": "Dive Capsule",
	"โดมเดี่ยว": "Single Dome",
	"โดมคู่": "Twin Dome",
	"ทาวน์โดมสาหร่าย": "Kelp Town Dome",
	"คอนโดปะการัง": "Coral Condo",
	"หอพักใต้ทะเลลึก": "Abyss Dorm",
	"ตึกกระจกใต้น้ำ": "Glass Sea Tower",
	"เมืองโดมลึก": "Deep Dome City",
	"ร้านปลาแห้ง": "Dried Fish Shop",
	"คาเฟ่ฟองอากาศ": "Bubble Cafe",
	"ร้านอาวุธดำน้ำ": "Dive Gear Shop",
	"ตลาดไข่มุก": "Pearl Market",
	"ซูเปอร์ซีฟู้ด": "Seafood Mart",
	"อุโมงค์ปลา": "Shark Tunnel",
	"ซากเรือจม": "Sunken Wreck",
	"ร้านอาหารใต้ทะเล": "Abyss Diner",
	"โรงละครวาฬ": "Whale Theater",
	"สวนสนุกใต้น้ำ": "Aqua Theme Park",
	"พิพิธภัณฑ์แอตแลนติส": "Atlantis Museum",
	"ศูนย์กู้ภัยใต้น้ำ": "Dive Rescue",
	"คลินิกโดม": "Dome Clinic",
	"ห้องสมุดคลื่น": "Wave Library",
	"โรงพยาบาลทะเลลึก": "Abyss Hospital",
	"สวนปะการัง": "Coral Garden",
	"ป่าสาหร่าย": "Kelp Forest",
	"เขตอนุรักษ์ทะเล": "Marine Reserve",
	"ท่าเรือดำน้ำ": "Sub Dock",
	"ศูนย์ส่งออกก้นทะเล": "Seabed Export",
	"สำนักงานใต้น้ำ": "Subsea Office",
	"ห้องแล็บชีวภาพ": "Bio Lab",
	"โรงงานไข่มุก": "Pearl Factory",
	"สถานีวิจัยทะเลลึก": "Deep Research",
	"โรงงานแปรรูปอาหารทะเล": "Seafood Plant",
	"แคปซูลจันทรา": "Lunar Capsule",
	"โมดูลคู่ใต้โดม": "Twin Dome Mod",
	"บ้านโดมเล็ก": "Mini Dome Home",
	"ทาวน์เฮาส์จันทร์": "Lunar Townhouse",
	"คอนโดโดม": "Dome Condo",
	"หอพักจันทร์สูง": "Lunar High Dorm",
	"นครใต้โดม": "Dome City",
	"มหานครจันทร์": "Lunar Metro",
	"ตู้อาหารจันทร์": "Lunar Ration Box",
	"คาเฟ่แรงโน้มถ่วงต่ำ": "Low-G Cafe",
	"ร้านอะไหล่รถสำรวจ": "Rover Parts",
	"ตลาดฮีเลียม": "Helium Market",
	"ห้างใต้โดม": "Dome Mall",
	"ศูนย์การค้าดวงจันทร์": "Lunar Plaza",
	"หอชมโลก": "Earthlook Tower",
	"สวนแรงโน้มถ่วงต่ำ": "Low-G Park",
	"โรงแรมจันทร์เสี้ยว": "Crescent Hotel",
	"สนามกีฬาแรงโน้มถ่วงต่ำ": "Low-G Arena",
	"พิพิธภัณฑ์อะพอลโล": "Apollo Museum",
	"ทัวร์หลุมอุกกาบาต": "Crater Tour",
	"ศูนย์แพทย์อวกาศ": "Space Med Hub",
	"ศูนย์กู้ภัยจันทร์": "Lunar Rescue",
	"ห้องสมุดควอนตัม": "Quantum Library",
	"โรงพยาบาลจันทร์": "Lunar Hospital",
	"ศูนย์ควบคุมภารกิจ": "Mission Control",
	"เรือนกระจกจันทร์": "Lunar Greenhouse",
	"สวนโดมเขียว": "Green Dome Park",
	"ป่าใต้โดม": "Dome Forest",
	"ระบบรีไซเคิลอากาศ": "Air Recycler",
	"ท่ายานลงจอด": "Lander Pad",
	"ศูนย์ส่งออกจันทร์": "Lunar Export",
	"ท่าจอดเรือบรรทุกแร่": "Ore Freighter Dock",
	"สำนักงานจันทร์": "Lunar Office",
	"ห้องแล็บแรงโน้มถ่วงต่ำ": "Low-G Lab",
	"โรงงานเซมิคอนดักเตอร์": "Chip Fab",
	"อู่ต่อยานอวกาศ": "Shipyard",
	"ศูนย์คอมพิวเตอร์ควอนตัม": "Quantum Center",
	"โรงงานฟิวชัน": "Fusion Plant",
	"สำนักงานใหญ่ดาราจักร": "Galactic HQ",
	"โรงแต่งแร่หายาก": "Rare Ore Plant",
	"ท่าส่งแร่หายาก": "Rare Ore Port",
	"กระท่อมเมฆ": "Cloud Cabin",
	"ฟองลอยเดี่ยว": "Float Pod",
	"ฟองลอยคู่": "Twin Float Pod",
	"บ้านบอลลูน": "Balloon Home",
	"ทาวน์เฮาส์ลอยฟ้า": "Sky Townhouse",
	"คอนโดเมฆา": "Cloud Condo",
	"หอพักหมอก": "Mist Dorm",
	"นครบนเมฆ": "Cloud City",
	"มหานครสายฟ้า": "Storm Metro",
	"ร้านน้ำค้าง": "Dew Shop",
	"คาเฟ่ลอยลม": "Breeze Cafe",
	"ตลาดบอลลูน": "Balloon Market",
	"ห้างเมฆสีรุ้ง": "Rainbow Mall",
	"พลาซ่าท้องฟ้า": "Sky Plaza",
	"ศูนย์การค้าเหนือเมฆ": "Cloud Center",
	"จุดชมพระอาทิตย์ขึ้น": "Sunrise Point",
	"สวนลอยฟ้า": "Sky Garden",
	"โรงแรมเหนือเมฆ": "Cloud Hotel",
	"สวนสนุกลอยฟ้า": "Sky Theme Park",
	"หอชมรุ้งกินน้ำ": "Rainbow Tower",
	"รีสอร์ตสายรุ้ง": "Rainbow Resort",
	"สถานีตรวจอากาศ": "Weather Station",
	"ศูนย์กู้ภัยลอยฟ้า": "Sky Rescue",
	"ห้องสมุดเมฆ": "Cloud Library",
	"โรงพยาบาลลอยฟ้า": "Sky Hospital",
	"ศูนย์ควบคุมการบิน": "Flight Control",
	"สวนเมฆ": "Cloud Park",
	"ป่าลอยฟ้า": "Sky Forest",
	"ฟาร์มหมอก": "Mist Farm",
	"ระบบกรองอากาศ": "Air Scrubber",
	"ท่าเรือเหาะ": "Airship Dock",
	"ศูนย์ส่งสินค้าลม": "Wind Cargo Hub",
	"ท่าอากาศยานเมฆ": "Cloud Airport",
	"สำนักงานเมฆ": "Cloud Office",
	"ห้องแล็บบรรยากาศ": "Atmo Lab",
	"โรงงานเมฆไฟฟ้า": "Storm Power Fab",
	"อู่ต่อเรือเหาะ": "Airship Yard",
	"ศูนย์พยากรณ์อากาศ": "Forecast Hub",
	"โรงงานฝนเทียม": "Rain Plant",
	"สำนักงานใหญ่ท้องฟ้า": "Sky HQ",
}

static func bldg_name(id: int, fallback: String) -> String:
	if is_th():
		return str(BLDG_TH.get(id, fallback))
	if BLDG_EN.has(id):
		return str(BLDG_EN[id])
	return str(BLDG_NAME_EN.get(fallback, fallback))

static func bldg_desc_extra(id: int) -> String:
	if is_th():
		match id:
			70: return "เพิ่มความพึงพอใจและประสิทธิภาพจัดเก็บภาษี"
			71: return "เพิ่มรายได้ภาษีและการบริหารเมืองทุกโซน"
			72: return "ศูนย์บริหารสูงสุด เพิ่มความมั่นใจและภาษีรวม"
			73: return "เพิ่มพลังป้องกันและป้องปราม (ตั้งรับเท่านั้น)"
			74: return "เพิ่มความพึงพอใจและเสถียรภาพการเมือง"
			75: return "ลดความไม่สงบ เพิ่มความเชื่อมั่นและรายได้"
			76: return "เพิ่มแม่นยำสกัดกั้น รีฟิลจรวด และพลังป้องปราม"
		return ""
	match id:
		70: return "Boosts citizen satisfaction & tax collection"
		71: return "Boosts tax revenue & civic efficiency"
		72: return "Apex admin hub: strong satisfaction & tax bonus"
		73: return "Adds defense & deterrence (defensive only)"
		74: return "Boosts satisfaction & civic stability"
		75: return "Improves trust, satisfaction & revenue"
		76: return "Boosts intercept accuracy, missile refill & deterrence"
	return ""
