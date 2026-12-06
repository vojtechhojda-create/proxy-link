// ProxyLink browser extension background script (Chrome & Zen Browser / Firefox)
const api = typeof browser !== 'undefined' ? browser : chrome

const isCzech = (navigator.language || '').toLowerCase().startsWith('cs')

const STRINGS = {
  sendPage: isCzech ? 'Odeslat stránku do mobilu (ProxyLink)' : 'Send page to phone (ProxyLink)',
  sendLink: isCzech ? 'Odeslat odkaz do mobilu (ProxyLink)' : 'Send link to phone (ProxyLink)',
  sendSelection: isCzech ? 'Odeslat označený text (ProxyLink)' : 'Send selected text (ProxyLink)',
}

async function sendToProxyLink(text, tabId) {
  if (!text || typeof text !== 'string') return
  try {
    const res = await fetch('http://127.0.0.1:8766/send', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ text: text.trim() }),
    })
    const json = await res.json()
    if (json.ok) {
      showBadge(tabId, 'OK', '#22C55E')
    } else {
      showBadge(tabId, '!', '#FF6B6B')
    }
  } catch (e) {
    showBadge(tabId, 'ERR', '#FF6B6B')
  }
}

function showBadge(tabId, text, color) {
  const action = api.action || api.browserAction
  if (!action) return
  try {
    action.setBadgeBackgroundColor({ color, tabId })
    action.setBadgeText({ text, tabId })
    setTimeout(() => {
      try { action.setBadgeText({ text: '', tabId }) } catch {}
    }, 2500)
  } catch {}
}

api.runtime.onInstalled.addListener(() => {
  api.contextMenus.removeAll(() => {
    api.contextMenus.create({
      id: 'proxylink-page',
      title: STRINGS.sendPage,
      contexts: ['page', 'action'],
    })
    api.contextMenus.create({
      id: 'proxylink-link',
      title: STRINGS.sendLink,
      contexts: ['link'],
    })
    api.contextMenus.create({
      id: 'proxylink-selection',
      title: STRINGS.sendSelection,
      contexts: ['selection'],
    })
  })
})

api.contextMenus.onClicked.addListener((info, tab) => {
  const tabId = tab ? tab.id : undefined
  if (info.menuItemId === 'proxylink-page') {
    const url = info.pageUrl || (tab && tab.url) || ''
    sendToProxyLink(url, tabId)
  } else if (info.menuItemId === 'proxylink-link') {
    sendToProxyLink(info.linkUrl || '', tabId)
  } else if (info.menuItemId === 'proxylink-selection') {
    sendToProxyLink(info.selectionText || '', tabId)
  }
})

if (api.commands && api.commands.onCommand) {
  api.commands.onCommand.addListener(async command => {
    if (command === 'send-current-tab') {
      const tabs = await api.tabs.query({ active: true, currentWindow: true })
      if (tabs && tabs[0] && tabs[0].url) {
        sendToProxyLink(tabs[0].url, tabs[0].id)
      }
    }
  })
}
