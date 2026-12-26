#!/usr/bin/env bash
# Runs one case on the booted emulator: Android clears the web view for null and for an empty string
set -u -o pipefail

case="${1:?usage: run-android.sh <case>}"
package="com.example.nullhtmlrepro"
log="results/android-$case.log"
mkdir -p results

apk=$(find bin/Release -name "$package-Signed.apk" | head -1)
[ -n "$apk" ] || { echo "No signed APK found."; exit 1; }
# Every case starts fresh
adb uninstall "$package" > /dev/null 2>&1
adb install "$apk" || { sleep 10; adb install -r "$apk"; } || exit 1

{ echo "API $(adb shell getprop ro.build.version.sdk | tr -d '\r')"; adb shell getprop ro.build.fingerprint | tr -d '\r'; adb shell dumpsys webviewupdate | grep -m1 "Current WebView package" | tr -d '\r'; } | tee results/device.txt
adb logcat -c
adb logcat -v threadtime -s HTMLREPRO:I AndroidRuntime:E > "$log" &
logcat=$!
trap 'kill "$logcat" 2> /dev/null' EXIT
adb shell am start -W -n "$package/.MainActivity" -e case "$case"

for _ in $(seq 1 60); do
    sleep 2
    if grep -aq "case=$case DONE" "$log"; then break; fi
done
sleep 3
adb exec-out screencap -p > "results/android-$case.png"

grep -a "HTMLREPRO\|AndroidRuntime" "$log"

grep -aq "case=$case OPEN text=\"This is the article" "$log" || {
    echo "NOT AS EXPECTED: expected the article to be shown first"
    exit 1
}
grep -aq "case=$case DONE cleared=yes" "$log" || {
    echo "NOT AS EXPECTED: expected the web view to be cleared"
    exit 1
}
echo "AS EXPECTED: the web view was cleared"
