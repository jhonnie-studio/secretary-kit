# secretary-kit

A small installer that turns a Mac into a personal secretary you talk to on Telegram.
It runs [Claude Code](https://code.claude.com) with the official Telegram channel plugin, under **your own**
Claude account, with **your own** Telegram bot. Nothing is hosted for you and nothing is sent to the authors.

The on-screen text is in Arabic.

## What you need

- A Mac with macOS 13 or later, 4 GB of memory and 8 GB of free disk space
- A Claude subscription that includes Claude Code (Pro or higher)
- A Telegram bot of your own (create it with @BotFather, keep its token private)
- Optional, for voice replies: an ElevenLabs account and an API key with the Text to Speech permission

## Install

Paste one line in Terminal (fill in the three values; `TG_ID` is optional):

```
SEC_NAME="<secretary name>" OWNER_NAME="<your name>" TG_ID="<your numeric Telegram id>" zsh -c "$(curl -fsSL https://raw.githubusercontent.com/jhonnie-studio/secretary-kit/main/go.sh)"
```

It will ask you, in this order, to: sign in to Claude in the browser, paste your bot token (hidden),
press Enter through Claude Code's first-run questions and type `/exit`, and, optionally, paste an ElevenLabs key (hidden).
Without `TG_ID` it also asks for the 6-character pairing code your bot sends you.
If anything stops, paste the same line again: finished steps are skipped.

## What it installs, and where

| What | Where |
| :-- | :-- |
| These kit files | `~/secretary-kit` and a working copy in `~/Secretary/.kit` |
| Claude Code (official installer) | `~/.local/bin/claude` |
| Bun (needed by the Telegram plugin) | `~/.bun` |
| The secretary's folder: instructions, notes, reminders | `~/Secretary` |
| Local voice-note transcription (Apple Silicon only): uv, a private Python, a 1.6 GB Whisper model | `~/Secretary/.kit/voice` |
| A LaunchAgent that keeps the session running after you log in | `~/Library/LaunchAgents/com.secretary.keeper.plist` |
| Your bot token and the list of allowed Telegram accounts | `~/.claude/channels/telegram/` (mode 600) |
| Your ElevenLabs key, if you add one | your login Keychain, item `secretary-elevenlabs` |

No `sudo`, no remote access, no system settings are changed.

## Permissions

Claude Code runs in its default mode (it asks), never with permission checks skipped. See `settings.json`.

- Allowed without asking: read and write inside `~/Secretary`, web search and fetch, replying on Telegram,
  reading files Telegram delivered, and the kit's own transcribe and speak scripts.
- Always denied: `sudo`, `rm`, reading `~/.ssh`, the Keychain files, the bot token and the access list,
  and editing Claude's settings, the kit, or LaunchAgents.
- Anything else: an approval request is sent to you on Telegram.
- The bot answers one Telegram account only: yours.

## Limits

- It works only while the Mac is awake, online and logged in. On power with the lid open it is kept awake.
- Telegram channels in Claude Code are a research preview and may change.
- Usage counts against your Claude plan; voice replies count against your ElevenLabs plan.

## Check and uninstall

```
zsh ~/Secretary/.kit/check.sh             # health check
zsh ~/Secretary/.kit/uninstall.sh         # stop it, keep everything
zsh ~/Secretary/.kit/uninstall.sh --all   # remove, asking before each deletion
zsh ~/Secretary/.kit/voice-out-setup.sh --remove   # delete the ElevenLabs key from the Keychain
```
