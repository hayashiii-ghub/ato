#!/usr/bin/env bash
set -euo pipefail
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"
source "$ROOT_DIR/script/build-metadata.sh"
export SDKROOT="$(xcrun --sdk macosx --show-sdk-path)"
swift build -c "$CONFIGURATION"
BIN_DIR="$(swift build -c "$CONFIGURATION" --show-bin-path)"
APP="$ROOT_DIR/dist/ato?.app"
WIDGET="$APP/Contents/PlugIns/ato? Widget.appex"
rm -rf "$APP"
mkdir -p "$APP/Contents/Helpers" "$APP/Contents/MacOS" "$APP/Contents/Resources" "$WIDGET/Contents/MacOS" "$WIDGET/Contents/Resources"
cp "$BIN_DIR/AtoApp" "$APP/Contents/MacOS/ato?"
cp "$BIN_DIR/AtoStatusline" "$APP/Contents/Helpers/ato-statusline"
cp "$BIN_DIR/ato" "$APP/Contents/Helpers/ato"
cp "$BIN_DIR/AtoBudgetHook" "$APP/Contents/Helpers/ato-budget-hook"
cp "$BIN_DIR/AtoWidget" "$WIDGET/Contents/MacOS/ato? Widget"
usage_embed_sparkle "$ROOT_DIR" "$APP"
cp -R "$BIN_DIR/Ato_AtoCore.bundle" "$APP/Contents/Resources/"
cp -R "$BIN_DIR/Ato_AtoCore.bundle" "$WIDGET/Contents/Resources/"
cp LICENSE THIRD_PARTY_NOTICES.md Assets/SettingsWordmark.svg Assets/MenuBarTemplate.svg "$APP/Contents/Resources/"
cp -R Assets/Mobile "$APP/Contents/Resources/"
cp Assets/SettingsWordmark.svg site/public/assets/{favicon.svg,favicon-32.png,favicon-32-dark.png,apple-touch-icon.png,apple-touch-icon-dark.png} \
  Sources/AtoCore/Resources/{codex,claude,grokBot,gemini}.svg "$APP/Contents/Resources/Mobile/"
mkdir -p "$APP/Contents/Resources/Skills"
cp -R "$ROOT_DIR/Skills/ato-budget" "$APP/Contents/Resources/Skills/"
"$ROOT_DIR/script/icon.sh" "$APP/Contents/Resources/AppIcon.icns"
cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>work.hayashigoto.ato</string>
<key>CFBundleExecutable</key><string>ato?</string>
<key>CFBundleName</key><string>ato?</string>
<key>CFBundleDisplayName</key><string>ato?</string>
<key>SUBundleName</key><string>ato?</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleIconFile</key><string>AppIcon</string>
<key>CFBundleIconName</key><string>AppIcon</string>
<key>CFBundleShortVersionString</key><string>0.0.0</string>
<key>CFBundleVersion</key><string>1</string>
<key>LSMinimumSystemVersion</key><string>26.0</string>
<key>LSUIElement</key><true/>
<key>NSPrincipalClass</key><string>NSApplication</string>
<key>NSHighResolutionCapable</key><true/>
<key>CFBundleURLTypes</key><array><dict>
<key>CFBundleURLName</key><string>work.hayashigoto.ato.usage</string>
<key>CFBundleURLSchemes</key><array><string>ato</string></array>
</dict></array>
</dict></plist>
PLIST
cat > "$WIDGET/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>work.hayashigoto.ato.Widget</string>
<key>CFBundleExecutable</key><string>ato? Widget</string>
<key>CFBundleName</key><string>ato?</string>
<key>CFBundleDisplayName</key><string>ato?</string>
<key>CFBundlePackageType</key><string>XPC!</string>
<key>CFBundleInfoDictionaryVersion</key><string>6.0</string>
<key>CFBundleSupportedPlatforms</key><array><string>MacOSX</string></array>
<key>CFBundleShortVersionString</key><string>0.0.0</string>
<key>CFBundleVersion</key><string>1</string>
<key>LSMinimumSystemVersion</key><string>26.0</string>
<key>NSAppTransportSecurity</key><dict><key>NSAllowsLocalNetworking</key><true/></dict>
<key>NSExtension</key><dict><key>NSExtensionPointIdentifier</key><string>com.apple.widgetkit-extension</string></dict>
</dict></plist>
PLIST
for BUNDLE in "$APP" "$WIDGET"; do
  # Localize the visible brand while retaining existing helper and update paths.
  /usr/bin/plutil -insert CFBundleDevelopmentRegion -string en "$BUNDLE/Contents/Info.plist"
  for LANGUAGE in en ja; do
    mkdir -p "$BUNDLE/Contents/Resources/$LANGUAGE.lproj"
    cat > "$BUNDLE/Contents/Resources/$LANGUAGE.lproj/InfoPlist.strings" <<'STRINGS'
"CFBundleName" = "ato?";
"CFBundleDisplayName" = "ato?";
STRINGS
  done
  /usr/bin/plutil -replace CFBundleShortVersionString -string "$APP_VERSION" "$BUNDLE/Contents/Info.plist"
  /usr/bin/plutil -replace CFBundleVersion -string "$APP_BUILD" "$BUNDLE/Contents/Info.plist"
  /usr/bin/plutil -insert AtoSourceRevision -string "$SOURCE_REVISION" "$BUNDLE/Contents/Info.plist"
  /usr/bin/plutil -insert AtoSourceDirty -bool "$SOURCE_DIRTY" "$BUNDLE/Contents/Info.plist"
  /usr/bin/plutil -insert AtoBuildConfiguration -string "$CONFIGURATION" "$BUNDLE/Contents/Info.plist"
done
/usr/bin/plutil -insert SUScheduledCheckInterval -integer 21600 "$APP/Contents/Info.plist"
/usr/bin/plutil -insert SUFeedURL -string "$SPARKLE_FEED_URL" "$APP/Contents/Info.plist"
if [[ -n "$SPARKLE_PUBLIC_ED_KEY" ]]; then
  /usr/bin/plutil -insert SUPublicEDKey -string "$SPARKLE_PUBLIC_ED_KEY" "$APP/Contents/Info.plist"
else
  /usr/bin/plutil -insert SUEnableAutomaticChecks -bool false "$APP/Contents/Info.plist"
fi
usage_sign_sparkle "$APP"
codesign "${SIGNING_ARGS[@]}" --entitlements "$ROOT_DIR/Assets/Widget.entitlements" "$WIDGET"
codesign "${SIGNING_ARGS[@]}" "$APP/Contents/Helpers/ato-statusline"
codesign "${SIGNING_ARGS[@]}" "$APP/Contents/Helpers/ato"
codesign "${SIGNING_ARGS[@]}" "$APP/Contents/Helpers/ato-budget-hook"
codesign "${SIGNING_ARGS[@]}" "$APP"
codesign --verify --deep --strict "$APP"
echo "$APP"
