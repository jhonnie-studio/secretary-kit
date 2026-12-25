#!/bin/zsh
# Final check. Prints one line per item. Exit 0 only if everything passed.
export PATH="$HOME/.local/bin:$HOME/.bun/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"
K="${0:A:h}"; [ -e "$K/config" ] && . "$K/config"
SEC_DIR="${SEC_DIR:-$HOME/Secretary}"; LABEL="com.secretary.keeper"; TG="$HOME/.claude/channels/telegram"
fail=0
t() { if eval "$2" >/dev/null 2>&1; then print -r -- "✅ $1"; else print -r -- "❌ $1"; fail=$((fail+1)); fi; }
t "Claude Code مركّب ($(claude --version 2>/dev/null | head -1))"   'command -v claude'
t "Bun مركّب"                                   'command -v bun'
t "داخلة بحساب Claude"                          'claude auth status'
t "مجلد السكرتير وملف القواعد"                  '[ -s "$SEC_DIR/CLAUDE.md" ]'
t "ملف الصلاحيات سليم"                          'plutil -convert xml1 -o /dev/null "$SEC_DIR/.claude/settings.json"'
t "ما فيه تخطي للصلاحيات"                       '! grep -rqE "bypassPermissions|dangerously-skip" "$SEC_DIR/.claude/settings.json" "$K/keeper.sh" "$K/config"'
t "توكن البوت محفوظ ومقفول (600)"               '[ -s "$TG/.env" ] && [ "$(stat -f %Lp "$TG/.env")" = "600" ]'
t "البوت مربوط بحساب واحد بس (allowlist)"       'grep -q "\"dmPolicy\"[^\"]*\"allowlist\"" "$TG/access.json" && [ "$(tr -d "\n " < "$TG/access.json" | sed -n "s/.*\"allowFrom\":\[\([^]]*\)\].*/\1/p" | tr "," "\n" | grep -c .)" = "1" ]'
t "ملف التشغيل التلقائي سليم"                   'plutil -lint "$HOME/Library/LaunchAgents/$LABEL.plist"'
if [ -x "$K/voice/venv/bin/python" ] && [ -s "$K/voice/models/ggml-large-v3-turbo.bin" ]; then print -r -- "✅ تفريغ الفويس مركّب"; else print -r -- "ℹ️ تفريغ الفويس مو مركّب (اختياري): zsh $K/voice-setup.sh"; fi
if [ "${KIT_TEST:-0}" != "1" ] && security find-generic-password -s secretary-elevenlabs >/dev/null 2>&1; then print -r -- "✅ الرد الصوتي مفعّل"; else print -r -- "ℹ️ الرد الصوتي غير مفعّل (اختياري): zsh $K/voice-out-setup.sh"; fi
if [ "${KIT_TEST:-0}" != "1" ]; then
  t "التشغيل التلقائي شغّال"                    'launchctl print "gui/$(id -u)/$LABEL"'
  t "جلسة السكرتير شغّالة"                      '/usr/bin/screen -ls | grep -q "\.secretary"'
  t "Remote Login (الدخول عن بعد) مقفول"        '! nc -z -G 2 127.0.0.1 22'
  t "ما فيه مفتاح تركيب باقي"                   '! grep -q "secretary-setup-temp" "$HOME/.ssh/authorized_keys"'
fi
print -r -- "الحالة: $(cat "$K/status.txt" 2>/dev/null || echo 'ما فيه حالة بعد')"
[ $fail -eq 0 ] && print "النتيجة: كل شي سليم. آخر اختبار بيدك: أرسلي للبوت \"هلا\" وشوفي الرد." || print "النتيجة: $fail بند ناقص."
exit $fail
