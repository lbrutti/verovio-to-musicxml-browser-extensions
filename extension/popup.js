import { startPicker, countVerovio } from './inject.js';

const $ = (id) => document.getElementById(id);
const [tab] = await chrome.tabs.query({ active: true, currentWindow: true });

let n = 0;
try {
  n = await countVerovio(tab.id);
  $('pick').disabled = false;
  $('all').disabled = n === 0;
  $('all').textContent = n > 1 ? `Convert all ${n} Verovio pages` : 'Convert the Verovio score';
  $('msg').textContent = n ? `${n} Verovio SVG${n > 1 ? 's' : ''} found on this page.` : 'No Verovio SVG found on this page yet.';
} catch {
  $('msg').textContent = 'This page does not allow extensions to run on it.';
}

async function run(mode) {
  try {
    await startPicker(tab.id, mode);
    window.close();
  } catch (e) {
    $('msg').textContent = 'Could not start: ' + e.message;
  }
}
$('pick').addEventListener('click', () => run('pick'));
$('all').addEventListener('click', () => run('all'));
