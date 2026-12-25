#!/bin/zsh
# Personal secretary installer for macOS (Claude Code + official Telegram channel plugin).
# Usage:
#   zsh install-mac.sh preflight   # checks only, changes nothing
#   zsh install-mac.sh install     # non-interactive: Claude Code, Bun, folder, keeper files
#   zsh install-mac.sh finish      # interactive, in the owner's own Terminal: login, bot token, start, pairing
# Options (env): SEC_NAME (secretary name), OWNER_NAME (how to address the owner), SEC_DIR (default ~/Secretary)
#   TG_ID (optional): the owner's numeric Telegram user id. When given, the bot is locked to that one account
#   by the installer and the pairing-code step is skipped. It is an id, not a secret.
#   KIT_TEST=1  -> isolated test: no downloads, no launchctl, no network calls.
set -u
KIT="${0:A:h}"
SEC_DIR="${SEC_DIR:-$HOME/Secretary}"
SEC_NAME="${SEC_NAME:-سكرتيرتي}"
OWNER_NAME="${OWNER_NAME:-صاحبة الجهاز}"
TG_ID="${TG_ID:-}"; [[ "$TG_ID" =~ '^[0-9]{5,15}$' ]] || TG_ID=""
LABEL="com.secretary.keeper"
PLIST="$HOME/Library/LaunchAgents/$LABEL.plist"
TEST="${KIT_TEST:-0}"
export PATH="$HOME/.local/bin:$HOME/.bun/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"

say()  { print -r -- "$*"; }
ok()   { say "✅ $*"; }
bad()  { say "❌ $*"; }
stop() { bad "$*"; say "وقّفت هنا وما غيّرت شي بعد هالنقطة."; exit 1; }

preflight() {
  say "— فحص الجهاز —"
  [ "$(id -u)" = "0" ] && stop "لا تشغّله بـ sudo. شغّله بحسابك العادي."
  [ "$(uname -s)" = "Darwin" ] || stop "هذا السكربت للماك بس."
  local ver major arch mem free
  ver=$(sw_vers -productVersion); major=${ver%%.*}
  [ "$major" -ge 13 ] 2>/dev/null || stop "نظام الماك $ver قديم. Claude Code يحتاج macOS 13 أو أحدث. حدّثي النظام أول (System Settings > General > Software Update)."
  ok "macOS $ver"
  arch=$(uname -m)
  case "$arch" in
    arm64)  ok "المعالج Apple Silicon (arm64)" ;;
    x86_64) ok "المعالج Intel (x86_64)" ;;
    *) stop "معالج غير مدعوم: $arch" ;;
  esac
  mem=$(( $(sysctl -n hw.memsize) / 1073741824 ))
  [ "$mem" -ge 4 ] || stop "الذاكرة ${mem} جيقا، والمطلوب 4 على الأقل."
  ok "الذاكرة ${mem} جيقا"
  free=$(df -k "$HOME" | tail -1 | awk '{printf "%d", $4/1048576}')
  [ "$free" -ge 8 ] || stop "المساحة الفاضية ${free} جيقا بس. نحتاج 8 على الأقل (منها 2.5 للفويس)."
  ok "المساحة الفاضية ${free} جيقا"
  [ -x /usr/bin/screen ] || stop "ما لقيت /usr/bin/screen (المفروض يجي مع الماك)."
  ok "screen موجود (يخلي السكرتير شغّال في الخلفية)"
  for c in curl unzip plutil launchctl; do command -v $c >/dev/null || stop "ناقص الأمر: $c"; done
  if [ "$TEST" != "1" ]; then
    curl -fsS -m 15 -o /dev/null -I https://claude.ai/install.sh || stop "ما فيه اتصال بـ claude.ai. شيّكي الإنترنت."
    ok "الإنترنت شغّال"
  fi
  if [ -e "$SEC_DIR/CLAUDE.md" ]; then say "ℹ️ فيه تركيب سابق في $SEC_DIR (ما راح أمسح ملفاته)."; fi
}

# git without popping Apple's "install developer tools" window: /usr/bin/git is only a stub until those tools exist.
have_git() {
  [ "${KIT_FAKE_NO_GIT:-0}" = "1" ] && return 1
  local g; g=$(command -v git) || return 1
  [ "$g" != "/usr/bin/git" ] || xcode-select -p >/dev/null 2>&1
}

render() {  # render <src> <dst>
  sed -e "s|{{SEC_NAME}}|$SEC_NAME|g" -e "s|{{OWNER_NAME}}|$OWNER_NAME|g" \
      -e "s|{{SEC_DIR}}|$SEC_DIR|g" -e "s|{{HOME}}|$HOME|g" -e "s|{{LABEL}}|$LABEL|g" "$1" > "$2"
}

install() {
  preflight
  say "— التركيب —"
  if command -v claude >/dev/null; then ok "Claude Code موجود: $(claude --version 2>/dev/null | head -1)"
  elif [ "$TEST" = "1" ]; then stop "وضع التجربة: حط claude وهمي في PATH"
  else
    say "أنزّل Claude Code (الطريقة الرسمية، بدون شريط تقدّم، انتظري)…"
    curl -fsSL https://claude.ai/install.sh | bash || stop "فشل تنزيل Claude Code."
    command -v claude >/dev/null || stop "تركّب Claude Code بس ما لقيته في ~/.local/bin."
    ok "Claude Code: $(claude --version | head -1)"
  fi
  if command -v bun >/dev/null; then ok "Bun موجود: $(bun --version 2>/dev/null)"
  elif [ "$TEST" = "1" ]; then stop "وضع التجربة: حط bun وهمي في PATH"
  else
    say "أنزّل Bun (تحتاجه إضافة تيليقرام الرسمية)…"
    curl -fsSL https://bun.sh/install | bash || stop "فشل تنزيل Bun."
    command -v bun >/dev/null || stop "تركّب Bun بس ما لقيته في ~/.bun/bin."
    ok "Bun: $(bun --version)"
  fi
  mkdir -p "$SEC_DIR/.claude" "$SEC_DIR/.kit" "$SEC_DIR/notes" "$HOME/Library/LaunchAgents" || stop "ما قدرت أسوي المجلدات."
  # Never overwrite files the owner may have edited.
  [ -e "$SEC_DIR/CLAUDE.md" ]             || render "$KIT/CLAUDE.md.tmpl" "$SEC_DIR/CLAUDE.md"
  [ -e "$SEC_DIR/.claude/settings.json" ] || render "$KIT/settings.json" "$SEC_DIR/.claude/settings.json"
  [ -e "$SEC_DIR/REMINDERS.md" ]          || print "# التذكيرات\n(السكرتير يكتب هنا كل تذكير: التاريخ، الوقت، النص)" > "$SEC_DIR/REMINDERS.md"
  for f in keeper.sh check.sh uninstall.sh pair.js voice-setup.sh transcribe.sh transcribe.py speak.sh voice-out-setup.sh install-mac.sh CLAUDE.md.tmpl settings.json keeper.plist.tmpl; do cp "$KIT/$f" "$SEC_DIR/.kit/$f" 2>/dev/null; done
  chmod 700 "$SEC_DIR" ; chmod +x "$SEC_DIR/.kit/"*.sh
  print -r -l -- "SEC_DIR=\"$SEC_DIR\"" "SEC_NAME=\"$SEC_NAME\"" "OWNER_NAME=\"$OWNER_NAME\"" "PERMISSION_MODE=\"default\"" "TG_ID=\"$TG_ID\"" > "$SEC_DIR/.kit/config"
  render "$KIT/keeper.plist.tmpl" "$PLIST"
  plutil -lint "$PLIST" >/dev/null || stop "ملف التشغيل التلقائي فيه غلط: $PLIST"
  ok "المجلد جاهز: $SEC_DIR"
  if [ "${KIT_NO_VOICE:-0}" = "1" ]; then say "ℹ️ تخطيت تركيب الفويس (KIT_NO_VOICE=1)."
  else say "— تفريغ الفويس (محلي ومجاني) —"; zsh "$SEC_DIR/.kit/voice-setup.sh" || say "ℹ️ نكمل بدون فويس. تقدرين تعيدينه بعدين: zsh $SEC_DIR/.kit/voice-setup.sh"; fi
  ok "ملف التشغيل التلقائي مكتوب (ما اشتغل بعد): $PLIST"
  if [ "${KIT_GO:-0}" != "1" ]; then
    say ""
    say "الخطوة الجاية (صاحبة الجهاز بنفسها، في Terminal حقها):"
    say "  zsh $SEC_DIR/.kit/install-mac.sh finish"
  fi
}

tg_hello() {  # tg_hello <id>: sends one message through the owner's bot; the token goes to curl on stdin only
  if [ "$TEST" = "1" ]; then [ "${KIT_TEST_TG_OK:-0}" = "1" ]; return; fi
  local tok res; tok=$(sed -n 's/^TELEGRAM_BOT_TOKEN=//p' "$HOME/.claude/channels/telegram/.env" 2>/dev/null | head -1)
  [ -n "$tok" ] || return 1
  res=$(print -r -- "url = \"https://api.telegram.org/bot$tok/sendMessage\"" | curl -sS -m 20 -K - --data-urlencode "chat_id=$1" --data-urlencode "text=✅ هذا بوتك، وصار مربوط بحسابك بس. كمّلي على اللابتوب.")
  tok=""; case "$res" in *'"ok":true'*) return 0 ;; *) return 1 ;; esac
}

scr() { /usr/bin/screen -S secretary -p 0 -X "$@"; }   # -p 0 is required: without it a detached session returns an empty capture
show_screen() { rm -f /tmp/.sec-hc.$$; scr hardcopy /tmp/.sec-hc.$$; sleep 1; grep -v '^[[:space:]]*$' /tmp/.sec-hc.$$ 2>/dev/null | tail -15; rm -f /tmp/.sec-hc.$$; }

finish() {
  [ -e "$SEC_DIR/.kit/config" ] || stop "شغّلي install أول."
  say "— 1/5: دخول حساب Claude —"
  if claude auth status >/dev/null 2>&1; then ok "داخلة بحسابك."
  else
    say "بينفتح المتصفح. ادخلي بحسابك في Claude (لازم اشتراك Pro أو أعلى) واضغطي Authorize."
    claude auth login || stop "ما اكتمل الدخول. أعيدي الأمر."
    claude auth status >/dev/null 2>&1 || stop "ما اكتمل الدخول. أعيدي الأمر."
    ok "تم الدخول."
  fi
  say "— 2/5: إضافة تيليقرام الرسمية —"
  # "plugin install" fetches the official marketplace by itself over HTTPS and needs no git (checked on Claude Code 2.1.358).
  # "plugin marketplace add" clones with git, so it is only the fallback; on a Mac without git it cannot work.
  if [ "$TEST" != "1" ] || [ "${KIT_TEST_PLUGIN:-0}" = "1" ]; then
    if ! claude plugin install telegram@claude-plugins-official --scope user; then
      if have_git; then
        claude plugin marketplace add anthropics/claude-plugins-official
        claude plugin install telegram@claude-plugins-official --scope user || stop "ما تركّبت إضافة تيليقرام. شيّكي الإنترنت ثم الصقي نفس السطر مرة ثانية."
      else
        [ "$TEST" = "1" ] || xcode-select --install >/dev/null 2>&1
        bad "إضافة تيليقرام تحتاج أدوات من Apple مو موجودة على جهازك."
        say "طلعت لك نافذة من Apple: اضغطي Install ثم Agree، وانتظري لين تكتب إن التنزيل خلص (ممكن ربع ساعة)."
        say "بعدها الصقي نفس السطر مرة ثانية، ويكمل من وين وقف."
        exit 1
      fi
    fi
  fi
  ok "الإضافة مركّبة."
  say "— 3/5: توكن البوت —"
  local envf="$HOME/.claude/channels/telegram/.env" tok
  if [ -s "$envf" ]; then ok "التوكن محفوظ من قبل."
  else
    if [ "$TEST" != "1" ]; then open "https://web.telegram.org/k/#@BotFather" 2>/dev/null; fi
    say "فتحت لك تيليقرام في المتصفح. إذا طلع لك مربع QR: من تيليقرام في جوالك افتحي"
    say "  Settings > Devices > Link Desktop Device  وصوّري المربع."
    say "بعدها افتحي محادثة BotFather، وانسخي التوكن (السطر الطويل اللي يبدأ بأرقام وفيه : )."
    say "ارجعي لهالنافذة، الصقي التوكن (Cmd+V، وما راح يطلع على الشاشة) واضغطي Enter:"
    read -rs tok; say ""
    [[ "$tok" =~ '^[0-9]{6,}:[A-Za-z0-9_-]{30,}$' ]] || stop "هذا مو شكل توكن تيليقرام (المفروض أرقام ثم : ثم حروف). أعيدي الأمر."
    if [ "$TEST" != "1" ]; then
      local me; me=$(curl -fsS -m 20 "https://api.telegram.org/bot$tok/getMe" 2>/dev/null) || stop "تيليقرام رفض التوكن. انسخيه من BotFather مرة ثانية."
      ok "البوت: @$(print -r -- "$me" | sed -n 's/.*"username":"\([^"]*\)".*/\1/p')"
    fi
    mkdir -p "${envf:h}"; chmod 700 "${envf:h}"
    print -r -- "TELEGRAM_BOT_TOKEN=$tok" > "$envf"; chmod 600 "$envf"; tok=""
    ok "التوكن محفوظ على جهازك بس: $envf"
  fi
  say "— 4/5: أول تشغيل (مرة وحدة) —"
  if [ -e "$SEC_DIR/.kit/first-run-done" ]; then ok "سبق وتم."
  elif [ "$TEST" = "1" ]; then ok "وضع التجربة: تخطيت أول تشغيل."
  else
    say "بيفتح السكرتير قدامك الحين. المطلوب منك ثلاث أشياء بس:"
    say "  1) أي سؤال يطلع (مثل: هل تثقين بهالمجلد؟ أو اختيار الشكل) اضغطي Enter."
    say "  2) انتظري لين يكتب: جاهز"
    say "  3) اكتبي  /exit  واضغطي Enter."
    say "اضغطي Enter للبدء…"; read -r _
    ( cd "$SEC_DIR" && claude --permission-mode default "اكتب كلمة وحدة بس: جاهز" )
    : > "$SEC_DIR/.kit/first-run-done"
    ok "أول تشغيل خلص."
  fi
  say "— 5/5: تشغيل السكرتير وربطه بحسابك في تيليقرام —"
  local acc="$HOME/.claude/channels/telegram/access.json" tgid="$TG_ID"
  [ -n "$tgid" ] || tgid=$(sed -n 's/^TG_ID="\([0-9]\{5,15\}\)"$/\1/p' "$SEC_DIR/.kit/config" 2>/dev/null | head -1)
  # Known Telegram id: prove it by sending that account a message through her bot, then lock the bot to it
  # before the secretary starts. If the message cannot be delivered, nothing is written and the code flow below runs.
  if [ -n "$tgid" ] && ! grep -q '"allowlist"' "$acc" 2>/dev/null; then
    local try
    for try in 1 2; do
      if tg_hello "$tgid"; then
        mkdir -p "${acc:h}"; chmod 700 "${acc:h}"
        print -r -- "{\"dmPolicy\":\"allowlist\",\"allowFrom\":[\"$tgid\"],\"groups\":{},\"pending\":{}}" > "$acc.tmp" && chmod 600 "$acc.tmp" && mv "$acc.tmp" "$acc"
        ok "وصلتك رسالة من بوتك في تيليقرام، والبوت مقفول على حسابك بس. أي أحد غيرك ما يقدر يكلمه."
        break
      elif [ $try -eq 1 ]; then
        say "ما قدرت أرسل لك في تيليقرام. افتحي بوتك في تيليقرام واضغطي Start (أو أرسلي له أي كلمة)، ثم اضغطي Enter هنا:"; read -r _
      else
        say "ℹ️ ما ضبط الإرسال. نكمل بطريقة الكود (خطوة زيادة وحدة)."
      fi
    done
  fi
  if [ "$TEST" != "1" ]; then
    launchctl bootout "gui/$(id -u)/$LABEL" 2>/dev/null
    launchctl bootstrap "gui/$(id -u)" "$PLIST" || stop "ما اشتغل التشغيل التلقائي."
    say "أنتظر السكرتير يشتغل (لين دقيقة)…"
    local i; for i in {1..20}; do /usr/bin/screen -ls 2>/dev/null | grep -q '\.secretary' && break; sleep 3; done
    /usr/bin/screen -ls 2>/dev/null | grep -q '\.secretary' || stop "السكرتير ما اشتغل. شوفي: $SEC_DIR/.kit/keeper.log"
    sleep 15
    say "هذي شاشة السكرتير الحين:"; show_screen
    say ""
    say "(إذا فيها سؤال واقف: افتحي نافذة Terminal ثانية واكتبي  screen -r secretary  وجاوبي، ثم Ctrl+A ثم D.)"
  fi
  if grep -q '"allowlist"' "$acc" 2>/dev/null && [ "${KIT_REPAIR:-0}" != "1" ]; then ok "البوت مربوط بحسابك من قبل."
  else
    say "الحين افتحي تيليقرام وأرسلي لبوتك أي كلمة. بيرد عليك بكود من 6 خانات."
    local code tries=0 out rc
    while true; do
      say "اكتبي الكود هنا واضغطي Enter:"; read -r code || stop "ما وصلني كود."
      code=${code//[[:space:]]/}
      [[ "$code" =~ '^[A-Za-z0-9]{6}$' ]] || { bad "الكود 6 خانات (حروف وأرقام). جرّبي مرة ثانية."; tries=$((tries+1)); [ $tries -ge 5 ] && stop "خمس محاولات غلط."; continue; }
      out=$(bun "$SEC_DIR/.kit/pair.js" "$code" 2>&1); rc=$?
      case $rc in
        0) ok "تم ربط البوت بحسابك بس (رقم حسابك في تيليقرام: ${out#PAIRED }). أي أحد غيرك ما يقدر يكلمه."; break ;;
        2) bad "الكود ما يطابق اللي أرسله البوت. شيّكي الرسالة واكتبيه مثل ما هو." ;;
        3) bad "الكود انتهى وقته (ساعة). أرسلي للبوت كلمة ثانية وخذي كود جديد." ;;
        *) bad "البوت ما سجّل طلب ربط بعد. أرسلي له كلمة في تيليقرام أول، وانتظري رده. ($out)" ;;
      esac
      tries=$((tries+1)); [ $tries -ge 5 ] && stop "خمس محاولات وما ضبط. شوفي: $SEC_DIR/.kit/keeper.log"
    done
  fi
  say ""
  ok "السكرتير شغّال. أرسلي لبوتك: هلا — والمفروض يرد خلال ثواني."
  say "للفحص:  zsh $SEC_DIR/.kit/check.sh"
  # Last stage, optional: voice replies. Whatever happens here, the text secretary above stays as it is.
  if [ "${KIT_NO_VOICE_OUT:-0}" != "1" ] && [ ! -e "$SEC_DIR/.kit/voice-out.on" ]; then
    say ""; say "— إضافة أخيرة (اختيارية): الرد الصوتي —"
    KIT_FROM_FINISH=1 zsh "$SEC_DIR/.kit/voice-out-setup.sh" \
      || { say "ℹ️ الصوت ما تفعّل، والسكرتير شغّال كتابة عادي. تفعّلينه أي وقت بهالأمر:"; say "  zsh $SEC_DIR/.kit/voice-out-setup.sh"; }
  fi
  say ""; ok "خلصنا. تقدرين تسكّرين هالنافذة."
}

case "${1:-}" in
  preflight) preflight; ok "الجهاز ينفع." ;;
  install)   install ;;
  finish)    finish ;;
  *) say "الاستخدام: zsh install-mac.sh preflight | install | finish"; exit 2 ;;
esac
