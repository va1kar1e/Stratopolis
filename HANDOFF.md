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
- `defs.gd` ค่าคงที่ ชนิดอาคาร ราคา ปลดล็อก เควสต์ (469 ข้อ) · `catalog.gd` แคตตาล็อกอาคาร id 100+ (ต่อท้ายเท่านั้น ห้ามแทรก/เปลี่ยนลำดับ ไม่งั้นเซฟพัง)
- `city.gd` โมเดลเมือง/จำลอง (กริด 96x96 x 6 ชั้น) เซฟ/โหลด (SAVE_VERSION 7 รองรับเซฟเก่า) · `lowpoly.gd` สร้างเมช · `main.gd` ฉาก UI กล้อง ยานพาหนะ · `bendmat.gd` เชเดอร์พื้นโค้ง · `sfx.gd` เสียงสังเคราะห์
- ID เครื่องมือพิเศษ: PAN 9000, BULLDOZE 9001, PLANT 9002, UPGRADE 9003, FIBER 9004
- ชั้น: 0 ใต้ดิน, 1 พื้นดิน, 2 พื้นน้ำ, 3 ใต้น้ำ, 4 ดวงจันทร์ (โดมกลาง), 5 ชั้นบรรยากาศ
- ท่อน้ำ/ราง/สาย Fiber เป็นชั้นข้อมูลใต้ผิว (`pipe`/`rail`/`fiber` ใน city.gd) ไม่ใช่อาคาร

## สถานะ ณ ตอนส่งต่อ
- ฟีเจอร์ทั้งหมดใน README.md ทำแล้ว ติดตั้งรุ่นล่าสุดบน Fold 8 แล้ว ทดสอบด้วยโค้ดและเรนเดอร์บนคอมเท่านั้น ยังไม่ได้เล่นยาวบนเครื่องจริง
- ยังไม่ได้ทำ/ควรดูต่อ: โหมดใต้ผิวยังซ่อนสถานีรถไฟ และยังไม่แสดงสาย Fiber/สายไฟฝัง · วัดความลื่นบนมือถือกับเมืองใหญ่ · บาลานซ์ค่าบริการบริษัทโทรศัพท์ช่วงต้นเกม · ปรับบทสอนให้ครอบคลุมโซน/ระบบสื่อสารใหม่ · Mi 10 และ Pixel 9a ยังเป็นรุ่นเก่า
- ชุดทดสอบเก่าบางตัวขึ้นกับสุ่มแมพ (วางบนน้ำแล้วล้ม) ให้ตั้งพิกัดใหม่เมื่อใช้ซ้ำ
