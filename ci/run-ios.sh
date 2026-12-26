#!/usr/bin/env bash
# Runs every case on a new simulator: null keeps the old page, an empty string and the workaround clear it
set -u -o pipefail

bundle="com.example.nullhtmlrepro"
mkdir -p results
rm -f results/ios-results.txt
app=$(find bin/Release/net11.0-ios/iossimulator-arm64 -maxdepth 1 -name "*.app" | head -1)
[ -n "$app" ] || { echo "No app found."; exit 1; }

runtime="com.apple.CoreSimulator.SimRuntime.iOS-27-2"
device=$(xcrun simctl create "${DEVICE_NAME:-null-html-repro}" com.apple.CoreSimulator.SimDeviceType.iPhone-17-Pro "$runtime") || exit 1
trap 'xcrun simctl shutdown "$device"; xcrun simctl delete "$device"' EXIT
xcrun simctl bootstatus "$device" -b

failed=0
for case in null empty workaround; do
    log="results/ios-$case.log"
    # Every case starts fresh
    xcrun simctl uninstall "$device" "$bundle" > /dev/null 2>&1
    xcrun simctl install "$device" "$app" || exit 1
    SIMCTL_CHILD_REPRO_CASE="$case" xcrun simctl launch --console --terminate-running-process "$device" "$bundle" > "$log" 2>&1 &
    launch=$!
    for _ in $(seq 1 60); do
        sleep 2
        grep -aq "case=$case DONE" "$log" && break
        kill -0 "$launch" 2> /dev/null || break
    done
    sleep 3
    xcrun simctl io "$device" screenshot "results/ios-$case.png"

    echo "--- $case"
    grep -a "HTMLREPRO" "$log"
    expected="cleared=yes"
    [ "$case" != null ] || expected="cleared=no"
    actual=$(grep -a -o "case=$case DONE cleared=[a-z]*" "$log" | head -1 | sed "s/.* DONE //")
    grep -aq "case=$case OPEN text=\"This is the article" "$log" || actual="no article shown"
    echo "RESULT ios case=$case ${actual:-unknown}, expected $expected" | tee -a results/ios-results.txt
    [ "$actual" = "$expected" ] || failed=1
    xcrun simctl terminate "$device" "$bundle" > /dev/null 2>&1
    wait "$launch"
done

exit "$failed"
