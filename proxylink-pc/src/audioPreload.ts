import { contextBridge, ipcRenderer } from 'electron'

// the hidden audio capture window: it can only receive start / stop and send PCM blocks and the result of the start
contextBridge.exposeInMainWorld('audioCap', {
  onStart: (cb: () => void) => { ipcRenderer.on('audio:start', () => cb()) },
  onStop: (cb: () => void) => { ipcRenderer.on('audio:stop', () => cb()) },
  started: (ok: boolean) => ipcRenderer.send('audio:started', ok),
  pcm: (b: ArrayBuffer) => ipcRenderer.send('audio:pcm', b),
})
