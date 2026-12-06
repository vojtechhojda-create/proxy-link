import { BrowserWindow, desktopCapturer, ipcMain, session } from 'electron'
import { join } from 'node:path'
import type { AudioCapture } from './server'

// the sound this pc plays, as raw PCM (48000 Hz, 2 channels, signed 16 bit): Windows loopback of Electron (getDisplayMedia with audio "loopback") in a
// hidden window, converted to 16 bit blocks of 1024 frames (about 21 ms) and handed over through IPC. nothing is saved and the window never shows.
// Windows only: elsewhere start() resolves false. start() resolves true only when the capture really runs
export function createAudioCapture(assetDir: string, preloadDir: string): AudioCapture & { close(): void } {
  let win: BrowserWindow | null = null
  let onPcm: ((b: Buffer) => void) | null = null
  let handlerSet = false

  ipcMain.on('audio:pcm', (e, ab: ArrayBuffer) => {
    if (!win || e.sender !== win.webContents || !onPcm) return
    onPcm(Buffer.from(ab))
  })

  const stop = () => {
    onPcm = null
    const w = win
    win = null
    if (w && !w.isDestroyed()) { try { w.webContents.send('audio:stop') } catch {} ; w.destroy() }
  }

  return {
    async start(cb) {
      if (process.platform !== 'win32') return false
      stop()
      if (!handlerSet) {
        handlerSet = true
        // the hidden window asks for a screen with the system sound; only the sound is used, the picture track is dropped at once
        session.defaultSession.setDisplayMediaRequestHandler((_req, callback) => {
          desktopCapturer.getSources({ types: ['screen'] }).then(src => {
            if (src.length === 0) callback({}); else callback({ video: src[0], audio: 'loopback' })
          }).catch(() => callback({}))
        })
      }
      const w = new BrowserWindow({
        show: false, width: 200, height: 100,
        webPreferences: { preload: join(preloadDir, 'audioPreload.js'), contextIsolation: true, sandbox: true, backgroundThrottling: false },
      })
      win = w
      onPcm = cb
      w.webContents.setWindowOpenHandler(() => ({ action: 'deny' }))
      w.webContents.on('will-navigate', e => e.preventDefault())
      w.on('closed', () => { if (win === w) { win = null; onPcm = null } })
      try {
        await w.loadFile(join(assetDir, 'audio.html'))
        const ok = await new Promise<boolean>(resolve => {
          const t = setTimeout(() => { ipcMain.removeListener('audio:started', h); resolve(false) }, 6000)
          const h = (e: Electron.IpcMainEvent, v: boolean) => {
            if (e.sender !== w.webContents) return
            clearTimeout(t); ipcMain.removeListener('audio:started', h); resolve(v === true)
          }
          ipcMain.on('audio:started', h)
          w.webContents.send('audio:start')
        })
        if (!ok) stop()
        return ok
      } catch {
        stop()
        return false
      }
    },
    stop,
    close: stop,
  }
}
