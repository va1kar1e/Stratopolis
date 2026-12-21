#!/bin/zsh
# ส่งออก APK release เซ็นด้วย keystore เดิม เพื่อนำไปแนบ GitHub Release (ไม่ติดตั้งลงเครื่อง)
# รหัสผ่านถามตอนรัน ไม่เก็บลงไฟล์ ได้ build/stratopolis-release.apk และ .sha256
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
shasum -a 256 build/stratopolis-release.apk | tee build/stratopolis-release.apk.sha256
ls -la build/stratopolis-release.apk
