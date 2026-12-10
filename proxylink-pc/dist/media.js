"use strict";
Object.defineProperty(exports, "__esModule", { value: true });
exports.createMediaKeys = createMediaKeys;
const node_child_process_1 = require("node:child_process");
// media keys on Windows: one PowerShell process is kept for the lifetime of the app and receives one line per key press (a new process for
// every press would take about a second). a press is reported as done only when the process answers OK for it; a timeout, an error, a missing
// process or another platform give false. there is no made up success
const VK = { playpause: 0xb3, next: 0xb0, prev: 0xb1, volup: 0xaf, voldown: 0xae, mute: 0xad };
const TIMEOUT_MS = 4000;
function createMediaKeys() {
    let ps = null;
    let pending = [];
    let buf = '';
    const failAll = () => { const p = pending; pending = []; for (const r of p)
        r(false); };
    const stop = () => {
        const p = ps;
        ps = null;
        failAll();
        if (p) {
            try {
                p.kill();
            }
            catch { }
        }
    };
    const start = () => {
        if (ps)
            return ps;
        try {
            const p = (0, node_child_process_1.spawn)('powershell.exe', ['-NoProfile', '-NonInteractive', '-NoLogo', '-Command', '-'], { windowsHide: true });
            p.stdout.setEncoding('utf8');
            p.stdout.on('data', (d) => {
                buf += d;
                let i;
                while ((i = buf.indexOf('\n')) >= 0) {
                    const line = buf.slice(0, i).trim();
                    buf = buf.slice(i + 1);
                    if (line === 'OK')
                        pending.shift()?.(true);
                    else if (line === 'ERR')
                        pending.shift()?.(false);
                }
            });
            p.on('error', () => { if (ps === p)
                stop(); });
            p.on('exit', () => { if (ps === p) {
                ps = null;
                failAll();
            } });
            p.stdin.on('error', () => { });
            p.stdin.write(`Add-Type -Namespace PL -Name K -MemberDefinition '[DllImport("user32.dll")] public static extern void keybd_event(byte b, byte s, uint f, UIntPtr e);'\n`);
            ps = p;
            return p;
        }
        catch {
            ps = null;
            return null;
        }
    };
    return {
        press(cmd) {
            if (process.platform !== 'win32')
                return Promise.resolve(false);
            const vk = VK[cmd];
            if (vk === undefined)
                return Promise.resolve(false);
            const p = start();
            if (!p)
                return Promise.resolve(false);
            return new Promise(resolve => {
                let done = false;
                const finish = (ok) => { if (done)
                    return; done = true; clearTimeout(timer); resolve(ok); };
                // a key down (extended key flag 1) and up (3); the answer line is OK, or ERR when the call threw
                const timer = setTimeout(() => { stop(); finish(false); }, TIMEOUT_MS);
                pending.push(finish);
                try {
                    p.stdin.write(`try { [PL.K]::keybd_event(${vk},0,1,[UIntPtr]::Zero); [PL.K]::keybd_event(${vk},0,3,[UIntPtr]::Zero); 'OK' } catch { 'ERR' }\n`);
                }
                catch {
                    stop();
                }
            });
        },
        close: stop,
    };
}
