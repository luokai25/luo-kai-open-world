#!/usr/bin/env bash
set -euo pipefail

APK="build/android/LuoKaiOpenWorld.apk"
PACKAGE="com.luokai.openworld"
DIAG="build/android/emulator-diagnostics"

test -s "$APK"
mkdir -p "$DIAG"
adb wait-for-device
timeout 180 bash -c 'until adb shell service check package | grep -q found; do sleep 2; done'
timeout 180 bash -c 'until adb shell service check activity | grep -q found; do sleep 2; done'

adb shell settings put system accelerometer_rotation 0
adb shell settings put system user_rotation 1
adb shell wm size 1920x1080
adb shell getprop ro.product.cpu.abilist > "$DIAG/emulator-abi-list.txt"
adb shell getprop ro.dalvik.vm.native.bridge > "$DIAG/native-bridge.txt"
adb install -r "$APK"
adb shell pm path "$PACKAGE" | tee "$DIAG/package-path.txt"
adb logcat -c
adb shell monkey -p "$PACKAGE" -c android.intent.category.LAUNCHER 1
# First-run GL import and the initial world build can be slow under the
# emulator's SwiftShader renderer. Do not send gameplay input while Android
# is still displaying the launcher or an application-not-responding dialog.
if ! timeout 300 bash -c '
  for attempt in $(seq 1 100); do
    if adb logcat -d -s ActivityTaskManager:I | grep -q "Displayed com.luokai.openworld"; then
      exit 0
    fi
    if adb logcat -d -s AndroidRuntime:E | grep -Fq "Process: com.luokai.openworld"; then
      echo "Godot Android activity crashed during startup." >&2
      exit 2
    fi
    sleep 3
  done
  exit 1
'; then
  echo "Game activity was not displayed within 300 seconds; collecting startup diagnostics." >&2
  adb logcat -d -v threadtime > "$DIAG/startup-timeout-logcat.txt" || true
  adb shell dumpsys activity activities > "$DIAG/startup-timeout-activities.txt" 2>&1 || true
  adb shell dumpsys meminfo "$PACKAGE" > "$DIAG/startup-timeout-meminfo.txt" 2>&1 || true
  adb exec-out screencap -p > "$DIAG/startup-timeout-screen.png" || true
  grep -E 'Godot|com.luokai.openworld|SceneShader|ERROR|FATAL|ANR' "$DIAG/startup-timeout-logcat.txt" | tail -n 250 || true
  exit 1
fi
sleep 5
adb exec-out screencap -p > "$DIAG/scene-before-input.png"

# Real Android touch events exercise the landscape joystick and action HUD.
adb shell input swipe 113 967 113 900 1400
adb shell input swipe 960 500 1210 500 650
adb shell input swipe 1659 1014 1659 1014 900
adb shell input tap 1742 918
adb shell input tap 1741 1015
adb shell input swipe 1844 1004 1844 1004 1200
sleep 8

PID="$(adb shell pidof "$PACKAGE" | tr -d '\r')"
if [[ -z "$PID" ]]; then
  adb logcat -d -v threadtime > "$DIAG/logcat-full.txt"
  echo "Game process exited after gameplay inputs" >&2
  exit 1
fi

echo "ANDROID_EMULATOR_GAME_PID=$PID"
adb shell dumpsys activity activities > "$DIAG/activities.txt"
adb shell dumpsys meminfo "$PACKAGE" > "$DIAG/meminfo.txt"
adb shell dumpsys gfxinfo "$PACKAGE" > "$DIAG/gfxinfo.txt"
adb logcat -d -v threadtime > "$DIAG/logcat-full.txt"
adb logcat -d --pid "$PID" -v threadtime > "$DIAG/game-process-logcat.txt"
adb shell dumpsys activity lastanr > "$DIAG/last-anr.txt" 2>&1 || true

# Emulator system services (notably Bluetooth and Pixel Launcher) can crash
# independently on heavily loaded SwiftShader runners. Only fail on a fatal
# event from the actual game process or an ANR explicitly naming our package.
if grep -E 'FATAL EXCEPTION|Fatal signal|SIGABRT|SIGSEGV' "$DIAG/game-process-logcat.txt"; then
  echo "Game process runtime crash detected" >&2
  exit 1
fi
if grep -F "$PACKAGE" "$DIAG/last-anr.txt"; then
  echo "Android reported an ANR for the game package" >&2
  exit 1
fi

adb exec-out screencap -p > "$DIAG/launch-screen.png"
test -s "$DIAG/launch-screen.png"
test -s "$DIAG/scene-before-input.png"
echo "ANDROID_EMULATOR_INSTALL_LAUNCH_PASS"
echo "ANDROID_EMULATOR_GAMEPLAY_TOUCH_SEQUENCE_PASS"
echo "ANDROID_EMULATOR_PROCESS_SURVIVED_AFTER_INPUT"
echo "ANDROID_EMULATOR_RUNTIME_DIAGNOSTICS_CAPTURED"
