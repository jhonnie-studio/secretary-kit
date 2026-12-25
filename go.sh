#!/bin/zsh
# One-line setup for the personal secretary kit (macOS). Meant to be run in the owner's own Terminal as:
#   SEC_NAME="..." OWNER_NAME="..." TG_ID="..." zsh -c "$(curl -fsSL <BASE>/go.sh)"
# It downloads the kit files (plain HTTPS, no git) into ~/secretary-kit, then runs
# "install" and "finish" in the same window. Pasting the same line again after a failure is safe:
# the download is redone into a fresh folder and every finished step is skipped.
# Options (env): KIT_BASE_URL (where the files are served), KIT_DEST (default ~/secretary-kit).
set -u
BASE="${KIT_BASE_URL:-https://raw.githubusercontent.com/jhonnie-studio/secretary-kit/main}"
DEST="${KIT_DEST:-$HOME/secretary-kit}"
FILES=(install-mac.sh keeper.sh check.sh uninstall.sh pair.js voice-setup.sh transcribe.sh transcribe.py speak.sh voice-out-setup.sh CLAUDE.md.tmpl settings.json keeper.plist.tmpl)
export PATH="$HOME/.local/bin:$HOME/.bun/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"
[ -n "${SEC_NAME:-}" ] && export SEC_NAME
[ -n "${OWNER_NAME:-}" ] && export OWNER_NAME
[ -n "${TG_ID:-}" ] && export TG_ID

say()  { print -r -- "$*"; }
stop() { say "❌ $*"; say "ما تغيّر شي في جهازك من هالخطوة. الصقي نفس السطر مرة ثانية، وإذا تكرر صوّري الشاشة."; exit 1; }

[ "$(uname -s)" = "Darwin" ] || stop "هذا للماك بس."
[ "$(id -u)" = "0" ] && stop "لا تشغّليه بـ sudo. شغّليه بحسابك العادي."
command -v curl >/dev/null || stop "ناقص الأمر curl."

say "— تنزيل ملفات السكرتير —"
TMP=$(mktemp -d "${TMPDIR:-/tmp}/secretary-kit.XXXXXX") || stop "ما قدرت أسوي مجلد مؤقت."
trap 'rm -rf "$TMP"' EXIT
for f in $FILES; do
  curl -fsSL -m 60 --retry 2 -o "$TMP/$f" "$BASE/$f" || stop "ما نزل الملف: $f (شيّكي الإنترنت)."
  [ -s "$TMP/$f" ] || stop "الملف نزل فاضي: $f"
done
# A web error page saved as a file must never be run: every script has to start with a shebang and parse.
for f in $FILES; do
  case "$f" in
    *.sh) [ "$(head -c 10 "$TMP/$f")" = "#!/bin/zsh" ] && zsh -n "$TMP/$f" 2>/dev/null || stop "الملف $f نزل ناقص أو خربان." ;;
  esac
done
grep -q '"permissions"' "$TMP/settings.json" || stop "الملف settings.json نزل ناقص أو خربان."
say "✅ نزلت الملفات (${#FILES} ملف)."

# Swap the folder in only after everything downloaded and checked. Only ever replace a folder that is ours.
if [ -e "$DEST" ]; then
  [ -f "$DEST/install-mac.sh" ] || stop "فيه مجلد اسمه $DEST مو من ملفاتنا. غيّري اسمه ثم أعيدي."
  rm -rf "$DEST.old"; mv "$DEST" "$DEST.old" || stop "ما قدرت أبدّل المجلد القديم: $DEST"
fi
mkdir -p "$DEST" && cp "$TMP"/* "$DEST"/ || stop "ما قدرت أكتب في $DEST"
rm -rf "$DEST.old"

export KIT_GO=1
zsh "$DEST/install-mac.sh" install || exit 1
SEC_DIR="${SEC_DIR:-$HOME/Secretary}"
zsh "$SEC_DIR/.kit/install-mac.sh" finish
