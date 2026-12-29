import { startPicker } from './inject.js';

// SVG picked on a page → park it in session storage → open the result tab.
chrome.runtime.onMessage.addListener((msg, sender, sendResponse) => {
  if (!msg || msg.type !== 'verovio-svg') return;
  (async () => {
    const id = crypto.randomUUID();
    const { svg, pages, pageTitle, url } = msg;
    await chrome.storage.session.set({ [id]: { svg, pages, pageTitle, url } });
    await chrome.tabs.create({
      url: chrome.runtime.getURL(`result.html#${id}`),
      index: sender.tab ? sender.tab.index + 1 : undefined,
      openerTabId: sender.tab ? sender.tab.id : undefined,
    });
    sendResponse({ ok: true });
  })().catch((e) => sendResponse({ ok: false, error: String(e && e.message || e) }));
  return true; // async sendResponse
});

// Keyboard shortcut (Alt+Shift+M by default)
chrome.commands.onCommand.addListener(async (command, tab) => {
  if (command !== 'pick-svg' || !tab || tab.id == null) return;
  try {
    await startPicker(tab.id, 'pick');
  } catch (e) {
    console.warn('Verovio picker cannot run on this page:', e);
  }
});
