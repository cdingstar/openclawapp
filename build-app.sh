#!/bin/bash
# 构建 OpenClawApp.app bundle
set -e

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
APP_NAME="OpenClaw"
BUNDLE="$SCRIPT_DIR/$APP_NAME.app"
BINARY_NAME="OpenClawApp"

echo "正在编译（release 模式）..."
swift build -c release --package-path "$SCRIPT_DIR" 2>&1

BINARY="$SCRIPT_DIR/.build/release/$BINARY_NAME"
if [ ! -f "$BINARY" ]; then
    echo "错误：未找到编译产物 $BINARY"
    exit 1
fi

echo "正在组装 .app bundle..."
rm -rf "$BUNDLE"
mkdir -p "$BUNDLE/Contents/MacOS"
mkdir -p "$BUNDLE/Contents/Resources"

cp "$BINARY" "$BUNDLE/Contents/MacOS/$BINARY_NAME"
cp "$SCRIPT_DIR/Info.plist" "$BUNDLE/Contents/Info.plist"

# 代码签名（ad-hoc）
codesign --force --deep --sign - "$BUNDLE" 2>/dev/null || true

echo ""
echo "构建完成：$BUNDLE"
echo ""
echo "运行方式："
echo "  open \"$BUNDLE\""
echo "  或直接双击 Finder 中的 $APP_NAME.app"
