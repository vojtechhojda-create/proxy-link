"use strict";
var __importDefault = (this && this.__importDefault) || function (mod) {
    return (mod && mod.__esModule) ? mod : { "default": mod };
};
Object.defineProperty(exports, "__esModule", { value: true });
exports.MEDIA_CMDS = exports.MIN_MOBILE_PROTOCOL = exports.PROTOCOL = void 0;
exports.createServer = createServer;
const ws_1 = require("ws");
const bonjour_service_1 = require("bonjour-service");
const node_crypto_1 = require("node:crypto");
const node_https_1 = require("node:https");
const node_os_1 = require("node:os");
const selfsigned_1 = __importDefault(require("selfsigned"));
const node_fs_1 = require("node:fs");
const node_path_1 = require("node:path");
const MAX_FILE = 4_000_000_000;
const MAX_TEXT = 100_000;
// versions: PROTOCOL is what this pc speaks, MIN_MOBILE_PROTOCOL the lowest mobile protocol that still gets the basic transfers.
// the hello message announces them with the app version and the features (caps). a phone that announces nothing is an older app:
// it is not blocked, its basic transfers keep working. a phone that announces a protocol below the minimum gets no transfers
exports.PROTOCOL = 2;
exports.MIN_MOBILE_PROTOCOL = 2;
const PC_CAPS = ['text', 'files', 'clipboard', 'echo'];
// features announced only when this pc really offers them (see caps() below): 'media' = the phone may press media keys here (the user switched it on
// in the pc app, off by default), 'screen' = the phone may show its screen in a window here. both are announced in hello caps; PROTOCOL stays 2
exports.MEDIA_CMDS = ['playpause', 'next', 'prev', 'volup', 'voldown', 'mute'];
const MEDIA_RATE = 10; // media.cmd per second per connection (every received media.cmd counts, valid or not)
const SCREEN_MAX_EDGE = 1280; // px, longest side of a shared screen frame
const SCREEN_MAX_FRAME = 900_000; // bytes of one JPEG frame (the websocket payload limit is 1 MiB)
const SCREEN_MAX_FPS_IN = 45; // frames per second the pc accepts at most (the phone sends 15 or 30)
const ART_MAX = 150_000; // bytes of a cover picture (JPEG) that is sent to the phone; a bigger one is not sent (the phone shows its fallback)
const AUDIO_RATE = 48000; // the pc audio stream is fixed: 48 kHz, 2 channels, signed 16 bit little endian, raw PCM in frames of about 21 ms
const AUDIO_CH = 2;
const AUDIO_MAX_BUFFERED = 128 * 1024; // bytes waiting in the socket; above it the audio frame is dropped, never queued (the latency stays small)
const MAX_ECHO_FILE = 1024;
const ECHO_TIMEOUT_MS = 10_000;
const ECHO_RATE_LIMIT_MS = 30_000;
const CHUNK = 65_536;
const SID = /^[0-9a-f-]{36}$/i;
const MIME = {
    '.png': 'image/png', '.jpg': 'image/jpeg', '.jpeg': 'image/jpeg', '.gif': 'image/gif',
    '.webp': 'image/webp', '.mp4': 'video/mp4', '.mp3': 'audio/mpeg', '.pdf': 'application/pdf',
    '.txt': 'text/plain', '.zip': 'application/zip',
};
const sleep = (ms) => new Promise(r => setTimeout(r, ms));
const sha = (s) => (0, node_crypto_1.createHash)('sha256').update(s).digest('hex');
const mac = (secret, nonce) => (0, node_crypto_1.createHmac)('sha256', secret).update(nonce).digest('hex');
const eq = (a, b) => a.length === b.length && (0, node_crypto_1.timingSafeEqual)(Buffer.from(a), Buffer.from(b));
const safeName = (n) => (0, node_path_1.basename)(String(n ?? '')).replace(/[\\/:*?"<>|\x00-\x1f]/g, '_').slice(0, 120) || 'file';
const fmt = (b) => (b < 1024 ? `${b} B` : b < 1048576 ? `${(b / 1024).toFixed(1)} KB` : `${(b / 1048576).toFixed(1)} MB`);
function loadCert(dir) {
    const certFile = (0, node_path_1.join)(dir, 'cert.pem');
    const keyFile = (0, node_path_1.join)(dir, 'key.pem');
    if (!(0, node_fs_1.existsSync)(certFile) || !(0, node_fs_1.existsSync)(keyFile)) {
        const pems = selfsigned_1.default.generate([{ name: 'commonName', value: 'proxylink' }], {
            keySize: 2048, days: 3650, algorithm: 'sha256',
        });
        (0, node_fs_1.writeFileSync)(certFile, pems.cert);
        (0, node_fs_1.writeFileSync)(keyFile, pems.private, { mode: 0o600 });
    }
    const cert = (0, node_fs_1.readFileSync)(certFile, 'utf8');
    const key = (0, node_fs_1.readFileSync)(keyFile, 'utf8');
    const fingerprint = new node_crypto_1.X509Certificate(cert).fingerprint256.replace(/:/g, '').toLowerCase();
    return { cert, key, fingerprint };
}
function lanIps() {
    const out = [];
    for (const list of Object.values((0, node_os_1.networkInterfaces)())) {
        for (const i of list ?? [])
            if (i.family === 'IPv4' && !i.internal)
                out.push(i.address);
    }
    const priv = (a) => /^(192\.168\.|10\.|172\.(1[6-9]|2\d|3[01])\.)/.test(a);
    return out.sort((a, b) => Number(priv(b)) - Number(priv(a)));
}
function uniquePath(dir, name) {
    const ext = (0, node_path_1.extname)(name);
    const base = name.slice(0, name.length - ext.length);
    let p = (0, node_path_1.join)(dir, name);
    let i = 1;
    while ((0, node_fs_1.existsSync)(p))
        p = (0, node_path_1.join)(dir, `${base} (${i++})${ext}`);
    return p;
}
function createServer(opts) {
    const port = opts.port ?? 8765;
    (0, node_fs_1.mkdirSync)(opts.dataDir, { recursive: true });
    (0, node_fs_1.mkdirSync)(opts.downloadDir, { recursive: true });
    const stateFile = (0, node_path_1.join)(opts.dataDir, 'state.json');
    const st = (0, node_fs_1.existsSync)(stateFile)
        ? JSON.parse((0, node_fs_1.readFileSync)(stateFile, 'utf8'))
        : { id: '', paired: {}, acceptStrangers: true };
    if (!st.id)
        st.id = (0, node_crypto_1.randomUUID)();
    st.paired ??= {};
    st.acceptStrangers ??= true;
    st.mediaControl ??= false; // remote media keys are OFF until the user turns them on in the pc app
    st.audioOut ??= false; // sending the sound of this pc to a phone is OFF until the user turns it on in the pc app
    const save = () => (0, node_fs_1.writeFileSync)(stateFile, JSON.stringify(st, null, 2));
    save();
    const tls = loadCert(opts.dataDir);
    let code = String((0, node_crypto_1.randomInt)(100000, 1000000));
    let fails = 0;
    let lastHash = '';
    let lastNotify = 0;
    let guestToken = (0, node_crypto_1.randomBytes)(9).toString('hex');
    let guestExpires = Date.now() + 5 * 60_000;
    let preferredIp = '';
    const routes = new Map(); // phone -> pc -> phone relay, by sid
    const lastEchoByDevice = new Map(); // rate limit: 1 test per 30s per device
    const seenEchoNonces = new Set(); // single-use nonce replay defense
    const activeEchoes = new Map(); // timeout & cancellation tracking
    const sessions = new Set();
    let screenSess = null; // the one shared screen session; bound to the connection that asked for it
    let screenAsking = false; // a request is waiting for the user's answer
    const watchers = new Set(); // phones that show what plays now (media.watch on)
    let nowSt = null;
    let nowArtId = '';
    let audioSess = null; // the one running sound session, bound to the connection that started it
    let nowRunning = false; // the now playing source is started only while somebody watches
    // what this pc announces: the baseline plus what is really available now
    const caps = () => {
        const c = [...PC_CAPS];
        if (opts.media && st.mediaControl)
            c.push('media');
        if (opts.nowPlaying && st.mediaControl)
            c.push('nowplaying');
        if (opts.audio && st.audioOut)
            c.push('audio');
        if (opts.screen)
            c.push('screen');
        return c;
    };
    // ---- what plays now: the source runs only while a phone watches ----
    const artId = (np) => (np?.art ? (0, node_crypto_1.createHash)('sha1').update(np.art).digest('hex').slice(0, 12) : '');
    const nowMsg = () => ({
        t: 'media.now',
        title: nowSt?.title ?? '', artist: nowSt?.artist ?? '', album: nowSt?.album ?? '', status: nowSt?.status ?? 'stopped', art: nowArtId,
    });
    const sendArt = (ws) => {
        if (nowSt?.art && nowArtId)
            send(ws, { t: 'media.art', id: nowArtId, mime: 'image/jpeg', data: nowSt.art.toString('base64') });
    };
    function onNow(np) {
        // a cover that is too big is not sent: the phone shows its fallback. the picture is sent once per change, the text on every change
        if (np?.art && np.art.length > ART_MAX)
            np = { ...np, art: null };
        const prevId = nowArtId;
        nowSt = np;
        nowArtId = artId(np);
        for (const w of watchers) {
            send(w.ws, nowMsg());
            if (nowArtId && nowArtId !== prevId)
                sendArt(w.ws);
        }
    }
    function stopWatching(s) {
        if (s)
            watchers.delete(s);
        else
            watchers.clear();
        if (watchers.size === 0 && nowRunning) {
            nowRunning = false;
            try {
                opts.nowPlaying?.stop();
            }
            catch { }
            nowSt = null;
            nowArtId = '';
        }
    }
    // ---- the sound of this pc to a phone ----
    function endAudio(reason, tellPhone) {
        const cur = audioSess;
        if (!cur)
            return;
        audioSess = null;
        try {
            opts.audio?.stop();
        }
        catch { }
        if (tellPhone)
            send(cur.s.ws, { t: 'audio.stop', sid: cur.sid, reason });
        notify();
    }
    function sendAudio(pcm) {
        const cur = audioSess;
        if (!cur || cur.s.ws.readyState !== cur.s.ws.OPEN)
            return;
        // the socket is behind: this frame is dropped (the sequence number shows the gap), nothing is queued, so the latency does not grow
        if (cur.s.ws.bufferedAmount > AUDIO_MAX_BUFFERED) {
            cur.dropped++;
            cur.seq = (cur.seq + 1) >>> 0;
            return;
        }
        const head = Buffer.alloc(40);
        head.write(cur.sid, 0, 36, 'ascii');
        head.writeUInt32BE(cur.seq, 36);
        cur.seq = (cur.seq + 1) >>> 0;
        cur.s.ws.send(Buffer.concat([head, pcm]), { binary: true });
    }
    // ends the screen session: the window is closed and, when asked, the phone is told. safe to call twice
    function endScreen(reason, tellPhone, closeWindow = true) {
        const cur = screenSess;
        if (!cur)
            return;
        screenSess = null;
        if (tellPhone)
            send(cur.s.ws, { t: 'screen.stop', sid: cur.sid, reason });
        if (closeWindow) {
            try {
                opts.screen?.close();
            }
            catch { }
        }
        notify();
    }
    const compatOf = (s) => s.proto === undefined ? 'unknown' : s.proto < exports.MIN_MOBILE_PROTOCOL ? 'update-mobile' : s.proto > exports.PROTOCOL ? 'update-pc' : 'ok';
    // a phone below the minimum protocol gets nothing and may send nothing. with a features list the phone must list the feature;
    // without one (older app) the basic features are assumed, as they were before versions existed
    const usable = (s) => compatOf(s) !== 'update-mobile';
    const canDo = (s, feature) => usable(s) && (s.caps === undefined || s.caps.includes(feature));
    // media and screen are newer features: the phone must have announced them, an older app that announced nothing never gets them
    const announced = (s, feature) => usable(s) && !!s.caps?.includes(feature);
    const transfers = [];
    const outgoing = new Map();
    const outFiles = new Map();
    const notify = (force = true) => {
        const n = Date.now();
        if (!force && n - lastNotify < 200)
            return;
        lastNotify = n;
        opts.onChange?.();
    };
    const send = (ws, m) => { if (ws.readyState === ws.OPEN)
        ws.send(JSON.stringify(m)); };
    const broadcast = (m, feature) => { for (const s of sessions)
        if (s.trusted && (!feature || canDo(s, feature)))
            send(s.ws, m); };
    const addTransfer = (t) => {
        transfers.unshift(t);
        if (transfers.length > 20)
            transfers.length = 20;
        return t;
    };
    const hostIp = () => (preferredIp && lanIps().includes(preferredIp) ? preferredIp : lanIps()[0] ?? '');
    function newGuest() {
        guestToken = (0, node_crypto_1.randomBytes)(9).toString('hex');
        guestExpires = Date.now() + 5 * 60_000;
        notify();
    }
    const guestTimer = setInterval(() => { if (Date.now() > guestExpires)
        newGuest(); }, 15_000);
    function sendPeers() {
        const trusted = [...sessions].filter(x => x.trusted && x.id);
        for (const s of trusted) {
            send(s.ws, { t: 'peers', list: trusted.filter(o => o !== s).map(o => ({ id: o.id, name: o.name })) });
        }
    }
    function newCode() {
        code = String((0, node_crypto_1.randomInt)(100000, 1000000));
        fails = 0;
        notify();
    }
    function sendText(text) {
        const sid = (0, node_crypto_1.randomUUID)();
        const kind = /^https?:\/\//.test(text) ? 'link' : 'text';
        outgoing.set(sid, { kind, text });
        for (const s of sessions) {
            if (s.trusted && !canDo(s, 'text'))
                opts.log(`${s.name}: requires a mobile update, text not sent`);
        }
        broadcast({ t: 'share.request', sid, kind, name: text.slice(0, 40), size: text.length }, 'text');
    }
    function sendFile(path) {
        let size = 0;
        try {
            const s = (0, node_fs_1.statSync)(path);
            if (!s.isFile())
                return opts.log('not a file');
            size = s.size;
        }
        catch {
            return opts.log(`file not found: ${path}`);
        }
        const trusted = [...sessions].filter(x => x.trusted);
        if (!trusted.length)
            return opts.log('no trusted device connected');
        for (const s of trusted)
            if (!canDo(s, 'files'))
                opts.log(`${s.name}: requires a mobile update, file not sent`);
        const targets = trusted.filter(x => canDo(x, 'files'));
        if (!targets.length)
            return;
        const name = (0, node_path_1.basename)(path);
        for (const s of targets) {
            const sid = (0, node_crypto_1.randomUUID)();
            const tr = addTransfer({ sid, name, size, bytes: 0, outgoing: true, status: 'waiting', device: s.name ?? '?' });
            outFiles.set(sid, { path, name, size, tr, sess: s });
            send(s.ws, { t: 'share.request', sid, kind: 'file', name, size, mime: MIME[(0, node_path_1.extname)(name).toLowerCase()] ?? 'application/octet-stream' });
        }
        notify();
    }
    async function pump(s, sid, f) {
        const hash = (0, node_crypto_1.createHash)('sha256');
        const sidb = Buffer.from(sid, 'ascii');
        let n = 0;
        f.tr.status = 'active';
        notify();
        try {
            const rs = (0, node_fs_1.createReadStream)(f.path, { highWaterMark: CHUNK });
            for await (const chunk of rs) {
                hash.update(chunk);
                while (s.ws.bufferedAmount > 4_000_000)
                    await sleep(15);
                if (s.ws.readyState !== s.ws.OPEN)
                    throw new Error('closed');
                s.ws.send(Buffer.concat([sidb, chunk]), { binary: true });
                n += chunk.length;
                f.tr.bytes = n;
                notify(false);
            }
            send(s.ws, { t: 'share.done', sid, sha256: hash.digest('hex') });
        }
        catch {
            f.tr.status = 'failed';
        }
        notify();
    }
    function abortFile(s, sid, f, tell) {
        s.files.delete(sid);
        f.stream.destroy();
        try {
            (0, node_fs_1.unlinkSync)(f.path);
        }
        catch { }
        f.tr.status = 'failed';
        if (tell)
            send(s.ws, { t: 'share.ok', sid, ok: false });
        notify();
    }
    function onBinary(s, raw) {
        const b = Buffer.isBuffer(raw) ? raw : Array.isArray(raw) ? Buffer.concat(raw) : Buffer.from(raw);
        if (b.length <= 36)
            return;
        const sid = b.subarray(0, 36).toString('ascii');
        if (screenSess && sid === screenSess.sid) {
            // a screen frame: only from the connection that owns the session, a JPEG within the size limit, at a sane rate. anything else is dropped
            if (s !== screenSess.s)
                return;
            const data = b.subarray(36);
            if (data.length > SCREEN_MAX_FRAME || data[0] !== 0xff || data[1] !== 0xd8 || data[2] !== 0xff)
                return;
            const now = Date.now();
            if (now - screenSess.winStart >= 1000) {
                screenSess.winStart = now;
                screenSess.winFrames = 0;
            }
            if (++screenSess.winFrames > SCREEN_MAX_FPS_IN)
                return;
            try {
                opts.screen?.frame(Buffer.from(data));
            }
            catch { }
            return;
        }
        const rt = routes.get(sid);
        if (rt) {
            if (s === rt.a && rt.b.ws.readyState === rt.b.ws.OPEN) {
                rt.b.ws.send(b, { binary: true });
                if (rt.b.ws.bufferedAmount > 4_000_000) {
                    s.ws.pause();
                    const iv = setInterval(() => {
                        if (rt.b.ws.bufferedAmount < 1_000_000 || rt.b.ws.readyState !== rt.b.ws.OPEN) {
                            clearInterval(iv);
                            s.ws.resume();
                        }
                    }, 20);
                }
            }
            return;
        }
        const f = s.files.get(sid);
        if (!f)
            return;
        const data = b.subarray(36);
        if (f.bytes + data.length > f.size)
            return abortFile(s, sid, f, true);
        f.hash.update(data);
        f.bytes += data.length;
        f.stream.write(data);
        f.tr.bytes = f.bytes;
        notify(false);
    }
    async function handle(s, m) {
        const rsid = typeof m.sid === 'string' ? m.sid : '';
        const route = rsid ? routes.get(rsid) : undefined;
        if (route && ['share.accept', 'share.deny', 'share.text', 'share.done', 'share.ok'].includes(m.t)) {
            const fromReceiver = ['share.accept', 'share.deny', 'share.ok'].includes(m.t);
            const ok = fromReceiver ? s === route.b : s === route.a;
            if (ok) {
                send(fromReceiver ? route.a.ws : route.b.ws, m);
                if (m.t === 'share.deny' || m.t === 'share.ok')
                    routes.delete(rsid);
            }
            return;
        }
        switch (m.t) {
            case 'hello': {
                const id = String(m.id ?? '').slice(0, 64);
                if (!id)
                    return;
                s.id = id;
                s.name = String(m.name ?? 'device').slice(0, 40);
                // version, app version and features of the phone, validated; anything unexpected counts as not announced
                s.proto = Number.isInteger(m.v) && m.v >= 0 && m.v <= 1000 ? m.v : undefined;
                s.app = typeof m.app === 'string' && m.app ? m.app.slice(0, 32) : undefined;
                s.caps = Array.isArray(m.caps) ? m.caps.filter((x) => typeof x === 'string').slice(0, 32).map((x) => x.slice(0, 32)) : undefined;
                const p = st.paired[id];
                s.trusted = !!(p && typeof m.mac === 'string' && eq(m.mac, mac(p.secret, s.nonce)));
                send(s.ws, { t: 'ready', trusted: s.trusted });
                notify();
                if (s.trusted)
                    sendPeers();
                break;
            }
            case 'guest.req': {
                if (!s.id || s.trusted)
                    return;
                if (String(m.token) !== guestToken || Date.now() > guestExpires) {
                    send(s.ws, { t: 'guest.fail' });
                    return;
                }
                s.guest = true;
                send(s.ws, { t: 'guest.ok' });
                opts.log(`guest connected: ${s.name}`);
                newGuest();
                break;
            }
            case 'pair.req': {
                if (!s.id)
                    return;
                if (String(m.code) !== code) {
                    send(s.ws, { t: 'pair.fail' });
                    if (++fails >= 5)
                        newCode();
                    return;
                }
                const secret = (0, node_crypto_1.randomBytes)(32).toString('hex');
                st.paired[s.id] = { name: s.name ?? 'device', secret };
                save();
                s.trusted = true;
                send(s.ws, { t: 'pair.ok', secret });
                sendPeers();
                opts.log(`paired: ${s.name}`);
                newCode();
                break;
            }
            case 'share.request': {
                const sid = String(m.sid);
                const kind = String(m.kind);
                const size = Number(m.size);
                const deny = () => send(s.ws, { t: 'share.deny', sid });
                if (!SID.test(sid) || !['text', 'link', 'file'].includes(kind))
                    return deny();
                if (!usable(s))
                    return deny();
                if (!Number.isFinite(size) || size < 0)
                    return deny();
                if (kind === 'file' ? size > MAX_FILE : size > MAX_TEXT)
                    return deny();
                if (m.to !== undefined) {
                    // relay to another trusted device (phone -> pc -> phone)
                    if (!s.trusted)
                        return deny();
                    const t = [...sessions].find(x => x.trusted && x.id === String(m.to) && x !== s);
                    if (!t || !canDo(t, kind === 'file' ? 'files' : 'text'))
                        return deny();
                    routes.set(sid, { a: s, b: t });
                    send(t.ws, { t: 'share.request', sid, kind, name: m.name, size, mime: m.mime, from: s.name });
                    return;
                }
                if (!s.trusted && !s.guest && !st.acceptStrangers)
                    return deny();
                if (s.guest && kind === 'file' && size > 500_000_000)
                    return deny();
                const label = kind === 'file' ? `${safeName(m.name)} (${fmt(size)})` : `"${String(m.name ?? '').slice(0, 40)}"`;
                const ok = s.trusted || !!s.guest || await opts.ask(`${s.name} wants to send ${kind} ${label}`);
                if (!ok)
                    return deny();
                if (kind === 'file') {
                    const path = uniquePath(opts.downloadDir, safeName(m.name));
                    const tr = addTransfer({ sid, name: (0, node_path_1.basename)(path), size, bytes: 0, outgoing: false, status: 'active', device: s.name ?? '?' });
                    const stream = (0, node_fs_1.createWriteStream)(path);
                    const f = { stream, hash: (0, node_crypto_1.createHash)('sha256'), bytes: 0, size, path, tr };
                    stream.on('error', () => abortFile(s, sid, f, true));
                    s.files.set(sid, f);
                    notify();
                }
                else {
                    s.allowed.add(sid);
                }
                send(s.ws, { t: 'share.accept', sid });
                break;
            }
            case 'share.text': {
                const sid = String(m.sid);
                if (!s.allowed.delete(sid) || typeof m.text !== 'string')
                    return;
                opts.log(`[${s.name}] ${m.kind}: ${m.text}`);
                lastHash = sha(m.text);
                await opts.clip.write(m.text);
                break;
            }
            case 'share.done': {
                const sid = String(m.sid);
                const f = s.files.get(sid);
                if (!f)
                    return;
                s.files.delete(sid);
                f.stream.end(() => {
                    const ok = f.bytes === f.size && f.hash.digest('hex') === m.sha256;
                    if (!ok) {
                        try {
                            (0, node_fs_1.unlinkSync)(f.path);
                        }
                        catch { }
                    }
                    f.tr.status = ok ? 'done' : 'failed';
                    if (ok)
                        f.tr.bytes = f.size;
                    send(s.ws, { t: 'share.ok', sid, ok });
                    opts.log(ok ? `received file: ${f.path}` : `file failed: ${f.tr.name}`);
                    notify();
                });
                break;
            }
            case 'share.accept': {
                const sid = String(m.sid);
                if (!s.trusted)
                    return;
                const o = outgoing.get(sid);
                if (o) {
                    outgoing.delete(sid);
                    send(s.ws, { t: 'share.text', sid, ...o });
                }
                const f = outFiles.get(sid);
                if (f && f.sess === s) {
                    outFiles.delete(sid);
                    void pump(s, sid, f);
                }
                break;
            }
            case 'share.deny': {
                const sid = String(m.sid);
                outgoing.delete(sid);
                const f = outFiles.get(sid);
                if (f && f.sess === s) {
                    outFiles.delete(sid);
                    f.tr.status = 'denied';
                    notify();
                }
                break;
            }
            case 'share.ok': {
                const tr = transfers.find(t => t.sid === String(m.sid));
                if (tr && tr.outgoing) {
                    tr.status = m.ok ? 'done' : 'failed';
                    if (m.ok)
                        tr.bytes = tr.size;
                    notify();
                }
                break;
            }
            case 'clip.update': {
                if (!s.trusted || !usable(s) || typeof m.text !== 'string' || m.text.length > MAX_TEXT)
                    return;
                const h = sha(m.text);
                if (h === lastHash)
                    return;
                lastHash = h;
                await opts.clip.write(m.text);
                break;
            }
            case 'media.cmd': {
                const id = typeof m.id === 'string' ? m.id.slice(0, 32) : '';
                const reply = (ok, reason) => send(s.ws, { t: 'media.result', id, ok, ...(reason ? { reason } : {}) });
                // the rate limit is enforced on the connection and counts every message, so unknown commands cannot flood either
                const now = Date.now();
                s.mediaTimes = s.mediaTimes.filter(x => now - x < 1000);
                if (s.mediaTimes.length >= MEDIA_RATE)
                    return reply(false, 'rate');
                s.mediaTimes.push(now);
                if (!s.trusted || s.guest || !announced(s, 'media'))
                    return reply(false, 'unauthorized');
                if (!opts.media || !st.mediaControl)
                    return reply(false, 'disabled');
                const cmd = exports.MEDIA_CMDS.includes(m.cmd) ? m.cmd : null;
                if (!cmd)
                    return reply(false, 'unknown_command');
                let ok = false;
                try {
                    ok = (await opts.media.press(cmd)) === true;
                }
                catch {
                    ok = false;
                }
                return ok ? reply(true) : reply(false, process.platform === 'win32' ? 'failed' : 'unsupported');
            }
            case 'media.watch': {
                // what plays now is shown only to a paired phone that announced it, while the user allowed media control on this pc
                if (!s.trusted || s.guest || !announced(s, 'nowplaying') || !opts.nowPlaying || !st.mediaControl) {
                    watchers.delete(s);
                    return;
                }
                if (m.on === true) {
                    const first = watchers.size === 0;
                    watchers.add(s);
                    if (first && !nowRunning) {
                        nowRunning = true;
                        try {
                            opts.nowPlaying.start(onNow);
                        }
                        catch {
                            nowRunning = false;
                            watchers.delete(s);
                            send(s.ws, { t: 'media.now', title: '', artist: '', album: '', status: 'stopped', art: '' });
                            return;
                        }
                    }
                    send(s.ws, nowMsg());
                    sendArt(s.ws);
                }
                else
                    stopWatching(s);
                break;
            }
            case 'audio.start': {
                const sid = typeof m.sid === 'string' ? m.sid : '';
                const deny = (reason) => send(s.ws, { t: 'audio.deny', sid: sid.slice(0, 64), reason });
                if (!SID.test(sid))
                    return deny('bad_request');
                if (!s.trusted || s.guest || !announced(s, 'audio') || !opts.audio)
                    return deny('unauthorized');
                if (!st.audioOut)
                    return deny('disabled');
                if (audioSess)
                    return deny('busy');
                if (m.rate !== AUDIO_RATE || m.ch !== AUDIO_CH || m.fmt !== 's16le')
                    return deny('bad_request');
                if (routes.has(sid) || s.files.has(sid) || s.allowed.has(sid) || screenSess?.sid === sid)
                    return deny('bad_request');
                audioSess = { s, sid, seq: 0, dropped: 0 };
                let ok = false;
                try {
                    ok = (await opts.audio.start(sendAudio)) === true;
                }
                catch {
                    ok = false;
                }
                // the phone may have gone, or the user turned the setting off, while the capture started
                if (!ok || audioSess?.sid !== sid || s.ws.readyState !== s.ws.OPEN || !st.audioOut) {
                    if (audioSess?.sid === sid) {
                        audioSess = null;
                        try {
                            opts.audio.stop();
                        }
                        catch { }
                    }
                    return deny(ok ? 'disabled' : 'failed');
                }
                opts.log(`audio to phone: ${s.name}`);
                send(s.ws, { t: 'audio.accept', sid, rate: AUDIO_RATE, ch: AUDIO_CH, fmt: 's16le' });
                notify();
                break;
            }
            case 'audio.stop': {
                if (audioSess && s === audioSess.s && m.sid === audioSess.sid)
                    endAudio('phone', false);
                break;
            }
            case 'screen.request': {
                const sid = typeof m.sid === 'string' ? m.sid : '';
                const deny = (reason) => send(s.ws, { t: 'screen.deny', sid: sid.slice(0, 64), reason });
                if (!SID.test(sid))
                    return deny('bad_request');
                // only a paired phone, with the feature announced, and only when this pc has the window
                if (!s.trusted || s.guest || !announced(s, 'screen') || !opts.screen)
                    return deny('unauthorized');
                if (screenSess || screenAsking)
                    return deny('busy');
                // the sid must be new: it may not be one that a transfer or a relay already uses
                if (routes.has(sid) || s.files.has(sid) || s.allowed.has(sid))
                    return deny('bad_request');
                const w = Number(m.w), h = Number(m.h), fps = Number(m.fps);
                if (!Number.isInteger(w) || !Number.isInteger(h) || w < 16 || h < 16 || w > SCREEN_MAX_EDGE || h > SCREEN_MAX_EDGE)
                    return deny('bad_request');
                if (fps !== 15 && fps !== 30)
                    return deny('bad_request');
                screenAsking = true;
                let ok = false;
                try {
                    ok = await opts.ask(`${s.name ?? 'device'} wants to show its screen on this pc`);
                }
                catch {
                    ok = false;
                }
                screenAsking = false;
                // the user may have taken a while: the phone may be gone meanwhile
                if (!ok)
                    return deny('declined');
                if (s.ws.readyState !== s.ws.OPEN || !sessions.has(s) || !s.trusted)
                    return;
                screenSess = { s, sid, w, h, fps, winStart: Date.now(), winFrames: 0 };
                try {
                    opts.screen.open({ device: s.name ?? 'device', w, h });
                }
                catch {
                    screenSess = null;
                    return deny('failed');
                }
                opts.log(`screen shared: ${s.name}`);
                send(s.ws, { t: 'screen.accept', sid });
                notify();
                break;
            }
            case 'screen.stop': {
                // only the connection that owns the session may end it, with its own sid
                if (screenSess && s === screenSess.s && m.sid === screenSess.sid)
                    endScreen('phone', false);
                break;
            }
            case 'echo.request': {
                const sid = typeof m.sid === 'string' ? m.sid : '';
                const nonce = typeof m.nonce === 'string' ? m.nonce : '';
                if (!sid || sid.length > 64)
                    return;
                const cancel = (reason) => send(s.ws, { t: 'echo.cancel', sid, reason });
                if (!s.trusted || !usable(s))
                    return cancel('unauthorized');
                if (!nonce || nonce.length > 128)
                    return cancel('invalid_nonce');
                // Anti-replay check on nonce
                if (seenEchoNonces.has(nonce)) {
                    opts.log(`${s.name}: echo replay detected for nonce`);
                    return cancel('replay_detected');
                }
                seenEchoNonces.add(nonce);
                if (seenEchoNonces.size > 2000) {
                    const first = seenEchoNonces.values().next().value;
                    if (first)
                        seenEchoNonces.delete(first);
                }
                // Rate limit: max 1 per 30s per device
                const devKey = s.id ?? s.name ?? 'unknown';
                const now = Date.now();
                const last = lastEchoByDevice.get(devKey) ?? 0;
                if (now - last < ECHO_RATE_LIMIT_MS) {
                    const waitSec = Math.ceil((ECHO_RATE_LIMIT_MS - (now - last)) / 1000);
                    opts.log(`${s.name}: echo rate limit exceeded (wait ${waitSec}s)`);
                    return cancel('rate_limited');
                }
                lastEchoByDevice.set(devKey, now);
                // Validate data format and size: max 1 KB
                if (typeof m.data !== 'string')
                    return cancel('invalid_data');
                const utf8Bytes = Buffer.byteLength(m.data, 'utf8');
                let sizeOk = utf8Bytes <= MAX_ECHO_FILE;
                if (!sizeOk && m.data.length <= 1400 && /^[A-Za-z0-9+/=]+$/.test(m.data)) {
                    const b64Bytes = Buffer.from(m.data, 'base64').length;
                    if (b64Bytes <= MAX_ECHO_FILE)
                        sizeOk = true;
                }
                if (!sizeOk) {
                    opts.log(`${s.name}: echo size limit exceeded (${utf8Bytes} B > 1 KB)`);
                    return cancel('size_limit');
                }
                // Verify hash if provided
                const hashStr = sha(m.data);
                const clientHash = typeof m.hash === 'string' ? m.hash.trim().toLowerCase()
                    : typeof m.sha256 === 'string' ? m.sha256.trim().toLowerCase() : '';
                if (clientHash) {
                    const hashB64 = /^[A-Za-z0-9+/=]+$/.test(m.data) ? (0, node_crypto_1.createHash)('sha256').update(Buffer.from(m.data, 'base64')).digest('hex') : '';
                    const match = eq(hashStr, clientHash) || (hashB64 && eq(hashB64, clientHash));
                    if (!match) {
                        opts.log(`${s.name}: echo hash mismatch`);
                        return cancel('hash_mismatch');
                    }
                }
                // Track active echo with 10s timeout
                const timer = setTimeout(() => {
                    if (activeEchoes.delete(sid)) {
                        cancel('timeout');
                        opts.log(`${s.name}: echo timed out after 10s (${sid})`);
                    }
                }, ECHO_TIMEOUT_MS);
                activeEchoes.set(sid, { sess: s, timer });
                // Return echo.response with data unchanged
                activeEchoes.delete(sid);
                clearTimeout(timer);
                send(s.ws, { t: 'echo.response', sid, nonce, data: m.data, hash: hashStr });
                opts.log(`${s.name}: echo ok (${utf8Bytes} B)`);
                break;
            }
            case 'echo.cancel': {
                const sid = typeof m.sid === 'string' ? m.sid : '';
                const active = activeEchoes.get(sid);
                if (active && active.sess === s) {
                    clearTimeout(active.timer);
                    activeEchoes.delete(sid);
                    opts.log(`${s.name}: echo cancelled: ${sid}`);
                    send(s.ws, { t: 'echo.cancel', sid, reason: 'cancelled' });
                }
                break;
            }
            case 'ping':
                send(s.ws, { t: 'pong' });
                break;
        }
    }
    const https = (0, node_https_1.createServer)({ cert: tls.cert, key: tls.key, minVersion: 'TLSv1.2' });
    https.on('error', e => opts.log(`server error: ${e.message}`));
    https.listen(port);
    const wss = new ws_1.WebSocketServer({ server: https, maxPayload: 1 << 20 });
    wss.on('error', e => opts.log(`server error: ${e.message}`));
    wss.on('connection', ws => {
        const s = { ws, nonce: (0, node_crypto_1.randomBytes)(16).toString('hex'), trusted: false, allowed: new Set(), files: new Map(), mediaTimes: [] };
        sessions.add(s);
        send(ws, { t: 'hello', id: st.id, name: opts.name, v: exports.PROTOCOL, app: opts.version, caps: caps(), min: exports.MIN_MOBILE_PROTOCOL, nonce: s.nonce });
        ws.on('close', () => {
            // the owner of the shared screen is gone: the session and the window end with the connection (the phone cannot be told any more)
            if (screenSess && screenSess.s === s)
                endScreen('disconnected', false);
            if (audioSess && audioSess.s === s)
                endAudio('disconnected', false);
            stopWatching(s);
            for (const [sid, f] of [...s.files])
                abortFile(s, sid, f, false);
            for (const [sid, f] of [...outFiles])
                if (f.sess === s) {
                    outFiles.delete(sid);
                    f.tr.status = 'failed';
                }
            for (const [sid, r] of [...routes])
                if (r.a === s || r.b === s)
                    routes.delete(sid);
            for (const [sid, ae] of [...activeEchoes]) {
                if (ae.sess === s) {
                    clearTimeout(ae.timer);
                    activeEchoes.delete(sid);
                }
            }
            sessions.delete(s);
            sendPeers();
            notify();
        });
        ws.on('error', () => ws.close());
        ws.on('message', (raw, bin) => {
            if (bin)
                return onBinary(s, raw);
            let m;
            try {
                m = JSON.parse(raw.toString());
            }
            catch {
                return;
            }
            handle(s, m).catch(() => { });
        });
    });
    // clipboard poll -> trusted devices (hash dedupe prevents echo loops)
    const poll = setInterval(async () => {
        try {
            const t = await opts.clip.read();
            const h = sha(t);
            if (t && h !== lastHash) {
                lastHash = h;
                broadcast({ t: 'clip.update', ts: Date.now(), hash: h, text: t.slice(0, MAX_TEXT) }, 'clipboard');
            }
        }
        catch { }
    }, 800);
    let bonjour = null;
    if (opts.mdns !== false) {
        try {
            bonjour = new bonjour_service_1.Bonjour();
            bonjour.publish({
                name: `proxylink-${opts.name}`,
                type: 'proxylink',
                protocol: 'tcp',
                port,
                txt: { id: st.id, v: '2', name: opts.name, fp: tls.fingerprint },
            });
        }
        catch (e) {
            opts.log(`mdns unavailable: ${e.message}`);
        }
    }
    return {
        state: () => ({
            id: st.id,
            name: opts.name,
            code,
            acceptStrangers: st.acceptStrangers,
            mediaControl: !!st.mediaControl && !!opts.media,
            mediaAvailable: !!opts.media,
            audioOut: !!st.audioOut && !!opts.audio,
            audioAvailable: !!opts.audio,
            audioDevice: audioSess?.s.name ?? null,
            screenDevice: screenSess?.s.name ?? null,
            version: opts.version ?? '',
            protocol: exports.PROTOCOL,
            devices: [...sessions].filter(s => s.id).map(s => ({ id: s.id, name: s.name ?? '?', trusted: s.trusted, guest: !!s.guest, app: s.app, proto: s.proto, compat: compatOf(s) })),
            transfers: transfers.map(t => ({ ...t })),
            downloadDir: opts.downloadDir,
            fingerprint: tls.fingerprint,
            ips: lanIps(),
            ip: hostIp(),
            pairUri: `proxylink://pair?h=${hostIp()}&p=${port}&c=${code}&f=${tls.fingerprint}&i=${st.id}&n=${encodeURIComponent(opts.name)}`,
            guestUri: `proxylink://guest?h=${hostIp()}&p=${port}&t=${guestToken}&f=${tls.fingerprint}&n=${encodeURIComponent(opts.name)}`,
        }),
        newCode,
        sendText,
        sendFile,
        setPreferredIp(ip) { preferredIp = ip; notify(); },
        setAcceptStrangers(v) { st.acceptStrangers = v; save(); notify(); },
        // the switch of the pc app: remote media keys on / off. the phones are told at once, so a switched off pc is never shown as available
        setMediaControl(v) {
            st.mediaControl = v === true;
            if (!st.mediaControl)
                stopWatching();
            save();
            broadcast({ t: 'caps', caps: caps() });
            notify();
        },
        // the switch for sending the sound of this pc to a phone; switching it off ends a running session at once and tells the phone
        setAudioOut(v) {
            st.audioOut = v === true;
            if (!st.audioOut)
                endAudio('disabled', true);
            save();
            broadcast({ t: 'caps', caps: caps() });
            notify();
        },
        // the screen window was closed by the user on this pc: the phone is told and the session is over
        screenWindowClosed() { endScreen('closed', true, false); },
        close() {
            endScreen('closed', true);
            endAudio('closed', true);
            stopWatching();
            clearInterval(poll);
            clearInterval(guestTimer);
            for (const [, ae] of activeEchoes)
                clearTimeout(ae.timer);
            activeEchoes.clear();
            for (const s of sessions)
                s.ws.terminate();
            wss.close();
            https.close();
            try {
                bonjour?.unpublishAll(() => bonjour?.destroy());
            }
            catch { }
        },
    };
}
