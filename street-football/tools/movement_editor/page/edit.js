// What his finger does to a part of the body, written as a correction (the numbers of data/config/hand_edits.json).
// Places and turns here are in the space of the skeleton: X his left, Y up, Z ahead.
import { add, sub, mul, dot, cross, len, unit, ONE, NONE, inv, qmul, qnorm, turnBy, toTurn, toVector, slerp, arc, solve } from "./pose.js";

/** The parts he can touch. point: where its dot is; move / turn: what each tool does. */
export const PARTS = [
  { id: "Head", name: "Head" }, { id: "Chest", name: "Chest and back" }, { id: "Hips", name: "Hips" },
  ...["Right", "Left"].flatMap((s) => [["Shoulder", "shoulder"], ["Elbow", "elbow"], ["Hand", "hand"], ["Knee", "knee"], ["Foot", "foot"], ["Toes", "toes"]]
    .map(([id, name]) => ({ id: s + id, name: `${s} ${name}`, side: s, part: id })))];
export const partOf = (id) => PARTS.find((p) => p.id === id);
const BONE = { Head: "Head", Chest: "Spine2", Hips: "Hips", Shoulder: "Arm", Elbow: "ForeArm", Hand: "Hand", Knee: "Leg", Foot: "Foot", Toes: "ToeBase" };
const boneOf = (p) => (p.side ? p.side + BONE[p.part] : BONE[p.id]);
/** The bones and feet a part changes, to give it back as it was. */
const OWNS = { Head: ["Neck", "Head"], Chest: ["Spine", "Spine1", "Spine2"], Shoulder: ["Shoulder", "Arm"], Elbow: ["Arm", "ForeArm"], Hand: ["Arm", "ForeArm", "Hand"], Toes: ["ToeBase"] };

const copy = (pose) => ({ q: [...pose.q], t: [...pose.t] });
export const emptyWay = () => ({ hips: { move: NONE, turn: NONE }, turns: {}, feet: {} });
const cloneWay = (w) => structuredClone(w);

/** Where the dot of a part is, and how the part is turned. */
export function pointOf(rig, pose, part) {
  const at = rig.place(pose, rig.at[boneOf(part)]);
  if (part.id === "Head") return { t: add(at.t, turnBy(at.q, [0, 0.1, 0.02])), q: at.q };
  if (part.id === "Chest") { const neck = rig.place(pose, rig.at.Neck); return { t: add(mul(at.t, 0.45), mul(neck.t, 0.55)), q: at.q }; }
  if (part.part === "Hand") return { t: add(at.t, turnBy(at.q, [0, 0.07, 0])), q: at.q };
  return at;
}

/** The long way of a part, for the twist. */
export function shaftOf(rig, pose, part) {
  const pair = { Head: ["Neck", "Head"], Chest: ["Spine", "Neck"], Hips: null, Shoulder: ["Arm", "ForeArm"], Elbow: ["ForeArm", "Hand"], Knee: ["Leg", "Foot"], Foot: ["Foot", "ToeBase"] }[part.part || part.id];
  if (part.part === "Hand") return unit(turnBy(pointOf(rig, pose, part).q, [0, 1, 0]));
  if (!pair) return [0, 1, 0];
  const s = part.side || "";
  return unit(sub(rig.place(pose, rig.at[s + pair[1]]).t, rig.place(pose, rig.at[s + pair[0]]).t));
}

/**
 * A new correction from the one he has.
 * under: the pose without this correction; start: the pose when the finger came down; way0: the correction then (as shown);
 * want: { to } a new place for the dot, or { by } a turn; stays: the foot does not move with the knee.
 */
export function change(rig, under, start, way0, part, want, world, stays) {
  const way = cloneWay(way0), s = part.side, at = (n) => rig.place(start, rig.at[n]);
  /** New turns (in the space of the skeleton) for some bones, parents first; the ones that hang from them follow. */
  const turnTo = (list) => {
    const pose = copy(start);
    for (const [name, q] of list) {
      const i = rig.at[name], above = rig.place(pose, rig.all[i].p).q;
      pose.q[i] = qnorm(qmul(inv(above), q));
      way.turns[name] = rig.between(i, under.q[i], pose.q[i]);
    }
  };
  const bend = (names, by) => turnTo(names.map((n, i) => [n, qmul(slerp(ONE, by, (i + 1) / names.length), at(n).q)]));
  const leg = (ankle, sole, knee) => {
    const was = rig.place(under, rig.at[s + "Foot"]);
    const foot = (way.feet[s] = { move: mul(sub(ankle, was.t), world.scale), turn: toVector(qmul(sole, inv(was.q))), swivel: 0 });
    if (!knee) return;
    const pose = copy(under); rig.put(pose, way, 1, world);
    const [hip, k, end] = ["UpLeg", "Leg", "Foot"].map((n) => rig.place(pose, rig.at[s + n]).t), axis = unit(sub(end, hip));
    const flat = (p) => { const v = sub(p, hip); return sub(v, mul(axis, dot(v, axis))); }, a = flat(k), b = flat(knee);
    if (len(a) > 0.004 && len(b) > 0.004) foot.swivel = Math.atan2(dot(axis, cross(a, b)), dot(a, b));
  };
  const kind = part.part || part.id, dotAt = pointOf(rig, start, part).t;
  if (want.to) {
    const to = want.to;
    if (kind === "Head") { const from = at("Neck").t; bend(["Neck", "Head"], arc(sub(dotAt, from), sub(to, from))); }
    if (kind === "Chest") { const from = at("Spine").t; bend(["Spine", "Spine1", "Spine2"], arc(sub(dotAt, from), sub(to, from))); }
    if (kind === "Hips") way.hips.move = add(way0.hips.move, mul(sub(to, dotAt), world.scale));
    if (kind === "Shoulder") {
      const bone = at(s + "Shoulder"), by = arc(sub(dotAt, bone.t), sub(to, bone.t));
      turnTo([[s + "Shoulder", qmul(by, bone.q)], [s + "Arm", at(s + "Arm").q]]);
    }
    if (kind === "Elbow") { const from = at(s + "Arm"); turnTo([[s + "Arm", qmul(arc(sub(dotAt, from.t), sub(to, from.t)), from.q)]]); }
    if (kind === "Hand") {
      const [a, b, c] = ["Arm", "ForeArm", "Hand"].map((n) => at(s + n)), turns = solve(a.t, b.t, c.t, add(c.t, sub(to, dotAt)), 0.999, true, null);
      turnTo([[s + "Arm", qmul(turns.high, a.q)], [s + "ForeArm", qmul(turns.low, b.q)]]);
    }
    if (kind === "Knee") {
      const hip = at(s + "UpLeg").t, knee = at(s + "Leg").t, ankle = at(s + "Foot"), now = add(hip, turnBy(arc(sub(knee, hip), sub(to, hip)), sub(knee, hip)));
      leg(stays ? ankle.t : add(ankle.t, sub(now, knee)), ankle.q, now);
    }
    if (kind === "Foot") leg(to, at(s + "Foot").q, at(s + "Leg").t);
    if (kind === "Toes") { const from = at(s + "Foot").t; const f = at(s + "ToeBase"); turnTo([[s + "ToeBase", qmul(arc(sub(dotAt, from), sub(to, from)), f.q)]]); }
  } else {
    const by = want.by;
    if (kind === "Head") bend(["Neck", "Head"], by);
    if (kind === "Chest") bend(["Spine", "Spine1", "Spine2"], by);
    if (kind === "Hips") { const i = rig.at.Hips; way.hips.turn = rig.between(i, under.q[i], qnorm(qmul(by, start.q[i]))); }
    if (kind === "Shoulder" || kind === "Elbow" || kind === "Hand" || kind === "Toes") { const b = s + BONE[kind]; turnTo([[b, qmul(by, at(b).q)]]); }
    if (kind === "Knee") {
      const knee = at(s + "Leg").t, ankle = at(s + "Foot");
      leg(add(knee, turnBy(by, sub(ankle.t, knee))), qmul(by, ankle.q), knee);
    }
    if (kind === "Foot") { const f = at(s + "Foot"); leg(f.t, qmul(by, f.q), at(s + "Leg").t); }
  }
  return tidy(way);
}

/** The correction without this part. */
export function without(way0, part) {
  const way = cloneWay(way0), kind = part.part || part.id;
  if (kind === "Hips") way.hips = { move: NONE, turn: NONE };
  else if (kind === "Knee" || kind === "Foot") delete way.feet[part.side];
  else for (const b of OWNS[kind]) delete way.turns[(part.side || "") + b];
  return way;
}

function tidy(way) {
  const small = (v) => len(v) < 5e-4;
  for (const b in way.turns) if (small(way.turns[b])) delete way.turns[b];
  for (const s in way.feet) { const f = way.feet[s]; if (small(f.move) && small(f.turn) && Math.abs(f.swivel) < 5e-4) delete way.feet[s]; }
  return way;
}
export const isEmpty = (way) => !len(way.hips.move) && !len(way.hips.turn) && !Object.keys(way.turns).length && !Object.keys(way.feet).length;

const round = (v) => v.map((x) => Math.round(x * 1e4) / 1e4);
/** The numbers as they are kept. */
export function written(way) {
  const out = {};
  if (len(way.hips.move) || len(way.hips.turn)) out.hips = { move: round(way.hips.move), turn: round(way.hips.turn) };
  if (Object.keys(way.turns).length) out.turns = Object.fromEntries(Object.entries(way.turns).map(([b, v]) => [b, round(v)]));
  if (Object.keys(way.feet).length) out.feet = Object.fromEntries(Object.entries(way.feet).map(([s, f]) => [s, { move: round(f.move), turn: round(f.turn), swivel: round([f.swivel])[0] }]));
  return out;
}

/** What changed, in words: [{part, cm, degrees}], the biggest first. */
export function differences(rig, was, now, scale) {
  const out = [];
  for (const p of PARTS) {
    const a = pointOf(rig, was, p), b = pointOf(rig, now, p), cm = len(sub(a.t, b.t)) * scale * 100, degrees = len(toVector(qmul(b.q, inv(a.q)))) * 57.3;
    if (cm > 0.8 || degrees > 2) out.push({ id: p.id, name: p.name, cm: Math.round(cm), degrees: Math.round(degrees) });
  }
  return out.sort((x, y) => y.cm + y.degrees / 3 - x.cm - x.degrees / 3);
}
