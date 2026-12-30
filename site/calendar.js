'use strict';

// Local civil dates keep the preview on the visitor's day, even near midnight.
const el = id => document.getElementById(id);
const dateKey = d => d.getFullYear() * 10000 + (d.getMonth() + 1) * 100 + d.getDate();
const at = (d, delta) => new Date(d.getFullYear(), d.getMonth(), d.getDate() + delta);
const now = at(new Date(), 0);
const today = dateKey(now);
const weekdays = '日一二三四五六';
const monthDay = d => (d.getMonth() + 1) + '月' + d.getDate() + '日';
const labelMonth = d => d.getFullYear() + '年' + (d.getMonth() + 1) + '月';
const palette = ['#2888ff', '#a359ea', '#1cbb7c', '#f99a35'];
const agenda = new Map([
  [today, [
    ['设计周会', '10:00', '11:00', 0, true],
    ['阅读时间', '14:00', '15:00', 1, false],
    ['夜间慢跑', '19:00', '20:00', 2, true]
  ]],
  [dateKey(at(now, -2)), [['看展', '14:30', '16:00', 1, false]]],
  [dateKey(at(now, -6)), [['项目复盘', '15:30', '16:30', 0, false]]],
  [dateKey(at(now, -13)), [['朋友聚餐', '18:30', '20:00', 3, true]]],
  [dateKey(at(now, 2)), [['咖啡时间', '15:00', '16:00', 3, false]]],
  [dateKey(at(now, 5)), [['摄影散步', '08:00', '09:30', 2, false]]],
  [dateKey(at(now, 11)), [['读书会', '10:00', '12:00', 1, true]]]
]);
let chosen = now;
const lunarNames = '初一 初二 初三 初四 初五 初六 初七 初八 初九 初十 十一 十二 十三 十四 十五 十六 十七 十八 十九 二十 廿一 廿二 廿三 廿四 廿五 廿六 廿七 廿八 廿九 三十'.split(' ');
const lunar = new Intl.DateTimeFormat('zh-CN-u-ca-chinese', {month:'long', day:'numeric'});
const lunarCache = new Map();
function lunarFor(d) {
  if (!el('lunar').checked || lunar.resolvedOptions().calendar !== 'chinese') return ['', ''];
  const key = dateKey(d);
  if (!lunarCache.has(key)) {
    const parts = lunar.formatToParts(d);
    const month = parts.find(p => p.type === 'month').value.replace('十一月','冬月').replace('十二月','腊月');
    const day = Number(parts.find(p => p.type === 'day').value);
    lunarCache.set(key, [day === 1 ? month : lunarNames[day-1], month + lunarNames[day-1]]);
  }
  return lunarCache.get(key);
}
const element = (tag, name, text) => {
  const n = document.createElement(tag);
  n.className = name;
  if (text !== undefined) n.textContent = text;
  return n;
};
function renderGrid() {
  const year = chosen.getFullYear(), month = chosen.getMonth();
  const first = new Date(year, month, 1);
  const offset = (first.getDay() + 6) % 7;
  const cells = offset + new Date(year, month + 1, 0).getDate() > 35 ? 42 : 35;
  el('month').textContent = labelMonth(chosen);
  el('prev').disabled = year === 1901 && month === 0;
  el('nextMonth').disabled = year === 2099 && month === 11;
  el('days').replaceChildren();
  for (let i = 0; i < cells; i++) {
    const d = at(first, i - offset);
    const key = dateKey(d);
    const [holiday, term, mark] = specialDays[key] || [];
    const note = holiday || term || lunarFor(d)[0];
    const btn = element('button','day');
    btn.disabled = d.getFullYear() < 1901 || d.getFullYear() > 2099;
    btn.classList.toggle('outside', d.getMonth() !== month);
    btn.classList.toggle('current', key === today);
    btn.setAttribute('aria-pressed', key === dateKey(chosen));
    const events = agenda.get(key) || [];
    btn.setAttribute('aria-label', [monthDay(d),note,mark,events.length+'项示例日程'].filter(Boolean).join(' '));
    btn.append(element('b','',d.getDate()),element('small',holiday ? 'holiday' : term ? 'term' : '',note));
    if (mark) btn.append(element('span','mark',mark));
    const pips = element('span','pips');
    for (const item of events.slice(0,3)) {
      const dot = element('i','');
      dot.style.setProperty('--dot', palette[item[3]]);
      pips.append(dot);
    }
    btn.append(pips);
    btn.onclick = e => {
      choose(d);
      if (!e.detail) el('days').querySelector('[aria-pressed=true]').focus({preventScroll:true});
    };
    el('days').append(btn);
  }
}
function renderEvents() {
  const key = dateKey(chosen);
  el('selected').textContent = key === today ? '今天' : monthDay(chosen);
  const text = lunarFor(chosen)[1];
  el('caption').textContent = '周' + weekdays[chosen.getDay()] + (text ? ' · 农历' + text : '');
  const list = el('events');
  list.replaceChildren();
  const rows = agenda.get(key) || [];
  const [holiday,term,mark] = specialDays[key] || [];
  if ((holiday || term || mark) && rows.length < 3) {
    const notes = {冬至:'北半球白昼最短，民间有吃饺子、汤圆的习俗。',夏至:'北半球白昼最长，民间有吃夏至面的习俗。',春节:'正月初一，迎春拜年。',中秋节:'八月十五，赏月团圆。'};
    list.append(element('p','note',[holiday,term,mark === '休' ? '放假' : mark ? '补班' : '',notes[holiday || term]].filter(Boolean).join(' · ')));
  }
  if (!rows.length) {
    const btn = element('button','empty','暂无日程，点击添加示例');
    btn.onclick = edit;
    list.append(btn);
  }
  for (const [name, start, end, color, alarm] of rows) {
    const row = element('div','event');
    row.style.setProperty('--dot',palette[color]);
    row.append(element('span','name',el('privacy').checked ? '已安排' : name));
    if (alarm) row.insertAdjacentHTML('beforeend','<svg aria-hidden="true"><use href="#bell"/></svg>');
    row.append(element('time','',start + ' – ' + end));
    list.append(row);
  }
  list.scrollTop = 0;
}
function choose(d) {
  chosen = d;
  renderGrid();
  renderEvents();
}
function edit() {
  el('demoDate').textContent = labelMonth(chosen) + chosen.getDate() + '日';
  el('entry').reset();
  el('editor').showModal();
}
el('entry').onsubmit = e => {
  e.preventDefault();
  const form = new FormData(e.currentTarget);
  const title = form.get('title').trim(), time = form.get('time');
  if (!title) return e.currentTarget.elements.title.focus();
  const [hh,mm] = time.split(':').map(Number);
  const end = hh === 23 ? '24:00' : String(hh + 1).padStart(2,'0') + ':' + String(mm).padStart(2,'0');
  const item = [title,time,end,3,false];
  const key = dateKey(chosen);
  const items = [...(agenda.get(key) || []),item].sort((a,b) => a[1].localeCompare(b[1]));
  agenda.set(key,items);
  el('editor').close();
  choose(chosen);
  const row = el('events').querySelectorAll('.event')[items.indexOf(item)];
  el('events').scrollTop = Math.max(0,row.offsetTop + row.offsetHeight - el('events').offsetTop - el('events').clientHeight);
};
el('add').onclick = edit;
el('cancel').onclick = () => el('editor').close();
el('prev').onclick = () => choose(new Date(chosen.getFullYear(),chosen.getMonth()-1,1));
el('nextMonth').onclick = () => choose(new Date(chosen.getFullYear(),chosen.getMonth()+1,1));
el('today').onclick = () => choose(now);
el('lunar').onchange = () => choose(chosen);
el('privacy').onchange = renderEvents;
el('opacity').oninput = e => el('preview').style.setProperty('--alpha',e.target.value/100);
el('menuDate').textContent = monthDay(now) + '  周' + weekdays[now.getDay()];
function preview(mini){
  el('preview').classList.toggle('mini',mini);
  document.querySelector('.mockbar').hidden = !mini;
  el('desktop').setAttribute('aria-pressed',!mini);
  el('menubar').setAttribute('aria-pressed',mini);
}
el('desktop').onclick = () => preview(false);
el('menubar').onclick = () => preview(true);
function toggle(btn, panel, state) {
  el(btn).setAttribute('aria-expanded',String(state));
  if (panel === 'links') el(panel).classList.toggle('open',state);
  else el(panel).hidden = !state;
}
for (const [btn,panel] of [['menu','links'],['settings','preferences']]) {
  el(btn).onclick = () => toggle(btn,panel,el(btn).getAttribute('aria-expanded') !== 'true');
  document.addEventListener('click',e => {
    if (!el(btn).contains(e.target) && (!el(panel).contains(e.target) || panel === 'links')) toggle(btn,panel,false);
  });
  document.addEventListener('keydown',e => {
    if (e.key === 'Escape' && el(btn).getAttribute('aria-expanded') === 'true') {
      toggle(btn,panel,false);
      el(btn).focus();
    }
  });
}
el('theme').onclick = () => {
  const dark = document.documentElement.classList.toggle('dark');
  el('theme').querySelector('use').setAttribute('href',dark?'#sun':'#moon');
  el('theme').setAttribute('aria-label',dark?'切换为浅色模式':'切换为深色模式');
  document.querySelector('meta[name=theme-color]').content=dark?'#18223e':'#c3d6ee';
};
choose(now);
