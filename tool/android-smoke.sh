#!/usr/bin/env bash
set -euo pipefail
package=com.nittinchughani.airtrol
# Let the launcher finish setup before capturing the first app launch.
adb shell wm size 720x1280
adb shell wm density 300
adb install --no-incremental /tmp/smoke.apk
sleep 12
adb shell am force-stop "$package"
adb shell settings put global animator_duration_scale 1
adb shell settings put global transition_animation_scale 1
adb shell settings put global window_animation_scale 1
adb shell input keyevent KEYCODE_WAKEUP
adb shell input keyevent KEYCODE_BACK
adb shell wm dismiss-keyguard
sleep 2
adb shell am start -W -n "$package/.MainActivity"
sleep 6
# Slow CI emulators sometimes put the launcher ANR dialog over the app.
# Only dismiss Quickstep's dialog. Any AirTrol crash or ANR must fail the test.
tap_label() {
  python3 - "$1" "$2" <<'PYCODE'
import re, subprocess, sys, xml.etree.ElementTree as ET
nodes = ET.parse('/tmp/'+sys.argv[1]+'.xml').iter('node')
matches = [node for node in nodes if any(
    sys.argv[2] in node.get(field, '') for field in ('text','content-desc'))]
assert len(matches) == 1, (sys.argv[2],len(matches))
x1,y1,x2,y2 = map(int, re.findall(r'\d+',matches[0].attrib['bounds']))
subprocess.run(['adb','shell','input','tap',str((x1+x2)//2),str((y1+y2)//2)],check=True)
PYCODE
}
read_screen() {
  local name="$1"
  for attempt in 1 2 3; do
    adb shell rm -f /sdcard/window.xml
    adb shell uiautomator dump /sdcard/window.xml
    adb pull /sdcard/window.xml "/tmp/$name.xml"
    if grep -q "Quickstep isn't responding" "/tmp/$name.xml"; then
      tap_label "$name" "Close app"
      sleep 2
    else
      grep -q "package=\"$package\"" "/tmp/$name.xml"
      return
    fi
  done
  echo "Quickstep blocked the test"
  exit 1
}
read_screen window
adb exec-out screencap -p > /tmp/home.png
adb shell pidof "$package"
grep -q 'Your first remote' /tmp/window.xml
grep -q 'Add a device' /tmp/window.xml
grep -q 'Routines' /tmp/window.xml
grep -q 'Profile' /tmp/window.xml
echo 'Release launch reached the four-tab Home screen.'
adb logcat -v brief ActivityManager:I AndroidRuntime:E flutter:E '*:S' > /tmp/app-log.txt &
trap 'tail -n 20 /tmp/app-log.txt; free -h; sudo dmesg | grep -Ei "oom|killed process|segfault" | tail -10 || true' EXIT
tap_label window Profile
sleep 1
read_screen profile
tap_label profile 'Ceramic light theme'
sleep 1
read_screen switched
grep -q 'Ceramic light theme' /tmp/switched.xml
adb exec-out screencap -p > /tmp/ceramic.png
# Verify the saved setting survives process death. The widget suite also covers
# switching directly from Profile to Home without a restart.
adb shell am force-stop "$package"
if [[ -n "${UPGRADE_APK:-}" ]]; then
  adb shell dumpsys package "$package" | grep -F 'versionName=0.5.0'
  adb install -r --no-incremental "$UPGRADE_APK"
  adb shell dumpsys package "$package" | grep -F 'versionName=0.5.1'
fi
adb shell am start -W -n "$package/.MainActivity"
sleep 6
adb shell pidof "$package"
read_screen after
adb exec-out screencap -p > /tmp/light-home.png
grep -q 'Your first remote' /tmp/after.xml
if grep -q 'content-desc="Add device"' /tmp/after.xml; then
  echo "Unexpected add shortcut on Home"
  exit 1
fi
python3 - <<'PY'
from PIL import Image
for name in ('ceramic','light-home'):
    screen=Image.open('/tmp/'+name+'.png').convert('RGB')
    assert screen.size==(720,1280)
    color=screen.getpixel((10,300))
    assert min(color)>190, (name,color)
    print(name,'light canvas',color)
PY
