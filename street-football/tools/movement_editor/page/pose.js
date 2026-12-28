// The sums of the page: a recorded pose of the game, his corrections put on it, and the helper bones of the joints.
// It does exactly what scripts/gameplay/hand_edits.gd, limb_solver.gd and joint_helpers.gd do in the game
// (tools/movement_editor/check.mjs compares them). Turns are [x, y, z, w], places [x, y, z].

export const add = (a, b) => [a[0] + b[0], a[1] + b[1], a[2] + b[2]];
export const sub = (a, b) => [a[0] - b[0], a[1] - b[1], a[2] - b[2]];
export const mul = (a, k) => [a[0] * k, a[1] * k, a[2] * k];
export const dot = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
export const cross = (a, b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]];
export const len = (a) => Math.hypot(a[0], a[1], a[2]);
export const unit = (a) => { const l = len(a); return l < 1e-9 ? [0, 0, 0] : mul(a, 1 / l); };
export const ONE = [0, 0, 0, 1];
export const NONE = [0, 0, 0];
export const inv = (q) => [-q[0], -q[1], -q[2], q[3]];
export const qmul = (a, b) => [
  a[3] * b[0] + a[0] * b[3] + a[1] * b[2] - a[2] * b[1],
  a[3] * b[1] - a[0] * b[2] + a[1] * b[3] + a[2] * b[0],
  a[3] * b[2] + a[0] * b[1] - a[1] * b[0] + a[2] * b[3],
  a[3] * b[3] - a[0] * b[0] - a[1] * b[1] - a[2] * b[2]];
export const qnorm = (q) => { const l = Math.hypot(...q) || 1; return [q[0] / l, q[1] / l, q[2] / l, q[3] / l]; };
export const turnBy = (q, v) => { const t = mul(cross(q, v), 2); return add(add(v, mul(t, q[3])), cross(q, t)); };
/** A turn written as axis x radians, and back. */
export const toTurn = (v) => { const a = len(v); if (a < 1e-5) return ONE; const s = Math.sin(a / 2) / a; return [v[0] * s, v[1] * s, v[2] * s, Math.cos(a / 2)]; };
export const toVector = (q) => {
  const p = q[3] >= 0 ? q : q.map((x) => -x), l = Math.hypot(p[0], p[1], p[2]);
  const k = l < 1e-4 ? 2 : 2 * Math.atan2(l, p[3]) / l;
  return [p[0] * k, p[1] * k, p[2] * k];
};
export const slerp = (a, b, t) => {
  let d = a[0] * b[0] + a[1] * b[1] + a[2] * b[2] + a[3] * b[3]; const s = d < 0 ? -1 : 1; d *= s;
  if (d > 0.9999) return qnorm(a.map((x, i) => x + (b[i] * s - x) * t));
  const o = Math.acos(d), k = Math.sin(o), p = Math.sin((1 - t) * o) / k, r = Math.sin(t * o) / k * s;
  return a.map((x, i) => x * p + b[i] * r);
};
const clamp = (x, a, b) => Math.min(b, Math.max(a, x));
export const smooth = (a, b, x) => { const t = clamp((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t); };

/** The shortest turn from one direction to another. */
export function arc(from, to) {
  const f = unit(from), t = unit(to), d = dot(f, t);
  if (len(f) < 0.5 || len(t) < 0.5 || d < -0.9999) return ONE;
  const s = Math.sqrt((1 + d) * 2), c = cross(f, t);
  return qnorm([c[0] / s, c[1] / s, c[2] / s, s / 2]);
}

const SOFT = 0.04, FRONT = 0.06, FOLDED = 0.883;
function reach(length, most) {
  const free = most * (1 - SOFT);
  return length <= free ? length : free + (most - free) * (1 - Math.exp(-(length - free) / (most - free)));
}

/** LimbSolver.solve: bends hip a, knee b, ankle c so that the ankle reaches `target`. */
export function solve(a, b, c, target, stretch, keep, hinge) {
  const upper = len(sub(a, b)), lower = len(sub(b, c)), way = sub(target, a);
  let length = len(way);
  if (length < 1e-4) return { high: ONE, low: ONE, end: c, knee: b };
  const dir = mul(way, 1 / length);
  length = Math.max(reach(length, (upper + lower) * stretch), keep ? Math.min(length, len(sub(a, c))) : 0,
    Math.sqrt(upper * upper + lower * lower - 2 * upper * lower * FOLDED));
  const knee = turnBy(arc(sub(c, a), dir), sub(b, a));
  let side = sub(knee, mul(dir, dot(knee, dir)));
  if (len(side) < upper * 0.001) side = cross(cross(dir, [1, 0, 0]), dir);
  if (hinge) {
    const front = unit(cross(dir, hinge)), out = dot(side, front) / upper;
    side = add(side, mul(front, upper * Math.max(0, FRONT - out) * (out > 0 ? 1 : 1 + Math.min(1, -out / FRONT))));
  }
  const along = (upper * upper + length * length - lower * lower) / (2 * length);
  const wide = Math.sqrt(Math.max(0, upper * upper - along * along));
  const newKnee = add(add(a, mul(dir, along)), mul(unit(side), wide)), end = add(a, mul(dir, length));
  return { high: arc(sub(b, a), sub(newKnee, a)), low: arc(sub(c, b), sub(end, newKnee)), end, knee: newKnee };
}

/** A body: the posed bones (parents first) with their place and turn at rest, and the helper bones of its joints. */
export class Rig {
  /** bones: [{n, p: index of the parent or -1, t, q}], names: the posed ones, in the order of the recording. */
  constructor(bones, names, flesh) {
    this.all = bones; this.names = names;
    this.at = Object.fromEntries(bones.map((b, i) => [b.n, i]));
    this.restGlobal = [];
    bones.forEach((b, i) => { this.restGlobal[i] = b.p < 0 ? b.q : qnorm(qmul(this.restGlobal[b.p], b.q)); });
    this.legs = ["Left", "Right"].map((s) => [s + "UpLeg", s + "Leg", s + "Foot", s + "ToeBase"].map((n) => this.at[n]));
    this.hinges = this.legs.map((l) => turnBy(inv(this.restGlobal[l[0]]), [1, 0, 0]));
    this.helpers = [];
    for (const side of ["Right", "Left"]) for (const part of ["UpLeg", "Leg", "ForeArm"]) {
      const bone = this.at[side + part + "Half"], source = this.at[side + part], m = flesh?.[part];
      if (bone === undefined || !m) continue;
      const above = this.restGlobal[bones[source].p];
      this.helpers.push({ bone, source, above, back: inv(qmul(above, bones[source].q)), rest: bones[source].t, left: side === "Left", m });
    }
  }

  /** A pose ready to change: every bone at rest but the recorded ones. */
  pose(turns, hips) {
    const q = this.all.map((b) => b.q), t = this.all.map((b) => b.t);
    this.names.forEach((n, i) => { q[this.at[n]] = turns[i]; });
    t[this.at.Hips] = hips;
    return { q, t };
  }

  /** Where a bone is in the space of the skeleton: {q, t}. */
  place(pose, bone) {
    const chain = []; for (let b = bone; b >= 0; b = this.all[b].p) chain.push(b);
    let q = ONE, t = NONE;
    for (let i = chain.length - 1; i >= 0; i--) { t = add(t, turnBy(q, pose.t[chain[i]])); q = qmul(q, pose.q[chain[i]]); }
    return { q: qnorm(q), t };
  }

  /** Turns a bone by a turn given in the axes of the standing body (HandEdits._turn). */
  turn(pose, bone, by) {
    const p = this.all[bone].p, above = p < 0 ? ONE : this.restGlobal[p];
    pose.q[bone] = qnorm(qmul(qmul(qmul(inv(above), by), above), pose.q[bone]));
  }

  /** The turn, in those axes, that brings a bone from `was` to `now` (both from its parent). */
  between(bone, was, now) {
    const p = this.all[bone].p, above = p < 0 ? ONE : this.restGlobal[p];
    return toVector(qmul(qmul(above, qmul(now, inv(was))), inv(above)));
  }

  /** Puts one correction on the pose with this share (HandEdits._put). `world`: {t, q, scale} of the skeleton. */
  put(pose, way, share, world) {
    const hipsMoved = len(way.hips.move) > 0 || len(way.hips.turn) > 0, legs = hipsMoved || Object.keys(way.feet).length > 0;
    const before = legs ? this.legs.map((l) => [0, 1, 2].map((i) => this.place(pose, l[i]))) : null;
    if (hipsMoved) {
      const hips = this.at.Hips;
      pose.t[hips] = add(pose.t[hips], mul(way.hips.move, share / world.scale));
      this.turn(pose, hips, toTurn(mul(way.hips.turn, share)));
    }
    for (const bone in way.turns) this.turn(pose, this.at[bone], toTurn(mul(way.turns[bone], share)));
    if (!legs) return;
    ["Left", "Right"].forEach((side, i) => {
      const foot = way.feet[side];
      if (hipsMoved || foot) this.stand(pose, i, before[i], foot || {}, share, world);
    });
  }

  height(world, p) { return world.t[1] + turnBy(world.q, p)[1] * world.scale; }

  stand(pose, i, [thigh, shin, ankle], foot, share, world) {
    const leg = this.legs[i], sole = qnorm(qmul(toTurn(mul(foot.turn || NONE, share)), ankle.q));
    const goal = add(ankle.t, mul(foot.move || NONE, share / world.scale)), toe = this.all[leg[3]].t;
    const lacks = Math.max(Math.min(0.03, this.height(world, add(ankle.t, turnBy(ankle.q, toe)))) - this.height(world, add(goal, turnBy(sole, toe))),
      Math.min(0.05, this.height(world, ankle.t)) - this.height(world, goal));
    if (lacks > 0) goal[1] += lacks / world.scale;
    const hip = this.place(pose, leg[0]).t, gap = sub(hip, thigh.t);
    const s = solve(hip, add(shin.t, gap), add(ankle.t, gap), goal, 0.999, true, turnBy(thigh.q, this.hinges[i]));
    let high = qmul(s.high, thigh.q), low = qmul(s.low, shin.q);
    const swivel = (foot.swivel || 0) * share;
    if (swivel) { const around = toTurn(mul(unit(sub(s.end, hip)), swivel)); high = qmul(around, high); low = qmul(around, low); }
    const above = this.place(pose, this.all[leg[0]].p).q;
    pose.q[leg[0]] = qnorm(qmul(inv(above), high)); pose.q[leg[1]] = qnorm(qmul(inv(high), low)); pose.q[leg[2]] = qnorm(qmul(inv(low), sole));
  }

  /** The helper bones that make the joints bend like flesh (JointHelpers.finish). */
  flesh(pose) {
    for (const h of this.helpers) {
      let own = qmul(qmul(h.above, pose.q[h.source]), h.back);
      const v = toVector(own); if (h.left) { v[1] = -v[1]; v[2] = -v[2]; }
      const square = dot(v, v), row = (m) => m.map((r) => dot(r, v));
      const turn = add(row(h.m.turn), mul(h.m.turn_square, square)), shift = add(row(h.m.shift), mul(h.m.shift_square, square));
      if (h.left) { turn[1] = -turn[1]; turn[2] = -turn[2]; shift[0] = -shift[0]; }
      const under = inv(h.above);
      pose.q[h.bone] = qnorm(qmul(qmul(under, toTurn(turn)), inv(h.back)));
      pose.t[h.bone] = add(h.rest, turnBy(under, shift));
    }
  }
}

const other = (n) => (n.includes("Left") ? n.replace("Left", "Right") : n.replace("Right", "Left"));
const flipMove = (v) => [-v[0], v[1], v[2]], flipTurn = (v) => [v[0], -v[1], -v[2]];

/** A correction ready to use, as written or mirrored left to right (HandEdits._way). */
export function wayOf(edit, mirrored = false) {
  const m = (v) => (!v || v.length < 3 ? NONE : mirrored ? flipMove(v) : v), t = (v) => (!v || v.length < 3 ? NONE : mirrored ? flipTurn(v) : v);
  const n = (s) => (mirrored ? other(s) : s), out = { hips: { move: m(edit.hips?.move), turn: t(edit.hips?.turn) }, turns: {}, feet: {} };
  for (const b in edit.turns || {}) out.turns[n(b)] = t(edit.turns[b]);
  for (const s in edit.feet || {}) { const f = edit.feet[s]; out.feet[n(s)] = { move: m(f.move), turn: t(f.turn), swivel: (f.swivel || 0) * (mirrored ? -1 : 1) }; }
  return out;
}

/** How much of a correction shows at this moment of its movement (HandEdits.share_at). */
export function shareAt(edit, at, cycle) {
  let away = at - edit.at;
  if (cycle > 0) away = away - Math.floor(away / cycle + 0.5) * cycle;
  const side = away >= 0 ? "after" : "before", stays = edit["hold_" + side] || 0;
  return 1 - smooth(stays, stays + Math.max(0.001, edit[side] ?? 0.15), Math.abs(away));
}

/** The share of each correction at every picture of a recording: [normal, mirrored] (HandEdits.finish).
 *  plays: for each picture the list of [movement, moment, share, side, cycle]. */
export function shares(plays, edits, fps = 60) {
  const shown = edits.map(() => [0, 0]), out = [];
  plays.forEach((list, f) => {
    out.push(edits.map((edit, n) => {
      const sum = [0, 0]; let on = [false, false];
      for (const [name, at, share, side, cycle] of list) {
        if (!edit.movements.includes(name)) continue;
        const way = side < 0 ? 1 : 0;
        sum[way] += share * shareAt(edit, at, cycle); on[way] = true;
        if (edit.both && cycle > 0) { sum[1 - way] += share * shareAt(edit, at - cycle / 2, cycle); on[1 - way] = true; }
      }
      return [0, 1].map((w) => {
        const goal = Math.min(1, sum[w] / Math.max(0.05, edit.full ?? 1)), most = (on[w] ? 20 : 8) / fps;
        return (shown[n][w] = f === 0 ? goal : shown[n][w] + clamp(goal - shown[n][w], -most, most));
      });
    }));
  });
  return out;
}

/** Every correction on the pose, in their order. `rows`: the shares of this picture. */
export function putAll(rig, pose, edits, rows, world, skip) {
  edits.forEach((edit, n) => [0, 1].forEach((w) => {
    if (rows[n][w] > 0.0005 && edit !== skip) rig.put(pose, wayOf(edit, w === 1), rows[n][w], world);
  }));
  return pose;
}
