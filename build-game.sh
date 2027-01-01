#!/usr/bin/env bash
# Build both x86-64 releases from the current working tree on Linux.
set -euo pipefail
root=$(cd -- "$(dirname -- "$0")" && pwd)
if [[ ${1:-} == --help || $# -gt 1 ]]; then
    echo "Usage: bash build-game.sh [output-parent-directory]"
    exit 0
fi
out=${1:-"$root/Built game"}
godot=${GODOT:-godot}
version=$("$godot" --version)
version=$(cut -d. -f1-4 <<< "$version")
[[ $version == 4.6.*.stable ]] || { echo "Expected stable Godot 4.6.x, found $version" >&2; exit 1; }
installed="${XDG_DATA_HOME:-$HOME/.local/share}/godot/export_templates/$version"
cache="${XDG_CACHE_HOME:-$HOME/.cache}/rake/export_templates/$version"
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
templates=(linux_release.x86_64 windows_release_x86_64.exe windows_release_x86_64_console.exe)
has_templates() {
    local file
    for file in "${templates[@]}"; do [[ -s "$1/$file" ]] || return 1; done
}
if has_templates "$installed"; then
    source_dir=$installed
else
    source_dir=$cache
    if ! has_templates "$cache"; then
        [[ $version == 4.6.3.stable ]] || { echo "Install Godot $version export templates in $installed" >&2; exit 1; }
        archive=${RAKE_TEMPLATE_ARCHIVE:-"$work/templates.tpz"}
        if [[ -z ${RAKE_TEMPLATE_ARCHIVE:-} ]]; then
            echo "Downloading official Godot 4.6.3 export templates (1.2 GB)..."
            curl -fL --retry 3 -o "$archive" https://github.com/godotengine/godot-builds/releases/download/4.6.3-stable/Godot_v4.6.3-stable_export_templates.tpz
        fi
        # Published SHA-512 for the standard (non-Mono) 4.6.3 release.
        digest=da606b61c10157844f8300172df374472665f95015495cb1a7cd132c40ede404faa96cc1016a4b9662db9909ddea69632c4948b2cd11163438dad4808881fb68
        echo "$digest  $archive" | sha512sum -c -
        unzip -qj "$archive" "${templates[@]/#/templates/}" -d "$work/templates"
        mkdir -p "$cache"
        cp "$work/templates/"* "$cache/"
    fi
fi
export XDG_DATA_HOME="$work/data" XDG_CONFIG_HOME="$work/config" XDG_CACHE_HOME="$work/cache"
mkdir -p "$work"/{project,Windows,Linux,config,cache} "$XDG_DATA_HOME/godot/export_templates"
ln -s "$source_dir" "$XDG_DATA_HOME/godot/export_templates/$version"
# Stage the playable root only. Four unfinished, unused resources fail import.
tar -C "$root" --exclude=assets/models/floor_mesh.tres --exclude=assets/models/floor_scene.tscn \
    --exclude=assets/models/necromancer.tres --exclude=assets/models/room_floor.tres \
    -cf - project.godot assets scripts scenes | tar -C "$work/project" -xf -
cp "$root/packaging/export_presets.cfg" "$work/project/"
run_godot() {
    local label=$1
    shift
    echo "$label..."
    if ! "$godot" --headless --path "$work/project" "$@" >"$work/log" 2>&1 || grep -q 'ERROR:' "$work/log"; then
        cat "$work/log" >&2
        exit 1
    fi
}
run_godot Import --import
run_godot Windows --export-release Windows "$work/Windows/Rake.exe"
run_godot Linux --export-release Linux "$work/Linux/Rake.x86_64"
for file in Windows/Rake.exe Linux/Rake.x86_64 {Windows,Linux}/Rake.pck; do
    [[ -s "$work/$file" ]] || { echo "Missing export: $file" >&2; exit 1; }
done
chmod +x "$work/Linux/Rake.x86_64"
for platform in Windows Linux; do
    echo "Extract the full archive. Keep Rake.pck next to the executable. Use current graphics drivers." > "$work/$platform/README.txt"
done
echo 'Launch Rake.exe.' >> "$work/Windows/README.txt"
echo 'Run ./Rake.x86_64 from this folder. On NixOS use steam-run ./Rake.x86_64.' >> "$work/Linux/README.txt"
run_godot Packaging --script "$root/packaging/package.gd"
tar -C "$work" -czf "$work/Rake-Linux-x64.tar.gz" Linux
unzip -tq "$work/Rake-Windows-x64.zip"
tar -C "$work" -dzf "$work/Rake-Linux-x64.tar.gz"
mkdir -p "$out"
dest=$(mktemp -d "$out/Rake-$(date +%Y%m%d-%H%M%S)-XXXXXX")
mv "$work/Rake-Windows-x64.zip" "$work/Rake-Linux-x64.tar.gz" "$dest/"
echo "Builds ready in $dest"
