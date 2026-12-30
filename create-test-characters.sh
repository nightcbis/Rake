#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "$0")"

if [[ ! -d .godot/imported ]]; then
    godot --headless --path "$PWD" --import
fi

exec godot --headless --path "$PWD" --fixed-fps 60 --script res://tools/create_test_characters.gd
