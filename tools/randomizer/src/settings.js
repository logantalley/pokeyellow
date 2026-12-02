// Settings string: "YR1-" + base64url JSON of the seed and every option that
// differs from the defaults. Unknown keys are rejected so typos don't pass.

import { DEFAULT_OPTIONS } from './randomize.js';

const PREFIX = 'YR1-';

export function encodeSettings(opts) {
  const diff = { seed: opts.seed };
  for (const [group, defaults] of Object.entries(DEFAULT_OPTIONS)) {
    if (group === 'seed') continue;
    for (const [k, v] of Object.entries(defaults))
      if (opts[group]?.[k] !== undefined && opts[group][k] !== v) (diff[group] ??= {})[k] = opts[group][k];
  }
  return PREFIX + btoa(JSON.stringify(diff)).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
}

export function decodeSettings(str) {
  if (!str.startsWith(PREFIX)) throw new Error('not a settings string');
  const b64 = str.slice(PREFIX.length).replace(/-/g, '+').replace(/_/g, '/');
  const diff = JSON.parse(atob(b64));
  const opts = structuredClone(DEFAULT_OPTIONS);
  for (const [group, values] of Object.entries(diff)) {
    if (group === 'seed') { opts.seed = String(values); continue; }
    if (!(group in DEFAULT_OPTIONS)) throw new Error(`unknown setting: ${group}`);
    for (const [k, v] of Object.entries(values)) {
      if (!(k in DEFAULT_OPTIONS[group]) || typeof v !== typeof DEFAULT_OPTIONS[group][k]) throw new Error(`bad setting: ${group}.${k}`);
      opts[group][k] = v;
    }
  }
  return opts;
}
