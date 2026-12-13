#!/usr/bin/env bash
set -euo pipefail

cd "$RUNNER_TEMP"
prefix="Godot_v${GODOT_VERSION}-stable"
base="https://github.com/godotengine/godot-builds/releases/download/${GODOT_VERSION}-stable"
files=(templates/version.txt templates/icudt_godot.dat)
case "$RUNNER_OS" in
  Linux)
    files+=(templates/linux_release.x86_64)
    editor=linux.x86_64
    digest=cadd3204e728a35d3f13adb7fd0d7902636b79f6b95c40c265eb73b6c35329e4
    binary="$PWD/godot-bin/${prefix}_linux.x86_64"
    templates="$HOME/.local/share/godot/export_templates"
    ;;
  Windows)
    files+=(templates/windows_release_x86_64.exe templates/windows_release_x86_64_console.exe)
    editor=win64.exe
    digest=731980f9608d61333e5baf54a2ef17210acc7a538446c0cb9969f002aca1e953
    binary="$PWD/godot-bin/${prefix}_win64_console.exe"
    templates="$(cygpath -u "$APPDATA")/Godot/export_templates"
    ;;
  macOS)
    files+=(templates/macos.zip)
    editor=macos.universal
    digest=c58a24e31d720be9d62f60cb5627c4e695fb72f21b0cfe1bc9ccaa9a3b3ba63e
    binary="$PWD/godot-bin/Godot.app/Contents/MacOS/Godot"
    templates="$HOME/Library/Application Support/Godot/export_templates"
    ;;
  *) exit 1 ;;
esac

curl --fail --location --retry 3 --output editor.zip "$base/${prefix}_${editor}.zip"
curl --fail --location --retry 3 --output templates.tpz "$base/${prefix}_export_templates.tpz"
checksum=(sha256sum)
if [[ "$RUNNER_OS" == macOS ]]; then checksum=(shasum -a 256); fi
"${checksum[@]}" -c <<SUMS
$digest  editor.zip
f298490b8d44d934be425a5a65a51bf15f422428b229a06a6e11d9ffea248011  templates.tpz
SUMS

if [[ "$RUNNER_OS" == Windows ]]; then
  windows_tar="$(cygpath -u "${SystemRoot:-${SYSTEMROOT:-C:/Windows}}")/System32/tar.exe"
  mkdir -p godot-bin
  "$windows_tar" -xf editor.zip -C godot-bin
  "$windows_tar" -xf templates.tpz "${files[@]}"
else
  unzip -q editor.zip -d godot-bin
  unzip -q templates.tpz "${files[@]}"
fi
mkdir -p "$templates"
mv templates "$templates/${GODOT_VERSION}.stable"
"$binary" --version
echo "GODOT_BIN=$binary" >> "$GITHUB_ENV"
