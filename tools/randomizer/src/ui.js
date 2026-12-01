// Form -> options -> randomize() -> download. All logic lives in the modules.

import { randomize } from './randomize.js';

const form = document.getElementById('form');
const status = document.getElementById('status');
const logView = document.getElementById('log');

function readOptions(data) {
  const opts = { seed: data.get('seed').trim(), wild: {}, trainers: {} };
  for (const el of form.elements) {
    const [group, key] = el.name.split('.');
    if (!key) continue;
    opts[group][key] = el.type === 'checkbox' ? el.checked : el.value;
  }
  if (!opts.seed) opts.seed = Math.random().toString(36).slice(2, 10);
  return opts;
}

form.addEventListener('submit', async (e) => {
  e.preventDefault();
  const data = new FormData(form);
  const opts = readOptions(data);
  try {
    status.textContent = 'Randomizing…';
    const [rom, sym] = await Promise.all([data.get('rom').arrayBuffer(), data.get('sym').text()]);
    const { bytes, log } = randomize(rom, sym, opts);
    download(bytes, `pokeyellow_${opts.seed}.gbc`, 'application/octet-stream');
    download(new TextEncoder().encode(`seed ${opts.seed}\n${log.join('\n')}\n`), `pokeyellow_${opts.seed}.log.txt`, 'text/plain');
    logView.textContent = `seed ${opts.seed}\n${log.join('\n')}`;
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
