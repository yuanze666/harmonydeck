#!/usr/bin/env bash
# Read-only HarmonyOS/hdc compatibility probe.
# Usage:
#   ./scripts/diagnose.sh              # inspect device and available commands
#   ./scripts/diagnose.sh --capture    # also take one screenshot to /tmp
set -u

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
CAPTURE=0
[[ "${1:-}" == "--capture" ]] && CAPTURE=1

HDC="${HDC:-}"
if [[ -z "$HDC" ]]; then
  for candidate in \
    "/Applications/DevEco-Studio.app/Contents/sdk/default/openharmony/toolchains/hdc" \
    "$HOME/Applications/DevEco-Studio.app/Contents/sdk/default/openharmony/toolchains/hdc" \
    "$HOME/Library/Huawei/Sdk/openharmony/toolchains/hdc" \
    "$(command -v hdc 2>/dev/null || true)"
  do
    if [[ -n "$candidate" && -x "$candidate" ]]; then
      HDC="$candidate"
      break
    fi
  done
fi

if [[ -z "$HDC" || ! -x "$HDC" ]]; then
  echo "未找到 hdc。请安装 DevEco Studio，或设置 HDC=/path/to/hdc。" >&2
  exit 1
fi

echo "HDC: $HDC"
"$HDC" -v
echo
echo "== targets =="
"$HDC" list targets -v
echo

TARGET="${HDC_TARGET:-}"
if [[ -z "$TARGET" ]]; then
  TARGET="$("$HDC" list targets -v 2>/dev/null | awk 'NR==1 {print $1}' | tr -d '\r')"
fi
if [[ -z "$TARGET" || "$TARGET" == "[Empty]" ]]; then
  echo "没有已连接/已授权的设备。请连接手机并在手机上允许 USB 调试。"
  exit 2
fi
echo "== target: $TARGET =="

shell() {
  echo "\$ $1"
  "$HDC" -t "$TARGET" shell "$1" 2>&1 | sed 's/^/  /'
  echo
}

shell "param get const.product.model"
shell "param get const.product.brand"
shell "param get const.ohos.fullname"
shell "param get const.ohos.apiversion"
shell "uitest --version"
shell "SP_daemon -screen"
shell "command -v snapshot_display"
shell "command -v uitest"
shell "command -v uinput"

if [[ "$CAPTURE" == "1" ]]; then
  echo "== capture probe =="
  LOCAL="/tmp/harmonydeck-probe-$$.jpg"
  "$HDC" -t "$TARGET" shell "snapshot_display -f /data/local/tmp/harmonydeck_probe.jpeg" 2>&1 | sed 's/^/  /'
  if "$HDC" -t "$TARGET" file recv /data/local/tmp/harmonydeck_probe.jpeg "$LOCAL" >/dev/null 2>&1; then
    sips -g pixelWidth -g pixelHeight "$LOCAL" 2>/dev/null
    echo "截图：$LOCAL"
  else
    echo "snapshot_display 取图失败；应用已不使用截图模式，请查看 H.264 日志。"
  fi
  "$HDC" -t "$TARGET" shell "rm -f /data/local/tmp/harmonydeck_probe.jpeg" >/dev/null 2>&1 || true
fi

echo "完成。HarmonyDeck 只使用 H.264 流，不依赖 snapshot_display。"
