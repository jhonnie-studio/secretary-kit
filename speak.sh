#!/bin/zsh
# Optional voice reply (ElevenLabs text-to-speech) with the OWNER'S OWN key, read from her Keychain at run time.
#   zsh speak.sh "<text>" [out.ogg]      -> writes the audio file and prints its path
#   zsh speak.sh --send "<text>"         -> also sends it as a Telegram voice message to the ONE paired account
# Exit: 0 ok | 2 usage | 3 NO_KEY (voice replies not set up: answer in text) | 4 API error | 5 Telegram send failed
# No python/jq: only zsh + curl + security + osascript + plutil (all ship with macOS).
export PATH="/usr/bin:/bin:/usr/sbin:/sbin"
K="${0:A:h}"; [ -e "$K/config" ] && . "$K/config"
SEC_DIR="${SEC_DIR:-$HOME/Secretary}"
[ -e "$K/voice.conf" ] && . "$K/voice.conf"          # optional: VOICE_ID, VOICE_MODEL, VOICE_LANG
VOICE_ID="${VOICE_ID:-EXAVITQu4vr4xnSDxMaL}"         # default: "Sarah", an ElevenLabs premade voice (present on every account)
VOICE_MODEL="${VOICE_MODEL:-eleven_v4}"
VOICE_LANG="${VOICE_LANG:-ar}"
SEND=0; [ "${1:-}" = "--send" ] && { SEND=1; shift; }
TEXT="${1:-}"; [ -n "$TEXT" ] || { print "usage: speak.sh [--send] \"<text>\" [out.ogg]"; exit 2; }
[ ${#TEXT} -le 2500 ] || { print "TOO_LONG (max 2500 chars)"; exit 2; }
OUTDIR="$SEC_DIR/voice-out"; mkdir -p "$OUTDIR" || exit 4
OUT="${2:-$OUTDIR/reply-$(date +%Y%m%d-%H%M%S).ogg}"
case "$OUT" in "$OUTDIR"/*) ;; *) print "OUT must be inside $OUTDIR"; exit 2 ;; esac

if [ "${KIT_TEST:-0}" = "1" ]; then KEY="${KIT_TEST_KEY:-}"       # test mode never touches the Keychain
else KEY="$(security find-generic-password -s secretary-elevenlabs -w 2>/dev/null)"; fi
[ -n "$KEY" ] || { print "NO_KEY"; exit 3; }

BODY="$OUTDIR/.body.$$.json"; trap 'rm -f "$BODY" "$OUT.part"' EXIT
osascript -l JavaScript -e 'function run(a){return JSON.stringify({text:a[0],model_id:a[1],language_code:a[2]})}' \
  "$TEXT" "$VOICE_MODEL" "$VOICE_LANG" > "$BODY" || { print "JSON_FAILED"; exit 4; }
if [ "${KIT_TEST:-0}" = "1" ]; then
  plutil -convert xml1 -o /dev/null "$BODY" || { print "JSON_INVALID"; exit 4; }
  print "TEST_OK body=$(wc -c < "$BODY" | tr -d ' ')B voice=$VOICE_ID model=$VOICE_MODEL (no request sent)"; exit 0
fi
# The key and the bot token go to curl through stdin (-K -), never on the command line (so they do not show in ps).
code=$(print -r -- "header = \"xi-api-key: $KEY\"" | curl -sS -m 90 -K - -o "$OUT.part" -w '%{http_code}' \
  -H 'Content-Type: application/json' --data-binary "@$BODY" \
  "https://api.elevenlabs.io/v1/text-to-speech/$VOICE_ID?output_format=opus_48000_64")
KEY=""
if [ "$code" != "200" ] || [ ! -s "$OUT.part" ]; then
  print "API_ERROR http=$code $(head -c 300 "$OUT.part" 2>/dev/null | tr -d '\n')"; exit 4
fi
mv "$OUT.part" "$OUT"
[ $SEND -eq 1 ] || { print -r -- "$OUT"; exit 0 }

TG="$HOME/.claude/channels/telegram"
tok=$(sed -n 's/^TELEGRAM_BOT_TOKEN=//p' "$TG/.env" 2>/dev/null | head -1)
n=$(plutil -extract allowFrom raw -o - "$TG/access.json" 2>/dev/null)      # array length
chat=$(plutil -extract allowFrom.0 raw -o - "$TG/access.json" 2>/dev/null)
[ -n "$tok" ] && [ "$n" = "1" ] && [[ "$chat" =~ '^[0-9]+$' ]] || { print "SEND_REFUSED (bot must be paired with exactly one account) file=$OUT"; exit 5; }
res=$(print -r -- "url = \"https://api.telegram.org/bot$tok/sendVoice\"" | curl -sS -m 60 -K - -F "chat_id=$chat" -F "voice=@$OUT")
tok=""
case "$res" in *'"ok":true'*) print "SENT $OUT" ;; *) print "SEND_FAILED $(print -r -- "$res" | head -c 200) file=$OUT"; exit 5 ;; esac
