# Stratopolis – บันทึกส่งต่อ (ย้ายไปทำต่อบน Mac)

โปรเจกต์: เกมบริหารเมือง/แซนด์บ็อกซ์ low-poly บน Android, Godot 4.8 (GDScript) ชื่อ **Stratopolis – นครหกชั้น**, package `com.siwanonts.stratopolis`

## เตรียมเครื่อง Mac
1. ติดตั้ง Godot 4.8 (stable) และ Export Templates 4.8 สำหรับ Android, JDK 17, Android SDK (platform-tools + build-tools) แล้วตั้ง path ใน Godot (Editor Settings → Export → Android)
2. `git clone git@github.com:va1kar1e/Stratopolis.git` แล้วเปิดโฟลเดอร์ด้วย Godot
3. **keystore** (`siwanonts.keystore`) ไม่อยู่ใน git ต้องคัดลอกมาเอง รหัสผ่านอยู่ใน 1Password (ห้ามเขียนลงไฟล์โปรเจกต์)
4. ส่งออก APK เซ็นแล้วผ่านตัวแปรสภาพแวดล้อม (ไม่ต้องแก้ export_presets.cfg):
   - `GODOT_ANDROID_KEYSTORE_RELEASE_PATH` = path ของ keystore
   - `GODOT_ANDROID_KEYSTORE_RELEASE_USER` = `siwanonts`
   - `GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD` = รหัสจาก 1Password
   - `godot --headless --path . --export-release "Android" build/stratopolis-release.apk`
5. ติดตั้ง: `adb connect <ip:port>` (จับคู่ Wi-Fi ด้วย `adb pair`) แล้ว `adb install -r build/stratopolis-release.apk`
   เปิดแอป: `adb shell am start --user 0 -n com.siwanonts.stratopolis/com.godot.game.GodotAppLauncher`
   ต้องใช้ APK เซ็นด้วย keystore เดียวกันเสมอ ไม่งั้นติดตั้งทับไม่ได้ (ต้องถอนก่อน เซฟจะหาย)

## โครงสร้างโค้ด (scripts/)
- `defs.gd` ค่าคงที่ ชนิดอาคาร ราคา ปลดล็อก เควสต์ (473+ ข้อ) · `catalog.gd` แคตตาล็อกอาคาร id 100+ (ต่อท้ายเท่านั้น ห้ามแทรก/เปลี่ยนลำดับ ไม่งั้นเซฟพัง)
- `city.gd` โมเดลเมือง/จำลอง (กริด 96x96 x 6 ชั้น) เซฟ/โหลด (SAVE_VERSION 8 รองรับเซฟเก่า) · `lowpoly.gd` สร้างเมช · `main.gd` ฉาก UI กล้อง ยานพาหนะ · `bendmat.gd` เชเดอร์พื้นโค้ง · `sfx.gd` เสียงสังเคราะห์
- ID เครื่องมือพิเศษ: PAN 9000, BULLDOZE 9001, PLANT 9002, UPGRADE 9003, FIBER 9004, WIRE 9005, COMMWIRE 9006, SEWER 9007
- ชั้น: 0 ใต้ดิน, 1 พื้นดิน, 2 พื้นน้ำ, 3 ใต้น้ำ, 4 ดวงจันทร์ (โดมกลาง), 5 ชั้นบรรยากาศ
- ท่อน้ำ/ท่อน้ำเสีย/ราง เป็นชั้นข้อมูลใต้ผิว (`pipe`/`sewer`/`rail` ใน city.gd) ไม่ใช่อาคาร · สายใต้ดินอยู่ใน `city.wires` · โมดูลสื่อสาร = `fiber[]` บนตู้

## Progress (อัปเดตล่าสุด 24 ธ.ค. 2026)
- **Commit โค้ดล่าสุดบน `main`:** `25a9feb` (ไฟแดง, คนเดินบนทางเท้า, เรือ/เทศกาลไทย, ruins MultiMesh, ตัววัด FPS) · push แล้ว
- **งานใน `25a9feb` (commit แล้ว):**
  - **ถนน, ไฟแดง & โหมดเดินชม (`Stroll`):**
    - แก้จุดเกิด `_enter_tpv()` ให้เกิดบนช่องถนนรอบบ้านพักนายก/สำนักนายก และแก้ `stuck` collision; ปรับ `_ped_scale()` ลงให้สมส่วนกับบ้าน/รถ (`0.72` ชั้นพื้นดิน)
    - คนเดินเดินบนทางเท้าเท่านั้น (`_build_ped_pts`), ข้ามถนนเฉพาะทางม้าลายที่ทางแยก (`_is_crosswalk`), ไม่เดินบนทางหลวง/ทางด่วน/ถนนที่ไม่มีอาคาร (`_road_has_bldg`)
    - เพิ่มเสาไฟแดง 3 สีที่ทางแยก (`lowpoly.gd`) + ระบบไฟแดงจริงรอบละ 10 วินาที (`sig_ns`) ให้รถและคนรอสัญญาณไฟ และรถบีบแตร (`Sfx.car_horn()`) เมื่อเบรกให้ผู้เล่น
  - **โซนโลกล่มสลาย (`apocalypse`):** ซอมบี้เดินเร็วขึ้น `1.55×` ตอนกลางคืน, นับยอด `reclaimed_n` พร้อมเควสต์ `กู้ซาก 10 / 30 / 60` (`QUEST_VER := 19`)
  - **ธีมไทยเพิ่มเติม:** เรือหางยาว (`LP.longtail_boat`), เรือด่วนเจ้าพระยา (`LP.river_ferry`), ปุ่มจัดงานเทศกาลเอง (`สงกรานต์ / ลอยกระทง / งานวัด`) เมื่อแตะ `วัดไทย` หรือ `ศาลหลักเมือง`
  - **ตัวเลือกเซฟทดสอบหน้าเมนู:** List Box (`test_pick`) 5 เคส → `สร้าง → ช่อง 5` (แก้เซฟทดสอบช่อง 5 ให้ปลดล็อกเทคโนโลยีและวาง `SATSTATION` + `FIBER` + `T_WATER` ครบจน `active=1`, `peds` เกิดทันที)
  - **Optimize เฟส 4:** ยุบ `ruin_nodes` เป็น `ruin_mmi` (`MultiMeshInstance3D` 1 draw call) และเพิ่มตัววัด `FPS / Draw Calls` (`perf_lbl`, เปิดในตั้งค่าหรือกด `F3`)

## Progress (ก่อนหน้า — commit `0807769` และ `aeaa4b1` บน `main`)
- **ตั้งค่าจอเริ่มต้น Z Fold 8 Ultra (`project.godot`):**
  - เปลี่ยน default viewport เป็นสัดส่วน **9:10** ตามจอในตอนกางแนวตั้ง (`2256×2504`): `viewport_width=900`, `viewport_height=1000`, `window_width_override=720`, `window_height_override=800` (คง `canvas_items`, `expand`, `orientation=6`)
- **หน้าเมนูหลัก Responsive (`scripts/main.gd`):**
  - เพิ่ม `_layout_menu()`, `menu_outer`, `menu_split` (`BoxContainer`), `menu_gpanel` แทน `CenterContainer` + `HBoxContainer` แบบขนาดตายตัว
  - ปรับสเกลอัตโนมัติ (`0.55×`–`1.65×`) ให้พอดีจอ `94%×92%` คมชัดบนจอแนวนอน จอกาง `9:10` และจอนอกแนวตั้ง
  - เมื่อจอสูงกว่ากว้างเกิน `1.15×` (เช่นจอนอก `21:9` / มือถือแนวตั้ง) จะสลับเรียงแนวตั้งอัตโนมัติ (กล่องลูกโลกบน + กล่องชื่อเกม/ช่องเซฟล่าง กว้าง `560px`) พร้อม `queue_sort()` + `call_deferred("_layout_menu")` กันขนาดเพี้ยนเฟรมแรก
  - นำ `menu_root` ออกจาก `_apply_modal_fonts()` เพื่อไม่ให้การคูณฟอนต์ `1.24×` ชนกับการปรับสเกล
- **สวิตช์เปลี่ยนภาษาแบบ Segmented Pill (`scripts/main.gd`):**
  - แทนที่ `OptionButton` (`lang_btn_menu`, `lang_btn_page`) ด้วยสวิตช์ `English | ไทย` (`_make_lang_switch()`, `_sync_lang_switches()`) โทน dark-slate/gold และแก้ parse error `Lang.lang` → `Lang.is_th() != (code == "th")`
- **ออกแบบหน้าการทูต, งบประมาณ/ภาษี และแท็บ Gameplay ใหม่ (`scripts/main.gd`):**
  - การทูต (`_build_diplo` / `_refresh_diplo`): การ์ด dark-slate แถบสีสถานะด้านซ้าย, ส่วนหัว 2 บรรทัด + pill badge, ปุ่มแอ็กชัน 2×2, แถว KPI สรุป 2 แถว (`diplo_kpis`: รายได้การค้า/สถานทูต/เรดาห์ และ SAM/จรวดตอบโต้) + แบนเนอร์นโยบายป้องกัน (`diplo_sum`)
  - งบประมาณ/ภาษี (`_build_budget` / `_refresh_budget`): จัดแบบ card dashboard อ่านง่าย แบ่ง section ชัดเจน
  - ตั้งค่าแท็บ Gameplay: จัดกริด 2 คอลัมน์
- **แก้บั๊กจำลองการโจมตีค้าง/ยกเลิกไม่ได้ (`scripts/city.gd`, `scripts/main.gd`):**
  - เพิ่ม `diplo_reset_war(nid := "kronos")` ใน `city.gd` และเปลี่ยนปุ่ม `จำลองการโจมตี (โครนอส)` เป็น toggle สลับเป็น `ยกเลิกจำลอง / หยุดสงคราม`
  - `_clear_hazards()` เคลียร์ `pending`, `flash_a`, `flash.color`, `shake_t`, เรียก `_update_cam()` และ `.stop()` เสียง SFX (`alarm`, `quake`, `missile`, `radar`, `intercept`)
  - `_new_game()` รีเซ็ต `sim_paused`, `sim_speed`, `_sync_time_btns()`, `quest_open` และปิด modal ทั้งหมด · แยก decay ของ `flash_a`/`shake_t` ออกจาก `sim_paused` (ใช้ real `delta`)
- **ประตูรถโดมบนดวงจันทร์ (`CAR_GATE` ID 77) (`scripts/defs.gd`, `scripts/city.gd`, `scripts/lowpoly.gd`, `scripts/lang.gd`, `scripts/main.gd`):**
  - เพิ่ม `Defs.CAR_GATE := 77` (`"ประตูรถโดม"` / `"Car Gate"`, ชั้นดวงจันทร์ 4, หมวด `"ขนส่ง"`)
  - เพิ่ม `_is_dome_rim(i)` และ `_has_car_gate()`: บังคับวาง `CAR_GATE` บนขอบโดมเท่านั้น, ห้ามถนนธรรมดาตัดขอบโดม, และต้องสร้าง `CAR_GATE` ก่อนถึงสร้างอาคาร/ถนนนอกโดมได้
  - เพิ่มเมช airlock แนวไซไฟใน `lowpoly.gd` (หมุนตามแนวถนนอัตโนมัติ)
- **ปุ่มเซฟทดสอบโซนดวงจันทร์ (`scripts/main.gd`):**
  - เพิ่ม `_create_moon_test_save(slot := 5)` และปุ่ม `เซฟทดสอบ: ดวงจันทร์ → ช่อง 5` ข้างปุ่มเซฟทดสอบการทูต (เขียนลง **Slot 5 เท่านั้น** ไม่แตะ Slot 1)
- **ใต้ผิวและโมเดล 3D (`scripts/city.gd`, `scripts/main.gd`, `scripts/lowpoly.gd`):**
  - เชื่อมสาย/ท่อ 4 ทิศอัตโนมัติ (`_wire_cell_map`, `_is_pipe_junction`) และบล็อกการสร้างทับจุดแยกท่อ/ตู้
  - ปิดโหมดใต้ผิวบนชั้นใต้น้ำ (3) และบรรยากาศ (5) (`_has_sub_layer`), เพิ่ม ghost footprint (`_sync_sub_ghosts`)
  - เพิ่มรายละเอียดโมเดล 3D ชั้นบรรยากาศ (hover pods/blades/thrusters) และดวงจันทร์ (regolith pad, lander struts, dome roofs, airlocks, neon canopies)
- **อัปเดตรอบล่าสุด (22 ธ.ค. 2026):**
  - **ดวงจันทร์ (`SHUTTLEPORT`):** บังคับสร้าง `SHUTTLEPORT` นอกโดมเท่านั้น (`OPEN_ONLY`) และย้ายตำแหน่งในเซฟทดสอบดวงจันทร์ (ช่อง 5) ออกนอกโดม
  - **ยานบิน & รถบนถนนหลากหลายขึ้น:** เพิ่มยานบิน (`private`, `cargo`, `heavy_cargo`, `military`, `fighter`, `f22`, `f16`, `helicopter`, `airplane`) และรถบนถนน (`taxi`, `suv`, `sports`, `van`, `semi`, `police`, `firetruck`, `armored`, `tuktuk`, `songthaew`) ผ่าน `MultiMeshInstance3D`
  - **สัตว์ขั้วโลก (`arctic`):** เพิ่มเพนกวินและหมีขั้วโลกเดินสุ่มในโซน `arctic` (`penguin_mmi`, `bear_mmi`)
  - **โหมดนายกเมือง (Third-Person View):** เพิ่ม `MAYOR_HOUSE` (บ้านพักนายก ID 78) และปุ่ม `🚶 นายก` สำหรับเดิน/ขับรถ/บินชมเมือง + โต้ตอบบ้านพักนายก/สำนักนายก/ลิฟต์ (Virtual Joystick + คีย์บอร์ด)
  - **ธุรกิจและทรัพยากร:** ทรัพยากรไม่หมด (`OILRIG`/`GASRIG`) มีลิมิตต่อวัน (`DAY_LEN / TICK_SECONDS = 50 รอบ`) อัปเกรดเพิ่มกำลังผลิตได้; เพิ่ม `ค่ายล่าหมีขั้วโลก`, `สถานีล่าสิงโตทะเล`, `สวนสัตว์เปิด`, `สวนเพนกวิน`
  - **ธีมไทย:** เพิ่ม `วัดไทย`, `ตลาดนัดไทย`, `ศาลหลักเมือง`, `พระปรางค์วัดอรุณ`, `ตลาดน้ำไทย`, `พระบรมมหาราชวัง`, `ปางช้างไทย`, `สนามมวยไทย`, `นาข้าว`, พระสงฆ์เดินรวมกับผู้คน (`LP.monk()`), เหตุการณ์สุ่มไทย (`songkran`, `loykrathong`, `templefair`, `tuktuk_rally`), และอัปเดต `QUEST_VER := 18`
- **เก็บกวาด & แก้บั๊กย้ายเซฟ (`scripts/city.gd`, `scripts/defs.gd`, `scripts/main.gd`, `README.md`):**
  - แก้ `migration_note` ใน `City.load_from()` ไม่ให้ถูกรีเซ็ตทับหลัง `_migrate_cabinets()` และเพิ่มข้อความแจ้งเตือนเรื่องท่อน้ำเสียใหม่เมื่อโหลดเซฟเก่า (< v8) ที่มีโรงบำบัดน้ำเสียแต่ยังไม่มี `sewer`
  - ล้างข้อความแจ้งเตือน/คอมเมนต์เก่าที่ยังพูดถึงเสาไฟ/Fiber ให้เป็นระบบตู้ไฟและสายสื่อสารใต้ดิน (`city.gd`, `defs.gd`, `main.gd`, `README.md`)

## Progress (ก่อนหน้า — commit `be4418d` และ `54d7acd` บน `main`)
ทำแล้ว (commit `54d7acd` บน `main` · push แล้ว):
- ระบบเสียง (`9cd5bf8`), แก้แครชเสียงจิ้งหรีดลูป 2 วินาที (`8cefdc6`), ไอคอนโปรเจกต์ `icon.svg` (`2f0340a`)
- อาคารราชการ/ทหาร (ID < 100), ปุ่มเซฟทดสอบ (Slot 5 เท่านั้น), ปุ่มควบคุมเวลา, ระบบภาษา EN/TH (`d1aba1c`)
- **รองรับจอพับ/แนวตั้ง (Z Fold 8 Ultra):** เปลี่ยน `window/handheld/orientation=6` (`SENSOR`) ใน `project.godot` · เพิ่ม `_relayout_ui()` รองรับโหมด `narrow` (`ui_h > ui_w or ui_w < 1080`) · ปรับ `_apply_safe_area()` รองรับ Android/iOS และกำหนดขอบบนขั้นต่ำ `44.0`
- **ออกแบบ HUD ใหม่ (สไตล์ dark-slate/gold/cyan ตาม `ui_helpers.gd`):**
  - แยกแถบเวลา (`time_wrap`) ไปอยู่มุมขวาบนข้างปุ่ม `[≡]` เมนู
  - กล่อง `status_panel` ปรับเป็น `6` คอลัมน์ (จอกว้าง) / `4` คอลัมน์ (จอแคบ)
  - กล่อง `tracker_panel` ย่อได้พร้อมปุ่ม `วิธีทำ ▾ / ซ่อนวิธี ▴` และแก้ปัญหาซ้อนทับกับ `status_panel` ในโหมดแนวตั้งแล้ว
  - ขวาบนรวมปุ่ม `[≡]` / `[พื้นดิน ▾]` (ลิ้นชักเลือกชั้น) / `[ใต้ผิว]`
  - แถบล่างย้าย `[🔨 ก่อสร้าง]` (`cat_toggle_btn`) มาซ้ายล่างพร้อมลิ้นชักหมวดหมู่ `cat_drawer` (มีปุ่ม `รื้อสิ่งปลูกสร้าง` อยู่ข้างใน) และย้าย `[🔍 เลื่อนดู]` (`pan_b`) ไปขวาล่างสุด (ไอคอนแว่นขยาย) · ซ่อนแถบเครื่องมือ `tool_sc` จนกว่าจะเปิดก่อสร้าง
- **หน้าต่างสถานะสิ่งปลูกสร้าง (`bstat_root`):** คลิกอาคารใดๆ เปิด modal ดูค่าสถานะพร้อมปุ่มอัปเกรดข้างใน (ถอดปุ่ม Upgrade/Bulldoze เดี่ยวๆ ออกจากแถบล่าง) · แก้ parse error ที่เกิดจาก `elif` ตกค้างใน `_describe(c)` แล้ว
- **ปรับขนาดฟอนต์และกรอบสำหรับจอพับ/แนวตั้ง:**
  - ขยายฟอนต์ HUD ทั้งหมดในโหมด `narrow` และเพิ่ม `_scale_fonts_in()` / `_apply_modal_fonts()` (คูณ `1.24`, ขั้นต่ำ `17px`) ให้หน้า Quest, City Details, Budget, Diplomacy, เมนู, และ Building Stat
  - ขยายกรอบปุ่มสิ่งปลูกสร้างและปุ่มก่อสร้างจาก `142×124` เป็น `142×138` (จอกว้าง) / `150×154` (จอแคบ)
- **เมนูหน้าแรกและตั้งค่า:**
  - เอาชื่อเกมภาษาไทย (`sub`) ออกจากเมนูหน้าแรก (`Six-Layer City Builder` เฉพาะตอนภาษาอังกฤษ)
  - เปลี่ยนปุ่มสลับภาษาทั้งในเมนูหน้าแรก (`lang_btn_menu`) และหน้าตั้งค่า (`lang_btn_page`) เป็น `OptionButton` แบบรายการเลือก (`English` / `ไทย`) ซิงก์กับ `Lang.set_lang(...)` และ `_apply_lang()`

แก้ไขเพิ่มเติมหลัง commit `54d7acd` (commit แล้วใน `be4418d`):
- **แก้แล็กและเลื่อนไม่ได้ในหน้า Quest / City Stat / Building Stat (`scripts/main.gd`, `scripts/ui_helpers.gd`):**
  - แชร์ `StyleBoxFlat` ใน `_fill_quests()` (6 ชิ้น) แทนการสร้างใหม่ ~1,500 ชิ้นต่อรอบ
  - เพิ่ม guard ใน `_scale_fonts_in()` (`cur_fs != target_fs`), แคช `_last_modal_font_scale` ให้ `_apply_modal_fonts()` อัปเดตเฉพาะ modal ที่แสดงอยู่ และลดการวนปรับฟอนต์ซ้ำใน `_open_quests()` / `_refresh_bldg_stat()`
  - ปลดล็อก `custom_minimum_size` ของ `ScrollContainer` / `inner` / `diplo_list` / ปุ่มปิดจากค่าคงที่ (`920`/`905`/`880`/`860`/`175`) เป็น `0` พร้อม `SIZE_EXPAND_FILL`
  - เพิ่ม `_set_scroll_passthrough()` ตั้ง `MOUSE_FILTER_IGNORE` ให้ `Label`/`ProgressBar`/`ColorRect`/`TextureRect` และ `MOUSE_FILTER_PASS` ให้ `PanelContainer`/container ทั่วไป เพื่อไม่ให้การ์ดกลืน event ล้อเมาส์/นิ้วลาก (เรียกใช้ใน `detail_root`, `quest_list`, `bstat_root`) พร้อมตั้ง `vertical_scroll_mode = SCROLL_MODE_AUTO` และ `follow_focus = false`
  - ป้องกัน `UIH.set_bar_color()` แก้ `StyleBoxFlat.bg_color` ซ้ำทุก 0.5 วินาทีเมื่อสีเท่าเดิม
- **แก้ปุ่มด้านล่างทั้งหมดตกขอบ (`scripts/main.gd`):** เพิ่มตัวแปร `tool_bar`, ยก `offset_bottom` เป็น `-16.0` และผูก `tool_bar.offset_top` / `cat_drawer.offset_bottom` กับความสูงปุ่มอัตโนมัติใน `_relayout_ui()` (`138px` แนวนอน / `154px` แนวตั้ง)

ทำแล้วก่อนหน้าและตรวจบน Samsung SM-F976B (debug build) กับ headless:
- โหมดใต้ผิว: ตารางขาวโปร่งใส เห็นสถานี ราง สายไฟ สายสื่อสาร ท่อน้ำ ท่อน้ำเสีย (แยกเลนสี) · ราง/ท่อ/ขบวนรถไฟใต้ผิวซ่อนนอกโหมดนี้
- ระบบตู้ + สายไฟ/สายสื่อสารแยกกัน (แนวตรง, ระยะ 8/14/20, โรงไฟฟ้า/โรงสื่อสารเป็นปลายสายได้ 20 ช่อง) · ท่อน้ำ/ท่อน้ำเสียแสดงเส้นต่อเนื่อง + จุดที่ปลาย/มุม/แยก
- ท่อน้ำเสียจริง (โรงบำบัดต้องมีท่อต่อ) · ปั๊มน้ำ/โรงบำบัดต้องติดผืนน้ำ · รางไม่ทับท่อ/สาย
- บทสอนครอบคลุมอัปเกรด เสาสัญญาณ บริษัทโทรศัพท์ ผู้ใช้บริการ สายใต้ดิน ท่อน้ำเสีย (QUEST_VER 16) · ค่าบริการโทรศัพท์ TELCO_FEE 0.75
- แถบยืนยันตัดบรรทัดไม่หลุดจอ · ตั้งค่าเครื่อง Mac ครบ (ดูหัวข้อล่าง)

## สิ่งที่เหลือ (TODO)
ต้องทดสอบรอบล่าสุด (ยังไม่ได้ยืนยันบนเครื่องจริง):
- รัน `godot` บน Mac เช็ก:
  - หน้าเมนูหลักทั้งแนวตั้ง `9:10` (ค่าเริ่มต้น), จอนอก `21:9` (เรียงบน-ล่าง), และจอแนวนอน `16:9` (ขยายพอดีจอ)
  - สวิตช์ภาษา `English | ไทย` ทั้งหน้าเมนูแรกและหน้าตั้งค่า
  - หน้าการทูต (การ์ด + KPI 2 แถว + toggle `จำลองการโจมตี` / `ยกเลิกจำลอง`), หน้า งบประมาณ/ภาษี, แท็บ Gameplay 2 คอลัมน์
  - ปุ่ม `เซฟทดสอบ: ดวงจันทร์ → ช่อง 5` และกฎ `ประตูรถโดม` (`CAR_GATE`) บนขอบโดมดวงจันทร์
- ส่งออก APK ทดสอบบน Samsung Z Fold 8 Ultra (จอนอก, จอกางแนวตั้ง `9:10`, และแนวนอน)
- ไฟแดง/คนข้ามทางม้าลาย, โหมดเดินชม, เรือและเทศกาลไทย, เซฟทดสอบ 5 เคส, ตัววัด FPS (ของใน `25a9feb`)

ต้องเล่นบนเครื่องจริง:
- ลากสายด้วยนิ้วจริง (สายไฟ สายสื่อสาร ท่อน้ำเสีย สายจากโรงไฟฟ้า/โรงสื่อสาร) และเช็กข้อความแจ้งผิดพลาด
- อัปเกรดตู้ระดับ 2/3 ดูระยะสาย 14/20
- โหลดเซฟเก่า v7 (ช่อง 1) ดูการแปลงเสาไฟเป็นตู้ (อาจมีสายหักมุมค้าง เพราะกฎ "สายต้องตรง" ไม่ตรวจย้อนหลัง)
- ลากรางรถไฟแล้วดูว่าไม่ทับท่อ/สาย · ดูขบวนรถไฟโผล่เฉพาะที่สถานี
- วัดความลื่นบนมือถือกับเมืองใหญ่ (ระบบเส้นท่อ/สายหลายเลนอาจหนักขึ้น)
- บาลานซ์ค่าบริการโทรศัพท์ช่วงต้นเกมจากการเล่นจริง (ตอนนี้ประเมินจากสูตรเท่านั้น)
งานเก็บกวาด:
- อัปเดต Mi 10 และ Pixel 9a ที่ยังเป็นรุ่นเก่า
- รุ่นบนเครื่อง Samsung เป็น debug (Bitdefender ติดป้าย PUA) ส่ง release ด้วย `tools/release_install.sh` (ต้องถอนรุ่น debug ก่อน เซฟหาย)
- ชุดทดสอบเก่าบางตัวขึ้นกับสุ่มแมพ (วางบนน้ำแล้วล้ม) ให้ตั้งพิกัดใหม่เมื่อใช้ซ้ำ
- หมายเหตุ: คำเตือน `UNSUPPORTED (log once): POSSIBLE ISSUE: unit 0 GLD_TEXTURE_INDEX_2D is unloadable...` บน macOS OpenGL/Metal ตอนสลับ Graphic เป็น driver warning ที่ไม่กระทบการทำงาน

## สถานะเครื่อง Mac (ติดตั้งแล้ว ใช้ได้ทุกโปรเจกต์/ทุกเซสชัน)
- Godot 4.8 (`/opt/homebrew/bin/godot`, ติดตั้งผ่าน brew) · Export Templates 4.8.stable ที่ `~/Library/Application Support/Godot/export_templates/`
- Android SDK ที่ `~/Library/Android/sdk` (build-tools 34.0.0 / 36.0.0 / 36.1.0, platforms 34–37, NDK 28.2) · `ANDROID_HOME` และ PATH (adb, sdkmanager) ตั้งใน `~/.zshrc`
- Godot Editor Settings (`~/Library/Application Support/Godot/editor_settings-4.8.tres`): android_sdk_path = SDK ข้างบน, java_sdk_path = `/opt/homebrew/opt/openjdk@17/libexec/openjdk.jdk/Contents/Home`
- ส่งออก debug ได้แล้ว: `godot --headless --path . --export-debug "Android" build/test.apk` (มีคำเตือนเรื่องไอคอนโปรเจกต์เท่านั้น)
- ส่งออก release ต้องใช้ keystore ที่ `/Users/books/ClaudeWorkspace/android/siwanonts.keystore` + ตัวแปร `GODOT_ANDROID_KEYSTORE_RELEASE_*` ตามขั้นตอนข้างบน รหัสผ่านอยู่ใน 1Password ห้ามบันทึกลงไฟล์

## ระบบตู้ + สายใต้ดิน (SAVE_VERSION 8 · QUEST_VER ปัจจุบันคือ 19)
- เสาไฟ/Fiber เดิมถูกแทนที่ด้วย "ตู้ไฟ/สื่อสาร" (POLE) บนดิน + สายใต้ดิน 2 ชนิดลากแยกกัน: "สายไฟ" (WIRE 9005, kind 0) และ "สายสื่อสาร" (COMMWIRE 9006, kind 1) ลากตามตารางระหว่างตู้ 2 ตู้ ทับช่องเดียวกันได้ · `city.wires` = [a, b, mid, kind] · ไฟวิ่งตามสาย kind 0 เท่านั้น สัญญาณ/โมดูลสื่อสารตาม kind 1 · สี: ไฟเหลือง สื่อสารแดง น้ำฟ้า
- ระยะสายต่อเส้นตามระดับตู้: `Defs.CAB_RANGE = [8, 14, 20]` (ช่องใต้ดิน ตู้ปลายทางนับแยก) · โมดูลสื่อสาร (FIBER) วางบนตู้
- ท่อน้ำแยกต่างหาก ไม่ใช้ตู้ ลากต่อเนื่องได้ครั้งละ `Defs.PIPE_RUN_MAX = 20` ช่อง
- เซฟเก่า (< v8): `City._migrate_cabinets()` แปลงเสา/Fiber เป็นตู้และต่อสายอัตโนมัติ
- โหมดใต้ผิว: ตารางสีขาวโปร่งใส (`_sync_grid` ใน main.gd, แบ่งเส้นท่อนละ 2 ช่อง เพราะเชเดอร์โค้งพื้นโลกขยับเฉพาะจุดยอด) · สายไฟเหลืองทอง สื่อสารแดง ท่อน้ำฟ้า ทับกันได้
- สร้างเซฟทดสอบ: `godot --headless --path . -s tools/make_test_save.gd -- <โฟลเดอร์> <ช่อง>`
- รางรถไฟใต้ดิน (TRACK/MTRACK): ใช้ช่องร่วมกับท่อน้ำ/สายใต้ดินไม่ได้ (เช็กใน `City.sub_error` และ `City.wire_error`) ส่วนสายไฟ/สายสื่อสาร/ท่อน้ำทับกันได้ · สถานีอยู่บนดิน ราง 2 สถานีลากใต้ผิว · เซฟเก่าที่ทับกันอยู่แล้วคงเดิม ไม่ตรวจย้อนหลัง
- ท่อน้ำเสีย (SEWER 9007, `City.sewer[]`, สีน้ำตาล): โรงบำบัดน้ำเสียต้องมีท่อน้ำเสียต่อถึงบ้านจึงบำบัดได้ (เลิกใช้รัศมี) · ทับท่อน้ำ/สายได้ ทับรางไม่ได้ · ใช้เครือข่ายแบบเดียวกับท่อน้ำ (`_build_net` conductor=SEWER) · ลากได้ครั้งละ 20 ช่อง · QUEST_VER 16 (เพิ่มเควสต์ 'sewer')
- ท่อ/ราง/ท่อน้ำเสีย และเส้นเชื่อมอาคาร เห็นเฉพาะตอนเปิดโหมดใต้ผิว (`_sub_node_vis`) · อาคารสร้างทับรางและสายได้
- เซฟทดสอบ: ต่อท้าย `nosewer` เพื่อทดสอบเชิงลบ (ไม่มีท่อน้ำเสีย บ้านต้องไม่ถูกบำบัด)
- แนวคิด Junction: สายไฟ/สื่อสารต้องเป็นแนวตรงระหว่างตู้ (หักมุม/แยก = ต้องมีตู้ที่จุดนั้น) `City.wire_error` · ท่อน้ำ/ท่อน้ำเสียแสดงเป็นเส้นต่อเนื่อง จุดกลมเฉพาะปลายท่อ/จุดหักมุม/จุดแยก (`_pipe_node`, `_pipe_lines` ใน main.gd) · โหมดใต้ผิวแยกเลนสี: ไฟ(เหลือง) สื่อสาร(แดง) ท่อน้ำ(ฟ้า) น้ำเสีย(น้ำตาล)
- ปั๊มน้ำ (WATER) และโรงบำบัดน้ำเสีย (WASTEWATER) บนชั้นพื้นดินต้องวางติดผืนน้ำ 8 ทิศ (`City._water_adjacent`, เช็กใน `cell_error`) · เซฟเก่าที่วางไว้แล้วไม่ถูกตรวจย้อนหลัง · ตัวสร้างเซฟทดสอบเปลี่ยนช่อง (36,49) เป็นน้ำให้
- ฮับแรง: สายไฟเริ่มจากโรงไฟฟ้า/แหล่งผลิตไฟ (`City.POWER_SOURCES`) และสายสื่อสารเริ่มจากโรงสื่อสาร (อาคารที่มี "comm") ได้ตรงๆ ไม่ต้องมีตู้ ยาว 20 ช่อง (`City.WIRE_BLD_RANGE`) · ปลายอีกข้างเป็นตู้หรืออาคารก็ได้ · เช็กที่ `wire_end_ok` / `wire_error`
- รถไฟ/แม็กเลฟที่วิ่งใต้ผิวซ่อนไว้ นอกโหมดใต้ผิว เห็นเฉพาะตอนเข้าสถานีบนพื้น (`_update_movers`)

## แผนอนาคต (Roadmap — ยังไม่ทำ เป็นแนวคิดจากผู้ใช้)
1. **การค้าระหว่างประเทศ + การทูต + ทหาร:** ความสัมพันธ์ระหว่างประเทศ (มีประเทศศัตรู) · ระบบป้องกันประเทศ อาวุธ จรวด เรดาห์ · หลักการ: ห้ามเริ่มโจมตีก่อน เน้นป้องกันตัว แต่ยิงตอบโต้ถล่มกลับได้
2. **เพลงและเสียง:** (ผู้ใช้แจ้ง: **แก้เสียงจิ้งหรีดตอนกลางคืน น่ารำคาญมาก** — ลดความถี่/ความดัง ทำให้เบาและนุ่มลง หรือมีตัวเลือกปิดใน `Sfx.crickets` / ตัวเล่น `crickets` ใน main.gd) → แก้แล้ว · มีเพลงพื้นหลังและเอฟเฟกต์เพิ่มแล้วใน `9cd5bf8`
3. **หลายภูมิภาคแบบลูกโลก (ทำแล้ว):** เปิดเกมเป็นโลก หมุนลูกโลกเลือกภูมิภาค (โซนชายฝั่ง, เกาะ, ป่า-ภูเขา, ทะเลทราย, ขั้วโลกเหนือ) พร้อมรองรับภูมิภาคไม่มีทะเล
4. **Optimize ระดับ Commercial (เฟส 1–4 เสร็จแล้ว):**
   - **ทำแล้ว (`scripts/lowpoly.gd`, `scripts/main.gd`, `scripts/city.gd`):**
     - **Mesh Caching (`LP.build`):** แคชเมชใน `LP._build_cache` และจำกัด seed variant ใน `_mesh_seed()` (ถนน 3 แบบต่อ mask+ชั้น, อาคาร 4 แบบต่อชนิด) ลดการสร้าง `SurfaceTool` ซ้ำซ้อนและลดหน่วยความจำ
     - **Warning Indicators via MultiMesh:** ยุบโหนดลูก `w_*` + `frame` (12 โหนดต่ออาคารผู้บริโภค) เหลือ `MultiMeshInstance3D` เพียง 2 ตัว (`warn_inner_mmi` + `warn_outer_mmi` = 2 draw calls ทั้งเมือง)
     - **Shared Road Material Pool (`road_mats[0..8]`):** แชร์ `BendMat` 9 ระดับตามความหนาแน่นจราจรแทนการ duplicate `ShaderMaterial` ทุกช่องถนน
     - **Subsurface Pipe/Sewer MultiMesh (`pipe_mmi`, `sewer_mmi`):** ยุบโหนดจุดต่อท่อน้ำ/ท่อน้ำเสียใน `snodes` เป็น `MultiMeshInstance3D` 2 ตัว
     - **Layer-Aware Loop & Animation Culling:** ข้าม `_update_fish`, `_update_clouds`, `_animate_farms`, `_animate_hover` และอัปเดตวัสดุถนน/หน้าต่างใน `_refresh()` สำหรับชั้นที่ไม่ได้แสดงอยู่
     - **Simulation Subsurface Count Cache (`city.gd`):** แคชจำนวนสาย/ท่อ/ราง (`_sub_counts_rev`, `_fiber_counts_rev`) แทนการวนสแกน 55,296 ช่องทุกรอบ `tick()`
     - **Per-Frame Cache & Pause/Layer Skip (`main.gd` เฟส 3):** แคช hub ของยานบินใน `_sync_shuttles()` แทนการสแกน `nodes` 5 รอบต่อเฟรม, ข้าม `_update_peds`/`_update_movers`/`_update_shuttles` ตอน `delta <= 0`, และข้ามอัปเดตคนเดินบนชั้นที่ซ่อนอยู่
     - **Ruins MultiMesh & FPS Monitor (`main.gd` เฟส 4):** ยุบ `ruin_nodes` เป็น `ruin_mmi` (`MultiMeshInstance3D` 1 draw call) และเพิ่มตัววัด `FPS / Draw Calls` (`perf_lbl`, เปิดในตั้งค่าหรือ `F3`)
   - **เฟสถัดไป:** โปรไฟลิ่งบนเครื่องจริงด้วย Godot Profiler, รวมเมช/MultiMesh สำหรับอาคาร, แบ่งเธรด/ช่วงจำลองเมือง, โหลดภูมิภาคแบบแบ่งส่วน, คุมขนาดเซฟ/ความร้อนแบตเตอรี่
- ทำแล้ว: เสียงจิ้งหรีดเบา/นุ่มลง (3100 Hz, **ลูป 2 วิ ห้ามเพิ่ม: ลูป 4 วิทำให้แครช SIGSEGV ในเธรดเสียงบน Android**, ความดังกลางคืน x0.09) · ไอคอนโปรเจกต์ `icon.svg` · ล้างข้อความ README/คอมเมนต์เรื่องเสาไฟ/Fiber (README ยังเหลือหัวข้อเก่าที่ทำเครื่องหมายว่า "ของเก่า")
- **5 ฟีเจอร์ใหม่ (24 ธ.ค. 2026):**
  1. **สภาพอากาศตามภูมิภาค (`city.weather` + `weather_mmi`):** สุ่มหมุนเวียน `clear` / `rain` / `snow` / `sandstorm` พร้อมเอฟเฟกต์ MultiMesh 180 อนุภาค และผลต่อเกม (ฝน: ฟาร์ม/นาข้าว +15%, ค่าปรับน้ำเสีย -20%; หิมะ: โซลาร์ -20%; พายุทราย: โซลาร์ -30%)
  2. **ภารกิจย่อยโหมดเดินชม (`_update_tpv`):** ขับ `taxi`/`tuktuk`/`songthaew` รับส่งผู้โดยสาร (+$250), ขับ `firetruck` ดับไฟ (+$350), ขับ `armored` หรือบิน `f22`/`fighter` ไล่ซอมบี้ในโซนล่มสลาย (+$120/ตัว)
  3. **คอมโบท่องเที่ยวไทย (`thai_combo`):** เมื่อมีแลนด์มาร์กไทยทำงานครบ 3+ แบบ (วัดไทย, พระปรางค์วัดอรุณ, ตลาดน้ำไทย, พระบรมมหาราชวัง, ปางช้างไทย, สนามมวยไทย, ศาลหลักเมือง) รายได้ท่องเที่ยว +25%
  4. **หอสังเกตการณ์ & % กู้เมือง (`Defs.WATCHTOWER`, `apoc_pct`):** อาคาร `WATCHTOWER` (79) ขยายเขตปลอดภัยใน `apocalypse` รัศมี 10 ช่อง พร้อมตัวเลข `% กู้เมือง` บน HUD
  5. **โหมดถ่ายรูป (`_toggle_photo_mode`, `F2`):** ปุ่ม `📷 ถ่ายรูป` ซ่อน HUD ทั้งหมดเหลือเฉพาะปุ่มออกมุมขวาบน
