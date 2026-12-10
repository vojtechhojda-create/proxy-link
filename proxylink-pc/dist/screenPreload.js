"use strict";
Object.defineProperty(exports, "__esModule", { value: true });
const electron_1 = require("electron");
// the window of a shared phone screen: it only receives frames (JPEG bytes) and says that it is ready; it can do nothing else
electron_1.contextBridge.exposeInMainWorld('screenView', {
    onFrame: (cb) => { electron_1.ipcRenderer.on('screen:frame', (_e, b) => cb(b)); },
    onInfo: (cb) => { electron_1.ipcRenderer.on('screen:info', (_e, i) => cb(i)); },
});
