#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "$0")"
check() {
    local output
    output=$(timeout 90s godot --path "$PWD" "$@" 2>&1) || { echo "$output" >&2; exit 1; }
    echo "$output"
    if grep -q 'ERROR:' <<< "$output"; then exit 1; fi
}
if [[ ! -d .godot/imported ]]; then check --headless --import; fi
case "${1:-}" in
    --check)
        check --headless --quit-after 5
        result=$(check --headless --fixed-fps 60 --script res://tests/smoke.gd) || { echo "$result"; exit 1; }
        echo "$result"
        grep -q '^PASS:' <<< "$result" ;;
    "") exec godot --path "$PWD" ;;
    *) echo "Usage: $0 [--check]" >&2; exit 2 ;;
esac
