#!/usr/bin/env bash
set -euo pipefail
package=com.nittinchughani.airtrol
# Let the launcher finish setup before capturing the first app launch.
adb shell wm size 720x1280
adb shell wm density 300
adb install --no-incremental /tmp/smoke.apk
sleep 8
adb shell am force-stop "$package"
adb shell settings put global animator_duration_scale 1
adb shell settings put global transition_animation_scale 1
adb shell settings put global window_animation_scale 1
adb shell input keyevent KEYCODE_WAKEUP
adb shell input keyevent KEYCODE_BACK
adb shell wm dismiss-keyguard
sleep 2
adb shell screenrecord --time-limit 8 --size 540x960 /sdcard/launch.mp4 &
capture=$!
sleep 1
adb shell am start -W -n "$package/.MainActivity"
wait "$capture"
adb pull /sdcard/launch.mp4 /tmp/launch.mp4
adb shell pidof "$package"
adb shell uiautomator dump /sdcard/window.xml
adb pull /sdcard/window.xml /tmp/window.xml
grep -q 'Your first remote' /tmp/window.xml
grep -q 'Add a device' /tmp/window.xml
grep -q 'Routines' /tmp/window.xml
grep -q 'Profile' /tmp/window.xml
echo 'Release launch reached the four-tab Home screen.'
# The emulator size and density above fix the tap coordinates. Run this in one
# Android shell to avoid restarting UI Automator during the screen transitions.
adb logcat -v brief ActivityManager:I AndroidRuntime:E flutter:E '*:S' > /tmp/app-log.txt &
trap 'tail -n 40 /tmp/app-log.txt; free -h' EXIT
adb shell 'input tap 602 1110; sleep 2; input tap 606 772; sleep 2; screencap -p /sdcard/ceramic.png; input tap 116 1110; sleep 3; screencap -p /sdcard/light-home.png'
adb pull /sdcard/ceramic.png /tmp/ceramic.png
adb pull /sdcard/light-home.png /tmp/light-home.png
adb shell pidof "$package"
adb shell uiautomator dump /sdcard/after.xml
adb pull /sdcard/after.xml /tmp/after.xml
grep -q 'Your first remote' /tmp/after.xml
python3 - <<'PY'
from PIL import Image
for name in ('ceramic','light-home'):
    screen=Image.open('/tmp/'+name+'.png').convert('RGB')
    assert screen.size==(720,1280)
    color=screen.getpixel((10,300))
    assert min(color)>190, (name,color)
    print(name,'light canvas',color)
PY
