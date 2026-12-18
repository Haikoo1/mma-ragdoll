#!/bin/sh
# uso: sh run.sh teste [segundos]
G="$(cygpath "$LOCALAPPDATA")/Microsoft/WinGet/Packages/GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe/Godot_v4.8-stable_win64_console.exe"
mkdir -p out
timeout 500 "$G" --headless --fixed-fps 120 --path "$(dirname "$0")" -- "$@" > out/$1.log 2>&1
echo "== $1 exit $?"; grep -E "RESULT|SCRIPT ERROR|ERROR:|   at:" out/$1.log | head -8
