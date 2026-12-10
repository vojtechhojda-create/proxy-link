"use strict";
Object.defineProperty(exports, "__esModule", { value: true });
const electron_1 = require("electron");
// the hidden audio capture window: it can only receive start / stop and send PCM blocks and the result of the start
electron_1.contextBridge.exposeInMainWorld('audioCap', {
    onStart: (cb) => { electron_1.ipcRenderer.on('audio:start', () => cb()); },
    onStop: (cb) => { electron_1.ipcRenderer.on('audio:stop', () => cb()); },
    started: (ok) => electron_1.ipcRenderer.send('audio:started', ok),
    pcm: (b) => electron_1.ipcRenderer.send('audio:pcm', b),
});
