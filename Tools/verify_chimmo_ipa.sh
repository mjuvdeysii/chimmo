#!/usr/bin/env bash
# 咩哞 (Mie & Mou / Chimmo) — Independent Mach-O Binary Privacy & Zero-Network Verifier
# License: MIT
#
# Verifies any compiled Chimmo.ipa, Chimmo.app, or ChimmoWidget.appex using standard
# macOS Apple Developer tools (otool, nm, shasum, grep) before TestFlight upload.
#
# Usage:
#   bash Tools/verify_chimmo_ipa.sh /path/to/Chimmo.app
#   bash Tools/verify_chimmo_ipa.sh /path/to/Chimmo.ipa

set -euo pipefail

if [[ $# -lt 1 ]]; then
  echo "Usage: bash $0 <path-to-Chimmo.ipa | Chimmo.app>"
  exit 1
fi

INPUT_PATH="$1"
TMP_EXTRACT=""
cleanup() {
  if [[ -n "$TMP_EXTRACT" && -d "$TMP_EXTRACT" ]]; then
    rm -rf "$TMP_EXTRACT"
  fi
}
trap cleanup EXIT

APP_DIR=""
if [[ "$INPUT_PATH" == *.ipa && -f "$INPUT_PATH" ]]; then
  TMP_EXTRACT="$(mktemp -d)"
  unzip -q "$INPUT_PATH" -d "$TMP_EXTRACT"
  APP_DIR="$(find "$TMP_EXTRACT/Payload" -maxdepth 1 -name "*.app" | head -n 1)"
elif [[ "$INPUT_PATH" == *.app && -d "$INPUT_PATH" ]]; then
  APP_DIR="$INPUT_PATH"
else
  echo "ERROR: Could not open .ipa or .app at: $INPUT_PATH"
  exit 1
fi

APP_BIN="$APP_DIR/Chimmo"
WIDGET_DIR="$APP_DIR/PlugIns/ChimmoWidget.appex"
WIDGET_BIN="$WIDGET_DIR/ChimmoWidget"

if [[ ! -f "$APP_BIN" ]]; then
  echo "ERROR: Missing main app executable at $APP_BIN"
  exit 1
fi

FAILURES=0
pass() { printf "PASS  %s\n" "$1"; }
fail() { printf "FAIL  %s -> %s\n" "$1" "$2"; FAILURES=$((FAILURES + 1)); }

echo "=================================================================="
echo " 咩哞 (Mie & Mou · Mosto Works) — Binary Zero-Network & Privacy Audit"
echo "=================================================================="
echo "Audited App Bundle      : $(basename "$APP_DIR")"
echo "Main App Binary SHA-256 : $(shasum -a 256 "$APP_BIN" | awk '{print $1}')"
if [[ -f "$WIDGET_BIN" ]]; then
  echo "Widget Binary SHA-256   : $(shasum -a 256 "$WIDGET_BIN" | awk '{print $1}')"
fi
echo "------------------------------------------------------------------"

audit_macho_binary() {
  local label="$1"
  local bin_path="$2"

  local libs
  libs="$(otool -L "$bin_path")"
  if echo "$libs" | grep -E "CFNetwork|Network\.framework|WebKit|SafariServices|AdSupport|AppTrackingTransparency|Social" >/dev/null 2>&1; then
    fail "${label}.otool_zero_network_and_tracking_frameworks" "$libs"
  else
    pass "${label}.otool_zero_network_and_tracking_frameworks"
  fi

  local syms
  syms="$(nm -u "$bin_path" 2>/dev/null || true)"
  if echo "$syms" | grep -E "NSURLSession|NSURLConnection|nw_connection|SCNetworkReachability|CFSocket|CFStreamCreatePairWithSocket|_socket$|_connect$|WKWebView|SFSafariViewController" >/dev/null 2>&1; then
    fail "${label}.nm_zero_network_and_webview_symbols" "Forbidden network/socket/webview symbol imported"
  else
    pass "${label}.nm_zero_network_and_webview_symbols"
  fi
}

audit_privacy_manifest() {
  local label="$1"
  local plist_path="$2"
  if [[ ! -f "$plist_path" ]]; then
    fail "${label}.privacy_manifest_exists" "Missing $plist_path"
    return
  fi
  if grep -q "<key>NSPrivacyTracking</key>" "$plist_path" && \
     grep -A1 "<key>NSPrivacyTracking</key>" "$plist_path" | grep -q "<false/>"; then
    pass "${label}.privacy_tracking_false"
  else
    fail "${label}.privacy_tracking_false" "NSPrivacyTracking is not false"
  fi
  if grep -A2 "<key>NSPrivacyCollectedDataTypes</key>" "$plist_path" | grep -q "<array/>"; then
    pass "${label}.zero_collected_data_types"
  else
    fail "${label}.zero_collected_data_types" "NSPrivacyCollectedDataTypes is not empty"
  fi
}

audit_macho_binary "app" "$APP_BIN"
audit_privacy_manifest "app.manifest" "$APP_DIR/PrivacyInfo.xcprivacy"

if [[ -f "$WIDGET_BIN" ]]; then
  audit_macho_binary "widget" "$WIDGET_BIN"
  audit_privacy_manifest "widget.manifest" "$WIDGET_DIR/PrivacyInfo.xcprivacy"
else
  fail "widget.embedded_appex" "Missing ChimmoWidget.appex at $WIDGET_DIR"
fi

echo "------------------------------------------------------------------"
if [[ "$FAILURES" -gt 0 ]]; then
  echo "AUDIT FAILED ($FAILURES violation(s))"
  exit 1
fi
echo "ALL INDEPENDENT BINARY PRIVACY & ZERO-NETWORK CHECKS PASSED (0 violations)"
