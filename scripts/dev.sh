#!/usr/bin/env bash
# Local development loop for OpenClicky.
#
# Builds the Debug configuration and launches the freshly built app so you can
# iterate quickly. This is for LOCAL development on a Mac with Xcode installed.
#
# Usage:
#   scripts/dev.sh                 # build Debug + launch the app
#   scripts/dev.sh --build         # build Debug only, don't launch
#   scripts/dev.sh --run           # launch the last built app, skip building
#   scripts/dev.sh --clean         # clean build folder before building
#   scripts/dev.sh --logs          # stream the app's os_log output after launch
#   scripts/dev.sh --release        # build the Release configuration instead
#
# Notes:
#   - Requires Xcode + command line tools (xcodebuild, xcrun).
#   - Build artifacts go to ./build/DerivedData (gitignored).

set -euo pipefail

cd "$(dirname "$0")/.."

SCHEME="cursor-buddy"
PROJECT="cursor-buddy.xcodeproj"
APP_NAME="OpenClicky"
BUNDLE_ID="com.jkneen.openclicky"
CONFIGURATION="Debug"
DERIVED_DATA="build/DerivedData"

DO_BUILD=1
DO_RUN=1
DO_CLEAN=0
DO_LOGS=0

while [[ $# -gt 0 ]]; do
    case "$1" in
        --build)   DO_RUN=0 ;;
        --run)     DO_BUILD=0 ;;
        --clean)   DO_CLEAN=1 ;;
        --logs)    DO_LOGS=1 ;;
        --release) CONFIGURATION="Release" ;;
        --help|-h)
            sed -n '2,20p' "$0"
            exit 0
            ;;
        *)
            echo "error: unknown option '$1' (try --help)" >&2
            exit 1
            ;;
    esac
    shift
done

if ! command -v xcodebuild >/dev/null 2>&1; then
    echo "error: xcodebuild not found. Install Xcode and run 'xcode-select --install'." >&2
    exit 1
fi

APP_PATH="$DERIVED_DATA/Build/Products/$CONFIGURATION/$APP_NAME.app"

if [[ "$DO_BUILD" -eq 1 ]]; then
    if [[ "$DO_CLEAN" -eq 1 ]]; then
        echo "==> Cleaning build folder"
        rm -rf "$DERIVED_DATA"
    fi

    echo "==> Building $APP_NAME ($CONFIGURATION)"
    xcodebuild \
        -project "$PROJECT" \
        -scheme "$SCHEME" \
        -configuration "$CONFIGURATION" \
        -derivedDataPath "$DERIVED_DATA" \
        -destination "platform=macOS" \
        build \
        | (command -v xcbeautify >/dev/null 2>&1 && xcbeautify || cat)
fi

if [[ "$DO_RUN" -eq 1 ]]; then
    if [[ ! -d "$APP_PATH" ]]; then
        echo "error: app not found at $APP_PATH. Build first (run without --run)." >&2
        exit 1
    fi

    echo "==> Relaunching $APP_NAME"
    # Quit any running instance so the new build takes over cleanly.
    osascript -e "tell application \"$APP_NAME\" to quit" >/dev/null 2>&1 || true
    pkill -x "$APP_NAME" >/dev/null 2>&1 || true
    sleep 0.5
    open "$APP_PATH"

    if [[ "$DO_LOGS" -eq 1 ]]; then
        echo "==> Streaming logs (Ctrl-C to stop)"
        log stream --level debug --style compact \
            --predicate "subsystem CONTAINS \"$BUNDLE_ID\" OR process == \"$APP_NAME\""
    fi
fi
