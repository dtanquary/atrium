#!/bin/sh
# Remakes the window a release's disk image opens with, which release.sh copies into the image: the picture behind it
# (background.jpg, drawn by background.swift) and its layout (DS_Store: size, icons' places, picture), which only
# Finder writes, so it lays the window out on a small stand-in image. Run it after changing either, look at the
# window it leaves open, and commit both files. Finder's layout holds for any image named Atrium.
set -e
cd "$(dirname "$0")"
[ ! -e /Volumes/Atrium ] || { echo "Eject the Atrium disk image first: the stand-in needs its name"; exit 1; }
swift background.swift ../docs/images/flowing-gradient.jpg background.jpg

# In /tmp, and not a folder of the user's: Finder writes the image's path into the layout, which everyone gets.
rm -rf /tmp/atrium-dmg
mkdir -p /tmp/atrium-dmg/window/.background /tmp/atrium-dmg/window/Atrium.app/Contents/Resources /tmp/atrium-dmg/volume
cd /tmp/atrium-dmg
cp "$OLDPWD/background.jpg" window/.background/
cp "$OLDPWD/../Sources/Atrium/Resources/AppIcon.icns" window/Atrium.app/Contents/Resources/
plutil -create xml1 window/Atrium.app/Contents/Info.plist
plutil -insert CFBundleIconFile -string AppIcon window/Atrium.app/Contents/Info.plist
plutil -insert CFBundlePackageType -string APPL window/Atrium.app/Contents/Info.plist
ln -s /Applications window/Applications
hdiutil create -srcfolder window -volname Atrium -fs APFS -format UDRW layout.dmg >/dev/null
hdiutil attach -quiet -noverify -noautoopen layout.dmg
osascript <<'END'
tell application "Finder" to tell disk "Atrium"
    open
    set current view of container window to icon view
    tell container window
        set toolbar visible to false
        set statusbar visible to false
        set pathbar visible to false
        set bounds to {300, 200, 960, 620}
    end tell
    set options to icon view options of container window
    set arrangement of options to not arranged
    set icon size of options to 128
    set text size of options to 13
    set background picture of options to file ".background:background.jpg"
    set position of item "Atrium.app" to {170, 226}
    set position of item "Applications" to {490, 226}
    update without registering applications
    delay 1
    close
    delay 1
    eject -- Finder writes the layout as the image goes, not before
end tell
END
i=0; while [ -e /Volumes/Atrium ]; do [ $i -lt 40 ] || { echo "The stand-in image won't eject"; exit 1; }; sleep 0.25; i=$((i + 1)); done
hdiutil attach -quiet -readonly -nobrowse -noverify -mountpoint volume layout.dmg
cp volume/.DS_Store "$OLDPWD/DS_Store"
hdiutil detach -quiet volume
LC_ALL=C grep -q icvpblob "$OLDPWD/DS_Store" || { echo "Finder didn't save the layout: run it again"; exit 1; }
hdiutil attach -quiet -readonly -noverify layout.dmg
open /Volumes/Atrium
