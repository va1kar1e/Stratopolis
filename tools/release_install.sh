#!/bin/zsh
# ส่งออก APK release (เซ็นด้วย keystore เดิม) แล้วติดตั้งทับลงเครื่องที่ต่อ adb อยู่
# รหัสผ่านถามตอนรัน ไม่เก็บลงไฟล์ ตั้งค่า GODOT_ANDROID_KEYSTORE_RELEASE_PATH ไว้ล่วงหน้าได้ถ้า keystore อยู่ที่อื่น
set -e
cd "$(dirname "$0")/.."

export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="${GODOT_ANDROID_KEYSTORE_RELEASE_PATH:-/Users/books/ClaudeWorkspace/android/siwanonts.keystore}"
export GODOT_ANDROID_KEYSTORE_RELEASE_USER="${GODOT_ANDROID_KEYSTORE_RELEASE_USER:-siwanonts}"
if [ -z "$GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD" ]; then
  read -s "?รหัสผ่าน keystore (จาก 1Password): " GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD
  echo
  export GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD
fi

mkdir -p build
godot --headless --path . --export-release "Android" build/stratopolis-release.apk
adb install -r build/stratopolis-release.apk
adb shell am start --user 0 -n com.siwanonts.stratopolis/com.godot.game.GodotAppLauncher
