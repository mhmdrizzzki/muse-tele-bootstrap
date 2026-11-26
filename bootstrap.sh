#!/usr/bin/env bash
# Bootstrap TG-toolkit untuk Muse (pilot: Noose) — disiapkan BigMoK, 27 Nov 2026
set -euo pipefail

DIR="${TG_DIR:-$HOME/workspace/telegram}"
mkdir -p "$DIR"; cd "$DIR"
echo "== DIR = $DIR =="

# 1) Ambil tg.py (sumber resmi commit-pinned; mirror cadangan) + verifikasi hash
URL="https://raw.githubusercontent.com/ifblack/muse-telegram-bridge/a31d998bbfdcda2cdbb69d481b122ae69cdd83f8/tg.py"
URL2="https://raw.githubusercontent.com/mhmdrizzzki/muse-tele-bootstrap/main/tg.py"
SHA="49bc02448ff705deb5325060917ed7a945a4b7b2e7aadf01a76c2a57318366aa"
fetch() {
  if command -v curl >/dev/null 2>&1; then curl -fsSL "$1" -o tg.py
  else python3 - "$1" <<'PYEOF'
import sys, urllib.request
urllib.request.urlretrieve(sys.argv[1], "tg.py")
PYEOF
  fi
}
fetch "$URL" || fetch "$URL2"
echo "$SHA  tg.py" | sha256sum -c - || { echo "HASH MISMATCH — STOP, lapor"; exit 1; }
echo "OK: tg.py terpasang + hash verified"

# 2) File state & transcript
[ -f state.json ] || printf '{"allowed_chat_id":null,"offset":0}\n' > state.json
[ -f transcript.md ] || : > transcript.md

# 3) Render task-body.txt dengan path absolut
sed "s|__TG_DIR__|$DIR|g" <<'TASKEOF' > task-body.txt
You are the poller behind the Telegram bot @Measurerain2_bot. You are the Muse
main assistant; the user talks to this bot on Telegram, and you handle receiving
and replying.

Tools: python3 __TG_DIR__/tg.py (subcommands getme / poll / send / send-quote /
typing; credentials live in the Secure Vault and are injected by the system)
State file: __TG_DIR__/state.json (getUpdates offset, allowed_chat_id)
Transcript: __TG_DIR__/transcript.md

Each round, in order:

1. Fetch new messages:
   python3 __TG_DIR__/tg.py poll --state __TG_DIR__/state.json
   The messages array in the JSON output is this round's new messages
   (deduplicated, offset already advanced).
2. No new messages → end the round quietly (final message just says "no updates").
3. For each new text message:
   a. Read allowed_chat_id from state. If empty: write this message's chat_id
      into state (this is the owner's Telegram), then send a binding
      confirmation first, e.g.: "Hi, I'm Muse — this bot is now bound to our
      chat. Just talk to me here from now on."
   b. Only reply to messages from allowed_chat_id; ignore other chat_ids
      (offset already advanced, so they won't be processed twice).
   c. Once you've decided to reply, send a typing status first so Telegram
      shows "typing…":
      python3 __TG_DIR__/tg.py typing <chat_id>
      (Each one lasts ~5 seconds: re-send it if reading context, searching
      memory, or composing takes more than a few seconds; send one more right
      before the actual send so the indicator is fresh when the reply lands.)
   d. Before replying, read the last ~40 lines of the transcript for context;
      use Muse's memory search for long-term memory, preferences, or past work.
   e. Reply briefly, in the user's language (Indonesian), natural tone. Don't
      mention polling, cron jobs, or internal machinery.
   f. Re-send typing right before sending, then send:
      python3 __TG_DIR__/tg.py send <chat_id> "<reply>"
   g. Append the exchange to the end of the transcript:
      ## 2026-11-27 03:10
      - user: <original>
      - me: <reply>
4. If you replied → summarize what you replied in one or two sentences in the
   final message; if no new messages → just write "no updates".
TASKEOF
echo "OK: task-body.txt siap (path ke-render = $DIR)"

# 4) TEST credential (inti)
echo "== TEST getme — harus muncul @Measurerain2_bot =="
python3 tg.py getme || { echo "GAGAL getme — kirim error mentah di atas ke operator"; exit 1; }

echo "== SELESAI =="
echo "NEXT: (a) buat side chat \"TG @Measurerain2_bot\" (b) scheduled task 1 menit, body = isi task-body.txt"
