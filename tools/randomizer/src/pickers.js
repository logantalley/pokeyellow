// Replacement pickers. "Similar strength" follows Universal Pokemon
// Randomizer ZX: candidates within ±10% of the original's BST, widening by 5%
// per round (up to 3 rounds) until there are at least 3.

export function makePool(species, { noLegendaries = false, type = null } = {}) {
  return species.all.filter(
    (p) => !(noLegendaries && species.isLegendary(p)) && (type === null || p.types.includes(type)),
  );
}

export function pickRandom(rng, pool, { avoid = new Set() } = {}) {
  const free = pool.filter((p) => !avoid.has(p.index));
  return rng.pick(free.length ? free : pool);
}

export function pickSimilarStrength(rng, pool, current, { avoid = new Set() } = {}) {
  const bst = current.bst;
  let min = bst - Math.floor(bst / 10);
  let max = bst + Math.floor(bst / 10);
  const inRange = () => pool.filter((p) => p.bst >= min && p.bst <= max && !avoid.has(p.index));
  let candidates = inRange();
  for (let round = 0; candidates.length === 0 || (candidates.length < 3 && round < 3); round++) {
    min -= Math.floor(bst / 20);
    max += Math.floor(bst / 20);
    candidates = inRange();
    if (min <= 0 && max >= 1000) break;
  }
  return candidates.length ? rng.pick(candidates) : pickRandom(rng, pool, { avoid });
}

// one picker for every mode, so wild and trainer code share the same rules
export function makePicker(rng, { similarStrength }) {
  return (pool, current, opts) =>
    similarStrength ? pickSimilarStrength(rng, pool, current, opts) : pickRandom(rng, pool, opts);
}
