#!/usr/bin/env bash
# The Mac's half of day_look.sh, run there by its shell alone: everything it makes is in its own folder, but for the
# simulator, which `away` takes off with it. No window opens, and nothing of Xcode's settings changes.
#
#   day_mac.sh app <name> <source> <version> <number> <commit>   a debug build for a simulator, of that folder's source
#   day_mac.sh hand                                              the hand (day_hand/), built
#   day_mac.sh phone                                             an iPhone 17 made and started, its id in `device`
#   day_mac.sh on <name>                                         that build put in the phone
#   day_mac.sh touch                                             the hand put in it, and started
#   day_mac.sh away                                              the simulator and its builds taken off
set -euo pipefail
cd "$(dirname "$0")"
HERE=$PWD
export LANG=en_US.UTF-8 LC_ALL=en_US.UTF-8 COCOAPODS_DISABLE_STATS=true FLUTTER_SUPPRESS_ANALYTICS=true
export CP_HOME_DIR=$HERE/cocoapods CP_CACHE_DIR=$HERE/pods-cache PUB_CACHE=$HERE/pub-cache FLUTTER_XCODE_ARCHS=arm64

# Made-up settings for Firebase, written as they're needed: with none the app starts no push, and these reach no project.
made_up() {
  export RUDDR_GOOGLE_SERVICE_INFO=$HERE/made-up.plist
  rm -f "$RUDDR_GOOGLE_SERVICE_INFO"
  /usr/libexec/PlistBuddy -c 'Add :GOOGLE_APP_ID string 1:123456789012:ios:0123456789abcdef' \
    -c 'Add :GCM_SENDER_ID string 123456789012' -c 'Add :PROJECT_ID string made-up' \
    -c 'Add :BUNDLE_ID string sh.ruddr.app' -c "Add :API_KEY string A$(printf 'x%.0s' $(seq 38))" \
    -c 'Add :IS_GCM_ENABLED bool true' -c 'Add :PLIST_VERSION string 1' "$RUDDR_GOOGLE_SERVICE_INFO" > /dev/null
}

case ${1:-} in
  app)
    made_up
    cd "$3/ruddr_flutter"
    nice -n 10 flutter build ios --simulator --debug --build-name="$4" --build-number="$5" \
      --dart-define=RUDDR_VERSION="$4" --dart-define=RUDDR_BUILD_NUMBER="$5" --dart-define=RUDDR_BUILD="$6"
    mkdir -p "$HERE/builds"
    rm -rf "$HERE/builds/$2.app"
    cp -Rc build/ios/iphonesimulator/Runner.app "$HERE/builds/$2.app"
    ;;
  hand)
    nice -n 10 xcodebuild build-for-testing -project src/ruddr_flutter/ios/day_hand/Hand.xcodeproj -scheme Hand \
      -destination 'generic/platform=iOS Simulator' -derivedDataPath hand-built ARCHS=arm64 > hand.log 2>&1 \
      || { tail -20 hand.log; exit 1; }
    ;;
  phone)
    system=$(xcrun simctl list runtimes available | awk '/^iOS/ { print $NF }' | tail -1)
    xcrun simctl create ruddr-day com.apple.CoreSimulator.SimDeviceType.iPhone-17 "$system" > device
    xcrun simctl boot "$(cat device)"
    xcrun simctl bootstatus "$(cat device)" > boot.log
    cat device
    ;;
  on) xcrun simctl install "$(cat device)" "builds/$2.app" ;;
  touch)
    # By simctl, not xcodebuild, which reaches no simulator where the Mac's own part of it is older than its Xcode.
    xcrun simctl install "$(cat device)" hand-built/Build/Products/Debug-iphonesimulator/Hand-Runner.app
    kit=$(xcode-select -p)/Platforms/iPhoneSimulator.platform/Developer
    SIMCTL_CHILD_HAND_PORT=${HAND_PORT:-18850} \
      SIMCTL_CHILD_DYLD_FRAMEWORK_PATH=$kit/Library/Frameworks:$kit/Library/PrivateFrameworks \
      SIMCTL_CHILD_DYLD_LIBRARY_PATH=$kit/usr/lib \
      xcrun simctl launch --terminate-running-process --stdout="$HERE/hand-run.log" --stderr="$HERE/hand-run.err" \
      "$(cat device)" sh.ruddr.day-hand.xctrunner
    for _ in $(seq 40); do nc -z 127.0.0.1 "${HAND_PORT:-18850}" && exit; sleep 1; done
    tail -5 hand-run.log
    exit 1
    ;;
  away)
    [ ! -s device ] || { xcrun simctl shutdown "$(cat device)" || true; xcrun simctl delete "$(cat device)"; }
    rm -rf builds hand-built src src-before cocoapods pods-cache pub-cache device ./*.log ./*.err ./*.plist
    ;;
  *) sed -n '2,12p' "$0"; exit 64 ;;
esac
