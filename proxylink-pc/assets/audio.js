// captures the sound this pc plays (loopback) and hands it over as 16 bit stereo PCM in blocks of 1024 frames at 48 kHz (about 21 ms). the picture
// track of the capture is stopped at once, only sound is used. nothing is recorded or kept
let stream = null
let ctx = null
let proc = null

function stopAll() {
  try { if (proc) { proc.onaudioprocess = null; proc.disconnect() } } catch {}
  try { if (ctx) ctx.close() } catch {}
  try { if (stream) stream.getTracks().forEach(t => t.stop()) } catch {}
  stream = ctx = proc = null
}

async function start() {
  try {
    stream = await navigator.mediaDevices.getDisplayMedia({ video: true, audio: true })
    stream.getVideoTracks().forEach(t => t.stop())
    const tracks = stream.getAudioTracks()
    if (tracks.length === 0) throw new Error('no audio')
    ctx = new AudioContext({ sampleRate: 48000, latencyHint: 'interactive' })
    const src = ctx.createMediaStreamSource(new MediaStream(tracks))
    proc = ctx.createScriptProcessor(1024, 2, 2)
    proc.onaudioprocess = e => {
      const l = e.inputBuffer.getChannelData(0)
      const r = e.inputBuffer.numberOfChannels > 1 ? e.inputBuffer.getChannelData(1) : l
      const out = new Int16Array(l.length * 2)
      for (let i = 0; i < l.length; i++) {
        const a = Math.max(-1, Math.min(1, l[i])), b = Math.max(-1, Math.min(1, r[i]))
        out[2 * i] = a < 0 ? a * 32768 : a * 32767
        out[2 * i + 1] = b < 0 ? b * 32768 : b * 32767
      }
      window.audioCap.pcm(out.buffer)   // the output of this node stays silent: the sound is not played twice
    }
    src.connect(proc)
    proc.connect(ctx.destination)
    tracks[0].addEventListener('ended', () => stopAll())
    window.audioCap.started(true)
  } catch {
    stopAll()
    window.audioCap.started(false)
  }
}

window.audioCap.onStart(start)
window.audioCap.onStop(stopAll)
