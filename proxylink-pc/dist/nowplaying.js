"use strict";
Object.defineProperty(exports, "__esModule", { value: true });
exports.createNowPlaying = createNowPlaying;
const node_child_process_1 = require("node:child_process");
// what plays now, from the Windows media session (the same one the volume flyout shows): one PowerShell process reads title, artist, album and
// the cover about once a second and prints a JSON line only when something changed. the cover is scaled to 256 px and saved as a JPEG in memory.
// Windows only; on other systems start() reports "nothing plays". the process runs only while a phone watches (the server starts and stops it)
const SCRIPT = String.raw `
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
Add-Type -AssemblyName System.Runtime.WindowsRuntime
Add-Type -AssemblyName System.Drawing
$asTaskGeneric = ([System.WindowsRuntimeSystemExtensions].GetMethods() | Where-Object { $_.Name -eq 'AsTask' -and $_.GetParameters().Count -eq 1 -and $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation` + "`" + String.raw `1' })[0]
function Await($op, $type) { $t = $asTaskGeneric.MakeGenericMethod($type).Invoke($null, @($op)); $t.Wait(-1) | Out-Null; $t.Result }
[void][Windows.Media.Control.GlobalSystemMediaTransportControlsSessionManager, Windows.Media.Control, ContentType = WindowsRuntime]
[void][Windows.Storage.Streams.IRandomAccessStreamWithContentType, Windows.Storage.Streams, ContentType = WindowsRuntime]
$mgr = Await ([Windows.Media.Control.GlobalSystemMediaTransportControlsSessionManager]::RequestAsync()) ([Windows.Media.Control.GlobalSystemMediaTransportControlsSessionManager])
$last = ''
while ($true) {
  try {
    $s = $mgr.GetCurrentSession()
    if ($null -eq $s) { $line = @{ none = $true } | ConvertTo-Json -Compress }
    else {
      $p = Await ($s.TryGetMediaPropertiesAsync()) ([Windows.Media.Control.GlobalSystemMediaTransportControlsSessionMediaProperties])
      $st = [string]$s.GetPlaybackInfo().PlaybackStatus
      $key = "$($p.Title)|$($p.Artist)|$($p.AlbumTitle)|$st"
      if ($key -ne $last) {
        $art = ''
        if ($null -ne $p.Thumbnail) {
          try {
            $rs = Await ($p.Thumbnail.OpenReadAsync()) ([Windows.Storage.Streams.IRandomAccessStreamWithContentType])
            $in = [System.IO.WindowsRuntimeStreamExtensions]::AsStreamForRead($rs)
            $img = [System.Drawing.Image]::FromStream($in)
            $k = [Math]::Min(1.0, 256.0 / [Math]::Max($img.Width, $img.Height))
            $w = [Math]::Max(1, [int]($img.Width * $k)); $h = [Math]::Max(1, [int]($img.Height * $k))
            $bmp = New-Object System.Drawing.Bitmap($w, $h)
            $g = [System.Drawing.Graphics]::FromImage($bmp); $g.InterpolationMode = 'HighQualityBicubic'; $g.DrawImage($img, 0, 0, $w, $h); $g.Dispose()
            $enc = [System.Drawing.Imaging.ImageCodecInfo]::GetImageEncoders() | Where-Object { $_.MimeType -eq 'image/jpeg' }
            $ep = New-Object System.Drawing.Imaging.EncoderParameters(1)
            $ep.Param[0] = New-Object System.Drawing.Imaging.EncoderParameter([System.Drawing.Imaging.Encoder]::Quality, [long]75)
            $ms = New-Object System.IO.MemoryStream
            $bmp.Save($ms, $enc, $ep)
            $art = [Convert]::ToBase64String($ms.ToArray())
            $ms.Dispose(); $bmp.Dispose(); $img.Dispose(); $in.Dispose()
          } catch { $art = '' }
        }
        $last = $key
        $line = @{ title = [string]$p.Title; artist = [string]$p.Artist; album = [string]$p.AlbumTitle; status = $st; art = $art } | ConvertTo-Json -Compress
      } else { $line = $null }
    }
    if ($null -ne $line -and $line -ne $last) { [Console]::Out.WriteLine($line); if ($line -like '*"none"*') { $last = $line } }
  } catch { }
  Start-Sleep -Milliseconds 1000
}
`;
function createNowPlaying() {
    let ps = null;
    let buf = '';
    const parse = (line) => {
        let j;
        try {
            j = JSON.parse(line);
        }
        catch {
            return undefined;
        }
        if (j.none)
            return null;
        const st = String(j.status ?? '');
        const status = st === 'Playing' ? 'playing' : st === 'Paused' ? 'paused' : 'stopped';
        const art = typeof j.art === 'string' && j.art ? Buffer.from(j.art, 'base64') : null;
        return { title: String(j.title ?? '').slice(0, 200), artist: String(j.artist ?? '').slice(0, 200), album: String(j.album ?? '').slice(0, 200), status, art };
    };
    return {
        start(cb) {
            if (ps)
                return;
            if (process.platform !== 'win32') {
                cb(null);
                return;
            }
            const encoded = Buffer.from(SCRIPT, 'utf16le').toString('base64');
            const p = (0, node_child_process_1.spawn)('powershell.exe', ['-NoProfile', '-NonInteractive', '-NoLogo', '-EncodedCommand', encoded], { windowsHide: true });
            ps = p;
            p.stdout.setEncoding('utf8');
            p.stdout.on('data', (d) => {
                buf += d;
                let i;
                while ((i = buf.indexOf('\n')) >= 0) {
                    const line = buf.slice(0, i).trim();
                    buf = buf.slice(i + 1);
                    if (!line)
                        continue;
                    const np = parse(line);
                    if (np !== undefined)
                        cb(np);
                }
            });
            p.on('error', () => { if (ps === p) {
                ps = null;
                cb(null);
            } });
            p.on('exit', () => { if (ps === p) {
                ps = null;
            } });
            p.stdin.on('error', () => { });
        },
        stop() {
            const p = ps;
            ps = null;
            buf = '';
            if (p) {
                try {
                    p.kill();
                }
                catch { }
            }
        },
    };
}
