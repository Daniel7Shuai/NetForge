// Makes earning visible: the wallet in the middle of the top bar counts up every moment,
// and every device that's earning pops a little "+credits" coin as the money comes in.
// The server stays the bank: these only animate between its updates, and every state
// it sends resets the count to the real balance.
import { fmt, full, rate } from './money.js';
import { devicePixel } from './game/MapScene.js';
import { TILE, COLS, ROWS } from './game/layout.js';

const reduceMotion = matchMedia('(prefers-reduced-motion: reduce)').matches;
const POP_EVERY = 3000; // ms between coins from one device

export function mountEconomy(store) {
  const amount = document.getElementById('credits');
  const rateEl = document.getElementById('income');
  const wallet = document.getElementById('wallet');
  const layer = document.getElementById('coins');

  // the balance the server last sent, and when we got it
  let base = 0, perSec = 0, at = performance.now(), shown = -1;

  store.subscribe(sync);
  // the game state is usually loaded before this mounts, so draw it straight away
  queueMicrotask(() => sync(store.state));

  function sync(s) {
    if (!s.user) return;
    const serverPerSec = s.progress?.income?.perSec ?? 0;
    if (s.user.credits !== base || serverPerSec !== perSec) {
      const ahead = live() - s.user.credits;
      base = s.user.credits;
      at = performance.now();
      // The count may already be a moment past the server's figure (it only pays whole credits).
      // Carry on from where the wallet is rather than stepping back. Real spending is a bigger
      // drop than a couple of seconds' income, so that still shows at once.
      if (ahead > 0 && serverPerSec > 0 && serverPerSec === perSec && ahead <= perSec * 3) {
        at -= (ahead / perSec) * 1000;
      }
      perSec = serverPerSec;
      draw();
    }
    rateEl.querySelector('span').textContent = `+${rate(perSec)}`;
    rateEl.classList.toggle('idle', perSec <= 0);
    const online = s.progress?.income?.devices || [];
    wallet.dataset.tip = perSec > 0
      ? `Your credits. Your network earns ${rate(perSec)} from ${online.length} device${online.length === 1 ? '' : 's'} online: ${online.join(', ')}.${s.progress.income.salaries > 0 ? ` That’s after ${rate(s.progress.income.salaries)} in salaries (staff, H).` : ''} Spend credits in the shop (B).`
      : s.progress?.income?.salaries > 0 ? `Your credits. Your staff’s salaries (${rate(s.progress.income.salaries)}) and the bill take everything your network makes. See your team (H).` : 'Your credits. Nothing is earning yet: link a device to the ISP box with a cable and it starts earning every second.';
  }

  /** Current balance, counting up since the server's last word. */
  const live = () => Math.floor(base + perSec * ((performance.now() - at) / 1000));
  store.liveCredits = live;

  function draw() {
    const v = live();
    if (v === shown) return;
    shown = v;
    amount.textContent = fmt(v, 4); // four figures, so it visibly counts up
    amount.title = `${full(v)} credits`;
  }
  // a few frames a second is enough to look alive without burning battery
  setInterval(() => { if (!document.hidden) draw(); }, 120);

  /* ---- coins popping out of earning gear: one per device, or one per row of racks side by side ---- */
  const lastPop = new Map(); // group key -> time of its last coin
  function groups() {
    const out = [], rows = new Map();
    for (const d of store.state.devices || []) {
      if (!(d.earning > 0)) continue;
      const px = devicePixel(d);
      if (d.rackU == null) { out.push({ key: `d${d.id}`, x0: px.x, x1: px.x + px.w, y: px.y, earning: d.earning }); continue; }
      const k = `${d.tile_x},${d.tile_y}`;
      const r = rows.get(k) || { tx: d.tile_x, ty: d.tile_y, x0: px.x, x1: px.x + px.w, y: px.y, earning: 0 };
      r.earning += d.earning;
      r.y = Math.min(r.y, px.y);
      rows.set(k, r);
    }
    const racks = [...rows.values()].sort((a, b) => a.ty - b.ty || a.tx - b.tx);
    for (const r of racks) {
      const prev = out[out.length - 1];
      if (prev?.ty === r.ty && prev.lastTx === r.tx - 1) {
        prev.x1 = r.x1; prev.y = Math.min(prev.y, r.y); prev.earning += r.earning; prev.lastTx = r.tx;
      } else out.push({ key: `r${r.tx},${r.ty}`, ty: r.ty, lastTx: r.tx, x0: r.x0, x1: r.x1, y: r.y, earning: r.earning });
    }
    return out;
  }
  setInterval(() => {
    if (document.hidden || store.state.learnOpen || store.state.socialOpen || store.state.staffOpen || store.state.workshopOpen || store.state.pcOpen) return;
    const now = performance.now();
    for (const g of groups()) {
      // the first time a group is seen, stagger its start so coins don't all pop at once
      if (!lastPop.has(g.key)) lastPop.set(g.key, now - POP_EVERY * ((lastPop.size % 7) / 7));
      if (now - lastPop.get(g.key) < POP_EVERY) continue;
      lastPop.set(g.key, now);
      popCoin(g, g.earning * (POP_EVERY / 1000));
    }
  }, 250);

  function popCoin(g, amountEarned) {
    const el = document.createElement('div');
    el.className = 'coin-pop' + (reduceMotion ? ' still' : '');
    el.setAttribute('aria-hidden', 'true');
    el.innerHTML = `<i class="ti ti-coin"></i>+${fmt(amountEarned)}`;
    el.style.left = `${((g.x0 + g.x1) / 2 / (COLS * TILE)) * 100}%`;
    el.style.top = `${(g.y / (ROWS * TILE)) * 100}%`;
    layer.append(el);
    el.addEventListener('animationend', () => el.remove());
    setTimeout(() => el.remove(), 2500); // in case the animation never runs
  }
}
