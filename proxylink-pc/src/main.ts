import { app, BrowserWindow, Menu, Tray, clipboard, dialog, ipcMain, nativeImage, nativeTheme, shell, Notification } from 'electron'
import { basename, join, resolve } from 'node:path'
import { createServer as createHttpServer, Server as HttpServer } from 'node:http'
import { execSync } from 'node:child_process'
import { existsSync, statSync, writeFileSync } from 'node:fs'
import os from 'node:os'
import QRCode from 'qrcode'
import { createServer, Server } from './server'
import { createMediaKeys } from './media'
import { createNowPlaying } from './nowplaying'
import { createAudioCapture } from './audioCapture'

app.setAppUserModelId('dev.proxylink.pc')
if (process.defaultApp) {
  if (process.argv.length >= 2) app.setAsDefaultProtocolClient('proxylink', process.execPath, [resolve(process.argv[1])])
} else {
  app.setAsDefaultProtocolClient('proxylink')
}

if (!app.requestSingleInstanceLock()) app.quit()

let win: BrowserWindow | null = null
let tray: Tray | null = null
let quitting = false
let srv!: Server
let extServer: HttpServer | null = null

const asset = (f: string) => join(app.getAppPath(), 'assets', f)

function notifyWindows(title: string, body: string) {
  if (Notification.isSupported()) {
    new Notification({ title, body, icon: asset('icon.png') }).show()
  }
}

function registerWindowsContextMenu() {
  if (process.platform !== 'win32') return
  try {
    const exe = process.execPath
    const isElectron = basename(exe).toLowerCase().includes('electron')
    const cmd = isElectron
      ? `\\"${exe}\\" \\"${app.getAppPath()}\\" \\"%1\\"`
      : `\\"${exe}\\" \\"%1\\"`
    const icon = isElectron ? asset('icon.png') : exe

    execSync(`reg add "HKCU\\Software\\Classes\\*\\shell\\ProxyLink" /ve /t REG_SZ /d "Odeslat přes ProxyLink" /f`, { windowsHide: true })
    execSync(`reg add "HKCU\\Software\\Classes\\*\\shell\\ProxyLink" /v "Icon" /t REG_SZ /d "${icon}" /f`, { windowsHide: true })
    execSync(`reg add "HKCU\\Software\\Classes\\*\\shell\\ProxyLink\\command" /ve /t REG_SZ /d "${cmd}" /f`, { windowsHide: true })
  } catch (e) {
    console.log(`Failed to register context menu: ${(e as Error).message}`)
  }
}

function unregisterWindowsContextMenu() {
  if (process.platform !== 'win32') return
  try {
    execSync(`reg delete "HKCU\\Software\\Classes\\*\\shell\\ProxyLink" /f`, { windowsHide: true })
  } catch {}
}

function isWindowsContextMenuRegistered(): boolean {
  if (process.platform !== 'win32') return false
  try {
    execSync(`reg query "HKCU\\Software\\Classes\\*\\shell\\ProxyLink"`, { windowsHide: true, stdio: 'ignore' })
    return true
  } catch {
    return false
  }
}

function registerSendToShortcut() {
  if (process.platform !== 'win32') return
  try {
    const sendToDir = join(app.getPath('appData'), 'Microsoft', 'Windows', 'SendTo')
    if (existsSync(sendToDir)) {
      const target = join(sendToDir, 'ProxyLink.bat')
      const exe = process.execPath
      const isElectron = basename(exe).toLowerCase().includes('electron')
      const cmd = isElectron
        ? `@start "" "${exe}" "${app.getAppPath()}" "%~1"\r\n`
        : `@start "" "${exe}" "%~1"\r\n`
      writeFileSync(target, cmd, 'utf8')
    }
  } catch {}
}

function handleUrl(u: string) {
  try {
    if (!u.startsWith('proxylink://')) return
    const parsed = new URL(u)
    if (parsed.hostname === 'send' || parsed.pathname === '//send') {
      const t = parsed.searchParams.get('text') || parsed.searchParams.get('url') || parsed.searchParams.get('link')
      if (t && srv) {
        srv.sendText(t.trim())
        notifyWindows('ProxyLink', `Odesláno do telefonu: ${t.slice(0, 50)}`)
      }
    }
  } catch {}
}

function handleArgv(argv: string[]) {
  const uri = argv.find(a => a.startsWith('proxylink://'))
  if (uri) {
    handleUrl(uri)
    return
  }

  for (const arg of argv.slice(1)) {
    if (arg.startsWith('--') || arg.startsWith('-')) continue
    const cleanPath = arg.replace(/^"|"$/g, '')
    try {
      if (existsSync(cleanPath)) {
        const stat = statSync(cleanPath)
        if (stat.isFile() && srv) {
          srv.sendFile(cleanPath)
          notifyWindows('ProxyLink', `Odesílám soubor do telefonu: ${basename(cleanPath)}`)
          break
        }
      }
    } catch {}
  }
}

function show() {
  if (!win) return
  win.show()
  win.focus()
}

let qrFor = ''
let qrUrl = ''
let gFor = ''
let gUrl = ''
async function full() {
  const s = srv.state()
  if (s.pairUri !== qrFor) {
    qrFor = s.pairUri
    qrUrl = await QRCode.toDataURL(s.pairUri, { margin: 1, width: 220, color: { dark: '#040C24', light: '#FFFFFF' } })
  }
  if (s.guestUri !== gFor) {
    gFor = s.guestUri
    gUrl = await QRCode.toDataURL(s.guestUri, { margin: 1, width: 220, color: { dark: '#040C24', light: '#FFFFFF' } })
  }
  return { ...s, qr: qrUrl, guestQr: gUrl, autoStart: app.getLoginItemSettings().openAtLogin, contextMenu: isWindowsContextMenuRegistered() }
}

async function push() {
  if (win && !win.isDestroyed() && srv) {
    const state = await full()
    win.webContents.send('state', state)
    const active = state.transfers.find(t => t.status === 'active')
    if (active && active.size > 0) {
      win.setProgressBar(Math.min(1, Math.max(0, active.bytes / active.size)))
    } else {
      win.setProgressBar(-1)
    }
  }
}

function createWindow() {
  win = new BrowserWindow({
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
    webPreferences: { preload: join(__dirname, 'preload.js'), contextIsolation: true, sandbox: true },
  })
  win.removeMenu()
  win.loadFile(asset('index.html'))
  win.webContents.setWindowOpenHandler(() => ({ action: 'deny' }))
  win.webContents.on('will-navigate', e => e.preventDefault())
  win.once('ready-to-show', show)
  win.on('close', e => {
    if (!quitting) { e.preventDefault(); win?.hide() }
  })
}

async function pickFile() {
  const r = await dialog.showOpenDialog({ properties: ['openFile', 'multiSelections'] })
  if (!r.canceled) r.filePaths.forEach(p => srv.sendFile(p))
}

function menu() {
  return Menu.buildFromTemplate([
    { label: 'open proxylink', click: show },
    {
      label: 'allow sending pc sound to phones',
      type: 'checkbox',
      checked: srv.state().audioOut,
      click: i => { srv.setAudioOut(i.checked); tray?.setContextMenu(menu()) },
    },
    {
      label: 'allow media control from phones',
      type: 'checkbox',
      checked: srv.state().mediaControl,
      click: i => { srv.setMediaControl(i.checked); tray?.setContextMenu(menu()) },
    },
    { label: 'send file...', click: () => { void pickFile() } },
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
      checked: app.getLoginItemSettings().openAtLogin,
      click: i => app.setLoginItemSettings({ openAtLogin: i.checked }),
    },
    { label: 'open downloads folder', click: () => { void shell.openPath(srv.state().downloadDir) } },
    { type: 'separator' },
    { label: 'quit', click: () => { quitting = true; app.quit() } },
  ])
}

app.on('second-instance', (_e, argv) => {
  show()
  handleArgv(argv)
})
app.on('activate', show)
app.on('window-all-closed', () => {})
app.on('before-quit', () => {
  quitting = true
  extServer?.close()
  srv?.close()
  media.close()
  nowPlaying.stop()
  audio.close()
})

// the media keys helper and the window of a shared phone screen (a screen is shown in memory only, nothing is saved)
const media = createMediaKeys()
const nowPlaying = createNowPlaying()
const audio = createAudioCapture(join(app.getAppPath(), 'assets'), __dirname)
let screenWin: BrowserWindow | null = null

app.whenReady().then(() => {
  nativeTheme.themeSource = 'system'   // light or dark as Windows says
  srv = createServer({
    name: os.hostname(),
    version: app.getVersion(),
    dataDir: app.getPath('userData'),
    downloadDir: join(app.getPath('downloads'), 'proxylink'),
    clip: { read: async () => clipboard.readText(), write: async t => clipboard.writeText(t) },
    media,
    nowPlaying,
    audio,
    screen: {
      open: ({ device, w, h }) => {
        screenWin?.destroy()
        const sw = new BrowserWindow({
          width: Math.min(Math.max(Math.round(w / 2), 360), 1000), height: Math.min(Math.max(Math.round(h / 2), 360), 800),
          backgroundColor: '#000000', title: `ProxyLink - ${device}`, autoHideMenuBar: true, icon: asset('icon.png'), show: false,
          webPreferences: { preload: join(__dirname, 'screenPreload.js'), contextIsolation: true, sandbox: true },
        })
        screenWin = sw
        sw.removeMenu()
        sw.loadFile(asset('screen.html'))
        // the shared screen is the main picture: the window opens maximized (a phone in landscape fills it, a portrait one is centered), no other elements
        sw.once('ready-to-show', () => { sw.maximize(); sw.show() })
        sw.webContents.setWindowOpenHandler(() => ({ action: 'deny' }))
        sw.webContents.on('will-navigate', e => e.preventDefault())
        sw.webContents.once('did-finish-load', () => sw.webContents.send('screen:info', { device, w, h }))
        // the user closed the window: the phone is told. closing it from the server (screenWin is already reset) does not come back here
        sw.on('closed', () => { if (screenWin === sw) { screenWin = null; srv.screenWindowClosed() } })
      },
      frame: jpeg => { screenWin?.webContents.send('screen:frame', jpeg) },
      close: () => { const w = screenWin; screenWin = null; w?.destroy() },
    },
    ask: async q => {
      notifyWindows('ProxyLink', q)
      const r = await dialog.showMessageBox({
        type: 'question', buttons: ['accept', 'deny'], defaultId: 1, cancelId: 1, title: 'proxylink', message: q,
      })
      return r.response === 0
    },
    log: m => {
      console.log(m)
      if (m.startsWith('received file:')) {
        notifyWindows('ProxyLink', `Přijat soubor: ${m.replace('received file:', '').trim()}`)
      }
    },
    onChange: () => { void push() },
  })

  // Register Windows context menu and SendTo shortcut
  registerWindowsContextMenu()
  registerSendToShortcut()

  // Handle startup arguments
  handleArgv(process.argv)

  // Browser extension bridge (loopback only on 127.0.0.1:8766)
  try {
    extServer = createHttpServer((req, res) => {
      const origin = req.headers.origin || ''
      res.setHeader('Access-Control-Allow-Origin', origin || '*')
      res.setHeader('Access-Control-Allow-Methods', 'GET, POST, OPTIONS')
      res.setHeader('Access-Control-Allow-Headers', 'Content-Type')

      if (req.method === 'OPTIONS') {
        res.writeHead(204)
        return res.end()
      }

      const parsedUrl = new URL(req.url ?? '/', 'http://127.0.0.1:8766')

      if (req.method === 'GET' && parsedUrl.pathname === '/status') {
        const s = srv ? srv.state() : null
        res.writeHead(200, { 'Content-Type': 'application/json' })
        return res.end(JSON.stringify({
          ok: true,
          name: s?.name ?? 'ProxyLink',
          version: s?.version ?? '',
          protocol: s?.protocol ?? 2,
          devices: s?.devices ?? [],
        }))
      }

      if (req.method === 'POST' && parsedUrl.pathname === '/send') {
        let body = ''
        req.on('data', chunk => {
          body += chunk
          if (body.length > 100_000) req.destroy()
        })
        req.on('end', () => {
          try {
            const data = JSON.parse(body)
            const text = typeof data.text === 'string' ? data.text.trim()
              : typeof data.url === 'string' ? data.url.trim() : ''
            if (text && srv) {
              srv.sendText(text)
              notifyWindows('proxylink', `Sent to phone: ${text.slice(0, 50)}`)
              res.writeHead(200, { 'Content-Type': 'application/json' })
              return res.end(JSON.stringify({ ok: true, sent: text }))
            }
            res.writeHead(400, { 'Content-Type': 'application/json' })
            return res.end(JSON.stringify({ ok: false, error: 'empty_text' }))
          } catch {
            res.writeHead(400, { 'Content-Type': 'application/json' })
            return res.end(JSON.stringify({ ok: false, error: 'invalid_json' }))
          }
        })
        return
      }

      res.writeHead(404, { 'Content-Type': 'application/json' })
      res.end(JSON.stringify({ ok: false, error: 'not_found' }))
    })
    extServer.on('error', e => console.log(`Extension bridge error: ${(e as Error).message}`))
    extServer.listen(8766, '127.0.0.1')
  } catch (e) {
    console.log(`Failed to start extension bridge: ${(e as Error).message}`)
  }

  createWindow()

  tray = new Tray(nativeImage.createFromPath(asset('icon.png')).resize({ width: 18, height: 18 }))
  tray.setToolTip('proxylink')
  tray.setContextMenu(menu())
  tray.on('click', show)

  ipcMain.handle('get', () => full())
  ipcMain.handle('newCode', () => srv.newCode())
  ipcMain.handle('sendText', (_e, t: unknown) => {
    if (typeof t === 'string' && t.trim()) srv.sendText(t.trim())
  })
  ipcMain.handle('sendFile', () => pickFile())
  ipcMain.handle('sendPath', (_e, p: unknown) => {
    if (typeof p === 'string' && p.trim()) srv.sendFile(p.trim())
  })
  ipcMain.handle('setAutoStart', (_e, v: unknown) => {
    app.setLoginItemSettings({ openAtLogin: !!v })
    tray?.setContextMenu(menu())
    return !!v
  })
  ipcMain.handle('setContextMenu', (_e, v: unknown) => {
    if (v) registerWindowsContextMenu()
    else unregisterWindowsContextMenu()
    return isWindowsContextMenuRegistered()
  })
  ipcMain.handle('strangers', (_e, v: unknown) => {
    srv.setAcceptStrangers(!!v)
    tray?.setContextMenu(menu())
  })
  ipcMain.handle('setMedia', (_e, v: unknown) => {
    srv.setMediaControl(v === true)
    tray?.setContextMenu(menu())
  })
  ipcMain.handle('setAudioOut', (_e, v: unknown) => {
    srv.setAudioOut(v === true)
    tray?.setContextMenu(menu())
  })
  ipcMain.handle('setIp', (_e, ip: unknown) => srv.setPreferredIp(typeof ip === 'string' ? ip : ''))
  ipcMain.handle('openFolder', () => shell.openPath(srv.state().downloadDir))
})
