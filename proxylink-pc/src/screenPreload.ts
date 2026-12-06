import { contextBridge, ipcRenderer } from 'electron'

// the window of a shared phone screen: it only receives frames (JPEG bytes) and says that it is ready; it can do nothing else
contextBridge.exposeInMainWorld('screenView', {
  onFrame: (cb: (jpeg: Uint8Array) => void) => { ipcRenderer.on('screen:frame', (_e, b: Uint8Array) => cb(b)) },
  onInfo: (cb: (info: { device: string; w: number; h: number }) => void) => { ipcRenderer.on('screen:info', (_e, i) => cb(i)) },
})
