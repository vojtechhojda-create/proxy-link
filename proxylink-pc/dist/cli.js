"use strict";
var __importDefault = (this && this.__importDefault) || function (mod) {
    return (mod && mod.__esModule) ? mod : { "default": mod };
};
Object.defineProperty(exports, "__esModule", { value: true });
const clipboardy_1 = __importDefault(require("clipboardy"));
const node_readline_1 = require("node:readline");
const node_fs_1 = require("node:fs");
const node_path_1 = require("node:path");
const node_os_1 = __importDefault(require("node:os"));
const server_1 = require("./server");
const NAME = process.env.PL_NAME ?? node_os_1.default.hostname();
let VERSION = '';
try {
    VERSION = JSON.parse((0, node_fs_1.readFileSync)((0, node_path_1.join)(__dirname, '..', 'package.json'), 'utf8')).version;
}
catch { /* version stays unannounced */ }
let answer = null;
let lastCode = '';
const srv = (0, server_1.createServer)({
    name: NAME,
    version: VERSION || undefined,
    dataDir: process.cwd(),
    downloadDir: (0, node_path_1.join)(process.cwd(), 'received'),
    clip: { read: () => clipboardy_1.default.read(), write: t => clipboardy_1.default.write(t) },
    ask: q => new Promise(r => {
        console.log(`${q} - accept? (y/n)`);
        answer = v => r(v.trim().toLowerCase() === 'y');
    }),
    log: m => console.log(m),
    onChange: () => {
        const c = srv.state().code;
        if (c !== lastCode) {
            lastCode = c;
            console.log(`pairing code: ${c}`);
        }
    },
});
lastCode = srv.state().code;
console.log(`proxylink pc "${NAME}" listening on :8765`);
console.log(`pairing code: ${lastCode}`);
console.log(`certificate fingerprint: ${srv.state().fingerprint}`);
console.log('commands: s <text|link> | f <path> | l | c (new code)');
const rl = (0, node_readline_1.createInterface)({ input: process.stdin });
rl.on('line', l => {
    if (answer) {
        const a = answer;
        answer = null;
        return a(l);
    }
    const [c, ...r] = l.trim().split(' ');
    const arg = r.join(' ');
    if (c === 's' && arg)
        srv.sendText(arg);
    else if (c === 'f' && arg)
        srv.sendFile(arg.replace(/^"|"$/g, ''));
    else if (c === 'l')
        console.log(srv.state().devices.map(d => `${d.name} ${d.trusted ? 'paired' : 'unpaired'}`).join('\n') || 'no devices');
    else if (c === 'c')
        srv.newCode();
});
