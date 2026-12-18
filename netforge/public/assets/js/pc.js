// Your computer: every place has a desk with a PC on it (and a workbench for building servers).
// Click the desk (or press P) and you walk over and sit down: its desktop has an app for each
// part of the game that isn't the map itself: Learn, the server manager, the OS installer, staff,
// your guild, leaderboards, power and bills, places, guides and your profile.
// Apps open their usual panel over the desktop, or a window on it (the shop, investors, power, places,
// music, profile, the terminal list); close it and you're back at the desktop. Esc leaves.
import { fmt } from './money.js';
import { $, esc } from './util.js';

// the top bar's panels open as windows on the desktop: [its button, its panel, window title, icon]
const HOSTED = {
  phone: ['#phone-btn', 'phone', 'Investors', 'ti-chart-line'],
  power: ['[aria-controls="facility"]', 'facility', 'Power & Bills', 'ti-bolt'],
  places: ['#place-btn', 'places', 'Places', 'ti-map-pin'],
  music: ['#music-btn', 'music-panel', 'Music', 'ti-music'],
  profile: ['#menu-btn', 'menu', 'Profile', 'ti-user-circle'],
};

export function mountPC(store) {
  const panel = $('pc');
  const guides = $('pc-guides');
  const shop = $('pc-shop');
  const host = $('pc-host');
  let next = null;      // an app to open once you sit down (B walks you to the computer, then the shop opens)
  let hosted = null;    // { el, home, before, watch }: a top-bar panel shown in the host window

  const others = () => { const s = store.state; return s.learnOpen || s.socialOpen || s.staffOpen || s.workshopOpen || s.termOpen || s.attackOpen; };

  function open() {
    if (store.state.learnOpen) { store.log('warn', 'Finish or quit the questions in Learn first.'); return; }
    if (store.state.attackOpen || store.state.cutsceneOpen) return;
    if (store.state.rackView) store.closeRack();
    store.closeWorkshop?.();
    panel.hidden = false;
    store.set({ pcOpen: true, uiFocus: true, selectedItem: null, picker: null, rackMenu: null, cableDraft: null, tool: 'select', tab: null });
    tick();
    $('pc-close').focus();
    const app = next;
    next = null;
    if (app) APPS[app]?.();
  }
  function close() {
    if (panel.hidden) return;
    panel.hidden = true;
    guides.hidden = true;
    shop.hidden = true;
    unhost();
    store.set({ pcOpen: false, uiFocus: !!others() });
  }
  store.openPC = open;
  store.closePC = close;
  /** The shop (B, and "buy it" links everywhere): on the computer, so walk over to it first. */
  store.openShop = () => {
    if (!panel.hidden) { showShop(); return; }
    next = 'shop';
    if (store.scene?.walkToFixture) store.scene.walkToFixture('pcdesk'); else open();
    setTimeout(() => { if (panel.hidden) next = null; }, 8000); // didn't get there: forget it
  };

  /* ---------- windows ---------- */
  function only(win) { // one window at a time on this small screen
    for (const w of [guides, shop]) if (w !== win) w.hidden = true;
    if (win !== host) unhost();
  }
  function showShop() { only(shop); shop.hidden = false; $('pane-shop').scrollTop = 0; }

  /** Moves a top-bar panel into the host window (opening it first), and back out when it closes. */
  function hostPanel(key) {
    const [btn, id, title, icon] = HOSTED[key];
    only(host);
    const el = $(id);
    if (!el) return;
    setTimeout(() => { // a tick later: the click that opened the app would close the panel again
      if (el.hidden) document.querySelector(btn)?.click();
      if (el.hidden) return;
      unhost();
      hosted = { el, home: el.parentNode, before: el.nextSibling };
      $('pc-host-body').replaceChildren(el);
      el.classList.add('in-pc');
      showHost(title, icon);
      hosted.watch = new MutationObserver(() => { if (el.hidden) unhost(); });
      hosted.watch.observe(el, { attributes: true, attributeFilter: ['hidden'] });
    });
  }
  function showHost(title, icon) {
    $('pc-host-title').textContent = title;
    $('pc-host-ico').className = `ti ${icon}`;
    host.hidden = false;
  }
  function unhost() {
    if (hosted) {
      const { el, home, before, watch } = hosted;
      hosted = null;
      watch?.disconnect();
      el.classList.remove('in-pc');
      if (!el.hidden) el.hidden = true;
      home.insertBefore(el, before);
      document.querySelectorAll(`[aria-controls="${el.id}"]`).forEach((b) => b.setAttribute('aria-expanded', 'false'));
    }
    host.hidden = true;
  }

  /** Terminal: the routers and switches plugged into this place's desk computer over console cables. */
  function terminal() {
    const s = store.state;
    const pc = s.devices.find((d) => d.item_code === 'desk_pc');
    const ends = !pc ? [] : s.cables.filter((c) => c.kind === 'console' && (c.a_device_id === pc.id || c.b_device_id === pc.id))
      .map((c) => s.devices.find((d) => d.id === (c.a_device_id === pc.id ? c.b_device_id : c.a_device_id))).filter((d) => d?.cli);
    if (ends.length === 1) { close(); store.openTerminal(ends[0].id); return; }
    only(host);
    unhost();
    $('pc-host-body').innerHTML = ends.length
      ? `<p class="pc-note">Pick a device to configure.</p>${ends.map((d) => `<button type="button" class="pc-guide" data-pc-term="${d.id}"><i class="ti ti-${d.sprite === 'switch1u' ? 'switch-horizontal' : 'router'}" aria-hidden="true"></i><span>${esc(d.label)}<small>${d.configured ? 'Configured and saved' : 'Not configured yet'}</small></span></button>`).join('')}`
      : `<p class="pc-note">Nothing is plugged into this computer yet.</p>
         <ol class="pc-steps"><li>Buy a console cable in the shop, and a Cisco router or switch.</li>
         <li>Pick the cable tool (C) and the console cable.</li>
         <li>Click the tower on your desk, choose a Con port, then click the router or switch and choose its Con0.</li>
         <li>Come back here and open the Terminal.</li></ol>`;
    showHost('Terminal', 'ti-terminal-2');
  }

  const APPS = {
    shop: showShop,
    servers: () => store.openWorkshop?.('servers'),
    os: () => store.openWorkshop?.('os'),
    board: () => store.openSocial?.('board'),
    power: () => hostPanel('power'),
    phone: () => hostPanel('phone'),
    places: () => hostPanel('places'),
    music: () => hostPanel('music'),
    profile: () => hostPanel('profile'),
    security: () => setTimeout(() => document.querySelector('#security')?.click()),
    terminal,
    guides: () => { const show = guides.hidden; only(guides); guides.hidden = !show; },
  };
  panel.addEventListener('click', (e) => {
    const app = e.target.closest('[data-app-pc]');
    if (app) APPS[app.dataset.appPc]?.();
    const g = e.target.closest('[data-pc-guide]');
    if (g?.dataset.pcGuide === 'server') { close(); store.startServerGuide?.(); }
    if (g?.dataset.pcGuide === 'intro') { close(); $('intro-replay')?.click(); }
    const term = e.target.closest('[data-pc-term]');
    if (term) { close(); store.openTerminal(Number(term.dataset.pcTerm)); }
    if (e.target.closest('#pc-guides-close')) guides.hidden = true;
    if (e.target.closest('#pc-shop-close')) shop.hidden = true;
    if (e.target.closest('#pc-host-close')) unhost();
  });
  $('pc-close').addEventListener('click', close);
  // the rail: walk to the computer desk (P) or the workbench (N)
  document.querySelector('[data-open-pc]')?.addEventListener('click', () => (store.state.pcOpen ? close() : store.scene?.walkToFixture('pcdesk')));
  document.querySelector('[data-open-bench]')?.addEventListener('click', () => store.scene?.walkToFixture('workbench'));

  // Esc closes the top window on the desktop, then leaves the PC (an app panel over it goes first)
  addEventListener('keydown', (e) => {
    if (panel.hidden || e.key !== 'Escape' || others()) return;
    if (!guides.hidden) { guides.hidden = true; return; }
    if (!shop.hidden) { shop.hidden = true; return; }
    if (!host.hidden) { unhost(); return; }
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
    // Ada's guide: its task stays in sight while you're at the computer
    const task = store.serverGuideActive && s.guideTask?.task;
    $('pc-task').hidden = !task;
    if (task) $('pc-task').querySelector('span').textContent = task;
  });

  function tick() {
    if (panel.hidden) return;
    const d = new Date();
    $('pc-clock').textContent = d.toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' });
    $('pc-credits').textContent = fmt(store.state.user?.credits ?? 0);
  }
  setInterval(tick, 15000);
}
