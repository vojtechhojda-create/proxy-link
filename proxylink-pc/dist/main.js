"use strict";
var __importDefault = (this && this.__importDefault) || function (mod) {
    return (mod && mod.__esModule) ? mod : { "default": mod };
};
Object.defineProperty(exports, "__esModule", { value: true });
const electron_1 = require("electron");
const node_path_1 = require("node:path");
const node_http_1 = require("node:http");
const node_child_process_1 = require("node:child_process");
const node_fs_1 = require("node:fs");
const node_os_1 = __importDefault(require("node:os"));
const qrcode_1 = __importDefault(require("qrcode"));
const server_1 = require("./server");
const media_1 = require("./media");
const nowplaying_1 = require("./nowplaying");
const audioCapture_1 = require("./audioCapture");
electron_1.app.setAppUserModelId('dev.proxylink.pc');
if (process.defaultApp) {
    if (process.argv.length >= 2)
        electron_1.app.setAsDefaultProtocolClient('proxylink', process.execPath, [(0, node_path_1.resolve)(process.argv[1])]);
}
else {
    electron_1.app.setAsDefaultProtocolClient('proxylink');
}
if (!electron_1.app.requestSingleInstanceLock())
    electron_1.app.quit();
let win = null;
let tray = null;
let quitting = false;
let srv;
let extServer = null;
const asset = (f) => (0, node_path_1.join)(electron_1.app.getAppPath(), 'assets', f);
function notifyWindows(title, body) {
    if (electron_1.Notification.isSupported()) {
        new electron_1.Notification({ title, body, icon: asset('icon.png') }).show();
    }
}
function registerWindowsContextMenu() {
    if (process.platform !== 'win32')
        return;
    try {
        const exe = process.execPath;
        const isElectron = (0, node_path_1.basename)(exe).toLowerCase().includes('electron');
        const cmd = isElectron
            ? `\\"${exe}\\" \\"${electron_1.app.getAppPath()}\\" \\"%1\\"`
            : `\\"${exe}\\" \\"%1\\"`;
        const icon = isElectron ? asset('icon.png') : exe;
        (0, node_child_process_1.execSync)(`reg add "HKCU\\Software\\Classes\\*\\shell\\ProxyLink" /ve /t REG_SZ /d "Odeslat přes ProxyLink" /f`, { windowsHide: true });
        (0, node_child_process_1.execSync)(`reg add "HKCU\\Software\\Classes\\*\\shell\\ProxyLink" /v "Icon" /t REG_SZ /d "${icon}" /f`, { windowsHide: true });
        (0, node_child_process_1.execSync)(`reg add "HKCU\\Software\\Classes\\*\\shell\\ProxyLink\\command" /ve /t REG_SZ /d "${cmd}" /f`, { windowsHide: true });
    }
    catch (e) {
        console.log(`Failed to register context menu: ${e.message}`);
    }
}
function unregisterWindowsContextMenu() {
    if (process.platform !== 'win32')
        return;
    try {
        (0, node_child_process_1.execSync)(`reg delete "HKCU\\Software\\Classes\\*\\shell\\ProxyLink" /f`, { windowsHide: true });
    }
    catch { }
}
function isWindowsContextMenuRegistered() {
    if (process.platform !== 'win32')
        return false;
    try {
        (0, node_child_process_1.execSync)(`reg query "HKCU\\Software\\Classes\\*\\shell\\ProxyLink"`, { windowsHide: true, stdio: 'ignore' });
        return true;
    }
    catch {
        return false;
    }
}
function registerSendToShortcut() {
    if (process.platform !== 'win32')
        return;
    try {
        const sendToDir = (0, node_path_1.join)(electron_1.app.getPath('appData'), 'Microsoft', 'Windows', 'SendTo');
        if ((0, node_fs_1.existsSync)(sendToDir)) {
            const target = (0, node_path_1.join)(sendToDir, 'ProxyLink.bat');
            const exe = process.execPath;
            const isElectron = (0, node_path_1.basename)(exe).toLowerCase().includes('electron');
            const cmd = isElectron
                ? `@start "" "${exe}" "${electron_1.app.getAppPath()}" "%~1"\r\n`
                : `@start "" "${exe}" "%~1"\r\n`;
            (0, node_fs_1.writeFileSync)(target, cmd, 'utf8');
        }
    }
    catch { }
}
function handleUrl(u) {
    try {
        if (!u.startsWith('proxylink://'))
            return;
        const parsed = new URL(u);
        if (parsed.hostname === 'send' || parsed.pathname === '//send') {
            const t = parsed.searchParams.get('text') || parsed.searchParams.get('url') || parsed.searchParams.get('link');
            if (t && srv) {
                srv.sendText(t.trim());
                notifyWindows('ProxyLink', `Odesláno do telefonu: ${t.slice(0, 50)}`);
            }
        }
    }
    catch { }
}
function handleArgv(argv) {
    const uri = argv.find(a => a.startsWith('proxylink://'));
    if (uri) {
        handleUrl(uri);
        return;
    }
    for (const arg of argv.slice(1)) {
        if (arg.startsWith('--') || arg.startsWith('-'))
            continue;
        const cleanPath = arg.replace(/^"|"$/g, '');
        try {
            if ((0, node_fs_1.existsSync)(cleanPath)) {
                const stat = (0, node_fs_1.statSync)(cleanPath);
                if (stat.isFile() && srv) {
                    srv.sendFile(cleanPath);
                    notifyWindows('ProxyLink', `Odesílám soubor do telefonu: ${(0, node_path_1.basename)(cleanPath)}`);
                    break;
                }
            }
        }
        catch { }
    }
}
function show() {
    if (!win)
        return;
    win.show();
    win.focus();
}
let qrFor = '';
let qrUrl = '';
let gFor = '';
let gUrl = '';
async function full() {
    const s = srv.state();
    if (s.pairUri !== qrFor) {
        qrFor = s.pairUri;
        qrUrl = await qrcode_1.default.toDataURL(s.pairUri, { margin: 1, width: 220, color: { dark: '#040C24', light: '#FFFFFF' } });
    }
    if (s.guestUri !== gFor) {
        gFor = s.guestUri;
        gUrl = await qrcode_1.default.toDataURL(s.guestUri, { margin: 1, width: 220, color: { dark: '#040C24', light: '#FFFFFF' } });
    }
    return { ...s, qr: qrUrl, guestQr: gUrl, autoStart: electron_1.app.getLoginItemSettings().openAtLogin, contextMenu: isWindowsContextMenuRegistered() };
}
async function push() {
    if (win && !win.isDestroyed() && srv) {
        const state = await full();
        win.webContents.send('state', state);
        const active = state.transfers.find(t => t.status === 'active');
        if (active && active.size > 0) {
            win.setProgressBar(Math.min(1, Math.max(0, active.bytes / active.size)));
        }
        else {
            win.setProgressBar(-1);
        }
    }
}
function createWindow() {
    win = new electron_1.BrowserWindow({
        width: 860,
        height: 590,
        minWidth: 760,
        minHeight: 500,
        show: false,
        backgroundColor: '#080C18',
        title: 'ProxyLink',
        autoHideMenuBar: true,
        // a normal window: the system frame with minimize, maximize and close
        minimizable: true, maximizable: true, closable: true, resizable: true,
        icon: asset('icon.png'),
        webPreferences: { preload: (0, node_path_1.join)(__dirname, 'preload.js'), contextIsolation: true, sandbox: true },
    });
    win.removeMenu();
    win.loadFile(asset('index.html'));
    win.webContents.setWindowOpenHandler(() => ({ action: 'deny' }));
    win.webContents.on('will-navigate', e => e.preventDefault());
    win.once('ready-to-show', show);
    win.on('close', e => {
        if (!quitting) {
            e.preventDefault();
            win?.hide();
        }
    });
}
async function pickFile() {
    const r = await electron_1.dialog.showOpenDialog({ properties: ['openFile', 'multiSelections'] });
    if (!r.canceled)
        r.filePaths.forEach(p => srv.sendFile(p));
}
function menu() {
    return electron_1.Menu.buildFromTemplate([
        { label: 'open proxylink', click: show },
        {
            label: 'allow sending pc sound to phones',
            type: 'checkbox',
            checked: srv.state().audioOut,
            click: i => { srv.setAudioOut(i.checked); tray?.setContextMenu(menu()); },
        },
        {
            label: 'allow media control from phones',
            type: 'checkbox',
            checked: srv.state().mediaControl,
            click: i => { srv.setMediaControl(i.checked); tray?.setContextMenu(menu()); },
        },
        { label: 'send file...', click: () => { void pickFile(); } },
        { label: 'new pairing code', click: () => srv.newCode() },
        {
            label: 'allow unpaired devices',
            type: 'checkbox',
            checked: srv.state().acceptStrangers,
            click: i => srv.setAcceptStrangers(i.checked),
        },
        {
            label: 'start with system',
            type: 'checkbox',
            checked: electron_1.app.getLoginItemSettings().openAtLogin,
            click: i => electron_1.app.setLoginItemSettings({ openAtLogin: i.checked }),
        },
        { label: 'open downloads folder', click: () => { void electron_1.shell.openPath(srv.state().downloadDir); } },
        { type: 'separator' },
        { label: 'quit', click: () => { quitting = true; electron_1.app.quit(); } },
    ]);
}
electron_1.app.on('second-instance', (_e, argv) => {
    show();
    handleArgv(argv);
});
electron_1.app.on('activate', show);
electron_1.app.on('window-all-closed', () => { });
electron_1.app.on('before-quit', () => {
    quitting = true;
    extServer?.close();
    srv?.close();
    media.close();
    nowPlaying.stop();
    audio.close();
});
// the media keys helper and the window of a shared phone screen (a screen is shown in memory only, nothing is saved)
const media = (0, media_1.createMediaKeys)();
const nowPlaying = (0, nowplaying_1.createNowPlaying)();
const audio = (0, audioCapture_1.createAudioCapture)((0, node_path_1.join)(electron_1.app.getAppPath(), 'assets'), __dirname);
let screenWin = null;
electron_1.app.whenReady().then(() => {
    electron_1.nativeTheme.themeSource = 'system'; // light or dark as Windows says
    srv = (0, server_1.createServer)({
        name: node_os_1.default.hostname(),
        version: electron_1.app.getVersion(),
        dataDir: electron_1.app.getPath('userData'),
        downloadDir: (0, node_path_1.join)(electron_1.app.getPath('downloads'), 'proxylink'),
        clip: { read: async () => electron_1.clipboard.readText(), write: async (t) => electron_1.clipboard.writeText(t) },
        media,
        nowPlaying,
        audio,
        screen: {
            open: ({ device, w, h }) => {
                screenWin?.destroy();
                const sw = new electron_1.BrowserWindow({
                    width: Math.min(Math.max(Math.round(w / 2), 360), 1000), height: Math.min(Math.max(Math.round(h / 2), 360), 800),
                    backgroundColor: '#000000', title: `ProxyLink - ${device}`, autoHideMenuBar: true, icon: asset('icon.png'), show: false,
                    webPreferences: { preload: (0, node_path_1.join)(__dirname, 'screenPreload.js'), contextIsolation: true, sandbox: true },
                });
                screenWin = sw;
                sw.removeMenu();
                sw.loadFile(asset('screen.html'));
                // the shared screen is the main picture: the window opens maximized (a phone in landscape fills it, a portrait one is centered), no other elements
                sw.once('ready-to-show', () => { sw.maximize(); sw.show(); });
                sw.webContents.setWindowOpenHandler(() => ({ action: 'deny' }));
                sw.webContents.on('will-navigate', e => e.preventDefault());
                sw.webContents.once('did-finish-load', () => sw.webContents.send('screen:info', { device, w, h }));
                // the user closed the window: the phone is told. closing it from the server (screenWin is already reset) does not come back here
                sw.on('closed', () => { if (screenWin === sw) {
                    screenWin = null;
                    srv.screenWindowClosed();
                } });
            },
            frame: jpeg => { screenWin?.webContents.send('screen:frame', jpeg); },
            close: () => { const w = screenWin; screenWin = null; w?.destroy(); },
        },
        ask: async (q) => {
            notifyWindows('ProxyLink', q);
            const r = await electron_1.dialog.showMessageBox({
                type: 'question', buttons: ['accept', 'deny'], defaultId: 1, cancelId: 1, title: 'proxylink', message: q,
            });
            return r.response === 0;
        },
        log: m => {
            console.log(m);
            if (m.startsWith('received file:')) {
                notifyWindows('ProxyLink', `Přijat soubor: ${m.replace('received file:', '').trim()}`);
            }
        },
        onChange: () => { void push(); },
    });
    // Register Windows context menu and SendTo shortcut
    registerWindowsContextMenu();
    registerSendToShortcut();
    // Handle startup arguments
    handleArgv(process.argv);
    // Browser extension bridge (loopback only on 127.0.0.1:8766)
    try {
        extServer = (0, node_http_1.createServer)((req, res) => {
            const origin = req.headers.origin || '';
            res.setHeader('Access-Control-Allow-Origin', origin || '*');
            res.setHeader('Access-Control-Allow-Methods', 'GET, POST, OPTIONS');
            res.setHeader('Access-Control-Allow-Headers', 'Content-Type');
            if (req.method === 'OPTIONS') {
                res.writeHead(204);
                return res.end();
            }
            const parsedUrl = new URL(req.url ?? '/', 'http://127.0.0.1:8766');
            if (req.method === 'GET' && parsedUrl.pathname === '/status') {
                const s = srv ? srv.state() : null;
                res.writeHead(200, { 'Content-Type': 'application/json' });
                return res.end(JSON.stringify({
                    ok: true,
                    name: s?.name ?? 'ProxyLink',
                    version: s?.version ?? '',
                    protocol: s?.protocol ?? 2,
                    devices: s?.devices ?? [],
                }));
            }
            if (req.method === 'POST' && parsedUrl.pathname === '/send') {
                let body = '';
                req.on('data', chunk => {
                    body += chunk;
                    if (body.length > 100_000)
                        req.destroy();
                });
                req.on('end', () => {
                    try {
                        const data = JSON.parse(body);
                        const text = typeof data.text === 'string' ? data.text.trim()
                            : typeof data.url === 'string' ? data.url.trim() : '';
                        if (text && srv) {
                            srv.sendText(text);
                            notifyWindows('proxylink', `Sent to phone: ${text.slice(0, 50)}`);
                            res.writeHead(200, { 'Content-Type': 'application/json' });
                            return res.end(JSON.stringify({ ok: true, sent: text }));
                        }
                        res.writeHead(400, { 'Content-Type': 'application/json' });
                        return res.end(JSON.stringify({ ok: false, error: 'empty_text' }));
                    }
                    catch {
                        res.writeHead(400, { 'Content-Type': 'application/json' });
                        return res.end(JSON.stringify({ ok: false, error: 'invalid_json' }));
                    }
                });
                return;
            }
            res.writeHead(404, { 'Content-Type': 'application/json' });
            res.end(JSON.stringify({ ok: false, error: 'not_found' }));
        });
        extServer.on('error', e => console.log(`Extension bridge error: ${e.message}`));
        extServer.listen(8766, '127.0.0.1');
    }
    catch (e) {
        console.log(`Failed to start extension bridge: ${e.message}`);
    }
    createWindow();
    tray = new electron_1.Tray(electron_1.nativeImage.createFromPath(asset('icon.png')).resize({ width: 18, height: 18 }));
    tray.setToolTip('proxylink');
    tray.setContextMenu(menu());
    tray.on('click', show);
    electron_1.ipcMain.handle('get', () => full());
    electron_1.ipcMain.handle('newCode', () => srv.newCode());
    electron_1.ipcMain.handle('sendText', (_e, t) => {
        if (typeof t === 'string' && t.trim())
            srv.sendText(t.trim());
    });
    electron_1.ipcMain.handle('sendFile', () => pickFile());
    electron_1.ipcMain.handle('sendPath', (_e, p) => {
        if (typeof p === 'string' && p.trim())
            srv.sendFile(p.trim());
    });
    electron_1.ipcMain.handle('setAutoStart', (_e, v) => {
        electron_1.app.setLoginItemSettings({ openAtLogin: !!v });
        tray?.setContextMenu(menu());
        return !!v;
    });
    electron_1.ipcMain.handle('setContextMenu', (_e, v) => {
        if (v)
            registerWindowsContextMenu();
        else
            unregisterWindowsContextMenu();
        return isWindowsContextMenuRegistered();
    });
    electron_1.ipcMain.handle('strangers', (_e, v) => {
        srv.setAcceptStrangers(!!v);
        tray?.setContextMenu(menu());
    });
    electron_1.ipcMain.handle('setMedia', (_e, v) => {
        srv.setMediaControl(v === true);
        tray?.setContextMenu(menu());
    });
    electron_1.ipcMain.handle('setAudioOut', (_e, v) => {
        srv.setAudioOut(v === true);
        tray?.setContextMenu(menu());
    });
    electron_1.ipcMain.handle('setIp', (_e, ip) => srv.setPreferredIp(typeof ip === 'string' ? ip : ''));
    electron_1.ipcMain.handle('openFolder', () => electron_1.shell.openPath(srv.state().downloadDir));
});
