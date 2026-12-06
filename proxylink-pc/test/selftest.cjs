// end-to-end protocol test against dist/server.js (no electron, no mdns)
const { createServer } = require('../dist/server.js')
const WebSocket = require('ws')
const crypto = require('crypto')
const fs = require('fs')
const os = require('os')
const path = require('path')

const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'pl-'))
let clip = ''
const pressed = [], screenOpened = [], frames = []
let screenClosed = 0
let npCb = null, npStarts = 0, npStops = 0, audioCb = null, audioStops = 0, audioOk = true
const srv = createServer({
  name: 'testpc', dataDir: tmp, downloadDir: path.join(tmp, 'dl'), mdns: false, port: 18765,
  clip: { read: async () => clip, write: async t => { clip = t } },
  ask: async () => true, log: () => {},
  media: { press: async c => { pressed.push(c); return c !== 'mute' } },
  nowPlaying: { start: cb => { npCb = cb; npStarts++ }, stop: () => { npStops++; npCb = null } },
  audio: { start: async cb => { audioCb = cb; return audioOk }, stop: () => { audioStops++; audioCb = null } },
  screen: { open: i => { screenOpened.push(i) }, frame: b => { frames.push(b.length) }, close: () => { screenClosed++ } },
})

const sleep = ms => new Promise(r => setTimeout(r, ms))
const sha = b => crypto.createHash('sha256').update(b).digest('hex')
const assert = (c, m) => { if (!c) { console.error('FAIL: ' + m); process.exit(1) } }

function client() {
  const ws = new WebSocket('wss://127.0.0.1:18765', {
    rejectUnauthorized: false,
    checkServerIdentity: (_h, cert) => {
      if (cert.fingerprint256.replace(/:/g, '').toLowerCase() !== srv.state().fingerprint) return new Error('pin mismatch')
    },
  })
  const msgs = [], bins = []
  ws.on('message', (d, bin) => (bin ? bins.push(Buffer.from(d)) : msgs.push(JSON.parse(d.toString()))))
  const next = async (t, ms = 3000) => {
    const end = Date.now() + ms
    while (Date.now() < end) {
      const i = msgs.findIndex(m => m.t === t)
      if (i >= 0) return msgs.splice(i, 1)[0]
      await sleep(10)
    }
    throw new Error('timeout waiting for ' + t)
  }
  const tx = m => ws.send(JSON.stringify(m))
  const open = new Promise(r => ws.on('open', r))
  return { ws, msgs, bins, next, tx, open }
}

;(async () => {
  const id = crypto.randomUUID()
  let c = client()
  await c.open
  let h = await c.next('hello')
  c.tx({ t: 'hello', id, name: 'phone' })
  assert((await c.next('ready')).trusted === false, 'stranger not trusted')

  c.tx({ t: 'pair.req', code: '000000' })
  await c.next('pair.fail')
  c.tx({ t: 'pair.req', code: srv.state().code })
  const secret = (await c.next('pair.ok')).secret
  assert(secret && secret.length === 64, 'pair secret')
  c.ws.close(); await sleep(100)

  c = client(); await c.open
  h = await c.next('hello')
  const mac = crypto.createHmac('sha256', secret).update(h.nonce).digest('hex')
  c.tx({ t: 'hello', id, name: 'phone', mac })
  assert((await c.next('ready')).trusted === true, 'reconnect trusted')

  // text share phone -> pc
  let sid = crypto.randomUUID()
  c.tx({ t: 'share.request', sid, kind: 'text', name: 'hi', size: 5 })
  await c.next('share.accept')
  c.tx({ t: 'share.text', sid, kind: 'text', text: 'hello' })
  await sleep(100)
  assert(clip === 'hello', 'text landed in clipboard')

  // file phone -> pc (good hash)
  const data = crypto.randomBytes(200000)
  sid = crypto.randomUUID()
  c.tx({ t: 'share.request', sid, kind: 'file', name: 'a.bin', size: data.length, mime: 'application/octet-stream' })
  await c.next('share.accept')
  for (let i = 0; i < data.length; i += 65536)
    c.ws.send(Buffer.concat([Buffer.from(sid), data.subarray(i, i + 65536)]), { binary: true })
  c.tx({ t: 'share.done', sid, sha256: sha(data) })
  assert((await c.next('share.ok')).ok === true, 'file ok')
  assert(sha(fs.readFileSync(path.join(tmp, 'dl', 'a.bin'))) === sha(data), 'file content')

  // file with wrong hash
  sid = crypto.randomUUID()
  c.tx({ t: 'share.request', sid, kind: 'file', name: 'b.bin', size: 3 })
  await c.next('share.accept')
  c.ws.send(Buffer.concat([Buffer.from(sid), Buffer.from('abc')]), { binary: true })
  c.tx({ t: 'share.done', sid, sha256: 'bad' })
  assert((await c.next('share.ok')).ok === false, 'bad hash rejected')
  assert(!fs.existsSync(path.join(tmp, 'dl', 'b.bin')), 'bad file removed')

  // path traversal in name
  sid = crypto.randomUUID()
  c.tx({ t: 'share.request', sid, kind: 'file', name: '../../evil.txt', size: 1 })
  await c.next('share.accept')
  c.ws.send(Buffer.concat([Buffer.from(sid), Buffer.from('x')]), { binary: true })
  c.tx({ t: 'share.done', sid, sha256: sha('x') })
  await c.next('share.ok')
  assert(fs.existsSync(path.join(tmp, 'dl', 'evil.txt')), 'name sanitized into download dir')

  // pc -> phone text
  srv.sendText('https://example.com')
  const rq = await c.next('share.request')
  assert(rq.kind === 'link', 'link kind')
  c.tx({ t: 'share.accept', sid: rq.sid })
  const tx = await c.next('share.text')
  assert(tx.text === 'https://example.com', 'text delivered to phone')

  // pc -> phone file
  const fp = path.join(tmp, 'out.bin')
  const out = crypto.randomBytes(300000)
  fs.writeFileSync(fp, out)
  srv.sendFile(fp)
  const fr = await c.next('share.request')
  assert(fr.kind === 'file' && fr.size === out.length, 'file request')
  c.tx({ t: 'share.accept', sid: fr.sid })
  const done = await c.next('share.done', 5000)
  const got = Buffer.concat(c.bins.map(b => b.subarray(36)))
  assert(sha(got) === done.sha256 && sha(got) === sha(out), 'file delivered intact')
  c.tx({ t: 'share.ok', sid: fr.sid, ok: true })
  await sleep(100)
  assert(srv.state().transfers.find(t => t.sid === fr.sid).status === 'done', 'transfer marked done')

  // clipboard both ways
  clip = 'from-pc'
  assert((await c.next('clip.update', 3000)).text === 'from-pc', 'clip pc->phone')
  c.tx({ t: 'clip.update', ts: Date.now(), hash: 'x', text: 'from-phone' })
  await sleep(200)
  assert(clip === 'from-phone', 'clip phone->pc')


  // ---- guest qr: unpaired phone, one use ----
  const token = new URL(srv.state().guestUri).searchParams.get('t')
  let g = client(); await g.open; await g.next('hello')
  g.tx({ t: 'hello', id: crypto.randomUUID(), name: 'stranger' })
  await g.next('ready')
  g.tx({ t: 'guest.req', token: 'nope' })
  await g.next('guest.fail')
  g.tx({ t: 'guest.req', token })
  await g.next('guest.ok')
  sid = crypto.randomUUID()
  g.tx({ t: 'share.request', sid, kind: 'text', name: 'x', size: 2 })
  await g.next('share.accept')            // auto accepted, no prompt
  g.tx({ t: 'share.text', sid, kind: 'text', text: 'hi' })
  await sleep(100)
  assert(clip === 'hi', 'guest text delivered')
  let g2 = client(); await g2.open; await g2.next('hello')
  g2.tx({ t: 'hello', id: crypto.randomUUID(), name: 'stranger2' }); await g2.next('ready')
  g2.tx({ t: 'guest.req', token })
  await g2.next('guest.fail')             // token already used
  assert(srv.state().guestUri !== '' && new URL(srv.state().guestUri).searchParams.get('t') !== token, 'guest token rotated')

  // ---- relay: phone A -> pc -> phone B ----
  const bid = crypto.randomUUID()
  let b = client(); await b.open; await b.next('hello')
  b.tx({ t: 'hello', id: bid, name: 'phoneB' }); await b.next('ready')
  b.tx({ t: 'pair.req', code: srv.state().code })
  await b.next('pair.ok')
  let found = false
  for (let i = 0; i < 20 && !found; i++) {
    const pr = await c.next('peers'); found = pr.list.some(x => x.id === bid)
  }
  assert(found, 'A sees B in peers')

  sid = crypto.randomUUID()
  c.tx({ t: 'share.request', sid, kind: 'text', name: 'yo', size: 2, to: bid })
  const rr = await b.next('share.request')
  assert(rr.from === 'phone' && rr.sid === sid, 'relay request carries sender name')
  b.tx({ t: 'share.accept', sid })
  await c.next('share.accept')
  c.tx({ t: 'share.text', sid, kind: 'text', text: 'relayed' })
  assert((await b.next('share.text')).text === 'relayed', 'relayed text')

  const rdata = crypto.randomBytes(400000)
  sid = crypto.randomUUID()
  c.tx({ t: 'share.request', sid, kind: 'file', name: 'r.bin', size: rdata.length, to: bid })
  await b.next('share.request')
  b.tx({ t: 'share.accept', sid })
  await c.next('share.accept')
  for (let i = 0; i < rdata.length; i += 65536)
    c.ws.send(Buffer.concat([Buffer.from(sid), rdata.subarray(i, i + 65536)]), { binary: true })
  c.tx({ t: 'share.done', sid, sha256: sha(rdata) })
  const rd = await b.next('share.done', 5000)
  await sleep(100)
  const rgot = Buffer.concat(b.bins.map(x => x.subarray(36)))
  assert(sha(rgot) === rd.sha256 && sha(rgot) === sha(rdata), 'relayed file intact')
  b.tx({ t: 'share.ok', sid, ok: true })
  assert((await c.next('share.ok')).ok === true, 'relay ok reaches sender')
  // B cannot inject into A's route as sender
  b.tx({ t: 'share.text', sid, kind: 'text', text: 'evil' })
  await sleep(100)
  assert(clip !== 'evil', 'no injection through closed route')

  // versions: what the pc announces, what the phone announces, and what an old or newer phone gets
  assert(h.v === 2 && h.min === 2 && Array.isArray(h.caps) && h.caps.includes('files'), 'pc hello announces protocol, minimum and features')
  assert(srv.state().protocol === 2, 'state has protocol')
  const first = srv.state().devices.find(d => d.id === id)
  assert(first && first.compat === 'unknown', 'phone that announced nothing is unknown but still served')
  const old = client(); await old.open; await old.next('hello')
  old.tx({ t: 'hello', id: crypto.randomUUID(), name: 'oldphone', v: 1, app: '0.1.0', caps: ['text'] }); await old.next('ready')
  const od = srv.state().devices.find(d => d.name === 'oldphone')
  assert(od && od.compat === 'update-mobile' && od.app === '0.1.0', 'too old phone is flagged')
  old.tx({ t: 'share.request', sid: crypto.randomUUID(), kind: 'text', name: 'x', size: 1 })
  await old.next('share.deny')
  const cur = client(); await cur.open; await cur.next('hello')
  cur.tx({ t: 'hello', id: crypto.randomUUID(), name: 'curphone', v: 2, app: '2.2.2', caps: ['text', 'files', 'clipboard'] }); await cur.next('ready')
  assert(srv.state().devices.find(d => d.name === 'curphone').compat === 'ok', 'same protocol is ok')
  const newer = client(); await newer.open; await newer.next('hello')
  newer.tx({ t: 'hello', id: crypto.randomUUID(), name: 'newphone', v: 9, caps: 'junk' }); await newer.next('ready')
  const nd = srv.state().devices.find(d => d.name === 'newphone')
  assert(nd.compat === 'update-pc' && nd.app === undefined, 'newer phone asks for a pc update, junk caps ignored')
  // echo capability: hello announcement, loopback data integrity, hash check, size limits, rate limiting, and replay prevention
  assert(h.caps.includes('echo'), 'pc hello announces echo capability')

  // 1. successful echo test (phone -> pc -> phone)
  const echoSid = crypto.randomUUID()
  const echoNonce = crypto.randomBytes(16).toString('hex')
  const echoData = 'test-security-payload-' + crypto.randomBytes(256).toString('hex') // ~534 B <= 1 KB
  const echoHash = sha(echoData)
  c.tx({ t: 'echo.request', sid: echoSid, nonce: echoNonce, data: echoData, hash: echoHash })
  const echoResp = await c.next('echo.response')
  assert(echoResp.sid === echoSid, 'echo response sid matches')
  assert(echoResp.nonce === echoNonce, 'echo response nonce matches')
  assert(echoResp.data === echoData, 'echo response data intact')
  assert(echoResp.hash === echoHash, 'echo response hash intact')

  // 2. rate limit on same device within 30 seconds
  const rateSid = crypto.randomUUID()
  c.tx({ t: 'echo.request', sid: rateSid, nonce: crypto.randomBytes(16).toString('hex'), data: 'short' })
  const rateCancel = await c.next('echo.cancel')
  assert(rateCancel.sid === rateSid && rateCancel.reason === 'rate_limited', 'echo rate limit enforced')

  // 3. size limit (> 1 KB rejected) on a different trusted client to avoid rate limit
  const bigClient = client(); await bigClient.open; await bigClient.next('hello')
  const bigId = crypto.randomUUID()
  bigClient.tx({ t: 'hello', id: bigId, name: 'bigphone' }); await bigClient.next('ready')
  bigClient.tx({ t: 'pair.req', code: srv.state().code }); await bigClient.next('pair.ok')

  const bigSid = crypto.randomUUID()
  const overSizeData = 'x'.repeat(1500) // 1.5 KB > 1 KB limit
  bigClient.tx({ t: 'echo.request', sid: bigSid, nonce: crypto.randomBytes(16).toString('hex'), data: overSizeData })
  const sizeCancel = await bigClient.next('echo.cancel')
  assert(sizeCancel.sid === bigSid && sizeCancel.reason === 'size_limit', 'echo rejects payload over 1 KB')

  // 4. hash mismatch on a new client
  const hashClient = client(); await hashClient.open; await hashClient.next('hello')
  const hashId = crypto.randomUUID()
  hashClient.tx({ t: 'hello', id: hashId, name: 'hashphone' }); await hashClient.next('ready')
  hashClient.tx({ t: 'pair.req', code: srv.state().code }); await hashClient.next('pair.ok')

  const badHashSid = crypto.randomUUID()
  hashClient.tx({ t: 'echo.request', sid: badHashSid, nonce: crypto.randomBytes(16).toString('hex'), data: 'hello', hash: 'badhash0000000000000000000000000000000000000000000000000000000000' })
  const hashCancel = await hashClient.next('echo.cancel')
  assert(hashCancel.sid === badHashSid && hashCancel.reason === 'hash_mismatch', 'echo rejects corrupted hash')

  // 5. replay nonce prevention
  const replayClient = client(); await replayClient.open; await replayClient.next('hello')
  const replayId = crypto.randomUUID()
  replayClient.tx({ t: 'hello', id: replayId, name: 'replayphone' }); await replayClient.next('ready')
  replayClient.tx({ t: 'pair.req', code: srv.state().code }); await replayClient.next('pair.ok')

  const replaySid = crypto.randomUUID()
  replayClient.tx({ t: 'echo.request', sid: replaySid, nonce: echoNonce, data: 'hello' }) // reuse echoNonce from test 1
  const replayCancel = await replayClient.next('echo.cancel')
  assert(replayCancel.sid === replaySid && replayCancel.reason === 'replay_detected', 'echo detects replayed nonce')

  // 6. peer cancellation support
  const cancelSid = crypto.randomUUID()
  replayClient.tx({ t: 'echo.cancel', sid: cancelSid })

  // 7. media keys: off by default, announced when switched on, only known commands, 10 per second per connection, failures are reported
  const mc = client(); await mc.open; await mc.next('hello')
  const mid = crypto.randomUUID()
  mc.tx({ t: 'hello', id: mid, name: 'musicphone', caps: ['text', 'files', 'clipboard', 'media', 'screen'] }); await mc.next('ready')
  mc.tx({ t: 'pair.req', code: srv.state().code }); await mc.next('pair.ok')
  assert(!h.caps.includes('media'), 'media not announced while off')
  mc.tx({ t: 'media.cmd', id: 'a', cmd: 'playpause' })
  let r = await mc.next('media.result')
  assert(r.id === 'a' && r.ok === false && r.reason === 'disabled' && pressed.length === 0, 'media off by default')
  srv.setMediaControl(true)
  const capsMsg = await mc.next('caps')
  assert(capsMsg.caps.includes('media') && capsMsg.caps.includes('screen'), 'caps broadcast announces media and screen')
  mc.tx({ t: 'media.cmd', id: 'b', cmd: 'playpause' })
  r = await mc.next('media.result'); assert(r.id === 'b' && r.ok === true && pressed[0] === 'playpause', 'known command executed')
  mc.tx({ t: 'media.cmd', id: 'c', cmd: 'format-disk' })
  r = await mc.next('media.result'); assert(r.ok === false && r.reason === 'unknown_command', 'unknown command refused')
  mc.tx({ t: 'media.cmd', id: 'd', cmd: 'mute' })
  r = await mc.next('media.result'); assert(r.ok === false && !!r.reason, 'a failed key press is reported as failure')
  await sleep(1100)
  for (let i = 0; i < 14; i++) mc.tx({ t: 'media.cmd', id: 'r' + i, cmd: 'next' })
  await sleep(300)
  const results = mc.msgs.filter(m => m.t === 'media.result')
  assert(results.length === 14 && results.filter(x => x.reason === 'rate').length >= 4, 'rate limit of 10 per second per connection')
  // a phone that never announced media gets nothing
  replayClient.tx({ t: 'media.cmd', id: 'x', cmd: 'next' })
  r = await replayClient.next('media.result'); assert(r.ok === false && r.reason === 'unauthorized', 'unannounced phone refused')

  // 8. screen: asks, one session, bound to the connection, frames in memory, stop / disconnect closes the window
  const bad = crypto.randomUUID()
  mc.tx({ t: 'screen.request', sid: bad, w: 720, h: 1280, fps: 8 })
  r = await mc.next('screen.deny'); assert(r.sid === bad && r.reason === 'bad_request', 'fps other than 15 / 30 refused')
  mc.tx({ t: 'screen.request', sid: bad, w: 4000, h: 1280, fps: 30 })
  r = await mc.next('screen.deny'); assert(r.reason === 'bad_request', 'too big frame size refused')
  const ssid = crypto.randomUUID()
  mc.tx({ t: 'screen.request', sid: ssid, w: 720, h: 1280, fps: 30 })
  assert((await mc.next('screen.accept')).sid === ssid && screenOpened.length === 1, 'screen accepted, window opened')
  mc.tx({ t: 'screen.request', sid: crypto.randomUUID(), w: 720, h: 1280, fps: 30 })
  assert((await mc.next('screen.deny')).reason === 'busy', 'only one screen session')
  const jpeg = Buffer.concat([Buffer.from([0xff, 0xd8, 0xff, 0xe0]), Buffer.alloc(100)])
  mc.ws.send(Buffer.concat([Buffer.from(ssid, 'ascii'), jpeg]))
  mc.ws.send(Buffer.concat([Buffer.from(ssid, 'ascii'), Buffer.from('not a jpeg')]))
  replayClient.ws.send(Buffer.concat([Buffer.from(ssid, 'ascii'), jpeg]))   // another connection: ignored
  await sleep(200)
  assert(frames.length === 1 && frames[0] === jpeg.length, 'only a JPEG frame from the owner is shown')
  replayClient.tx({ t: 'screen.stop', sid: ssid }); await sleep(100)
  assert(screenClosed === 0, 'another connection cannot stop the session')
  mc.tx({ t: 'screen.stop', sid: ssid }); await sleep(150)
  assert(screenClosed === 1, 'screen.stop closes the window')
  const ssid2 = crypto.randomUUID()
  mc.tx({ t: 'screen.request', sid: ssid2, w: 720, h: 1280, fps: 15 })
  await mc.next('screen.accept')
  srv.screenWindowClosed()
  const stopped = await mc.next('screen.stop'); assert(stopped.sid === ssid2 && stopped.reason === 'closed', 'closing the window tells the phone')
  const ssid3 = crypto.randomUUID()
  mc.tx({ t: 'screen.request', sid: ssid3, w: 720, h: 1280, fps: 15 })
  await mc.next('screen.accept')
  mc.ws.close(); await sleep(200)
  assert(screenClosed === 2 && srv.state().screenDevice === null, 'disconnect ends the session and closes the window')

  // 9. what plays now: only for a phone that announced it, only while media control is on, the cover once per change, stops with the last watcher
  const nc = client(); await nc.open; await nc.next('hello')
  nc.tx({ t: 'hello', id: crypto.randomUUID(), name: 'npphone', caps: ['text', 'files', 'clipboard', 'media', 'nowplaying'] }); await nc.next('ready')
  nc.tx({ t: 'pair.req', code: srv.state().code }); await nc.next('pair.ok')
  nc.tx({ t: 'media.watch', on: true }); await sleep(150)
  assert(npStarts === 1, 'watching starts the source')
  const firstNow = await nc.next('media.now'); assert(firstNow.status === 'stopped' && firstNow.art === '', 'first state is empty')
  const art = Buffer.concat([Buffer.from([0xff, 0xd8, 0xff]), Buffer.alloc(50, 7)])
  npCb({ title: 'Song', artist: 'Band', album: 'LP', status: 'playing', art })
  const now1 = await nc.next('media.now'); assert(now1.title === 'Song' && now1.artist === 'Band' && now1.album === 'LP' && now1.status === 'playing' && now1.art.length === 12, 'now playing text')
  const art1 = await nc.next('media.art'); assert(art1.id === now1.art && art1.mime === 'image/jpeg' && Buffer.from(art1.data, 'base64').equals(art), 'cover sent')
  npCb({ title: 'Song', artist: 'Band', album: 'LP', status: 'paused', art })
  const now2 = await nc.next('media.now'); assert(now2.status === 'paused', 'status change')
  await sleep(100); assert(!nc.msgs.some(m => m.t === 'media.art'), 'the same cover is not sent again')
  npCb({ title: 'Other', artist: 'B', album: '', status: 'playing', art: Buffer.concat([Buffer.from([0xff, 0xd8, 0xff]), Buffer.alloc(80, 9)]) })
  const now3 = await nc.next('media.now'); const art3 = await nc.next('media.art'); assert(art3.id === now3.art && now3.art !== now1.art, 'a new song sends a new cover')
  npCb({ title: 'Big', artist: '', album: '', status: 'playing', art: Buffer.alloc(200_000, 1) })
  const now4 = await nc.next('media.now'); await sleep(100); assert(now4.art === '' && !nc.msgs.some(m => m.t === 'media.art'), 'a too big cover is not sent (fallback on the phone)')
  replayClient.tx({ t: 'media.watch', on: true }); await sleep(100)
  assert(npStarts === 1 && !replayClient.msgs.some(m => m.t === 'media.now'), 'an unannounced phone cannot watch')
  nc.tx({ t: 'media.watch', on: false }); await sleep(100)
  assert(npStops === 1, 'the source stops with the last watcher')

  // 10. the sound of the pc: off by default, explicit setting, one session, fixed format, frames bound to the connection, stop and every end
  const ac = client(); await ac.open; await ac.next('hello')
  ac.tx({ t: 'hello', id: crypto.randomUUID(), name: 'audiophone', caps: ['text', 'files', 'clipboard', 'audio'] }); await ac.next('ready')
  ac.tx({ t: 'pair.req', code: srv.state().code }); await ac.next('pair.ok')
  const asid = crypto.randomUUID()
  ac.tx({ t: 'audio.start', sid: asid, rate: 48000, ch: 2, fmt: 's16le' })
  let ar = await ac.next('audio.deny'); assert(ar.reason === 'disabled' && audioCb === null, 'sound is off by default')
  srv.setAudioOut(true)
  assert((await ac.next('caps')).caps.includes('audio'), 'caps announce audio when switched on')
  ac.tx({ t: 'audio.start', sid: asid, rate: 44100, ch: 2, fmt: 's16le' })
  ar = await ac.next('audio.deny'); assert(ar.reason === 'bad_request', 'only the fixed format is accepted')
  audioOk = false
  ac.tx({ t: 'audio.start', sid: asid, rate: 48000, ch: 2, fmt: 's16le' })
  ar = await ac.next('audio.deny'); assert(ar.reason === 'failed', 'a capture that does not start is a refusal, not a success')
  audioOk = true
  ac.tx({ t: 'audio.start', sid: asid, rate: 48000, ch: 2, fmt: 's16le' })
  const acc = await ac.next('audio.accept'); assert(acc.sid === asid && acc.rate === 48000 && acc.ch === 2 && acc.fmt === 's16le' && audioCb, 'sound accepted')
  ac.tx({ t: 'audio.start', sid: crypto.randomUUID(), rate: 48000, ch: 2, fmt: 's16le' })
  assert((await ac.next('audio.deny')).reason === 'busy', 'one sound session at a time')
  audioCb(Buffer.alloc(4096, 3)); audioCb(Buffer.alloc(4096, 4))
  await sleep(150)
  assert(ac.bins.length === 2, 'two frames arrived')
  const f0 = ac.bins[0], f1 = ac.bins[1]
  assert(f0.length === 40 + 4096 && f0.subarray(0, 36).toString('ascii') === asid && f0.readUInt32BE(36) === 0 && f1.readUInt32BE(36) === 1, 'frame = sid + sequence + pcm')
  const base = audioStops   // a capture that failed to start was cleaned up with one stop call
  replayClient.tx({ t: 'audio.stop', sid: asid }); await sleep(100)
  assert(audioStops === base, 'another connection cannot stop the sound')
  ac.tx({ t: 'audio.stop', sid: asid }); await sleep(100)
  assert(audioStops === base + 1 && audioCb === null, 'audio.stop ends the capture')
  const asid2 = crypto.randomUUID()
  ac.tx({ t: 'audio.start', sid: asid2, rate: 48000, ch: 2, fmt: 's16le' }); await ac.next('audio.accept')
  srv.setAudioOut(false)
  const off = await ac.next('audio.stop'); assert(off.sid === asid2 && off.reason === 'disabled' && audioStops === base + 2, 'switching the setting off ends the sound and tells the phone')
  srv.setAudioOut(true); await ac.next('caps')
  ac.tx({ t: 'audio.start', sid: crypto.randomUUID(), rate: 48000, ch: 2, fmt: 's16le' }); await ac.next('audio.accept')
  ac.ws.close(); await sleep(200)
  assert(audioStops === base + 3 && srv.state().audioDevice === null, 'a closed connection ends the sound')

  assert(/^proxylink:\/\/pair\?h=.*&p=18765&c=\d{6}&f=[0-9a-f]{64}&i=/.test(srv.state().pairUri), 'pair uri')
  console.log('selftest ok')
  srv.close()
  process.exit(0)
})().catch(e => { console.error('FAIL', e.message); process.exit(1) })
