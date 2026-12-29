// Shared by the popup and the background script.

// Injects picker.js (a no-op if it is already there) and calls one of its methods in the page.
async function callPicker(tabId, method, ...args) {
  await chrome.scripting.executeScript({ target: { tabId }, files: ['picker.js'] });
  const [res] = await chrome.scripting.executeScript({
    target: { tabId },
    func: (m, a) => window.__verovioPicker[m](...a),
    args: [method, args],
  });
  return res?.result;
}

export const startPicker = (tabId, mode) => callPicker(tabId, 'start', mode);
export const countVerovio = async (tabId) => (await callPicker(tabId, 'count')) ?? 0;
