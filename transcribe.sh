#!/bin/zsh
# Prints the text of one voice note. Usage: zsh transcribe.sh <audio file (.oga/.ogg/.opus/.m4a/.mp3/.wav)>
# Exit: 0 text printed, 3 voice not installed, 4 file missing, 5 could not decode/transcribe.
K="${0:A:h}"; V="$K/voice"; [ -d "$V/venv" ] || V="$K"          # works from .kit/ or from .kit/voice/
[ -x "$V/venv/bin/python" ] || { print "NO_VOICE: التفريغ الصوتي مو مركّب (zsh .kit/voice-setup.sh)"; exit 3; }
[ -f "${1:-}" ] || { print "NO_FILE: ${1:-}"; exit 4; }
exec "$V/venv/bin/python" "$K/transcribe.py" "$1" "$V/models/ggml-large-v3-turbo.bin"
