#!/bin/zsh
# Keeps the secretary session alive (started at login by the LaunchAgent, runs as a loop).
# Every 2 min: session missing -> start it. Stuck on a question / login / usage limit -> write it to status.txt
# and, when possible, tell the owner on her own bot (her token, her chat only; nothing else leaves the machine).
export PATH="$HOME/.local/bin:$HOME/.bun/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"
export LANG=en_US.UTF-8 LC_ALL=en_US.UTF-8
K="${0:A:h}"; . "$K/config"
LOG="$K/keeper.log"; STATUS="$K/status.txt"; STATE="$K/keeper.state"
TG="$HOME/.claude/channels/telegram"
ONCE="${KEEPER_ONCE:-0}"

log() { print -r -- "$(date '+%F %T') $*" >> "$LOG"; }
running() { /usr/bin/screen -ls 2>/dev/null | grep -q '\.secretary'; }

notify() {  # best effort; only to the paired owner
  [ "${KIT_TEST:-0}" = "1" ] && { log "NOTIFY(test): $1"; return; }
  local tok chat
  tok=$(sed -n 's/^TELEGRAM_BOT_TOKEN=//p' "$TG/.env" 2>/dev/null | head -1)
  chat=$(sed -n 's/.*"allowFrom"[^"]*"\([0-9]*\)".*/\1/p' "$TG/access.json" 2>/dev/null | head -1)
  [ -z "$chat" ] && chat=$(tr -d '\n ' < "$TG/access.json" 2>/dev/null | sed -n 's/.*"allowFrom":\["\([0-9]*\)".*/\1/p')
  [ -n "$tok" ] && [ -n "$chat" ] || { log "NOTIFY(skipped, not paired): $1"; return; }
  curl -s -m 20 -o /dev/null "https://api.telegram.org/bot$tok/sendMessage" --data-urlencode "chat_id=$chat" --data-urlencode "text=$1"
  log "NOTIFY: $1"
}

start_session() {
  [ -s "$TG/.env" ] || { log "no bot token yet -> not starting"; return 1; }
  log "starting session ($(claude --version 2>&1 | head -1))"
  cd "$SEC_DIR" || return 1
  /usr/bin/screen -U -dmS secretary claude --channels plugin:telegram@claude-plugins-official \
    --permission-mode "${PERMISSION_MODE:-default}" --settings "$SEC_DIR/.claude/settings.json" \
    "اقرأ REMINDERS.md، وأي تذكير وقته باقي ما جا جدوله. بعدها انتظر رسايل تيليقرام ورد عليها على طول."
  sleep 20
  running && { log "start ok"; date +%s > "$K/session.start"; } || log "START FAILED"
}

check_once() {
  local prev; prev=$(cat "$STATE" 2>/dev/null || echo ok)
  if ! running; then
    start_session
    if running; then print ok > "$STATE"; print "شغّال (تشغّل $(date '+%F %T'))" > "$STATUS"
    else print down > "$STATE"; print "طافي: ما قدرت أشغّله. شوف $LOG" > "$STATUS"; fi
    return
  fi
  local hc="$K/.pane"; rm -f "$hc"; /usr/bin/screen -S secretary -p 0 -X hardcopy "$hc"; sleep 1
  local pane; pane=$(cat "$hc" 2>/dev/null); rm -f "$hc"
  local now=ok msg=""
  if print -r -- "$pane" | grep -qiE "hit your .*limit|usage limit reached|out of usage"; then
    now=limit; msg="⏸️ سكرتيرك واقف لأن حد استخدام الاشتراك خلص. يرجع لحاله لما يتجدد الحد."
  elif print -r -- "$pane" | grep -qiE "please run /login|login reached its time limit"; then
    now=login; msg="🟠 سكرتيرك واقف: تسجيل الدخول انتهى. افتحي Terminal واكتبي: claude auth login"
  elif ! print -r -- "$pane" | grep -q "esc to interrupt" && print -r -- "$pane" | grep -qiE "enter to confirm|esc to cancel|do you want to"; then
    now=stuck; msg="🟠 سكرتيرك واقف على سؤال على شاشة اللابتوب. افتحي Terminal واكتبي: screen -r secretary"
  fi
  # Daily fresh start (like a 04:30 restart): if the session began before the last 04:30 and is idle, restart it.
  if [ "$now" = ok ] && ! print -r -- "$pane" | grep -q "esc to interrupt"; then
    local cut st; cut=$(date -v4H -v30M -v0S +%s); [ "$cut" -gt "$(date +%s)" ] && cut=$((cut-86400))
    st=$(cat "$K/session.start" 2>/dev/null || echo "${KEEPER_FAKE_START:-$(date +%s)}")
    if [ "$st" -lt "$cut" ]; then
      log "daily restart (session started $(date -r "$st" '+%F %T'))"
      /usr/bin/screen -S secretary -X quit; sleep 2; start_session
    fi
  fi
  print "$now" > "$STATE"
  case $now in ok) print "شغّال (آخر فحص $(date '+%F %T'))" > "$STATUS" ;; *) print -r -- "$msg" > "$STATUS" ;; esac
  if [ "$now" != "$prev" ]; then
    [ "$now" = ok ] && notify "✅ سكرتيرك رجع يشتغل." || notify "$msg"
  fi
}

if [ "$ONCE" = "1" ]; then check_once; exit 0; fi
# Keep the Mac awake while on the charger with the lid open (does NOT prevent sleep when the lid is closed).
/usr/bin/caffeinate -i -s -w $$ &
log "keeper started (pid $$)"
while true; do check_once; sleep 120; done
