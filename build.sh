#!/bin/zsh
set -e
cd "$(dirname "$0")"
APP=KeepAwake.app
rm -rf $APP
mkdir -p $APP/Contents/MacOS
swiftc -O *.swift -import-objc-header Bridge.h -o $APP/Contents/MacOS/KeepAwake
cat > $APP/Contents/Info.plist <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleName</key><string>KeepAwake</string>
<key>CFBundleIdentifier</key><string>dev.local.keepawake</string>
<key>CFBundleIconFile</key><string>AppIcon</string>
<key>CFBundleExecutable</key><string>KeepAwake</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>LSUIElement</key><true/>
</dict></plist>
EOF
mkdir -p $APP/Contents/Resources
if [ ! -f AppIcon.icns ]; then
  swiftc tools/make_icon.swift -o /tmp/make_icon_ka && /tmp/make_icon_ka /tmp/AppIcon.iconset && iconutil -c icns /tmp/AppIcon.iconset -o AppIcon.icns
fi
cp AppIcon.icns $APP/Contents/Resources/AppIcon.icns
mkdir -p $APP/Contents/Resources/Fonts
# font FZ Poppins không nằm trong repo; không có thì app dùng font hệ thống
if ls fonts/*.ttf >/dev/null 2>&1; then cp fonts/*.ttf $APP/Contents/Resources/Fonts/; fi
codesign --force -s - $APP
echo built $APP
