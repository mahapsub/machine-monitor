#!/bin/sh

set -eu

project_root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
configuration="${1:-debug}"

if [ "$configuration" = "release" ]; then
	build_directory="${project_root}/.build/arm64-apple-macosx/release"
	 swift_command="swift build -c release --product MachineMonitor"
else
	build_directory="${project_root}/.build/arm64-apple-macosx/debug"
	 swift_command="swift build --product MachineMonitor"
fi

cd "$project_root"
sh -c "$swift_command"

app_directory="${project_root}/.build/MachineMonitor.app"
mkdir -p "$app_directory/Contents/MacOS" "$app_directory/Contents/Resources"
cp "${build_directory}/MachineMonitor" "$app_directory/Contents/MacOS/MachineMonitor"
cp "${project_root}/Resources/Info.plist" "$app_directory/Contents/Info.plist"

# Re-sign the copied executable as an ad-hoc app so LaunchServices sees a
# coherent bundle instead of the SwiftPM executable's standalone signature.
codesign --force --deep --sign - "$app_directory" >/dev/null

echo "Built ${app_directory}"
