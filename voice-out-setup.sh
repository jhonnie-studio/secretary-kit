#!/bin/zsh
# Optional: turn on voice replies. Run by the owner in HER OWN Terminal. Her ElevenLabs key is saved in her Keychain only.
#   zsh voice-out-setup.sh            -> paste key (hidden), check it, save it, send one test voice message
#   zsh voice-out-setup.sh --remove   -> delete the key from the Keychain (secretary goes back to text replies)
# Exit: 0 voice on, or skipped by the owner | 1 not turned on (the text secretary is not affected either way)
export PATH="/usr/bin:/bin:/usr/sbin:/sbin"
K="${0:A:h}"; SVC="secretary-elevenlabs"; TEST="${KIT_TEST:-0}"; ON="$K/voice-out.on"
say() { print -r -- "$*"; }

if [ "${1:-}" = "--remove" ]; then
  rm -f "$ON"
  if [ "$TEST" = "1" ]; then say "✅ وضع التجربة: تخطيت Keychain (ما انحذف شي)."; exit 0; fi
  security delete-generic-password -s "$SVC" >/dev/null 2>&1 && say "✅ انحذف مفتاح الصوت من جهازك. السكرتير بيرد كتابة." || say "ما فيه مفتاح محفوظ."
  exit 0
fi

say "الرد الصوتي يحتاج مفتاح API من حسابك في ElevenLabs (الاشتراك والدفع من حسابك أنتِ)."
say "• إذا سويتي المفتاح من قبل وحفظتيه عندك: انسخيه."
say "• إذا لا: فتحت لك صفحة المفاتيح في المتصفح (elevenlabs.io/app/developers/api-keys)."
say "  اضغطي زر إنشاء مفتاح جديد (Create)، وفي الصلاحيات فعّلي: Text to Speech. ثم انسخي المفتاح (يطلع مرة وحدة بس)."
say "الصقي المفتاح هنا (ما راح يطلع على الشاشة) واضغطي Enter. وإذا ما تبين الصوت الحين اضغطي Enter بس:"
[ "$TEST" = "1" ] || [ "${KIT_FROM_FINISH:-0}" != "1" ] || open "https://elevenlabs.io/app/developers/api-keys" 2>/dev/null
read -rs key; say ""
key=${key//[[:space:]]/}
if [ -z "$key" ]; then
  say "ℹ️ تخطينا الصوت. السكرتير يرد كتابة. تفعّلينه أي وقت بهالأمر:"; say "  zsh $K/voice-out-setup.sh"; exit 0
fi
[[ "$key" =~ '^[A-Za-z0-9_-]{20,}$' ]] || { say "❌ هذا مو شكل مفتاح ElevenLabs. أعيدي الأمر:  zsh $K/voice-out-setup.sh"; exit 1; }

if [ "$TEST" = "1" ]; then
  say "✅ وضع التجربة: ما تحققت من المفتاح عند ElevenLabs، وما كتبت في Keychain."
  out=$(KIT_TEST_KEY="$key" zsh "$K/speak.sh" "تجربة" 2>&1)
else
  # Free check, key on stdin (not on the command line). A key limited to Text to Speech is refused here with
  # "missing_permissions": that still proves the key itself is real, so only a truly unknown key is rejected.
  B=$(mktemp "${TMPDIR:-/tmp}/sec-el.XXXXXX")
  code=$(print -r -- "header = \"xi-api-key: $key\"" | curl -sS -m 20 -K - -o "$B" -w '%{http_code}' "https://api.elevenlabs.io/v1/voices?page_size=1")
  if [ "$code" = "200" ] || grep -q 'missing_permissions' "$B" 2>/dev/null; then say "✅ المفتاح صحيح."
  elif grep -q 'invalid_api_key' "$B" 2>/dev/null || [ "$code" = "401" ]; then rm -f "$B"; say "❌ ElevenLabs ما يعرف هالمفتاح. انسخيه كامل مرة ثانية وأعيدي الأمر:  zsh $K/voice-out-setup.sh"; exit 1
  else say "⚠️ ما قدرت أتحقق من المفتاح (رد $code). بجرّبه بصوت فعلي."
  fi
  rm -f "$B"
  # Stored through security's interactive mode so the key is not visible in the process list.
  print -r -- "add-generic-password -U -a \"$USER\" -s $SVC -w \"$key\"" | security -i >/dev/null 2>&1
  security find-generic-password -s "$SVC" >/dev/null 2>&1 || { say "❌ ما انحفظ المفتاح في Keychain."; exit 1; }
  say "✅ المفتاح محفوظ في Keychain جهازك بس (اسمه: $SVC)."
  # The real proof: one short voice message, made with her key and sent to her own Telegram (costs a few credits).
  out=$(zsh "$K/speak.sh" --send "هلا، هذا صوتي. إذا سمعتيني فكل شي تمام." 2>&1)
fi
key=""
case "$out" in
  SENT*|TEST_OK*) : > "$ON"; say "✅ أرسلت لك رسالة صوتية تجربة في تيليقرام. اسمعيها." ;;
  SEND_REFUSED*)  : > "$ON"; say "✅ الصوت اشتغل. (ما أرسلت التجربة لأن البوت ما انربط بحسابك بعد.)" ;;
  *missing_permissions*) say "❌ المفتاح ناقصه صلاحية Text to Speech. افتحي صفحة المفاتيح، عدّلي المفتاح وفعّليها، ثم أعيدي:  zsh $K/voice-out-setup.sh"; exit 1 ;;
  *) say "❌ الصوت ما اشتغل: ${out[1,200]}"; say "أعيدي بعدين:  zsh $K/voice-out-setup.sh"; exit 1 ;;
esac

if [ "${KIT_FROM_FINISH:-0}" != "1" ]; then
  say ""
  say "اختياري: إذا عندك صوت معيّن تبينه، الصقي رقمه (Voice ID) واضغطي Enter. أو اضغطي Enter بس للصوت الافتراضي:"
  read -r vid; vid=${vid//[[:space:]]/}
  if [ -n "$vid" ]; then
    [[ "$vid" =~ '^[A-Za-z0-9]{15,30}$' ]] || { say "❌ رقم الصوت مو واضح. تركت الافتراضي."; vid=""; }
  fi
  [ -n "$vid" ] && { print -r -- "VOICE_ID=\"$vid\"" > "$K/voice.conf"; say "✅ الصوت محفوظ."; }
fi
say "قولي لسكرتيرك في تيليقرام: فويس — وبيرد عليك بصوت."
