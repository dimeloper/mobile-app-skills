#!/usr/bin/env bash
# Clear the app on an Android emulator and open it, so a QA flow starts from a known state.
# Usage: fresh-lane.sh <emulator serial> <evidence folder>
#
# BUILD=staging (default): the installed app must contain STAGING_MARKER and must not
#   contain PRODUCTION_MARKER.
# BUILD=dev: the installed app must be debuggable. It loads its code from a dev server on
#   DEV_PORT. This script cannot see which backend that code calls, so check it yourself.
# OPEN_URL: optional deep link to open instead of the launcher, e.g. a dev client's URL.
# LOGIN_FLOW: optional Maestro flow that signs in. It has to start with launchApp and can use
#   ${MAESTRO_QA_EMAIL} and ${MAESTRO_QA_PASSWORD}. Set QA_EMAIL and QA_PASSWORD_FILE with it.
set -euo pipefail

APP="${APP:-com.example.myapp}"
BUILD="${BUILD:-staging}"
BUNDLE="${BUNDLE:-assets/index.android.bundle}" # React Native. Flutter: lib/arm64-v8a/libapp.so
STAGING_MARKER="${STAGING_MARKER:-https://api.staging.example.com}"
PRODUCTION_MARKER="${PRODUCTION_MARKER:-https://api.example.com}"
DEV_PORT="${DEV_PORT:-8081}"
OPEN_URL="${OPEN_URL:-}"
LOGIN_FLOW="${LOGIN_FLOW:-}"
MAESTRO="${MAESTRO_BIN:-maestro}"
ADB="${ADB:-$(command -v adb || echo "${ANDROID_HOME:-}/platform-tools/adb")}"

SERIAL="${1:?Give the emulator serial, see: adb devices}"
EVIDENCE="${2:?Give the evidence folder}"
device() { "$ADB" -s "$SERIAL" "$@"; }
refuse() { echo "Refusing: $*" >&2; exit 1; }

# 1. Only emulators. The serial is checked first, then the device itself.
case "$SERIAL" in
  emulator-*) ;;
  *) refuse "$SERIAL is not an emulator, and this erases app data." ;;
esac
[ "$(device shell getprop ro.boot.qemu | tr -d '\r')" = 1 ] ||
  refuse "$SERIAL does not report itself as an emulator."

# 2. Only test builds.
APK="$(device shell pm path "$APP" | tr -d '\r' | sed -n 's/^package://p' | grep '/base\.apk$' || true)"
[ -n "$APK" ] || refuse "$APP is not installed on $SERIAL."
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
case "$BUILD" in
  staging)
    device pull "$APK" "$WORK/base.apk" >/dev/null 2>&1 || refuse "could not read the installed app."
    unzip -p "$WORK/base.apk" "$BUNDLE" >"$WORK/bundle" 2>/dev/null ||
      refuse "$BUNDLE is not in the installed app."
    grep -qaF -- "$STAGING_MARKER" "$WORK/bundle" || refuse "the installed app is not a staging build."
    if grep -qaF -- "$PRODUCTION_MARKER" "$WORK/bundle"; then
      refuse "the installed app also names the production server."
    fi
    ;;
  dev)
    device shell dumpsys package "$APP" >"$WORK/package"
    grep -qE '^ *(pkgF|f)lags=\[.* DEBUGGABLE ' "$WORK/package" || refuse "the installed app is not a debuggable build."
    nc -z localhost "$DEV_PORT" 2>/dev/null || refuse "no dev server is listening on port $DEV_PORT."
    ;;
  *) refuse "BUILD is '$BUILD', use staging or dev." ;;
esac

# 3. Clear the app, then open it or sign in.
if [ -n "$LOGIN_FLOW" ]; then
  MAESTRO_QA_EMAIL="${QA_EMAIL:?Set QA_EMAIL}"
  MAESTRO_QA_PASSWORD="$(head -1 "${QA_PASSWORD_FILE:?Set QA_PASSWORD_FILE}")"
  [ -n "$MAESTRO_QA_PASSWORD" ] || refuse "QA_PASSWORD_FILE is empty."
  export MAESTRO_QA_EMAIL MAESTRO_QA_PASSWORD
fi
clear_app() { device shell pm clear "$APP" | grep -q Success || refuse "could not clear $APP."; }
clear_app
[ "$BUILD" = dev ] && device reverse "tcp:$DEV_PORT" "tcp:$DEV_PORT" >/dev/null
if [ -n "$LOGIN_FLOW" ]; then
  # Maestro writes typed text, the password included, into its debug output. That goes to
  # the folder deleted on exit.
  if ! "$MAESTRO" --device "$SERIAL" test --debug-output "$WORK/maestro" --flatten-debug-output \
    "$LOGIN_FLOW" >"$WORK/login.log" 2>&1; then
    clear_app # The failed screen can show the password.
    echo "Sign-in failed. Run the login flow by hand with a throwaway password to see why." >&2
    exit 1
  fi
else
  if [ -n "$OPEN_URL" ]; then
    START="am start -W -a android.intent.action.VIEW -d '$OPEN_URL' $APP"
  else
    ACTIVITY="$(device shell cmd package resolve-activity --brief -c android.intent.category.LAUNCHER "$APP" | tr -d '\r' | tail -1)"
    START="am start -W -n '$ACTIVITY'"
  fi
  # am start can report an error and still exit 0, so read what it says as well.
  if ! device shell "$START" >"$WORK/start" 2>&1 || grep -q '^Error' "$WORK/start"; then
    echo "The app was cleared but did not open:" >&2
    cat "$WORK/start" >&2
    exit 1
  fi
fi

# 4. Give the tester a command that reaches this emulator only.
mkdir -p "$EVIDENCE"
EVIDENCE="$(cd "$EVIDENCE" && pwd)"
printf '#!/bin/sh\nexec "%s" -s "%s" "$@"\n' "$ADB" "$SERIAL" >"$EVIDENCE/device"
chmod +x "$EVIDENCE/device"
echo "Ready: $APP on $SERIAL, device command: $EVIDENCE/device"
