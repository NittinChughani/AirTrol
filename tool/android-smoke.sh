#!/usr/bin/env bash
set -euo pipefail
package=com.nittinchughani.airtrol
# Let the launcher finish setup before capturing the first app launch.
adb shell wm size 720x1280
adb shell wm density 300
adb install --no-incremental /tmp/smoke.apk
sleep 15
adb shell am force-stop "$package"
adb shell settings put global animator_duration_scale 1
adb shell settings put global transition_animation_scale 1
adb shell settings put global window_animation_scale 1
adb shell input keyevent KEYCODE_WAKEUP
adb shell input keyevent KEYCODE_BACK
adb shell wm dismiss-keyguard
sleep 2
adb shell screenrecord --time-limit 10 --size 540x960 /sdcard/launch.mp4 &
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
tap_label() {
  adb shell uiautomator dump /sdcard/window.xml
  adb pull /sdcard/window.xml /tmp/window.xml
  read -r x y < <(python3 - "$1" <<'PY'
import re, sys, xml.etree.ElementTree as ET
for node in ET.parse('/tmp/window.xml').iter('node'):
    if sys.argv[1] in node.get('content-desc','').splitlines():
        l,t,r,b = map(int, re.findall(r'\d+', node.get('bounds')))
        print((l+r)//2, (t+b)//2)
        break
PY
  )
  adb shell input tap "$x" "$y"
  sleep 2
}
capture_screen() {
  for attempt in 1 2 3; do
    if adb shell screencap -p /sdcard/screen.png && adb pull /sdcard/screen.png "$1" && test -s "$1"; then
      return
    fi
    sleep 2
  done
  return 1
}
tap_label Profile
tap_label "Ceramic light theme"
capture_screen /tmp/ceramic.png
tap_label Home
capture_screen /tmp/light-home.png
adb shell pidof "$package"
