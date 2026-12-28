// Compares the page's sums (page/pose.js) with the game's (HandEdits): node check.mjs <base.json> <edited.json> <edits.json> <case> <body.glb> <flesh.json>
// base and edited: dumps of tests/move_film.tscn with bones=pose, without and with edits=.
import { readFileSync } from "node:fs";
import { Rig, shares, putAll, sub, len, turnBy, add, mul } from "./page/pose.js";
const [, , base, edited, editsAt, name, glb, flesh] = process.argv, read = (p) => JSON.parse(readFileSync(p, "utf8"));
const raw = readFileSync(glb), doc = JSON.parse(raw.subarray(20, 20 + raw.readUInt32LE(12)).toString());
const joints = doc.skins[0].joints, parent = {}; doc.nodes.forEach((n, i) => (n.children || []).forEach((c) => { parent[c] = i; }));
const bones = joints.map((j) => { const n = doc.nodes[j]; return { n: n.name.split("_").slice(1).join("_"), p: joints.indexOf(parent[j]), t: n.translation || [0, 0, 0], q: n.rotation || [0, 0, 0, 1] }; });
const list = (f) => { const d = read(f); return Array.isArray(d) ? { names: d[0].names, poses: d.filter((r) => r.case === name).map((r) => r.pose) } : d[name]; };
const a = list(base), b = list(edited), edits = read(editsAt).edits, rig = new Rig(bones, a.names, read(flesh));
const rows = shares(a.poses.map((p) => p.plays), edits);
let worst = 0, at = "", moved = 0, outside = 0;
a.poses.forEach((p, f) => {
  const world = { t: p.at, q: p.turn, scale: p.scale }, mine = rig.pose(p.bones, p.hips), plain = rig.pose(p.bones, p.hips), game = rig.pose(b.poses[f].bones, b.poses[f].hips);
  putAll(rig, mine, edits, rows[f], world);
  for (const n of a.names) {
    const place = (pose) => mul(rig.place(pose, rig.at[n]).t, p.scale), gap = len(sub(place(mine), place(game))), far = len(sub(place(plain), place(game)));
    moved = Math.max(moved, far);
    if (rows[f].every((r) => r[0] + r[1] === 0)) outside = Math.max(outside, far);
    if (gap > worst) { worst = gap; at = `${n} at picture ${f}`; }
  }
});
console.log(`page and game differ by ${(worst * 1000).toFixed(2)} mm at most (${at}); the edit moves him by ${(moved * 100).toFixed(1)} cm; outside of its moment the game changes by ${(outside * 1000).toFixed(2)} mm`);
