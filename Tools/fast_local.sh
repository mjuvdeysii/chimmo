#!/bin/zsh
set -euo pipefail

export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

CONFIG_FILE="$HOME/.mosto_local.env"
[[ -f "$CONFIG_FILE" ]] && source "$CONFIG_FILE"

detect_team() {
  if [[ -n "${APPLE_TEAM_ID:-}" ]]; then
    echo "$APPLE_TEAM_ID"
    return
  fi
  local tid
  tid=$(security find-identity -v -p codesigning 2>/dev/null | sed -n 's/.*(\([A-Z0-9]\{10\}\)).*/\1/p' | head -n 1 || true)
  if [[ -z "$tid" ]]; then
    tid=$(defaults read com.apple.dt.Xcode IDEProvisioningTeams 2>/dev/null | sed -n 's/.*teamID = "\{0,1\}\([A-Z0-9]\{10\}\)"\{0,1\};.*/\1/p' | head -n 1 || true)
  fi
  if [[ -z "$tid" ]]; then
    echo "错误：未自动检测到 Apple Team ID（请确认 Xcode -> Settings -> Accounts 已登录 Apple 开发者账号）。" >&2
    echo "也可执行一次：echo 'APPLE_TEAM_ID=你的10位TeamID' >> ~/.mosto_local.env" >&2
    exit 1
  fi
  echo "$tid"
}

ensure_xcodeproj() {
  if command -v xcodegen >/dev/null 2>&1; then
    xcodegen generate --quiet
  elif [[ ! -d "Chimmo.xcodeproj" ]]; then
    echo "错误：未找到 xcodegen 且本地尚无 Chimmo.xcodeproj。请先执行一次: brew install xcodegen" >&2
    exit 1
  fi
}

pick_simulator_udid() {
  xcrun simctl list devices available -j | python3 -c '
import json, re, sys
d = json.load(sys.stdin).get("devices", {})
cands = []
for rt, devs in d.items():
    if "iOS" not in rt:
        continue
    for x in devs:
        if x.get("isAvailable") and "iPhone" in x.get("name", ""):
            ver = tuple(int(n) for n in re.findall(r"\d+", rt))
            is_pro_or_base = 1 if re.fullmatch(r"iPhone \d+( Pro)?", x["name"]) else 0
            cands.append((ver, is_pro_or_base, x["name"], x["udid"]))
cands.sort()
if not cands:
    sys.exit(1)
print(cands[-1][3])
'
}

compute_build_number() {
  if [[ -n "${BUILD_NUMBER_OVERRIDE:-}" ]]; then
    echo "$BUILD_NUMBER_OVERRIDE"
    return
  fi
  if [[ -f ".git/shallow" ]]; then
    echo "==> 检测到本地仓库为浅克隆（.git/shallow），正在补全提交历史以计算单调 Build 号..." >&2
    git fetch --unshallow origin
  fi
  if [[ -f ".git/shallow" ]]; then
    echo "错误：本地仓库仍为浅克隆，请先执行 git fetch --unshallow origin。" >&2
    exit 1
  fi
  local base_num
  base_num=$((220 + $(git rev-list --count HEAD)))
  if [[ -n "${ASC_KEY_PATH:-}" && -f "${ASC_KEY_PATH:-}" && -n "${ASC_KEY_ID:-}" && -n "${ASC_ISSUER_ID:-}" ]]; then
    python3 Tools/asc.py next-build-number app.chimmo --min "$base_num" --key-path "$ASC_KEY_PATH" 2>/dev/null || echo "$base_num"
  else
    echo "$base_num"
  fi
}

cmd_test() {
  echo "==> [极速静态与合规门禁] 校验零 Emoji、零联网、Apple 1.4.1 非医疗文案、双语词表、图标像素规格与 JS/Python 门禁（约 2 秒）"
  python3 Tools/ci_guard.py
  echo "==> 静态合规门禁全绿！如需完整模拟器单元测试请跑: zsh Tools/fast_local.sh gate"
}

cmd_gate() {
  cmd_test
  ensure_xcodeproj

  local sim_udid
  sim_udid="$(pick_simulator_udid || true)"
  if [[ -z "$sim_udid" ]]; then
    echo "错误：未找到可用的 iPhone 模拟器，请在 Xcode -> Settings -> Components 安装一个 iOS Simulator。" >&2
    exit 1
  fi
  echo "==> [模拟器编译 + 35 项 XCTest 全量测试 + 零警告门禁] Simulator UDID: $sim_udid"
  xcrun simctl boot "$sim_udid" 2>/dev/null || true

  local test_log="/tmp/chimmo_gate_test.log"
  rm -f "$test_log"
  if ! xcodebuild test \
    -project Chimmo.xcodeproj \
    -scheme Chimmo \
    -destination "id=$sim_udid" \
    CODE_SIGNING_ALLOWED=NO > "$test_log" 2>&1; then
    grep -E "error:|Test Case.*failed|\*\* " "$test_log" >&2 || tail -n 40 "$test_log" >&2
    exit 1
  fi
  grep -E "Test Case.*passed|\*\* " "$test_log" | tail -n 12 || true
  python3 Tools/ci_guard.py --build-log "$test_log" --require-tests

  echo "==> [真机 Release 无签名编译校验] 验证主应用与 ChimmoWidget 扩展零错误编译"
  local rel_log="/tmp/chimmo_gate_release.log"
  if ! xcodebuild build \
    -project Chimmo.xcodeproj \
    -scheme Chimmo \
    -configuration Release \
    -destination 'generic/platform=iOS' \
    CODE_SIGNING_ALLOWED=NO \
    CODE_SIGNING_REQUIRED=NO > "$rel_log" 2>&1; then
    grep -E "error:|\*\* " "$rel_log" >&2 || tail -n 30 "$rel_log" >&2
    exit 1
  fi
  echo "==> 咩哞本地全量门禁全绿！可放心 git push（零 GitHub Actions 额度消耗）或直传 TestFlight（zsh Tools/fast_local.sh tf）。"
}

cmd_phone() {
  ensure_xcodeproj
  local team
  team="$(detect_team)"
  echo "==> Team ID: $team"
  echo "==> 查找已连接或同一 Wi-Fi 配对的 iPhone..."

  local udid=""
  local dev_json="/tmp/chimmo_devicectl.json"
  rm -f "$dev_json"
  if xcrun devicectl list devices --json-output "$dev_json" >/dev/null 2>&1 && [[ -f "$dev_json" ]]; then
    udid=$(python3 - "$dev_json" <<'PY'
import json, sys
data = json.load(open(sys.argv[1]))
for d in data.get("result", {}).get("devices", []):
    hw = d.get("hardwareProperties", {})
    conn = d.get("connectionProperties", {})
    if hw.get("reality") == "physical" and hw.get("platform") == "iOS":
        if conn.get("pairingState") == "paired":
            print(hw.get("udid") or d.get("identifier", ""))
            break
PY
)
  fi
  if [[ -z "${udid:-}" ]]; then
    udid=$(xcrun xctrace list devices 2>&1 | grep -E "iPhone.*\([0-9]+\.[0-9]+" | grep -v "Simulator" | head -n 1 | sed -E 's/.*\(([0-9A-Fa-f-]+)\)[[:space:]]*$/\1/' || true)
  fi
  if [[ -z "$udid" ]]; then
    echo "错误：未找到已连接的 iPhone。请先用数据线连一下手机并在手机上点信任，或确保与 Mac 在同一 Wi-Fi。" >&2
    exit 1
  fi

  echo "==> 目标真机 UDID: $udid"
  local app_path="/tmp/chimmo_dd/Build/Products/Release-iphoneos/Chimmo.app"
  rm -rf "$app_path"
  echo "==> 编译 Release 包并自动签名..."
  local build_log="/tmp/chimmo_phone_build.log"
  if ! xcodebuild -project Chimmo.xcodeproj -scheme Chimmo \
    -configuration Release \
    -destination "id=$udid" \
    -derivedDataPath /tmp/chimmo_dd \
    DEVELOPMENT_TEAM="$team" \
    -allowProvisioningUpdates \
    -allowProvisioningDeviceRegistration \
    build > "$build_log" 2>&1; then
    grep -E "error:|\*\* " "$build_log" >&2 || tail -n 30 "$build_log" >&2
    exit 1
  fi
  grep -E "\*\* " "$build_log" || true

  if [[ ! -d "$app_path" ]]; then
    echo "错误：未找到编译产物 $app_path" >&2
    exit 1
  fi
  echo "==> 直装到 iPhone..."
  xcrun devicectl device install app --device "$udid" "$app_path"
  echo "==> 完成！《咩哞 · Mie & Mou》新版已直装到手机（零等待 TestFlight、零 GitHub 额度消耗）。"
}

cmd_tf() {
  cmd_test
  ensure_xcodeproj

  local team build_num
  team="$(detect_team)"
  build_num="$(compute_build_number)"
  echo "==> Team ID: $team | 统一单调 Build 号: $build_num"

  rm -rf /tmp/chimmo_tf && mkdir -p /tmp/chimmo_tf
  echo "==> [1/3] 本机 M1 极速 Archive (Release)..."
  local archive_log="/tmp/chimmo_tf/archive.log"
  if ! xcodebuild archive \
    -project Chimmo.xcodeproj \
    -scheme Chimmo \
    -configuration Release \
    -destination 'generic/platform=iOS' \
    -archivePath /tmp/chimmo_tf/Chimmo.xcarchive \
    DEVELOPMENT_TEAM="$team" \
    CURRENT_PROJECT_VERSION="$build_num" \
    CODE_SIGNING_ALLOWED=NO \
    CODE_SIGNING_REQUIRED=NO > "$archive_log" 2>&1; then
    grep -E "error:|\*\* " "$archive_log" >&2 || tail -n 30 "$archive_log" >&2
    exit 1
  fi
  grep -E "\*\* " "$archive_log" || true

  local app_dir="/tmp/chimmo_tf/Chimmo.xcarchive/Products/Applications/Chimmo.app"
  if [[ ! -d "$app_dir" ]]; then
    echo "错误：Archive 失败，未找到 $app_dir" >&2
    exit 1
  fi
  for appex in "$app_dir"/PlugIns/*.appex; do
    [[ -d "$appex" ]] && codesign -f -s - --entitlements ChimmoWidget/ChimmoWidget.entitlements "$appex" >/dev/null 2>&1 || true
  done
  codesign -f -s - --entitlements Chimmo/Resources/Chimmo.entitlements "$app_dir" >/dev/null 2>&1 || true

  echo "==> [2/3] Mach-O 二进制零联网与隐私清单门禁审计..."
  bash Tools/verify_chimmo_ipa.sh "$app_dir"

  cat > /tmp/chimmo_tf/ExportOptions.plist <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>method</key><string>app-store-connect</string>
  <key>destination</key><string>upload</string>
  <key>teamID</key><string>${team}</string>
  <key>signingStyle</key><string>automatic</string>
  <key>manageAppVersionAndBuildNumber</key><false/>
</dict></plist>
PLIST

  local auth_args=(-allowProvisioningUpdates)
  if [[ -n "${ASC_KEY_PATH:-}" && -f "${ASC_KEY_PATH:-}" && -n "${ASC_KEY_ID:-}" && -n "${ASC_ISSUER_ID:-}" ]]; then
    auth_args+=(-authenticationKeyPath "$ASC_KEY_PATH" -authenticationKeyID "$ASC_KEY_ID" -authenticationKeyIssuerID "$ASC_ISSUER_ID")
  fi

  echo "==> [3/3] 本机直传 TestFlight（零 GitHub Actions 额度消耗）..."
  local export_log="/tmp/chimmo_tf/export.log"
  xcodebuild -exportArchive \
    -archivePath /tmp/chimmo_tf/Chimmo.xcarchive \
    -exportOptionsPlist /tmp/chimmo_tf/ExportOptions.plist \
    -exportPath /tmp/chimmo_tf/export \
    "${auth_args[@]}" > "$export_log" 2>&1 || true
  grep -E "error:|Upload|\*\* " "$export_log" || true

  if grep -q "EXPORT SUCCEEDED" "$export_log"; then
    echo "==> TestFlight 直传成功（Build $build_num），Apple 处理完成后约 5–15 分钟会出现在 TestFlight。"
    if [[ -n "${ASC_KEY_PATH:-}" && -f "${ASC_KEY_PATH:-}" && -n "${ASC_KEY_ID:-}" && -n "${ASC_ISSUER_ID:-}" ]]; then
      echo "==> 检测到本机 ASC API Key，正在同步双语 TestFlight 测试说明..."
      local ver
      ver=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "$app_dir/Info.plist" 2>/dev/null || echo "3.1.0")
      python3 Tools/asc.py sync-whats-new \
        --bundle-id app.chimmo \
        --build "$build_num" \
        --version "$ver" \
        --changelog CHANGELOG.md \
        --locales zh-Hans,en-US \
        --key-path "$ASC_KEY_PATH" || true
    fi
  elif grep -qE "Redundant Binary Upload|already uploaded a build with build number" "$export_log"; then
    echo "==> Build $build_num 已上传过 App Store Connect。如需在同一提交重传，可指定 BUILD_NUMBER_OVERRIDE=$((build_num + 1)) zsh Tools/fast_local.sh tf"
  else
    echo "错误：TestFlight 导出上传失败，详情如下：" >&2
    tail -n 35 "$export_log" >&2
    exit 1
  fi
}

case "${1:-}" in
  test)  cmd_test ;;
  gate)  cmd_gate ;;
  phone) cmd_phone ;;
  tf)    cmd_tf ;;
  *)
    echo "用法（与 Mosto键盘 1:1 一致，零 GitHub Actions 额度消耗）:"
    echo "  zsh Tools/fast_local.sh test   # 2秒极速静态合规、双语词表、图标像素与零联网门禁"
    echo "  zsh Tools/fast_local.sh gate   # 完整模拟器 35 项 XCTest + 零警告 + 真机 Release 编译门禁"
    echo "  zsh Tools/fast_local.sh phone  # 30-45秒直装到真机 iPhone（零等待 TestFlight）"
    echo "  zsh Tools/fast_local.sh tf     # 1-2分钟本机直传 TestFlight（Mach-O 审计 + 自动签名直传）"
    exit 1
    ;;
esac
