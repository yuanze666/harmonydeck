#!/usr/bin/env bash
# Build HarmonyDeck.app for Apple Silicon macOS.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

export CLANG_MODULE_CACHE_PATH="$ROOT/.build/clang-cache"
export SWIFTPM_MODULECACHE_OVERRIDE="$ROOT/.build/swiftpm-module-cache"
export XDG_CACHE_HOME="$ROOT/.build/xdg-cache"
mkdir -p "$CLANG_MODULE_CACHE_PATH" "$SWIFTPM_MODULECACHE_OVERRIDE" "$XDG_CACHE_HOME"

echo "==> javac 60fps bridge"
DEVECO_JAR="/Applications/DevEco-Studio.app/Contents/plugins/screen-mirroring/lib/hosScrcpy-1.0.20-beta.jar"
DEVECO_LIB="/Applications/DevEco-Studio.app/Contents/plugins/harmony/lib"
if [[ -x /usr/bin/javac && -f "$DEVECO_JAR" ]]; then
  /usr/bin/javac -cp "$DEVECO_JAR:$DEVECO_LIB/*" -d bridge bridge/HosStream.java || true
fi

echo "==> swift build (release)"
swift build \
  -c release \
  --disable-sandbox \
  --scratch-path .build \
  --cache-path .build/cache \
  --config-path .build/config

BIN_DIR="$(swift build -c release --disable-sandbox --scratch-path .build --cache-path .build/cache --config-path .build/config --show-bin-path)"
BIN="$BIN_DIR/HarmonyDeck"
if [[ ! -x "$BIN" ]]; then
  echo "找不到编译产物：$BIN" >&2
  exit 1
fi

APP="$ROOT/dist/HarmonyDeck.app"
case "$APP" in
  "$ROOT"/dist/*) ;;
  *) echo "拒绝操作意外的路径：$APP" >&2; exit 1 ;;
esac
echo "==> 打包 $APP"
rm -rf -- "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/HarmonyDeck"
chmod +x "$APP/Contents/MacOS/HarmonyDeck"
cp "$ROOT/Resources/Info.plist" "$APP/Contents/Info.plist"
cp "$ROOT/Resources/AppIcon.icns" "$APP/Contents/Resources/AppIcon.icns"
mkdir -p "$APP/Contents/Resources/java"
rm -f "$APP/Contents/Resources/java/HosStream"*.class
if [[ -f "$ROOT/bridge/HosStream.class" ]]; then
  cp "$ROOT"/bridge/HosStream*.class "$APP/Contents/Resources/java/"
else
  echo "警告：缺少 bridge/HosStream.class，60fps 模式将回退到截图模式" >&2
fi

echo "==> ad-hoc 签名"
codesign --force --deep --sign - "$APP" >/dev/null 2>&1 || {
  echo "codesign 失败，但 app 仍可在本机运行（右键 → 打开）" >&2
}

ZIP="$ROOT/dist/HarmonyDeck-0.1.0-macos-arm64.zip"
rm -f -- "$ZIP"
ditto --norsrc --noextattr -c -k --keepParent "$APP" "$ZIP"

echo
echo "完成："
echo "  $APP"
echo "  $ZIP"
echo "首次打开如被 Gatekeeper 拦截，请右键 App → 打开。"
