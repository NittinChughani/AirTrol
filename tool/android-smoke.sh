#!/usr/bin/env bash
set -euo pipefail
package=com.nittinchughani.airtrol
adb install /tmp/smoke.apk
adb shell am force-stop "$package"
adb shell settings put global animator_duration_scale 1
adb shell settings put global transition_animation_scale 1
adb shell settings put global window_animation_scale 1
adb shell input keyevent KEYCODE_WAKEUP
adb shell wm dismiss-keyguard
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
