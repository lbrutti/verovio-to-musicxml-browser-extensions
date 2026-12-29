// Injected into the page. Highlights the SVG under the pointer; a click sends it to the extension.
(() => {
  if (window.__verovioPicker) return;

  const Z = '2147483647';
  const BLUE = '#2563eb';
  const RED = '#dc2626';

  // Outermost <svg> containing el (Verovio nests <svg class="definition-scale"> inside the page svg).
  const outerSvg = (el) => {
    let s = el && el.closest ? el.closest('svg') : null;
    if (!s) return null;
    let p;
    while ((p = s.parentElement && s.parentElement.closest('svg'))) s = p;
    return s;
  };
  const isVerovio = (s) =>
    !!(s.querySelector('g.measure') || /verovio/i.test(s.querySelector('desc')?.textContent || ''));
  const allVerovio = () =>
    [...document.querySelectorAll('svg')].filter((s) => !s.parentElement?.closest('svg') && isVerovio(s));

  const serialize = (svgs) => {
    const xs = new XMLSerializer();
    if (svgs.length === 1) return xs.serializeToString(svgs[0]);
    // several pages → one wrapper document, pages in document order
    return (
      '<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink">' +
      svgs.map((s) => xs.serializeToString(s)).join('') +
      '</svg>'
    );
  };

  const el = (tag, style, text) => {
    const e = document.createElement(tag);
    Object.assign(e.style, style);
    if (text) e.textContent = text;
    return e;
  };
  // Styles common to everything the picker draws, and to the dark message panels.
  const overlay = { position: 'fixed', zIndex: Z, pointerEvents: 'none', font: '13px/1.4 system-ui, sans-serif' };
  const panel = {
    ...overlay, background: '#111827', color: '#fff', padding: '8px 14px', borderRadius: '8px',
    boxShadow: '0 4px 16px rgba(0,0,0,.3)',
  };

  function toast(msg, ms = 3500) {
    const t = el('div', {
      ...panel, right: '16px', bottom: '16px', maxWidth: '360px', padding: '10px 14px',
    }, msg);
    t.dataset.verovioToast = '';
    document.documentElement.appendChild(t);
    setTimeout(() => t.remove(), ms);
  }

  let active = false;
  let current = null;
  let box, label, banner;

  function draw() {
    if (!current || !current.isConnected) { box.style.display = label.style.display = 'none'; return; }
    const r = current.getBoundingClientRect();
    const ok = isVerovio(current);
    const c = ok ? BLUE : RED;
    Object.assign(box.style, {
      display: 'block', left: r.left + 'px', top: r.top + 'px', width: r.width + 'px', height: r.height + 'px',
      borderColor: c, background: ok ? 'rgba(37,99,235,.08)' : 'rgba(220,38,38,.06)',
    });
    label.textContent = ok ? 'Verovio SVG — click to convert' : 'Not a Verovio SVG';
    Object.assign(label.style, {
      display: 'block', background: c,
      left: Math.max(0, r.left) + 'px',
      top: (r.top > 26 ? r.top - 24 : Math.max(0, r.top) + 2) + 'px',
    });
  }

  const block = (e) => { e.preventDefault(); e.stopImmediatePropagation(); };

  function onMove(e) {
    const t = e.composedPath()[0];
    current = outerSvg(t instanceof Element ? t : t && t.parentElement);
    draw();
  }
  function onClick(e) {
    block(e);
    if (!current) return;
    if (!isVerovio(current)) { toast('That SVG was not engraved by Verovio. Pick another one, or press Esc.'); return; }
    finish([current]);
  }
  function onKey(e) {
    if (e.key === 'Escape') { block(e); stop(); toast('Picker cancelled.', 1500); }
  }

  // Window listeners active while picking (all in the capture phase).
  const LISTENERS = {
    mousemove: onMove, click: onClick, keydown: onKey, scroll: draw, resize: draw,
    mousedown: block, mouseup: block, pointerdown: block, pointerup: block, dblclick: block, auxclick: block,
  };
  const eachListener = (method) =>
    Object.entries(LISTENERS).forEach(([type, handler]) => window[method](type, handler, true));

  function start(mode) {
    if (mode === 'all') {
      const svgs = allVerovio();
      if (!svgs.length) { toast('No Verovio SVG found on this page.'); return; }
      finish(svgs);
      return;
    }
    if (active) return;
    active = true;
    box = el('div', {
      ...overlay, border: '2px solid ' + BLUE, borderRadius: '3px', boxSizing: 'border-box', display: 'none',
    });
    label = el('div', {
      ...overlay, color: '#fff', padding: '2px 8px', borderRadius: '4px', display: 'none', whiteSpace: 'nowrap',
    });
    banner = el('div', {
      ...panel, top: '12px', left: '50%', transform: 'translateX(-50%)',
    }, 'Click a Verovio score to convert it to MusicXML · Esc to cancel');
    [box, label, banner].forEach((n) => { n.dataset.verovioPicker = ''; document.documentElement.appendChild(n); });
    document.documentElement.style.setProperty('cursor', 'crosshair', 'important');
    eachListener('addEventListener');
  }

  function stop() {
    if (!active) return;
    active = false;
    current = null;
    eachListener('removeEventListener');
    [box, label, banner].forEach((n) => n && n.remove());
    document.documentElement.style.removeProperty('cursor');
  }

  async function finish(svgs) {
    stop();
    try {
      const res = await chrome.runtime.sendMessage({
        type: 'verovio-svg',
        svg: serialize(svgs),
        pages: svgs.length,
        pageTitle: document.title,
        url: location.href,
      });
      if (!res || !res.ok) throw new Error((res && res.error) || 'no response');
      if (svgs.length > 1) toast(`Converting ${svgs.length} pages…`, 2000);
    } catch (err) {
      toast('Could not hand the SVG to the extension: ' + err.message);
    }
  }

  window.__verovioPicker = { start, stop, count: () => allVerovio().length };
})();
