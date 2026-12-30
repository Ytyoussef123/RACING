// The lighter copies of the user's full models, worn by them far from the camera (body.json lighter_copies, LighterCopy).
//   npm install --prefix <work folder> meshoptimizer        (once; meshoptimizer 1.3.0, MIT), then copy this file there and:
//   node lighter_copies.mjs <folder of the bodies>          all the copies of the user's men: man_N_mid.glb, man_N_far.glb
//   node lighter_copies.mjs <from.glb> <to.glb> <triangles> [light] [picture] [part]       one copy, other weights
// Every point of a copy is a point of the full model, with its place, its light, its place on the pictures, its cloth and its
// bones untouched: only triangles too small to be seen from there are joined. So a copy moves and is dressed exactly as he is.
// RUN IT AGAIN whenever a full model (man_N_real.glb) has changed: clothes, shoulders, back joints... (lighter_copy_test says
// so), then open the project once (import). A few seconds.
// Weights (tried 2026-12-30 with tests/copies_look, eight ways: what is seen hardly depends on them): light 0.3, picture 3, part 0.5.
import { readFileSync, writeFileSync } from 'node:fs';
import { MeshoptSimplifier as simplifier } from 'meshoptimizer';

const SIZES = { SCALAR: 1, VEC2: 2, VEC3: 3, VEC4: 4, MAT4: 16 };
const KINDS = { 5121: Uint8Array, 5123: Uint16Array, 5125: Uint32Array, 5126: Float32Array };

function readGlb(path) {
	const raw = readFileSync(path);
	const size = raw.readUInt32LE(12);
	const doc = JSON.parse(raw.subarray(20, 20 + size).toString('utf8'));
	const blob = raw.subarray(28 + size);
	const read = (index) => {
		const a = doc.accessors[index];
		const view = doc.bufferViews[a.bufferView];
		const Kind = KINDS[a.componentType];
		const from = (view.byteOffset ?? 0) + (a.byteOffset ?? 0);
		const count = a.count * SIZES[a.type];
		return new Kind(Uint8Array.from(blob.subarray(from, from + count * Kind.BYTES_PER_ELEMENT)).buffer);
	};
	return { doc, read };
}

function writeGlb(path, doc, arrays) {
	const parts = [];
	let at = 0;
	const views = [];
	const accessors = arrays.map(({ data, type, kind, target, normalized, bounds }) => {
		const bytes = Buffer.from(data.buffer, data.byteOffset, data.byteLength);
		views.push({ buffer: 0, byteOffset: at, byteLength: bytes.length, ...(target ? { target } : {}) });
		const pad = (4 - (bytes.length % 4)) % 4;
		parts.push(bytes, Buffer.alloc(pad));
		at += bytes.length + pad;
		return { bufferView: views.length - 1, componentType: kind, count: data.length / SIZES[type], type,
			...(normalized ? { normalized } : {}), ...(bounds ?? {}) };
	});
	const out = { ...doc, accessors, bufferViews: views, buffers: [{ byteLength: at }] };
	let text = Buffer.from(JSON.stringify(out));
	text = Buffer.concat([text, Buffer.alloc((4 - (text.length % 4)) % 4, 0x20)]);
	const head = Buffer.alloc(20);
	head.writeUInt32LE(0x46546c67, 0);
	head.writeUInt32LE(2, 4);
	head.writeUInt32LE(28 + text.length + at, 8);
	head.writeUInt32LE(text.length, 12);
	head.writeUInt32LE(0x4e4f534a, 16);
	const mid = Buffer.alloc(8);
	mid.writeUInt32LE(at, 0);
	mid.writeUInt32LE(0x004e4942, 4);
	writeFileSync(path, Buffer.concat([head, text, mid, ...parts]));
}

async function lighter(body, wanted, weights) {
	await simplifier.ready;
	const { place, normal, uv, round, color } = body;
	const count = place.length / 3;
	// What the simplifier must keep besides the shape: the light (normals), where he is on his pictures, what is cloth.
	const wide = 9;
	const kept = new Float32Array(count * wide);
	for (let i = 0; i < count; i++) {
		kept.set(normal.subarray(i * 3, i * 3 + 3), i * wide);
		kept.set(uv.subarray(i * 2, i * 2 + 2), i * wide + 3);
		kept[i * wide + 5] = color[i * 4] / 255;
		kept[i * wide + 6] = color[i * 4 + 1] / 255;
		kept[i * wide + 7] = color[i * 4 + 2] / 255;
		kept[i * wide + 8] = round[i * 2 + 1];
	}
	const { n, p } = weights;
	const [indices, error] = simplifier.simplifyWithAttributes(body.indices, place, 3, kept, wide,
		[n, n, n, p, p, weights.region, 0.1, 0.05, 0.1], null, wanted * 3, 1, []);
	return { indices, error: error * simplifier.getScale(place, 3) };
}

function load(path) {
	const { doc, read } = readGlb(path);
	const part = doc.meshes[0].primitives[0];
	const at = part.attributes;
	return { doc, read, part, place: read(at.POSITION), normal: read(at.NORMAL), uv: read(at.TEXCOORD_0),
		round: read(at.TEXCOORD_1), color: read(at.COLOR_0), joints: read(at.JOINTS_0), share: read(at.WEIGHTS_0),
		indices: Uint32Array.from(read(part.indices)) };
}

function save(path, body, indices) {
	const [map, points] = simplifier.compactMesh(indices);
	const pick = (data, size) => {
		const out = new data.constructor(points * size);
		for (let i = 0; i < map.length; i++) {
			if (map[i] !== 0xffffffff) out.set(data.subarray(i * size, i * size + size), map[i] * size);
		}
		return out;
	};
	const { doc, read } = body;
	const place = pick(body.place, 3);
	const min = [0, 1, 2].map((k) => place.reduce((m, v, i) => (i % 3 === k ? Math.min(m, v) : m), Infinity));
	const max = [0, 1, 2].map((k) => place.reduce((m, v, i) => (i % 3 === k ? Math.max(m, v) : m), -Infinity));
	const arrays = [
		{ data: place, type: 'VEC3', kind: 5126, target: 34962, bounds: { min, max } },
		{ data: pick(body.normal, 3), type: 'VEC3', kind: 5126, target: 34962 },
		{ data: pick(body.uv, 2), type: 'VEC2', kind: 5126, target: 34962 },
		{ data: pick(body.round, 2), type: 'VEC2', kind: 5126, target: 34962 },
		{ data: pick(body.color, 4), type: 'VEC4', kind: 5121, target: 34962, normalized: true },
		{ data: pick(body.joints, 4), type: 'VEC4', kind: 5121, target: 34962 },
		{ data: pick(body.share, 4), type: 'VEC4', kind: 5126, target: 34962 },
		{ data: indices, type: 'SCALAR', kind: 5125, target: 34963 },
		{ data: read(doc.skins[0].inverseBindMatrices), type: 'MAT4', kind: 5126 },
	];
	const skins = [{ ...doc.skins[0], inverseBindMatrices: 8 }];
	const attributes = { POSITION: 0, NORMAL: 1, TEXCOORD_0: 2, TEXCOORD_1: 3, COLOR_0: 4, JOINTS_0: 5, WEIGHTS_0: 6 };
	writeGlb(path, { ...doc, skins, meshes: [{ name: 'body', primitives: [{ attributes, indices: 7 }] }] }, arrays);
	return points;
}

const COPIES = { mid: 60000, far: 16000 };

async function make(from, to, wanted, n = 0.3, p = 3, region = 0.5) {
	const body = load(from);
	const { indices } = await lighter(body, wanted, { n, p, region });
	const points = save(to, body, indices);
	console.log(`${to}: ${indices.length / 3} triangles of ${body.indices.length / 3}, ${points} points of ${body.place.length / 3}`);
}

const [from, to, wanted, ...weights] = process.argv.slice(2);
if (to) {
	await make(from, to, Number(wanted), ...weights.map(Number));
} else {
	for (const man of ['man_0', 'man_1', 'man_2']) {
		for (const [copy, triangles] of Object.entries(COPIES)) await make(`${from}/${man}_real.glb`, `${from}/${man}_${copy}.glb`, triangles);
	}
}
