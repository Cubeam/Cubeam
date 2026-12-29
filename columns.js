// Diskning oʻz sahifasi: kub tepasini oʻquvchiga buradi va ustunlarga boʻlinadi, har biri oʻz narsasi qancha katta boʻlsa, shuncha baland. Ilovadagi DiskColumns.swift va ColumnsBody.swift ning oʻzi.
// Oʻz oʻlchovi bor: ustunning eni 1, yer 0 da, hammasi bitta kub boʻlib turganda balandligi 3.
const { min, max, abs, exp, PI } = Math;

export const MOST = 9, ANGLE = 46 * PI / 180, UNIT = 2 / 3;
/** Eng kichigining ham boʻyi bor, boʻlmasa bosib boʻlmasdi. */
const LOW = 0.16, HIGH = 1.55, SPACE = 0.05, ROUND = 0.032;
/** Oynaning oʻrtasida turadigan nuqta, kubning oʻz oʻlchovida. */
export const MIDDLE = 0.53 * UNIT - 1;

const ROWS = [[], [1], [2], [3], [2, 2], [3, 2], [3, 3], [3, 3, 1], [3, 3, 2], [3, 3, 3]], ROW = [[], [0], [-0.5, 0.5], [0, -1, 1]];
/** Kattasi orqada oʻrtada, soʻng uning chapi va oʻngi. `tile` yopiq kubdagi ulushi. */
const places = n => ROWS[n].flatMap((count, r, rows) => ROW[count].map(x => ({ x, z: r - (rows.length - 1) / 2, tile: { x: x * 3 / count, z: (r - (rows.length - 1) / 2) * 3 / rows.length, wide: 3 / count, deep: 3 / rows.length } }))).map((p, turn) => ({ ...p, turn }));
/** Pastrogʻining oldida balandi turibdimi. */
const covers = (seats, heights) => seats.some((a, i) => seats.some((b, j) => a.z - b.z > 0.5 && abs(a.x - b.x) < 1 && heights[i] > heights[j]));
/** `shares`: eng kattasiga nisbatan, kattasidan kichigiga. Qolganlarining ustuni qatorning oʻng chetida, orqasida undan pasti turmaydigan eng yaqin joyda. Bunday joy doim bor. */
export function plan(shares, hasRest) {
  const n = shares.length, heights = shares.map(s => LOW + HIGH * min(1, max(0, s))), all = places(n);
  let seats = all, end = n;
  if (hasRest && n > 1) for (const count of [...ROWS[n]].reverse()) { seats = [...all.slice(0, end - 1), ...all.slice(end), all[end - 1]]; if (!covers(seats, heights)) break; end -= count; }
  return seats.map((s, i) => ({ seat: { x: s.x, z: s.z, wide: 1, deep: 1, high: heights[i] }, tile: s.tile, turn: s.turn }));
}

const CUBE = { x: 0, z: 0, wide: 3, deep: 3, high: 3 }, SIDES = ['x', 'z', 'wide', 'deep', 'high'];
const within = (t, all) => ({ x: all.x + t.x / 3 * all.wide, z: all.z + t.z / 3 * all.deep, wide: t.wide / 3 * all.wide, deep: t.deep / 3 * all.deep, high: all.high });

export class Columns {
  constructor() { this.clear(); }
  clear() { Object.assign(this, { all: [], leaving: [], way: [], turn: 0, lit: 0, since: 9, rising: false, moves: false }); }
  get isEmpty() { return !this.all.length; }
  get turned() { return this.turn * this.turn * (3 - 2 * this.turn); }
  get canRead() { return this.turn > 0.8 && this.since > 0.3; }
  get moving() { return this.moves || this.leaving.length > 0; }
  /** `layers`: [{ id, share, rest }], kattasidan kichigiga. `way`: diskdan ochiq papkagacha. */
  take(layers, way) {
    if (!layers?.length) return;
    const was = this.way, old = this.all, at = plan(layers.map(l => l.share), !!layers.at(-1).rest), starts = (a, b) => b.every((id, i) => a[i] === id);
    const find = (id, list) => list.find(c => c.layer.id === id) ?? list.find(c => c.layer.rest);
    this.way = way;
    if (old.length && was.length === way.length && starts(way, was)) return;
    const now = layers.map((layer, i) => ({ layer, seat: at[i].seat, tile: within(at[i].tile, CUBE), at: at[i], gap: 0, wait: 0.02 * at[i].turn, heat: 0, plain: 1 }));
    Object.assign(this, { since: 0, rising: false, leaving: [], all: now });
    if (old.length && way.length > was.length && starts(way, was)) {
      // Bosilgani boʻlinadi, boshqalari joy beradi.
      const into = find(way[was.length], old);
      for (const c of now) c.now = within(c.at.tile, into.now);
      this.leaving = old.filter(c => c !== into).map(c => ({ c, goal: { x: c.seat.x, z: c.seat.z, wide: 0.02, deep: 0.02, high: 0.02 }, since: 0 }));
    } else if (old.length && was.length > way.length && starts(was, way)) {
      // Chiqqan ustuniga qaytadi, boshqalari uning atrofida yana koʻtariladi.
      const back = find(was[way.length], now);
      this.rising = true; this.lit = 0;
      for (const c of now) Object.assign(c, { gap: SPACE, late: c === back, plain: +(c === back), now: c === back ? { ...c.seat } : { x: c.seat.x, z: c.seat.z, wide: 0.3, deep: 0.3, high: 0.02 } });
      this.leaving = old.map(c => ({ c, goal: within(c.at.tile, back.seat), isBack: true, since: 0 }));
    } else for (const c of now) c.now = { ...c.tile };
  }
  step(dt, isOpen, hover, snap) {
    if (this.isEmpty) return;
    this.moves = false;
    const ease = (o, k, to, rate) => { if (o[k] === to) return; if (abs(to - o[k]) <= 0.0005) { o[k] = to; return; } o[k] += (to - o[k]) * (snap ? 1 : 1 - exp(-dt * rate)); this.moves = true; };
    const shape = (o, to, rate, high) => { for (const k of SIDES) ease(o, k, to[k], k === 'high' ? high : rate); };
    const was = this.turn;
    this.since = snap ? 9 : this.since + dt;
    this.turn = snap ? +isOpen : isOpen ? min(1, was + dt / 0.75) : max(0, was - dt / 0.5);
    this.moves ||= this.turn !== was;
    // Burilayotganda bitta kub: tepasi koʻringach boʻlinadi.
    const whole = !isOpen || this.turn < 0.45;
    for (const c of this.all) {
      if (c.wait > 0) { if (snap) c.wait = 0; else { if (!whole) c.wait -= dt; this.moves = true; } }
      if (whole) shape(c.now, c.tile, 12, 12); else shape(c.now, c.seat, 8.5, c.wait > 0 ? 0 : 7);
      ease(c, 'gap', whole ? 0 : SPACE, whole ? 12 : 8); ease(c, 'plain', +whole, whole ? 12 : 5); ease(c, 'heat', hover === c.layer.id ? 0.75 : 0, 13);
    }
    for (const l of this.leaving) { l.since += dt; shape(l.c.now, l.goal, 11, l.isBack ? 11 : 16); ease(l.c, 'gap', l.isBack ? 0 : SPACE, 12); ease(l.c, 'plain', +!!l.isBack, 9); ease(l.c, 'heat', 0, 13); }
    this.leaving = this.leaving.filter(l => !snap && l.since <= (l.isBack ? 0.32 : 0.34));
    // Nur ustunlarning tagida, yopiq kubda esa yoʻq.
    ease(this, 'lit', whole || this.rising && this.since < 0.4 ? 0 : 1, 7);
  }
  get stands() { return [...this.all.filter(c => !c.late || this.since > 0.3).map(c => this.stand(c, true)), ...this.leaving.filter(l => l.isBack || l.c.now.wide > 0.2).map(l => this.stand(l.c, false))]; }
  stand(c, isHere) {
    const s = c.now, half = [max(0.005, (s.wide - c.gap) / 2) * UNIT, max(0.02, s.high) / 2 * UNIT, max(0.005, (s.deep - c.gap) / 2) * UNIT], x = s.x * UNIT, z = s.z * UNIT, deep = 0.045 * this.lit;
    return { spot: isHere ? c.layer.id : null, seat: [1, 0, 1], top: { at: [x, half[1] - 1, z], half, round: min(ROUND, min(...half) / 1.1) }, light: isHere && this.lit > 0.07 ? { at: [x, -1 - deep, z], half: [max(0.002, half[0] - 0.016), deep, max(0.002, half[2] - 0.012)] } : null,
      act: 1.1 * this.lit, heat: c.heat, plain: c.plain, isRest: c.layer.rest, isWhole: true, isLayer: true, scale: 1 };
  }
}
