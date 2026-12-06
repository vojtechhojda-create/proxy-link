import { contextBridge, ipcRenderer, webUtils } from 'electron'

contextBridge.exposeInMainWorld('pl', {
  get: () => ipcRenderer.invoke('get'),
  onState: (cb: (s: unknown) => void) => { ipcRenderer.on('state', (_e, s) => cb(s)) },
  newCode: () => ipcRenderer.invoke('newCode'),
  sendText: (t: string) => ipcRenderer.invoke('sendText', t),
  sendFile: () => ipcRenderer.invoke('sendFile'),
  sendPath: (p: string) => ipcRenderer.invoke('sendPath', p),
  strangers: (v: boolean) => ipcRenderer.invoke('strangers', v),
  setMedia: (v: boolean) => ipcRenderer.invoke('setMedia', v),
  setAudioOut: (v: boolean) => ipcRenderer.invoke('setAudioOut', v),
  setIp: (ip: string) => ipcRenderer.invoke('setIp', ip),
  openFolder: () => ipcRenderer.invoke('openFolder'),
  setAutoStart: (v: boolean) => ipcRenderer.invoke('setAutoStart', v),
  setContextMenu: (v: boolean) => ipcRenderer.invoke('setContextMenu', v),
  getPathForFile: (f: File) => {
    try { return webUtils.getPathForFile(f) } catch { return (f as any).path || '' }
  },
})

