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
    digest=df6cc1aa1dab73ae61bfe9607a4cbcd8e9d8312f1c2792bc7234c2c3bb3b8893
    binary="$PWD/godot-bin/${prefix}_linux.x86_64"
    templates="$HOME/.local/share/godot/export_templates"
    ;;
  Windows)
    files+=(templates/windows_release_x86_64.exe templates/windows_release_x86_64_console.exe)
    editor=win64.exe
    digest=a7e86c1dcbf8a1846f5f26c3d35a2bdd222459b5fc74c52f13f4422941e38001
    binary="$PWD/godot-bin/${prefix}_win64_console.exe"
    templates="$(cygpath -u "$APPDATA")/Godot/export_templates"
    ;;
  macOS)
    files+=(templates/macos.zip)
    editor=macos.x86_64
    digest=257f25b6b488a922db01ada7bb417284d77b8655cde27bb7f52a2835db39fdde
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
b8469c093e25fab3b78c8e3e12474cd962550116ba363eac7bb83adc9c730c78  templates.tpz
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
