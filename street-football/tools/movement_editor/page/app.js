// The page: choose a movement, stop on a moment, change the pose or write a note, send it.
import { Rig, shares, putAll, wayOf, slerp, sub, add, mul, len, inv, qmul, qnorm, turnBy, toTurn, toVector } from "./pose.js";
import { PARTS, partOf, pointOf, shaftOf, change, without, written, isEmpty, differences } from "./edit.js";
import { View } from "./view.js";
import { Store } from "./store.js";

const $ = (id) => document.getElementById(id), FPS = 60, clamp = (x, a, b) => Math.min(b, Math.max(a, x));
const make = (tag, props = {}, ...kids) => { const e = Object.assign(document.createElement(tag), props); e.append(...kids); return e; };
const PACE = { walk: "Walk", walk_fast: "Walk", jog: "Run", run: "Run", sprint: "Sprint", jog_backward: "Backward", side_step: "Side steps", idle: "Standing", idle_b: "Standing", guard: "Guard" };
const SAME = { Walk: ["walk", "walk_fast"], Run: ["jog", "run"], Sprint: ["sprint"], Backward: ["jog_backward"], "Side steps": ["side_step"], Standing: ["idle", "idle_b"], Guard: ["guard"] };
const NAMES = { roulette: "Roulette", feint: "Step-over", cut: "Sharp cut", turn_sprint: "Turn back", turn_run: "Turn back", kick_hard_a: "Hard shot A", kick_hard_b: "Hard shot B", kick_hard_c: "Hard shot C", kick_power: "Old shot",
  kick_curl: "Curled shot", kick_placed: "Low shot", chip: "Chip", volley: "Volley", pass: "Pass", pass_ready: "Getting ready", pass_long_ready: "Getting ready", cross_run: "Long pass", pass_long: "Long pass", cross_wing: "Cross from the wing",
  cross_stand: "Standing cross", receive_front: "First touch", receive: "First touch", stop_run: "Hard stop", stop: "Stop", tackle_run: "Slide tackle", tackle: "Slide tackle", tackle_stand: "Standing tackle", shoulder: "Shoulder charge",
  celebrate: "Fists", celebrate_knees: "On his knees", celebrate_jump: "Jump", celebrate_landed: "Fists" };
const EVERY = { Walk: "his walk, at every step", Run: "his run, at every step", Sprint: "his sprint, at every step", Standing: "how he stands", "Side steps": "his side steps", "Getting ready": "every time he gets ready like this" };

const view = new View($("view")), bodies = {}, takes = {};
let list, rig, takeNow, focus = [];
let move = "roulette", man = "man_2", frame = 0, playing = true, rate = 1, show = "now", part = null, tool = "move", close = false, stays = null, dirty = true, drag = null;
const store = new Store((state) => { saved = state; refresh(); });
let saved = "", undone = [], done = [];

/* ---- the recordings ---- */
const numbers = (s, Kind) => new Kind(Uint8Array.from(atob(s), (c) => c.charCodeAt(0)).buffer);
class Take {
  constructor(raw, rigOf) {
    Object.assign(this, { id: raw.id, frames: raw.frames, touches: raw.touches, down: raw.down, plays: raw.plays, rig: rigOf });
    this.base = numbers(raw.base, Float32Array); this.turns = numbers(raw.turns, Int16Array); this.wide = this.turns.length / raw.frames;
    this.spans = [];
    this.plays.forEach((_, f) => { const z = this.zone(f), last = this.spans.at(-1); if (last && last.name === z.name) last.to = f; else this.spans.push({ ...z, from: f, to: f }); });
  }
  world(f) { const b = this.base, i = f * 14; return { t: [b[i], b[i + 1], b[i + 2]], q: [b[i + 3], b[i + 4], b[i + 5], b[i + 6]], scale: b[i + 7] }; }
  ball(f) { const i = f * 14 + 11; return [this.base[i], this.base[i + 1], this.base[i + 2]]; }
  pose(f) {
    const i = f * 14, turns = [];
    for (let k = f * this.wide; k < (f + 1) * this.wide; k += 4) turns.push(qnorm([this.turns[k], this.turns[k + 1], this.turns[k + 2], this.turns[k + 3]]));
    return this.rig.pose(turns, [this.base[i + 8], this.base[i + 9], this.base[i + 10]]);
  }
  /** What plays at a picture, and its clock: {name, movements, at, side, cycle, share}. */
  zone(f) {
    const plays = this.plays[f], act = plays.filter((p) => !p[4] && p[2] >= 0.5).at(-1);
    if (act) return { name: NAMES[act[0]] || act[0], movements: [act[0]], at: act[1], side: act[3], cycle: 0, share: act[2] };
    const sums = {}; for (const p of plays) if (p[4]) sums[PACE[p[0]]] = (sums[PACE[p[0]]] || 0) + p[2];
    const name = Object.keys(sums).sort((a, b) => sums[b] - sums[a])[0] || "Standing", one = plays.find((p) => PACE[p[0]] === name);
    return { name, movements: SAME[name], at: one ? one[1] : 0, side: one ? one[3] : 1, cycle: 1, share: Math.min(1, sums[name] || 1) };
  }
  span(f) { return this.spans.find((s) => f >= s.from && f <= s.to); }
  /** The clock of a movement at a picture, seen from picture `k` (a stride goes on counting). null: it does not play there. */
  clock(z, f, k) {
    const at = (g) => this.plays[g]?.find((p) => z.movements.includes(p[0]) && p[2] > 0.02)?.[1];
    if (!z.cycle) return at(f) ?? null;
    let sum = at(k) ?? 0, last = at(k);
    for (let g = k; g !== f;) { g += Math.sign(f - k); const now = at(g); if (now === undefined || last === undefined) return null; let step = now - last; step -= Math.round(step); sum += step; last = now; }
    return sum;
  }
  /** The picture of this recording where a kept change belongs. */
  find(item) {
    if (item.man === man && item.move === this.id && item.frame < this.frames) return item.frame;
    let best = -1, near = 9;
    this.plays.forEach((ps, f) => { const p = ps.find((q) => item.movements.includes(q[0]) && q[2] > 0.3 && q[3] === item.side); if (!p) return; const d = Math.abs(p[1] - item.at); if (d < near) { near = d; best = f; } });
    return near < (item.cycle ? 0.03 : 0.05) ? best : -1;
  }
}

async function get(url, words) {
  const r = await fetch(url); if (!r.ok) throw new Error(url);
  if (!r.body || !words) return r.json();
  const parts = [], reader = r.body.getReader(); let size = 0;
  for (;;) { const { done: end, value } = await reader.read(); if (end) break; parts.push(value); size += value.length; $("wait").textContent = `${words} (${(size / 1e6).toFixed(1)} MB)`; }
  return JSON.parse(await new Blob(parts).text());
}
async function wear(id) {
  $("wait").hidden = false; const name = list.men.find((m) => m.id === id).name;
  bodies[id] ??= Promise.all([get(`data/body_${id}.json`, `Loading ${name}`), get(`data/moves_${id}.json`, `Loading the movements of ${name}`)]);
  const [body, moves] = await bodies[id];
  rig = new Rig(body.bones, body.names, body.flesh);
  takes[id] ??= Object.fromEntries(moves.map((m) => [m.id, new Take(m, rig)]));
  $("wait").textContent = "Dressing him";
  await view.wear(body, `data/${id}_photo.jpg`, `data/${id}_relief.jpg`);
  $("wait").hidden = true; man = id;
}
async function open(id, who, at) {
  const m = list.moves.find((x) => x.id === id) || list.moves[0]; who ??= m.man;
  try { if (who !== man || !rig || !view.figures) await wear(who); } catch { delete bodies[who]; $("wait").hidden = false; $("wait").textContent = "This did not load. Check the connection and choose the movement again."; return; }
  move = m.id; takeNow = takes[man][move]; part = null; frame = at ?? 0; done = []; undone = [];
  const n = takeNow.frames, spots = Array.from({ length: n }, (_, f) => { const w = takeNow.world(f), h = add(w.t, mul(turnBy(w.q, takeNow.pose(f).t[rig.at.Hips]), w.scale)); return [h[0], h[2]]; });
  focus = spots.map((_, f) => { let x = 0, z = 0, s = 0; for (let k = -14; k <= 14; k++) { const p = spots[clamp(f + k, 0, n - 1)], g = Math.exp(-k * k / 60); x += p[0] * g; z += p[1] * g; s += g; } return [x / s, z / s]; });
  camera("side"); setPlay(at === undefined); drawTime(); refresh();
}

/* ---- his changes ---- */
const live = () => [...store.items.values()].filter((i) => i.kind === "change" && i.state !== "kept").sort((a, b) => a.order - b.order);
let edits = [], rows = [], shown = new Map(), plain = new Map();
/** The numbers of a change as the game reads them (hand_edits.json). */
function recount() {
  edits = live().map((i) => Object.assign(i.edit, { item: i.id })); rows = takeNow ? shares(takeNow.plays, edits, FPS) : []; shown.clear(); plain.clear(); dirty = true;
}
const here = () => live().find((i) => takeNow.find(i) === Math.round(frame) && i.side === takeNow.zone(Math.round(frame)).side);
const editOf = (item) => edits.find((e) => e.item === item?.id);
function poseAt(f, skip) {
  const pose = takeNow.pose(f); putAll(rig, pose, edits, rows[f], takeNow.world(f), skip); return pose;
}
const finished = (f) => { if (!shown.has(f)) { const p = poseAt(f); rig.flesh(p); if (shown.size > 90) shown.clear(); shown.set(f, p); } return shown.get(f); };
const original = (f) => { if (!plain.has(f)) { const p = takeNow.pose(f); rig.flesh(p); if (plain.size > 90) plain.clear(); plain.set(f, p); } return plain.get(f); };
const between = (a, b, k) => ({ q: a.q.map((q, i) => slerp(q, b.q[i], k)), t: a.t.map((t, i) => add(t, mul(sub(b.t[i], t), k))) });

/** Undo keeps the list of items as it was. */
const snapshot = () => JSON.stringify([...store.items.values()]);
function keepFor(before) { if (before === snapshot()) return; done.push(before); if (done.length > 60) done.shift(); undone = []; }
function goBack(from, to) {
  if (!from.length) return; to.push(snapshot()); const was = new Map(JSON.parse(from.pop()).map((i) => [i.id, i]));
  for (const id of [...store.items.keys()]) if (!was.has(id)) store.remove(id);
  for (const [id, item] of was) if (JSON.stringify(store.items.get(id)) !== JSON.stringify(item)) store.put(item);
  refresh();
}

function newItem(f, kind) {
  const z = takeNow.zone(f), id = kind[0] + Date.now().toString(36) + Math.random().toString(36).slice(2, 6);
  return { id, kind, move, man, frame: f, zone: z.name, movements: z.movements, cycle: z.cycle, side: z.side, at: z.at, state: "new", note: "", part: "", made: Date.now(), order: Date.now(), version: list.version };
}
/** When it begins and ends (pictures) becomes the moments of the movement's own clock. */
function setSpan(item, from, to, shape = item.shape || "soft") {
  const k = takeNow.find(item), z = { movements: item.movements, cycle: item.cycle }, at = takeNow.clock(z, k, k);
  const pace = Math.max(1e-4, Math.abs((takeNow.clock(z, Math.min(k + 1, takeNow.frames - 1), k) ?? at) - (takeNow.clock(z, Math.max(k - 1, 0), k) ?? at)) / 2) * FPS;
  const reach = (f, step) => { for (let g = f; g !== k; g -= step) { const c = takeNow.clock(z, g, k); if (c !== null) return Math.abs(c - at); } return 0.05 * pace; };
  const most = item.cycle ? 0.5 : 99, a = Math.min(most, Math.max(0.05 * pace, reach(from, -1))), b = Math.min(most, Math.max(0.05 * pace, reach(to, 1)));
  item.shape = shape; const e = item.edit;
  if (shape === "all") Object.assign(e, { before: 0.08 * pace, after: 0.08 * pace, hold_before: 99, hold_after: 99 });
  else { const ramp = (x) => (shape === "hold" ? Math.min(0.1 * pace, x) : x); Object.assign(e, { before: ramp(a), after: ramp(b), hold_before: a - ramp(a), hold_after: b - ramp(b) }); }
  for (const n of ["before", "after", "hold_before", "hold_after"]) e[n] = Math.round(e[n] * 1e4) / 1e4;
}
function changeAt(f) {
  let item = here(); if (item) return item;
  const z = takeNow.zone(f); item = newItem(f, "change"); item.shape = "soft";
  item.edit = { movements: z.movements, at: z.at, full: Math.max(0.05, Math.round(z.share * 1000) / 1000), both: z.cycle > 0 && z.name !== "Standing" };
  store.items.set(item.id, item);
  // It leaves the moments of his other changes alone.
  const others = live().filter((i) => i !== item).map((i) => takeNow.find(i)).filter((k) => k >= 0), s = takeNow.span(f);
  const before = Math.max(...others.filter((k) => k < f), z.cycle ? 0 : s.from - 1, f - 9), after = Math.min(...others.filter((k) => k > f), z.cycle ? takeNow.frames - 1 : s.to + 1, f + 9);
  setSpan(item, clamp(before, 0, f), clamp(after, f, takeNow.frames - 1)); return item;
}
/** The correction of an item as he sees it: mirrored when this movement plays with the left foot. */
const wayShown = (item) => wayOf(item.edit, item.side < 0);
function writeWay(item, way) {
  for (const k of ["hips", "turns", "feet"]) delete item.edit[k];
  Object.assign(item.edit, written(way)); if (item.side < 0) Object.assign(item.edit, written(wayOf(item.edit, true)));
}
function describe(item) {
  const f = takeNow.find(item); if (f < 0) return;
  const e = editOf(item), was = poseAt(f, e), now = poseAt(f); item.words = differences(rig, was, now, takeNow.world(f).scale).slice(0, 5);
}

/* one finger's work on a part: begin, then each new place or turn */
function begin() {
  const f = Math.round(frame), before = snapshot(), item = changeAt(f); item.order = Date.now(); recount();
  const e = editOf(item); return { before, item, f, world: takeNow.world(f), under: poseAt(f, e), start: poseAt(f), way: wayShown(item), part: partOf(part) };
}
function work(d, want) {
  const way = change(rig, d.under, d.start, d.way, d.part, want, d.world, footStays()); writeWay(d.item, way); if (d.item.state !== "new") d.item.state = "new"; recount();
}
function finish(d) {
  if (isEmpty(wayOf(d.item.edit))) { store.items.delete(d.item.id); store.remove(d.item.id); } else { describe(d.item); store.put(d.item); }
  keepFor(d.before); refresh();
}
const footStays = () => stays ?? (() => { const s = partOf(part)?.side, d = +takeNow.down[Math.round(frame)]; return s === "Left" ? !!(d & 1) : !!(d & 2); })();
/** From the court to the space of his skeleton, and back. */
const toHim = (w, p) => mul(turnBy(inv(w.q), sub(p, w.t)), 1 / w.scale), toCourt = (w, p) => add(w.t, mul(turnBy(w.q, p), w.scale));

const NUDGE = {
  move: (p) => [["Up", [0, 1, 0]], ["Forward", [0, 0, 1]], [p.side ? "Out" : "To his left", [1, 0, 0]], ["Down", [0, -1, 0]], ["Back", [0, 0, -1]], [p.side ? "In" : "To his right", [-1, 0, 0]]],
  turn: () => [["Tip forward", [1, 0, 0]], ["Turn left", [0, 1, 0]], ["Lean left", [0, 0, -1]], ["Twist left", "+"], ["Tip back", [-1, 0, 0]], ["Turn right", [0, -1, 0]], ["Lean right", [0, 0, 1]], ["Twist right", "-"]],
};
function nudge(d, axis, times) {
  if (tool === "move") {
    const v = d.part.side === "Right" ? [-axis[0], axis[1], axis[2]] : axis;
    work(d, { to: add(pointOf(rig, d.start, d.part).t, mul(v, 0.01 * times / d.world.scale)) });
  } else work(d, { by: toTurn(mul(axis === "+" || axis === "-" ? mul(shaftOf(rig, d.start, d.part), axis === "+" ? 1 : -1) : axis, 2 * times / 57.2958)) });
}

/* ---- the gizmo, the dots, his fingers on the picture ---- */
const gizmo = view.gizmo;
gizmo.addEventListener("mouseDown", () => { drag = begin(); drag.turn = view.handle.quaternion.toArray(); });
gizmo.addEventListener("objectChange", () => {
  if (!drag) return; const w = drag.world;
  if (tool === "move") work(drag, { to: toHim(w, view.handle.position.toArray()) });
  else { const by = qmul(view.handle.quaternion.toArray(), inv(drag.turn)); work(drag, { by: qnorm(qmul(qmul(inv(w.q), by), w.q)) }); }
});
gizmo.addEventListener("mouseUp", () => { const d = drag; drag = null; if (d) finish(d); });
const dots = PARTS.map((p) => { const i = make("i"); $("dots").append(i); return i; });
let spots = [];
function placeDots(pose, world) {
  const on = !playing && show === "now"; $("dots").hidden = !on; const p = on && part ? partOf(part) : null, changed = new Set((here()?.words || []).map((w) => w.id));
  spots = on ? PARTS.map((q) => view.screen(toCourt(world, pointOf(rig, pose, q).t))) : [];
  const middle = on ? view.screen(toCourt(world, pointOf(rig, pose, partOf("Hips")).t))[2] : 0;
  spots.forEach((s, i) => { dots[i].style.transform = `translate(${s[0]}px,${s[1]}px)`; dots[i].className = (PARTS[i].id === part ? "on " : "") + (changed.has(PARTS[i].id) ? "changed" : ""); dots[i].hidden = !!p && PARTS[i].id !== part && close; dots[i].style.opacity = s[2] > middle && PARTS[i].side ? 0.55 : 1; });
  gizmo.enabled = gizmo.visible = !!p; if (!p) return void gizmo.detach();
  if (!drag) {
    const at = pointOf(rig, pose, p); view.handle.position.fromArray(toCourt(world, at.t)); view.handle.quaternion.fromArray(qnorm(qmul(world.q, at.q)));
    const mode = tool === "move" ? "translate" : "rotate"; if (gizmo.mode !== mode) gizmo.setMode(mode); gizmo.setSpace(mode === "rotate" ? "local" : "world"); if (gizmo.object !== view.handle) gizmo.attach(view.handle);
  }
}
const fingers = new Map(); let tap = null, pinch = 0;
const canvas = $("view");
canvas.addEventListener("pointerdown", (e) => {
  if (gizmo.dragging) return; canvas.setPointerCapture(e.pointerId); fingers.set(e.pointerId, [e.clientX, e.clientY]);
  tap = fingers.size === 1 ? { x: e.clientX, y: e.clientY } : null; pinch = 0;
});
canvas.addEventListener("pointermove", (e) => {
  const was = fingers.get(e.pointerId); if (!was || gizmo.dragging) return;
  const o = view.orbit, dx = e.clientX - was[0], dy = e.clientY - was[1]; fingers.set(e.pointerId, [e.clientX, e.clientY]);
  if (tap && Math.hypot(e.clientX - tap.x, e.clientY - tap.y) > 8) tap = null;
  if (fingers.size === 1 && !tap) { o.yaw -= dx * 0.008; o.pitch = clamp(o.pitch + dy * 0.006, -0.12, 1.45); }
  if (fingers.size === 2) { const [a, b] = [...fingers.values()], d = Math.hypot(a[0] - b[0], a[1] - b[1]); if (pinch) o.dist = clamp(o.dist * pinch / d, 0.7, 14); pinch = d; o.up = clamp(o.up + dy * o.dist * 0.0006, -0.8, 1); }
  dirty = true; markCamera(null);
});
const lift = (e) => {
  if (!fingers.delete(e.pointerId)) return; pinch = 0; if (e.type === "pointercancel" || !tap || gizmo.dragging) return void (tap = null);
  const box = canvas.getBoundingClientRect(), x = tap.x - box.left, y = tap.y - box.top; tap = null;
  if (playing) return setPlay(false);
  let best = null, near = 34; spots.forEach((s, i) => { const d = Math.hypot(s[0] - x, s[1] - y) + (PARTS[i].id === part ? 6 : 0); if (d < near) { near = d; best = PARTS[i].id; } });
  if (best || part) choose(best);
};
canvas.addEventListener("pointerup", lift); canvas.addEventListener("pointercancel", lift);
canvas.addEventListener("wheel", (e) => { e.preventDefault(); view.orbit.dist = clamp(view.orbit.dist * Math.exp(e.deltaY * 0.001), 0.7, 14); dirty = true; }, { passive: false });
function choose(id) { part = id; stays = null; if (id === null) near(false); if (partOf(id)?.part === "Toes") tool = "turn"; refresh(); }

/* ---- the camera ---- */
const CAMERAS = [["side", "Side", Math.PI / 2, 0.12, 4.9], ["front", "Front", 0, 0.12, 4.9], ["back", "Back", Math.PI, 0.16, 4.9], ["match", "Match", Math.PI / 2, 0.62, 8.5]];
let cameraNow = "";
/** From his right, from the front... by the way he faces now. */
function camera(id) {
  const c = CAMERAS.find((x) => x[0] === id), z = turnBy(takeNow.world(Math.round(frame)).q, [0, 0, 1]), way = Math.atan2(z[0], z[2]);
  Object.assign(view.orbit, { yaw: way - (id === "side" || id === "match" ? Math.PI / 2 : -c[2]), pitch: c[3], dist: close ? 1.7 : c[4], up: 0 }); markCamera(id); dirty = true;
}
function markCamera(id) { if (cameraNow === id) return; cameraNow = id; seg("cameras", CAMERAS.map((c) => [c[0], c[1]]), () => cameraNow, camera); }
function near(on) { if (close === on) return; close = on; view.orbit.dist = on ? 1.7 : 4.9; view.orbit.up = 0; $("near").setAttribute("aria-pressed", on); dirty = true; }
$("near").onclick = () => near(!close);
function seg(box, options, get, set) {
  $(box).replaceChildren(...options.map(([v, n]) => { const b = make("button", { type: "button", textContent: n, onclick: () => { set(v); seg(box, options, get, set); } }); b.setAttribute("aria-pressed", get() === v); return b; }));
}

/* ---- the time ---- */
const track = $("track");
function drawTime() {
  $("zones").replaceChildren(...takeNow.spans.map((s) => { const e = make("span", { textContent: s.name, className: s.cycle ? "" : "act" }); e.style.flex = `${s.to - s.from + 1} 1 0`; return e; })); track.setAttribute("aria-valuemax", takeNow.frames - 1);
}
const left = (f) => `${f / (takeNow.frames - 1) * 100}%`;
function drawMarks() {
  const marks = takeNow.touches.map(([f]) => { const u = make("u", { title: "The foot meets the ball" }); u.style.left = left(f); return u; });
  for (const i of store.items.values()) { if (i.move !== move) continue; const f = takeNow.find(i); if (f < 0) continue; const b = make("b", { className: i.kind === "note" ? "note" : i.state === "kept" ? "kept" : "" }); b.style.left = left(f); marks.push(b); }
  $("marks").replaceChildren(...marks); drawBand();
}
function bandOf(item) {
  const e = editOf(item), n = edits.indexOf(e), k = takeNow.find(item), on = (f) => rows[f] && rows[f][n][item.side < 0 ? 1 : 0] > 0.004; if (n < 0 || k < 0) return null;
  let a = k, b = k; while (a > 0 && on(a - 1)) a--; while (b < takeNow.frames - 1 && on(b + 1)) b++; return [Math.max(0, a - 1), Math.min(takeNow.frames - 1, b + 1)];
}
function drawBand() {
  const item = playing ? null : here(), span = item && bandOf(item); $("band").hidden = !span; if (!span) return;
  $("band").style.left = left(span[0]); $("band").style.right = `calc(100% - ${left(span[1])})`; for (const i of ["band-from", "band-to"]) $(i).hidden = item.shape === "all";
}
const frameAt = (e) => { const b = track.getBoundingClientRect(); return clamp((e.clientX - b.left) / b.width, 0, 1) * (takeNow.frames - 1); };
track.addEventListener("pointerdown", (e) => {
  track.setPointerCapture(e.pointerId); const end = e.target.id === "band-from" ? 0 : e.target.id === "band-to" ? 1 : -1;
  if (end < 0) { setPlay(false); go(Math.round(frameAt(e))); track.onpointermove = (m) => go(Math.round(frameAt(m))); track.onpointerup = track.onpointercancel = () => { track.onpointermove = null; snap(); }; return; }
  const item = here(), span = bandOf(item), before = snapshot(), k = takeNow.find(item);
  track.onpointermove = (m) => { const f = Math.round(frameAt(m)); if (end) span[1] = Math.max(k + 3, f); else span[0] = Math.min(k - 3, f); setSpan(item, clamp(span[0], 0, k), clamp(span[1], k, takeNow.frames - 1)); item.state = "new"; recount(); drawBand(); };
  track.onpointerup = track.onpointercancel = () => { track.onpointermove = null; store.put(item); keepFor(before); refresh(); };
});
/** Let go near one of his changes: the time goes to it. */
function snap() { let best = null; for (const i of store.items.values()) { if (i.move !== move || i.state === "kept") continue; const f = takeNow.find(i); if (f >= 0 && Math.abs(f - frame) <= takeNow.frames / 60 && (best === null || Math.abs(f - frame) < Math.abs(best - frame))) best = f; } if (best !== null) go(best); }
track.addEventListener("keydown", (e) => { const s = { ArrowLeft: -1, ArrowRight: 1, PageDown: -10, PageUp: 10 }[e.key]; if (s) { e.preventDefault(); step(s); } });
function go(f) { f = clamp(f, 0, takeNow.frames - 1); if (Math.round(f) !== Math.round(frame)) { frame = f; stays = null; if (!playing) refresh(false); } frame = f; dirty = true; }
const step = (n) => { setPlay(false); go(Math.round(frame) + n); };
function setPlay(on) { playing = on; if (!on) frame = Math.round(frame); else if (frame >= takeNow.frames - 1) frame = 0; $("play").innerHTML = on ? '<svg viewBox="0 0 24 24"><path class="fill" d="M6 5h4v14H6zM14 5h4v14h-4z"/></svg>' : '<svg viewBox="0 0 24 24"><path class="fill" d="M7 4.5v15l12-7.5z"/></svg>'; $("play").setAttribute("aria-label", on ? "Stop" : "Play"); refresh(); }
$("play").onclick = () => setPlay(!playing); $("back").onclick = () => step(-1); $("next").onclick = () => step(1);
$("undo").onclick = () => goBack(done, undone); $("redo").onclick = () => goBack(undone, done);

/* ---- the tools ---- */
function refresh(all = true) {
  if (!takeNow) return; if (all) { recount(); drawMarks(); } else drawBand();
  $("move-name").textContent = list.moves.find((m) => m.id === move).name; $("man-name").textContent = list.men.find((m) => m.id === man).name;
  $("undo").disabled = !done.length; $("redo").disabled = !undone.length; const n = fresh().length; $("count").hidden = !n; $("count").textContent = n; drawPanel(); dirty = true;
}
const seconds = (f) => `${(f / FPS).toFixed(2)} s`;
function missed() {
  const f0 = Math.round(frame), out = [];
  for (const [f, side] of takeNow.touches) {
    if (!rows[f]?.some((r) => r[0] + r[1] > 0.01)) continue; const s = side ? "Right" : "Left", a = takeNow.pose(f), b = poseAt(f), w = takeNow.world(f).scale;
    const gap = Math.min(...["Foot", "ToeBase"].map((n) => len(sub(rig.place(a, rig.at[s + n]).t, rig.place(b, rig.at[s + n]).t)))) * w; if (gap > 0.03) out.push([f, s.toLowerCase(), gap]);
  }
  return out.sort((x, y) => Math.abs(x[0] - f0) - Math.abs(y[0] - f0))[0];
}
function drawPanel() {
  const box = $("panel"), f = Math.round(frame), item = playing ? null : here(), z = takeNow.zone(f), p = partOf(part), scroll = box.scrollTop, kids = [];
  const plainButton = (text, fn, more = {}) => make("button", { type: "button", className: "plain", textContent: text, onclick: fn, ...more });
  if (playing) { kids.push(make("p", { textContent: "Stop on a moment, then touch a part of his body." }), make("div", { className: "line" }, plainButton("Stop here", () => setPlay(false)))); return void box.replaceChildren(...kids); }
  if (show !== "now") { kids.push(make("p", { textContent: show === "was" ? "This is how he was before your changes." : "On the left how he was, on the right with your changes." }), make("div", { className: "line" }, plainButton("Back to the tools", () => setShow("now")))); return void box.replaceChildren(...kids); }
  if (p) {
    const tools = make("div", { className: "seg" }); for (const [v, n] of p.part === "Toes" ? [["turn", "Turn"]] : [["move", "Move"], ["turn", "Turn"]]) { const b = make("button", { type: "button", textContent: n, onclick: () => { tool = v; refresh(false); } }); b.setAttribute("aria-pressed", tool === v); tools.append(b); }
    kids.push(make("div", { className: "head" }, make("h2", { textContent: p.name }), tools, make("button", { className: "round", textContent: "×", ariaLabel: "Leave this part", onclick: () => choose(null) })));
    const grid = make("div", { className: tool === "move" ? "grid" : "grid four" });
    for (const [n, axis] of NUDGE[tool](p)) grid.append(holds(make("button", { type: "button", textContent: n }), axis)); kids.push(grid);
    if (p.part === "Knee") { const c = make("input", { type: "checkbox", checked: footStays(), onchange: (e) => { stays = e.target.checked; } }); kids.push(make("label", { className: "check" }, c, "Keep the foot where it is")); }
  } else {
    const row = make("div", { className: "parts" }, ...PARTS.map((q) => plainButton(q.name, () => choose(q.id))));
    kids.push(make("p", { textContent: item ? "Your change at this moment. Touch a dot to go on." : "Touch a dot on his body, or choose a part." }), row);
  }
  const wrong = missed();
  if (wrong) kids.push(make("p", { className: "warn", style: "margin-top:8px", textContent: `At ${seconds(wrong[0])} his ${wrong[1]} foot no longer meets the ball (${Math.round(wrong[2] * 100)} cm away).` }));
  if (item) {
    const shapes = make("div", { className: "seg" }); for (const [v, n] of [["soft", "Soft"], ["hold", "Hold"], ["all", "Whole movement"]]) { const b = make("button", { type: "button", textContent: n, onclick: () => reshape(item, v) }); b.setAttribute("aria-pressed", item.shape === v); shapes.append(b); }
    kids.push(make("div", { className: "line" }, shapes));
    if (z.cycle && z.name !== "Standing") { const c = make("input", { type: "checkbox", checked: item.edit.both, onchange: (e) => { const b = snapshot(); item.edit.both = e.target.checked; item.state = "new"; store.put(item); keepFor(b); refresh(); } }); kids.push(make("label", { className: "check" }, c, "The same on the other side")); }
    const line = make("div", { className: "line" }, plainButton(item.note ? "Change the note" : "Write a note", () => note(item)));
    if (p) line.append(plainButton("Undo this part", () => { const b = snapshot(); writeWay(item, without(wayShown(item), p)); if (isEmpty(wayOf(item.edit))) store.remove(item.id); else { recount(); describe(item); store.put(item); } keepFor(b); refresh(); }));
    line.append(plainButton("Delete this change", () => { const b = snapshot(); store.remove(item.id); keepFor(b); refresh(); })); kids.push(line);
  } else kids.push(make("div", { className: "line" }, plainButton("Write a note", () => note(null))));
  kids.push(make("p", { className: "small", style: "margin:8px 0 0", textContent: `A change here is for ${EVERY[z.name] || `every ${z.name.toLowerCase()}`}, for all your players.` }));
  box.replaceChildren(...kids); box.scrollTop = scroll;
}
function reshape(item, shape) { const b = snapshot(), k = takeNow.find(item), s = bandOf(item) || [k - 9, k + 9]; if (item.shape === "all") { s[0] = k - 9; s[1] = k + 9; } setSpan(item, clamp(s[0], 0, k), clamp(s[1], k, takeNow.frames - 1), shape); item.state = "new"; store.put(item); keepFor(b); refresh(); }
/** A button that goes on as long as it is held. */
function holds(b, axis) {
  let d = null, n = 0, timer = 0; const once = () => { n++; nudge(d, axis, n); };
  const stop = () => { clearTimeout(timer); if (!d) return; const was = d; d = null; finish(was); };
  b.addEventListener("pointerdown", (e) => { e.preventDefault(); b.setPointerCapture(e.pointerId); d = begin(); n = 0; once(); const again = () => { once(); timer = setTimeout(again, 45); }; timer = setTimeout(again, 350); });
  for (const t of ["pointerup", "pointercancel", "lostpointercapture"]) b.addEventListener(t, stop);
  b.addEventListener("click", (e) => { if (e.detail === 0) { d = begin(); n = 0; once(); stop(); } }); return b;
}
function setShow(v) { show = v; seg("compare", [["was", "Before"], ["now", "After"], ["both", "Both"]], () => show, setShow); $("halves").hidden = v !== "both"; refresh(); }

/* ---- notes, and sending ---- */
for (const b of document.querySelectorAll("[data-close]")) b.onclick = () => b.closest("dialog").close();
for (const d of document.querySelectorAll("dialog")) d.addEventListener("click", (e) => { if (e.target === d) d.close(); });
let noteFor = null;
function note(item) {
  setPlay(false); noteFor = item; const f = Math.round(frame), p = partOf(part); $("note-where").textContent = `${takeNow.zone(f).name}, ${seconds(f)}${p ? ", " + p.name.toLowerCase() : ""}`;
  $("note-text").value = item?.note || ""; $("noting").showModal(); $("note-text").focus();
}
$("note-form").addEventListener("submit", (e) => {
  e.preventDefault(); const text = $("note-text").value.trim(), b = snapshot(); let item = noteFor;
  if (item) { item.note = text; item.state = "new"; if (!text && item.kind === "note") store.remove(item.id); else store.put(item); }
  else if (text) { item = newItem(Math.round(frame), "note"); item.note = text; item.part = partOf(part)?.name || ""; store.put(item); }
  $("noting").close(); keepFor(b); refresh();
});
const fresh = () => [...store.items.values()].filter((i) => i.state === "new" && (i.kind === "change" || i.note));
const nameOf = (i) => { const m = list.moves.find((x) => x.id === i.move)?.name || i.move; return `${m}${m === i.zone ? "" : ` (${i.zone.toLowerCase()})`}, ${seconds(i.frame)}`; };
const wordsOf = (i) => (i.kind === "note" ? (i.part ? i.part + ": " : "") + i.note : (i.words || []).slice(0, 3).map((w) => `${w.name.toLowerCase()} ${w.cm > 1 ? w.cm + " cm" : w.degrees + "°"}`).join(", ") + (i.note ? `. ${i.note}` : ""));
const STATE = { new: "Not sent yet", sent: "Sent", trying: "I'm putting it in the game", film: "Film ready, tell me if I keep it", kept: "In the game", back: "Not kept" };
function drawItems() {
  const all = [...store.items.values()].filter((i) => i.kind === "change" || i.note).sort((a, b) => (a.state === "new" ? 0 : 1) - (b.state === "new" ? 0 : 1) || b.made - a.made);
  $("items").replaceChildren(...(all.length ? all.map((i) => make("div", { className: "item" }, make("strong", { textContent: nameOf(i) }), make("button", { type: "button", className: "plain", textContent: "Show", onclick: async () => { $("sending").close(); await open(i.move, i.man, i.frame); setPlay(false); } }),
    make("p", { textContent: wordsOf(i) }), make("p", { className: "state", textContent: (STATE[i.state] || i.state) + (i.answer ? ". " + i.answer : "") }))) : [make("p", { textContent: "Nothing yet. Stop on a moment and touch a part of his body, or write a note." })]));
  $("send-copy").value = message().text; $("send").disabled = !fresh().length && !$("send-words").value.trim();
}
function message() {
  const items = fresh(), words = $("send-words").value.trim(), lines = items.map((i, n) => `${n + 1}. ${nameOf(i)}: ${wordsOf(i)} [${i.id}]`);
  const text = [`My changes from the movement editor page:`, ...lines, words && `Also: ${words}`].filter(Boolean).join("\n"); return { from: "movement editor", text, items: items.map((i) => i.id) };
}
$("open-send").onclick = () => { $("sent").textContent = saved === "alone" ? "I can't reach the page's storage now. Your changes stay on this device." : ""; drawItems(); $("sending").showModal(); $("sending").scrollTop = 0; };
$("send-words").addEventListener("input", drawItems);
$("copy").onclick = () => { $("send-copy").select(); navigator.clipboard?.writeText($("send-copy").value).then(() => { $("copy").textContent = "Copied"; }, () => { $("copy").textContent = "Select the words and copy them"; }); };
globalThis.claude?.use?.("room").then(async (room) => {
  const can = await room?.canSendToClaudeSession?.().catch(() => "off"); $("send").hidden = can !== "available";
  const deliver = "userActivation" in MessageEvent.prototype ? "send" : "stage";
  $("send").onclick = () => {
    const m = message(); $("sent").textContent = "";
    room.sendToClaudeSession(m, { deliver }).then(() => { for (const id of m.items) { const i = store.items.get(id); if (i) { i.state = "sent"; store.put(i); } } $("send-words").value = ""; refresh(); drawItems(); $("sent").textContent = "Check the channel."; })
      .catch(() => { $("sent").textContent = "This may not have reached Claude."; });
  };
}).catch(() => {});
$("help").onclick = () => $("helping").showModal();
$("open-moves").onclick = () => { drawMoves(); $("moves").showModal(); $("moves").scrollTop = 0; };
function drawMoves() {
  seg("men", list.men.map((m) => [m.id, m.name]), () => man, async (id) => { const f = Math.round(frame); $("moves").close(); await open(move, id, Math.min(f, takes[id]?.[move]?.frames - 1 || f)); setPlay(true); });
  const groups = [...new Set(list.moves.map((m) => m.group))], has = new Set([...store.items.values()].map((i) => i.move));
  $("move-list").replaceChildren(...groups.map((g) => make("div", {}, make("h3", { textContent: g }), make("div", { className: "list" }, ...list.moves.filter((m) => m.group === g).map((m) => {
    const b = make("button", { type: "button", textContent: m.name, onclick: () => { $("moves").close(); open(m.id); } }); if (has.has(m.id)) b.append(make("em", { title: "You changed this one" })); b.setAttribute("aria-pressed", m.id === move); return b; })))));
}

/* ---- every picture ---- */
let last = 0;
function loop(now) {
  requestAnimationFrame(loop); const dt = Math.min(0.1, (now - last) / 1000); last = now; if (!takeNow || !view.figures) return;
  if (playing) { frame += dt * FPS * rate; if (frame > takeNow.frames - 1) frame = 0; dirty = true; }
  if (!dirty && view.w === canvas.clientWidth && view.h === canvas.clientHeight) return; dirty = false;
  const i = Math.floor(frame), j = Math.min(i + 1, takeNow.frames - 1), k = frame - i, wa = takeNow.world(i), wb = takeNow.world(j);
  const world = k ? { t: add(wa.t, mul(sub(wb.t, wa.t), k)), q: slerp(wa.q, wb.q, k), scale: wa.scale } : wa, mix = (fn) => (k ? between(fn(i), fn(j), k) : fn(i));
  const pose = mix(finished), was = show !== "now" || !playing ? mix(original) : null, f = view.figures;
  f.now.show(pose, world); if (was) { f.was.show(was, world); f.ghost.show(was, world); }
  const b0 = takeNow.ball(i), b1 = takeNow.ball(j); view.ball.position.fromArray(add(b0, mul(sub(b1, b0), k)));
  const a = focus[i], b = focus[j], p = close && part ? toCourt(world, pointOf(rig, pose, partOf(part)).t) : null; if (!drag) { if (p) view.target.fromArray(p); else view.target.set(a[0] + (b[0] - a[0]) * k, close ? 1.1 : 0.84, a[1] + (b[1] - a[1]) * k); }
  view.size(); view.place(view.w / view.h); placeDots(pose, world); view.draw(show, show === "now" && !playing && edits.length > 0);
  $("now").style.left = left(frame); $("clock").textContent = seconds(frame); track.setAttribute("aria-valuenow", Math.round(frame));
}
addEventListener("resize", () => { dirty = true; });

async function start(kept) {
  setShow("now"); seg("speed", [[1, "1×"], [0.5, "½"], [0.2, "⅕"]], () => rate, (v) => { rate = v; }); requestAnimationFrame(loop);
  try { list = await get("data/moves.json"); } catch { $("wait").textContent = "This did not load. Check the connection and open the page again."; return; }
  await open(kept?.move || "roulette", kept?.man, kept?.frame);
}
const hot = globalThis.claude?.hot; hot?.snapshot?.(() => ({ move, man, frame: Math.round(frame) })); if (hot?.ready) hot.ready(start); else start(hot?.data);
