# protocol: music control and screen sharing (phone -> pc)

protocol number stays **2**. two new feature keys in the `caps` lists: `media` and `screen`. the phone announces both in its hello; the pc announces `screen`
always (when it has the window) and `media` only while the user allowed it in the pc app (setting `mediaControl`, off by default, stored in state.json).
an older phone or pc simply does not list them, so the other side hides the feature. theme and layout JSON schemas are not touched.

## caps update
pc -> phone, when the pc setting changes while connected: `{ "t": "caps", "caps": [ ... ] }` (the whole list, trusted connections only).

## music control (media)
- phone -> pc: `{ "t": "media.cmd", "id": "<=32 chars", "cmd": "playpause" | "next" | "prev" | "volup" | "voldown" | "mute" }`
- pc -> phone: `{ "t": "media.result", "id": "...", "ok": true }` or `{ ..., "ok": false, "reason": "disabled" | "unauthorized" | "unknown_command" | "rate" | "unsupported" | "failed" }`
- accepted only from a paired, non-guest connection that announced `media`. the limit is 10 media.cmd per second per connection (every message counts).
- `ok: true` only when the key press was really sent (Windows: keybd_event through one PowerShell process); other systems answer `unsupported`.
- the phone shows the answer; with no answer in 5 s it shows a failure.

## screen sharing (screen), phone -> pc only
- phone -> pc: `{ "t": "screen.request", "sid": "<uuid>", "w": 16..1280, "h": 16..1280, "fps": 15 | 30, "name": "..." }`
- pc -> phone: `{ "t": "screen.accept", "sid" }` or `{ "t": "screen.deny", "sid", "reason": "declined" | "busy" | "unauthorized" | "bad_request" | "failed" }`
- the pc asks its user for every session (no stored "always accept"). one session at a time. the sid must be new and belongs to the connection that asked.
- frames: binary websocket message = 36 bytes ASCII sid + one JPEG (longest side <= 1280 px, <= 900 000 bytes). only the owning connection is accepted,
  other frames are dropped; the pc accepts at most 45 frames per second. frames are shown from memory, nothing is written to disk.
- the phone sends only the newest image, at most the chosen fps (15 or 30), and drops a frame while more than 256 KiB still wait in the socket.
- end: `{ "t": "screen.stop", "sid", "reason"? }` from either side. the window on the pc closing sends it with reason `closed`; a closed connection ends the
  session and the window.

## what plays now (nowplaying), pc -> phone
feature key `nowplaying`, announced by the pc together with `media` (same pc switch "allow media control"), announced by the phone in its hello.
- phone -> pc: `{ "t": "media.watch", "on": true | false }`. the pc starts reading the Windows media session only while at least one phone watches.
- pc -> phone: `{ "t": "media.now", "title", "artist", "album", "status": "playing" | "paused" | "stopped", "art": "<12 hex id of the cover or empty>" }` on every change
  (and once at the start of watching).
- pc -> phone: `{ "t": "media.art", "id": "<same id>", "mime": "image/jpeg", "data": "<base64>" }`, sent once per changed cover (256 px at most, 150 000 bytes at most;
  a bigger one is not sent, then `art` is empty). the phone shows its own fallback cover when there is none.
- the phone shows it in the system media player (MediaSession + media notification: title, artist, cover, previous / play-pause / next). the buttons send `media.cmd`
  (`prev`, `playpause`, `next`); the shown state changes only when the pc reports it in the next `media.now`.

## the sound of the pc in the phone (audio), pc -> phone
feature key `audio`, announced by the pc only while the user allowed it in the pc app (setting `audioOut`, off by default, Windows only) and announced by the phone in its hello.
the phone must also have the permission switched on (Settings > Music on the pc) and the user starts it on the dashboard (tile "Sound from the pc": where should it play, on the pc or in this phone).
- phone -> pc: `{ "t": "audio.start", "sid": "<uuid>", "rate": 48000, "ch": 2, "fmt": "s16le" }` (only this format is accepted)
- pc -> phone: `{ "t": "audio.accept", "sid", "rate", "ch", "fmt" }` or `{ "t": "audio.deny", "sid", "reason": "disabled" | "busy" | "unauthorized" | "bad_request" | "failed" }`
- binary frames pc -> phone: 36 bytes ASCII sid + 4 bytes sequence number (big endian) + raw PCM, 1024 stereo frames (4096 bytes, about 21 ms) each.
- latency: the pc drops a frame while more than 128 KiB wait in the socket (the sequence number shows the gap); the phone prebuffers 3 frames and drops the oldest above 10.
- end: `{ "t": "audio.stop", "sid", "reason"? }` from either side. also ended by: the pc switch turned off (reason `disabled`), a closed connection, unplugged headphones, lost audio focus.
- one session at a time; only a paired, non-guest connection that announced `audio`; the frames are taken only from the session of that connection. nothing is stored.
