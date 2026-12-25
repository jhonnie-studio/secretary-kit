#!/bin/zsh
# Local, free speech-to-text for Telegram voice notes (nothing leaves the laptop).
# Installs into ~/Secretary/.kit/voice only: uv (official installer, no sudo), a private Python, pywhispercpp, the Whisper model.
# Usage: zsh voice-setup.sh            (KIT_TEST=1 + MODEL_SRC=<local file> lets a test reuse an existing model file)
set -u
export PATH="$HOME/.local/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"
K="${0:A:h}"; [ -e "$K/config" ] && . "$K/config"
SEC_DIR="${SEC_DIR:-$HOME/Secretary}"; V="${VOICE_DIR:-$SEC_DIR/.kit/voice}"
MODEL_NAME="ggml-large-v3-turbo.bin"; MODEL_SIZE=1624555275
MODEL_SHA="1fc70f774d38eb169993ac391eea357ef47c88757ef72ee5943879b7e8e2bc69"
MODEL_URL="https://huggingface.co/ggerganov/whisper.cpp/resolve/main/$MODEL_NAME"
say() { print -r -- "$*"; }; ok() { say "✅ $*"; }; stop() { say "❌ $*"; say "السكرتير يشتغل عادي بدون فويس. الفويس بس اللي ما تركّب."; exit 1; }

[ "$(uname -m)" = "arm64" ] || stop "تفريغ الفويس الجاهز لمعالج Apple Silicon بس. هالجهاز Intel ويحتاج بناء يدوي (Xcode Command Line Tools)."
free=$(df -k "$HOME" | tail -1 | awk '{printf "%d", $4/1048576}')
[ -s "$V/models/$MODEL_NAME" ] || [ "$free" -ge 4 ] || stop "الفويس يحتاج 4 جيقا فاضية (الموديل 1.6 جيقا). الموجود ${free}."
mkdir -p "$V/models" "$V/cache" || stop "ما قدرت أسوي مجلد الفويس."
export UV_CACHE_DIR="$V/cache" UV_PYTHON_INSTALL_DIR="$V/python" UV_NO_PROGRESS=1

if ! command -v uv >/dev/null; then
  [ "${KIT_TEST:-0}" = "1" ] && stop "وضع التجربة: uv مو موجود"
  say "أنزّل uv (مدير بايثون الرسمي من Astral، بدون صلاحيات مدير)…"
  curl -LsSf -m 300 https://astral.sh/uv/install.sh | sh >/dev/null 2>&1 || stop "فشل تنزيل uv."
  command -v uv >/dev/null || stop "تركّب uv بس ما لقيته في ~/.local/bin."
fi
ok "uv: $(uv --version)"
if [ ! -x "$V/venv/bin/python" ]; then
  say "أجهّز بايثون خاص بالسكرتير (ما يلمس بايثون النظام)…"
  uv venv --quiet --python 3.12 "$V/venv" || stop "ما قدرت أجهّز بايثون."
fi
uv pip install --quiet --python "$V/venv/bin/python" "pywhispercpp==1.5.1" || stop "ما تركّبت مكتبة التفريغ."
uv pip install --quiet --python "$V/venv/bin/python" "av" 2>/dev/null || say "ℹ️ مكتبة التحويل الاحتياطية (av) ما تركّبت؛ بنعتمد على afconvert حق الماك."
ok "مكتبة التفريغ مركّبة"

M="$V/models/$MODEL_NAME"
if [ ! -s "$M" ]; then
  if [ -n "${MODEL_SRC:-}" ]; then ln -s "$MODEL_SRC" "$M"
  else
    say "أنزّل موديل التفريغ (1.6 جيقا، ياخذ دقايق حسب النت)…"
    curl -L --fail -m 3600 -C - -o "$M.part" "$MODEL_URL" || stop "فشل تنزيل الموديل. أعيدي الأمر ويكمّل من وين وقف."
    mv "$M.part" "$M"
  fi
fi
[ "$(stat -L -f %z "$M")" = "$MODEL_SIZE" ] || stop "حجم الموديل غلط. احذفي $M وأعيدي الأمر."
say "أتحقق من سلامة الموديل (SHA-256)…"
[ "$(shasum -a 256 "$M" | awk '{print $1}')" = "$MODEL_SHA" ] || stop "بصمة الموديل ما تطابق المصدر الرسمي. احذفي $M وأعيدي الأمر."
ok "الموديل سليم ومطابق للمصدر"
ok "الفويس جاهز. جرّبيه: أرسلي للبوت رسالة صوتية."
