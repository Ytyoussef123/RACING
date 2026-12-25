/* The "Tactiques" part of the page: its list, the ways drawn on the ground, the players' jobs and the
   steps of the action. index.html does the 3D and calls Tactics.load / draw. Data: tactics.json. */
const Tactics = (() => {
  const GROUPS = [
    ["Passe en profondeur au sol", [
      ["through_middle", "Passer entre deux défenseurs", "Le 7 part dans l'espace libre. Le 9 lui donne le ballon au sol, entre deux défenseurs, juste devant sa course. Il le prend sans s'arrêter et va tirer. « Avant » montre le même départ avec l'ancienne tactique.", null, 0, 1],
      ["through_side", "Combinaison à trois", "Trois joueurs se trouvent vite, puis le 7 lance le 8 dans l'espace derrière la défense. « Avant » montre le même départ avec l'ancienne tactique.", null, 0, 1]]],
    ["Attaquer ensemble", [
      ["counter", "La contre-attaque", "Le 8 vient de gagner le ballon. Deux joueurs sprintent tout de suite, un de chaque côté, avant que la défense soit en place. « Avant » montre le même départ sans cette tactique.", null, 0, 1],
      ["pull_back", "Le centre en retrait", "Le 8 va au fond, sur le côté. Un coéquipier court devant le but, un autre s'arrête à l'entrée de la surface : le ballon revient en arrière pour le tireur. « Avant » montre le même départ sans cette tactique.", null, 0, 1],
      ["overlap", "Le dédoublement", "Un défenseur est devant le 8. Le 8 garde le ballon, le 7 le dépasse près du mur, puis reçoit dans sa course. « Avant » montre le même départ sans cette tactique.", null, 0, 1],
      ["third_man", "Le troisième homme", "Le 8 passe au 9, qui est dos au but. Pendant la passe, le 7 court déjà. Le 9 l'attend et lui donne le ballon. « Avant » montre le même départ sans cette tactique.", null, 0, 1]]],
    ["Se démarquer et jouer ensemble", [
      ["one_two", "Une-deux", "Il donne, court tout de suite vers l'avant, et son coéquipier lui rend le ballon plus haut.", null, 0, 1],
      ["switch_play", "Changer de côté", "La défense est serrée d'un côté : passe longue en haut vers le coéquipier seul de l'autre côté.", null, 0, 1]]],
    ["Défendre ensemble", [
      ["defend_block", "Défendre à quatre", "Regarde les verts : un seul va sur le ballon, un autre le couvre, les autres marquent, jusqu'à la récupération.", null, 0, 1],
      ["press_back", "Le pressing à la perte", "Le vert 17 vient de prendre le ballon. Deux joueurs vont tout de suite sur lui, les autres se collent à leur adversaire. « Avant » montre le même départ sans cette tactique.", null, 0, 1]]]];
  const CAMS = [["play", "Match", 0, .78, 19], ["above", "Dessus", 0, 1.5, 23], ["behind", "Derrière", -1.5708, .42, 13], ["near", "Près", 0, .3, 8]];
  const JOBS = {ball: "Ballon", receive: "Reçoit", run: "Appel", support: "Appui", forward: "Avant", cover_back: "Couvre",
    press: "Presse", cover: "Couvre", mark: "Marque", zone: "Zone"};
  const HOME = "ABCDG", T = THREE, ways = new T.Group();
  let play = null, lab = null, labels = {}, shown = true, steps = [], last = null;
  const number = k => lab.looks[play.cast[k].who].number;
  const ballAt = t => { const f = Math.min(play.live.length / 7 - 1, Math.max(0, Math.round(t * lab.fps))) * 7; return [play.live[f] / 1000, play.live[f + 2] / 1000] };
  const manAt = (k, t) => { const o = play.cast[k], w = 10 + lab.bones.length * 4, f = Math.min(o.live.length / w - 1, Math.max(0, Math.round(t * lab.fps))) * w; return [o.live[f] / 1000, o.live[f + 2] / 1000] };

  /* A flat band on the ground through the points, with an arrow head; dashes for a run. */
  function band(points, color, wide, dashed) {
    const at = [], put = (a, b, c) => at.push(a[0], .03, a[1], b[0], .03, b[1], c[0], .03, c[1]);
    let gone = 0;
    for (let i = 1; i < points.length; i++) {
      const [a, b] = [points[i - 1], points[i]], l = Math.hypot(b[0] - a[0], b[1] - a[1]);
      if (l < .001) continue;
      const nx = -(b[1] - a[1]) / l * wide / 2, nz = (b[0] - a[0]) / l * wide / 2;
      if (!dashed || gone % 1 < .6) { put([a[0] + nx, a[1] + nz], [b[0] + nx, b[1] + nz], [a[0] - nx, a[1] - nz]); put([b[0] + nx, b[1] + nz], [b[0] - nx, b[1] - nz], [a[0] - nx, a[1] - nz]) }
      gone += l;
    }
    const e = points[points.length - 1]; let s = points[0];
    for (let i = points.length - 2; i >= 0; i--) if (Math.hypot(points[i][0] - e[0], points[i][1] - e[1]) > .5) { s = points[i]; break }
    const l = Math.hypot(e[0] - s[0], e[1] - s[1]) || 1, x = (e[0] - s[0]) / l, z = (e[1] - s[1]) / l, h = wide * 2.2;
    put([e[0] + x * h, e[1] + z * h], [e[0] - z * h * .75, e[1] + x * h * .75], [e[0] + z * h * .75, e[1] - x * h * .75]);
    const g = new T.BufferGeometry(); g.setAttribute("position", new T.Float32BufferAttribute(at, 3));
    const m = new T.Mesh(g, new T.MeshBasicMaterial({color, transparent: true, opacity: .9, side: T.DoubleSide, depthWrite: false, toneMapped: false}));
    m.renderOrder = 1; return m;
  }
  const path = (get, from, to) => { const p = []; for (let t = from; t < to; t += 1 / lab.fps) p.push(get(t)); p.push(get(to)); return p };

  /* Each pass and shot is drawn from a little before the kick to a little after its end; a run until it ends. */
  function build() {
    ways.clear(); steps = [];
    let holder = play.jobs.find(j => j[2] == "ball")?.[1] || "A";
    const events = play.events, end = play.live.length / 7 / lab.fps;
    events.forEach(([t, kind, who, to], i) => {
      const next = events.slice(i + 1).find(e => e[1] == "take" || e[1] == "goal"), home = HOME.includes(who), until = Math.min(end, next ? next[0] : end);
      const add = (m, a, b) => { m.userData = [a, b]; ways.add(m) };
      if (["pass", "through", "lofted", "shot"].includes(kind) && until > t) {
        add(band(path(ballAt, t, until), kind == "shot" ? "#ff3b30" : home ? "#ffd400" : "#ffffff", .2), t - .5, until + .7);
        const w = home ? "Le " + number(who) : "Le vert " + number(who), n = to && HOME.includes(to) == home ? number(to) : "";
        if (home) steps.push([t, kind == "shot" ? w + " tire" : kind == "through" ? w + (n ? " lance le " + n + " dans l'espace" : " joue dans l'espace") : kind == "lofted" ? w + " passe en haut" + (n ? " au " + n : "") : w + " passe" + (n ? " au " + n : "")]);
      }
      if (kind == "run" && home) {
        const stop = play.jobs.find(j => j[1] == who && j[0] > t + .05 && j[2] != "run" && j[2] != "receive"), b = Math.min(end, stop ? stop[0] : end);
        if (b - t > .4) { add(band(path(q => manAt(who, q), t, b), "#38d6ff", .13, true), t - .2, b + .5); if (!steps.some(s => t - s[0] < .3 && s[1].startsWith("Le " + number(who)))) steps.push([t, "Le " + number(who) + " fait un appel"]) }
      }
      if (kind == "take" && home && !HOME.includes(holder)) steps.push([t, "Le " + number(who) + " récupère"]);
      if (kind == "take" || kind == "goal") holder = who;
      if (kind == "take" && !home) steps.push([t, who == "K" ? "Le gardien prend le ballon" : "Le vert " + number(who) + " récupère"]);
      if (kind == "goal") steps.push([t, "But !"]);
    });
  }

  function load(c, data, scene, stage, seek) {
    clear(); play = c; lab = data;
    for (const o of Object.values(c.cast)) o.live ??= Int16Array.from(new Int16Array(Uint8Array.from(atob(o.data), x => x.charCodeAt(0)).buffer));
    build(); scene.add(ways);
    for (const k of Object.keys(c.cast)) {
      const b = document.createElement("span"); b.className = "job " + (HOME.includes(k) ? "home" : "away"); stage.append(b); labels[k] = b;
    }
    const box = document.getElementById("steps");
    box.replaceChildren(...steps.map(([t, words]) => { const b = document.createElement("button"); b.textContent = words; b.dataset.t = t; b.onclick = () => seek(Math.max(0, t - .3)); return b }));
    box.hidden = false;
  }
  function clear() { ways.removeFromParent(); ways.clear(); Object.values(labels).forEach(b => b.remove()); labels = {}; play = null; document.getElementById("steps").hidden = true }

  const spot = new T.Vector3();
  function draw(t, camera, w, h) {
    if (!play) return;
    ways.visible = shown;
    ways.children.forEach(m => m.visible = t >= m.userData[0] && t <= m.userData[1]);
    for (const [k, b] of Object.entries(labels)) {
      const job = play.jobs.filter(j => j[1] == k && j[0] <= t + .01).pop()?.[2] || "", [x, z] = manAt(k, t);
      spot.set(x, 2.15, z).project(camera);
      b.hidden = !shown || spot.z > 1 || Math.abs(spot.x) > 1 || Math.abs(spot.y) > 1;
      b.textContent = number(k) + (JOBS[job] ? " " + JOBS[job] : ""); b.classList.toggle("on", job == "ball" || job == "run" || job == "receive" || job == "press");
      b.style.transform = `translate(${(spot.x + 1) / 2 * w}px,${(1 - spot.y) / 2 * h}px) translate(-50%,-100%)`;
    }
    let now = null;
    const all = [...document.getElementById("steps").children];
    all.forEach(b => { if (+b.dataset.t <= t + .02) now = b });
    all.forEach(b => b.setAttribute("aria-pressed", b == now));
    if (now != last) { last = now; const box = document.getElementById("steps"); if (now) box.scrollTo({left: now.offsetLeft - box.offsetLeft - 60, behavior: "smooth"}) }
  }
  /* The camera follows the middle between the ball and the attack, smoothly, so that a runner is seen. */
  function focus(c, fps, bones) {
    const width = 10 + bones * 4, attack = "ABCD".split("").filter(k => c.cast[k]).map(k => c.cast[k].live);
    const mid = (f, at) => (c.live[f * 7 + at] + attack.reduce((sum, a) => sum + a[Math.min(a.length / width - 1, f) * width + at], 0) / attack.length) / 2000;
    const n = c.live.length / 7, raw = [...Array(n)].map((_, f) => [Math.max(-13, Math.min(13, mid(f, 0) + 1)), mid(f, 2)]);
    return raw.map((_, f) => { let x = 0, z = 0, w = 0; for (let k = -fps; k <= fps; k++) { const s = raw[Math.min(n - 1, Math.max(0, f + k))], g = Math.exp(-k * k / (fps * fps * .22)); x += s[0] * g; z += s[1] * g; w += g } return [x / w, z / w] });
  }
  return {GROUPS, CAMS, load, clear, draw, focus, isShown: () => shown, show: v => shown = v};
})();
