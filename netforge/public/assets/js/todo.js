// The to-do list on the map: the steps to a first server of your own,
// and the items the student starred in the shop, with how close they are to affording each.
// It tells players what to save for, instead of handing them money.
import { fmt } from './money.js';
import { esc } from './util.js';
const KEY = 'nf.todo.open';

/** The steps to a first server online, in order. Each says how to do it and checks itself off. */
function serverSteps(s) {
  const all = s.workshop?.builds || [];
  if (all.some((x) => x.power && x.network)) return [];
  // the server furthest along
  const b = [...all].sort((x, y) => score(y) - score(x))[0];
  const mounted = s.devices.filter((d) => d.rackU != null);
  return [
    { done: !!b || s.inventory.some((i) => i.partKind === 'chassis' && i.quantity > 0), text: 'Buy the parts for a server', how: 'Shop on your computer (B), Bundles. The Starter server bundle has everything.', group: 'bundles' },
    { done: !!b && !b.missing.length, text: 'Build it on the workbench', how: b ? `Workshop (N). It still needs ${b.missing.join(', ')}.` : 'Workshop (N): the case first, then the board, CPU, memory and a drive.' },
    { done: !!b?.os, text: 'Install an operating system', how: 'Workshop (N), Install OS. Anvil Linux is free.' },
    { done: !!b?.app, text: 'Pick what it hosts', how: 'Workshop (N), Servers. Web hosting suits a small one.' },
    { done: s.racks.some((r) => r.powered), text: 'Mount a PDU in a rack', how: 'Click the rack, then pick the PDU. It’s the rack’s power strip.' },
    { done: mounted.some((d) => d.sprite === 'switch1u'), text: 'Mount a switch', how: 'Near the top of the rack. Every server plugs into it.' },
    { done: !!b?.deviceId, text: 'Mount your server', how: 'Click the rack and pick it under “Servers you built”.' },
    { done: !!b?.power, text: 'Plug in its power', how: 'Right-click the rack, Rear view. Power cable from PWR to a PDU outlet.' },
    { done: !!b?.network, text: 'Get it online', how: 'Copper from Eth0 to the switch, then a crossover from the switch to the ISP box (or a LAN port on your router).' },
  ];
}
const score = (b) => (b.missing.length ? 0 : 1) + !!b.os + !!b.app + !!b.deviceId + !!b.power + !!b.network;

export function mountTodo(store) {
  const map = document.getElementById('map');
  const el = document.createElement('aside');
  el.className = 'todo';
  el.setAttribute('aria-label', 'To-do list');
  map.appendChild(el);
  let open = map.clientWidth >= 480; // on a phone the map is small: start folded
  let lastHtml = null; // the last render, so a repaint with nothing new keeps the buttons (and hover)
  try { const saved = localStorage.getItem(KEY); if (saved !== null) open = saved === '1'; } catch { /* no storage: use the default */ }

  el.addEventListener('click', (e) => {
    if (e.target.closest('[data-todo-toggle]')) {
      open = !open;
      try { localStorage.setItem(KEY, open ? '1' : '0'); } catch { /* fine */ }
      render(store.state);
      return;
    }
    const un = e.target.closest('[data-unwish]');
    if (un) { store.wish(un.dataset.unwish, false); return; }
    if (e.target.closest('[data-server-guide]')) { store.startServerGuide?.(); return; }
    const go = e.target.closest('[data-shop-for]');
    if (go) { store.setTab('shop'); store.set({ shopGroup: go.dataset.shopFor }); }
  });

  // credits tick up between server states: refresh the bars every second
  setInterval(() => { if (open && !document.hidden && store.state.wishlist.length) render(store.state); }, 1000);
  store.subscribe(render);
  render(store.state);

  function render(s) {
    if (!s.user) return;
    const steps = s.racks.length && store.tutorialDone ? serverSteps(s) : [];
    const stepsLeft = steps.filter((x) => !x.done).length;
    const showSteps = steps.length && stepsLeft > 0;
    const wishes = s.wishlist.map((code) => s.shop.find((r) => r.code === code && !r.seller)).filter(Boolean);
    if (!showSteps && !wishes.length) { el.hidden = true; lastHtml = null; return; }
    el.hidden = false;
    const count = stepsLeft + wishes.length;
    let body = '';
    if (open) {
      if (showSteps) {
        const left = steps.filter((x) => !x.done); // finished steps drop off the list; the count shows them
        const next = left[0];
        const guide = store.serverGuideActive ? '' : '<button class="tguide" data-server-guide data-tip="Ada walks you through building a server, step by step.">Guide me</button>';
        body += `<h4>Your first server <span>${steps.length - left.length}/${steps.length}</span></h4>${guide}<ol class="tsteps">${left.map((x) => `
          <li class="${x === next ? 'next' : ''}"><i class="ti ti-circle" aria-hidden="true"></i>
          <span>${esc(x.text)}${x === next ? `<small class="how">${esc(x.how)}</small>` : ''}</span></li>`).join('')}</ol>`;
      }
      if (wishes.length) {
        const have = store.liveCredits ? store.liveCredits() : s.user.credits;
        body += `<h4>Saving up for</h4><ul class="twishes">${wishes.map((w) => {
          const lvl = w.unlockLevel > s.user.level;
          const pct = Math.min(100, Math.floor((have / Math.max(1, w.price)) * 100));
          const state = lvl ? `Level ${w.unlockLevel} first` : pct >= 100 ? 'Ready to buy' : `${fmt(w.price - have)} to go`;
          return `<li class="${pct >= 100 && !lvl ? 'ready' : ''}"><button class="wname" data-shop-for="${esc(w.group || 'all')}" data-tip="Open the shop at ${esc(w.name)}">${esc(w.name)}</button>
            <button class="unwish" data-unwish="${esc(w.code)}" aria-label="Take ${esc(w.name)} off the list"><i class="ti ti-x" aria-hidden="true"></i></button>
            <div class="bar" role="progressbar" aria-valuenow="${pct}" aria-valuemin="0" aria-valuemax="100"><i style="width:${pct}%"></i></div>
            <small>${fmt(Math.min(have, w.price))} / ${fmt(w.price)} · ${esc(state)}</small></li>`;
        }).join('')}</ul>`;
      }
    }
    const html = `<button class="todo-head" data-todo-toggle aria-expanded="${open}"><i class="ti ti-list-check" aria-hidden="true"></i>To-do <b>${count}</b><i class="ti ${open ? 'ti-chevron-up' : 'ti-chevron-down'} chev" aria-hidden="true"></i></button>${body ? `<div class="todo-body">${body}</div>` : ''}`;
    if (html !== lastHtml) { lastHtml = html; el.innerHTML = html; } // keep the buttons (and hover) when nothing changed
  }
}
