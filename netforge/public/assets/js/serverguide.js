// The server guide: Ada walks the student through their first hand-built server. Buy the parts,
// build it on the workbench, install an operating system, pick what it hosts, then rack it and run
// its power and network cables. Each step is a few lines; the last stays up until the game state
// shows the task is done, then the next step starts (a reload picks up where they were). While the
// workshop or the rack is open, that screen shows the task instead.
// Ada offers it once, when the student can afford the first bundle; "Guide me" on the to-do list
// starts it any time. The lines live in data/tutorial.json, "serverGuide".
import { api } from './api.js';
import { loadStory, fill } from './story.js';
import { ROWS } from './game/layout.js';

const BUNDLE = 'bundle_start';

export async function mountServerGuide(store) {
  const story = await loadStory();
  const G = story.script.serverGuide;
  const seen = new Set(story.tutorial.seen || []);
  const mark = (flag) => { if (!seen.has(flag)) { seen.add(flag); api.seen(flag).catch(() => {}); } };
  let active = seen.has('srvtut:start') && !seen.has('srvtut:done');
  let idx = 0, said = -1, talking = false, glowing = null;
  let before = new Set(); // servers already online when the guide started: it's about the next one

  const builds = () => store.state.workshop?.builds || [];
  const online = (b) => b.power && b.network;
  const own = (code) => store.state.inventory.some((i) => i.code === code && i.quantity > 0);

  /* ---------- where the student is up to ---------- */
  const progress = (b) => [b.parts.board, b.parts.cpu, b.stats.gb, b.stats.drives, b.os, b.app, b.deviceId, b.power, b.network].filter(Boolean).length;
  /** The server being built: the one furthest along that wasn't online before. */
  const focus = () => builds().filter((b) => !before.has(b.id)).sort((x, y) => progress(y) - progress(x))[0] || null;
  /** Its rack, or the rack it should go in. */
  function rack(b) {
    const s = store.state, dev = b?.deviceId && s.devices.find((d) => d.id === b.deviceId);
    if (dev) return store.rackAt(dev.tile_x, dev.tile_y);
    return (s.rackView && store.rackAt(s.rackView.x, s.rackView.y)) || s.racks.find((r) => r.powered) || s.racks[0] || null;
  }
  const linked = (b) => store.state.cables.some((c) => c.status === 'up' && c.kind !== 'power' && (c.a_device_id === b.deviceId || c.b_device_id === b.deviceId));
  const GOALS = {
    parts: (b) => !!b || store.state.inventory.some((i) => i.partKind === 'chassis' && i.quantity > 0),
    start: (b) => !!b,
    board: (b) => !!b?.parts.board,
    cpu: (b) => !!b?.parts.cpu,
    ram: (b) => b?.stats.gb > 0,
    drive: (b) => b?.stats.drives > 0,
    os: (b) => !!b?.os,
    app: (b) => !!b?.app,
    open: () => !!store.state.rackView,
    pdu: (b, r) => !!r?.powered,
    switch: (b, r) => !!r && store.rackContents(r).some((d) => d.sprite === 'switch1u'),
    rack: (b) => !!b?.deviceId,
    rear: () => store.state.rackView?.face === 'rear',
    power: (b) => !!b?.power,
    data: (b) => !!b?.deviceId && linked(b),
    online: (b) => !!b && online(b),
  };
  /** Is step i done? The look-at-it steps (open, rear) also count once the step after them is. */
  function stepDone(i) {
    const b = focus(), r = rack(b), g = G.steps[i].goal;
    return GOALS[g](b, r) || ((g === 'open' || g === 'rear') && GOALS[G.steps[i + 1].goal](b, r));
  }

  /* ---------- running it ---------- */
  store.serverGuideActive = active;
  store.startServerGuide = start;
  store.stopServerGuide = stop;
  store.subscribe(() => tick());
  setInterval(tick, 1000);
  tick();

  function start() {
    mark('srvtut:offer');
    mark('srvtut:start');
    before = new Set(builds().filter(online).map((b) => b.id));
    active = store.serverGuideActive = true;
    idx = 0; said = -1;
    store.set({}); // redraw the to-do list without its "Guide me" button
    tick();
  }

  function stop() {
    if (!active) return;
    active = store.serverGuideActive = false;
    store.set({ guideRack: null, guideTask: null });
    store.log('info', 'Guide stopped. “Guide me” on your to-do list starts it again.');
  }

  async function finish() {
    active = store.serverGuideActive = false;
    mark('srvtut:done');
    store.set({ guideRack: null, guideTask: null });
    talking = true;
    await store.talk(G.done);
    talking = false;
  }

  async function tick() {
    glow();
    const s = store.state;
    if (!s.user || !s.workshop || !store.talk) return;
    if (!active) { if (!talking) offer(); return; }
    while (idx < G.steps.length && stepDone(idx)) idx++;
    if (idx >= G.steps.length) { if (!talking) finish(); return; }
    const step = G.steps[idx], at = idx;
    // point at the rack on the map while it's closed and the work is inside it (not for the last cable, out on the map)
    const r = step.rack ? rack(focus()) : null;
    const want = r && !s.rackView ? { x: r.x, y: r.y } : null;
    if (JSON.stringify(want) !== JSON.stringify(s.guideRack ?? null)) { store.set({ guideRack: want }); return; }
    if (s.guideTask?.at !== at) {
      store.set({ guideTask: { at, say: fill(story, step.say.map((l) => l[1]).join(' '), s.user.name || 'you'), task: step.task } });
      return;
    }
    // Ada's speech box is on the map: while the workshop or the rack covers it, the task shows there instead
    if (talking || s.workshopOpen || s.pcOpen || s.rackView || said === at) return;
    said = at;
    talking = true;
    const top = !!r && r.y >= ROWS / 2;
    const res = await store.talk(step.say, {}, { skipLabel: 'Stop the guide', task: step.task, top, waitUntil: () => !active || idx !== at || stepDone(at) });
    talking = false;
    if (res === 'skipped') { stop(); return; }
    tick();
  }

  /** Ada offers the guide once, when the first bundle is affordable (or a case is already bought). */
  async function offer() {
    const s = store.state;
    if (seen.has('srvtut:offer') || !store.tutorialDone || !s.racks.length || s.workshopOpen || s.pcOpen || s.rackView || s.busy
      || store.placingItem() || s.cableDraft || builds().some(online)) return;
    const row = s.shop.find((r) => r.code === BUNDLE), have = store.liveCredits ? store.liveCredits() : s.user.credits;
    if (!GOALS.parts(focus()) && !(row && have >= row.price)) return;
    mark('srvtut:offer');
    talking = true;
    const res = await store.talk(G.offer, {}, { skipLabel: 'Maybe later', choices: [{ label: 'Show me', value: 'yes' }, { label: 'Maybe later', value: 'no' }] });
    talking = false;
    if (res === 'yes') start();
    else store.log('info', 'Any time: “Guide me” on your to-do list starts the server guide.');
  }

  /** Makes the control for the current step glow (the first of its targets that's on screen). */
  function glow() {
    const step = active && store.state.guideTask ? G.steps[idx] : null;
    const pick = (list) => { // the first one on screen; among empty U, the one at the end of the rack the step wants
      const shown = list.filter((e) => e.offsetParent !== null);
      if (shown[0]?.dataset.u && step.u) shown.sort((a, b) => (step.u === 'top' ? b.dataset.u - a.dataset.u : a.dataset.u - b.dataset.u));
      return shown[0];
    };
    const el = step?.glow ? step.glow.split(',').map((q) => pick([...document.querySelectorAll(q.trim())])).find(Boolean) : null;
    if (el === glowing && el?.classList.contains('guide-glow')) return;
    glowing?.classList.remove('guide-glow');
    el?.classList.add('guide-glow');
    glowing = el;
  }
}
