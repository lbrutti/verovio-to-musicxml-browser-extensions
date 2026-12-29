const $ = (id) => document.getElementById(id);
const id = location.hash.slice(1);
const SEF = chrome.runtime.getURL('svg2musicxml.sef.json');

function setStatus(text, cls = '') {
  $('status').textContent = text;
  $('status').className = cls;
}

function download(name, text, type) {
  const url = URL.createObjectURL(new Blob([text], { type }));
  const a = Object.assign(document.createElement('a'), { href: url, download: name });
  document.body.appendChild(a);
  a.click();
  a.remove();
  setTimeout(() => URL.revokeObjectURL(url), 10000);
}

function enable(buttonId, onclick) {
  Object.assign($(buttonId), { disabled: false, onclick });
}

const safeName = (s) =>
  (s || 'score').replace(/[\\/:*?"<>|\u0000-\u001f]+/g, ' ').replace(/\s+/g, ' ').trim().slice(0, 120) || 'score';

// Input is handed over once through chrome.storage.session, then kept in this tab's
// sessionStorage so a reload of the result tab still works.
async function loadInput() {
  const cached = sessionStorage.getItem('verovio-input');
  if (cached) return JSON.parse(cached);
  if (!id) return null;
  const data = (await chrome.storage.session.get(id))[id];
  if (!data) return null;
  try {
    sessionStorage.setItem('verovio-input', JSON.stringify(data));
    await chrome.storage.session.remove(id);
  } catch {
    // too big for sessionStorage: leave it in session storage (cleared when the browser closes)
  }
  return data;
}

function summarize(xml) {
  const doc = new DOMParser().parseFromString(xml, 'application/xml');
  const parts = doc.querySelectorAll('part');
  const first = parts[0];
  return {
    title: doc.querySelector('work-title')?.textContent?.trim() || '',
    composer: doc.querySelector('creator[type="composer"]')?.textContent?.trim() || '',
    parts: parts.length,
    measures: first ? first.querySelectorAll('measure').length : 0,
    notes: doc.querySelectorAll('note').length,
    harmonies: doc.querySelectorAll('harmony').length,
  };
}

async function main() {
  const data = await loadInput();
  if (!data) {
    $('title').textContent = 'Nothing to convert';
    setStatus('This tab has no picked SVG. Use the extension button on a page with a Verovio score.', 'err');
    return;
  }

  $('source').textContent =
    `From ${data.pageTitle ? `“${data.pageTitle}” — ` : ''}${data.url}` + (data.pages > 1 ? ` · ${data.pages} pages` : '');
  enable('download-svg', () => download(safeName(data.pageTitle) + '.svg', data.svg, 'image/svg+xml'));

  if (!window.SaxonJS) {
    $('title').textContent = 'Setup needed';
    $('setup').hidden = false;
    setStatus('');
    return;
  }

  setStatus('Running the XSLT…');
  await new Promise(requestAnimationFrame); // let the status paint before the transform blocks the thread

  let xml;
  const t0 = performance.now();
  try {
    const res = await SaxonJS.transform(
      { stylesheetLocation: SEF, sourceText: data.svg, destination: 'serialized' },
      'async'
    );
    xml = res.principalResult;
  } catch (e) {
    $('title').textContent = 'Conversion failed';
    setStatus(String((e && (e.message || e.code)) || e), 'err');
    console.error(e);
    return;
  }
  const ms = Math.round(performance.now() - t0);

  const s = summarize(xml);
  const name = safeName(s.title || data.pageTitle) + '.musicxml';
  $('title').textContent = s.title || 'Untitled score';
  document.title = `${s.title || 'Score'} — MusicXML`;
  setStatus(`Converted in ${ms} ms.`, 'ok');

  const stats = [
    s.composer,
    `${s.measures} measure${s.measures === 1 ? '' : 's'}`,
    `${s.parts} part${s.parts === 1 ? '' : 's'}`,
    `${s.notes} notes`,
    s.harmonies && `${s.harmonies} chord symbols`,
  ].filter(Boolean);
  $('stats').replaceChildren(...stats.map((t) => Object.assign(document.createElement('li'), { textContent: t })));
  $('stats').hidden = false;

  $('output').textContent = xml;
  $('output').hidden = false;

  enable('download', () => download(name, xml, 'application/vnd.recordare.musicxml+xml'));
  enable('copy', async () => {
    await navigator.clipboard.writeText(xml);
    $('copy').textContent = 'Copied';
    setTimeout(() => ($('copy').textContent = 'Copy MusicXML'), 1500);
  });
}

main().catch((e) => {
  $('title').textContent = 'Error';
  setStatus(String(e && e.message || e), 'err');
  console.error(e);
});
