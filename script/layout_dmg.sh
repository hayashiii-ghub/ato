#!/bin/bash
set -euo pipefail

mount_dir="$1"
bundle="$2"
mkdir -p "$mount_dir/.background"
swift - "$mount_dir/.background/background.png" <<'SWIFT'
import AppKit

// Finder can put a white canvas behind the picture even on a Mac in dark mode.
let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 1160, pixelsHigh: 768,
    bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
    colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
let context = NSGraphicsContext(bitmapImageRep: bitmap)!.cgContext
context.clear(CGRect(x: 0, y: 0, width: 1160, height: 768))
context.translateBy(x: 580, y: 768 - 2 * 128)
context.scaleBy(x: 2, y: 2)
context.setStrokeColor(red: 0.44, green: 0.48, blue: 0.54, alpha: 1)
context.setLineWidth(5)
context.setLineCap(.round)
context.setLineJoin(.round)
context.move(to: CGPoint(x: -26, y: 0))
context.addLine(to: CGPoint(x: 26, y: 0))
context.move(to: CGPoint(x: 10, y: 16))
context.addLine(to: CGPoint(x: 26, y: 0))
context.addLine(to: CGPoint(x: 10, y: -16))
context.strokePath()
bitmap.size = NSSize(width: 580, height: 384)
try bitmap.representation(using: .png, properties: [:])!
    .write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
SWIFT

osascript - "$mount_dir" "$bundle" <<'APPLESCRIPT'
on run argv
  set mountPath to item 1 of argv
  set appFile to item 2 of argv
  set volumeFolder to POSIX file mountPath as alias
  set backgroundImage to POSIX file (mountPath & "/.background/background.png") as alias
  tell application "Finder"
    tell folder volumeFolder
      open
      set current view of container window to icon view
      set toolbar visible of container window to false
      set statusbar visible of container window to false
      set bounds of container window to {120, 120, 700, 440}
      tell icon view options of container window
        set arrangement to not arranged
        set icon size to 96
        set text size to 16
        set background picture to backgroundImage
      end tell
      set position of item appFile to {170, 128}
      set position of item "Applications" to {410, 128}
      update without registering applications
      close container window
    end tell
  end tell
end run
APPLESCRIPT

# Finder persists the window asynchronously. Do not seal a volume without the background reference.
for attempt in {1..20}; do
  if LC_ALL=C grep -aFq 'background.png' "$mount_dir/.DS_Store" 2>/dev/null; then exit 0; fi
  sleep 0.25
done
echo "Finder did not save the disk image background." >&2
exit 1
