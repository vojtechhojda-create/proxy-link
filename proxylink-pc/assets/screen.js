// draws the frames of the phone screen. only the newest frame matters: while one is being decoded, a newer one replaces the waiting one,
// so a slow pc never builds a queue
const canvas = document.getElementById('c')
const ctx = canvas.getContext('2d')
let busy = false
let waiting = null

async function draw(bytes) {
  busy = true
  try {
    const bmp = await createImageBitmap(new Blob([bytes], { type: 'image/jpeg' }))
    if (canvas.width !== bmp.width || canvas.height !== bmp.height) { canvas.width = bmp.width; canvas.height = bmp.height }
    ctx.drawImage(bmp, 0, 0)
    bmp.close()
  } catch {}
  busy = false
  if (waiting) { const n = waiting; waiting = null; draw(n) }
}

window.screenView.onInfo(i => { document.title = 'ProxyLink - ' + i.device })
window.screenView.onFrame(b => { if (busy) waiting = b; else draw(b) })
