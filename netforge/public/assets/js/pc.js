// Your computer: every place has a desk with a PC on it (and a workbench for building servers).
// Click the desk (or press P) and you walk over and sit down: its desktop has an app for each
// part of the game that isn't the map itself: Learn, the server manager, the OS installer, staff,
// your guild, leaderboards, power and bills, places, guides and your profile.
// Apps open their usual panel over the desktop; close it and you're back at the desktop. Esc leaves.
import { fmt } from './money.js';
import { $ } from './util.js';

// what each app does: open a panel, or press a button in the top bar (a tick later, so the click
// that opened it doesn't close it again)
const topbar = (sel) => () => setTimeout(() => document.querySelector(sel)?.click());

export function mountPC(store) {
  const panel = $('pc');
  const guides = $('pc-guides');

  const others = () => { const s = store.state; return s.learnOpen || s.socialOpen || s.staffOpen || s.workshopOpen || s.termOpen || s.attackOpen; };

  function open() {
    if (store.state.learnOpen) { store.log('warn', 'Finish or quit the questions in Learn first.'); return; }
    if (store.state.attackOpen || store.state.cutsceneOpen) return;
    if (store.state.rackView) store.closeRack();
    store.closeWorkshop?.();
    panel.hidden = false;
    store.set({ pcOpen: true, uiFocus: true, selectedItem: null, picker: null, rackMenu: null, cableDraft: null, tool: 'select' });
    tick();
    $('pc-close').focus();
  }
  function close() {
    if (panel.hidden) return;
    panel.hidden = true;
    guides.hidden = true;
    store.set({ pcOpen: false, uiFocus: !!others() });
  }
  store.openPC = open;
  store.closePC = close;

  const APPS = {
    shop: () => { close(); store.setTab('shop'); },
    servers: () => store.openWorkshop?.('servers'),
    os: () => store.openWorkshop?.('os'),
    board: () => store.openSocial?.('board'),
    power: topbar('[aria-controls="facility"]'),
    phone: topbar('#phone-btn'),
    places: topbar('#place-btn'),
    security: topbar('#security'),
    music: topbar('#music-btn'),
    profile: topbar('#menu-btn'),
    guides: () => { guides.hidden = !guides.hidden; },
  };
  panel.addEventListener('click', (e) => {
    const app = e.target.closest('[data-app-pc]');
    if (app) APPS[app.dataset.appPc]?.();
    const g = e.target.closest('[data-pc-guide]');
    if (g?.dataset.pcGuide === 'server') { close(); store.startServerGuide?.(); }
    if (g?.dataset.pcGuide === 'intro') { close(); $('intro-replay')?.click(); }
    if (e.target.closest('#pc-guides-close')) guides.hidden = true;
  });
  $('pc-close').addEventListener('click', close);
  // the rail: walk to the computer desk (P) or the workbench (N)
  document.querySelector('[data-open-pc]')?.addEventListener('click', () => (store.state.pcOpen ? close() : store.scene?.walkToFixture('pcdesk')));
  document.querySelector('[data-open-bench]')?.addEventListener('click', () => store.scene?.walkToFixture('workbench'));

  // Esc leaves the PC, unless one of its apps is open: then Esc closes that app first
  addEventListener('keydown', (e) => {
    if (panel.hidden || e.key !== 'Escape' || others()) return;
    if (!guides.hidden) { guides.hidden = true; return; }
    close();
  }, true);

  // anything that takes you off the map closes the PC: travelling, a cut-scene, an attack
  let where = null;
  store.subscribe((s) => {
    if (panel.hidden) { where = s.user?.location; return; }
    if ((where && s.user?.location !== where) || s.cutsceneOpen) { close(); return; }
    // an app closing hands the focus back to the map: not while you're still at the PC
    if (!s.uiFocus) queueMicrotask(() => { if (!panel.hidden) store.set({ uiFocus: true }); });
    $('pc-credits').textContent = fmt(s.user?.credits ?? 0);
  });

  function tick() {
    if (panel.hidden) return;
    const d = new Date();
    $('pc-clock').textContent = d.toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' });
    $('pc-credits').textContent = fmt(store.state.user?.credits ?? 0);
  }
  setInterval(tick, 15000);
}
