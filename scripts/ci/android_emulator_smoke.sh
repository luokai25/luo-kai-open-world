#!/usr/bin/env bash
set -euo pipefail

APK="build/android/LuoKaiOpenWorld.apk"
PACKAGE="com.luokai.openworld"
DIAG="build/android/emulator-diagnostics"

test -s "$APK"
mkdir -p "$DIAG"
if ! timeout 180 adb wait-for-device; then
  echo "ADB device did not become available within 180 seconds." >&2
  adb devices -l > "$DIAG/adb-devices-timeout.txt" 2>&1 || true
  exit 1
fi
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
    if adb logcat -d -s godot:E,VkRenderer:E | grep -Fq "Condition \"!_start_success\" is true"; then
      echo "Godot Vulkan renderer failed during engine startup." >&2
      exit 3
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
# Android 15 displays a one-time immersive-mode confirmation over the
# first launch. Dismiss it before taking screenshots or sending gameplay input.
# The system immersive-mode prompt is centered near the lower-right of
# the dialog, not at the gameplay action-button coordinates.
adb shell input tap 1240 530
sleep 2
adb shell uiautomator dump /sdcard/window.xml >/dev/null 2>&1 || true
adb exec-out screencap -p > "$DIAG/post-immersive-dismiss.png"
if adb shell cat /sdcard/window.xml 2>/dev/null | grep -Fq "Viewing full screen"; then
  echo "Android immersive-mode confirmation was not dismissed." >&2
  cp "$DIAG/post-immersive-dismiss.png" "$DIAG/immersive-prompt-stuck.png"
  exit 1
fi

# ActivityTaskManager's "Displayed" event only means the Android Activity exists.
# Wait for the game's own readiness marker, emitted after terrain collision is
# built and player physics is enabled, before treating this as a gameplay launch.
if ! timeout 300 bash -c '
  for attempt in $(seq 1 150); do
    if adb logcat -d | grep -Fq "GAMEPLAY_READY player_physics_enabled=true"; then
      exit 0
    fi
    if adb logcat -d -s AndroidRuntime:E | grep -Fq "Process: com.luokai.openworld"; then
      echo "Godot Android activity crashed before gameplay became ready." >&2
      exit 2
    fi
    # Android's pidof can transiently return an empty result while a newly
    # launched native Godot process is still alive. Confirm the package via
    # the process table instead; the timeout diagnostics capture the real
    # failure if the activity remains alive but gameplay never becomes ready.
    if ! adb shell ps -A | grep -Fq "$PACKAGE"; then
      echo "Game process exited before gameplay became ready." >&2
      exit 3
    fi
    if adb logcat -d -s godot:E,VkRenderer:E | grep -Fq "Condition \"!_start_success\" is true"; then
      echo "Godot Vulkan renderer failed before gameplay became ready." >&2
      exit 4
    fi
    sleep 2
  done
  exit 1
'; then
  echo "Game world did not reach GAMEPLAY_READY within 300 seconds." >&2
  adb logcat -d -v threadtime > "$DIAG/startup-timeout-logcat.txt" || true
  adb shell dumpsys activity activities > "$DIAG/startup-timeout-activities.txt" 2>&1 || true
  adb shell dumpsys meminfo "$PACKAGE" > "$DIAG/startup-timeout-meminfo.txt" 2>&1 || true
  adb exec-out screencap -p > "$DIAG/startup-timeout-screen.png" || true
  grep -E 'Godot|com.luokai.openworld|SceneShader|ERROR|FATAL|ANR|GAMEPLAY_READY' "$DIAG/startup-timeout-logcat.txt" | tail -n 300 || true
  exit 1
fi
adb exec-out screencap -p > "$DIAG/scene-ready.png"
test -s "$DIAG/scene-ready.png"
echo "ANDROID_EMULATOR_GAMEPLAY_READY_PASS"

# Real Android touch events exercise the landscape joystick and action HUD.
adb shell input swipe 113 967 113 900 1400
adb shell input swipe 960 500 1210 500 650
adb shell input swipe 1659 1014 1659 1014 900
adb shell input tap 1742 918
adb shell input tap 1741 1015
adb shell input swipe 1844 1004 1844 1004 1200
sleep 8
adb exec-out screencap -p > "$DIAG/gameplay-after-input.png"
test -s "$DIAG/gameplay-after-input.png"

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
if ! grep -Fq 'usesVulkan(): true' "$DIAG/game-process-logcat.txt"; then
  echo "Godot did not select the Vulkan Mobile renderer on Android." >&2
  exit 1
fi
if grep -E 'Unable to parse character rig|Character rig did not import as a PackedScene' "$DIAG/game-process-logcat.txt"; then
  echo "A required fighter rig failed to load in the exported APK." >&2
  exit 1
fi
if grep -E 'Fragment shader active uniforms exceed|MaterialUniforms.*exceeds GL_MAX_UNIFORM_BLOCK_SIZE' "$DIAG/game-process-logcat.txt"; then
  echo "A GLES3 shader exceeded the emulator's advertised uniform limits." >&2
  exit 1
fi

echo "ANDROID_EMULATOR_INSTALL_LAUNCH_PASS"
echo "ANDROID_EMULATOR_GAMEPLAY_TOUCH_SEQUENCE_PASS"
echo "ANDROID_EMULATOR_PROCESS_SURVIVED_AFTER_INPUT"
echo "ANDROID_EMULATOR_RUNTIME_DIAGNOSTICS_CAPTURED"
