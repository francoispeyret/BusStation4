#!/bin/sh
# A signed macOS release archive can be passed for a full post-signing check.
set -eu
helper=$(cd "$(dirname "$0")/.." && pwd)/updates/install.sh
root=$(mktemp -d "${TMPDIR:-/tmp}/bs4-update-test.XXXXXXXX")
install="$root/Jeu portable"
saves="$root/Bus Station 4"
game_pid=''
installer_pid=''
mac_executable=''

stop_process() {
    if [ -n "$1" ]; then
        kill "$1" 2>/dev/null || :
        wait "$1" 2>/dev/null || :
    fi
}
cleanup() {
    stop_process "$installer_pid"
    stop_process "$game_pid"
    # Stop only the new copy of the signed game in this temporary installation.
    if [ -n "$mac_executable" ] && [ -e "$mac_executable" ]; then
        for pid in $(lsof -t "$mac_executable" 2>/dev/null); do kill "$pid" 2>/dev/null || :; done
    fi
    rm -rf "$root"
}
trap cleanup EXIT
mkdir -p "$install" "$saves/updates" "$root/reference" "$root/package"
printf '%s\n' '{"coach":"mistral","volume":42,"futureKey":true}' > "$saves/cabinet.json"
printf '%s\n' '{"name":"BUS","score":1234,"distance":720}' > "$saves/score-old.json"
printf '%s\n' '{"stages":[]}' > "$saves/benchmark-old.json"
cp "$saves/"*.json "$root/reference"

platform=$(uname -s)
case "$platform" in
    Linux)
        [ "$(uname -m)" = x86_64 ] || { echo 'Le test requiert un runner Linux x86_64.'; exit 1; }
        hash() { sha256sum < "$1" | cut -d ' ' -f 1; }
        package() {
            cp "$1" "$root/package/BusStation4.x86_64"
            tar -czf "$2" -C "$root/package" .
        }
        package /bin/true "$root/success"
        package /bin/false "$root/rollback"
        ;;
    Darwin)
        hash() { shasum -a 256 < "$1" | cut -d ' ' -f 1; }
        app="$root/archive/Bus Station 4.app"
        mkdir -p "$app/Contents/MacOS"
        # Compile an ordinary executable. Re-signing Apple's platform binary can
        # leave a copied process subject to the platform signature policy.
        cat > "$root/wait.c" <<'C'
#include <unistd.h>
int main(void) {
    sleep(120);
    return 0;
}
C
        cc -o "$app/Contents/MacOS/Temoin" "$root/wait.c"
        cat > "$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>org.busstation.busstation4</string>
<key>CFBundleExecutable</key><string>Temoin</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleVersion</key><string>1</string>
</dict></plist>
PLIST
        codesign --force --sign - "$app"
        codesign --verify --strict "$app"
        ditto -c -k --sequesterRsrc --keepParent "$app" "$root/unsigned"
        ;;
    *) exit 1 ;;
esac

# Arguments: case, package, digest, expected handshake, expected exit, result text.
run_case() {
    echo "Test $platform : $1"
    # Give each instance a new inode and bundle, including after a negative case.
    target="$install/Jeu renommé-$1"
    work="$saves/updates/$1"
    mkdir "$work"
    case "$platform" in
        Linux) cp /bin/sleep "$target"; installed_binary=$target ;;
        Darwin)
            target="$target.app"
            ditto "$app" "$target"
            codesign --verify --strict "$target"
            installed_binary="$target/Contents/MacOS/Temoin"
            ;;
    esac
    before=$(hash "$installed_binary")
    "$installed_binary" 120 &
    game_pid=$!
    if [ "$1" = stale ]; then
        # Wait until the old PID has actually opened the original executable.
        tries=0
        while :; do
            case "$platform" in
                Linux) if [ "$installed_binary" -ef "/proc/$game_pid/exe" ]; then break; fi ;;
                Darwin) if lsof -nP -a -p "$game_pid" -d txt -- "$installed_binary" >/dev/null; then break; fi ;;
            esac
            [ "$tries" -lt 15 ] || exit 1
            tries=$((tries + 1))
            sleep 1
        done
        # Preserve the content but replace the inode, as another updater would.
        cp -p "$installed_binary" "$installed_binary.new"
        mv -f "$installed_binary.new" "$installed_binary"
    fi
    /bin/sh "$helper" "$game_pid" "$2" "$target" "$3" "$work" &
    installer_pid=$!
    tries=0
    while [ ! -f "$work/ready" ] && [ ! -f "$work/result.txt" ] && [ "$tries" -lt 120 ]; do
        sleep 1
        tries=$((tries + 1))
    done
    if ! kill -0 "$game_pid" 2>/dev/null; then
        status=0
        wait "$game_pid" || status=$?
        game_pid=''
        echo "Le jeu témoin s’est arrêté pendant le scénario $1 (code $status)." >&2
        if [ -f "$work/result.txt" ]; then cat "$work/result.txt" >&2; fi
        exit 1
    fi
    if [ "$4" = ready ]; then
        [ -f "$work/ready" ]
        # The original binary must be intact until the player agrees to restart.
        [ "$(hash "$installed_binary")" = "$before" ]
        stop_process "$game_pid"; game_pid=''
    else
        [ ! -f "$work/ready" ]
    fi
    outcome=0
    wait "$installer_pid" || outcome=$?
    installer_pid=''
    [ "$outcome" = "$5" ]
    grep -Fq "$6" "$work/result.txt"
    if [ "$outcome" -ne 0 ]; then
        [ "$(hash "$installed_binary")" = "$before" ]
    elif [ "$platform" = Linux ]; then
        [ "$(hash "$target")" = "$(hash /bin/true)" ]
    else
        mac_executable="$target/Contents/MacOS/$(/usr/libexec/PlistBuddy -c "Print :CFBundleExecutable" "$target/Contents/Info.plist")"
        [ -x "$mac_executable" ]
        codesign --verify --deep --strict "$target"
    fi
    stop_process "$game_pid"; game_pid=''
    for item in "$root/reference/"*.json; do cmp "$item" "$saves/${item##*/}"; done
    if find "$install" -name '.busstation4-update.*' | grep -q .; then exit 1; fi
}

zero=0000000000000000000000000000000000000000000000000000000000000000
# A second updater in this directory must fail with the game still running.
(
    exec 8< "$install"
    case "$platform" in
        Linux) flock -n 8; archive="$root/success" ;;
        Darwin)
            /usr/bin/perl -MFcntl=:flock -e 'open my $fd, "<&=8" or exit 1; flock $fd, LOCK_EX | LOCK_NB or exit 1'
            archive="$root/unsigned"
            ;;
    esac
    run_case busy "$archive" "$zero" no 1 occupé
)
case "$platform" in
    Linux)
        run_case stale "$root/success" "$(hash "$root/success")" no 1 "a changé"
        run_case digest "$root/success" "$zero" no 1 intégrité
        run_case install "$root/success" "$(hash "$root/success")" ready 0 installée
        run_case rollback "$root/rollback" "$(hash "$root/rollback")" ready 1 restaurée
        ;;
    Darwin)
        run_case stale "$root/unsigned" "$(hash "$root/unsigned")" no 1 "a changé"
        run_case digest "$root/unsigned" "$zero" no 1 intégrité
        run_case signature "$root/unsigned" "$(hash "$root/unsigned")" no 1 signature
        if [ "$#" -eq 1 ]; then run_case install "$1" "$(hash "$1")" ready 0 installée; fi
        ;;
esac
echo "Mise à jour $platform et conservation des données vérifiées."
