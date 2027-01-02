import { api, mode } from './client.js';
import { slotLimit, occupiedSlots } from './src/game-engine.js';

const el = id => document.getElementById(id);
// Keep the app frame in the visible viewport when a mobile keyboard opens.
// Only the log scrolls. The header and composer remain in the frame.
let viewportFrame = 0, lastHeight = 0, lastTop = 0;
function syncViewport() {
  const viewport = window.visualViewport;
  const normal = viewport && viewport.scale === 1;
  const height = Math.round(normal ? viewport.height : window.innerHeight);
  const top = normal ? Math.round(viewport.offsetTop) : 0;
  const style = document.documentElement.style;
  if (height !== lastHeight) {
    lastHeight = height; style.setProperty('--visual-height', height + 'px');
  }
  if (top !== lastTop) {
    lastTop = top; style.setProperty('--visual-top', top + 'px');
  }
  if (viewportFrame) return;
  viewportFrame = requestAnimationFrame(() => {
    viewportFrame = 0;
    if (document.activeElement === el('input')) {
      requestAnimationFrame(() => { el('log').scrollTop = el('log').scrollHeight; });
    }
  });
}
window.visualViewport?.addEventListener('resize', syncViewport);
window.visualViewport?.addEventListener('scroll', syncViewport);
window.addEventListener('resize', syncViewport);
el('input').addEventListener('focus', syncViewport);
syncViewport();
const paths = {
  menu: '<path d="M4 7h16M4 12h11M4 17h16"/>',
  plus: '<path d="M12 5v14M5 12h14"/>',
  send: '<path d="m12 19 0-14m-6 6 6-6 6 6"/>',
  close: '<path d="m6 6 12 12M18 6 6 18"/>',
  person: '<circle cx="12" cy="8" r="4"/><path d="M4 21c0-5 3-8 8-8s8 3 8 8"/>',
  bag: '<rect x="5" y="7" width="14" height="14" rx="4"/><path d="M9 7V5a3 3 0 0 1 6 0v2M8 15h8"/>',
  map: '<path d="m3 6 6-3 6 3 6-3v15l-6 3-6-3-6 3zM9 3v15m6-12v15"/>',
  quest: '<rect x="5" y="4" width="14" height="17" rx="2"/><path d="M9 9h6m-6 4h6m-6 4h4"/>',
  shop: '<path d="M3 10h18l-2-6H5zM5 10v11h14V10M9 21v-7h6v7"/>',
  event: '<path d="M5 4h14v16H5zM8 8h8m-8 4h8m-8 4h5"/>',
  actions: '<path d="M9 6h11M9 12h11M9 18h11M4 6h1M4 12h1M4 18h1"/>',
  settings: '<circle cx="12" cy="12" r="3"/><path d="M12 2v3m0 14v3M2 12h3m14 0h3M5 5l2 2m10 10 2 2M19 5l-2 2M7 17l-2 2"/>',
  chat: '<path d="M4 5h16v11H9l-5 4z"/>',
  group: '<circle cx="9" cy="8" r="3"/><path d="M2 20c0-4 3-7 7-7s7 3 7 7m1-15a3 3 0 0 1 0 6m1 3c3 1 4 3 4 6"/>',
};
function icon(name) { return `<svg viewBox="0 0 24 24" aria-hidden="true">${paths[name] || ''}</svg>`; }
for (const [id, name] of Object.entries({ menu: 'menu', plus: 'plus', send: 'send', 'close-side': 'close', 'close-sheet': 'close' })) {
  el(id).innerHTML = icon(name);
}
el('mode').textContent = mode;

const chatKey = 'manalab-dm-chats-v1';
const defaultChannel = () => ({ id: 'dm', name: '城镇 · DM', type: 'dm', messages: [] });
let channels;
try { channels = JSON.parse(localStorage.getItem(chatKey)) || [defaultChannel()]; }
catch { channels = [defaultChannel()]; }
if (!Array.isArray(channels) || !channels.some(c => c.id === 'dm')) channels = [defaultChannel()];
let active = 'dm', state, busy = false, sheetName = '';
const current = () => channels.find(c => c.id === active) || channels[0];
function saveChats() {
  try { localStorage.setItem(chatKey, JSON.stringify(channels)); } catch { /* chat remains in memory */ }
}
function node(tag, text, cls) {
  const n = document.createElement(tag);
  if (text !== undefined) n.textContent = text;
  if (cls) n.className = cls;
  return n;
}
function button(text, fn, cls = 'action-button') {
  const b = node('button', text, cls); b.type = 'button'; b.addEventListener('click', fn); return b;
}
function drawLog() {
  const log = el('log'); log.replaceChildren();
  const channel = current();
  if (!channel.messages.length) appendMessage('system', channel.type === 'dm'
    ? '欢迎来到城镇。点击场景旁的「行动」查看可做的事，或用左下角的 + 打开角色与背包。'
    : '这是本设备上的本地聊天，暂不与其他玩家同步。', false);
  for (const m of channel.messages) appendMessage(m.role, m.text, false);
  el('chat-title').textContent = channel.name;
  el('mode').textContent = channel.name + ' · ' + mode;
  log.scrollTop = log.scrollHeight;
}
function drawStatus() {
  if (!state) return;
  const location = state.town.locations.find(l => l.id === state.town.location);
  el('scene-name').textContent = el('mobile-scene-name').textContent = location?.name || '城镇';
  el('scene-locations').replaceChildren(...state.town.locations.filter(l => l.id !== state.town.location).map(l => {
    const b = button(l.name, () => l.id === state.town.location ? openSheet('map') : perform('前往' + l.name),
      'location-link' + (l.id === state.town.location ? ' current' : ''));
    if (l.id === state.town.location) b.setAttribute('aria-current', 'location');
    return b;
  }));
  el('inspector-character').textContent = `角色 · 等级 ${state.character.level} · ${state.copper} 铜币`;
  const quest = { undiscovered: '未了解', available: '可接取', active: '进行中', investigated: '待交付', completed: '已完成' };
  el('inspector-quest').textContent = `委托 · ${quest[state.town.questStatus] || '未知'}`;
}
function appendMessage(role, text, persist = true) {
  const item = node('div', undefined, 'message ' + role);
  if (role !== 'system') item.append(node('span', role === 'player' ? '你' : '主持人', 'author'));
  item.append(node('div', text, 'bubble'));
  el('log').append(item); el('log').scrollTop = el('log').scrollHeight;
  if (persist) {
    current().messages.push({ role, text });
    current().messages = current().messages.slice(-100); saveChats();
  }
}
function side(open) {
  el('sidebar').hidden = !open;
  el('side-backdrop').hidden = !open || matchMedia('(min-width:761px)').matches;
  el('menu').setAttribute('aria-expanded', String(open));
  if (open) drawChannels();
}
function drawChannels() {
  el('channels').replaceChildren(...channels.map(c => {
    const b = button('', () => { active = c.id; side(false); closePlus(); closeSheet(); drawLog(); }, 'channel' + (c.id === active ? ' active' : ''));
    b.innerHTML = icon(c.type === 'group' ? 'group' : c.type === 'personal' ? 'person' : 'chat');
    b.append(node('span', c.name)); return b;
  }));
}
el('menu').onclick = () => side(el('sidebar').hidden);
el('close-side').onclick = el('side-backdrop').onclick = () => side(false);

const tools = [
  ['person', '角色'], ['bag', '背包'], ['quest', '委托'],
  ['shop', '商店'], ['event', '事件'], ['actions', '行动'], ['settings', '设置'],
];
for (const [name, label] of tools) {
  const b = button('', () => openSheet(name), 'tool');
  const i = node('i'); i.innerHTML = icon(name);
  b.append(i, node('span', label)); el('plus-menu').append(b);
}
function closePlus() {
  el('plus-menu').hidden = true; el('plus').setAttribute('aria-expanded', 'false');
}
el('plus').onclick = () => {
  const open = el('plus-menu').hidden;
  el('plus-menu').hidden = !open; el('plus').setAttribute('aria-expanded', String(open));
};
function closeSheet() { el('sheet-layer').hidden = true; el('sheet').classList.remove('expanded'); sheetName = ''; }
el('close-sheet').onclick = el('sheet-backdrop').onclick = closeSheet;
let dragY = null, dragged = false;
el('handle').addEventListener('pointerdown', e => {
  dragY = e.clientY; dragged = false; el('handle').setPointerCapture(e.pointerId);
});
el('handle').addEventListener('pointerup', e => {
  if (dragY === null) return;
  const dy = e.clientY - dragY; dragY = null;
  if (Math.abs(dy) < 25) return;
  dragged = true;
  if (dy < 0) el('sheet').classList.add('expanded');
  else if (el('sheet').classList.contains('expanded')) el('sheet').classList.remove('expanded');
  else closeSheet();
});
el('handle').onclick = () => {
  if (dragged) { dragged = false; return; }
  el('sheet').classList.toggle('expanded');
};
function sheet(title) {
  closePlus(); side(false);
  el('sheet-title').textContent = title; el('sheet-content').replaceChildren();
  el('sheet-layer').hidden = false;
  return el('sheet-content');
}
function row(parent, text) { parent.append(node('div', text, 'row')); }
function perform(text) {
  if (busy) return;
  closeSheet(); active = 'dm'; drawLog();
  void submitAction(text);
}
function action(parent, text) { parent.append(button(text, () => perform(text))); }
function wallet(copper) {
  return `${Math.floor(copper / 10000)}金币 ${Math.floor(copper / 100) % 100}银币 ${copper % 100}铜币`;
}
function resource(parent, label, value, max) {
  const box = node('div', undefined, 'resource');
  box.append(node('span', label), node('strong', `${value}/${max}`));
  const bar = node('progress'); bar.max = Math.max(1, max); bar.value = value;
  bar.setAttribute('aria-label', label); box.append(bar); parent.append(box);
}
function availableActions(body, state) {
  const t = state.town;
  function group(label, fill) {
    const section = node('section', undefined, 'action-group');
    section.append(node('h3', label));
    fill(section);
    body.append(section);
  }
  const destinations = t.locations.filter(l => l.id !== t.location);
  if (destinations.length) group('移动', section => {
    for (const l of destinations) action(section, '前往' + l.name);
  });
  group('观察', section => {
    action(section, '观察周围');
    if (state.character.spirit >= 2) action(section, '进行观察判定');
  });
  if (t.location === t.npc.location) group('交谈', section => action(section, '与' + t.npc.name + '交谈'));
  if (t.location === 'shop') group('交易', section =>
    section.append(button('查看商店', () => openSheet('shop'))));
  if (t.location === 'guild') {
    if (['undiscovered', 'available', 'investigated'].includes(t.questStatus)) group('委托', section => {
      if (t.questStatus === 'undiscovered') action(section, '了解委托');
      if (t.questStatus === 'available') action(section, '接受委托');
      if (t.questStatus === 'investigated') action(section, '交付委托');
    });
  }
  if (t.location === 'ruins' && t.questStatus === 'active')
    group('调查', section => action(section, '调查石碑'));
}
function openSheet(name) {
  sheetName = name;
  const label = tools.find(t => t[0] === name)?.[1] || '聊天';
  const body = sheet(label);
  if (name === 'new') { createChannel(body); return; }
  if (!state) { body.append(node('p', '正在加载游戏状态。')); return; }
  const c = state.character, t = state.town;
  if (name === 'actions') {
    availableActions(body, state);
  } else if (name === 'person') {
    row(body, `等级 ${c.level}`);
    const resources = node('div', undefined, 'two-column');
    resource(resources, '体力', c.stamina, c.staminaMax);
    resource(resources, '精神', c.spirit, c.spiritMax); body.append(resources);
    body.append(node('h3', '属性'));
    const attrs = node('div', undefined, 'two-column attributes');
    for (const [k, v] of Object.entries(c.attributes)) {
      const entry = node('div'); entry.append(node('span', k), node('strong', String(v))); attrs.append(entry);
    }
    body.append(attrs, node('h3', '天赋点'));
    const talents = node('div', undefined, 'two-column attributes');
    for (const k of Object.keys(c.attributes)) {
      const entry = node('div');
      entry.append(node('span', k), node('strong', String(c.talents?.[k] ?? 0))); talents.append(entry);
    }
    body.append(talents, node('p', '当前已分配点数。总量、分配限制与成长倍率待设定。', 'hint'),
      node('h3', '钱包')); row(body, wallet(state.copper));
  } else if (name === 'bag') {
    row(body, `已用 ${occupiedSlots(state.inventory)} / ${state.capacity} 格`);
    const grid = node('div', undefined, 'inventory-grid');
    let count = 0;
    for (const i of state.inventory) {
      for (let remaining = i.quantity; remaining > 0; remaining -= slotLimit(i.id)) {
        const cell = node('div', undefined, 'inventory-cell');
        cell.append(node('span', i.name), node('small', `× ${Math.min(remaining, slotLimit(i.id))}`));
        grid.append(cell); count++;
      }
    }
    for (; count < state.capacity; count++) grid.append(node('div', '空格', 'inventory-cell empty'));
    body.append(grid);
  } else if (name === 'map') {
    row(body, '当前位置 · ' + t.locations.find(l => l.id === t.location).name);
    for (const l of t.locations.filter(l => l.id !== t.location)) action(body, '前往' + l.name);
  } else if (name === 'quest') {
    const labels = { available: '可接受', active: '进行中', investigated: '待交付', completed: '已完成' };
    row(body, t.questStatus === 'undiscovered' ? '尚未了解委托。可前往冒险者协会查看公告。'
      : `${t.quest.name} · ${labels[t.questStatus]}`);
  } else if (name === 'shop') {
    if (t.location !== 'shop') {
      row(body, '请先前往商店。'); body.append(button('查看行动', () => openSheet('actions'))); return;
    }
    for (const g of state.goods) row(body, `${g.name} · ${g.buyPrice} 铜币 · 库存 ${g.stock}`);
    const select = node('select'), qty = node('input');
    for (const g of state.goods) { const option = node('option', g.name); option.value = g.name; select.append(option); }
    qty.type = 'number'; qty.min = '1'; qty.max = '99'; qty.value = '1';
    const itemLabel = node('label', '物品'), qtyLabel = node('label', '数量');
    itemLabel.append(select); qtyLabel.append(qty); body.append(itemLabel, qtyLabel);
    const quote = node('div', undefined, 'row');
    const buy = button('购买', () => {
      const n = Number(qty.value);
      if (Number.isInteger(n) && n > 0 && n <= 99) perform(`我想买 ${n} 个${select.value}`);
    }, 'primary');
    function updateQuote() {
      const g = state.goods.find(item => item.name === select.value), n = Number(qty.value);
      const valid = g && Number.isInteger(n) && n > 0 && n <= 99;
      const total = valid ? g.buyPrice * n : 0;
      quote.textContent = `总价 ${wallet(total)} · 余额 ${wallet(state.copper)}`;
      buy.disabled = !valid || n > g.stock || total > state.copper;
    }
    select.onchange = qty.oninput = updateQuote; updateQuote(); body.append(quote, buy);
  } else if (name === 'event') {
    if (!state.events.length) row(body, '暂无事件。');
    for (const e of [...state.events].reverse()) row(body, `#${e.id} · ${eventLabel(e)}`);
  } else if (name === 'settings') {
    row(body, mode);
    if (api.reset) body.append(button('重新开始试玩', async () => {
      if (!confirm('清除本设备的试玩进度和聊天记录？')) return;
      try {
        state = await api.reset(); channels = [defaultChannel()]; active = 'dm'; saveChats(); closeSheet(); drawLog(); drawStatus();
      } catch (error) { row(body, error.message); }
    }));
  }
}
function eventLabel(e) {
  const p = e.payload;
  return ({ item_purchased: `购入 ${p.name} × ${p.quantity}`, traveled: `前往${p.location}`,
    npc_talked: `与${p.name}交谈`, quest_accepted: `接受${p.name}`, clue_found: `调查${p.target}`,
    quest_completed: `完成${p.name}`, quests_discovered: `了解委托「${p.name}」`,
    action_checked: `观察判定${p.success ? '成功' : '失败'}` })[e.type] || e.type;
}
function createChannel(body) {
  body.append(node('p', '创建本地记录。小队同步功能将在后续版本接入。'));
  const label = node('label', '聊天名称'), name = node('input');
  name.maxLength = 30; name.placeholder = '例如：个人笔记'; label.append(name);
  const typeLabel = node('label', '类型'), type = node('select');
  for (const [value, text] of [['personal', '个人'], ['group', '小队']]) {
    const option = node('option', text); option.value = value; type.append(option);
  }
  typeLabel.append(type); body.append(label, typeLabel);
  body.append(button('创建聊天', () => {
    if (!name.value.trim()) { name.focus(); return; }
    const id = 'local-' + Date.now() + '-' + Math.random().toString(36).slice(2, 7);
    channels.push({ id, name: name.value.trim(), type: type.value, messages: [] });
    active = id; saveChats(); closeSheet(); drawLog();
  }, 'primary'));
}
el('new-channel').onclick = () => { sheetName = 'new'; createChannel(sheet('新建聊天')); };
el('desktop-actions').onclick = el('mobile-actions').onclick = () => openSheet('actions');
el('scene-card').onclick = () => openSheet('actions');
el('inspector-character').onclick = () => openSheet('person');
el('inspector-quest').onclick = () => openSheet('quest');
el('inspector-bag').onclick = () => openSheet('bag');
function resizeInput() {
  const input = el('input'); input.style.height = 'auto'; input.style.height = Math.min(input.scrollHeight, 140) + 'px';
}
el('input').addEventListener('input', resizeInput);
el('input').addEventListener('keydown', e => {
  if (e.key === 'Enter' && !e.shiftKey && !e.isComposing && !matchMedia('(pointer:coarse)').matches) {
    e.preventDefault(); el('form').requestSubmit();
  }
});
el('form').addEventListener('submit', async e => {
  e.preventDefault();
  const text = el('input').value.trim();
  if (!text || busy) return;
  el('input').value = ''; resizeInput();
  await submitAction(text);
});
async function submitAction(text) {
  if (busy) return;
  busy = true; el('send').disabled = true; closePlus();
  const channelId = active;
  appendMessage('player', text);
  try {
    if (channelId === 'dm') {
      const data = await api.act(text); state = data.state; drawStatus();
      if (active === channelId) { appendMessage('dm', data.narration); if (data.narrationWarning) appendMessage('system', data.narrationWarning); }
      else { const ch = channels.find(c => c.id === channelId); ch.messages.push({ role: 'dm', text: data.narration }); saveChats(); }
    }
  } catch (error) { if (active === channelId) appendMessage('system', error.message); }
  finally { busy = false; el('send').disabled = false; }
}
document.addEventListener('keydown', e => {
  if (e.key === 'Escape') { closeSheet(); closePlus(); side(false); }
});
document.addEventListener('click', e => {
  if (!el('plus-menu').hidden && !e.target.closest('.compose-area')) closePlus();
});
drawLog();
api.state().then(s => { state = s; drawStatus(); }).catch(error => appendMessage('system', error.message));
