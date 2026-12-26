#!/bin/sh
# Called by the running game with a private workspace and a verified release digest.
set -eu
PATH=/usr/bin:/bin:/usr/sbin:/sbin
export PATH
umask 077

[ "$#" -eq 5 ] || exit 2
game_pid=$1 archive=$2 target=$3 digest=$4 workspace=$5
case "$workspace" in /*) ;; *) exit 2 ;; esac
[ -d "$workspace" ] && [ ! -L "$workspace" ] || exit 2
stage=''
keep_stage=false
problem='Impossible de préparer la mise à jour.'

write_result() {
    printf '%s\n' "$1" > "$workspace/result.pending" &&
        mv -f "$workspace/result.pending" "$workspace/result.txt"
}

cleanup() {
    status=$?
    trap - EXIT
    if [ "$status" -ne 0 ]; then
        status=1
        write_result "$problem" || :
    fi
    if [ -n "$stage" ] && [ "$keep_stage" = false ]; then rm -rf "$stage"; fi
    exit "$status"
}
trap cleanup EXIT
trap 'exit 1' HUP INT TERM

case "$game_pid" in ''|*[!0-9]*|0|1) exit 1 ;; esac
case "$target" in /*) ;; *) exit 1 ;; esac
[ ! -L "$target" ] && kill -0 "$game_pid" 2>/dev/null || exit 1
parent=$(dirname "$target")
platform=$(uname -s)

# Hold the directory lock through the atomic replacement. Closing FD 9 on exit
# releases it after a crash as well. The relaunched game must not inherit it.
problem='Le dossier du jeu est occupé ou inaccessible. Ferme les autres mises à jour et réessaie.'
exec 9< "$parent"
case "$platform" in
    Linux) flock -n 9 ;;
    Darwin) /usr/bin/perl -MFcntl=:flock -e 'open my $fd, "<&=9" or exit 1; flock $fd, LOCK_EX | LOCK_NB or exit 1' ;;
    *) exit 1 ;;
esac

problem='Le dossier du jeu doit être accessible en écriture. Déplace le jeu dans un dossier modifiable.'
stage=$(mktemp -d "$parent/.busstation4-update.XXXXXXXX")

# Use a private copy for both the hash and extraction, including when user://
# is on a different disk from the installed application.
problem='Impossible de copier la mise à jour. Vérifie les droits et l’espace disque disponible.'
cp "$archive" "$stage/release"
problem='L’intégrité de l’archive de mise à jour ne correspond pas à la version publiée.'
case "$platform" in
    Linux) actual=$(sha256sum < "$stage/release") ;;
    Darwin) actual=$(shasum -a 256 < "$stage/release") ;;
esac
[ "${actual%% *}" = "$digest" ] || exit 1

# renamex_np(RENAME_SWAP) exchanges both complete bundles on the same volume.
# JavaScript for Automation exposes the system call without a compiler.
swap_bundles() {
    /usr/bin/osascript -l JavaScript -e '
        ObjC.bindFunction("renamex_np", ["int", ["char *", "char *", "unsigned int"]]);
        function run(paths) {
            if ($.renamex_np(paths[0], paths[1], 2) !== 0) throw Error("renamex_np");
        }' "$1" "$2"
}

case "$platform" in
    Linux)
        problem='L’installation a changé depuis le démarrage. Rouvre le jeu depuis son dossier.'
        [ -f "$target" ] && [ "$target" -ef "/proc/$game_pid/exe" ] || exit 1
        problem='L’archive Linux ne contient pas l’exécutable du jeu attendu.'
        tar -tzf "$stage/release" > "$stage/contents"
        # The published tarball has one executable, optionally prefixed with "./".
        member=$(awk '
            $0 == "." || $0 == "./" { next }
            $0 == "BusStation4.x86_64" || $0 == "./BusStation4.x86_64" { member=$0; count++; next }
            { invalid=1 }
            END { if (count != 1 || invalid) exit 1; print member }
        ' "$stage/contents")
        candidate="$stage/new-game"
        tar -xOzf "$stage/release" "$member" > "$candidate"
        # ELF64, little endian, x86_64. Reject a non-executable payload before quitting.
        magic=$(od -An -N6 -tx1 "$candidate" | tr -d ' \n')
        arch=$(od -An -j18 -N2 -tx1 "$candidate" | tr -d ' \n')
        [ "$magic" = 7f454c460201 ] && [ "$arch" = 3e00 ] || exit 1
        chmod 755 "$candidate"
        problem='Impossible de conserver une copie de secours de la version installée.'
        backup="$stage/previous-game"
        ln "$target" "$backup" 2>/dev/null || cp -p "$target" "$backup"
        installed_id=$(stat -c '%d:%i' "$target")
        ;;
    Darwin)
        problem='Le bundle macOS installé ne correspond pas à Bus Station 4.'
        [ -d "$target" ] &&
            [ "$(/usr/libexec/PlistBuddy -c "Print :CFBundleIdentifier" "$target/Contents/Info.plist")" = org.busstation.busstation4 ] || exit 1
        problem='L’installation a changé depuis le démarrage. Rouvre le jeu depuis son dossier.'
        main=$(/usr/libexec/PlistBuddy -c "Print :CFBundleExecutable" "$target/Contents/Info.plist")
        case "$main" in ''|.|..|*/*) exit 1 ;; esac
        # Match the open executable by inode, even after a different copy has replaced the bundle.
        lsof -nP -a -p "$game_pid" -d txt -- "$target/Contents/MacOS/$main" >/dev/null
        problem='L’archive ne contient pas l’application macOS attendue.'
        unzip -Z1 "$stage/release" > "$stage/contents"
        awk '/^\// || /\\/ || /(^|\/)\.\.(\/|$)/ {exit 1} !/^__MACOSX\// && !/^[^\/]+\.app\// {exit 1}' "$stage/contents"
        mkdir "$stage/package"
        ditto -x -k "$stage/release" "$stage/package"
        set -- "$stage/package/"*.app
        [ "$#" -eq 1 ] && [ -d "$1" ] && [ ! -L "$1" ] || exit 1
        candidate=$1
        plist="$candidate/Contents/Info.plist"
        [ "$(/usr/libexec/PlistBuddy -c "Print :CFBundleIdentifier" "$plist")" = org.busstation.busstation4 ] || exit 1
        executable=$(/usr/libexec/PlistBuddy -c "Print :CFBundleExecutable" "$plist")
        case "$executable" in ''|.|..|*/*) exit 1 ;; esac
        [ -x "$candidate/Contents/MacOS/$executable" ] || exit 1
        # Check atomic swap support on the actual installation volume before quitting.
        problem='Ce volume ne permet pas de remplacer l’application en toute sécurité.'
        mkdir "$stage/first" "$stage/second"
        : > "$stage/first/next"
        : > "$stage/second/previous"
        swap_bundles "$stage/first" "$stage/second"
        [ -f "$stage/first/previous" ] && [ -f "$stage/second/next" ] || exit 1
        problem='La signature Developer ID ou la validation Gatekeeper de la mise à jour a échoué.'
        codesign --verify --deep --strict --all-architectures \
            -R='anchor apple generic and identifier "org.busstation.busstation4" and certificate leaf[field.1.2.840.113635.100.6.1.13] exists' "$candidate"
        spctl --assess --type execute "$candidate"
        current_team=$(codesign -dv --verbose=4 "$target" 2>&1 | sed -n 's/^TeamIdentifier=//p')
        new_team=$(codesign -dv --verbose=4 "$candidate" 2>&1 | sed -n 's/^TeamIdentifier=//p')
        problem='L’identité de l’éditeur de la mise à jour macOS est différente.'
        case "$new_team" in ''|'not set') exit 1 ;; esac
        case "$current_team" in ''|'not set'|"$new_team") ;; *) exit 1 ;; esac
        installed_id=$(stat -f '%d:%i' "$target")
        ;;
esac

problem='La mise à jour a été interrompue avant la fermeture du jeu.'
kill -0 "$game_pid" 2>/dev/null || exit 1
: > "$workspace/ready"
remaining=60
while kill -0 "$game_pid" 2>/dev/null; do
    problem='La fermeture du jeu a pris trop de temps. Réessaie depuis l’accueil.'
    [ "$remaining" -gt 0 ] || exit 1
    sleep 1
    remaining=$((remaining - 1))
done

problem='L’installation a changé pendant la préparation. Rouvre le jeu pour vérifier sa version.'
case "$platform" in
    Linux) current_id=$(stat -c '%d:%i' "$target") ;;
    Darwin) current_id=$(stat -f '%d:%i' "$target") ;;
esac
[ "$current_id" = "$installed_id" ] || exit 1
start_game() {
    binary=$target
    if [ "$platform" = Darwin ]; then
        main=$(/usr/libexec/PlistBuddy -c "Print :CFBundleExecutable" "$target/Contents/Info.plist") || return 1
        case "$main" in ''|.|..|*/*) return 1 ;; esac
        binary="$target/Contents/MacOS/$main"
    fi
    # Bound this optional step. The graphical startup retries on failure.
    if [ "${1:-}" = updated ]; then
        (
            cd "$parent" || exit 1
            set -- "$binary" --headless --quit -- --prepare-graphics-cache
            case "$platform" in
                Linux) exec timeout -k 2 10 "$@" ;;
                Darwin) exec /usr/bin/perl -e 'alarm 10; exec { $ARGV[0] } @ARGV' "$@" ;;
            esac
        ) </dev/null >/dev/null 2>&1 9<&- || :
    fi
    (cd "$parent" && exec "$binary") </dev/null >/dev/null 2>&1 9<&- &
    started_pid=$!
    sleep 1
    kill -0 "$started_pid" 2>/dev/null || wait "$started_pid"
}

problem='Le remplacement du jeu a échoué. La version précédente est toujours installée.'
case "$platform" in
    Linux) if mv -f "$candidate" "$target"; then replaced=true; else replaced=false; fi ;;
    Darwin) if swap_bundles "$candidate" "$target"; then replaced=true; else replaced=false; fi ;;
esac
if [ "$replaced" = false ]; then
    write_result "$problem" || :
    start_game || :
    exit 1
fi

write_result 'La mise à jour a été installée.' || :
if ! start_game updated; then
    problem='Le démarrage a échoué. La version précédente a été restaurée.'
    case "$platform" in
        Linux) if mv -f "$backup" "$target"; then restored=true; else restored=false; fi ;;
        Darwin) if swap_bundles "$candidate" "$target"; then restored=true; else restored=false; fi ;;
    esac
    if [ "$restored" = false ]; then
        keep_stage=true
        problem="La restauration a échoué. La copie précédente est conservée dans « $stage »."
        exit 1
    fi
    write_result "$problem" || :
    start_game || :
    exit 1
fi
