// The 3D picture: the court, his player (as he is, and as he was), the ball, the camera and the handles.
import * as T from "three";
import { TransformControls } from "three/addons/controls/TransformControls.js";

const bytes = (s) => Uint8Array.from(atob(s), (c) => c.charCodeAt(0)).buffer;

/* The colours of footballer_photo.gdshader for a man in the clothes of his own photograph. */
const HEAD = `varying vec2 vP,vQ;varying vec4 vPart;uniform sampler2D uPhoto,uRelief;
vec3 bump(vec3 n,vec3 p,vec2 uv,vec2 k){vec3 a=cross(dFdy(p),n),b=cross(n,dFdx(p));vec2 ux=dFdx(uv),uy=dFdy(uv);vec3 r=a*ux.x+b*uy.x,d=a*ux.y+b*uy.y;
 return normalize(n-(r*k.x+d*k.y)/(sqrt(max(max(dot(r,r),dot(d,d)),1e-20))*sign(dot(dFdx(p),a))));}
`;
const PAINT = `float roughnessFactor=roughness,metalnessFactor=0.;
int region=int(vPart.r*15.+.5);vec3 ph=texture2D(uPhoto,vP).rgb,relief=texture2D(uRelief,vP).rgb,col=pow(ph,vec3(1.9));
float dark=(1.-smoothstep(.01,.08,max(col.r,max(col.g,col.b))))*smoothstep(-.05,.03,vQ.y);col+=.035*dark;
totalEmissiveRadiance+=.045*dark*mix(.1,1.,vPart.b*vPart.b)*(.55+.6*normal.y);roughnessFactor=region<2?.6:region==8?.5:.85;
vec2 lean=relief.rg*2.-1.;vec2 slope=vec2(-lean.x,lean.y)/sqrt(max(.1,1.-dot(lean,lean)))*1.1;
diffuseColor.rgb=col*mix(.45,1.,vPart.b);normal=bump(normal,-vViewPosition,vP,slope);`;

function clothes(photo, relief) {
  const m = new T.MeshStandardMaterial({ side: T.DoubleSide });
  m.onBeforeCompile = (s) => {
    Object.assign(s.uniforms, { uPhoto: { value: photo }, uRelief: { value: relief } });
    s.vertexShader = s.vertexShader.replace("#include <common>", "#include <common>\nattribute vec4 part;attribute vec2 kit;varying vec2 vP,vQ;varying vec4 vPart;")
      .replace("#include <begin_vertex>", "#include <begin_vertex>\nvP=uv;vQ=kit;vPart=part;");
    s.fragmentShader = s.fragmentShader.replace("#include <common>", "#include <common>\n" + HEAD)
      .replace("#include <roughnessmap_fragment>", "").replace("#include <metalnessmap_fragment>", "").replace("#include <normal_fragment_maps>", PAINT);
  };
  return m;
}

function skin(mesh) {
  const g = new T.BufferGeometry(), p = new Int16Array(bytes(mesh.pos)), set = (n, a, w, norm) => g.setAttribute(n, new T.BufferAttribute(a, w, norm));
  set("position", Float32Array.from(p, (v) => v / 16000), 3); set("normal", new Int16Array(bytes(mesh.nrm)), 3, true);
  set("uv", new Uint16Array(bytes(mesh.uv)), 2, true); set("part", new Uint8Array(bytes(mesh.col)), 4, true);
  set("skinIndex", new Uint8Array(bytes(mesh.joints)), 4); set("skinWeight", new Uint8Array(bytes(mesh.weights)), 4, true);
  set("kit", new Float32Array(bytes(mesh.kit)), 2); g.setIndex(new T.BufferAttribute(new Uint16Array(bytes(mesh.idx)), 1));
  return g;
}

/** The gizmo's lines are a hair thin: thicker for a finger (rings and arrow shafts, made around the axes by three.js). */
function thicker(gizmo, by) {
  const helper = gizmo.children.find((c) => c.gizmo); if (!helper) return;
  for (const mode of ["translate", "rotate"]) helper.gizmo[mode].traverse((o) => {
    const g = o.geometry, kind = g?.type; if (!g || g.done || (kind !== "TorusGeometry" && kind !== "CylinderGeometry") || (kind === "CylinderGeometry" && g.parameters.radiusTop !== g.parameters.radiusBottom)) return;
    g.done = true; const p = g.attributes.position, v = new T.Vector3(), box = new T.Box3().setFromBufferAttribute(p), size = box.getSize(new T.Vector3()).toArray(), mid = box.getCenter(new T.Vector3());
    const thin = size.indexOf(Math.min(...size)), long = size.indexOf(Math.max(...size)), ring = kind === "TorusGeometry";
    for (let i = 0; i < p.count; i++) {
      v.fromBufferAttribute(p, i); const c = v.clone();
      if (ring) { c.setComponent(thin, 0); c.setLength(g.parameters.radius); } else for (const k of [0, 1, 2]) if (k !== long) c.setComponent(k, mid.getComponent(k));
      v.sub(c).multiplyScalar(by).add(c); p.setXYZ(i, v.x, v.y, v.z);
    }
    p.needsUpdate = true; g.computeBoundingSphere();
  });
}

/** One figure: a skeleton that wears the skin. */
class Figure {
  constructor(body, geometry, material, shadow) {
    this.root = new T.Group();
    this.bones = body.bones.map((b) => { const o = new T.Bone(); o.position.fromArray(b.t); o.quaternion.fromArray(b.q); return o; });
    body.bones.forEach((b, i) => (b.p < 0 ? this.root : this.bones[b.p]).add(this.bones[i]));
    const inverse = this.bones.map((_, i) => new T.Matrix4().fromArray(body.inverse, i * 16)), mesh = new T.SkinnedMesh(geometry, material);
    mesh.bind(new T.Skeleton(this.bones, inverse), new T.Matrix4()); mesh.frustumCulled = false; mesh.castShadow = shadow; mesh.receiveShadow = shadow;
    this.root.add(mesh);
  }
  show(pose, world) {
    this.root.position.fromArray(world.t); this.root.quaternion.fromArray(world.q); this.root.scale.setScalar(world.scale);
    this.bones.forEach((b, i) => { b.quaternion.fromArray(pose.q[i]); b.position.fromArray(pose.t[i]); });
  }
}

function court(scene) {
  const s = 36, c = document.createElement("canvas"); c.width = 52 * s; c.height = 32 * s;
  const g = c.getContext("2d"); let r = 7; const rnd = () => (r = (r * 16807) % 2147483647) / 2147483647;
  g.fillStyle = "#b9553c"; g.fillRect(0, 0, c.width, c.height); g.translate(c.width / 2, c.height / 2); g.scale(s, s);
  g.fillStyle = "#2f58c4"; g.fillRect(-21, -12.5, 42, 25); g.fillStyle = "#234aa8"; g.fillRect(-21, -4, 3.5, 8); g.fillRect(17.5, -4, 3.5, 8);
  g.strokeStyle = "rgba(10,20,60,.16)"; g.lineWidth = 0.02; g.beginPath();
  for (let x = -26; x <= 26; x++) { g.moveTo(x, -16); g.lineTo(x, 16); } for (let z = -16; z <= 16; z++) { g.moveTo(-26, z); g.lineTo(26, z); } g.stroke();
  for (let i = 0; i < 15000; i++) { g.fillStyle = rnd() < 0.5 ? "rgba(8,16,50,.07)" : "rgba(255,255,255,.05)"; g.fillRect(rnd() * 52 - 26, rnd() * 32 - 16, 0.03 + rnd() * 0.1, 0.03 + rnd() * 0.1); }
  g.strokeStyle = "#f4f2ec"; g.lineWidth = 0.09; g.strokeRect(-21, -12.5, 42, 25); g.strokeRect(-21, -4, 3.5, 8); g.strokeRect(17.5, -4, 3.5, 8);
  g.beginPath(); g.moveTo(0, -12.5); g.lineTo(0, 12.5); g.stroke(); g.beginPath(); g.arc(0, 0, 3, 0, 7); g.stroke();
  const t = new T.CanvasTexture(c); t.colorSpace = T.SRGBColorSpace; t.anisotropy = 8;
  const floor = new T.Mesh(new T.PlaneGeometry(52, 32), new T.MeshStandardMaterial({ map: t, roughness: 0.95 })); floor.rotation.x = -Math.PI / 2; floor.receiveShadow = true; scene.add(floor);
  const wall = new T.MeshStandardMaterial({ color: "#e9e4da", roughness: 0.9 }), box = (w, h, d, x, y, z) => { const o = new T.Mesh(new T.BoxGeometry(w, h, d), wall); o.position.set(x, y, z); o.receiveShadow = true; scene.add(o); };
  box(52, 0.9, 0.2, 0, 0.45, -14); box(52, 0.9, 0.2, 0, 0.45, 14); box(0.2, 0.9, 28, -25, 0.45, 0); box(0.2, 0.9, 28, 25, 0.45, 0);
  for (const e of [-1, 1]) for (const z of [-1.5, 1.5]) { const o = new T.Mesh(new T.CylinderGeometry(0.06, 0.06, 2, 12), wall); o.position.set(21 * e, 1, z); o.castShadow = true; scene.add(o); }
}

export class View {
  constructor(canvas) {
    this.canvas = canvas; this.figures = null;
    const r = (this.renderer = new T.WebGLRenderer({ canvas, antialias: true })); r.shadowMap.enabled = true; r.shadowMap.type = T.PCFSoftShadowMap;
    r.toneMapping = T.ACESFilmicToneMapping; r.toneMappingExposure = 0.95; r.autoClear = false;
    const scene = (this.scene = new T.Scene()); scene.background = new T.Color("#cddcf2"); scene.fog = new T.Fog("#cddcf2", 14, 40);
    this.camera = new T.PerspectiveCamera(34, 1, 0.05, 80);
    scene.add(new T.HemisphereLight("#eef3ff", "#9aa2b8", 2.1));
    const sun = (this.sun = new T.DirectionalLight("#fff0d8", 3.2)); sun.castShadow = true; sun.shadow.mapSize.set(1024, 1024); sun.shadow.bias = -0.0008; sun.shadow.normalBias = 0.02;
    Object.assign(sun.shadow.camera, { left: -2.6, right: 2.6, top: 2.6, bottom: -2.6, near: 1, far: 20 }); scene.add(sun, sun.target);
    court(scene);
    const paint = new T.MeshStandardMaterial({ roughness: 0.45 });
    paint.onBeforeCompile = (s) => {
      s.vertexShader = s.vertexShader.replace("#include <common>", "#include <common>\nvarying vec3 vAt;").replace("#include <begin_vertex>", "#include <begin_vertex>\nvAt=normalize(position);");
      s.fragmentShader = s.fragmentShader.replace("#include <common>", "#include <common>\nvarying vec3 vAt;").replace("#include <color_fragment>",
        "vec3 a=abs(normalize(vAt));float k=max(max(dot(a,vec3(0.,.5257,.8507)),dot(a,vec3(.5257,.8507,0.))),dot(a,vec3(.8507,0.,.5257)));diffuseColor.rgb=mix(vec3(.92),vec3(.03),smoothstep(.925,.935,k));");
    };
    this.ball = new T.Mesh(new T.SphereGeometry(0.11, 28, 18), paint); this.ball.castShadow = true; scene.add(this.ball);
    this.orbit = { yaw: 0, pitch: 0.12, dist: 4.4, up: 0 }; this.target = new T.Vector3(0, 0.9, 0);
    this.handle = new T.Object3D(); scene.add(this.handle);
    this.gizmo = new TransformControls(this.camera, canvas); this.gizmo.setSize(1.15); scene.add(this.gizmo); thicker(this.gizmo, 2.4); this.gizmo.visible = false; this.gizmo.enabled = false;
  }

  async wear(body, photo, relief) {
    const load = (url, wrap) => new T.TextureLoader().loadAsync(url).then((t) => { t.flipY = false; t.anisotropy = 4; t.wrapS = t.wrapT = T.RepeatWrapping; return t; });
    const [a, b] = await Promise.all([load(photo), load(relief)]);
    if (this.figures) for (const f of Object.values(this.figures)) this.scene.remove(f.root);
    const geometry = skin(body.meshes.body), look = clothes(a, b);
    const glass = new T.MeshBasicMaterial({ color: "#ff8a1f", transparent: true, opacity: 0.42, depthWrite: false, polygonOffset: true, polygonOffsetFactor: 2, polygonOffsetUnits: 60 });
    this.figures = { now: new Figure(body, geometry, look, true), was: new Figure(body, geometry, look, true), ghost: new Figure(body, geometry, glass, false) };
    for (const f of Object.values(this.figures)) { f.root.visible = false; this.scene.add(f.root); }
  }

  size() {
    const w = this.canvas.clientWidth, h = this.canvas.clientHeight, k = Math.min(devicePixelRatio || 1, 2);
    if (this.w === w && this.h === h && this.k === k) return;
    Object.assign(this, { w, h, k }); this.renderer.setPixelRatio(k); this.renderer.setSize(w, h, false);
  }

  place(aspect) {
    const o = this.orbit, r = o.dist * (aspect < 0.75 ? 0.75 / aspect * 0.8 + 0.2 : 1), t = this.target, c = Math.cos(o.pitch);
    this.camera.aspect = aspect; this.camera.updateProjectionMatrix();
    this.camera.position.set(t.x + Math.sin(o.yaw) * c * r, Math.max(0.06, t.y + o.up + Math.sin(o.pitch) * r), t.z + Math.cos(o.yaw) * c * r);
    this.camera.lookAt(t.x, t.y + o.up, t.z); this.camera.updateMatrixWorld();
    this.sun.target.position.set(t.x, 0, t.z); this.sun.position.set(t.x - 3.5, 7, t.z + 5);
  }

  /** which: "now", "was" or "both" (side by side); ghost: the way he was, seen through. */
  draw(which, ghost) {
    this.size(); if (!this.w || !this.h) return;
    const f = this.figures, r = this.renderer; r.setScissorTest(false); r.setViewport(0, 0, this.w, this.h); r.clear();
    const side = (name, x, w) => {
      f.now.root.visible = name === "now"; f.was.root.visible = name === "was"; f.ghost.root.visible = ghost && name === "now";
      this.place(w / this.h); r.setViewport(x, 0, w, this.h); r.setScissor(x, 0, w, this.h); r.setScissorTest(true); r.clear(); r.render(this.scene, this.camera);
    };
    if (which === "both") { const half = Math.floor(this.w / 2); side("was", 0, half); side("now", half, this.w - half); } else side(which, 0, this.w);
  }

  /** A place of the court on the screen (pixels of the picture), and how far it is. */
  screen(p) { const v = new T.Vector3(...p).project(this.camera); return [(v.x + 1) / 2 * this.w, (1 - v.y) / 2 * this.h, v.z]; }
}
