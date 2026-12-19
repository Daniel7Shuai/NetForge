// The Phaser scene: draws the current location, devices, cables and the player,
// and turns keyboard/pointer input into store actions. It holds no game rules.
import * as layout from './layout.js';
import * as art from './art.js';
import { rackCabinet, rackBand } from './device-art.js';

const { TILE } = layout;
// the map's size depends on the place (read when the scene starts, after setLocation)
const mapW = () => layout.COLS * TILE, mapH = () => layout.ROWS * TILE;
const reduceMotion = matchMedia('(prefers-reduced-motion: reduce)').matches;
const LED_COLORS = [0x7cff6b, 0x2be3ff, 0xffb43d];

/** Where a device's sprite is drawn and its visible box, in map pixels. */
export function devicePixel(dev) {
  if (dev.rackU != null) { // mounted in a rack: its band in the cabinet (2px per U, U1 at the bottom)
    const { top, h } = rackBand(dev.rackU, dev.size);
    return { x: dev.tile_x * TILE + 3, y: dev.tile_y * TILE + top, w: 10, h };
  }
  const s = art.SPRITES[dev.sprite] || art.SPRITES.tower;
  return { x: dev.tile_x * TILE + s.off[0], y: dev.tile_y * TILE + s.off[1], w: s.box[0], h: s.box[1] };
}

/** Where a cable plugs into a device, nudged per port so neighbouring cables don't overlap. */
export function portAnchor(dev, portName) {
  if (dev.rackU != null) { // cables leave a rack from the unit's band
    const px = devicePixel(dev);
    const i = Math.max(0, (dev.ports || []).findIndex((p) => p.name === portName));
    return { x: px.x + 1 + (i % 8), y: px.y + px.h - 1 };
  }
  const s = art.SPRITES[dev.sprite] || art.SPRITES.tower;
  const px = devicePixel(dev);
  const i = Math.max(0, (dev.ports || []).findIndex((p) => p.name === portName));
  const spread = Math.min(s.box[0] - 4, 10);
  const nudge = dev.ports && dev.ports.length > 1 ? Math.round((i / (dev.ports.length - 1) - 0.5) * spread) : 0;
  return { x: px.x + s.port[0] + nudge, y: px.y + s.port[1] };
}

/** Cable path: down from each port to a shared floor line, then across. */
export function cableRoute(a, b, devA, devB, lane) {
  const bottom = (d) => (d.tile_y + d.height) * TILE;
  const floorY = Math.max(bottom(devA), bottom(devB)) + 5 + (lane % 4) * 2;
  return [[a.x, a.y], [a.x, floorY], [b.x, floorY], [b.x, b.y]];
}

const STATUS_COLOR = { up: 0x7cff6b, down: 0xff3d9a, negotiating: 0xffb43d };

function alongRoute(pts, f) {
  const segs = [];
  let total = 0;
  for (let i = 1; i < pts.length; i++) { const d = Math.hypot(pts[i][0] - pts[i - 1][0], pts[i][1] - pts[i - 1][1]); segs.push(d); total += d; }
  let s = f * total;
  for (let i = 0; i < segs.length; i++) {
    if (s <= segs[i]) { const k = segs[i] ? s / segs[i] : 0; return [pts[i][0] + (pts[i + 1][0] - pts[i][0]) * k, pts[i][1] + (pts[i + 1][1] - pts[i][1]) * k]; }
    s -= segs[i];
  }
  return pts[pts.length - 1];
}

export class MapScene extends Phaser.Scene {
  constructor(store) {
    super('map');
    this.store = store;
    this.sprites = new Map();
    this.moving = false;
  }

  create() {
    this.makeTextures();
    this.roomImg = this.add.image(0, 0, 'room').setOrigin(0).setDepth(-1000);
    this.cablesG = this.add.graphics().setDepth(1);  // cables run along the floor...
    this.furnImg = this.add.image(0, 0, 'furniture').setOrigin(0).setDepth(2); // ...under desks, tables and benches
    this.slotsG = this.add.graphics().setDepth(3);
    this.ledsG = this.add.graphics().setDepth(5000);
    this.linksG = this.add.graphics().setDepth(5100);
    this.ghost = this.add.image(0, 0, 'tower').setOrigin(0).setDepth(5500).setVisible(false);
    this.hoverG = this.add.graphics().setDepth(6000);
    this.guideG = this.add.graphics().setDepth(6050); // the rack the rack-building guide points at
    this.add.image(0, 0, 'vignette').setOrigin(0).setDepth(9000);
    this.fans = art.fansFor(layout.LOC);
    this.store.scene = this;

    const { pos_x, pos_y } = this.store.state.user;
    this.tile = { x: pos_x, y: pos_y };
    // the player: point-and-click, with idle (breathing) and walking animations
    this.anims.create({ key: 'idle', frames: [{ key: 'player-idle0' }, { key: 'player-idle1' }], frameRate: 2, repeat: -1 });
    this.anims.create({ key: 'walk', frames: [{ key: 'player-walk1' }, { key: 'player-walk0' }, { key: 'player-walk2' }, { key: 'player-walk0' }], frameRate: 9, repeat: -1 });
    this.player = this.add.sprite(0, 0, 'player-idle0').setOrigin(0.5, 1);
    if (!reduceMotion) this.player.play('idle');
    this.anims.create({ key: 'b-idle', frames: [{ key: 'broker-idle0' }, { key: 'broker-idle1' }], frameRate: 2, repeat: -1 });
    this.anims.create({ key: 'b-walk', frames: [{ key: 'broker-walk1' }, { key: 'broker-walk0' }, { key: 'broker-walk2' }, { key: 'broker-walk0' }], frameRate: 9, repeat: -1 });
    this.walkId = 0;
    this.npc = null;
    this.placePlayer();

    this.input.on('pointermove', (p) => this.hover(p));
    this.input.on('pointerout', () => this.clearHover());
    this.input.on('pointerdown', (p) => this.click(p));
    this.input.mouse?.disableContextMenu(); // right-click opens a rack's front/rear menu instead

    this.store.subscribe(() => this.sync());
    this.sync();
  }

  makeTextures() {
    const tex = (key, w, h, draw) => {
      if (this.textures.exists(key)) this.textures.remove(key);
      const t = this.textures.createCanvas(key, w, h);
      draw(t.getContext());
      t.refresh();
    };
    tex('room', mapW(), mapH(), (c) => art.drawRoom(c, layout.LOC_CODE, layout.LOC, false));
    tex('furniture', mapW(), mapH(), (c) => art.drawRoomFurniture(c, layout.LOC));
    tex('vignette', mapW(), mapH(), art.vignette);
    for (const pose of art.PLAYER_FRAMES) {
      tex(`player-${pose}`, art.PLAYER_SIZE.w, art.PLAYER_SIZE.h, (c) => art.playerFrame(c, this.store.state.user?.avatar, pose));
      tex(`broker-${pose}`, art.PLAYER_SIZE.w, art.PLAYER_SIZE.h, (c) => art.playerFrame(c, 'broker', pose));
    }
    for (const role of Object.keys(art.STAFF_ROLES)) {
      art.STAFF_LOOKS.forEach((_, i) => {
        const key = `staff-${role}-${i}`;
        for (const pose of art.PLAYER_FRAMES) tex(`${key}-${pose}`, art.PLAYER_SIZE.w, art.PLAYER_SIZE.h, (c) => art.playerFrame(c, key, pose));
      });
    }
    tex('wrench', 7, 7, (c) => { // staff at work: a little wrench over their head
      c.fillStyle = '#05070d'; c.fillRect(0, 0, 7, 7);
      c.fillStyle = '#ffc93d'; c.fillRect(1, 4, 2, 2); c.fillRect(2, 3, 2, 2); c.fillRect(3, 2, 2, 2); c.fillRect(4, 1, 2, 1); c.fillRect(5, 1, 1, 2);
    });
    tex('bubble', 9, 8, (c) => { // a "psst" speech bubble
      c.fillStyle = '#05070d'; c.fillRect(0, 0, 9, 6); c.fillRect(2, 6, 2, 2);
      c.fillStyle = '#ffb43d'; c.fillRect(1, 1, 7, 4); c.fillRect(2, 5, 1, 1);
      c.fillStyle = '#05070d'; for (const x of [2, 4, 6]) c.fillRect(x, 3, 1, 1);
    });
    for (const [name, s] of Object.entries(art.SPRITES)) tex(`dev-${name}`, s.w, s.h, s.draw);
    for (const [type, [w, h]] of Object.entries(art.FURNITURE_PX)) tex(`furn-${type}`, w, h, (c) => art.drawFurniture(c, type, 0, 0));
  }

  /* ---------- state -> picture ---------- */

  sync() {
    const { devices } = this.store.state;
    this.blocked = layout.staticBlocked();
    const seen = new Set();
    for (const dev of devices) {
      if (dev.rackU != null) continue; // drawn inside its rack cabinet
      seen.add(dev.id);
      const px = devicePixel(dev);
      let s = this.sprites.get(dev.id);
      if (!s) {
        s = this.add.image(px.x, px.y, `dev-${dev.sprite}`).setOrigin(0);
        this.sprites.set(dev.id, s);
        if (this.ready && !reduceMotion) {
          // the one placement moment: drop into place
          s.setAlpha(0).setY(px.y - 6);
          this.tweens.add({ targets: s, y: px.y, alpha: 1, duration: 260, ease: 'Expo.easeOut' });
        }
      } else {
        s.setPosition(px.x, px.y);
      }
      s.setDepth(px.y + px.h);
      for (let i = 0; i < dev.height; i++) this.blocked.add(`${dev.tile_x},${dev.tile_y + i}`);
    }
    for (const [id, s] of this.sprites) if (!seen.has(id)) { s.destroy(); this.sprites.delete(id); }
    const sig = devices.map((d) => `${d.id}:${d.tile_x},${d.tile_y}`).join('|') + '#' + layout.USER_FURNITURE.map((f) => `${f.id}:${f.x},${f.y}`).join('|');
    if (sig !== this.devSig) { this.devSig = sig; this.redrawRoom(devices); }
    this.syncRacks();
    this.syncStaff();
    this.drawCables();
    this.drawSlots();
    if (this.lastTile) this.hoverTile(this.lastTile);
    this.ready = true;
  }

  /** Draws every rack cabinet, with what's mounted in it, and redraws one when its contents change. */
  syncRacks() {
    this.rackImgs ??= new Map();
    const { racks = [] } = this.store.state;
    const keep = new Set();
    for (const r of racks) {
      const key = `${r.x},${r.y}`;
      keep.add(key);
      const units = this.store.rackContents(r).map((d) => ({ u: d.rackU, size: d.size, sprite: d.sprite }));
      const sig = (r.powered ? 'P' : '-') + units.map((u) => `${u.u}:${u.size}:${u.sprite}`).join('|');
      let img = this.rackImgs.get(key);
      const tex = `rackcab-${r.x}-${r.y}`;
      if (!img || img.sig !== sig) {
        if (this.textures.exists(tex)) this.textures.remove(tex);
        const t = this.textures.createCanvas(tex, 16, 33);
        rackCabinet(t.getContext(), units, r.powered, r.size);
        t.refresh();
        if (img) img.setTexture(tex);
        else { img = this.add.image(r.x * TILE, r.y * TILE, tex).setOrigin(0).setDepth(r.y * TILE + 32); this.rackImgs.set(key, img); }
        img.sig = sig;
      }
      for (const [tx, ty] of layout.footprintTiles('rack', r.x, r.y)) this.blocked.add(`${tx},${ty}`); // a cabinet stands on its bottom tile
    }
    for (const [key, img] of this.rackImgs) if (!keep.has(key)) { img.destroy(); this.rackImgs.delete(key); }
  }

  rackAt(tile) { return this.store.rackCovering(tile); }

  redrawRoom(devices) {
    const t = this.textures.get('furniture');
    const c = t.getContext();
    art.drawRoomFurniture(c, layout.LOC);
    for (const f of layout.USER_FURNITURE) art.drawFurniture(c, f.type, f.x, f.y); // what the student bought and placed
    // office desks light up their monitor when a PC sits beside them
    for (const d of layout.furnitureOf('desk')) {
      if (devices.some((v) => v.sprite === 'tower' && v.tile_x === d.x + 3 && v.tile_y === d.y)) art.monitorOn(c, d.x, d.y);
    }
    t.refresh();
  }

  /** Works out each cable's route in map pixels from the two devices' current positions. */
  routes() {
    const byId = new Map(this.store.state.devices.map((d) => [d.id, d]));
    return this.store.state.cables.map((cab, lane) => {
      const da = byId.get(cab.a_device_id), db = byId.get(cab.b_device_id);
      if (!da || !db) return null;
      if (da.rackU != null && db.rackU != null && da.tile_x === db.tile_x && da.tile_y === db.tile_y) return null;
      const a = portAnchor(da, cab.a_port), b = portAnchor(db, cab.b_port);
      return { cab, a, b, pts: cableRoute(a, b, da, db, lane) };
    }).filter(Boolean);
  }

  drawCables() {
    const g = this.cablesG;
    g.clear();
    for (const { cab, pts } of this.routes()) {
      const v = pts.map(([x, y]) => new Phaser.Math.Vector2(x + 0.5, y + 0.5));
      const color = Phaser.Display.Color.HexStringToColor(art.CABLE_COLORS[cab.kind] || art.C.cyan).color;
      g.lineStyle(3, 0x000000, 0.55).strokePoints(v);
      if (cab.kind === 'crossover') {
        // dashed, like Packet Tracer's crossover cable
        for (let i = 1; i < v.length; i++) {
          const a = v[i - 1], b = v[i], len = Phaser.Math.Distance.BetweenPoints(a, b);
          for (let s = 0; s < len; s += 5) {
            const t0 = s / len, t1 = Math.min(1, (s + 3) / len);
            g.lineStyle(1, color, 1).lineBetween(a.x + (b.x - a.x) * t0, a.y + (b.y - a.y) * t0, a.x + (b.x - a.x) * t1, a.y + (b.y - a.y) * t1);
          }
        }
      } else {
        g.lineStyle(1, color, cab.status === 'down' ? 0.6 : 1).strokePoints(v);
      }
    }
  }

  /** Link lights at both ends, data pulses on live links, and the cable in hand. */
  drawLinks(t) {
    const g = this.linksG;
    g.clear();
    const fresh = this.store.state.freshCables || {};
    for (const { cab, a, b, pts } of this.routes()) {
      const negotiating = fresh[cab.id] && Date.now() - fresh[cab.id] < 1800;
      const status = negotiating ? 'negotiating' : cab.status;
      const on = status !== 'negotiating' || Math.floor(t * 6) % 2 === 0 || reduceMotion;
      for (const p of [a, b]) {
        g.fillStyle(0x05070d, 1).fillRect(p.x - 1, p.y - 1, 3, 3);
        if (on) g.fillStyle(STATUS_COLOR[status], 1).fillRect(p.x, p.y, 1, 1);
      }
      if (status === 'up' && !reduceMotion) {
        const at = alongRoute(pts, ((t * 0.4) + cab.id * 0.37) % 1);
        g.fillStyle(0xe8fbff, 0.9).fillRect(Math.round(at[0]), Math.round(at[1]), 1, 1);
      }
    }
    const draft = this.store.state.cableDraft;
    if (draft && this.pointer) {
      const dev = this.store.state.devices.find((d) => d.id === draft.from.deviceId);
      if (dev) {
        const a = portAnchor(dev, draft.from.port);
        const color = Phaser.Display.Color.HexStringToColor(art.CABLE_COLORS[draft.kind] || art.C.cyan).color;
        const pts = [[a.x, a.y], [a.x, this.pointer.y], [this.pointer.x, this.pointer.y]];
        const off = reduceMotion ? 0 : (t * 10) % 5;
        for (let i = 1; i < pts.length; i++) {
          const [x0, y0] = pts[i - 1], [x1, y1] = pts[i], len = Math.hypot(x1 - x0, y1 - y0) || 1;
          for (let s = -off; s < len; s += 5) {
            const t0 = Math.max(0, s) / len, t1 = Math.min(1, (s + 3) / len);
            if (t1 > t0) g.lineStyle(1, color, 0.9).lineBetween(x0 + (x1 - x0) * t0 + 0.5, y0 + (y1 - y0) * t0 + 0.5, x0 + (x1 - x0) * t1 + 0.5, y0 + (y1 - y0) * t1 + 0.5);
          }
        }
        g.fillStyle(color, 1).fillRect(a.x, a.y, 1, 1);
      }
    }
  }

  /* ---------- per-frame ---------- */

  update(time) {
    this.drawLinks(time / 1000);
    this.guideG.clear();
    const g = this.store.state.guideRack;
    if (g) { // a slow cyan pulse round the rack, two tiles tall
      const a = reduceMotion ? 0.9 : 0.45 + 0.45 * Math.sin(time / 260);
      this.guideG.lineStyle(1, 0x2be3ff, a).strokeRect(g.x * TILE - 1.5, g.y * TILE - 1.5, TILE + 3, TILE * 2 + 3);
    }
    for (const n of this.staff?.values() || []) {
      n.spr.setDepth(n.spr.y + 1);
      n.tool.setPosition(n.spr.x + 4, n.spr.y - 21).setDepth(7000);
    }
    if (this.npc) {
      const { spr, bubble } = this.npc;
      spr.setDepth(spr.y + 1);
      bubble.setPosition(spr.x + 3, spr.y - 21 - (reduceMotion ? 0 : Math.round(Math.sin(time / 250))));
    }
    if (!this.nextLed || time > this.nextLed) {
      this.nextLed = time + 140;
      this.drawLeds(time / 1000);
      if (this.store.placingItem()) this.drawSlots();
    }
  }

  drawLeds(t) {
    const g = this.ledsG;
    g.clear();
    for (const dev of this.store.state.devices) {
      const spr = art.SPRITES[dev.sprite];
      if (!spr || !spr.leds.length || dev.rackU != null) continue;
      const { x, y } = devicePixel(dev);
      const sx = x - 0, sy = y - 0;
      spr.leds.forEach(([lx, ly], i) => {
        const h = art.hash(dev.id * 7 + i, 3);
        if (spr.leds.length > 4 && h < 0.3) return;
        const on = reduceMotion || Math.sin(t * (2 + h * 6) + h * 40) > -0.2;
        if (!on) return;
        const color = spr.leds.length > 4 ? LED_COLORS[h > 0.8 ? 2 : h > 0.55 ? 1 : 0] : (i === 0 ? LED_COLORS[0] : LED_COLORS[1]);
        g.fillStyle(color, 1).fillRect(sx + lx, sy + ly, 1, 1);
      });
    }
    for (const f of this.fans) {
      const a0 = reduceMotion ? 0 : t * 4;
      g.lineStyle(1, 0x33446a, 1);
      for (let b = 0; b < 3; b++) {
        const a = a0 + b * 2.094;
        g.lineBetween(f.x, f.y, f.x + Math.cos(a) * 7, f.y + Math.sin(a) * 7);
      }
    }
  }

  /* ---------- player ---------- */

  placePlayer() {
    this.player.setPosition(this.tile.x * TILE + 8, this.tile.y * TILE + 15).setDepth(this.tile.y * TILE + 16);
  }

  walkable(x, y) {
    return x >= 0 && y >= 0 && x < layout.COLS && y < layout.ROWS && !this.blocked.has(`${x},${y}`);
  }

  /** Shortest path (4 directions) from the player to any of the goal tiles, or null. */
  pathTo(goals) { return this.pathFrom(this.tile, goals); }

  /** Shortest path (4 directions) from a tile to any of the goal tiles, or null. */
  pathFrom(from, goals, avoid = null) {
    const ok = (x, y) => this.walkable(x, y) && !(avoid && avoid.x === x && avoid.y === y);
    const want = new Set(goals.filter((g) => ok(g.x, g.y)).map((g) => `${g.x},${g.y}`));
    if (!want.size) return null;
    const start = `${from.x},${from.y}`;
    if (want.has(start)) return [];
    const prev = new Map([[start, null]]);
    const queue = [from];
    while (queue.length) {
      const cur = queue.shift();
      for (const [dx, dy] of [[0, 1], [0, -1], [1, 0], [-1, 0]]) {
        const nx = cur.x + dx, ny = cur.y + dy, key = `${nx},${ny}`;
        if (prev.has(key) || !ok(nx, ny)) continue;
        prev.set(key, `${cur.x},${cur.y}`);
        if (want.has(key)) {
          const path = [];
          for (let k = key; k !== start; k = prev.get(k)) { const [x, y] = k.split(',').map(Number); path.unshift({ x, y }); }
          return path;
        }
        queue.push({ x: nx, y: ny });
      }
    }
    return null;
  }

  /**
   * Walks the player to the nearest of the goal tiles. Resolves true on arrival, false if
   * there's no way there or another walk replaced this one.
   */
  walkTo(goals) {
    const path = this.pathTo(Array.isArray(goals) ? goals : [goals]);
    if (path === null) return Promise.resolve(false);
    const id = ++this.walkId;
    this.tweens.killTweensOf(this.player);
    if (!path.length) { this.stopWalking(); return Promise.resolve(true); }
    if (!reduceMotion) this.player.play('walk', true);
    return new Promise((resolve) => {
      const step = (i) => {
        if (id !== this.walkId) { resolve(false); return; }       // a newer click took over
        if (i >= path.length) { this.stopWalking(); this.store.playerMoved(this.tile); resolve(true); return; }
        const t = path[i];
        if (t.x !== this.tile.x) this.player.setFlipX(t.x < this.tile.x);
        const left = this.tile;
        this.tile = t;
        this.npcFollow(left);
        this.tweens.add({
          targets: this.player, x: t.x * TILE + 8, y: t.y * TILE + 15, duration: reduceMotion ? 0 : 120,
          onUpdate: () => this.player.setDepth(this.player.y + 1),
          onComplete: () => step(i + 1),
        });
      };
      step(0);
    });
  }

  stopWalking() {
    if (reduceMotion) { this.player.setTexture('player-idle0'); return; }
    this.player.play('idle', true);
    this.player.setDepth(this.tile.y * TILE + 16);
  }

  /** Walks up to a slot (in front of it if possible) so the player can set something down there. */
  walkNear(slot) {
    const h = slot.h || 1, around = [];
    for (let y = slot.y; y < slot.y + h; y++) around.push({ x: slot.x - 1, y }, { x: slot.x + 1, y });
    // in front (below) first, then the sides, then behind
    const goals = [{ x: slot.x, y: slot.y + h }, ...around, { x: slot.x, y: slot.y - 1 }];
    return this.walkTo(goals);
  }

  /** Walks up beside a box of tiles (a piece of furniture about to be set down). */
  walkAround(box) {
    const goals = [];
    for (let x = box.x - 1; x <= box.x + box.w; x++) goals.push({ x, y: box.y + box.h }, { x, y: box.y - 1 });
    for (let y = box.y; y < box.y + box.h; y++) goals.push({ x: box.x - 1, y }, { x: box.x + box.w, y });
    return this.walkTo(goals);
  }

  /* ---------- staff: they walk the place they work in, from rack to rack, the way the player does ---------- */

  syncStaff() {
    this.staff ??= new Map();
    const here = this.store.state.user?.location;
    const team = (this.store.state.staff?.team || []).filter((m) => m.location === here);
    const keep = new Set(team.map((m) => m.id));
    for (const [id, n] of this.staff) if (!keep.has(id)) { n.gone = true; n.spr.destroy(); n.tool.destroy(); this.staff.delete(id); }
    for (const m of team) {
      if (this.staff.has(m.id)) { this.staff.get(m.id).member = m; continue; }
      const key = `staff-${m.role}-${m.id % art.STAFF_LOOKS.length}`;
      if (!this.anims.exists(`${key}-walk`)) {
        this.anims.create({ key: `${key}-idle`, frames: [{ key: `${key}-idle0` }, { key: `${key}-idle1` }], frameRate: 2, repeat: -1 });
        this.anims.create({ key: `${key}-walk`, frames: [{ key: `${key}-walk1` }, { key: `${key}-walk0` }, { key: `${key}-walk2` }, { key: `${key}-walk0` }], frameRate: 8, repeat: -1 });
      }
      const start = this.openTileNear(layout.LOC.spawn || { x: 10, y: 6 }, m.id);
      const spr = this.add.sprite(start.x * TILE + 8, start.y * TILE + 15, `${key}-idle0`).setOrigin(0.5, 1);
      if (!reduceMotion) spr.play(`${key}-idle`);
      const n = { member: m, key, spr, tool: this.add.image(0, 0, 'wrench').setOrigin(0.5, 1).setVisible(false), tile: start, walkId: 0 };
      this.staff.set(m.id, n);
      this.time.delayedCall(400 + (m.id % 7) * 450, () => this.staffThink(n));
    }
  }

  /** An open tile near a spot, picked a little differently for each member of staff. */
  openTileNear(at, seed) {
    for (let r = 0; r < 8; r++) {
      const ring = [];
      for (let dx = -r; dx <= r; dx++) for (let dy = -r; dy <= r; dy++) if (Math.max(Math.abs(dx), Math.abs(dy)) === r && this.walkable(at.x + dx, at.y + dy)) ring.push({ x: at.x + dx, y: at.y + dy });
      if (ring.length) return ring[seed % ring.length];
    }
    return at;
  }

  /** Picks the next rack to work on and walks there, then works a while. */
  staffThink(n) {
    if (n.gone) return;
    const racks = this.store.state.racks || [];
    let goals;
    if (racks.length) {
      const r = racks[Math.floor(Math.random() * racks.length)];
      goals = [{ x: r.x, y: r.y + 2 }, { x: r.x - 1, y: r.y + 1 }, { x: r.x + 1, y: r.y + 1 }];
    } else {
      goals = [this.openTileNear({ x: Math.floor(Math.random() * layout.COLS), y: Math.floor(Math.random() * layout.ROWS) }, n.member.id)];
    }
    const path = this.pathFrom(n.tile, goals, this.tile);
    if (!path) { this.time.delayedCall(2000, () => this.staffThink(n)); return; }
    n.tool.setVisible(false);
    const id = ++n.walkId;
    if (!reduceMotion && path.length) n.spr.play(`${n.key}-walk`, true);
    const step = (i) => {
      if (n.gone || id !== n.walkId) return;
      if (i >= path.length) {
        if (!reduceMotion) n.spr.play(`${n.key}-idle`, true);
        if (racks.length) n.tool.setVisible(true); // at the rack, working on the servers
        this.time.delayedCall(3000 + Math.random() * 5000, () => this.staffThink(n));
        return;
      }
      const t = path[i];
      if (t.x !== n.tile.x) n.spr.setFlipX(t.x < n.tile.x);
      n.tile = t;
      this.tweens.add({ targets: n.spr, x: t.x * TILE + 8, y: t.y * TILE + 15, duration: reduceMotion ? 0 : 170, onComplete: () => step(i + 1) });
    };
    step(0);
  }

  staffAt(tile) {
    for (const n of this.staff?.values() || []) if (n.tile.x === tile.x && (tile.y === n.tile.y || tile.y === n.tile.y - 1)) return n.member;
    return null;
  }

  /* ---------- the broker: a character who trails the player ---------- */

  /** Brings the broker in through the door; he walks up and then follows the player around. */
  showNpc() {
    if (this.npc) return;
    const sp = layout.LOC.spawn || { x: 10, y: 6 };
    const start = this.walkable(sp.x, sp.y) && !(sp.x === this.tile.x && sp.y === this.tile.y) ? sp
      : [[1, 0], [-1, 0], [0, 1], [0, -1]].map(([dx, dy]) => ({ x: this.tile.x + dx, y: this.tile.y + dy })).find((t) => this.walkable(t.x, t.y)) || sp;
    const spr = this.add.sprite(start.x * TILE + 8, start.y * TILE + 15, 'broker-idle0').setOrigin(0.5, 1).setAlpha(0);
    const bubble = this.add.image(0, 0, 'bubble').setOrigin(0.5, 1).setDepth(7000);
    this.npc = { spr, bubble, tile: start, walkId: 0 };
    if (!reduceMotion) spr.play('b-idle');
    this.tweens.add({ targets: spr, alpha: 1, duration: reduceMotion ? 0 : 400 });
    this.npcFollow(this.tile, true);
  }

  /** Sends the broker back out of the door. */
  hideNpc() {
    const n = this.npc;
    if (!n) return;
    this.npc = null;
    n.bubble.destroy();
    this.tweens.killTweensOf(n.spr);
    this.tweens.add({ targets: n.spr, alpha: 0, duration: reduceMotion ? 0 : 500, onComplete: () => n.spr.destroy() });
  }

  /** The broker walks to a tile next to where the player just was (never onto the player). */
  npcFollow(target, near = false) {
    const n = this.npc;
    if (!n) return;
    const goals = near ? [[1, 0], [-1, 0], [0, 1], [0, -1]].map(([dx, dy]) => ({ x: target.x + dx, y: target.y + dy })) : [target];
    const path = this.pathFrom(n.tile, goals, this.tile);
    if (!path || !path.length) return;
    const id = ++n.walkId;
    if (!reduceMotion) n.spr.play('b-walk', true);
    const step = (i) => {
      if (this.npc !== n || id !== n.walkId) return;
      if (i >= path.length) { if (!reduceMotion) n.spr.play('b-idle', true); return; }
      const t = path[i];
      if (t.x !== n.tile.x) n.spr.setFlipX(t.x < n.tile.x);
      n.tile = t;
      this.tweens.add({ targets: n.spr, x: t.x * TILE + 8, y: t.y * TILE + 15, duration: reduceMotion ? 0 : 130, onComplete: () => step(i + 1) });
    };
    step(0);
  }

  npcAt(tile) {
    const n = this.npc;
    return !!n && n.tile.x === tile.x && (tile.y === n.tile.y || tile.y === n.tile.y - 1); // his head pokes into the tile above
  }

  /* ---------- pointer ---------- */

  tileAt(p) {
    return { x: Math.floor(p.worldX / TILE), y: Math.floor(p.worldY / TILE) };
  }

  deviceAt(tile) {
    return this.store.state.devices.find((d) => d.rackU == null && d.tile_x === tile.x && tile.y >= d.tile_y && tile.y < d.tile_y + d.height) || null;
  }

  hover(p) {
    this.pointer = { x: Math.floor(p.worldX), y: Math.floor(p.worldY) };
    this.hoverTile(this.tileAt(p));
  }

  clearHover() {
    this.lastTile = null;
    this.hoverG.clear();
    this.ghost.setVisible(false);
  }

  static brackets(g, box, color, alpha = 1) {
    const x = box.x - 2, y = box.y - 2, w = box.w + 4, h = box.h + 4;
    g.fillStyle(color, alpha);
    for (const [rx, ry, rw, rh] of [[x, y, 4, 1], [x, y, 1, 4], [x + w - 4, y, 4, 1], [x + w - 1, y, 1, 4],
      [x, y + h - 1, 4, 1], [x, y + h - 4, 1, 4], [x + w - 4, y + h - 1, 4, 1], [x + w - 1, y + h - 4, 1, 4]]) g.fillRect(rx, ry, rw, rh);
  }

  /** Hover highlight for a tile; also used by the HUD during drag-and-drop. */
  hoverTile(tile) {
    this.lastTile = tile;
    const g = this.hoverG;
    g.clear();
    const item = this.store.placingItem();
    if (item && item.category === 'furniture') {
      const { slot, problem } = this.store.placementCheck(item, tile);
      const [w, h] = art.FURNITURE_PX[item.furniture] || [16, 16];
      const box = { x: slot.x * TILE, y: slot.y * TILE, w, h: Math.min(h, (layout.FOOTPRINTS[item.furniture]?.[1] || 1) * TILE) };
      this.ghost.setTexture(`furn-${item.furniture}`).setPosition(box.x, box.y).setVisible(true)
        .setAlpha(problem ? 0.45 : 0.8).setTint(problem ? 0xff3d9a : 0xffffff);
      MapScene.brackets(g, box, problem ? 0xff3d9a : 0x7cff6b);
      return;
    }
    if (item) {
      const { slot, problem } = this.store.placementCheck(item, tile);
      const at = slot || { x: tile.x, y: tile.y };
      const px = devicePixel({ sprite: item.sprite, tile_x: at.x, tile_y: at.y });
      this.ghost.setTexture(`dev-${item.sprite}`).setPosition(px.x, px.y).setVisible(true)
        .setAlpha(problem ? 0.45 : 0.75).setTint(problem ? 0xff3d9a : 0xffffff);
      MapScene.brackets(g, px, problem ? 0xff3d9a : 0x7cff6b);
      return;
    }
    this.ghost.setVisible(false);
    const dev = this.deviceAt(tile);
    const box = dev ? devicePixel(dev) : { x: tile.x * TILE, y: tile.y * TILE, w: 16, h: 16 };
    MapScene.brackets(g, box, dev ? 0x2be3ff : 0x8aa3bb, dev ? 1 : 0.6);
  }

  /** While a device is selected, outline every free spot it could go. */
  drawSlots() {
    const g = this.slotsG;
    g.clear();
    const item = this.store.placingItem();
    if (!item || item.category === 'furniture') return;
    const t = this.time.now / 1000;
    for (const slot of layout.slotsFor(item.slotKinds)) {
      if (this.store.occupant(slot)) continue;
      const px = devicePixel({ sprite: item.sprite, tile_x: slot.x, tile_y: slot.y });
      g.fillStyle(0x2be3ff, 0.1).fillRect(px.x - 1, px.y - 1, px.w + 2, px.h + 2);
      MapScene.brackets(g, px, 0x2be3ff, reduceMotion ? 0.8 : 0.55 + 0.3 * Math.sin(t * 3));
    }
  }

  click(p) {
    if (this.store.state.uiFocus) return;
    const tile = this.tileAt(p);
    const rack = this.rackAt(tile);
    if (rack) {
      const item = this.store.placingItem();
      if (p.rightButtonDown()) { this.store.rackMenu?.(rack, p.event); return; }
      if (!item && this.store.state.tool === 'remove') { // the trash tool picks up an empty rack
        const f = layout.USER_FURNITURE.find((x) => x.type === 'rack' && x.x === rack.x && x.y === rack.y);
        if (f) this.store.pickUpFurniture(f.id);
        return;
      }
      if (item && !item.slotKinds.includes('rack')) { this.store.tileClicked(tile, null); return; }
      this.store.openRack?.(rack, item ? { mount: item.code } : { face: this.store.state.cableDraft ? 'rear' : 'front' });
      return;
    }
    if (p.rightButtonDown()) return;
    // every place has a workbench (the workshop) and a computer desk (the PC): walk up to it, then it opens
    const device = this.deviceAt(tile);
    const onDesk = device?.item_code === 'desk_pc' && !this.store.state.cableDraft; // the computer's tower opens the PC too
    const fixture = this.store.placingItem() || (device && !onDesk) || this.store.state.tool !== 'select' ? null
      : layout.LOC.furniture?.find((f) => (f.type === 'workbench' || f.type === 'pcdesk') && tile.y === f.y && tile.x >= f.x && tile.x < f.x + layout.FOOTPRINTS[f.type][0]);
    if (fixture) { this.useFixture(fixture); return; }
    if (this.npcAt(tile) && !this.store.placingItem()) { this.store.npcClicked?.(); return; }
    const member = !this.store.placingItem() && this.store.state.tool === 'select' && this.staffAt(tile);
    if (member) {
      this.store.log('info', `${member.name}, ${member.levelName.toLowerCase()} ${member.roleName.toLowerCase()}: ${member.does.charAt(0).toLowerCase()}${member.does.slice(1)}.${member.ability ? ` Principal ability: ${member.ability.name}.` : ''}`);
      return;
    }
    // point and click: open floor with nothing in hand means "walk there"
    if (!device && !this.store.placingItem() && this.store.state.tool === 'select' && !this.store.state.cableDraft) {
      this.store.set({ picker: null });
      this.walkTo(tile).then((ok) => { if (!ok && !this.walkable(tile.x, tile.y)) this.flashBlocked(tile); });
      return;
    }
    this.store.tileClicked(tile, device);
  }

  /** Walks to a workbench or computer desk and uses it: the workshop or the PC. */
  useFixture(f) {
    const open = () => (f.type === 'pcdesk' ? this.store.openPC?.() : this.store.openWorkshop?.('bench'));
    const w = layout.FOOTPRINTS[f.type][0];
    const near = [];
    for (let x = f.x; x < f.x + w; x++) near.push({ x, y: f.y + 1 });
    near.push({ x: f.x - 1, y: f.y }, { x: f.x + w, y: f.y });
    if (near.some((t) => t.x === this.tile.x && t.y === this.tile.y)) { open(); return; }
    if (this.pathTo(near) === null) { open(); return; } // can't get there: use it from here
    this.walkTo(near).then((ok) => { if (ok) open(); }); // false: another click took over
  }

  /** The PC (P) and workbench (N) buttons: walk to this place's computer desk or workbench and use it. */
  walkToFixture(type) {
    if (this.store.state.uiFocus && !this.store.state.pcOpen) return;
    if (this.store.state.pcOpen) this.store.closePC?.();
    const f = layout.LOC.furniture?.find((x) => x.type === type);
    if (f) this.useFixture(f); else if (type === 'pcdesk') this.store.openPC?.(); else this.store.openWorkshop?.('bench');
  }

  /** A quick cross on a tile the player can't walk to. */
  flashBlocked(tile) {
    const g = this.add.graphics().setDepth(6100);
    const x = tile.x * TILE, y = tile.y * TILE;
    g.lineStyle(1, 0xff3d9a, 0.9).lineBetween(x + 4, y + 4, x + 12, y + 12).lineBetween(x + 12, y + 4, x + 4, y + 12);
    this.tweens.add({ targets: g, alpha: 0, duration: reduceMotion ? 0 : 450, delay: 150, onComplete: () => g.destroy() });
  }
}
