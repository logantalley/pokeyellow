// Form <-> options -> randomize() -> download. All logic lives in the modules.

import { randomize } from './randomize.js';
import { makeIps } from './ips.js';
import { encodeSettings, decodeSettings } from './settings.js';

const form = document.getElementById('form');
const status = document.getElementById('status');
const logView = document.getElementById('log');
const settings = document.getElementById('settings');

function readOptions() {
  const opts = { seed: form.elements.seed.value.trim() };
  for (const el of form.elements) {
    const [group, key] = el.name.split('.');
    if (key) (opts[group] ??= {})[key] = el.type === 'checkbox' ? el.checked : el.value;
  }
  if (!opts.seed) opts.seed = Math.random().toString(36).slice(2, 10);
  return opts;
}

function writeOptions(opts) {
  form.elements.seed.value = opts.seed;
  for (const el of form.elements) {
    const [group, key] = el.name.split('.');
    if (!key || opts[group]?.[key] === undefined) continue;
    if (el.type === 'checkbox') el.checked = opts[group][key];
    else el.value = opts[group][key];
  }
}

document.getElementById('apply').addEventListener('click', () => {
  try {
    writeOptions(decodeSettings(settings.value.trim()));
    status.textContent = 'Settings applied.';
  } catch (err) {
    status.textContent = `Error: ${err.message}`;
  }
});

form.addEventListener('submit', async (e) => {
  e.preventDefault();
  const data = new FormData(form);
  const opts = readOptions();
  try {
    status.textContent = 'Randomizing…';
    const [rom, sym] = await Promise.all([data.get('rom').arrayBuffer(), data.get('sym').text()]);
    const { bytes, log } = randomize(rom, sym, opts);
    const code = encodeSettings(opts);
    settings.value = code;
    const name = `pokeyellow_${opts.seed}`;
    download(bytes, `${name}.gbc`, 'application/octet-stream');
    if (data.get('ips')) download(makeIps(new Uint8Array(rom), bytes), `${name}.ips`, 'application/octet-stream');
    const text = `settings ${code}\nseed ${opts.seed}\n${log.join('\n')}\n`;
    download(new TextEncoder().encode(text), `${name}.log.txt`, 'text/plain');
    logView.textContent = text;
    logView.hidden = false;
    status.textContent = `Done: seed ${opts.seed}, ${log.length} changes.`;
  } catch (err) {
    status.textContent = `Error: ${err.message}`;
  }
});

function download(bytes, name, type) {
  const a = document.createElement('a');
  a.href = URL.createObjectURL(new Blob([bytes], { type }));
  a.download = name;
  a.click();
  setTimeout(() => URL.revokeObjectURL(a.href), 1000);
}
