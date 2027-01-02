// Uniform inclusive integer sampling in both browsers and Node.
function randomInteger(lo, hi) {
  const range = hi - lo + 1;
  if (!Number.isSafeInteger(range) || range < 1 || range > 0x100000000) throw new Error('随机区间无效');
  const ceiling = Math.floor(0x100000000 / range) * range;
  const buffer = new Uint32Array(1);
  do { globalThis.crypto.getRandomValues(buffer); } while (buffer[0] >= ceiling);
  return lo + buffer[0] % range;
}

// Contract section 7 demo values. These are provisional balance parameters.
export const demoRules = Object.freeze({
  attributes: ['力量', '敏捷', '体质', '智力', '感知', '意志', '创造力', '魅力'],
  weights: {
    melee: { 力量: 0.7, 敏捷: 0.3 }, ranged: { 力量: 0.2, 敏捷: 0.8 },
    observe: { 感知: 0.8, 敏捷: 0.2 }, cast: { 智力: 0.7, 感知: 0.3 },
    negotiate: { 魅力: 0.6, 感知: 0.4 },
  },
  difficulty: { easy: 7, normal: 10, hard: 13 },
});

export function createCharacter() {
  const attributes = Object.fromEntries(demoRules.attributes.map(k => [k, 10]));
  const potential = Object.fromEntries(demoRules.attributes.map(k => [k, 100]));
  const talents = Object.fromEntries(demoRules.attributes.map(k => [k, 0]));
  const s = 10 + 5 * attributes.体质, m = 10 + 5 * attributes.意志;
  return { attributes, potential, talents, stamina: s, staminaMax: s, spirit: m, spiritMax: m, weapons: {}, skills: {} };
}

// Existing saves have no talent allocation. The total budget and multipliers remain undecided.
export function withCharacterTalents(character) {
  const talents = Object.fromEntries(demoRules.attributes.map(k => [k, character.talents?.[k] ?? 0]));
  return { ...character, talents };
}

export function level(character) {
  return Math.max(1, Math.floor(demoRules.attributes.reduce((sum, k) => sum + character.attributes[k], 0) / 8));
}

function proficiency(value) {
  if (!Number.isFinite(value) || value < 0 || value > 100) throw new Error('熟练度必须在 0..100 内');
  return value;
}

export function resolveCheck(character, action, {
  dc = demoRules.difficulty.normal, weaponProficiency, skillProficiency = 0,
  outcome = 'uncertain', random = randomInteger, weights = demoRules.weights,
} = {}) {
  if (!Number.isFinite(dc)) throw new Error('无效难度');
  if (!['certain', 'impossible', 'uncertain'].includes(outcome)) throw new Error('无效判定类型');
  const w = weights[action];
  if (!w || !Object.keys(w).length) throw new Error('缺少行动权重配置');
  let score = 0;
  for (const [attribute, weight] of Object.entries(w)) {
    if (!demoRules.attributes.includes(attribute) || !Number.isFinite(weight) ||
        !Number.isFinite(character.attributes[attribute])) throw new Error('无效属性或权重');
    score += weight * character.attributes[attribute];
  }
  const skill = proficiency(skillProficiency);
  if (outcome !== 'uncertain') return { success: outcome === 'certain', rolled: false, outcome };
  let lo = Math.max(0, Math.floor(0.6 * score));
  let hi = Math.max(lo, Math.floor(1.4 * score));
  if (weaponProficiency !== undefined) {
    const weapon = proficiency(weaponProficiency);
    lo += Math.floor(4 * Math.sqrt(weapon / 100));
    hi += Math.floor(2 * Math.max(0, weapon - 80) / 20);
    lo = Math.min(lo, hi);
  }
  const roll = random(lo, hi);
  if (!Number.isInteger(roll) || roll < lo || roll > hi) throw new Error('随机结果超出区间');
  const result = roll + Math.floor(2 * skill / 100);
  return { success: result >= dc, rolled: true, lo, hi, roll, result, dc, margin: result - dc };
}

export function spendResource(character, resource, amount, skillProficiency = 0) {
  if (!['stamina', 'spirit'].includes(resource) || !Number.isFinite(amount) || amount < 0) throw new Error('无效资源消耗');
  const cost = Math.ceil(amount * (1 - 0.2 * proficiency(skillProficiency) / 100) * 10 - 1e-9) / 10;
  if (character[resource] < cost) return { ok: false, cost };
  character[resource] = Math.round((character[resource] - cost) * 10) / 10;
  return { ok: true, cost };
}

export function recover(character, seconds, resting = false) {
  if (!Number.isFinite(seconds) || seconds < 0) throw new Error('无效时间');
  const baseS = 10 + 5 * character.attributes.体质, baseM = 10 + 5 * character.attributes.意志;
  const factor = resting ? 2 : 1;
  character.stamina = Math.min(character.staminaMax, character.stamina + 0.2 * seconds * factor * character.staminaMax / baseS);
  character.spirit = Math.min(character.spiritMax, character.spirit + 0.1 * seconds * factor * character.spiritMax / baseM);
  return character;
}

export function applyInjury(character, impact) {
  if (!Number.isFinite(impact) || impact < 0) throw new Error('无效冲击');
  if (impact === 0) return character;
  character.staminaMax = Math.max(0, character.staminaMax - 12 - 2 * impact);
  character.spiritMax = Math.max(0, character.spiritMax - 6 - impact);
  character.stamina = Math.min(character.stamina, character.staminaMax);
  character.spirit = Math.min(character.spirit, character.spiritMax);
  return character;
}

export const incapacitated = c => c.staminaMax === 0 && c.spiritMax === 0;
