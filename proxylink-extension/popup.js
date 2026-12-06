const api = typeof browser !== 'undefined' ? browser : chrome

const isCzech = (navigator.language || '').toLowerCase().startsWith('cs')

const I18N = {
  cs: {
    checking: 'Ověřuji připojení...',
    online: 'ProxyLink PC připojen',
    offline: 'ProxyLink PC neběží',
    noDevices: 'Žádná spárovaná zařízení',
    currentTab: 'Aktuální stránka',
    sendTab: 'Odeslat do mobilu',
    quickSend: 'Rychlé odeslání textu nebo odkazu',
    send: 'Odeslat',
    placeholder: 'https://... nebo text',
    devices: 'Připojená zařízení',
    sentOk: 'Odesláno do mobilu!',
    sentFail: 'Nepodařilo se odeslat.',
    hint: 'Zkratka: <kbd>Alt+Shift+P</kbd>',
    guest: ' (host)',
    paired: ' (spárováno)',
  },
  en: {
    checking: 'Checking connection...',
    online: 'ProxyLink PC connected',
    offline: 'ProxyLink PC offline',
    noDevices: 'No devices connected',
    currentTab: 'Current tab',
    sendTab: 'Send to phone',
    quickSend: 'Quick send text or link',
    send: 'Send',
    placeholder: 'https://... or text',
    devices: 'Connected devices',
    sentOk: 'Sent to phone!',
    sentFail: 'Failed to send.',
    hint: 'Shortcut: <kbd>Alt+Shift+P</kbd>',
    guest: ' (guest)',
    paired: ' (paired)',
  },
}

const t = isCzech ? I18N.cs : I18N.en

// DOM elements
const statusIndicator = document.getElementById('statusIndicator')
const statusText = document.getElementById('statusText')
const lblCurrentTab = document.getElementById('lblCurrentTab')
const tabTitle = document.getElementById('tabTitle')
const tabUrl = document.getElementById('tabUrl')
const btnSendTab = document.getElementById('btnSendTab')
const btnSendTabText = document.getElementById('btnSendTabText')
const lblQuickSend = document.getElementById('lblQuickSend')
const customText = document.getElementById('customText')
const btnSendCustom = document.getElementById('btnSendCustom')
const devicesSection = document.getElementById('devicesSection')
const lblDevices = document.getElementById('lblDevices')
const devicesList = document.getElementById('devicesList')
const feedback = document.getElementById('feedback')
const shortcutHint = document.getElementById('shortcutHint')

// Apply translations
lblCurrentTab.textContent = t.currentTab
btnSendTabText.textContent = t.sendTab
lblQuickSend.textContent = t.quickSend
customText.placeholder = t.placeholder
btnSendCustom.textContent = t.send
lblDevices.textContent = t.devices
shortcutHint.innerHTML = t.hint

let currentTabUrl = ''
let isPcOnline = false

function showFeedback(msg, isSuccess) {
  feedback.textContent = msg
  feedback.className = `feedback ${isSuccess ? 'success' : 'error'}`
  feedback.classList.remove('hidden')
  setTimeout(() => {
    feedback.classList.add('hidden')
  }, 3000)
}

async function checkStatus() {
  try {
    const res = await fetch('http://127.0.0.1:8766/status', { method: 'GET' })
    if (res.ok) {
      const data = await res.json()
      isPcOnline = true
      statusIndicator.className = 'status-indicator online'
      statusText.textContent = t.online
      btnSendTab.disabled = !currentTabUrl
      btnSendCustom.disabled = false

      // Render devices if any
      const devs = Array.isArray(data.devices) ? data.devices : []
      if (devs.length > 0) {
        devicesSection.classList.remove('hidden')
        devicesList.innerHTML = ''
        devs.forEach(d => {
          const item = document.createElement('div')
          item.className = 'device-item'
          const role = d.guest ? t.guest : t.paired
          item.textContent = `${d.name || 'Device'}${role}`
          devicesList.appendChild(item)
        })
      } else {
        devicesSection.classList.add('hidden')
      }
      return
    }
  } catch {}

  isPcOnline = false
  statusIndicator.className = 'status-indicator offline'
  statusText.textContent = t.offline
  btnSendTab.disabled = true
  btnSendCustom.disabled = true
  devicesSection.classList.add('hidden')
}

async function sendText(text) {
  if (!text || !text.trim()) return
  try {
    const res = await fetch('http://127.0.0.1:8766/send', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ text: text.trim() }),
    })
    const json = await res.json()
    if (json.ok) {
      showFeedback(t.sentOk, true)
    } else {
      showFeedback(t.sentFail, false)
    }
  } catch {
    showFeedback(t.sentFail, false)
  }
}

// Initialize active tab info
async function initTab() {
  try {
    const tabs = await api.tabs.query({ active: true, currentWindow: true })
    if (tabs && tabs[0]) {
      const tab = tabs[0]
      tabTitle.textContent = tab.title || 'Untitled'
      tabUrl.textContent = tab.url || ''
      currentTabUrl = tab.url || ''
      if (isPcOnline && currentTabUrl) {
        btnSendTab.disabled = false
      }
    }
  } catch {
    tabTitle.textContent = 'Tab'
  }
}

btnSendTab.onclick = () => {
  if (currentTabUrl) sendText(currentTabUrl)
}

btnSendCustom.onclick = () => {
  const v = customText.value
  if (v.trim()) {
    sendText(v.trim())
    customText.value = ''
  }
}

customText.onkeydown = e => {
  if (e.key === 'Enter') btnSendCustom.click()
}

initTab()
checkStatus()
