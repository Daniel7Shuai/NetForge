// The rack, seen as if you were standing in front of it (or behind it).
// Front: what's mounted and its status lights. Rear: the ports, where cables go.
// Right-clicking a rack on the map offers either face; clicking opens the front.
import { drawIcon } from './game/art.js';
import { CABLE_FITS } from './rules.js';
import { fmt, rate } from './money.js';
import { $, esc } from './util.js';

/** Which face a sprite gets in the rack view (anything else: a server face at 2U and up, a switch face at 1U). */
const FACE = {
  srv1u: 'server', srv2u: 'server', srv4u: 'server', nas2u: 'storage', san3u: 'storage', gpurig: 'gpu', patch1u: 'patch', kvm1u: 'kvm',
  router1u: 'router', asa1u: 'router', pdu1u: 'pdu', ups3u: 'ups', blank1u: 'blank', cablemgmt1u: 'cablemgmt',
};
const faceOf = (d) => FACE[d.sprite] || (d.size >= 2 ? 'server' : 'switch');
/** A port's name, short enough to sit under it in a 1U row: Fa0/1 → 1, Gi0/1 → G1, Con0 → Con (the tooltip has the full name). */
const shortPort = (n) => n.replace(/^Fa0\//, '').replace(/^Gi0\//, 'G').replace(/^Con\d*$/, 'Con').replace(/^Out/, ''); // module ports (Gi1/0...) keep their full name
/** Cable colours, as on the map. */
const WIRE = { copper: '#2be3ff', crossover: '#2be3ff', fiber: '#ffb43d', console: '#9c8cff', power: '#e6edf5' };

function iconCanvas(item) {
  const c = document.createElement('canvas');
  c.width = 16; c.height = 16;
  drawIcon(c.getContext('2d'), item);
  return c;
}

/** Modules a device has, and the ones in the inventory that fit it. Used here and by the map's device panel. */
export function moduleSlot(s, dev) {
  if (!dev.bays) return '';
  const name = (code) => (s.shop.find((r) => r.code === code) || s.inventory.find((i) => i.code === code))?.name || code;
  // modules[] has one entry per bay, null when the bay is empty
  const fitted = dev.modules.map((m, bay) => m && `<div class="port up"><span class="led"></span><span class="pname">Bay ${bay + 1}</span><span class="to">${esc(name(m))}</span>
    <button class="mini-btn" data-unmodule="${bay}" data-dev="${dev.id}" data-tip="Take the module out. Unplug its cable first, if it has one.">Remove</button></div>`).filter(Boolean).join('');
  const count = dev.modules.filter(Boolean).length;
  const fits = s.inventory.filter((i) => i.moduleFor && i.quantity > 0 && i.moduleFor.includes(dev.item_code));
  const free = dev.bays - count;
  const btns = free > 0 ? fits.map((m) => `<button class="act up" data-module="${esc(m.code)}" data-dev="${dev.id}" data-tip="${esc(`Fit the ${m.name} in a free bay. ${m.description || ''}`)}"><i class="ti ti-plug-connected" aria-hidden="true"></i>${esc(m.name)}</button>`).join('') : '';
  const note = free <= 0 ? '' : fits.length ? '' : '<p class="note">No modules for it in your inventory. The shop sells them under Modules.</p>';
  return `<div class="cardslot"><p class="tierline ${count ? 'on' : ''}"><span>Modules</span><span>${count} of ${dev.bays} bays</span></p>${fitted}${btns ? `<div class="actions">${btns}</div>` : ''}${note}</div>`;
}

export function mountRackView(store) {
  const map = $('map');
  const el = document.createElement('div');
  el.className = 'rackview';
  el.id = 'rackview';
  el.hidden = true;
  el.setAttribute('role', 'dialog');
  el.setAttribute('aria-label', 'Server rack');
  map.appendChild(el);

  const menu = document.createElement('div');
  menu.className = 'rackmenu';
  menu.hidden = true;
  menu.setAttribute('role', 'menu');
  map.appendChild(menu);

  let hoverU = null; // where the item in hand would go, while choosing a U
  let lastHtml = ''; // the last render, so unchanged state doesn't rebuild the DOM

  const view = () => store.state.rackView;
  const rack = () => { const v = view(); return v && store.rackAt(v.x, v.y); };
  /** What's being mounted: an item in hand, or a server built in the workshop ('build:<id>'). */
  function mounting(s, v) {
    if (!v.mount) return null;
    if (!v.mount.startsWith('build:')) return s.inventory.find((i) => i.code === v.mount) || (store.placingItem()?.code === v.mount ? store.placingItem() : null);
    const b = s.workshop?.builds.find((x) => `build:${x.id}` === v.mount && !x.deviceId);
    return b ? { name: b.name, rackU: b.stats.u } : null;
  }
  const buildOf = (s, d) => (d.build ? s.workshop?.builds.find((b) => b.id === d.build) : null);
  const setView = (patch) => store.set({ rackView: { ...view(), ...patch } });

  /* clicks */
  el.addEventListener('click', (e) => {
    const b = e.target.closest('[data-act], [data-u], [data-dev-sel], [data-rport], [data-mount-item], [data-module], [data-unmodule], [data-unplug], [data-cable-kind], [data-upgrade], [data-term], [data-manage]');
    if (!b || b.disabled) return;
    if (b.getAttribute('aria-disabled') === 'true') { if (b.dataset.tip) store.log('warn', b.dataset.tip); return; }
    const s = store.state, v = view(), r = rack();
    if (!v || !r) return;
    if (b.dataset.act === 'close') { store.closeRack(); return; }
    if (b.dataset.act === 'front' || b.dataset.act === 'rear') { setView({ face: b.dataset.act }); return; }
    if (b.dataset.act === 'stop-guide') { store.stopServerGuide?.(); return; }
    if (b.dataset.act === 'cancel-mount') { store.set({ selectedItem: null, moving: null }); setView({ mount: null }); return; }
    if (b.dataset.act === 'to-map') { store.closeRack(); store.log('you', 'Click the device on the map for the other end. Esc drops the cable.'); return; }
    if (b.dataset.act === 'up' || b.dataset.act === 'down') {
      const d = s.devices.find((x) => x.id === v.sel);
      if (d) store.shift(d.id, d.rackU + (b.dataset.act === 'up' ? 1 : -1));
      return;
    }
    if (b.dataset.act === 'unplugall') { store.unplugAll(v.sel); return; }
    if (b.dataset.act === 'takeout') { store.pickUp(v.sel).then(() => { if (!s.devices.some((d) => d.id === v.sel)) setView({ sel: null }); }); return; }
    if (b.dataset.act === 'move') { store.startMove(v.sel); store.closeRack(); return; }
    if (b.dataset.u) { store.mountAt(Number(b.dataset.u)); return; }
    if (b.dataset.devSel) { setView({ sel: Number(b.dataset.devSel) }); return; }
    if (b.dataset.mountItem) { store.chooseMount(b.dataset.mountItem); return; }
    if (b.dataset.module) { store.installModule(Number(b.dataset.dev), b.dataset.module); return; }
    if (b.dataset.unmodule) { store.removeModule(Number(b.dataset.dev), Number(b.dataset.unmodule)); return; }
    if (b.dataset.unplug) { store.unplug(Number(b.dataset.unplug)); return; }
    if (b.dataset.upgrade) { store.upgrade(Number(b.dataset.upgrade)); return; }
    if (b.dataset.manage) { store.openWorkshop('servers', Number(b.dataset.manage)); return; }
    if (b.dataset.term) { store.closeRack(); store.openTerminal(Number(b.dataset.term)); return; }
    if (b.dataset.cableKind) { store.setCable(b.dataset.cableKind); return; }
    if (b.dataset.rport) {
      const devId = Number(b.dataset.rdev);
      setView({ sel: devId });
      const c = store.portsInUse(devId).get(b.dataset.rport);
      if (c) return; // plugged in: the side panel shows it, with Unplug
      if (!s.cableDraft && !store.cableCount(s.cable)) { store.cableHint(); return; }
      store.set({ tool: 'cable' });
      store.pickPort(b.dataset.rport, devId);
    }
  });
  // hovering a U shows where the item in hand would sit (classes only: re-rendering here would eat the click)
  el.addEventListener('mouseover', (e) => {
    const u = e.target.closest('[data-u]')?.dataset.u;
    const next = u ? Number(u) : null;
    if (next !== hoverU) { hoverU = next; ghost(); }
  });
  function ghost() {
    const v = view(), r = rack();
    if (!v?.mount || !r) return;
    const size = Number(el.querySelector('.rv-rack')?.dataset.size || 1);
    const ok = hoverU != null && store.rackFits(r, hoverU, size);
    el.querySelectorAll('button[data-u]').forEach((b) => {
      const u = Number(b.dataset.u);
      b.classList.toggle('ghost', ok && u >= hoverU && u < hoverU + size);
    });
  }
  // right-click a device in the rack to take it out (once its cables are unplugged)
  el.addEventListener('contextmenu', (e) => {
    e.preventDefault();
    const dev = e.target.closest('.rv-dev[data-dev]');
    if (!dev || store.state.busy) return;
    const id = Number(dev.dataset.dev);
    const d = store.state.devices.find((x) => x.id === id);
    if (!d) return;
    if (store.portsInUse(id).size) {
      setView({ sel: id });
      store.log('warn', `Unplug ${d.label}’s cables first: press Unplug all, then right-click it again.`);
      return;
    }
    store.pickUp(id).then(() => { if (!store.state.devices.some((x) => x.id === id)) setView({ sel: null }); });
  });

  menu.addEventListener('click', (e) => {
    const b = e.target.closest('[data-face]');
    const m = store.state.rackMenu;
    if (!b || !m) return;
    const item = store.placingItem();
    if (b.dataset.face === 'mount') store.openRack(m.rack, { mount: item.code });
    else store.openRack(m.rack, { face: b.dataset.face });
  });
  document.addEventListener('pointerdown', (e) => {
    if (store.state.rackMenu && !menu.contains(e.target)) store.set({ rackMenu: null });
  }, true);

  store.subscribe(render);

  function render(s) {
    renderMenu(s);
    const v = s.rackView, r = v && store.rackAt(v.x, v.y);
    if (!r) { el.hidden = true; el.innerHTML = ''; lastHtml = ''; return; }
    const html = `<div class="rv-card">${header(s, v, r)}<div class="rv-body">${cabinet(s, v, r)}<div class="rv-side">${side(s, v, r)}</div></div></div>`;
    if (html === lastHtml) return; // nothing changed: keep the DOM (and any click in progress)
    lastHtml = html;
    const keepScroll = el.querySelector('.rv-side')?.scrollTop || 0;
    el.innerHTML = html;
    el.hidden = false;
    el.querySelector('.rv-side').scrollTop = keepScroll;
    ghost();
    wires(s, v, r);
    el.querySelectorAll('[data-icon]').forEach((slot) => {
      const it = s.inventory.find((i) => i.code === slot.dataset.icon) || s.shop.find((i) => i.code === slot.dataset.icon);
      if (it) slot.replaceWith(iconCanvas(it));
    });
  }

  // the cables are drawn over the rack once it's laid out, and again whenever it changes size
  new ResizeObserver(() => { const s = store.state, v = s.rackView, r = v && store.rackAt(v.x, v.y); if (r && !el.hidden) wires(s, v, r); }).observe(el);

  /**
   * The rack's cables. Front: each one comes out from under its device (the device hides the plug,
   * as in a real rack) and runs down the right-hand rail to the other end. Rear: plugged into the
   * ports themselves. A cable to something outside the rack runs off the bottom, labelled.
   */
  function wires(s, v, r) {
    const rackEl = el.querySelector('.rv-rack');
    if (!rackEl) return;
    rackEl.querySelector('.rv-wires')?.remove();
    const box = rackEl.getBoundingClientRect();
    const inRack = new Map(store.rackContents(r).map((d) => [d.id, d]));
    const cables = s.cables.filter((c) => inRack.has(c.a_device_id) || inRack.has(c.b_device_id));
    if (!cables.length || !box.width) return;
    const W = box.width, H = box.height, rear = v.face === 'rear';
    const rel = (q) => ({ x: q.left + q.width / 2 - box.left, y: q.top + q.height / 2 - box.top, bottom: q.bottom - box.top, left: q.left - box.left, width: q.width });
    /** Where the cable meets the device: the port itself at the rear, just under the device at the front. */
    const at = (id, port) => {
      if (rear) {
        const p = rackEl.querySelector(`[data-rdev="${id}"][data-rport="${CSS.escape(port)}"] i`);
        return p && rel(p.getBoundingClientRect());
      }
      const d = rackEl.querySelector(`.rv-dev[data-dev="${id}"]`);
      if (!d) return null;
      const q = rel(d.getBoundingClientRect()), ports = inRack.get(id).ports;
      const i = Math.max(0, ports.findIndex((p) => p.name === port));
      return { x: q.left + q.width * (0.42 + (0.45 * i) / Math.max(1, ports.length)), y: q.bottom - 2 };
    };
    const name = (id, port) => `${s.devices.find((d) => d.id === id)?.label || '?'} ${port}`;
    const drop = rear ? 7 : 6;
    let out = 0, svg = '';
    cables.forEach((c, k) => {
      const lane = W - 9 - (k % 5) * 3; // each cable gets its own line down the rail
      const A = inRack.has(c.a_device_id) && at(c.a_device_id, c.a_port);
      const B = inRack.has(c.b_device_id) && at(c.b_device_id, c.b_port);
      const p = A || B;
      if (!p) return;
      // down from the port (or out from under the device), across to the rail...
      let d = `M ${p.x} ${p.y} C ${p.x} ${p.y + drop * 2}, ${lane} ${p.y + drop}, ${lane} ${p.y + drop * 2}`;
      let tag = '';
      if (A && B) { // ...down (or up) the rail, and in to the other end
        d += ` L ${lane} ${B.y + drop * 2} C ${lane} ${B.y + drop}, ${B.x} ${B.y + drop * 2}, ${B.x} ${B.y}`;
      } else { // ...and out the bottom of the rack, to whatever it goes to
        d += ` L ${lane} ${H - 2}`;
        const other = A ? name(c.b_device_id, c.b_port) : name(c.a_device_id, c.a_port);
        tag = `<text x="${W - 26}" y="${H - 5 - out++ * 10}" text-anchor="end">→ ${esc(other)}</text>`;
      }
      const col = c.status === 'down' ? '#ff3d9a' : WIRE[c.code] || WIRE[c.kind] || '#9fb3c8';
      const dash = c.code === 'crossover' ? ' stroke-dasharray="3 2"' : '';
      const plug = rear ? `<rect x="${p.x - 3}" y="${p.y - 2}" width="6" height="4" rx="1" fill="${col}"/>${A && B ? `<rect x="${B.x - 3}" y="${B.y - 2}" width="6" height="4" rx="1" fill="${col}"/>` : ''}` : '';
      svg += `<path d="${d}" class="under"/><path d="${d}" stroke="${col}"${dash}/>${plug}${tag ? tag.replace('<text', `<text fill="${col}"`) : ''}`;
    });
    rackEl.insertAdjacentHTML('beforeend', `<svg class="rv-wires ${rear ? 'rear' : 'front'}" viewBox="0 0 ${W} ${H}" width="${W}" height="${H}" aria-hidden="true">${svg}</svg>`);
  }

  function renderMenu(s) {
    const m = s.rackMenu;
    if (!m) { menu.hidden = true; return; }
    const item = store.placingItem();
    const canMount = item && item.slotKinds?.includes('rack');
    menu.style.left = `${m.left}px`;
    menu.style.top = `${m.top}px`;
    menu.innerHTML = `<button role="menuitem" data-face="front"><i class="ti ti-layout-rows" aria-hidden="true"></i>Front view<small>what’s mounted, status lights</small></button>
      <button role="menuitem" data-face="rear"><i class="ti ti-plug" aria-hidden="true"></i>Rear view<small>ports and cables</small></button>
      ${canMount ? `<button role="menuitem" data-face="mount"><i class="ti ti-download" aria-hidden="true"></i>Mount ${esc(item.name)}</button>` : ''}`;
    menu.hidden = false;
  }

  function header(s, v, r) {
    const used = store.rackContents(r).reduce((n, d) => n + d.size, 0);
    const power = r.powered
      ? '<span class="rv-pill on" data-tip="A PDU is mounted: everything in this rack has power."><i class="ti ti-bolt" aria-hidden="true"></i>Powered</span>'
      : '<span class="rv-pill off" data-tip="No PDU in this rack, so nothing in it runs. Mount a PDU (Misc in the shop)."><i class="ti ti-bolt-off" aria-hidden="true"></i>No power</span>';
    return `<header class="rv-head"><h3>Server rack <span>${r.size}U · ${used}U used</span></h3>${power}
      <div class="rv-faces" role="tablist">
        <button role="tab" aria-selected="${v.face === 'front'}" data-act="front">Front</button>
        <button role="tab" aria-selected="${v.face === 'rear'}" data-act="rear">Rear</button>
      </div>
      <button class="x" data-act="close" aria-label="Close the rack"><i class="ti ti-x"></i></button></header>`;
  }

  /** The cabinet: 12 U from the bottom up, each device across the U it fills. */
  function cabinet(s, v, r) {
    const contents = store.rackContents(r);
    const item = mounting(s, v);
    const moving = store.placingItem()?.moveId;
    const size = item ? (item.rackU || s.devices.find((d) => d.id === moving)?.size || 1) : 1;
    const free = new Set(store.rackFree(r));
    const fits = (u, n) => { for (let k = u; k < u + n; k++) if (!free.has(k)) return false; return true; };
    const rows = [];
    // rails with U numbers
    for (let u = 1; u <= r.size; u++) rows.push(`<span class="rv-u" style="grid-row:${r.size - u + 1}">${u}</span>`);
    // empty slots: clickable when choosing where the item in hand goes
    for (const u of free) {
      const row = r.size - u + 1;
      if (item) {
        const ok = fits(u, size);
        rows.push(`<button class="rv-empty ${ok ? 'fits' : ''}" style="grid-row:${row}" data-u="${u}" ${ok ? '' : 'aria-disabled="true"'}
          data-tip="${esc(ok ? `Mount the ${item.name} at U${u}${size > 1 ? ` to U${u + size - 1}` : ''}.` : `The ${item.name} is ${size}U: it needs U${u} to U${u + size - 1} free.`)}"></button>`);
      } else {
        rows.push(`<span class="rv-empty" style="grid-row:${row}"></span>`);
      }
    }
    for (const d of contents) {
      const top = r.size - (d.rackU + d.size - 1) + 1;
      rows.push(`<div class="rv-dev f-${faceOf(d)} ${v.sel === d.id ? 'sel' : ''} ${r.powered ? 'pw' : ''}" data-dev="${d.id}" style="grid-row:${top} / span ${d.size}">
        ${v.face === 'rear' ? rear(s, d, r) : front(s, d, r)}</div>`);
    }
    return `<div class="rv-cab ${v.face}"><div class="rv-rack" data-size="${size}" style="grid-template-rows:repeat(${r.size}, var(--u))">${rows.join('')}</div></div>`;
  }

  const plateOf = (d, on) => `<button class="rv-plate" data-dev-sel="${d.id}" data-tip="${esc(`${d.label}: ${d.name || d.item_code}. Click for details.`)}"><b>${esc(d.label)}</b><span class="rv-led ${on}"></span></button>`;

  function front(s, d, r) {
    const on = !r.powered || !d.plugged ? 'off' : d.earning > 0 || !d.rate ? 'on' : 'idle'; // amber: an earner that isn't online yet
    const used = store.portsInUse(d.id);
    const k = faceOf(d);
    let body = '';
    if (k === 'server' || k === 'storage' || k === 'gpu') {
      const own = buildOf(s, d)?.parts.drive; // a hand-built server shows its real bays
      if (own) return `${plateOf(d, on)}<span class="rv-drives real u${d.size}">${own.map((c, i) => `<i class="${!c ? 'none' : on === 'off' ? '' : i % 3 ? 'g' : 'b'}"></i>`).join('')}</span>`;
      const bays = k === 'storage' ? d.size * 6 : k === 'gpu' ? 0 : 8;
      body = k === 'gpu' ? '<span class="rv-grille"></span><span class="rv-grille"></span>'
        : `<span class="rv-drives">${Array.from({ length: bays }, (_, i) => `<i class="${r.powered ? (i % 3 ? 'g' : 'b') : ''}"></i>`).join('')}</span>`;
    } else if (k === 'switch' || k === 'router') {
      body = `<span class="rv-ports">${d.ports.map((p) => `<i class="${used.get(p.name)?.status || ''}"></i>`).join('')}</span>`;
    } else if (k === 'patch') {
      body = `<span class="rv-ports wide">${d.ports.map((p) => `<i class="${used.has(p.name) ? 'up' : ''}"></i>`).join('')}</span>`;
    } else if (k === 'pdu') {
      body = `<span class="rv-outlets">${'<i></i>'.repeat(8)}</span>`;
    } else if (k === 'ups') {
      body = `<span class="rv-lcd">${r.powered ? 'ONLINE · 100%' : 'OFF'}</span><span class="rv-grille"></span>`;
    } else if (k === 'kvm') {
      body = `<span class="rv-ports">${'<i></i>'.repeat(8)}</span>`;
    } else if (k === 'cablemgmt') {
      body = `<span class="rv-fingers">${'<i></i>'.repeat(10)}</span>`;
    }
    const plate = k === 'blank' ? '' : plateOf(d, on);
    return `${plate}${body}${k === 'blank' ? `<button class="rv-plate ghosty" data-dev-sel="${d.id}" aria-label="${esc(d.label)}"></button>` : ''}`;
  }

  function rear(s, d, r) {
    const used = store.portsInUse(d.id);
    const draft = s.cableDraft;
    const k = faceOf(d);
    const ports = d.ports.map((p) => {
      const c = used.get(p.name);
      const fits = (CABLE_FITS[s.cable] || []).includes(p.kind);
      const isFrom = draft && draft.from.deviceId === d.id && draft.from.port === p.name;
      let tip;
      if (c) tip = `${p.name}: plugged in, link ${c.status}. Click to see where it goes.`;
      else if (!fits) tip = `${p.name} is a ${p.kind} port: pick a ${p.kind === 'copper' ? 'copper or crossover' : p.kind} cable below.`;
      else tip = draft ? `Plug the other end of the ${draft.kind} cable into ${p.name}.` : `Plug a ${s.cable} cable into ${p.name}.`;
      return `<button class="rv-port k-${p.kind} ${c ? c.status : ''} ${isFrom ? 'from' : ''} ${!c && !fits ? 'nofit' : ''}" data-rport="${esc(p.name)}" data-rdev="${d.id}" data-tip="${esc(tip)}"><i></i><small>${esc(shortPort(p.name))}</small></button>`;
    }).join('');
    const live = r.powered && d.plugged;
    const psu = k === 'server' || k === 'storage' || k === 'gpu' ? `<span class="rv-psu ${live ? 'on' : ''}"></span>${d.build ? '' : `<span class="rv-psu ${live ? 'on' : ''}"></span>`}` : '';
    const fan = k === 'server' || k === 'storage' || k === 'gpu' || k === 'ups' ? `<span class="rv-fan ${live ? 'spin' : ''}"></span>` : '';
    const cord = k === 'pdu' ? '<span class="rv-cord">MAINS IN</span>' : '';
    return `<button class="rv-plate" data-dev-sel="${d.id}" aria-label="${esc(d.label)} details"><b>${esc(d.label)}</b></button>${psu}${fan}${cord}<span class="rv-rports">${ports}</span>`;
  }

  function side(s, v, r) {
    const parts = [];
    const draft = s.cableDraft;
    // cable in hand
    if (v.face === 'rear' || draft) {
      const from = draft && s.devices.find((d) => d.id === draft.from.deviceId);
      const chips = ['copper', 'crossover', 'power', 'fiber', 'console'].map((k) => `<button class="rv-chip ${s.cable === k ? 'on' : ''}" data-cable-kind="${k}"><span class="sw sw-${k}"></span>${k} <small>${store.cableCount(k)}</small></button>`).join('');
      parts.push(`<section class="rv-sec"><h4>Cable</h4><div class="rv-chips">${chips}</div>
        ${draft ? `<p class="rv-note on">In hand: ${esc(draft.kind)} from ${esc(from?.label || '?')} ${esc(draft.from.port)}. Click a port here for the other end, or <button class="linkbtn" data-act="to-map">find it on the map</button>.</p>`
        : '<p class="rv-note">Click a port to plug a cable in. A server needs two: power from PWR to the PDU, and data from Eth0 to a switch. The switch goes to your router or the ISP box.</p>'}</section>`);
    }
    // choosing where to mount
    if (v.mount) {
      const it = mounting(s, v);
      parts.push(`<section class="rv-sec hl"><h4>Mounting ${esc(it?.name || v.mount)}</h4><p class="rv-note">Pick a glowing U on the left. It fills ${it?.rackU || 1}U, from that U up.</p>
        <button class="rv-btn" data-act="cancel-mount">Cancel</button></section>`);
    }
    // the selected device
    const d = v.sel && s.devices.find((x) => x.id === v.sel && x.rackU != null);
    if (d) parts.push(deviceSec(s, d, r));
    // gear in the inventory that goes in a rack
    if (!v.mount) {
      const gear = s.inventory.filter((i) => i.category === 'device' && i.quantity > 0 && i.slotKinds?.includes('rack'));
      const list = gear.map((i) => `<button class="rv-item" data-mount-item="${esc(i.code)}" data-tip="${esc(`Mount the ${i.name} in this rack (${i.rackU || 1}U).`)}"><span data-icon="${esc(i.code)}"></span>${esc(i.name)}<small>${i.rackU || 1}U · ×${i.quantity}</small></button>`).join('');
      const ready = (s.workshop?.builds || []).filter((b) => !b.deviceId);
      if (ready.length) {
        parts.push(`<section class="rv-sec"><h4>Servers you built</h4>${ready.map((b) => `<button class="rv-item" data-mount-item="build:${b.id}" ${b.missing.length ? 'aria-disabled="true"' : ''} data-tip="${esc(b.missing.length ? `${b.name} still needs ${b.missing.join(', ')}. Finish it in the workshop (N).` : `Mount ${b.name} in this rack (${b.stats.u}U).`)}"><i class="ti ti-server" aria-hidden="true"></i>${esc(b.name)}<small>${b.missing.length ? 'not finished' : `${b.stats.u}U`}</small></button>`).join('')}</section>`);
      }
      parts.push(`<section class="rv-sec"><h4>Mount from your inventory</h4>${list || '<p class="rv-note">Nothing for a rack in your inventory. Rack gear is in the shop: Misc has PDUs, patch panels and more.</p>'}</section>`);
    }
    if (s.guideTask) parts.unshift(`<section class="rv-sec guide"><h4><i class="ti ti-school" aria-hidden="true"></i> Ada<button class="linkbtn" data-act="stop-guide">Stop the guide</button></h4><p class="rv-note">${esc(s.guideTask.say)}</p><p class="rv-note on">${esc(s.guideTask.task)}</p></section>`);
    if (!r.powered) parts.unshift(`<section class="rv-sec warn"><h4><i class="ti ti-bolt-off" aria-hidden="true"></i> No power</h4><p class="rv-note">Nothing in this rack runs until a PDU is mounted. ${s.inventory.some((i) => i.code === 'pdu' && i.quantity > 0) ? 'You have one: mount it from your inventory below.' : 'Buy one under Misc in the shop, then mount it here.'}</p></section>`);
    return parts.join('');
  }

  function deviceSec(s, d, r) {
    const used = store.portsInUse(d.id);
    const b = buildOf(s, d);
    const label = (id) => s.devices.find((x) => x.id === id)?.label || '?';
    const peer = (c) => (c.a_device_id === d.id ? `${label(c.b_device_id)} ${c.b_port}` : `${label(c.a_device_id)} ${c.a_port}`);
    const canUp = d.rackU + d.size <= r.size && store.rackFits(r, d.rackU + 1, d.size, d.id);
    const canDown = d.rackU > 1 && store.rackFits(r, d.rackU - 1, d.size, d.id);
    let what;
    if (!r.powered) what = 'off: the rack has no power';
    else if (!d.plugged) what = 'off: run a power cable from PWR to the PDU';
    else if (d.build && !d.rate) what = 'on, but not hosting anything yet';
    else if (d.shield) what = `shield ${d.shield}%`;
    else if (d.rackBoost) what = `lifts this rack +${d.rackBoost}%`;
    else if (d.netBoost > 0) what = `boosts +${d.netBoost}%`;
    else if (d.rate > 0) what = d.earning > 0 ? `earning ${rate(d.earning)}` : `${rate(d.rate)} once online`;
    else what = 'no income';
    const ports = d.ports.map((p) => {
      const c = used.get(p.name);
      return `<div class="port ${c ? c.status : 'free'}"><span class="led"></span><span class="pname">${esc(p.name)}</span><span class="to">${esc(c ? `→ ${peer(c)}` : `free, ${p.kind}`)}</span>${c ? `<button class="mini-btn" data-unplug="${c.id}">Unplug</button>` : ''}</div>`;
    }).join('');
    const up = d.upgrade;
    const upBtn = !up ? '' : s.user.level < up.level
      ? `<button class="rv-btn" aria-disabled="true" data-upgrade="${d.id}" data-tip="Reach level ${up.level} to upgrade to tier ${up.tier}.">Lv ${up.level}</button>`
      : `<button class="rv-btn up" data-upgrade="${d.id}" data-tip="Upgrade to tier ${up.tier} for ${fmt(up.cost)} credits.">T${up.tier}, ${fmt(up.cost)}</button>`;
    return `<section class="rv-sec dev"><h4>${esc(d.label)} <span>U${d.rackU}${d.size > 1 ? `–U${d.rackU + d.size - 1}` : ''}</span></h4>
      <p class="rv-what ${d.earning > 0 ? 'on' : ''}">${b ? esc([b.stats.cores && `${b.stats.cores} cores`, `${b.stats.gb} GB`, `${b.stats.tb} TB`].filter(Boolean).join(', ')) : `Tier ${d.tier} of ${d.maxTier}`} · ${esc(what)}</p>
      <div class="rv-row">
        <button class="rv-btn" data-act="up" ${canUp ? '' : 'aria-disabled="true"'} data-tip="${canUp ? 'Slide it up one U.' : 'No room above it.'}" aria-label="Slide up"><i class="ti ti-arrow-up"></i></button>
        <button class="rv-btn" data-act="down" ${canDown ? '' : 'aria-disabled="true"'} data-tip="${canDown ? 'Slide it down one U.' : 'No room below it.'}" aria-label="Slide down"><i class="ti ti-arrow-down"></i></button>
        ${b ? `<button class="rv-btn up" data-manage="${b.id}" data-tip="Its operating system, what it hosts and what it needs.">Manage</button>` : upBtn}
        ${d.cli ? `<button class="rv-btn${d.configured ? ' up' : ''}" data-term="${d.id}" data-tip="${d.configured ? 'Configured and saved: it boosts 25% more. Open the terminal to change it.' : 'Configure it from your computer: a console cable from the desk computer to Con0, then open the terminal. Configured and saved, it boosts 25% more.'}"><i class="ti ti-terminal-2" aria-hidden="true"></i>Terminal</button>` : ''}
        <button class="rv-btn" data-act="move" data-tip="Move it to another rack or spot. Its cables come along.">Move</button>
        ${used.size ? `<button class="rv-btn" data-act="unplugall" data-tip="Pull out all ${used.size} cable${used.size === 1 ? '' : 's'} plugged into it. They go back to your inventory.">Unplug all</button>` : ''}
        <button class="rv-btn" data-act="takeout" ${used.size ? 'aria-disabled="true" data-tip="Unplug its cables first (Unplug all)."' : `data-tip="${b ? 'Take it out (or right-click it). It stays in one piece, on your parts shelf.' : 'Take it out (or right-click it) and put it back in your inventory.'}"`}>Take out</button>
      </div>
      <div class="picker inline">${ports}${moduleSlot(s, d)}</div></section>`;
  }
}
