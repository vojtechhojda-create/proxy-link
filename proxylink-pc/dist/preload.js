"use strict";
Object.defineProperty(exports, "__esModule", { value: true });
const electron_1 = require("electron");
electron_1.contextBridge.exposeInMainWorld('pl', {
    get: () => electron_1.ipcRenderer.invoke('get'),
    onState: (cb) => { electron_1.ipcRenderer.on('state', (_e, s) => cb(s)); },
    newCode: () => electron_1.ipcRenderer.invoke('newCode'),
    sendText: (t) => electron_1.ipcRenderer.invoke('sendText', t),
    sendFile: () => electron_1.ipcRenderer.invoke('sendFile'),
    sendPath: (p) => electron_1.ipcRenderer.invoke('sendPath', p),
    strangers: (v) => electron_1.ipcRenderer.invoke('strangers', v),
    setMedia: (v) => electron_1.ipcRenderer.invoke('setMedia', v),
    setAudioOut: (v) => electron_1.ipcRenderer.invoke('setAudioOut', v),
    setIp: (ip) => electron_1.ipcRenderer.invoke('setIp', ip),
    openFolder: () => electron_1.ipcRenderer.invoke('openFolder'),
    setAutoStart: (v) => electron_1.ipcRenderer.invoke('setAutoStart', v),
    setContextMenu: (v) => electron_1.ipcRenderer.invoke('setContextMenu', v),
    getPathForFile: (f) => {
        try {
            return electron_1.webUtils.getPathForFile(f);
        }
        catch {
            return f.path || '';
        }
    },
});
