const $ = id => document.getElementById(id)

const fmt = b => (b < 1024 ? b + ' B' : b < 1048576 ? (b / 1024).toFixed(1) + ' KB' : (b / 1048576).toFixed(1) + ' MB')

function render(s) {
  if (s.qr) $('qr').src = s.qr
  if (s.guestQr) $('gqr').src = s.guestQr

  const sel = $('ip')
  const key = s.ips.join(',')
  if (sel.dataset.key !== key) {
    sel.dataset.key = key
    sel.textContent = ''
    s.ips.forEach(ip => {
      const o = document.createElement('option')
      o.value = ip
      o.textContent = ip
      sel.appendChild(o)
    })
  }
  sel.value = s.ip
  $('code').textContent = s.code.replace(/(\d{3})(\d{3})/, '$1 $2')

  // Verze a stav
  $('ver').textContent = s.version
    ? `PC verze ${s.version} · Protokol ${s.protocol}`
    : `Protokol ${s.protocol}`

  // Připojená zařízení
  const dv = $('devices')
  dv.innerHTML = ''
  if (!s.devices.length) {
    const empty = document.createElement('div')
    empty.className = 'hint'
    empty.style.textAlign = 'left'
    empty.style.padding = '8px 0'
    empty.textContent = 'Žádné připojené zařízení — naskenujte QR vlevo'
    dv.appendChild(empty)
  } else {
    s.devices.forEach(d => {
      const item = document.createElement('div')
      item.className = 'item'

      const topRow = document.createElement('div')
      topRow.className = 'item-title-row'

      const name = document.createElement('span')
      name.className = 'item-name'
      name.textContent = d.name || 'Neznámé zařízení'

      const badge = document.createElement('span')
      badge.className = `item-badge ${d.guest ? 'guest' : d.trusted ? 'paired' : ''}`
      badge.textContent = d.guest ? 'Host' : d.trusted ? 'Spárováno' : 'Nespárováno'

      topRow.appendChild(name)
      topRow.appendChild(badge)
      item.appendChild(topRow)

      let note = ''
      let isDanger = false
      if (d.compat === 'update-mobile') {
        note = 'Vyžaduje aktualizaci mobilu, nic se neposílá'
        isDanger = true
      } else if (d.compat === 'update-pc') {
        note = 'Vyžaduje aktualizaci PC pro nejnovější funkce, základní přenosy fungují'
      } else if (d.compat === 'unknown') {
        note = 'Starší verze mobilu, základní přenosy fungují'
      } else if (d.app) {
        note = `Mobilní aplikace v${d.app}`
      }

      if (note) {
        const sub = document.createElement('div')
        sub.className = `item-sub ${isDanger ? 'danger' : ''}`
        sub.textContent = note
        item.appendChild(sub)
      }

      dv.appendChild(item)
    })
  }

  // Historie přenosů
  const tr = $('transfers')
  tr.innerHTML = ''
  if (!s.transfers.length) {
    const empty = document.createElement('div')
    empty.className = 'hint'
    empty.style.textAlign = 'left'
    empty.style.padding = '8px 0'
    empty.textContent = 'Žádné nedávné přenosy'
    tr.appendChild(empty)
  } else {
    s.transfers.slice(0, 8).forEach(t => {
      const it = document.createElement('div')
      it.className = 'item'

      const topRow = document.createElement('div')
      topRow.className = 'item-title-row'

      const name = document.createElement('span')
      name.className = 'item-name'
      name.textContent = (t.outgoing ? '↗ Do: ' : '↙ Od: ') + t.device + ' · ' + t.name

      const statusBadge = document.createElement('span')
      statusBadge.className = 'item-badge'
      statusBadge.textContent = t.status === 'active' ? 'Přenáší se'
        : t.status === 'waiting' ? 'Čeká'
        : t.status === 'done' ? 'Dokončeno'
        : t.status === 'denied' ? 'Odmítnuto'
        : 'Selhalo'
      if (t.status === 'done') statusBadge.classList.add('paired')
      if (t.status === 'failed') statusBadge.style.color = 'var(--danger)'

      topRow.appendChild(name)
      topRow.appendChild(statusBadge)
      it.appendChild(topRow)

      if (t.status === 'active' || t.status === 'waiting') {
        const bar = document.createElement('div')
        bar.className = 'bar'
        const fill = document.createElement('div')
        fill.className = 'fill'
        fill.style.width = (t.size > 0 ? Math.min(100, (t.bytes / t.size) * 100) : 0) + '%'
        bar.appendChild(fill)
        it.appendChild(bar)
      }

      const sub = document.createElement('div')
      sub.className = 'item-sub'
      sub.textContent = `${fmt(t.bytes)} / ${fmt(t.size)}`
      it.appendChild(sub)

      tr.appendChild(it)
    })
  }

  $('strangers').checked = !!s.acceptStrangers
  $('media').checked = !!s.mediaControl
  $('media').disabled = s.mediaAvailable === false
  $('audioout').checked = !!s.audioOut
  $('audioout').disabled = s.audioAvailable === false
  if (s.autoStart !== undefined) $('autostart').checked = !!s.autoStart
  if (s.contextMenu !== undefined) $('contextMenu').checked = !!s.contextMenu
}

window.pl.get().then(render)
window.pl.onState(render)

// Přepínání záložek QR kódů
$('tabPair').onclick = () => {
  $('tabPair').classList.add('active')
  $('tabGuest').classList.remove('active')
  $('qr').classList.remove('hidden')
  $('gqr').classList.add('hidden')
  $('pairCodeArea').classList.remove('hidden')
  $('guestHintArea').classList.add('hidden')
}

$('tabGuest').onclick = () => {
  $('tabGuest').classList.add('active')
  $('tabPair').classList.remove('active')
  $('gqr').classList.remove('hidden')
  $('qr').classList.add('hidden')
  $('pairCodeArea').classList.add('hidden')
  $('guestHintArea').classList.remove('hidden')
}

// Ovládání a akce
$('newCode').onclick = () => window.pl.newCode()
$('folder').onclick = () => window.pl.openFolder()
$('strangers').onchange = e => window.pl.strangers(e.target.checked)
$('media').onchange = e => window.pl.setMedia(e.target.checked)
$('audioout').onchange = e => window.pl.setAudioOut(e.target.checked)
$('autostart').onchange = e => window.pl.setAutoStart(e.target.checked)
$('contextMenu').onchange = e => window.pl.setContextMenu(e.target.checked)
$('ip').onchange = e => window.pl.setIp(e.target.value)

$('sendText').onclick = () => {
  const v = $('text').value
  if (v.trim()) {
    window.pl.sendText(v.trim())
    $('text').value = ''
  }
}
$('text').onkeydown = e => {
  if (e.key === 'Enter') $('sendText').click()
}

// Drag & Drop z Windows Exploreru
const dropZone = $('dropZone')

dropZone.onclick = () => window.pl.sendFile()

;['dragenter', 'dragover'].forEach(name => {
  window.addEventListener(name, e => {
    e.preventDefault()
    e.stopPropagation()
    dropZone.classList.add('dragover')
  })
})

;['dragleave', 'drop'].forEach(name => {
  window.addEventListener(name, e => {
    e.preventDefault()
    e.stopPropagation()
    dropZone.classList.remove('dragover')
  })
})

window.addEventListener('drop', e => {
  e.preventDefault()
  e.stopPropagation()
  dropZone.classList.remove('dragover')
  const files = e.dataTransfer ? e.dataTransfer.files : []
  for (let i = 0; i < files.length; i++) {
    const f = files[i]
    const p = window.pl.getPathForFile ? window.pl.getPathForFile(f) : f.path
    if (p) window.pl.sendPath(p)
  }
})
