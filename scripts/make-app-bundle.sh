#!/bin/bash
# 将 SPM 构建的二进制包装成标准 .app bundle，避免启动时出现命令行窗口

set -e

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
CONFIG="${1:-debug}"  # debug 或 release
ARCH="arm64-apple-macosx"

BINARY="$PROJECT_DIR/.build/$ARCH/$CONFIG/OpenClawApp"
APP_BUNDLE="$PROJECT_DIR/OpenClawApp.app"

if [ ! -f "$BINARY" ]; then
    echo "错误：找不到二进制文件: $BINARY"
    echo "请先运行: swift build -c $CONFIG"
    exit 1
fi

echo "正在创建 .app bundle..."

# 清理旧的 bundle
rm -rf "$APP_BUNDLE"

# 创建目录结构
mkdir -p "$APP_BUNDLE/Contents/MacOS"
mkdir -p "$APP_BUNDLE/Contents/Resources"

# 复制二进制
cp "$BINARY" "$APP_BUNDLE/Contents/MacOS/OpenClawApp"

# 生成 Info.plist
cat > "$APP_BUNDLE/Contents/Info.plist" << 'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key>
    <string>OpenClawApp</string>
    <key>CFBundleIdentifier</key>
    <string>com.cding.OpenClawApp</string>
    <key>CFBundleName</key>
    <string>OpenClawApp</string>
    <key>CFBundleDisplayName</key>
    <string>OpenClaw</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>1.0</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSPrincipalClass</key>
    <string>NSApplication</string>
</dict>
</plist>
EOF

echo "✓ 创建完成: $APP_BUNDLE"
echo ""
echo "启动方式:"
echo "  open \"$APP_BUNDLE\""
