#!/usr/bin/env bash
set -euo pipefail

PROJECT="Family Legacy AI.xcodeproj"
SCHEME="Family Legacy AI"

if [[ ! -f "$PROJECT/project.pbxproj" ]]; then
  echo "Project not found: $PROJECT"
  exit 1
fi

echo "Checking deployment target and SDK"
xcodebuild -project "$PROJECT" -scheme "$SCHEME" -showBuildSettings | grep -E "IPHONEOS_DEPLOYMENT_TARGET|SDKROOT" | cat

echo
echo "Building minimum-path compatibility target (iOS 17 family)"
xcodebuild -project "$PROJECT" -scheme "$SCHEME" -destination "generic/platform=iOS" -configuration Debug build | cat

echo
echo "Building newest available iPhone simulator"
LATEST_IPHONE=$(xcrun simctl list devices available | grep "iPhone" | tail -n 1 | sed -E 's/^.*\(([-A-F0-9]+)\) \(.*\)$/\1/')
if [[ -n "${LATEST_IPHONE:-}" ]]; then
  xcodebuild -project "$PROJECT" -scheme "$SCHEME" -destination "id=$LATEST_IPHONE" -configuration Debug build | cat
else
  echo "No available iPhone simulator found"
fi

echo
echo "Building newest available iPad simulator"
LATEST_IPAD=$(xcrun simctl list devices available | grep "iPad" | tail -n 1 | sed -E 's/^.*\(([-A-F0-9]+)\) \(.*\)$/\1/')
if [[ -n "${LATEST_IPAD:-}" ]]; then
  xcodebuild -project "$PROJECT" -scheme "$SCHEME" -destination "id=$LATEST_IPAD" -configuration Debug build | cat
else
  echo "No available iPad simulator found"
fi

echo
echo "Compatibility matrix build pass complete"
