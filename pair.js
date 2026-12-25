// Approves ONE Telegram pairing code, the same way the plugin's /telegram:access skill does, but from the
// owner's own Terminal (the secretary session is deliberately not allowed to touch this file).
// Usage: bun pair.js <code>     Exit: 0 paired, 2 no such code, 3 expired, 4 bad state.
const fs = require('fs'), path = require('path')
const dir = process.env.TELEGRAM_STATE_DIR ||
  path.join(process.env.CLAUDE_CONFIG_DIR || path.join(process.env.HOME, '.claude'), 'channels', 'telegram')
const file = path.join(dir, 'access.json')
const code = String(process.argv[2] || '').trim().toLowerCase()
let a
try { a = JSON.parse(fs.readFileSync(file, 'utf8')) } catch (e) { console.log('NOFILE'); process.exit(4) }
const pending = a.pending || {}
const key = Object.keys(pending).find(k => k.toLowerCase() === code)
if (!code || !key) { console.log('NOCODE'); process.exit(2) }
const p = pending[key]
if (!p || !p.senderId || !(p.expiresAt > Date.now())) { console.log('EXPIRED'); process.exit(3) }
const sender = String(p.senderId), chat = String(p.chatId || p.senderId)
a.allowFrom = Array.from(new Set([...(a.allowFrom || []), sender]))
a.pending = {}                      // drop this code and any other waiting stranger
a.dmPolicy = 'allowlist'            // lock: only the paired account can talk to the bot
a.groups = a.groups || {}
const tmp = file + '.tmp'
fs.writeFileSync(tmp, JSON.stringify(a, null, 2) + '\n', { mode: 0o600 })
fs.renameSync(tmp, file)
fs.mkdirSync(path.join(dir, 'approved'), { recursive: true, mode: 0o700 })
fs.writeFileSync(path.join(dir, 'approved', sender), chat, { mode: 0o600 })   // server sends "Paired!" and removes it
console.log('PAIRED ' + sender)
