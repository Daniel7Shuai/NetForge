// The server workshop: build a server on the workbench, install its operating system, and pick what
// it hosts. The rules and the numbers are the server's (src/Servers.php); this file shows them, and
// greys out what won't fit before you try it.
import { api } from './api.js';
import { drawIcon } from './game/art.js';
import { fmt, rate } from './money.js';
import { $, esc } from './util.js';

const reduceMotion = matchMedia('(prefers-reduced-motion: reduce)').matches;
const KINDS = [['chassis', 'Cases'], ['board', 'Boards'], ['cpu', 'CPUs'], ['ram', 'Memory'], ['drive', 'Drives'], ['gpu', 'GPUs']];
const EMPTY = { cpu: 'CPU', ram: 'RAM', m2: 'M.2', gpu: 'GPU', drive: 'Drive bay' };
const APP_ICON = { web: 'ti-world', db: 'ti-database', storage: 'ti-cloud', game: 'ti-device-gamepad-2', ai: 'ti-brain' };

/** A part's numbers, short. */
function specLine(p) {
  const x = p.spec;
  switch (p.kind) {
    case 'chassis': return `${x.u}U · ${x.bays} bays · ${x.gpu} ${x.u > 1 ? 'GPU' : 'slim GPU'}`;
    case 'board': return `${x.socket} · ${x.ddr} · ${x.ram} RAM · ${x.m2} M.2${x.u > 1 ? ` · ${x.u}U+` : ''}`;
    case 'cpu': return `${x.socket} · ${x.cores} cores · load ${x.load}`;
    case 'ram': return x.ddr;
    case 'drive': return x.type === 'nvme' ? 'M.2 slot, fastest' : x.type === 'ssd' ? 'drive bay, fast' : 'drive bay, slow';
    default: return `GPU power ${x.ai}${x.u > 1 ? ` · ${x.u}U+` : ' · any case'}`;
  }
}
/** Which slots a part goes in: NVMe drives plug into the board, not a bay. */
const slotKind = (p) => (p.kind === 'drive' && p.spec.type === 'nvme' ? 'm2' : p.kind);

/** Why a part can't go in this server now, or null. Mirrors Servers::fitProblem in PHP. */
function fitProblem(parts, b, code) {
  const p = parts[code], x = p.spec;
  const board = parts[b.parts.board]?.spec;
  const u = parts[b.chassis].spec.u;
  const full = (kind) => !b.parts[kind].includes(null);
  const tooBig = (x.u || 1) > u ? `Too big for a ${u}U case: it needs ${x.u}U or more.` : null;
  if (['cpu', 'ram', 'gpu'].includes(p.kind) && !board) return 'Fit the motherboard first.';
  switch (p.kind) {
    case 'board': return board ? 'There’s already a motherboard in it.' : tooBig;
    case 'cpu': return b.parts.cpu ? 'There’s already a CPU in it.' : x.socket !== board.socket ? `Wrong socket: this is ${x.socket}, the board takes ${board.socket}.` : null;
    case 'ram': return x.ddr !== board.ddr ? `This board takes ${board.ddr}, not ${x.ddr}.` : full('ram') ? 'Every RAM slot is full.' : null;
    case 'drive':
      if (x.type !== 'nvme') return full('drive') ? 'Every drive bay is full.' : null;
      return !board ? 'Fit the motherboard first: NVMe plugs into its M.2 slot.' : full('m2') ? 'Every M.2 slot is full.' : null;
    case 'gpu': return tooBig || (full('gpu') ? 'Every GPU slot is full.' : null);
    default: return 'Start a new server with this case.';
  }
}

export function mountWorkshop(store) {
  const panel = $('workshop'), view = $('workshop-view'), list = $('workshop-servers');
  let tab = 'bench';      // bench | os | servers
  let sel = null;         // the server looked at in the OS and Servers tabs
  let kind = 'chassis';   // the parts shown on the workbench
  let held = null;        // the part in hand
  let picked = null;      // "ram:1": a filled slot clicked, to take out
  let onlyFits = true;    // hide shop parts that don't fit
  let confirm = null;     // an action waiting for a second click
  let renaming = false;
  let installing = null;  // {build, timer}: the operating system going on
  let lastHtml = '', lastList = '';

  const W = () => store.state.workshop || { builds: [], parts: {}, systems: [] };
  const builds = () => W().builds;
  const onBench = () => builds().find((b) => b.onBench) || null;
  const current = () => builds().find((b) => b.id === sel) || onBench() || builds()[0] || null;
  const own = (code) => store.state.inventory.find((i) => i.code === code)?.quantity || 0;

  /* ---------- opening and closing ---------- */
  store.openWorkshop = (which = null, buildId = null) => {
    if (store.state.learnOpen) { store.log('warn', 'Finish or quit the questions in Learn first.'); return; }
    if (store.state.attackOpen) return;
    window.dispatchEvent(new CustomEvent('nf:open-workshop'));
    if (store.state.rackView) store.closeRack();
    if (which) tab = which;
    if (buildId) sel = buildId;
    if (tab === 'bench') kind = wanted();
    panel.hidden = false;
    lastHtml = lastList = '';
    store.set({ workshopOpen: true, uiFocus: true, selectedItem: null, picker: null, rackMenu: null, cableDraft: null, tool: 'select' });
    $('workshop-close').focus();
  };
  function close() {
    if (panel.hidden) return;
    finishInstall(); // closing doesn't undo it: show the result straight away
    panel.hidden = true;
    held = picked = confirm = null;
    renaming = false;
    store.set({ workshopOpen: false, uiFocus: !!(store.state.learnOpen || store.state.socialOpen || store.state.staffOpen) });
  }
  store.closeWorkshop = close;
  $('workshop-close').addEventListener('click', close);
  document.querySelectorAll('[data-open-workshop]').forEach((b) => b.addEventListener('click', () => (panel.hidden ? store.openWorkshop() : close())));
  ['nf:open-learn', 'nf:open-social', 'nf:open-staff'].forEach((ev) => window.addEventListener(ev, close));
  addEventListener('keydown', (e) => {
    if (panel.hidden || store.state.attackOpen || store.state.termOpen) return;
    const typing = e.target instanceof Element && e.target.closest('input, select');
    if (e.key === 'Escape') {
      e.preventDefault();
      if (renaming || held || picked || confirm) { renaming = false; held = picked = confirm = null; redraw(); } else close();
    } else if (e.key.toLowerCase() === 'n' && !typing && !e.ctrlKey && !e.metaKey && !e.altKey) close();
  });
  $('workshop-tabs').addEventListener('click', (e) => {
    const b = e.target.closest('[data-tab-workshop]');
    if (b) go(b.dataset.tabWorkshop);
  });

  function go(t, id = null) {
    if (installing && t !== 'os') finishInstall();
    tab = t;
    if (id) sel = id;
    held = picked = confirm = null;
    renaming = false;
    if (t === 'bench') kind = wanted();
    redraw();
  }
  /** The kind of part the server on the bench needs next, so its tab opens by itself. */
  function wanted() {
    const b = onBench();
    if (!b) return 'chassis';
    if (!b.parts.board) return 'board';
    if (!b.parts.cpu) return 'cpu';
    if (!b.stats.gb) return 'ram';
    if (!b.stats.drives) return 'drive';
    return ['chassis', 'board', 'cpu'].includes(kind) ? 'ram' : kind;
  }

  /** Runs a workshop action on the server. */
  const call = (action, body, after) => store.busyCall(async () => {
    const res = await api.build(action, body);
    store.applyServerState(res.state);
    if (res.message && action !== 'host') store.log('ok', res.message); // hosting is in the server's own log already
    if (res.objectiveDone) store.set({ lastEvent: { type: 'objective', at: Date.now() } });
    after?.(res);
    redraw();
  });

  /* ---------- clicks ---------- */
  list.addEventListener('click', (e) => {
    const b = e.target.closest('[data-build]');
    if (!b) return;
    const id = Number(b.dataset.build);
    if (tab === 'bench') { // on the workbench tab, picking a server puts it on the bench (a racked one can't be)
      const it = builds().find((x) => x.id === id);
      if (it.onBench) return;
      if (it.deviceId) go('servers', id); else call('bench', { build: id, on: true }, () => { sel = id; go('bench'); });
      return;
    }
    go(tab, id);
  });

  view.addEventListener('contextmenu', (e) => {
    const slot = e.target.closest('[data-slot]');
    if (!slot) return;
    e.preventDefault();
    if (slot.dataset.full) takeOut(slot.dataset.slot);
  });
  function takeOut(key) {
    const [k, i] = key.split(':'), b = onBench();
    if (!b) return;
    if (b.boot === key && confirm !== `take:${key}`) { picked = key; confirm = `take:${key}`; redraw(); return; } // the system goes with it: ask
    call('take', { build: b.id, kind: k, slot: Number(i) }, () => { picked = confirm = null; });
  }

  view.addEventListener('click', (e) => {
    const el = e.target.closest('[data-kind], [data-hold], [data-slot], [data-buy], [data-act], [data-os], [data-app], [data-step]');
    if (!el || installing) return;
    if (el.getAttribute('aria-disabled') === 'true') { if (el.dataset.tip) store.log('warn', el.dataset.tip); return; }
    const d = el.dataset, b = tab === 'bench' ? onBench() : current();
    if (d.kind) { kind = d.kind; held = picked = confirm = null; redraw(); return; }
    if (d.buy) {
      const row = store.state.shop.find((r) => r.id === Number(d.buy)), before = own(row.code);
      store.buy(row.id).then(() => {
        if (own(row.code) <= before || !row.partKind) return;
        if (b && row.partKind !== 'chassis' && !fitProblem(W().parts, b, row.code)) held = row.code; // bought to fit: it's in your hand
        redraw();
      });
      return;
    }
    if (d.hold) {
      const p = W().parts[d.hold];
      if (p.kind === 'chassis') { call('start', { item: d.hold }, (r) => { sel = r.build; held = null; kind = wanted(); }); return; }
      held = held === d.hold ? null : d.hold;
      picked = confirm = null;
      redraw();
      return;
    }
    if (d.slot) {
      const [k, i] = d.slot.split(':');
      if (d.full) { picked = picked === d.slot ? null : d.slot; held = confirm = null; redraw(); return; }
      if (!held) { kind = k === 'm2' ? 'drive' : k; redraw(); return; } // an empty slot: show what goes in it
      const code = held;
      call('fit', { build: b.id, item: code, slot: Number(i) }, () => {
        const now = onBench();
        if (own(code) < 1 || fitProblem(W().parts, now, code)) { held = null; kind = wanted(); }
      });
      return;
    }
    if (d.os) { install(b, d.os); return; }
    if (d.app) { call('host', { build: b.id, app: d.app }); return; }
    if (d.step) { step(d.step, b); return; }
    act(d.act, b);
  });

  function act(a, b) {
    if (a === 'take') { takeOut(picked); return; }
    if (a === 'unhold') { held = picked = confirm = null; redraw(); return; }
    if (a === 'fits') { onlyFits = !onlyFits; redraw(); return; }
    if (a === 'shelf') { call('bench', { build: b.id, on: false }, () => { kind = 'chassis'; }); return; }
    if (a === 'new') { call('bench', { build: onBench()?.id || 0, on: false }, () => { kind = 'chassis'; }); return; }
    if (a === 'scrap') {
      if (confirm !== 'scrap') { confirm = 'scrap'; redraw(); return; }
      call('scrap', { build: b.id }, () => { confirm = sel = null; kind = 'chassis'; });
      return;
    }
    if (a === 'rename') { renaming = true; redraw(); $('ws-name')?.select(); return; }
    if (a === 'stop-guide') { store.stopServerGuide?.(); }
  }

  view.addEventListener('submit', (e) => {
    e.preventDefault();
    const b = current(), name = $('ws-name')?.value.trim();
    if (b && name && name !== b.name) call('rename', { build: b.id, name }, () => { renaming = false; });
    else { renaming = false; redraw(); }
  });

  /* ---------- what's next for a server ---------- */
  /** The next thing to do to get a server earning: {text, step, label}, or null when it's online. */
  function nextFor(b) {
    const s = store.state;
    const dev = b.deviceId && s.devices.find((d) => d.id === b.deviceId);
    const rack = dev && store.rackAt(dev.tile_x, dev.tile_y);
    if (b.missing.length) return { text: `Fit ${b.missing.join(', ').replace(/, ([^,]*)$/, ' and $1')}.`, step: 'bench', label: 'Open the workbench' };
    if (!b.os) return { text: 'Install an operating system.', step: 'os', label: 'Install one' };
    if (!b.app) return { text: 'Pick what it hosts.', step: 'servers', label: 'Pick' };
    if (!b.deviceId) {
      return s.racks.length ? { text: 'Mount it in a rack.', step: 'rack', label: 'Mount it' }
        : { text: 'Mount it in a rack. There’s none in this place yet: buy one, or go where you have one.' };
    }
    if (b.earning > 0 || (b.power && b.network)) return null;
    if (!dev) return { text: `It’s offline, in the ${b.place.toLowerCase()}. Go there to check its cables.` };
    if (!rack?.powered) return { text: 'Mount a PDU in its rack, so the rack has power.', step: 'front', label: 'Open the rack' };
    if (!b.power) return { text: 'Run a power cable from its PWR inlet to an outlet on the PDU.', step: 'rear', label: 'Open the rear' };
    return { text: 'Cable its Eth0 to a switch, and the switch to the ISP box or your router.', step: 'rear', label: 'Open the rear' };
  }
  function step(where, b) {
    if (where === 'bench') {
      if (b.onBench) go('bench'); else call('bench', { build: b.id, on: true }, () => { go('bench'); });
      return;
    }
    if (where === 'os' || where === 'servers') { go(where, b.id); return; }
    const s = store.state;
    const dev = b.deviceId && s.devices.find((d) => d.id === b.deviceId);
    const rack = dev ? store.rackAt(dev.tile_x, dev.tile_y)
      : s.racks.find((r) => Array.from({ length: r.size }, (_, i) => i + 1).some((u) => store.rackFits(r, u, b.stats.u)));
    if (!rack) { store.log('warn', `No rack here has ${b.stats.u}U free for ${b.name}.`); return; }
    close();
    store.openRack(rack, where === 'rack' ? { mount: `build:${b.id}` } : { face: where, sel: dev?.id ?? null });
  }

  /* ---------- drawing ---------- */
  store.subscribe(render);
  function redraw() { lastHtml = ''; render(store.state); }

  function render(s) {
    if (panel.hidden || !s.user) return;
    document.querySelectorAll('[data-tab-workshop]').forEach((b) => b.classList.toggle('on', b.dataset.tabWorkshop === tab));
    drawList();
    if (installing) return; // the installer draws itself
    const html = guide(s) + (tab === 'bench' ? benchTab(s) : tab === 'os' ? osTab(s) : serversTab(s));
    if (html === lastHtml) return;
    lastHtml = html;
    const at = view.scrollTop, inner = view.querySelector('.wb-parts')?.scrollTop || 0;
    const typed = $('ws-name')?.value;
    view.innerHTML = html;
    view.scrollTop = at;
    if (view.querySelector('.wb-parts')) view.querySelector('.wb-parts').scrollTop = inner;
    if (renaming && typed !== undefined && $('ws-name')) { $('ws-name').value = typed; $('ws-name').focus(); }
    view.querySelectorAll('[data-icon]').forEach((slot) => {
      const it = s.shop.find((i) => i.code === slot.dataset.icon) || s.inventory.find((i) => i.code === slot.dataset.icon);
      const c = document.createElement('canvas');
      c.width = c.height = 16;
      if (it) drawIcon(c.getContext('2d'), it);
      slot.replaceWith(c);
    });
  }

  function drawList() {
    const look = tab === 'bench' ? onBench() : current();
    const html = builds().length ? `<h3>Your servers</h3>${builds().map((b) => {
      const n = nextFor(b);
      const where = b.onBench ? 'on the workbench' : b.deviceId ? `${b.place}, racked` : 'on the parts shelf';
      return `<button class="ws-srv ${look?.id === b.id ? 'on' : ''}" data-build="${b.id}"><span class="ws-dot ${!n ? 'up' : b.deviceId ? 'down' : ''}"></span>
        <span><b>${esc(b.name)}</b><small>${!n ? `earning ${rate(b.earning)}` : where}</small></span></button>`;
    }).join('')}` : '<p class="ws-none">No servers yet. Start with a case on the workbench.</p>';
    if (html !== lastList) { lastList = html; list.innerHTML = html; }
  }

  /** The server guide's current task: its speech box is hidden behind this screen. */
  const guide = (s) => (s.guideTask ? `<div class="ws-guide"><i class="ti ti-school" aria-hidden="true"></i><div><b>${esc(s.guideTask.task)}</b><p>${esc(s.guideTask.say)}</p></div>
    <button class="linkbtn" data-act="stop-guide">Stop the guide</button></div>` : '');

  const specs = (b) => [`${b.stats.u}U`, b.stats.cores && `${b.stats.cores} cores`, b.stats.gb && `${b.stats.gb} GB`, b.stats.tb && `${b.stats.tb} TB`,
    b.stats.gpus && `${b.stats.gpus} GPU${b.stats.gpus > 1 ? 's' : ''}`, `${b.stats.watts} W`].filter(Boolean).join(' · ');

  /* the workbench */
  function benchTab(s) {
    const b = onBench(), parts = W().parts;
    return `<div class="wb"><aside class="wb-parts">${partsPanel(s, b, parts)}</aside><div class="wb-main">${b ? caseView(b, parts) : emptyBench()}</div></div>`;
  }

  function emptyBench() {
    const shelf = builds().filter((b) => !b.deviceId);
    return `<div class="wb-empty"><h2>The workbench is clear</h2>
      <p>${own('chassis_1u') || own('chassis_2u') || own('chassis_4u') ? 'Pick a case on the left to start a new server.' : 'Every server starts with a case. Buy one on the left, or get a bundle in the shop (B): it has a full set of parts and costs less.'}</p>
      ${shelf.length ? `<p>On the shelf: <b>${shelf.map((b) => esc(b.name)).join(', ')}</b>. Pick one in the list to work on it.</p>` : ''}</div>`;
  }

  function partsPanel(s, b, parts) {
    const tabs = KINDS.map(([k, label]) => {
      const done = b && (k === 'chassis' || (k === 'board' && b.parts.board) || (k === 'cpu' && b.parts.cpu) || (k === 'ram' && b.stats.gb) || (k === 'drive' && b.stats.drives));
      return `<button data-kind="${k}" class="${k === kind ? 'on' : ''} ${done ? 'done' : ''}">${label}</button>`;
    }).join('');
    const why = (code) => (kind === 'chassis' ? null : !b ? 'Put a case on the workbench first.' : fitProblem(parts, b, code));
    const mine = s.inventory.filter((i) => i.quantity > 0 && parts[i.code]?.kind === kind);
    const owned = mine.map((i) => {
      const no = why(i.code);
      const tip = no || (kind === 'chassis' ? 'Put it on the workbench as a new server.' : 'Pick it up, then click a glowing slot.');
      return `<button class="wb-part ${held === i.code ? 'held' : ''}" data-hold="${i.code}" ${no ? 'aria-disabled="true"' : ''} data-tip="${esc(tip)}"><span data-icon="${i.code}"></span>
        <span><b>${esc(i.name)}</b><small>${esc(no || specLine(parts[i.code]))}</small></span><span class="n mono">×${i.quantity}</span></button>`;
    }).join('');
    const have = store.liveCredits ? store.liveCredits() : s.user.credits;
    const rows = s.shop.filter((r) => r.partKind === kind);
    const shown = rows.filter((r) => !onlyFits || !b || kind === 'chassis' || !why(r.code));
    const shop = shown.map((r) => {
      const no = b && kind !== 'chassis' ? why(r.code) : null;
      const price = r.quote ? r.quote.price : r.price;
      const gone = r.quote && r.quote.stock < 1;
      const tip = r.locked ? `Reach level ${r.unlockLevel} to buy it.` : gone ? 'Sold out for now.' : `Buy for ${fmt(price)} credits.${have < price ? ` You need ${fmt(price - have)} more.` : ''}`;
      return `<div class="wb-part shop ${no || r.locked ? 'dim' : ''}"><span data-icon="${r.code}"></span><span><b>${esc(r.name)}</b><small>${esc(no || specLine(parts[r.code]))}</small></span>
        <button class="buy" data-buy="${r.id}" ${r.locked || gone ? 'aria-disabled="true"' : ''} data-tip="${esc(tip)}"><i class="ti ${r.locked ? 'ti-lock' : 'ti-coins'}" aria-hidden="true"></i>${r.locked ? `Lv ${r.unlockLevel}` : fmt(price)}</button></div>`;
    }).join('');
    const toggle = b && kind !== 'chassis' ? `<button class="linkbtn" data-act="fits">${onlyFits ? 'Show all' : 'Only what fits'}</button>` : '';
    return `<div class="wb-kinds">${tabs}</div>
      <h4>You have</h4>${owned || '<p class="rv-note">None. Buy one below.</p>'}
      <h4>In the shop ${toggle}</h4>${shop || '<p class="rv-note">Nothing for sale fits this server now.</p>'}`;
  }

  /** The server from above with its lid off: drive bays at the front, the board in the middle, power at the back. */
  function caseView(b, parts) {
    const c = parts[b.chassis].spec, board = parts[b.parts.board];
    const hold = held && parts[held], into = hold && !fitProblem(parts, b, held) ? slotKind(hold) : null;
    const slot = (k, i, code, empty, label) => {
      const key = `${k}:${i}`, boot = b.boot === key;
      const tip = code ? `${parts[code].name}${boot ? ', with the operating system on it' : ''}. Click to see it, right-click to take it out.` : into === k ? `Fit the ${hold.name} here.` : empty;
      return `<button class="wb-slot s-${k} ${code ? 'full' : ''} ${code ? `t-${parts[code].spec.type || ''}` : ''} ${!code && into === k ? 'fits' : ''} ${picked === key ? 'picked' : ''}" data-slot="${key}" ${code ? 'data-full="1"' : ''}
        data-tip="${esc(tip)}" aria-label="${esc(code ? parts[code].name : empty)}"><span>${esc(code ? label(parts[code]) : EMPTY[k])}</span>${boot ? '<em>OS</em>' : ''}</button>`;
    };
    const many = (k, empty, label) => b.parts[k].map((code, i) => slot(k, i, code, empty, label)).join('');
    const size = (p) => (p.spec.tb ? `${p.spec.tb} TB` : `${p.spec.gb} GB`);
    const inside = board ? `<div class="wb-board"><span class="wb-silk">${esc(board.name)}</span>
        ${slot('cpu', 0, b.parts.cpu, `CPU socket (${board.spec.socket})`, (p) => p.name)}
        <div class="wb-ram">${many('ram', `RAM slot (${board.spec.ddr})`, size)}</div>
        <div class="wb-m2">${many('m2', 'M.2 slot, for an NVMe drive', (p) => `NVMe ${size(p)}`)}</div>
        <div class="wb-pcie">${many('gpu', `GPU slot${c.u === 1 ? ', slim cards only' : ''}`, (p) => p.name)}</div>
        <button class="wb-unboard" data-slot="board:0" data-full="1" data-tip="The motherboard. Click to see it." aria-label="${esc(board.name)}"><i class="ti ti-screwdriver" aria-hidden="true"></i></button></div>`
      : `<button class="wb-noboard ${into === 'board' ? 'fits' : ''}" data-slot="board:0" data-tip="${into === 'board' ? `Screw the ${esc(hold.name)} in here.` : 'The motherboard goes here.'}">Motherboard</button>`;
    const pk = picked && ((k, i) => (k === 'board' || k === 'cpu' ? b.parts[k] : b.parts[k]?.[i]))(...picked.split(':'));
    const bar = pk ? `<p class="wb-bar"><b>${esc(parts[pk].name)}</b><span>${esc(specLine(parts[pk]))}</span>
        <button class="rv-btn ${confirm ? 'danger' : ''}" data-act="take">${confirm ? 'The operating system is on it. Take it out anyway?' : 'Take it out'}</button></p>`
      : hold ? `<p class="wb-bar on"><b>${esc(hold.name)}</b><span>in hand: click a glowing slot</span><button class="rv-btn" data-act="unhold">Put it down</button></p>`
      : `<p class="wb-bar"><span>${b.missing.length ? 'Pick a part, then click a glowing slot.' : 'Click a part to take it out, or add more.'}</span></p>`;
    const n = nextFor(b);
    const need = b.missing.length ? `<p class="ws-next"><i class="ti ti-alert-triangle" aria-hidden="true"></i><span><b>Needs:</b> ${esc(b.missing.join(', '))}</span></p>`
      : `<p class="ws-next ok"><i class="ti ti-circle-check" aria-hidden="true"></i><span>It starts up! ${n ? `<b>Next:</b> ${esc(n.text)}` : ''}</span>${n?.step ? `<button class="rv-btn up" data-step="${n.step}">${esc(n.label)}</button>` : ''}</p>`;
    return `<header class="ws-head"><h2>${esc(b.name)}</h2><span class="mono">${specs(b)}</span></header>${need}
      <div class="wb-mat"><div class="wb-case u${c.u} ${hold ? 'holding' : ''}">
        <div class="wb-bays ${c.bays > 12 ? 'two' : ''}">${many('drive', 'Drive bay, for a hard drive or SSD', (p) => `${p.spec.type === 'ssd' ? 'SSD' : 'HDD'} ${size(p)}`)}</div>
        <div class="wb-fans"><i></i><i></i><i></i></div>${inside}
        <div class="wb-psu" data-tip="The power supply comes with the case."><b>PSU</b><i></i></div></div></div>
      ${bar}<div class="wb-foot"><button class="rv-btn" data-act="shelf">Put it on the shelf</button>
        <button class="rv-btn ${confirm === 'scrap' ? 'danger' : ''}" data-act="scrap" data-tip="The case and every part go back to your inventory.">${confirm === 'scrap' ? 'Sure? Take it all apart' : 'Take it apart'}</button></div>`;
  }

  /* the operating system */
  function osTab(s) {
    const b = current();
    if (!b) return nothing('Build a server first, then install an operating system on it.');
    const why = b.missing.length ? `${b.name} won’t start yet: it still needs ${b.missing.join(', ')}.` : null;
    const cards = W().systems.map((o) => {
      const mine = b.os === o.code, low = s.user.level < o.level;
      const tip = why || (mine ? `${b.name} runs it already.` : low ? `Reach level ${o.level} to use it.` : b.os ? 'Installs over the one on it now. You pick what it hosts again after.' : '');
      return `<article class="ws-card ${mine ? 'on' : ''}"><i class="ti ${o.cost ? 'ti-shield-check' : 'ti-terminal-2'}" aria-hidden="true"></i><div><h3>${esc(o.name)}</h3><p>${esc(o.text)}</p></div>
        <button class="rv-btn ${mine || why || low ? '' : 'up'}" data-os="${o.code}" ${mine || why || low ? 'aria-disabled="true"' : ''} ${tip ? `data-tip="${esc(tip)}"` : ''}>${mine ? 'Installed' : low ? `Lv ${o.level}` : o.cost ? `Install, ${fmt(o.cost)}` : 'Install, free'}</button></article>`;
    }).join('');
    return `<header class="ws-head"><h2>Install an operating system on ${esc(b.name)}</h2><span class="mono">${specs(b)}</span></header>
      ${why ? `<p class="ws-next"><i class="ti ti-alert-triangle" aria-hidden="true"></i><span>${esc(why)}</span><button class="rv-btn" data-step="bench">Open the workbench</button></p>` : '<p class="ws-sub">It goes on the first drive. Pull that drive later and the system goes with it.</p>'}
      <div class="ws-cards">${cards}</div>`;
  }
  const nothing = (text) => `<div class="wb-empty"><h2>No server to work on</h2><p>${esc(text)}</p></div>`;

  /** Installs on the server first, then plays the installer; the new state shows once it's finished. */
  function install(b, os) {
    store.busyCall(async () => {
      const res = await api.build('os', { build: b.id, os });
      const name = W().systems.find((o) => o.code === os).name, host = b.name.toLowerCase().replace(/[^a-z0-9]+/g, '-');
      const [k, i] = (res.state.workshop.builds.find((x) => x.id === b.id).boot || 'drive:0').split(':');
      const drive = W().parts[b.parts[k][i]], disk = k === 'm2' ? '/dev/nvme0n1' : '/dev/sda';
      const lines = [
        `${name} installer`, `Found ${b.stats.cores} cores, ${b.stats.gb} GB memory`, `Boot drive: ${disk} (${drive.name})`,
        `Partitioning ${disk}: 512 MB boot, the rest for the system`, 'mkfs.ext4: writing the file system ... done', 'Copying the base system ...',
        `Setting the hostname to ${host}`, 'eth0: asking DHCP for an address', 'Installing ssh, the firewall and monitoring', 'Setting up security updates',
        `Installing the boot loader on ${disk}`, 'Done. Restarting ...', '', `${name}  ${host}  tty1`, `${host} login: _`,
      ];
      view.innerHTML = `${guide(store.state)}<header class="ws-head"><h2>Installing ${esc(name)} on ${esc(b.name)}</h2></header>
        <div class="ws-term mono" role="log"><pre></pre></div><div class="ws-bar" role="progressbar" aria-valuemin="0" aria-valuemax="100"><i></i></div>`;
      const out = view.querySelector('pre'), bar = view.querySelector('.ws-bar');
      let n = 0;
      installing = { build: b.id, res };
      installing.timer = setInterval(() => {
        n++;
        out.textContent = lines.slice(0, n).join('\n');
        const pct = Math.round((Math.min(n, 12) / 12) * 100);
        bar.setAttribute('aria-valuenow', pct);
        bar.firstElementChild.style.width = `${pct}%`;
        if (n >= lines.length + 2) finishInstall();
      }, reduceMotion ? 60 : 330);
    });
  }
  function finishInstall() {
    if (!installing) return;
    clearInterval(installing.timer);
    const { res, build } = installing;
    installing = null;
    store.applyServerState(res.state);
    if (res.objectiveDone) store.set({ lastEvent: { type: 'objective', at: Date.now() } });
    if (!panel.hidden) go('servers', build); // straight on to what it hosts
  }

  /* the server manager */
  function serversTab(s) {
    const b = current();
    if (!b) return nothing('Build one on the workbench, and manage it here.');
    const n = nextFor(b);
    const os = W().systems.find((o) => o.code === b.os);
    const pill = (ok, text, tip) => `<span class="rv-pill ${ok ? 'on' : 'wait'}" data-tip="${esc(tip)}"><i class="ti ${ok ? 'ti-check' : 'ti-x'}" aria-hidden="true"></i>${text}</span>`;
    const live = !n && b.earning > 0;
    const name = renaming ? `<form class="ws-rename"><input id="ws-name" maxlength="20" value="${esc(b.name)}" aria-label="Server name"><button class="rv-btn up">Save</button></form>`
      : `<h2>${esc(b.name)}</h2><button class="iconbtn" data-act="rename" aria-label="Rename ${esc(b.name)}"><i class="ti ti-pencil" aria-hidden="true"></i></button>`;
    const now = b.offers.find((o) => o.code === b.app);
    const cards = b.offers.map((o) => {
      const on = b.app === o.code, no = !b.os || o.customers < 1;
      const tip = !b.os ? 'Install an operating system first.' : o.customers < 1 ? `This server can’t host it: it needs more ${o.more}.` : on ? '' : 'Switch to this. It’s free, and you can change again any time.';
      return `<article class="ws-card host ${on ? 'on' : ''} ${no ? 'dim' : ''}"><i class="ti ${APP_ICON[o.code]}" aria-hidden="true"></i>
        <div><h3>${esc(o.name)}</h3><p>${esc(o.text)}</p>
          <p class="fit"><b>${o.customers} customer${o.customers === 1 ? '' : 's'}</b> · up to <b>${rate(o.rate)}</b><span>More ${esc(o.more)} would fit more.</span></p>
          <ul>${o.bonuses.map((x) => `<li class="${x.met ? 'met' : ''}"><i class="ti ${x.met ? 'ti-check' : 'ti-circle'}" aria-hidden="true"></i>+25% for ${esc(x.text)}</li>`).join('')}</ul></div>
        <button class="rv-btn ${on || no ? '' : 'up'}" data-app="${o.code}" ${on || no ? 'aria-disabled="true"' : ''} ${tip ? `data-tip="${esc(tip)}"` : ''}>${on ? 'Hosting' : 'Host this'}</button></article>`;
    }).join('');
    return `<header class="ws-head">${name}<span class="mono">${specs(b)}</span></header>
      <div class="ws-pills">${pill(!!b.os, os ? esc(os.name) : 'No system', 'Its operating system')}${pill(!!b.deviceId, b.deviceId ? `Racked, ${esc(b.place)}` : 'Not racked', 'Where it is')}
        ${pill(b.power, 'Power', 'A power cable from its PWR inlet to a PDU outlet')}${pill(b.network, 'Network', 'Data cables all the way to the internet')}</div>
      ${n ? `<p class="ws-next"><i class="ti ti-arrow-right" aria-hidden="true"></i><span><b>Next:</b> ${esc(n.text)}</span>${n.step && n.step !== 'servers' ? `<button class="rv-btn up" data-step="${n.step}">${esc(n.label)}</button>` : ''}</p>`
        : `<p class="ws-next ok"><i class="ti ti-circle-check" aria-hidden="true"></i><span>${live ? `Online and earning <b>${rate(b.earning)}</b> from ${now?.customers || 0} customer${now?.customers === 1 ? '' : 's'}.` : 'Online.'}</span></p>`}
      <h3 class="ws-h3">What it hosts</h3><div class="ws-cards">${cards}</div>
      ${b.deviceId ? '<p class="rv-note">To change its parts, unplug it and take it out of the rack. It stays in one piece.</p>' : b.onBench ? '' : '<div class="wb-foot"><button class="rv-btn" data-step="bench">Put it on the workbench</button></div>'}`;
  }
}
