#!/bin/zsh
# Removes the secretary. Asks before each destructive step. Run by the owner in her own Terminal.
#   zsh uninstall.sh          -> stop + remove autostart only (keeps her files, Claude Code and login)
#   zsh uninstall.sh --all    -> also offers to remove the bot token, the folder, Claude Code and Bun
export PATH="$HOME/.local/bin:$HOME/.bun/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"
K="${0:A:h}"; [ -e "$K/config" ] && . "$K/config"
SEC_DIR="${SEC_DIR:-$HOME/Secretary}"; LABEL="com.secretary.keeper"; PLIST="$HOME/Library/LaunchAgents/$LABEL.plist"
ask() { [ "${KIT_YES:-0}" = "1" ] && return 0; print -n -- "$1 (اكتبي yes): "; read -r a; [ "$a" = "yes" ]; }

if [ "${KIT_TEST:-0}" != "1" ]; then
  launchctl bootout "gui/$(id -u)/$LABEL" 2>/dev/null
  /usr/bin/screen -S secretary -X quit 2>/dev/null
fi
[ -e "$PLIST" ] && rm -f "$PLIST" && print "✅ انشال التشغيل التلقائي"
print "✅ السكرتير موقف"
[ "${1:-}" = "--all" ] || { print "ملفاتك وClaude Code باقية. للإزالة الكاملة: zsh uninstall.sh --all"; exit 0; }

ask "أمسح توكن البوت من الجهاز؟" && rm -rf "$HOME/.claude/channels/telegram" && print "✅ انمسح التوكن (واحذفي البوت من BotFather بأمر /deletebot)"
ask "أحذف مفتاح الصوت (ElevenLabs) من Keychain؟" && { [ "${KIT_TEST:-0}" = "1" ] || security delete-generic-password -s secretary-elevenlabs >/dev/null 2>&1; print "✅ انحذف مفتاح الصوت"; }
ask "أمسح مجلد السكرتير $SEC_DIR بكل ملاحظاته وتذكيراته؟" && { cd "$HOME"; rm -rf "$SEC_DIR"; print "✅ انمسح المجلد"; }
if ask "أشيل Claude Code وBun من الجهاز؟"; then
  [ "${KIT_TEST:-0}" = "1" ] || claude auth logout 2>/dev/null
  rm -f "$HOME/.local/bin/claude"; rm -rf "$HOME/.local/share/claude" "$HOME/.bun"; rm -f "$HOME/.local/bin/uv" "$HOME/.local/bin/uvx"
  print "✅ انشال Claude Code وBun"
  ask "أمسح إعدادات Claude كلها (~/.claude و ~/.claude.json)؟" && rm -rf "$HOME/.claude" "$HOME/.claude.json" && print "✅ انمسحت الإعدادات"
fi
print "تذكير: الاشتراك نفسه يتلغي من claude.ai > Settings > Billing، مو من هنا."
