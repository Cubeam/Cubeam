#!/bin/zsh
# Builds dist/Cubeam.app, for Apple silicon only.
# OUT=folder, INFO=plist and CONFIG=debug let the update test build throwaway copies.
set -euo pipefail
cd "${0:A:h}/.."
VERSION="${VERSION:-0.26.0}"
flags=(-c "${CONFIG:-release}" --arch arm64)
swift build "${flags[@]}" --product Cubeam
swift build "${flags[@]}" --product MoveInHelper
products="$(swift build "${flags[@]}" --show-bin-path)"

app="${OUT:-dist}/Cubeam.app"
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" "$app/Contents/Frameworks"
cp "$products/Cubeam" "$app/Contents/MacOS/Cubeam"
cp -R Resources/Cubeam.icns Resources/Assets.car Resources/Music/*.m4a Resources/people.json Resources/{uz,ru,en}.lproj "$app/Contents/Resources/"
cp .build/artifacts/sparkle/Sparkle/LICENSE "$app/Contents/Resources/Sparkle-LICENSE.txt"
cp docs/licenses/homebrew-cask.txt "$app/Contents/Resources/homebrew-cask-LICENSE.txt"
sed "s/@VERSION@/$VERSION/" "${INFO:-Resources/Info.plist}" > "$app/Contents/Info.plist"
# macOS brings an ordinary app forward before its first line runs, and a test copy must never come forward (`StayBehind`).
if [[ "${CONFIG:-release}" == debug && -z "${CUBEAM_FRONT:-}" ]]; then plutil -replace LSBackgroundOnly -bool YES "$app/Contents/Info.plist"; fi
# The daily look at the disk. launchd learns of it only when the person turns it on.
id="$(plutil -extract CFBundleIdentifier raw "$app/Contents/Info.plist")"
# Only Cubeam itself asks our server for a new version: a test copy that did became the real app, id and all, and took over the menu bar. Without the key it never asks. The update test has a server of its own.
if [[ "$id" != uz.cubeam.app && "$(plutil -extract SUFeedURL raw "$app/Contents/Info.plist")" == https://cubeam.app/* ]]; then plutil -replace SUPublicEDKey -string "" "$app/Contents/Info.plist"; fi
mkdir -p "$app/Contents/Library/LaunchAgents"
sed "s/@ID@/$id/" Resources/watch.plist > "$app/Contents/Library/LaunchAgents/$id.watch.plist"
plutil -lint -s "$app/Contents/Library/LaunchAgents/$id.watch.plist"

# The menu bar app: the same program in a small bundle of its own, so that it can stay when the main app is closed.
menu="$app/Contents/Library/LoginItems/CubeamMenu.app"
mkdir -p "$menu/Contents/MacOS" "$menu/Contents/Resources"
cp "$products/Cubeam" "$menu/Contents/MacOS/CubeamMenu"
# What macOS says when the panel first connects a Bluetooth device.
cp -R Resources/{uz,ru,en}.lproj "$menu/Contents/Resources/"
sed -e "s/@ID@/$id/" -e "s/@VERSION@/$VERSION/" Resources/menu.plist > "$menu/Contents/Info.plist"
if [[ "${CONFIG:-release}" == debug && -z "${CUBEAM_FRONT:-}" ]]; then plutil -replace LSBackgroundOnly -bool YES "$menu/Contents/Info.plist"; fi
plutil -lint -s "$menu/Contents/Info.plist"

# What still belongs to the identifier the app had up to 0.23.0 is taken over by a program that carries it (Sources/MoveInHelper).
# macOS lets it unregister only what it holds itself, so it holds the old daily look and an empty menu bar app.
# macOS shows its file name in the list of permissions while a row of the old identifier is there.
before="uz.chinni.${id#uz.cubeam.}"
movein="$app/Contents/Helpers/Cubeam (eski).app"
inner="$movein/Contents/Library/LoginItems/Cubeam (eski).app"
for part in "$movein:$before" "$inner:$before.menu"; do
  mkdir -p "${part%%:*}/Contents/MacOS"
  cp "$products/MoveInHelper" "${part%%:*}/Contents/MacOS/MoveIn"
  sed -e "s/@ID@/${part#*:}/" -e "s/@VERSION@/$VERSION/" Resources/movein.plist > "${part%%:*}/Contents/Info.plist"
  for name in uz:eski ru:старый en:old; do
    mkdir -p "${part%%:*}/Contents/Resources/${name%%:*}.lproj"
    echo "\"CFBundleDisplayName\" = \"Cubeam (${name#*:})\";" > "${part%%:*}/Contents/Resources/${name%%:*}.lproj/InfoPlist.strings"
  done
done
mkdir -p "$movein/Contents/Library/LaunchAgents"
sed -e "s/@ID@/$before/" -e "s:MacOS/Cubeam:MacOS/MoveIn:" Resources/watch.plist > "$movein/Contents/Library/LaunchAgents/$before.watch.plist"

# The app is not sandboxed, so Sparkle needs neither its XPC services nor its headers.
sparkle="$app/Contents/Frameworks/Sparkle.framework"
ditto "$products/Sparkle.framework" "$sparkle"
rm -rf "$sparkle"/{XPCServices,Headers,PrivateHeaders,Modules} "$sparkle"/Versions/B/{XPCServices,Headers,PrivateHeaders,Modules}

# It comes for both processors, and half of it would never run.
for f in "$sparkle"/Versions/B/{Sparkle,Autoupdate,Updater.app/Contents/MacOS/Updater}; do lipo "$f" -thin arm64 -output "$f"; done

# Signs with the Developer ID in this Mac's keychain (scripts/identity.sh), else locally (as test copies are).
# With a local signature other Macs ask to confirm the first launch, and the hardened runtime
# has to stay off, because it refuses frameworks that carry no team.
identity="${CUBEAM_SIGN_IDENTITY:-}"
if [[ -z "$identity" ]]; then
  [[ "${CONFIG:-release}" == release ]] && identity="$(scripts/identity.sh)"
  identity="${identity:--}"
fi
sign=(codesign --force --sign "$identity")
[[ "$identity" == "Developer ID"* || "$identity" =~ '^[0-9A-Fa-f]{40}$' ]] && sign+=(--options runtime --timestamp)
"${sign[@]}" "$sparkle/Versions/B/Autoupdate" "$sparkle/Versions/B/Updater.app"
"${sign[@]}" "$sparkle"
"${sign[@]}" "$menu"
"${sign[@]}" "$inner"
"${sign[@]}" "$movein"
"${sign[@]}" "$app"
codesign --verify --strict --deep "$app"
du -sh "$app"
