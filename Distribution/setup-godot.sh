#!/usr/bin/env bash
# Godot 4.8 Linux editor and matching x86-64 Windows templates.
set -euo pipefail
engine_dir="${1:?Supply a new directory outside the project}"
sums="$(cd "$(dirname "$0")" && pwd)/godot.sha512"
mkdir -p "$engine_dir"
cd "$engine_dir"
base=https://github.com/godotengine/godot-builds/releases/download/4.8-stable
editor=Godot_v4.8-stable_linux.x86_64
templates=Godot_v4.8-stable_export_templates.tpz
files=("$editor.zip")
if [[ ${2:-} != --editor-only ]]; then
    files+=("$templates")
fi
for file in "${files[@]}"; do
    curl --location --fail --silent --show-error --retry 3 "$base/$file" -o "$file"
done
for file in "${files[@]}"; do
    grep -F "  $file" "$sums" | sha512sum --check
done
unzip -oq "$editor.zip"
touch _sc_
if [[ ${2:-} != --editor-only ]]; then
    mkdir -p editor_data/export_templates/4.8.stable
    unzip -ojq "$templates" 'templates/windows*86_64*' 'templates/version.txt' -d editor_data/export_templates/4.8.stable
fi
ln -s "$editor" godot
./godot --version
